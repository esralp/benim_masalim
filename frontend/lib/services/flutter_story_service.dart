// flutter_story_service.dart
//
// Backend'deki (Firebase Cloud Functions) `generateStory` (masal metni) ve `drawStoryPage` (tek sayfa
// resmi; sırası story_illustrator.dart'ta) fonksiyonlarını çağırır. Gelen resimler kalıcı bir klasöre
// kaydedilir. Telefon resim hizmetine hiç bağlanmaz.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import '../presentation/screens/story_request.dart';
import '../presentation/screens/story_steps.dart';
import 'backend_client.dart';
import 'credits_service.dart';
import 'device_identity.dart';
import 'image_notice.dart';
import 'name_privacy.dart';
import 'pending_story_request.dart';
import 'story_illustrator.dart';

export 'image_notice.dart';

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

/// Üretilen masal metni. Resimli masalda resimler sonradan [imageJob] ile sayfa sayfa istenir.
class GeneratedStory {
  final List<GeneratedStoryPage> pages;

  /// Resimli masal değilse null.
  final IllustrationJob? imageJob;

  GeneratedStory({required this.pages, this.imageJob});
}

/// Bir masal üretme hatasının kullanıcıya nasıl sunulacağını belirler.
enum GenerationFailure {
  /// Geçici sorun (ağ, sunucu meşgul...): "Tekrar Dene" anlamlıdır.
  transient,

  /// Seçimlerle ilgili sorun (uygunsuz bir kelime, model reddetti...): aynı
  /// istek tekrar denenirse aynı hatayı verir. Kullanıcı seçimlerini değiştirmeli.
  changeChoices,

  /// Günlük fren doldu (cihaz başına günlük sınır ya da genel acil fren): bugün yeni masal yok.
  /// Masal hakkı silinmez; yarın kullanılabilir.
  quotaExhausted,

  /// Masal hakkı kalmadı: ödeme penceresi gösterilir ([StoryGenerationException.credits]).
  noCredits,
}

class StoryGenerationException implements Exception {
  final String message;
  final GenerationFailure kind;

  /// [GenerationFailure.noCredits] için sunucunun bildirdiği güncel haklar (sonraki ücretsiz masal tarihi).
  final CreditsState? credits;

  StoryGenerationException(this.message, {this.kind = GenerationFailure.transient, this.credits});

  /// "Tekrar Dene" düğmesi bu hata için anlamlı mı?
  bool get retryable => kind == GenerationFailure.transient;

  @override
  String toString() => message;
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

/// Masal fonksiyonunu çağıran işlev (testlerde sahtesi verilir).
typedef StoryBackend = Future<Map<String, dynamic>> Function(Map<String, Object> payload);

class StoryService implements PageDrawer {
  StoryService({@visibleForTesting StoryBackend? backend, @visibleForTesting StoryBackend? drawBackend})
      : _backend = backend,
        _drawBackend = drawBackend;

  final StoryBackend? _backend;
  final StoryBackend? _drawBackend;

  /// Tembel: Firebase hazır değilse (ör. desteklenmeyen platform, testler)
  /// nesne oluşturulurken hata fırlamasın.
  FirebaseFunctions get _functions => FirebaseFunctions.instanceFor(region: 'europe-west1');

  /// Telefona kaydedilecek bir resmin en büyük boyutu.
  static const _maxImageBytes = 5 * 1024 * 1024;

  /// Firebase başlatılamadıysa (ör. henüz yapılandırılmamış iOS/macOS) kullanıcıya
  /// anlaşılır bir mesaj ver; kütüphane/profil gibi bölümler yine çalışır.
  void _requireFirebase({bool forReport = false}) {
    if (Firebase.apps.isEmpty) {
      throw StoryGenerationException(
        forReport
            ? 'Bildirim bu cihazda şu an gönderilemiyor. Lütfen daha sonra tekrar deneyin.'
            : 'Masal üretimi bu cihazda henüz kullanılamıyor. Lütfen uygulamayı güncelleyin ya da başka bir cihazda deneyin.',
      );
    }
  }

  /// Backend sadece kimliği olan kullanıcılara cevap veriyor (anonim oturum; bkz. BackendClient).
  Future<void> _ensureSignedIn() async {
    try {
      await BackendClient.ensureSignedIn();
    } on FirebaseAuthException {
      throw StoryGenerationException(
        'Sihirli kitaba bağlanamadık. İnternet bağlantınızı kontrol edip tekrar deneyin.',
      );
    }
  }

