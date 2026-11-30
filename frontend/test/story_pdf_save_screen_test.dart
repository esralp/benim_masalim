// "PDF Olarak İndir": masalın sonundaki düğme ve kütüphanede uzun basınca açılan seçenek.
// Yeri, kaydetme penceresi, hatalar, resim bekleme.
import 'dart:async';
import 'dart:io';

import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/library_screen.dart';
import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/presentation/screens/story_save_screen.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:benim_masalim/services/image_notice.dart';
import 'package:benim_masalim/services/story_illustrator.dart';
import 'package:benim_masalim/services/story_pdf.dart';
import 'package:benim_masalim/services/story_pdf_export.dart';
import 'package:benim_masalim/utils/sound_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _request = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız', mekan: 'Kamp');
const _channel = MethodChannel('benim_masalim/files');

List<Map<String, dynamic>> _pages() => [
      for (var i = 1; i <= 4; i++) {'page': i, 'text': 'Sayfa $i metni', 'imagePath': ''},
    ];

/// Resim isteklerini bekletir; test hangi sayfanın ne zaman biteceğine karar verir.
class _Drawer implements PageDrawer {
  final _pending = <int, Completer<PageDrawResult>>{};

  @override
  Future<PageDrawResult> drawPage({required String ticket, required int page, String? referenceFile}) =>
      (_pending[page] = Completer<PageDrawResult>()).future;

  void fail(int page) => _pending.remove(page)?.complete(const PageFailed(ImageIssue.unavailable));
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Gerçek dosya işlemleri (ve resim çözme) sahte zamanda ilerlemez: kısa gerçek beklemelerle bitirilir.
Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 40 && !done(); i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  late List<MethodCall> calls;
  late List<bool> fileExistedAtSave;
  late Future<Object?> Function(MethodCall call) answer;
  late List<StoryPdfInput> built;
  late Directory temp;

  setUpAll(() => SoundHelper.enabled = false);

