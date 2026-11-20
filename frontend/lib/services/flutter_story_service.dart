// flutter_story_service.dart
//
// Backend'deki (Firebase Cloud Functions) `generateStory` fonksiyonunu çağırır,
// dönen sayfa metinlerini ve görsel URL'lerini alır, görselleri cihaza indirip
// kalıcı bir klasöre kaydeder ve dosya adlarıyla birlikte döndürür.

import 'dart:async';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../presentation/screens/story_request.dart';
import 'name_privacy.dart';

/// fal.ai'ye kredi yüklenince bunu `true` yap: masallar resimli üretilir.
/// `false` iken sadece metin üretilir (hızlı ve ucuz).
const bool kImagesEnabled = false;

/// Backend'den dönen, görseli cihaza indirilmiş tek bir masal sayfası.
class GeneratedStoryPage {
  final int page;
  final String text;
  final String imagePath; // StoryImages klasöründeki dosya adı (resim yoksa boş)

  GeneratedStoryPage({
    required this.page,
    required this.text,
    required this.imagePath,
  });
}

/// Bir masal üretme hatasının kullanıcıya nasıl sunulacağını belirler.
enum GenerationFailure {
  /// Geçici sorun (ağ, sunucu meşgul...): "Tekrar Dene" anlamlıdır.
  transient,

  /// Seçimlerle ilgili sorun (uygunsuz bir kelime, model reddetti...): aynı
  /// istek tekrar denenirse aynı hatayı verir. Kullanıcı seçimlerini değiştirmeli.
  changeChoices,

  /// Günlük masal hakkı doldu: bugün yeni masal üretilemez.
  quotaExhausted,
}

class StoryGenerationException implements Exception {
  final String message;
  final GenerationFailure kind;

  StoryGenerationException(this.message, {this.kind = GenerationFailure.transient});

  /// "Tekrar Dene" düğmesi bu hata için anlamlı mı?
  bool get retryable => kind == GenerationFailure.transient;

  @override
  String toString() => message;
}

/// Kullanıcının bugünkü masal hakkı (backend'deki `getQuota` cevabı).
class QuotaStatus {
  final int limit;
  final int remaining;
  final bool globalExhausted;

  const QuotaStatus({required this.limit, required this.remaining, required this.globalExhausted});

  bool get isExhausted => remaining <= 0;

  /// Hak bittiğinde kullanıcıya gösterilecek mesaj.
  String get exhaustedMessage => globalExhausted
      ? 'Masal ustamız bugün çok yoruldu, lütfen yarın tekrar dene.'
      : 'Bugünlük masal hakkın doldu ($limit masal). Yarın yeni masallar seni bekliyor!';
}

/// Masal görsellerinin cihazdaki yeri.
///
/// Kayıtlarda tam yol (ör. /data/user/0/.../story_images/x.jpg) yerine sadece
/// dosya adını saklıyoruz. Çünkü iOS her güncellemede uygulama klasörünün
/// yolunu değiştirir; tam yol saklarsak eski masalların resimleri kaybolur.
class StoryImages {
  static Directory? _dir;

  /// Uygulama açılışında bir kez çağrılır.
  static Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _dir = Directory('${docs.path}/story_images');
    if (!await _dir!.exists()) {
      await _dir!.create(recursive: true);
    }
  }

  /// Testlerde gerçek belgeler klasörü yerine geçici klasör kullanmak için.
  @visibleForTesting
  static void debugSetDirectory(Directory? directory) => _dir = directory;

  /// Kayıtlı değerden (dosya adı ya da eski kayıtlardaki tam yol) dosyayı bulur.
  static File? resolve(String stored) {
    if (stored.isEmpty || _dir == null) return null;
    final fileName = stored.split(RegExp(r'[/\\]')).last;
    return File('${_dir!.path}/$fileName');
  }

  /// Ekranda göstermek için resim; resim yoksa ya da dosya silinmişse null.
  static ImageProvider? provider(String stored) {
    final file = resolve(stored);
    if (file == null || !file.existsSync()) return null;
    return FileImage(file);
  }

  /// Klasördeki tüm resim dosyaları (klasör yoksa boş liste).
  static Future<List<File>> listFiles() async {
    final dir = _dir;
    if (dir == null || !await dir.exists()) return [];
    return dir.list().where((e) => e is File).cast<File>().toList();
  }

  /// Masal silinince resimlerini de siler ki telefonda yer kaplamasın.
  static Future<void> deleteAll(Iterable<String> storedPaths) async {
    for (final stored in storedPaths) {
      final file = resolve(stored);
      try {
        if (file != null && await file.exists()) await file.delete();
      } catch (_) {
        // Silinemeyen bir dosya yüzünden kullanıcıyı durdurmayalım.
      }
    }
  }
}