  Future<Map<String, dynamic>> _callGenerate(Map<String, Object> payload) async {
    final fake = _backend;
    if (fake != null) return fake(payload);
    return BackendClient.callWithDevice(
      'generateStory',
      payload,
      // Backend'in kendi sınırı 270 sn (bkz. REQUEST_DEADLINE_MS); biraz üstünde bekleyip
      // backend'in hata cevabını almaya şans tanıyoruz.
      timeout: const Duration(seconds: 280),
      // Masal hak düşer: tek kullanımlık App Check jetonu (backend: consumeAppCheckToken).
      limitedUseAppCheckToken: true,
    );
  }

  /// Sunucu bu kodlarla cevap verdiyse masal yazılmadığı KESİNDİR. Diğer hatalarda (bağlantı, süre
  /// aşımı...) masal yazılmış olabilir.
  static const _definitiveErrors = {
    'invalid-argument',
    'failed-precondition',
    'resource-exhausted',
    'unauthenticated',
    'permission-denied',
  };

  /// Ana fonksiyon: backend'i çağırır, gelen resimleri telefona kaydeder ve masalı döndürür.
  Future<GeneratedStory> generateStory(StoryRequest request) async {
    if (_backend == null) {
      _requireFirebase();
      await _ensureSignedIn();
    }

    // Çocuğun adı telefondan çıkmaz: yapay zekâya yer tutucu ad gider (bkz. name_privacy.dart).
    final prepared = buildRequestPayload(request);
    // Ulaşmayan bir masal varsa aynı numara gider: sunucu ikinci kez hak düşmez.
    final requestId = await PendingStoryRequest.begin();

    Future<Never> fail(StoryGenerationException error, {required bool outcomeUnknown}) async {
      await PendingStoryRequest.failed(outcomeUnknown: outcomeUnknown);
      throw error;
    }

    final Map<String, dynamic> data;
    try {
      data = await _callGenerate({...prepared.payload, 'requestId': requestId});
    } on FirebaseFunctionsException catch (e) {
      return fail(_exceptionFor(e), outcomeUnknown: !_definitiveErrors.contains(e.code));
    } on FirebaseAuthException {
      return fail(
        StoryGenerationException('Sihirli kitaba bağlanamadık. İnternet bağlantınızı kontrol edip tekrar deneyin.'),
        outcomeUnknown: false,
      );
    } on DeviceIdentityUnavailable {
      return fail(
        StoryGenerationException(
          'Bu cihaz doğrulanamadı, bu yüzden masal yazılamıyor. Uygulamayı güncelleyip tekrar deneyin.',
          kind: GenerationFailure.changeChoices,
        ),
        outcomeUnknown: false,
      );
    } on SocketException {
      return fail(
        StoryGenerationException('İnternet bağlantısı yok gibi görünüyor. Bağlanıp tekrar deneyin.'),
        outcomeUnknown: true,
      );
    } catch (e) {
      debugPrint('generateStory beklenmeyen hata: $e');
      return fail(
        StoryGenerationException('Masal oluşturulurken bir sorun oluştu. Lütfen tekrar deneyin.'),
        outcomeUnknown: true,
      );
    }

    // Cevap güncel hakları da taşır: menüdeki rozet hemen güncellenir.
    CreditsService.instance.apply(data['credits']);

    final GeneratedStory story;
    try {
      final rawPages = (data['pages'] as List).cast<Map<dynamic, dynamic>>();
      story = storyFromResponse(
        restoreNames(rawPages, prepared.standIn, request.name, echoes: prepared.echoes),
        data['images'],
        requestId: requestId,
      );
    } catch (e) {
      debugPrint('Backend cevabı beklenmedik biçimde: $e');
      return fail(
        StoryGenerationException('Masal hazırlanırken bir sorun oluştu. Lütfen tekrar deneyin.'),
        outcomeUnknown: true,
      );
    }
    await PendingStoryRequest.delivered();
    return story;
  }

  /// Sihirbazın raflarındaki hazır seçeneklerin tamamı.
  static final Set<String> _presetChoices = {
    for (final step in storySteps)
      for (final option in step.options) StoryRequest.clean(option.name),
  };

