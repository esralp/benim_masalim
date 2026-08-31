// flutter_story_service.dart
//
// Backend'deki (Firebase Cloud Functions) `generateStory` fonksiyonunu çağırır,
// dönen sayfa metinlerini ve görsel URL'lerini alır, görselleri cihaza indirip
// kalıcı bir klasöre kaydeder ve yerel dosya yollarıyla birlikte döndürür.

import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../presentation/screens/story_request.dart';

/// Backend'den dönen, görseli cihaza indirilmiş tek bir masal sayfası.
class GeneratedStoryPage {
  final int page;
  final String text;
  final String imagePath; // cihazda kaydedilen görselin yolu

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

class StoryService {
  final _functions = FirebaseFunctions.instanceFor(region: 'europe-west1');

  /// Ana fonksiyon: backend'i çağırır, görselleri indirir, yerel yollarla
  /// birlikte sayfa listesini döndürür. Bu listeyi Kütüphane'ye kaydedebilirsin.
  Future<List<GeneratedStoryPage>> generateStory(StoryRequest request) async {
    try {
      final callable = _functions.httpsCallable(
        'generateStory',
        options: HttpsCallableOptions(
          // Backend'de metin + 4 görsel üretimi birkaç dakika sürebiliyor,
          // bu yüzden backend'deki 300s'lik zaman aşımına yakın bir süre veriyoruz.
          timeout: const Duration(seconds: 280),
        ),
      );

      final result = await callable.call<Map<String, dynamic>>({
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
      });

      final rawPages = (result.data['pages'] as List).cast<Map<dynamic, dynamic>>();

      // Görselleri paralel indir, cihaza kaydet
      final pages = await Future.wait(rawPages.map((p) async {
        final pageNumber = p['page'] as int;
        final text = p['text'] as String;
        final imageUrl = p['imageUrl'] as String;

        final localPath = await _downloadAndSaveImage(imageUrl, pageNumber);

        return GeneratedStoryPage(
          page: pageNumber,
          text: text,
          imagePath: localPath,
        );
      }));

      pages.sort((a, b) => a.page.compareTo(b.page));
      return pages;
    } on FirebaseFunctionsException catch (e) {
      // Kullanıcıya gösterilebilecek anlaşılır hata mesajı
      throw StoryGenerationException(
        e.message ?? 'Masal oluşturulurken bir sorun oluştu.',
      );
    }
  }

  /// Verilen URL'deki görseli indirir, uygulamanın kalıcı belgeler
  /// klasörüne kaydeder (cache değil - silinmesin diye).
  Future<String> _downloadAndSaveImage(String url, int pageNumber) async {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw StoryGenerationException('$pageNumber. sayfa görseli indirilemedi.');
    }

    final dir = await getApplicationDocumentsDirectory();
    final storiesDir = Directory('${dir.path}/story_images');
    if (!await storiesDir.exists()) {
      await storiesDir.create(recursive: true);
    }

    final fileName =
        'story_${DateTime.now().millisecondsSinceEpoch}_page$pageNumber.jpg';
    final file = File('${storiesDir.path}/$fileName');
    await file.writeAsBytes(response.bodyBytes);

    return file.path;
  }
}
