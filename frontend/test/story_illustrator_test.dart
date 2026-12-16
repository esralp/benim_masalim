// Resimlerin sayfa sayfa gelmesi: sıra, masalın açılışı, yarıda kalma, kaydetme ve ekran.
import 'dart:async';
import 'dart:io';

import 'package:senin_masalin/presentation/screens/generating_story_screen.dart';
import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/saved_stories.dart';
import 'package:senin_masalin/presentation/screens/story_draft_store.dart';
import 'package:senin_masalin/presentation/screens/story_reading_screen.dart';
import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:senin_masalin/presentation/widgets/drawing_image_placeholder.dart';
import 'package:senin_masalin/presentation/widgets/missing_images_dialog.dart';
import 'package:senin_masalin/services/flutter_story_service.dart';
import 'package:senin_masalin/services/story_illustrator.dart';
import 'package:senin_masalin/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _request = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız', mekan: 'Kamp');

/// İstekleri bekletir; test hangi sayfanın ne zaman ve nasıl biteceğine karar verir.
class _Drawer implements PageDrawer {
  /// İstek sırası (sayfa numaraları).
  final calls = <int>[];
  final references = <int, String?>{};
  final _pending = <int, Completer<PageDrawResult>>{};

  @override
  Future<PageDrawResult> drawPage({required String ticket, required int page, String? referenceFile}) {
    calls.add(page);
    references[page] = referenceFile;
    return (_pending[page] = Completer<PageDrawResult>()).future;
  }

  void finish(int page, [PageDrawResult? result]) => _pending.remove(page)!.complete(result ?? PageDrawn('p$page.jpg'));
}

IllustrationJob _job({String id = 'j1', DateTime? createdAt}) =>
    IllustrationJob(id: id, ticket: 'bilet', createdAt: createdAt ?? DateTime.now());

const _empty = {1: '', 2: '', 3: '', 4: ''};

StoryIllustration _illustration(
  _Drawer drawer, {
  IllustrationJob? job,
  Map<int, String> pages = _empty,
  List<StoryIllustration>? persisted,
  List<Duration> retryDelays = const [Duration.zero, Duration.zero],
}) =>
    StoryIllustration(
      job: job ?? _job(),
      pageImages: pages,
      drawer: drawer,
      persist: (i) async => persisted?.add(i),
      retryDelays: retryDelays,
      inProgressDelay: Duration.zero,
      maxInProgressWaits: 3,
    );

/// Bekleyen mikro görevlerin ve sıfır süreli beklemelerin çalışmasını sağlar.
Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 20));