  /// Sunucunun bir seçim için kabul ettiği en uzun metin (backend validation.js, `cleanText`).
  static const _maxChoiceLength = 40;

  /// Yer tutucu gerçek addan uzun olabilir; seçim sınırı aşarsa sondaki kelimeler bırakılır
  /// (yoksa sunucu isteği "geçersiz alan" diye reddeder).
  static String _limitChoice(String value) {
    if (value.length <= _maxChoiceLength) return value;
    final space = value.lastIndexOf(' ', _maxChoiceLength);
    return value.substring(0, space > 0 ? space : _maxChoiceLength).trimRight();
  }

  /// Backend'e gidecek istek. Çocuğun gerçek adı yerine, aynı ses sınıfından bir yer tutucu ad
  /// gönderilir; ebeveynin yazdığı seçimlerde ad geçiyorsa o da yer tutucuyla değiştirilir.
  @visibleForTesting
  static ({Map<String, Object> payload, String standIn, Set<String> echoes}) buildRequestPayload(StoryRequest request) {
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
    // Yalnızca ebeveynin YAZDIĞI seçimlerde ad aranır. Hazır seçenekler uygulamanın sabit
    // metinleridir, kişisel bilgi taşımaz; değiştirmek onları bozardı (adı Barış olan çocukta
    // "Barış Yap", adı Ada olan çocukta "Issız Ada").
    final hidden = {
      for (final e in fields.entries)
        e.key: _presetChoices.contains(e.value)
            ? e.value
            : _limitChoice(NamePrivacy.hide(e.value, request.name, standIn)),
    };
    return (
      payload: <String, Object>{
        'childName': standIn,
        'childAge': request.age,
        'childGender': request.gender,
        ...hidden,
        // Resim üretilip üretilmeyeceğine sunucu karar verir. Uygulama yalnızca resmi cevabın içinde
        // veri olarak alabildiğini bildirir. `skipImages` bu alanı bilmeyen ESKİ sunucu içindir
        // (yeni sunucu okumaz): güncellenmemiş sunucu resim üretmeye kalkmasın.
        'inlineImages': true,
        'skipImages': true,
      },
      standIn: standIn,
      echoes: NamePrivacy.echoedSuffixes(hidden.values, standIn),
    );
  }

  /// Gelen masal sayfalarında yer tutucu adı telefonda gerçek adla değiştirir.
  @visibleForTesting
  static List<Map<dynamic, dynamic>> restoreNames(
    List<Map<dynamic, dynamic>> pages,
    String standIn,
    String realName, {
    Iterable<String> echoes = const [],
  }) {
    return [
      for (final p in pages)
        {
          ...p,
          if (p['text'] is String) 'text': NamePrivacy.restore(p['text'] as String, standIn, realName, echoes: echoes),
        },
    ];
  }

  /// Backend'in cevabını masala çevirir. [images] resimli masalda resim biletini taşır.
  @visibleForTesting
  static GeneratedStory storyFromResponse(List<Map<dynamic, dynamic>> rawPages, Object? images, {required String requestId}) {
    if (rawPages.isEmpty) throw const FormatException('Masalda sayfa yok');
    final pages = [
      for (final p in rawPages) GeneratedStoryPage(page: p['page'] as int, text: p['text'] as String, imagePath: ''),
    ]..sort((a, b) => a.page.compareTo(b.page));
    final ticket = images is Map ? images['ticket'] : null;
    return GeneratedStory(
      pages: pages,
      imageJob: ticket is String && ticket.isNotEmpty
          ? IllustrationJob(
              id: requestId,
              ticket: ticket,
              createdAt: DateTime.now(),
              usesCard: images is Map && images['card'] == true,
            )
          : null,
    );
  }

  Future<Map<String, dynamic>> _callDraw(Map<String, Object> payload) {
    final fake = _drawBackend;
    if (fake != null) return fake(payload);
    return BackendClient.callWithDevice(
      'drawStoryPage',
      payload,
      // Sunucuda sayfa sınırı 180 sn; biraz üstünde bekleyip sunucunun cevabını almaya şans tanırız.
      timeout: const Duration(seconds: 210),
      limitedUseAppCheckToken: true,
    );
  }

