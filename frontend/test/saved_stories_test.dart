import 'dart:convert';
import 'dart:io';

import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

late Directory dataDir;
late Directory imagesDir;

SavedStory story(String id, {String childId = 'ela', List<String> images = const [], DateTime? at}) => SavedStory(
      id: id,
      childId: childId,
      childName: 'Ela',
      title: 'Masal $id',
      pages: [
        for (var i = 0; i < images.length; i++) SavedStoryPage(page: i + 1, text: 'Metin $i', imagePath: images[i]),
        if (images.isEmpty) SavedStoryPage(page: 1, text: 'Metin', imagePath: ''),
      ],
      createdAt: at ?? DateTime(2026, 11, 18, 10),
    );

File imageFile(String name, {DateTime? modified}) {
  final f = File('${imagesDir.path}/$name')..writeAsBytesSync([1, 2, 3]);
  if (modified != null) f.setLastModifiedSync(modified);
  return f;
}

File get storeFile => File('${dataDir.path}/saved_stories.json');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final root = Directory.systemTemp.createTempSync('masal_test_');
    dataDir = Directory('${root.path}/data')..createSync();
    imagesDir = Directory('${root.path}/images')..createSync();
    SavedStoriesStore.useDirectory(dataDir);
    StoryImages.debugSetDirectory(imagesDir);
    addTearDown(() {
      SavedStoriesStore.useDirectory(null);
      StoryImages.debugSetDirectory(null);
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
  });

  group('temel işlemler', () {
    test('kaydet, yükle ve çocuğa göre süz (en yeni en üstte)', () async {
      await SavedStoriesStore.save(story('1', at: DateTime(2026, 1, 1)));
      await SavedStoriesStore.save(story('2', at: DateTime(2026, 3, 1)));
      await SavedStoriesStore.save(story('3', childId: 'can'));

      expect((await SavedStoriesStore.loadAll()).length, 3);
      final ela = await SavedStoriesStore.loadForChild('ela');
      expect(ela.map((s) => s.id), ['2', '1']);
    });

    test('masal ve sayfaları eksiksiz geri okunur', () async {
      await SavedStoriesStore.save(story('1', images: ['a.jpg', 'b.jpg']));
      final loaded = (await SavedStoriesStore.loadAll()).single;
      expect(loaded.title, 'Masal 1');
      expect(loaded.pages.map((p) => p.imagePath), ['a.jpg', 'b.jpg']);
      expect(loaded.coverImagePath, 'a.jpg');
      expect(loaded.createdAt, DateTime(2026, 11, 18, 10));
    });

    test('silince masal ve resim dosyaları gider, diğerleri kalır', () async {
      imageFile('a.jpg');
      imageFile('b.jpg');
      await SavedStoriesStore.save(story('1', images: ['a.jpg']));
      await SavedStoriesStore.save(story('2', images: ['b.jpg']));

      await SavedStoriesStore.delete('1');

      expect((await SavedStoriesStore.loadAll()).map((s) => s.id), ['2']);
      expect(File('${imagesDir.path}/a.jpg').existsSync(), isFalse);
      expect(File('${imagesDir.path}/b.jpg').existsSync(), isTrue);
    });

    test('çocuk silinince tüm masalları ve resimleri gider', () async {
      imageFile('a.jpg');
      imageFile('c.jpg');
      await SavedStoriesStore.save(story('1', images: ['a.jpg']));
      await SavedStoriesStore.save(story('2', childId: 'can', images: ['c.jpg']));

      await SavedStoriesStore.deleteForChild('ela');

      expect((await SavedStoriesStore.loadAll()).map((s) => s.id), ['2']);
      expect(File('${imagesDir.path}/a.jpg').existsSync(), isFalse);
      expect(File('${imagesDir.path}/c.jpg').existsSync(), isTrue);
    });

    test('aynı anda yapılan çok sayıda kayıt birbirini ezmez', () async {
      await Future.wait([for (var i = 0; i < 25; i++) SavedStoriesStore.save(story('$i'))]);
      final ids = (await SavedStoriesStore.loadAll()).map((s) => s.id).toSet();
      expect(ids.length, 25);
    });
  });

  group('eski depodan (SharedPreferences) taşıma', () {
    test('masallar kayıpsız dosyaya taşınır, eski anahtar silinir, bozuk kayıt atlanır', () async {
      SharedPreferences.setMockInitialValues({
        'saved_stories': [
          jsonEncode(story('1', images: ['a.jpg']).toJson()),
          '{bozuk',
          jsonEncode(story('2').toJson()),
        ],
      });

      final loaded = await SavedStoriesStore.loadAll();

      expect(loaded.map((s) => s.id), ['1', '2']);
      expect(storeFile.existsSync(), isTrue);
      expect((await SharedPreferences.getInstance()).containsKey('saved_stories'), isFalse);

      // İkinci yüklemede dosyadan okunur ve aynı sonuç gelir.
      expect((await SavedStoriesStore.loadAll()).map((s) => s.id), ['1', '2']);
    });

    test('eski depo yoksa boş başlar', () async {
      expect(await SavedStoriesStore.loadAll(), isEmpty);
    });
  });

  group('dayanıklılık', () {
    test('tek bir okunamayan kayıt diğer masalları gizlemez', () async {
      await SavedStoriesStore.save(story('1'));
      final raw = jsonDecode(storeFile.readAsStringSync()) as List;
      raw.add({'id': 'eksik-alanlar'}); // başlık, sayfalar vb. yok
      storeFile.writeAsStringSync(jsonEncode(raw));

      expect((await SavedStoriesStore.loadAll()).map((s) => s.id), ['1']);
    });

    test('silme işlemi okunamayan kayda DOKUNMAZ (veri kaybı olmasın)', () async {
      await SavedStoriesStore.save(story('1'));
      await SavedStoriesStore.save(story('2'));
      final raw = jsonDecode(storeFile.readAsStringSync()) as List;
      raw.add({'id': 'bozuk-kayit'});
      storeFile.writeAsStringSync(jsonEncode(raw));

      await SavedStoriesStore.delete('1');

      final after = jsonDecode(storeFile.readAsStringSync()) as List;
      expect(after.map((e) => (e as Map)['id']), ['2', 'bozuk-kayit']);
    });

    test('dosya tamamen bozuksa uygulama çalışır, yedek alınır, sonraki kayıt yine yapılır', () async {
      storeFile.writeAsStringSync('bu json değil {{{');

      expect(await SavedStoriesStore.loadAll(), isEmpty);
      expect(File('${storeFile.path}.bozuk').existsSync(), isTrue);

      await SavedStoriesStore.save(story('1'));
      expect((await SavedStoriesStore.loadAll()).map((s) => s.id), ['1']);
    });
  });

  group('yetim resim temizliği', () {
    final old = DateTime.now().subtract(const Duration(days: 3));

    test('hiçbir masala bağlı olmayan ESKİ resimleri siler; bağlı olanı korur', () async {
      imageFile('kayitli.jpg', modified: old);
      imageFile('yetim.jpg', modified: old);
      await SavedStoriesStore.save(story('1', images: ['kayitli.jpg']));

      final deleted = await SavedStoriesStore.cleanupOrphanImages();

      expect(deleted, 1);
      expect(File('${imagesDir.path}/kayitli.jpg').existsSync(), isTrue);
      expect(File('${imagesDir.path}/yetim.jpg').existsSync(), isFalse);
    });

    test('yeni oluşturulmuş (henüz kaydedilmemiş olabilecek) resme dokunmaz', () async {
      imageFile('yeni.jpg'); // şimdi oluşturuldu
      expect(await SavedStoriesStore.cleanupOrphanImages(), 0);
      expect(File('${imagesDir.path}/yeni.jpg').existsSync(), isTrue);
    });

    test('okunamayan kaydın resmini de korur (ham veriden tarar)', () async {
      imageFile('bozuk-kaydin.jpg', modified: old);
      await SavedStoriesStore.save(story('1'));
      final raw = jsonDecode(storeFile.readAsStringSync()) as List;
      raw.add({
        'id': 'bozuk',
        'pages': [
          {'imagePath': 'bozuk-kaydin.jpg'}
        ],
      });
      storeFile.writeAsStringSync(jsonEncode(raw));

      await SavedStoriesStore.cleanupOrphanImages();
      expect(File('${imagesDir.path}/bozuk-kaydin.jpg').existsSync(), isTrue);
    });

    test('kayıt dosyası bozuksa HİÇBİR resim silinmez', () async {
      imageFile('a.jpg', modified: old);
      storeFile.writeAsStringSync('bozuk {{{');

      expect(await SavedStoriesStore.cleanupOrphanImages(), 0);
      expect(File('${imagesDir.path}/a.jpg').existsSync(), isTrue);
    });

    test('eski kayıtlardaki tam yollu imagePath de dosya adıyla eşleşir', () async {
      imageFile('x.jpg', modified: old);
      await SavedStoriesStore.save(story('1', images: ['/data/user/0/eski/yol/story_images/x.jpg']));
      expect(await SavedStoriesStore.cleanupOrphanImages(), 0);
      expect(File('${imagesDir.path}/x.jpg').existsSync(), isTrue);
    });
  });
}