/// Dosya silinmesi gerçek disk işidir: yoğun makinede [_settle] yetmeyebilir (en fazla 2 sn beklenir).
Future<void> _untilDeleted(File file) async {
  for (var i = 0; i < 200 && file.existsSync(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void _phone(WidgetTester tester, [Size size = const Size(390, 844), double textScale = 1]) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

List<Map<String, dynamic>> _pageMaps() => [
      for (var i = 1; i <= 4; i++) {'page': i, 'text': 'Sayfa $i metni', 'imagePath': ''},
    ];

class _FakeService extends StoryService {
  _FakeService(this.story, this.drawer);

  final GeneratedStory story;
  final _Drawer drawer;

  @override
  Future<GeneratedStory> generateStory(StoryRequest request) async => story;

  @override
  Future<PageDrawResult> drawPage({required String ticket, required int page, String? referenceFile}) =>
      drawer.drawPage(ticket: ticket, page: page, referenceFile: referenceFile);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory images;

  setUp(() {
    SoundHelper.enabled = false;
    IllustrationService.debugReset();
    GlobalState.profiles
      ..clear()
      ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
    GlobalState.activeProfileIndex = 0;
    images = Directory.systemTemp.createTempSync('masal_illustrator_');
    StoryImages.debugSetDirectory(images);
    addTearDown(() {
      IllustrationService.debugReset();
      StoryImages.debugSetDirectory(null);
      try {
        images.deleteSync(recursive: true);
      } catch (_) {}
    });
  });

  group('sıra', () {
    test('önce YALNIZCA 1. sayfa; gelince 2, 3, 4 beklemeden istenir (2 önce), 1. resim referans verilir', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer);
      unawaited(illustration.start());
      await _settle();
      expect(drawer.calls, [1]);
      expect(illustration.phaseOf(1), PageImagePhase.drawing);
      expect(illustration.phaseOf(2), PageImagePhase.waiting);

      drawer.finish(1);
      await _settle();
      expect(drawer.calls, [1, 2, 3, 4], reason: 'sayfa çevrilmesi beklenmez');
      expect(drawer.references, {1: null, 2: 'p1.jpg', 3: 'p1.jpg', 4: 'p1.jpg'});
    });

    test('masal 1 ve 2 belli olunca açılabilir; 3 ve 4 beklenmez', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer);
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1);
      await _settle();
      expect(illustration.openingPagesSettled, isFalse);
      drawer.finish(2);
      await _settle();
      expect(illustration.openingPagesSettled, isTrue);
      expect(illustration.isFinished, isFalse);
      drawer
        ..finish(4)
        ..finish(3);
      await _settle();
      expect(illustration.isFinished, isTrue);
      expect(illustration.files, {1: 'p1.jpg', 2: 'p2.jpg', 3: 'p3.jpg', 4: 'p4.jpg'});
    });

    test('yavaş resim hata sayılmaz: sonuç gelene kadar beklenir, ikinci istek gitmez', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer);
      unawaited(illustration.start());
      unawaited(illustration.start()); // ekran yeniden açılsa da ikinci sıra yok
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(drawer.calls, [1]);
      expect(illustration.notice.isEmpty, isTrue);
    });

    test('1. resim çizilemezse diğerleri istenmez; sebepleri "reference"', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer);
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1, const PageFailed(ImageIssue.unavailable, creditRefunded: true));
      await _settle();
      expect(drawer.calls, [1]);
      expect(illustration.notice.missing, {
        1: ImageIssue.unavailable,
        2: ImageIssue.reference,
        3: ImageIssue.reference,
        4: ImageIssue.reference,
      });
      expect(illustration.notice.creditRefunded, isTrue);
      expect(illustration.isFinished, isTrue);
    });

    test('bir sayfa çizilemezse diğerleri gelmeye devam eder; iade bilgisi korunur', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer);
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1);
      await _settle();
      drawer
        ..finish(3, const PageFailed(ImageIssue.filtered, creditRefunded: true))
        ..finish(2)
        ..finish(4);
      await _settle();
      expect(illustration.notice.missing, {3: ImageIssue.filtered});
      expect(illustration.notice.creditRefunded, isTrue);
      expect(illustration.isFinished, isTrue);
    });
  });

  group('bağlantı sorunları ve süre', () {
    test('bağlantı hatasında 2 kez daha dener; düzelirse resim gelir', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer, pages: const {1: ''});
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1, const PageRetryLater());
      await _settle();
      drawer.finish(1, const PageRetryLater());
      await _settle();
      drawer.finish(1);
      await _settle();
      expect(drawer.calls, [1, 1, 1]);
      expect(illustration.phaseOf(1), PageImagePhase.ready);
    });

    test('denemeler bitince sayfa "duraklar" (başarısız SAYILMAZ); sonra kaldığı yerden devam eder', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer, retryDelays: const []);
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1, const PageRetryLater());
      await _settle();
      expect([for (var p = 1; p <= 4; p++) illustration.phaseOf(p)], List.filled(4, PageImagePhase.paused));
      expect(illustration.openingPagesSettled, isTrue, reason: 'masal internetsizlik yüzünden kilitlenmez');
      expect(illustration.isFinished, isFalse);
      expect(illustration.notice.isEmpty, isTrue, reason: 'popup henüz çıkmamalı');

      unawaited(illustration.start());
      await _settle();
      drawer.finish(1);
      await _settle();
      expect(drawer.calls, [1, 1, 2, 3, 4]);
    });

    test('sunucu "hâlâ çiziliyor" derse bekler; bu bekleme bağlantı denemesi sayılmaz', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer, pages: const {1: ''}, retryDelays: const []);
      unawaited(illustration.start());
      for (var i = 0; i < 3; i++) {
        await _settle();
        drawer.finish(1, const PageRetryLater(inProgress: true));
      }
      await _settle();
      drawer.finish(1);
      await _settle();
      expect(illustration.phaseOf(1), PageImagePhase.ready);
    });

    test('2 günü geçen işte sunucuya istek gitmez; eksikler "süre doldu"', () async {
      final drawer = _Drawer();
      final illustration = _illustration(
        drawer,
        job: _job(createdAt: DateTime.now().subtract(const Duration(days: 3))),
        pages: const {1: 'var.jpg', 2: '', 3: ''},
      );
      await illustration.start();
      expect(drawer.calls, isEmpty);
      expect(illustration.notice.missing, {2: ImageIssue.expired, 3: ImageIssue.expired});
      expect(illustration.notice.creditRefunded, isFalse);
    });

    test('vazgeçilen masalın sonradan gelen resmi diskte kalmaz ve kayda yazılmaz', () async {
      final drawer = _Drawer();
      final persisted = <StoryIllustration>[];
      final illustration = _illustration(drawer, persisted: persisted);
      unawaited(illustration.start());
      await _settle();
      await IllustrationService.discard(illustration);
      final late = File('${images.path}/p1.jpg')..writeAsBytesSync([1]);
      drawer.finish(1);
      await _untilDeleted(late);
      expect(late.existsSync(), isFalse);
      expect(drawer.calls, [1]);
      expect(persisted, isEmpty);
    });
  });

  group('kayıt', () {
    StoryDraft draft() => StoryDraft(
          request: _request,
          pages: [for (var i = 1; i <= 4; i++) SavedStoryPage(page: i, text: 'S$i', imagePath: '')],
          imageJob: _job(),
        );

    SavedStory saved(StoryDraft d) => SavedStory(
          id: '1',
          childId: 'ela',
          childName: 'Ela',
          title: 'Kamp Macerası',
          pages: d.pages,
          createdAt: DateTime.now(),
          imageJob: d.imageJob,
        );

    test('gelen resimler taslağa işlenir; hepsi bitince resim işi silinir', () async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      await StoryDraftStore.save(draft());
      final illustration = IllustrationService.obtain(job: _job(), pageImages: _empty);
      expect(IllustrationService.obtain(job: _job(), pageImages: _empty), same(illustration), reason: 'tek sıra');
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1);
      await _settle();
      var stored = (await StoryDraftStore.load())!;
      expect(stored.pageImages[1], 'p1.jpg');
      expect(stored.imageJob, isNotNull);

      drawer
        ..finish(2)
        ..finish(3, const PageFailed(ImageIssue.timeout))
        ..finish(4);
      await _settle();
      stored = (await StoryDraftStore.load())!;
      expect(stored.pageImages, {1: 'p1.jpg', 2: 'p2.jpg', 3: '', 4: 'p4.jpg'});
      expect(stored.imageJob, isNull);
      expect(stored.notice.missing, {3: ImageIssue.timeout});
    });

    test('resimler bitmeden kütüphaneye kaydedilen masal sonradan tamamlanır; silinen taslak geri GELMEZ', () async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      final d = draft();
      await StoryDraftStore.save(d);
      final illustration = IllustrationService.obtain(job: d.imageJob!, pageImages: _empty);
      unawaited(illustration.start());
      await _settle();
      drawer.finish(1);
      await _settle();

      await SavedStoriesStore.save(saved((await StoryDraftStore.load())!));
      await StoryDraftStore.clear();
      for (final page in [2, 3, 4]) {
        drawer.finish(page);
      }
      await _settle();

      expect(await StoryDraftStore.load(), isNull);
      final story = (await SavedStoriesStore.loadAll()).single;
      expect(story.pageImages, {1: 'p1.jpg', 2: 'p2.jpg', 3: 'p3.jpg', 4: 'p4.jpg'});
      expect(story.imageJob, isNull);
    });

    test('kütüphaneden silinen masalın resim işi durur', () async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      final d = draft();
      await SavedStoriesStore.save(saved(d));
      unawaited(IllustrationService.obtain(job: d.imageJob!, pageImages: _empty).start());
      await _settle();
      await SavedStoriesStore.delete('1');
      drawer.finish(1);
      await _settle();
      expect(drawer.calls, [1]);
      expect(await SavedStoriesStore.loadAll(), isEmpty);
    });

    test('uygulama yeniden açılınca taslağın ve kütüphanenin eksik resimleri istenir', () async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      await StoryDraftStore.save(StoryDraft(
        request: _request,
        pages: [SavedStoryPage(page: 1, text: 'a', imagePath: '')],
        imageJob: _job(id: 'taslak'),
      ));
      await SavedStoriesStore.save(SavedStory(
        id: '2',
        childId: 'ela',
        childName: 'Ela',
        title: 't',
        pages: [SavedStoryPage(page: 1, text: 'b', imagePath: 'var.jpg'), SavedStoryPage(page: 2, text: 'c', imagePath: '')],
        createdAt: DateTime.now(),
        imageJob: _job(id: 'kutuphane'),
      ));
      await IllustrationService.resumePending();
      await _settle();
      expect(drawer.calls..sort(), [1, 2], reason: 'gelmiş resim yeniden istenmez');
      expect(drawer.references[2], 'var.jpg');
    });

    test('eski kayıtlar (resim işi alanı olmayan) aynen okunur; bozuk alan masalı engellemez', () {
      final old = SavedStory.fromJson({
        'id': '1', 'childName': 'Ela', 'title': 't', 'createdAt': '2026-11-01T10:00:00.000',
        'pages': [{'page': 1, 'text': 'a', 'imagePath': ''}],
      });
      expect(old.imageJob, isNull);
      expect(old.imageNotice.isEmpty, isTrue);
      expect(IllustrationJob.fromJson({'id': 1}), isNull);
      expect(IllustrationJob.fromJson('bozuk'), isNull);
    });
  });

  group('karakter kartı', () {
    IllustrationJob cardJob({String cardFile = ''}) =>
        IllustrationJob(id: 'k1', ticket: 'bilet', createdAt: DateTime.now(), usesCard: true, cardFile: cardFile);

    File file(String name) => File('${images.path}/$name')..writeAsBytesSync([1, 2, 3]);

    StoryDraft draft() => StoryDraft(
          request: _request,
          pages: [for (var i = 1; i <= 4; i++) SavedStoryPage(page: i, text: 'S$i', imagePath: '')],
          imageJob: cardJob(),
        );

    test('önce YALNIZCA kart; gelince 4 sayfa birlikte istenir ve hepsi karta bakar', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer, job: cardJob());
      unawaited(illustration.start());
      await _settle();
      expect(drawer.calls, [cardPage]);
      expect(drawer.references[cardPage], isNull);
      expect(illustration.openingPagesSettled, isFalse);

      file('p0.jpg');
      drawer.finish(cardPage);
      await _settle();
      expect(drawer.calls, [0, 1, 2, 3, 4]);
      expect([for (var p = 1; p <= 4; p++) drawer.references[p]], everyElement('p0.jpg'));
      expect(illustration.pageNumbers, [1, 2, 3, 4], reason: 'kart bir sayfa değildir');
    });

    test('kart çizilemezse sayfa istenmez; hepsine kartın sebebi ve hak iadesi yazılır', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer, job: cardJob());
      unawaited(illustration.start());
      await _settle();
      drawer.finish(cardPage, const PageFailed(ImageIssue.filtered, creditRefunded: true));
      await _settle();
      expect(drawer.calls, [cardPage]);
      expect(illustration.notice.missing, {for (var p = 1; p <= 4; p++) p: ImageIssue.filtered});
      expect(illustration.notice.creditRefunded, isTrue);
      expect(illustration.isFinished, isTrue);
    });

    test('bağlantı yoksa sayfalar duraklar; devam edince kart yeniden istenir', () async {
      final drawer = _Drawer();
      final illustration = _illustration(drawer, job: cardJob(), retryDelays: const []);
      unawaited(illustration.start());
      await _settle();
      drawer.finish(cardPage, const PageRetryLater());
      await _settle();
      expect(illustration.phaseOf(1), PageImagePhase.paused);
      expect(illustration.isFinished, isFalse);
      unawaited(illustration.start());
      await _settle();
      expect(drawer.calls, [cardPage, cardPage]);
    });

    test('kart taslağa yazılır; uygulama yeniden açılınca yeniden ÇİZDİRİLMEZ', () async {
      var drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      await StoryDraftStore.save(draft());
      unawaited(IllustrationService.obtain(job: cardJob(), pageImages: _empty).start());
      await _settle();
      file('p0.jpg');
      drawer.finish(cardPage);
      await _settle();
      expect((await StoryDraftStore.load())!.imageJob!.cardFile, 'p0.jpg');
      expect(await StoryDraftStore.imageNames(), contains('p0.jpg'), reason: 'yetim temizliği silmesin');
      expect(await SavedStoriesStore.cleanupOrphanImages(minAge: Duration.zero), 0);

      IllustrationService.debugReset();
      drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      await IllustrationService.resumePending();
      await _settle();
      expect(drawer.calls, [1, 2, 3, 4]);
      expect(drawer.references[3], 'p0.jpg');
    });

    test('bütün sayfalar belli olunca kart dosyası silinir ve resim işi kalkar', () async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      await StoryDraftStore.save(draft());
      unawaited(IllustrationService.obtain(job: cardJob(), pageImages: _empty).start());
      await _settle();
      final card = file('p0.jpg');
      drawer.finish(cardPage);
      await _settle();
      drawer
        ..finish(1)
        ..finish(2)
        ..finish(3, const PageFailed(ImageIssue.timeout))
        ..finish(4);
      await _untilDeleted(card);
      expect(card.existsSync(), isFalse);
      expect((await StoryDraftStore.load())!.imageJob, isNull);
    });

    test('masaldan vazgeçilince ya da taslak silinince kart da silinir', () async {
      final drawer = _Drawer();
      IllustrationService.debugDrawer = drawer;
      final card = file('p0.jpg');
      final illustration = IllustrationService.obtain(job: cardJob(cardFile: 'p0.jpg'), pageImages: _empty);
      await IllustrationService.discard(illustration);
      expect(card.existsSync(), isFalse);

      final again = file('p0.jpg');
      await StoryDraftStore.discard(StoryDraft(
        request: _request,
        pages: [SavedStoryPage(page: 1, text: 'a', imagePath: '')],
        imageJob: cardJob(cardFile: 'p0.jpg'),
      ));
      expect(again.existsSync(), isFalse);
    });

    test('sunucu "kart" derse iş kartlıdır; demezse eski sıra; kayıtta korunur', () {
      final pages = [
        {'page': 1, 'text': 'a'}
      ];
      final withCard = StoryService.storyFromResponse(pages, {'ticket': 't', 'card': true}, requestId: 'r').imageJob!;
      expect(withCard.usesCard, isTrue);
      expect(StoryService.storyFromResponse(pages, {'ticket': 't'}, requestId: 'r').imageJob!.usesCard, isFalse);
      final restored = IllustrationJob.fromJson(withCard.withCard('k.jpg').toJson())!;
      expect([restored.usesCard, restored.cardFile], [true, 'k.jpg']);
    });
  });

  group('okuma ekranı', () {
    Future<StoryIllustration> open(WidgetTester tester, _Drawer drawer, {bool saved = false}) async {
      _phone(tester);
      final illustration = _illustration(drawer, retryDelays: const []);
      await tester.pumpWidget(MaterialApp(
        home: StoryReadingScreen(request: _request, pages: _pageMaps(), illustration: illustration, isSavedStory: saved),
      ));
      await _flush(tester);
      return illustration;
    }

    /// Resim dosyası gerçekten diskte olmalı (ekran yoksa göstermez).
    PageDrawn drawn(int page) {
      File('${images.path}/p$page.jpg').writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0]);
      return PageDrawn('p$page.jpg');
    }

    testWidgets('hızlı okuyan henüz gelmeyen resimde "çiziliyor" görür; metin okunur; resim gelince yerine geçer',
        (tester) async {
      final drawer = _Drawer();
      await open(tester, drawer);
      expect(find.byType(DrawingImagePlaceholder), findsOneWidget);
      expect(find.text('Resim çiziliyor…'), findsOneWidget);
      expect(find.text('Sayfa 1 metni'), findsOneWidget);
      final frame = tester.getSize(find.byType(DrawingImagePlaceholder));

      drawer.finish(1, drawn(1));
      await _flush(tester);
      expect(find.byType(DrawingImagePlaceholder), findsNothing);
      expect(find.byType(MissingImagesDialog), findsNothing);

      await tester.tap(find.bySemanticsLabel('Sonraki sayfa'));
      await _flush(tester);
      expect(find.text('Resim çiziliyor…'), findsOneWidget);
      expect(tester.getSize(find.byType(DrawingImagePlaceholder)).width, frame.width, reason: 'resimle aynı yer');
      drawer.finish(2, drawn(2));
      await _flush(tester);
      expect(find.byType(DrawingImagePlaceholder), findsNothing);
    });

    testWidgets('popup yalnızca sonuç KESİNLEŞİNCE ve bir kez çıkar', (tester) async {
      final drawer = _Drawer();
      await open(tester, drawer);
      drawer.finish(1, drawn(1));
      await _flush(tester);
      drawer.finish(2, const PageFailed(ImageIssue.timeout, creditRefunded: true));
      await _flush(tester);
      expect(find.byType(MissingImagesDialog), findsNothing, reason: '3 ve 4 hâlâ yolda');
      drawer
        ..finish(3, drawn(3))
        ..finish(4, drawn(4));
      await _flush(tester);
      expect(find.byType(MissingImagesDialog), findsOneWidget);
      expect(find.textContaining('masal hakkı geri verildi'), findsOneWidget);
      await tester.tap(find.text('Masalı oku'));
      await _flush(tester);
      expect(find.byType(MissingImagesDialog), findsNothing);
    });

    testWidgets('bağlantı yoksa "Tekrar dene" çıkar ve resimleri yeniden ister', (tester) async {
      final drawer = _Drawer();
      await open(tester, drawer);
      drawer.finish(1, const PageRetryLater());
      await _flush(tester);
      expect(find.textContaining('bağlantı'), findsOneWidget);
      expect(find.byType(MissingImagesDialog), findsNothing);
      await tester.tap(find.text('Tekrar dene'));
      await _flush(tester);
      expect(drawer.calls, [1, 1]);
      expect(find.text('Resim çiziliyor…'), findsOneWidget);
    });

    testWidgets('küçük ekranda ve büyük yazıda "çiziliyor" ve "bağlantı bekleniyor" çerçeveleri taşmaz', (tester) async {
      final drawer = _Drawer();
      _phone(tester, const Size(320, 568), 1.4);
      await tester.pumpWidget(MaterialApp(
        home: StoryReadingScreen(
            request: _request, pages: _pageMaps(), illustration: _illustration(drawer, retryDelays: const [])),
      ));
      await _flush(tester);
      expect(tester.takeException(), isNull);
      drawer.finish(1, const PageRetryLater());
      await _flush(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('üretim ekranı', () {
    Future<_Drawer> open(WidgetTester tester) async {
      _phone(tester);
      final drawer = _Drawer();
      final story = GeneratedStory(
        pages: [for (var i = 1; i <= 4; i++) GeneratedStoryPage(page: i, text: 'Sayfa $i metni', imagePath: '')],
        imageJob: _job(),
      );
      await tester.pumpWidget(MaterialApp(
        home: GeneratingStoryScreen(request: _request, service: _FakeService(story, drawer)),
      ));
      await _flush(tester);
      return drawer;
    }

    Future<void> finishWith(WidgetTester tester, _Drawer drawer, int page) async {
      File('${images.path}/p$page.jpg').writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0]);
      drawer.finish(page);
      await _flush(tester);
    }

    testWidgets('masal, 1. VE 2. resim gelince açılır; 3 ve 4 arkadan gelir', (tester) async {
      final drawer = await open(tester);
      expect(find.textContaining('Masalınız yazıldı'), findsOneWidget);
      expect(find.byType(StoryReadingScreen), findsNothing);
      await finishWith(tester, drawer, 1);
      expect(find.byType(StoryReadingScreen), findsNothing, reason: '2. resim bekleniyor');
      await finishWith(tester, drawer, 2);
      await _flush(tester);
      expect(find.byType(StoryReadingScreen), findsOneWidget);
      expect(drawer.calls, [1, 2, 3, 4]);
    });

    testWidgets('resimler gecikirse 15 sn sonra "Resimleri beklemeden oku" çıkar; resimler gelmeye devam eder',
        (tester) async {
      final drawer = await open(tester);
      expect(find.text('Resimleri beklemeden oku'), findsNothing);
      await tester.pump(GeneratingStoryScreen.skipOfferDelay);
      await tester.tap(find.text('Resimleri beklemeden oku'));
      await _flush(tester);
      await _flush(tester);
      expect(find.byType(StoryReadingScreen), findsOneWidget);
      expect(find.text('Resim çiziliyor…'), findsOneWidget);
      await finishWith(tester, drawer, 1);
      expect(find.byType(DrawingImagePlaceholder), findsNothing);
    });

    testWidgets('bekleme mesajı ve düğme, küçük ekranda ve büyük yazıda yazıların üstüne BİNMEZ', (tester) async {
      for (final (size, textScale) in [
        (const Size(320, 568), 1.0),
        (const Size(360, 640), 1.0),
        (const Size(360, 640), 1.4),
        (const Size(390, 844), 1.0),
      ]) {
        IllustrationService.debugReset();
        _phone(tester, size, textScale);
        final story = GeneratedStory(
          pages: [GeneratedStoryPage(page: 1, text: 'a', imagePath: '')],
          imageJob: _job(id: '$size-$textScale'),
        );
        await tester.pumpWidget(MaterialApp(
          key: ValueKey('$size-$textScale'),
          home: GeneratingStoryScreen(request: _request, service: _FakeService(story, _Drawer())),
        ));
        await _flush(tester);
        await tester.pump(GeneratingStoryScreen.skipOfferDelay);
        await _flush(tester);
        final title = tester.getRect(find.textContaining('oluşturuluyor'));
        final message = tester.getRect(find.textContaining('Masalınız yazıldı'));
        final button = tester.getRect(find.text('Resimleri beklemeden oku'));
        expect(title.bottom, lessThanOrEqualTo(message.top), reason: '$size x$textScale: başlık=$title mesaj=$message');
        expect(button.bottom, lessThanOrEqualTo(size.height), reason: '$size x$textScale');
        expect(tester.takeException(), isNull, reason: '$size x$textScale');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('1. resim çizilemezse beklemeden açılır; popup sebebi söyler', (tester) async {
      final drawer = await open(tester);
      drawer.finish(1, const PageFailed(ImageIssue.unavailable, creditRefunded: true));
      await _flush(tester);
      await _flush(tester);
      expect(find.byType(StoryReadingScreen), findsOneWidget);
      expect(find.byType(MissingImagesDialog), findsOneWidget);
    });
  });
}