  /// Tek bir sayfanın resmini ister. Hata fırlatmaz: sonuç "geldi", "olmayacak" ya da "sonra dene"dir.
  @override
  Future<PageDrawResult> drawPage({required String ticket, required int page, String? referenceFile}) async {
    final payload = <String, Object>{'ticket': ticket, 'page': page};
    if (referenceFile != null) {
      final reference = await _referenceData(referenceFile);
      // Referans resim telefonda okunamıyorsa karakterleri aynı tutacak bir şey yok.
      if (reference == null) return const PageFailed(ImageIssue.reference);
      payload['reference'] = reference;
    }

    final Map<String, dynamic> data;
    try {
      if (_drawBackend == null) {
        if (Firebase.apps.isEmpty) return const PageRetryLater();
        await BackendClient.ensureSignedIn();
      }
      data = await _callDraw(payload);
    } on FirebaseFunctionsException catch (e) {
      return drawFailureFor(e);
    } catch (e) {
      debugPrint('Resim istenemedi: $e');
      return const PageRetryLater();
    }

    CreditsService.instance.apply(data['credits']);
    final refunded = data['creditRefunded'] == true;
    final image = data['imageData'];
    if (image is! String || image.isEmpty) {
      return PageFailed(ImageIssue.parse(data['reason']), creditRefunded: refunded);
    }
    final fileName = await _saveImage(image, page);
    return fileName == null
        ? PageFailed(ImageIssue.device, creditRefunded: refunded)
        : PageDrawn(fileName, creditRefunded: refunded);
  }

  @visibleForTesting
  static PageDrawResult drawFailureFor(FirebaseFunctionsException e) {
    switch (e.code) {
      case 'aborted':
        return const PageRetryLater(inProgress: true);
      case 'failed-precondition':
        final reason = BackendClient.reasonOf(e);
        return PageFailed(reason == 'expired' ? ImageIssue.expired : ImageIssue.unavailable);
      case 'invalid-argument':
      case 'permission-denied':
        return const PageFailed(ImageIssue.unavailable);
      default:
        // Bağlantı, süre aşımı, doğrulama, sunucu meşgul...
        return const PageRetryLater();
    }
  }

