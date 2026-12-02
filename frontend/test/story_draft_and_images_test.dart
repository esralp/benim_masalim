// Resmi gelmeyen masalın açıklama penceresi ve kaydedilmemiş masalın (taslak) kaybolmaması.
import 'dart:io';

import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/loading_animation_screen.dart';
import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:benim_masalim/presentation/screens/story_draft_store.dart';
import 'package:benim_masalim/presentation/screens/story_reading_screen.dart';
import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/presentation/widgets/magic_dialog.dart';
import 'package:benim_masalim/presentation/widgets/missing_images_dialog.dart';
import 'package:benim_masalim/services/credits_service.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:benim_masalim/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _request = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız', tema: 'Orman', mekan: 'Kamp');

const _timeoutNotice = ImageNotice(
  missing: {2: ImageIssue.timeout, 3: ImageIssue.timeout, 4: ImageIssue.filtered},
  creditRefunded: true,
);

List<Map<String, dynamic>> _pages() => [
      for (var i = 1; i <= 4; i++) {'page': i, 'text': 'Sayfa $i metni', 'imagePath': ''},
    ];

StoryDraft _draft({String childId = 'ela', String image = '', ImageNotice notice = ImageNotice.none}) => StoryDraft(
      request: StoryRequest(childId: childId, name: 'Ela', age: 6, gender: 'kız', mekan: 'Kamp'),
      pages: [SavedStoryPage(page: 1, text: 'Taslak metni', imagePath: image)],
      notice: notice,
    );