  setUp(() {
    calls = [];
    fileExistedAtSave = [];
    built = [];
    answer = (_) async => true;
    temp = Directory.systemTemp.createTempSync('pdf_test_');
    StoryPdfExporter.debugTempDirectory = () async => temp;
    StoryPdfExporter.debugBuild = (input) async {
      built.add(input);
      return Uint8List.fromList('%PDF-1.5 deneme'.codeUnits);
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      fileExistedAtSave.add(File((call.arguments as Map)['path'] as String).existsSync());
      return answer(call);
    });
  });

  tearDown(() {
    StoryPdfExporter.debugBuild = null;
    StoryPdfExporter.debugTempDirectory = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    try {
      temp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> open(WidgetTester tester, {StoryIllustration? illustration}) async {
    _phone(tester);
    await tester.pumpWidget(MaterialApp(
      home: StorySaveScreen(request: _request, pages: _pages(), illustration: illustration),
    ));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('düğme yalnızca masalın sonunda, "Masalı Kaydet" ile "Kaydetme" arasında', (tester) async {
    await open(tester);
    final save = tester.getCenter(find.text('Masalı Kaydet')).dy;
    final pdf = tester.getCenter(find.text('PDF Olarak İndir')).dy;
    final discard = tester.getCenter(find.text('Kaydetme')).dy;
    expect(save < pdf && pdf < discard, isTrue);
  });

  testWidgets('basınca PDF hazırlanır; adı masalın adı ve tarih; Android kaydetme penceresine gider', (tester) async {
    await open(tester);
    await tester.tap(find.text('PDF Olarak İndir'));
    await tester.pump();
    expect(find.text('PDF hazırlanıyor...'), findsOneWidget);
    await _pumpUntil(tester, () => find.text('PDF kaydedildi').evaluate().isNotEmpty);

    expect(calls, hasLength(1));
    expect(calls.single.method, 'saveDocument');
    final args = calls.single.arguments as Map;
    expect(args['mimeType'], 'application/pdf');
    expect(args['fileName'], StoryPdf.fileName('Kamp Macerası', DateTime.now()));
    expect((args['fileName'] as String).contains('Ela'), isFalse, reason: 'dosya adında yalnızca masalın adı ve tarih');
    expect(fileExistedAtSave.single, isTrue, reason: 'Android kopyalarken dosya hazır olmalı');
    expect(File(args['path'] as String).existsSync(), isFalse, reason: 'geçici dosya kopyalanınca silinir');

    // PDF'e masalın dört sayfası girer (resimsiz masalda resim yok).
    expect(built.single.title, 'Kamp Macerası');
    expect(built.single.pages.map((p) => p.text), ['Sayfa 1 metni', 'Sayfa 2 metni', 'Sayfa 3 metni', 'Sayfa 4 metni']);
    expect(built.single.pages.every((p) => p.image == null), isTrue);

    expect(find.text('PDF kaydedildi'), findsOneWidget);
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();
    expect(find.text('PDF Olarak İndir'), findsOneWidget, reason: 'masal hâlâ kaydedilebilir / silinebilir');
  });

  testWidgets('kaydetme penceresi kapatılırsa hiçbir şey söylenmez', (tester) async {
    answer = (_) async => false;
    await open(tester);
    await tester.tap(find.text('PDF Olarak İndir'));
    await _pumpUntil(tester, () => calls.isNotEmpty && find.text('PDF Olarak İndir').evaluate().isNotEmpty);
    expect(find.text('PDF kaydedildi'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('PDF Olarak İndir'), findsOneWidget);
  });

  testWidgets('kaydedilemezse anlaşılır mesaj çıkar; teknik hata metni gösterilmez', (tester) async {
    answer = (_) async => throw PlatformException(code: 'WRITE_FAILED', message: 'IOException /storage/emulated/0');
    await open(tester);
    await tester.tap(find.text('PDF Olarak İndir'));
    await _pumpUntil(tester, () => find.textContaining('PDF kaydedilemedi').evaluate().isNotEmpty);
    expect(find.textContaining('PDF kaydedilemedi'), findsOneWidget);
    expect(find.textContaining('IOException'), findsNothing);
    expect(find.textContaining('/storage'), findsNothing);
    expect(find.text('PDF Olarak İndir'), findsOneWidget, reason: 'tekrar denenebilir');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('PDF hazırlanırken "Kaydetme" masalı silmez', (tester) async {
    final gate = Completer<Uint8List>();
    StoryPdfExporter.debugBuild = (_) => gate.future;
    await open(tester);
    await tester.tap(find.text('PDF Olarak İndir'));
    await _pumpUntil(tester, () => find.text('PDF hazırlanıyor...').evaluate().isNotEmpty);
    await tester.tap(find.text('Kaydetme'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StorySaveScreen), findsOneWidget);
    expect(find.text('PDF hazırlanıyor...'), findsOneWidget);

    gate.complete(Uint8List.fromList('%PDF-1.5'.codeUnits));
    await _pumpUntil(tester, () => find.text('PDF kaydedildi').evaluate().isNotEmpty);
    expect(find.text('PDF kaydedildi'), findsOneWidget);
  });

  testWidgets('resimler çizilirken PDF beklenir; resimler bitince düğme kendiliğinden açılır', (tester) async {
    final drawer = _Drawer();
    final illustration = StoryIllustration(
      job: IllustrationJob(id: 'j1', ticket: 'bilet', createdAt: DateTime.now()),
      pageImages: const {1: '', 2: '', 3: '', 4: ''},
      drawer: drawer,
      persist: (_) async {},
      retryDelays: const [Duration.zero, Duration.zero],
      inProgressDelay: Duration.zero,
      maxInProgressWaits: 3,
    );
    await open(tester, illustration: illustration);
    expect(find.text('Resimler çiziliyor...'), findsOneWidget);

    await tester.tap(find.text('Resimler çiziliyor...'));
    await tester.pumpAndSettle();
    expect(find.text('Resimler hâlâ çiziliyor'), findsOneWidget);
    expect(calls, isEmpty, reason: 'eksik resimle PDF yapılmaz');
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();

    // Resimler kesinleşince (burada çizilemediler) PDF resimsiz sayfalarla indirilebilir.
    await tester.runAsync(() async {
      unawaited(illustration.start());
      for (var page = 1; page <= 4; page++) {
        for (var i = 0; i < 20 && !drawer._pending.containsKey(page); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        drawer.fail(page);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await _pumpUntil(tester, () => illustration.isFinished);
    expect(illustration.isFinished, isTrue);
    expect(find.text('PDF Olarak İndir'), findsOneWidget);
  });

  testWidgets('Android dışında düğme yok', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await open(tester);
    expect(find.text('PDF Olarak İndir'), findsNothing);
    expect(find.text('Masalı Kaydet'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  group('kütüphane', () {
    late Directory images;

    setUp(() {
      GlobalState.profiles
        ..clear()
        ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
      GlobalState.activeProfileIndex = 0;
      images = Directory('${temp.path}/images')..createSync();
      StoryImages.debugSetDirectory(images);
    });

    tearDown(() {
      StoryImages.debugSetDirectory(null);
      IllustrationService.debugReset();
    });

    SavedStory story({IllustrationJob? job, String image = ''}) => SavedStory(
          id: '1',
          childId: 'ela',
          childName: 'Ela',
          title: 'Büyük Şato Macerası',
          pages: [
            for (var i = 1; i <= 4; i++) SavedStoryPage(page: i, text: 'Sayfa $i metni', imagePath: i == 1 ? image : ''),
          ],
          createdAt: DateTime(2026, 11, 18),
          imageJob: job,
        );

    Future<void> openLibrary(WidgetTester tester, SavedStory saved) async {
      _phone(tester);
      await tester.runAsync(() => SavedStoriesStore.save(saved));
      await tester.pumpWidget(const MaterialApp(home: LibraryScreen()));
      await _pumpUntil(tester, () => find.text(saved.title).evaluate().isNotEmpty);
    }

    testWidgets('uzun bas → "PDF Olarak İndir": masalın resimleriyle PDF hazırlanır ve kaydedilir', (tester) async {
      // Kart kapağında da gösterildiği için gerçek bir JPEG.
      final jpeg = File('assets/images/arkaplan.jpg').readAsBytesSync();
      File('${images.path}/k1.jpg').writeAsBytesSync(jpeg);
      await openLibrary(tester, story(image: 'k1.jpg'));
      expect(find.text('PDF olarak indirmek ya da silmek için masalın üzerine uzun bas.'), findsOneWidget);

      await tester.longPress(find.text('Büyük Şato Macerası'));
      await tester.pumpAndSettle();
      expect(find.text('Bu masalla ne yapmak istersin?'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);
      expect(find.text('Vazgeç'), findsOneWidget);

      await tester.tap(find.text('PDF Olarak İndir'));
      await tester.pump();
      expect(find.text('PDF hazırlanıyor...'), findsOneWidget, reason: 'beklerken ekranda görünür');
      await _pumpUntil(tester, () => find.text('PDF kaydedildi').evaluate().isNotEmpty);

      final args = calls.single.arguments as Map;
      expect(args['fileName'], StoryPdf.fileName('Büyük Şato Macerası', DateTime.now()));
      expect(built.single.pages.map((p) => p.text), ['Sayfa 1 metni', 'Sayfa 2 metni', 'Sayfa 3 metni', 'Sayfa 4 metni']);
      expect(built.single.pages.first.image, jpeg);
      expect(built.single.pages.skip(1).every((p) => p.image == null), isTrue);
      expect(find.textContaining('Masalı Kaydet'), findsNothing, reason: 'kütüphanedeki masal zaten kayıtlı');

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.text('PDF hazırlanıyor...'), findsNothing);
      expect(find.text('Büyük Şato Macerası'), findsOneWidget, reason: 'masal kütüphanede kalır');
    });

    testWidgets('uzun bas → "Sil" eskisi gibi onay sorar', (tester) async {
      await openLibrary(tester, story());
      await tester.longPress(find.text('Büyük Şato Macerası'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      expect(find.text('Masalı sil'), findsOneWidget);
      expect(calls, isEmpty);
    });

    testWidgets('resimleri hâlâ gelen masalda PDF beklenir, resimler devam eder', (tester) async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      final job = IllustrationJob(id: 'kj', ticket: 'bilet', createdAt: DateTime.now());
      await openLibrary(tester, story(job: job));

      await tester.longPress(find.text('Büyük Şato Macerası'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PDF Olarak İndir'));
      await tester.pumpAndSettle();
      expect(find.text('Resimler hâlâ çiziliyor'), findsOneWidget);
      expect(calls, isEmpty, reason: 'eksik resimle PDF yapılmaz');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      expect(drawer._pending, isNotEmpty, reason: 'resimler çizilmeye devam eder');
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
    });

    testWidgets('Android dışında uzun basınca doğrudan silme sorulur', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await openLibrary(tester, story());
      expect(find.text('Bir masalı silmek için üzerine uzun bas.'), findsOneWidget);
      await tester.longPress(find.text('Büyük Şato Macerası'));
      await tester.pumpAndSettle();
      expect(find.text('Masalı sil'), findsOneWidget);
      expect(find.text('PDF Olarak İndir'), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