  /// Kayıtlı referans resmi (karakter kartı ya da 1. sayfa) sunucuya geri gönderilecek veri adresine çevirir.
  static Future<String?> _referenceData(String fileName) async {
    try {
      final file = StoryImages.resolve(fileName);
      if (file == null || !await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final type = _imageType(bytes);
      return type == null ? null : 'data:image/$type;base64,${base64Encode(bytes)}';
    } catch (e) {
      debugPrint('Referans resim okunamadı: $e');
      return null;
    }
  }

  /// Baytların başından resim türünü tanır; JPEG ya da PNG değilse null.
  static String? _imageType(List<int> bytes) {
    bool startsWith(List<int> magic) =>
        bytes.length > magic.length && [for (var i = 0; i < magic.length; i++) bytes[i] == magic[i]].every((m) => m);
    if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'jpeg';
    if (startsWith(const [0x89, 0x50, 0x4E, 0x47])) return 'png';
    return null;
  }

  static final _dataUri = RegExp(r'^data:image/(?:jpeg|png);base64,');

  /// "data:image/...;base64," biçimindeki resmi kalıcı klasöre yazar; olmazsa (bozuk veri, dolu
  /// disk, klasör hazır değil) null.
  static Future<String?> _saveImage(String dataUri, int pageNumber) async {
    try {
      final header = _dataUri.matchAsPrefix(dataUri);
      if (header == null) return null;
      final bytes = base64Decode(dataUri.substring(header.end));
      final type = _imageType(bytes);
      if (type == null || bytes.length > _maxImageBytes) return null;
      final fileName = 'story_${DateTime.now().microsecondsSinceEpoch}_page$pageNumber.${type == 'png' ? 'png' : 'jpg'}';
      final file = StoryImages.resolve(fileName);
      if (file == null) return null;
      await file.writeAsBytes(bytes, flush: true);
      return fileName;
    } catch (e) {
      debugPrint('Masal resmi kaydedilemedi: $e');
      return null;
    }
  }

  /// Bildirimle gidebilecek en büyük resim (base64 hâli sunucunun 950.000 karakter sınırında kalır).
  static const maxReportImageBytes = 690000;

  /// Bildirilecek resmi veri adresine çevirir; büyükse küçültür. Hazırlanamazsa null.
  @visibleForTesting
  static Future<String?> reportImageData(Uint8List bytes) async {
    String? encode(Uint8List data) {
      final type = _imageType(data);
      return type == null || data.length > maxReportImageBytes ? null : 'data:image/$type;base64,${base64Encode(data)}';
    }

    final original = encode(bytes);
    if (original != null) return original;
    for (final width in const [768, 512, 384]) {
      try {
        final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
        final frame = await codec.getNextFrame();
        final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        frame.image.dispose();
        codec.dispose();
        final result = png == null ? null : encode(png.buffer.asUint8List());
        if (result != null) return result;
      } catch (e) {
        debugPrint('Bildirim resmi küçültülemedi: $e');
        return null;
      }
    }
    return null;
  }

  /// Sayfaların kayıtlı resimlerini bildirime hazırlar. Okunamayan resim bildirimi engellemez.
  static Future<List<Map<String, Object>>> _reportImages(Map<int, String> imagePaths) async {
    final images = <Map<String, Object>>[];
    for (final e in imagePaths.entries) {
      try {
        final file = StoryImages.resolve(e.value);
        if (file == null || !await file.exists()) continue;
        final data = await reportImageData(await file.readAsBytes());
        if (data != null) images.add({'page': e.key, 'data': data});
      } catch (error) {
        debugPrint('Bildirim resmi okunamadı: $error');
      }
    }
    return images;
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
      case 'aborted':
        // Aynı masal için önceki istek sunucuda hâlâ sürüyor.
        return StoryGenerationException(backendMessage ?? 'Masalınız hâlâ hazırlanıyor. Biraz bekleyip tekrar deneyin.');
      case 'resource-exhausted':
        if (BackendClient.reasonOf(e) == 'no-credits') {
          final details = e.details;
          final credits = details is Map && details['credits'] is Map ? CreditsState.fromMap(details['credits'] as Map) : null;
          if (credits != null) CreditsService.instance.state.value = credits;
          return StoryGenerationException(
            'Masal hakkınız kalmadı.',
            kind: GenerationFailure.noCredits,
            credits: credits,
          );
        }
        // Günlük fren: backend zaten kullanıcıya uygun bir mesaj gönderiyor.
        return StoryGenerationException(
          backendMessage ?? 'Bugün çok masal yazdık. Yarın yeni masallar sizi bekliyor!',
          kind: GenerationFailure.quotaExhausted,
        );
      case 'invalid-argument':
      case 'failed-precondition':
        return StoryGenerationException(
          backendMessage ?? 'Bu seçimlerle masal yazılamadı. Lütfen farklı seçimler deneyin.',
          kind: GenerationFailure.changeChoices,
        );
      case 'unauthenticated':
      case 'permission-denied':
        // Genelde geçici bir oturum/doğrulama sorunudur; uygulamayı yeniden açmak çoğu zaman yeter.
        return StoryGenerationException(
          'Uygulama doğrulanamadı. Uygulamayı kapatıp yeniden açmayı deneyin; sorun sürerse güncel sürümü yükleyin.',
        );
      case 'unavailable':
      case 'deadline-exceeded':
        return StoryGenerationException('Masal ustamız şu an çok meşgul. Lütfen biraz sonra tekrar deneyin.');
      default:
        return StoryGenerationException('Masal oluşturulurken bir sorun oluştu. Lütfen tekrar deneyin.');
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

  /// Uygunsuz bulunan bir masalı backend'e bildirir (Google Play şartı). [imagePaths]: sayfa
  /// numarası → kayıtlı resim; uygunsuz bir resim de incelenebilsin diye resimler de gönderilir.
  Future<void> reportStory({
    required String title,
    required List<String> pages,
    required String reason,
    String childName = '',
    Map<int, String> imagePaths = const {},
  }) async {
    _requireFirebase(forReport: true);
    await _ensureSignedIn();
    try {
      await _functions.httpsCallable('reportStory').call({
        ...buildReportPayload(title: title, pages: pages, reason: reason, childName: childName),
        'images': await _reportImages(imagePaths),
      });
    } on FirebaseFunctionsException catch (e) {
      // Günlük bildirim sınırı dolduysa backend'in anlaşılır mesajını göster.
      if (e.code == 'resource-exhausted' && e.message != null) {
        throw StoryGenerationException(e.message!);
      }
      throw StoryGenerationException('Bildirim gönderilemedi. Lütfen tekrar deneyin.');
    }
  }
}