/// Bir resim indirme denemesinin başarısızlığı. [retryable] true ise (ağ
/// hatası, zaman aşımı, 5xx) tekrar denemeye değer; false ise (404, dosya
/// sistemi hatası...) denemenin anlamı yok.
class _DownloadFailure implements Exception {
  final bool retryable;
  _DownloadFailure({required this.retryable});
}

class StoryService {
  StoryService({http.Client? httpClient}) : _http = httpClient ?? _sharedClient;

  /// Ortak HTTP istemcisi. `StoryService` ekranlarda sık sık oluşturulduğu için
  /// her seferinde yeni (ve hiç kapatılmayan) bir istemci açmak yerine tek bir
  /// istemci paylaşılır.
  static final http.Client _sharedClient = http.Client();

  final http.Client _http;

  /// Tembel: Firebase hazır değilse (ör. desteklenmeyen platform, testler)
  /// nesne oluşturulurken hata fırlamasın.
  FirebaseFunctions get _functions => FirebaseFunctions.instanceFor(region: 'europe-west1');

  static const _imageTimeout = Duration(seconds: 30);
  static const _imageAttempts = 3;

  /// Firebase başlatılamadıysa (ör. henüz yapılandırılmamış iOS/macOS) kullanıcıya
  /// anlaşılır bir mesaj ver; kütüphane/profil gibi bölümler yine çalışır.
  void _requireFirebase({bool forReport = false}) {
    if (Firebase.apps.isEmpty) {
      throw StoryGenerationException(
        forReport
            ? 'Bildirim bu cihazda şu an gönderilemiyor. Lütfen daha sonra tekrar dene.'
            : 'Masal üretimi bu cihazda henüz kullanılamıyor. Lütfen uygulamayı güncelle ya da başka bir cihazda dene.',
      );
    }
  }