void _phone(WidgetTester tester, [Size size = const Size(390, 844), double textScale = 1]) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Sonsuz animasyonlu ekranlarda pumpAndSettle bitmez.
Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _openReading(WidgetTester tester, ImageNotice notice) async {
  await tester.pumpWidget(MaterialApp(
    home: StoryReadingScreen(request: _request, pages: _pages(), imageNotice: notice),
  ));
  await _flush(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory images;

  setUp(() {
    SoundHelper.enabled = false;
    CreditsService.instance.debugReset();
    GlobalState.profiles
      ..clear()
      ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
    GlobalState.activeProfileIndex = 0;
    images = Directory.systemTemp.createTempSync('masal_draft_images_');
    StoryImages.debugSetDirectory(images);
    addTearDown(() {
      StoryImages.debugSetDirectory(null);
      try {
        images.deleteSync(recursive: true);
      } catch (_) {}
    });
  });

  group('resim açıklama penceresi', () {
    test('sayfa listesi Türkçe yazılır', () {
      expect(MissingImagesDialog.pagesLabel([2]), '2. sayfa');
      expect(MissingImagesDialog.pagesLabel([2, 3]), '2. ve 3. sayfalar');
      expect(MissingImagesDialog.pagesLabel([1, 3, 4]), '1., 3. ve 4. sayfalar');
    });

    test('her sebebin sunucudaki kodla aynı adı var', () {
      final source = File('../backend/functions/images.js').readAsStringSync();
      final block = source.substring(source.indexOf('const REASONS'), source.indexOf('function requestBody'));
      final server = RegExp(r'[A-Z]+: "([a-z]+)"').allMatches(block).map((m) => m.group(1)).toSet();
      const phoneOnly = {ImageIssue.reference, ImageIssue.device, ImageIssue.expired};
      expect(server, ImageIssue.values.where((v) => !phoneOnly.contains(v)).map((v) => v.name).toSet());
    });

    testWidgets('masal açılınca bir kez çıkar: sayfalar sebebe göre gruplanır, hak iadesi yazar', (tester) async {
      _phone(tester);
      await _openReading(tester, _timeoutNotice);

      expect(find.byType(MagicDialog), findsOneWidget, reason: 'uygulamanın popup tasarımı');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Bazı resimler gelemedi 🎨'), findsOneWidget);
      expect(find.text('2. ve 3. sayfalar'), findsOneWidget);
      expect(find.text(ImageIssue.timeout.explanation), findsOneWidget);
      expect(find.text('4. sayfa'), findsOneWidget);
      expect(find.text(ImageIssue.filtered.explanation), findsOneWidget);
      expect(find.textContaining('masal hakkı geri verildi'), findsOneWidget);

      await tester.tap(find.text('Masalı oku'));
      await _flush(tester);
      expect(find.byType(MagicDialog), findsNothing);
      expect(find.text('Sayfa 1 metni'), findsOneWidget, reason: 'masal okunabilir');
      expect(find.text('Resim neden yok?'), findsNothing, reason: '1. sayfanın eksiği bildirilmedi');
    });

    testWidgets('resimsiz sayfadaki "Resim neden yok?" yalnızca o sayfanın sebebini açar', (tester) async {
      _phone(tester);
      await _openReading(tester, _timeoutNotice);
      await tester.tap(find.text('Masalı oku'));
      await _flush(tester);

      await tester.tap(find.bySemanticsLabel('Sonraki sayfa'));
      await _flush(tester);
      expect(find.byType(MagicDialog), findsNothing, reason: 'sayfa değişince kendiliğinden açılmaz');
      await tester.tap(find.text('Resim neden yok?'));
      await _flush(tester);

      expect(find.text('Bu sayfanın resmi yok 🎨'), findsOneWidget);
      expect(find.text('2. sayfa'), findsOneWidget);
      expect(find.text(ImageIssue.timeout.explanation), findsOneWidget);
      expect(find.text(ImageIssue.filtered.explanation), findsNothing);
      await tester.tap(find.text('Tamam'));
      await _flush(tester);
      expect(find.byType(MagicDialog), findsNothing);
    });

    testWidgets('hepsi gelmediyse başlık değişir; hak geri VERİLMEDİYSE "verildi" demez', (tester) async {
      _phone(tester);
      await _openReading(
        tester,
        const ImageNotice(missing: {
          1: ImageIssue.unavailable,
          2: ImageIssue.reference,
          3: ImageIssue.reference,
          4: ImageIssue.reference,
        }),
      );
      expect(find.text('Resimler gelemedi 🎨'), findsOneWidget);
      expect(find.text('2., 3. ve 4. sayfalar'), findsOneWidget);
      expect(find.textContaining('geri verildi'), findsNothing);
      expect(find.textContaining('developer@albatixsoft.com'), findsOneWidget);
    });

    testWidgets('yalnızca telefona kaydedilemeyen resimde iade ya da destek sözü yok', (tester) async {
      _phone(tester);
      await _openReading(tester, const ImageNotice(missing: {1: ImageIssue.device}));
      expect(find.text(ImageIssue.device.explanation), findsOneWidget);
      expect(find.textContaining('geri verildi'), findsNothing);
      expect(find.textContaining('developer@albatixsoft.com'), findsNothing);
    });

    testWidgets('eksik yoksa pencere ve düğme çıkmaz', (tester) async {
      _phone(tester);
      await _openReading(tester, ImageNotice.none);
      expect(find.byType(MagicDialog), findsNothing);
      expect(find.text('Resim neden yok?'), findsNothing);
    });

    testWidgets('küçük ekranda ve büyük yazıda dört ayrı sebep de taşmaz', (tester) async {
      _phone(tester, const Size(320, 568), 1.4);
      await _openReading(
        tester,
        const ImageNotice(
          creditRefunded: true,
          missing: {1: ImageIssue.timeout, 2: ImageIssue.unavailable, 3: ImageIssue.filtered, 4: ImageIssue.device},
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Masalı oku'));
      await _flush(tester);
      expect(tester.takeException(), isNull, reason: 'okuma ekranındaki "Resim neden yok?" de sığmalı');
      expect(find.text('Resim neden yok?'), findsOneWidget);
    });
  });

  group('taslak deposu', () {
    test('seçimler, sayfalar ve resim bilgisi aynen geri okunur', () async {
      await StoryDraftStore.save(_draft(image: 'a.jpg', notice: _timeoutNotice));
      final back = (await StoryDraftStore.load())!;
      expect(back.request.title, 'Kamp Macerası');
      expect(back.pages.single.text, 'Taslak metni');
      expect(back.pages.single.imagePath, 'a.jpg');
      expect(back.notice.missing, _timeoutNotice.missing);
      expect(back.notice.creditRefunded, isTrue);
    });

    test('"sil" bitmeden gelen "oku" eski taslağı görmez', () async {
      await StoryDraftStore.save(_draft());
      final clearing = StoryDraftStore.clear();
      expect(await StoryDraftStore.load(), isNull);
      await clearing;
    });

    test('taslağın resmi yetim resim temizliğinde SİLİNMEZ; taslak gidince silinebilir', () async {
      final kept = File('${images.path}/taslak.jpg')..writeAsBytesSync([1]);
      final orphan = File('${images.path}/yetim.jpg')..writeAsBytesSync([1]);
      await StoryDraftStore.save(_draft(image: 'taslak.jpg'));

      await SavedStoriesStore.cleanupOrphanImages(minAge: Duration.zero - const Duration(minutes: 1));
      expect(kept.existsSync(), isTrue);
      expect(orphan.existsSync(), isFalse);
    });

    test('bozuk taslak: okuma null döner ve temizlik HİÇBİR resmi silmez', () async {
      final image = File('${images.path}/x.jpg')..writeAsBytesSync([1]);
      File('${(await SavedStoriesStore.directory()).path}/draft_story.json').writeAsStringSync('{bozuk');
      expect(await StoryDraftStore.load(), isNull);
      expect(await SavedStoriesStore.cleanupOrphanImages(minAge: Duration.zero - const Duration(minutes: 1)), 0);
      expect(image.existsSync(), isTrue);
    });

    test('profil silinince yalnızca o çocuğun taslağı ve resmi silinir', () async {
      final image = File('${images.path}/t.jpg')..writeAsBytesSync([1]);
      await StoryDraftStore.save(_draft(image: 't.jpg'));
      await StoryDraftStore.clearForChild('baska');
      expect(await StoryDraftStore.load(), isNotNull);
      await StoryDraftStore.clearForChild('ela');
      expect(await StoryDraftStore.load(), isNull);
      expect(image.existsSync(), isFalse);
    });

    test('taslak dosyası Android bulut yedeğine girmez', () {
      final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync() +
          File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync();
      expect(rules, isNot(contains('draft_story')));
    });
  });

  group('ana menü bekleyen masalı sunar', () {
    Future<void> openMenu(WidgetTester tester, StoryDraft draft) async {
      _phone(tester);
      SharedPreferences.setMockInitialValues({'parental_notice_v6_accepted': true});
      await tester.runAsync(() => StoryDraftStore.save(draft));
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await _flush(tester);
    }

    testWidgets('"Oku": masal resim açıklamasıyla birlikte açılır; taslak okunurken durur', (tester) async {
      await openMenu(tester, _draft(notice: const ImageNotice(missing: {1: ImageIssue.timeout}, creditRefunded: true)));
      expect(find.text('Bir masalınız sizi bekliyor ✨'), findsOneWidget);
      expect(find.textContaining('Kamp Macerası'), findsOneWidget);

      await tester.tap(find.text('Oku'));
      await _flush(tester);
      await _flush(tester);
      expect(find.byType(StoryReadingScreen), findsOneWidget);
      expect(find.byType(MissingImagesDialog), findsOneWidget);
      expect(await tester.runAsync(StoryDraftStore.load), isNotNull);
    });

    testWidgets('"Sonra" taslağı korur; "Maceramı Başlat" yeni masaldan ÖNCE yine sorar', (tester) async {
      await openMenu(tester, _draft());
      await tester.tap(find.text('Sonra'));
      await _flush(tester);
      expect(find.byType(MagicDialog), findsNothing);

      await tester.tap(find.text('Maceramı Başlat'));
      await _flush(tester);
      expect(find.text('Bir masalınız sizi bekliyor ✨'), findsOneWidget);
      await tester.tap(find.text('Sonra'));
      await _flush(tester);
      expect(find.text('Temanızı Seçin!'), findsNothing, reason: 'taslak çözülmeden yeni masal başlamaz');
      expect(await tester.runAsync(StoryDraftStore.load), isNotNull);
    });

    testWidgets('silme bir kez daha sorulur; onaylanınca taslak ve resmi gider', (tester) async {
      final image = File('${images.path}/s.jpg')..writeAsBytesSync([1]);
      await openMenu(tester, _draft(image: 's.jpg'));
      await tester.tap(find.text('Masalı sil'));
      await _flush(tester);
      expect(find.text('Masal silinsin mi?'), findsOneWidget);
      expect(image.existsSync(), isTrue, reason: 'onaydan önce silinmez');

      await tester.tap(find.text('Sil'));
      await _flush(tester);
      for (var i = 0; i < 50 && image.existsSync(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(image.existsSync(), isFalse);
      expect(await tester.runAsync(StoryDraftStore.load), isNull);
    });

    testWidgets('silinmiş profilin taslağı sorulmaz', (tester) async {
      await openMenu(tester, _draft(childId: 'silinmis'));
      expect(find.byType(MagicDialog), findsNothing);
    });
  });
}
