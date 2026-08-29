// flutter_story_service.dart
//
// Bu dosyayı projenin lib/services/ klasörüne kopyala.
//
// Gereken paketler (pubspec.yaml'a ekle):
//   cloud_functions: ^5.1.0
//   firebase_core: ^3.6.0
//   http: ^1.2.0
//   path_provider: ^2.1.0
//
// Not: Firebase kullanmak için önce `flutterfire configure` komutunu
// çalıştırıp projenle Firebase'i bağlaman gerekiyor.

import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Backend'den dönen tek bir masal sayfası.
class GeneratedStoryPage {
  final int page;
  final String text;
  final String localImagePath; // cihazda kaydedilen görselin yolu

  GeneratedStoryPage({
    required this.page,
    required this.text,
    required this.localImagePath,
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
  /// birlikte sayfa listesini döndürür. Bu listeyi Hive'a kaydedebilirsin.
  Future<List<GeneratedStoryPage>> generateStory({
    required String childName,
    required int childAge,
    required String childGender,
    required String mekan,
    required String gorev,
    required String ders,
    required String ton,
    required String mevsim,
    required String dostKarakter,
  }) async {
    try {
      final callable = _functions.httpsCallable(
        'generateStory',
        options: HttpsCallableOptions(
          timeout: const Duration(seconds: 90),
        ),
      );

      final result = await callable.call<Map<String, dynamic>>({
        'childName': childName,
        'childAge': childAge,
        'childGender': childGender,
        'mekan': mekan,
        'gorev': gorev,
        'ders': ders,
        'ton': ton,
        'mevsim': mevsim,
        'dostKarakter': dostKarakter,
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
          localImagePath: localPath,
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

// ---------------------------------------------------------------------
// KULLANIM ÖRNEĞİ (bir StatefulWidget içinde):
// ---------------------------------------------------------------------
//
// final storyService = StoryService();
//
// Future<void> _createStory() async {
//   setState(() => _isLoading = true);
//   try {
//     final pages = await storyService.generateStory(
//       childName: 'Ela',
//       childAge: 6,
//       childGender: 'kız',
//       mekan: 'Büyülü Orman',
//       gorev: 'Kayıp bir yıldızı bulma',
//       ders: 'Cesaret',
//       ton: 'Macera dolu',
//       mevsim: 'Yıldızlı gece',
//       dostKarakter: 'Konuşan bir tilki',
//     );
//     // pages listesini Hive'a kaydet, masal sunumu ekranına geç
//   } on StoryGenerationException catch (e) {
//     // e.message'ı kullanıcıya göster (örn. bir SnackBar ile)
//   } finally {
//     setState(() => _isLoading = false);
//   }
// }
