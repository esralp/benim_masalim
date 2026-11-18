// flutter_story_service.dart
//
// Backend'deki (Firebase Cloud Functions) `generateStory` fonksiyonunu çağırır,
// dönen sayfa metinlerini ve görsel URL'lerini alır, görselleri cihaza indirip
// kalıcı bir klasöre kaydeder ve dosya adlarıyla birlikte döndürür.

import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../presentation/screens/story_request.dart';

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

class StoryGenerationException implements Exception {
  final String message;
  StoryGenerationException(this.message);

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

class StoryService {
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');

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

  /// Ana fonksiyon: backend'i çağırır, görselleri indirir, sayfa listesini
  /// döndürür. Bu listeyi Kütüphane'ye kaydedebilirsin.
  Future<List<GeneratedStoryPage>> generateStory(StoryRequest request) async {
    await _ensureSignedIn();

    final HttpsCallableResult<Map<String, dynamic>> result;
    try {
      final callable = _functions.httpsCallable(
        'generateStory',
        options: HttpsCallableOptions(
          // Backend'de metin + 4 görsel üretimi birkaç dakika sürebiliyor,
          // bu yüzden backend'deki 300s'lik zaman aşımına yakın bir süre veriyoruz.
          timeout: const Duration(seconds: 280),
        ),
      );

      result = await callable.call<Map<String, dynamic>>({
        'childName': request.name,
        'childAge': request.age,
        'childGender': request.gender,
        'tema': StoryRequest.clean(request.tema),
        'mekan': StoryRequest.clean(request.mekan),
        'gorev': StoryRequest.clean(request.gorev),
        'ders': StoryRequest.clean(request.ders),
        'ton': StoryRequest.clean(request.ton),
        'mevsim': StoryRequest.clean(request.mevsim),
        'dostKarakter': StoryRequest.clean(request.dostKarakter),
        'skipImages': !kImagesEnabled,
      });
    } on FirebaseFunctionsException catch (e) {
      throw StoryGenerationException(_friendlyMessage(e));
    } on SocketException {
      throw StoryGenerationException(
        'İnternet bağlantısı yok gibi görünüyor. Bağlanıp tekrar dene.',
      );
    }

    final rawPages = (result.data['pages'] as List).cast<Map<dynamic, dynamic>>();

    // Görselleri paralel indir, cihaza kaydet
    final pages = await Future.wait(rawPages.map((p) async {
      final pageNumber = p['page'] as int;
      final imageUrl = p['imageUrl'] as String?;
      final fileName = (imageUrl == null || imageUrl.isEmpty)
          ? ''
          : await _downloadAndSaveImage(imageUrl, pageNumber);

      return GeneratedStoryPage(
        page: pageNumber,
        text: p['text'] as String,
        imagePath: fileName,
      );
    }));

    pages.sort((a, b) => a.page.compareTo(b.page));
    return pages;
  }

  /// Backend'in hata koduna göre çocuğun/ebeveynin anlayacağı bir mesaj seçer.
  String _friendlyMessage(FirebaseFunctionsException e) {
    switch (e.code) {
      case 'resource-exhausted':
      case 'invalid-argument':
      case 'failed-precondition':
        // Bu kodlarda backend zaten kullanıcıya uygun bir mesaj gönderiyor.
        return e.message ?? 'Masal oluşturulamadı.';
      case 'unauthenticated':
      case 'permission-denied':
        return 'Uygulama doğrulanamadı. Lütfen uygulamayı Play Store\'dan güncelleyip tekrar dene.';
      case 'unavailable':
      case 'deadline-exceeded':
        return 'Masal ustamız şu an çok meşgul. Lütfen biraz sonra tekrar dene.';
      default:
        return 'Masal oluşturulurken bir sorun oluştu. Lütfen tekrar dene.';
    }
  }

  /// Verilen URL'deki görseli indirir, uygulamanın kalıcı belgeler
  /// klasörüne kaydeder (cache değil, silinmesin diye) ve dosya adını döner.
  Future<String> _downloadAndSaveImage(String url, int pageNumber) async {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw StoryGenerationException('$pageNumber. sayfa görseli indirilemedi.');
    }

    final fileName = 'story_${DateTime.now().millisecondsSinceEpoch}_page$pageNumber.jpg';
    final file = StoryImages.resolve(fileName)!;
    await file.writeAsBytes(response.bodyBytes);
    return fileName;
  }

  /// Uygunsuz bulunan bir masalı backend'e bildirir (Google Play şartı).
  Future<void> reportStory({
    required String title,
    required List<String> pages,
    required String reason,
  }) async {
    await _ensureSignedIn();
    try {
      await _functions.httpsCallable('reportStory').call({
        'title': title,
        'pages': pages,
        'reason': reason,
      });
    } on FirebaseFunctionsException {
      throw StoryGenerationException('Bildirim gönderilemedi. Lütfen tekrar dene.');
    }
  }
}