  /// Backend sadece kimliği olan kullanıcılara cevap veriyor. Kullanıcıdan
  /// e-posta/şifre istememek için "anonim giriş" kullanıyoruz: Firebase
  /// cihaza görünmez, rastgele bir kullanıcı kimliği (uid) verir. Günlük
  /// masal kotası da bu kimliğe göre tutulur.
  Future<void> _ensureSignedIn() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return;
    try {
      await auth.signInAnonymously();
    } on FirebaseAuthException {
      throw StoryGenerationException(
        'Sihirli kitaba bağlanamadık. İnternet bağlantını kontrol edip tekrar dene.',
      );
    }
  }

  /// Bugünkü kalan masal hakkını sorar. Hak DÜŞMEZ. Herhangi bir sorun olursa
  /// (internet yok, fonksiyon henüz yayında değil...) null döner; çağıran
  /// taraf bunu "bilmiyoruz, devam et" diye yorumlamalı: gerçek kontrol zaten
  /// masal üretilirken backend'de yapılıyor.
  Future<QuotaStatus?> fetchQuota() async {
    if (Firebase.apps.isEmpty) return null;
    try {
      await _ensureSignedIn();
      final result = await _functions
          .httpsCallable('getQuota', options: HttpsCallableOptions(timeout: const Duration(seconds: 8)))
          .call<Map<String, dynamic>>();
      final data = result.data;
      return QuotaStatus(
        limit: (data['limit'] as num).toInt(),
        remaining: (data['remaining'] as num).toInt(),
        globalExhausted: data['globalExhausted'] == true,
      );
    } catch (e) {
      debugPrint('Kota sorgulanamadı (önemli değil): $e');
      return null;
    }
  }

  /// Ana fonksiyon: backend'i çağırır, görselleri indirir, sayfa listesini
  /// döndürür. Bu listeyi Kütüphane'ye kaydedebilirsin.
  Future<List<GeneratedStoryPage>> generateStory(StoryRequest request) async {
    _requireFirebase();
    await _ensureSignedIn();

    // Çocuğun adı telefondan çıkmaz: yapay zekâya yer tutucu ad gider (bkz. name_privacy.dart).
    final prepared = buildRequestPayload(request);
    final Map<String, dynamic> data;
    try {
      final callable = _functions.httpsCallable(
        'generateStory',
        options: HttpsCallableOptions(
          // Backend'in kendi sınırı 270 sn (bkz. REQUEST_DEADLINE_MS); biraz
          // üstünde bekleyip backend'in hata cevabını almaya şans tanıyoruz.
          timeout: const Duration(seconds: 280),
        ),
      );

      final result = await callable.call<Map<String, dynamic>>(prepared.payload);
      data = result.data;
    } on FirebaseFunctionsException catch (e) {
      throw _exceptionFor(e);
    } on SocketException {
      throw StoryGenerationException(
        'İnternet bağlantısı yok gibi görünüyor. Bağlanıp tekrar dene.',
      );
    } catch (e) {
      debugPrint('generateStory beklenmeyen hata: $e');
      throw StoryGenerationException('Masal oluşturulurken bir sorun oluştu. Lütfen tekrar dene.');
    }

    final List<Map<dynamic, dynamic>> rawPages;
    try {
      rawPages = (data['pages'] as List).cast<Map<dynamic, dynamic>>();
    } catch (e) {
      debugPrint('Backend cevabı beklenmedik biçimde: $e');
      throw StoryGenerationException('Masal hazırlanırken bir sorun oluştu. Lütfen tekrar dene.');
    }
    return downloadPages(restoreNames(rawPages, prepared.standIn, request.name));
  }

  /// Backend'e gidecek istek. Çocuğun gerçek adı yerine, aynı ses sınıfından bir yer tutucu ad
  /// gönderilir; ebeveynin yazdığı seçimlerde ad geçiyorsa o da yer tutucuyla değiştirilir.
  @visibleForTesting
  static ({Map<String, Object> payload, String standIn}) buildRequestPayload(StoryRequest request) {
    final fields = {
      'tema': StoryRequest.clean(request.tema),
      'mekan': StoryRequest.clean(request.mekan),
      'gorev': StoryRequest.clean(request.gorev),
      'ders': StoryRequest.clean(request.ders),
      'ton': StoryRequest.clean(request.ton),
      'mevsim': StoryRequest.clean(request.mevsim),
      'dostKarakter': StoryRequest.clean(request.dostKarakter),
    };
    final standIn = NamePrivacy.standInFor(request.name, request.gender, avoid: fields.values);
    return (
      payload: <String, Object>{
        'childName': standIn,
        'childAge': request.age,
        'childGender': request.gender,
        for (final e in fields.entries) e.key: NamePrivacy.hide(e.value, request.name, standIn),
        'skipImages': !kImagesEnabled,
      },
      standIn: standIn,
    );
  }

  /// Gelen masal sayfalarında yer tutucu adı telefonda gerçek adla değiştirir.
  @visibleForTesting
  static List<Map<dynamic, dynamic>> restoreNames(List<Map<dynamic, dynamic>> pages, String standIn, String realName) {
    return [
      for (final p in pages)
        {...p, if (p['text'] is String) 'text': NamePrivacy.restore(p['text'] as String, standIn, realName)},
    ];
  }

  /// Backend'den gelen sayfaları görselleriyle birlikte cihaza indirir.
  /// Herhangi bir sayfa başarısız olursa o ana kadar indirilen dosyalar
  /// silinir (diskte yetim resim kalmaz).
  @visibleForTesting
  Future<List<GeneratedStoryPage>> downloadPages(List<Map<dynamic, dynamic>> rawPages) async {
    final savedFiles = <String>[];
    try {
      // Görselleri paralel indir, cihaza kaydet
      final pages = await Future.wait(rawPages.map((p) async {
        final pageNumber = p['page'] as int;
        final imageUrl = p['imageUrl'] as String?;
        final fileName = (imageUrl == null || imageUrl.isEmpty)
            ? ''
            : await _downloadWithRetry(imageUrl, pageNumber);
        if (fileName.isNotEmpty) savedFiles.add(fileName);

        return GeneratedStoryPage(
          page: pageNumber,
          text: p['text'] as String,
          imagePath: fileName,
        );
      }));

      pages.sort((a, b) => a.page.compareTo(b.page));
      return pages;
    } catch (_) {
      // Future.wait hepsi bitmeden hata fırlatmaz; yani savedFiles tamdır.
      await StoryImages.deleteAll(savedFiles);
      rethrow;
    }
  }

  /// Backend'in hata koduna göre çocuğun/ebeveynin anlayacağı bir mesaj seçer ve
  /// hatanın türünü ([GenerationFailure]) belirler: ekran, "Tekrar Dene"nin
  /// anlamlı olup olmadığına buna göre karar verir.
  @visibleForTesting
  StoryGenerationException exceptionFor(FirebaseFunctionsException e) => _exceptionFor(e);

  StoryGenerationException _exceptionFor(FirebaseFunctionsException e) {
    // Boş mesaj "mesaj yok" sayılır; yoksa kullanıcı boş bir pencere görürdü.
    final backendMessage = (e.message ?? '').trim().isEmpty ? null : e.message!.trim();
    switch (e.code) {
      case 'resource-exhausted':
        // Backend zaten kullanıcıya uygun bir mesaj gönderiyor.
        return StoryGenerationException(
          backendMessage ?? 'Bugünlük masal hakkın doldu. Yarın yeni masallar seni bekliyor!',
          kind: GenerationFailure.quotaExhausted,
        );
      case 'invalid-argument':
      case 'failed-precondition':
        return StoryGenerationException(
          backendMessage ?? 'Bu seçimlerle masal yazılamadı. Lütfen farklı seçimler dene.',
          kind: GenerationFailure.changeChoices,
        );
      case 'unauthenticated':
      case 'permission-denied':
        // Genelde geçici bir oturum/doğrulama sorunudur; uygulamayı yeniden açmak çoğu zaman yeter.
        return StoryGenerationException(
          'Uygulama doğrulanamadı. Uygulamayı kapatıp yeniden açmayı dene; sorun sürerse güncel sürümü yükle.',
        );
      case 'unavailable':
      case 'deadline-exceeded':
        return StoryGenerationException('Masal ustamız şu an çok meşgul. Lütfen biraz sonra tekrar dene.');
      default:
        return StoryGenerationException('Masal oluşturulurken bir sorun oluştu. Lütfen tekrar dene.');
    }
  }

  /// Resim adresi güvenilir mi? Yalnızca https ve resim servisimizin (fal.ai) sunucuları
  /// kabul edilir; başka bir şema (http, file, data...), kullanıcı bilgisi, farklı port ya da
  /// başka bir alan adı reddedilir.
  ///
  /// fal.ai resim adreslerini başka bir alan adına taşırsa BURASI güncellenmelidir; resimler
  /// açılırken (kImagesEnabled = true) bir masalla denenmelidir.
  @visibleForTesting
  static bool isTrustedImageUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.hasPort && uri.port != 443) return false;
    final host = uri.host.toLowerCase();
    const trusted = ['fal.media', 'fal.run'];
    return trusted.any((domain) => host == domain || host.endsWith('.$domain'));
  }

  /// Görseli indirir; geçici hatalarda (ağ, zaman aşımı, 5xx) birkaç kez dener.
  /// Masalı üretmek için günlük hak zaten harcandı; geçici bir kesinti yüzünden
  /// masalı (ve hakkı) kaybetmek istemiyoruz.
  Future<String> _downloadWithRetry(String url, int pageNumber) async {
    for (var attempt = 1; attempt <= _imageAttempts; attempt++) {
      try {
        return await _downloadAndSaveImage(url, pageNumber);
      } on _DownloadFailure catch (e) {
        if (!e.retryable || attempt == _imageAttempts) break;
        await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
      }
    }
    throw StoryGenerationException(
      '$pageNumber. sayfa görseli indirilemedi. İnternet bağlantını kontrol edip tekrar dene.',
    );
  }

  /// Verilen URL'deki görseli indirir, uygulamanın kalıcı belgeler
  /// klasörüne kaydeder (cache değil, silinmesin diye) ve dosya adını döner.
  Future<String> _downloadAndSaveImage(String url, int pageNumber) async {
    // Backend'den gelen adres olsa bile yalnızca güvenilir bir kaynaktan indiririz.
    if (!isTrustedImageUrl(url)) throw _DownloadFailure(retryable: false);
    try {
      final response = await _http.get(Uri.parse(url)).timeout(_imageTimeout);
      if (response.statusCode != 200) {
        throw _DownloadFailure(retryable: response.statusCode >= 500 || response.statusCode == 429);
      }

      final fileName = 'story_${DateTime.now().millisecondsSinceEpoch}_page$pageNumber.jpg';
      final file = StoryImages.resolve(fileName);
      if (file == null) throw _DownloadFailure(retryable: false); // Klasör hazır değil.
      await file.writeAsBytes(response.bodyBytes);
      return fileName;
    } on _DownloadFailure {
      rethrow;
    } on FormatException {
      throw _DownloadFailure(retryable: false); // Geçersiz URL
    } on FileSystemException {
      throw _DownloadFailure(retryable: false); // Disk dolu vb.
    } on TimeoutException {
      throw _DownloadFailure(retryable: true);
    } on IOException {
      throw _DownloadFailure(retryable: true); // SocketException, HandshakeException...
    } on http.ClientException {
      throw _DownloadFailure(retryable: true);
    }
  }

  /// Bildirim olarak sunucuya gidecek veri. Çocuğun adı başlıktan, sayfalardan ve ebeveynin yazdığı
  /// nedenden çıkarılır ("[ad]"): inceleme için ada gerek yok, ad telefondan çıkmasın.
  @visibleForTesting
  static Map<String, Object> buildReportPayload({
    required String title,
    required List<String> pages,
    required String reason,
    required String childName,
  }) {
    return {
      'title': NamePrivacy.redact(title, childName),
      'pages': [for (final p in pages) NamePrivacy.redact(p, childName)],
      'reason': NamePrivacy.redact(reason, childName),
    };
  }

  /// Uygunsuz bulunan bir masalı backend'e bildirir (Google Play şartı).
  Future<void> reportStory({
    required String title,
    required List<String> pages,
    required String reason,
    String childName = '',
  }) async {
    _requireFirebase(forReport: true);
    await _ensureSignedIn();
    try {
      await _functions.httpsCallable('reportStory').call(buildReportPayload(
        title: title,
        pages: pages,
        reason: reason,
        childName: childName,
      ));
    } on FirebaseFunctionsException catch (e) {
      // Günlük bildirim sınırı dolduysa backend'in anlaşılır mesajını göster.
      if (e.code == 'resource-exhausted' && e.message != null) {
        throw StoryGenerationException(e.message!);
      }
      throw StoryGenerationException('Bildirim gönderilemedi. Lütfen tekrar dene.');
    }
  }
}
