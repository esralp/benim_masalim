// Masal resimlerinin sırası. Masal metni hemen açılır; resimler arka planda, ekranlardan bağımsız
// olarak gelir ve geldikçe taslağa ya da kütüphanedeki masala yazılır.
//
// SIRA: önce karakter kartı (kahraman ve dostu düz zeminde; ekranda gösterilmez). O gelince dört sayfa
// birden istenir, hepsi karta bakılarak çizilir; karakterler sayfadan sayfaya aynı kalır. Sunucu kart
// desteklemiyorsa 1. sayfa referans olur: o gelince 2, 3, 4 istenir. Sayfa çevrilmesi beklenmez.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../presentation/screens/saved_stories.dart';
import '../presentation/screens/story_draft_store.dart';
import 'flutter_story_service.dart';

/// Bir masalın resimlerini istemek için gerekenler. Masalla birlikte telefonda saklanır; uygulama
/// kapansa da eksik resimler sonradan istenebilir.
@immutable
class IllustrationJob {
  /// Masal isteği numarası: taslakta ve kütüphanede aynı masalı bulmaya yarar.
  final String id;

  /// Sunucunun mühürlediği sahne tarifleri (backend/functions/tickets.js). Telefon içeriğine bakmaz.
  final String ticket;
  final DateTime createdAt;

  /// Sunucu karakter kartı destekliyor: sayfalardan önce kart çizdirilir.
  final bool usesCard;

  /// Telefona kaydedilen karakter kartının dosya adı ('' = henüz yok).
  final String cardFile;

  const IllustrationJob({
    required this.id,
    required this.ticket,
    required this.createdAt,
    this.usesCard = false,
    this.cardFile = '',
  });

  IllustrationJob withCard(String file) =>
      IllustrationJob(id: id, ticket: ticket, createdAt: createdAt, usesCard: usesCard, cardFile: file);

  /// Sunucudaki REQUEST_RETENTION_DAYS ile aynı: bundan sonra resim istenemez.
  static const lifetime = Duration(days: 2);

  bool isExpired(DateTime now) => now.difference(createdAt) >= lifetime;

  Map<String, Object> toJson() => {
        'id': id,
        'ticket': ticket,
        'createdAt': createdAt.toIso8601String(),
        if (usesCard) 'card': true,
        if (cardFile.isNotEmpty) 'cardFile': cardFile,
      };

  /// Bozuk ya da eksik veri null (masal yine okunur).
  static IllustrationJob? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], ticket = json['ticket'], createdAt = DateTime.tryParse('${json['createdAt']}');
    if (id is! String || ticket is! String || createdAt == null) return null;
    final cardFile = json['cardFile'];
    return IllustrationJob(
      id: id,
      ticket: ticket,
      createdAt: createdAt,
      usesCard: json['card'] == true,
      cardFile: cardFile is String ? cardFile : '',
    );
  }
}

/// Tek sayfa isteğinin sonucu.
sealed class PageDrawResult {
  const PageDrawResult();
}

/// Resim geldi ve telefona kaydedildi.
class PageDrawn extends PageDrawResult {
  final String fileName;
  final bool creditRefunded;
  const PageDrawn(this.fileName, {this.creditRefunded = false});
}

/// Bu sayfanın resmi KESİN olarak olmayacak.
class PageFailed extends PageDrawResult {
  final ImageIssue issue;
  final bool creditRefunded;
  const PageFailed(this.issue, {this.creditRefunded = false});
}

/// Sonuç alınamadı (bağlantı koptu...) ya da resim sunucuda hâlâ çiziliyor: sonra tekrar istenir.
class PageRetryLater extends PageDrawResult {
  final bool inProgress;
  const PageRetryLater({this.inProgress = false});
}

/// [PageDrawer.drawPage] içinde karakter kartının "sayfa" numarası.
const cardPage = 0;

abstract interface class PageDrawer {
  /// [page] [cardPage] ise karakter kartı. [referenceFile]: telefona kaydedilmiş referans resim
  /// (kart; kartsız akışta 2-4. sayfalar için 1. sayfa).
  Future<PageDrawResult> drawPage({required String ticket, required int page, String? referenceFile});
}

/// Bir sayfanın resminin ekrandaki durumu.
enum PageImagePhase {
  /// Sırada.
  waiting,
  drawing,
  ready,
  failed,

  /// Bağlantı yok: "Tekrar dene" ya da uygulama yeniden açılınca devam eder.
  paused,
}

/// Tek bir masalın resimleri. Ekranlar bunu dinler.
class StoryIllustration extends ChangeNotifier {
  StoryIllustration({
    required IllustrationJob job,
    required Map<int, String> pageImages,
    ImageNotice notice = ImageNotice.none,
    required PageDrawer drawer,
    required Future<void> Function(StoryIllustration) persist,
    this.retryDelays = const [Duration(seconds: 2), Duration(seconds: 8)],
    this.inProgressDelay = const Duration(seconds: 10),
    this.maxInProgressWaits = 36,
    DateTime Function() clock = DateTime.now,
  })  : _job = job,
        _files = Map.of(pageImages),
        _missing = Map.of(notice.missing),
        _creditRefunded = notice.creditRefunded,
        _drawer = drawer,
        _persist = persist,
        _clock = clock;

  /// Karakter kartı gelince dosya adı buraya işlenir (kayıtlara da yazılır).
  IllustrationJob get job => _job;
  IllustrationJob _job;
  final PageDrawer _drawer;
  final Future<void> Function(StoryIllustration) _persist;
  final DateTime Function() _clock;

  /// Bağlantı hatasından sonra bekleme süreleri; hepsi bitince sayfa "paused" olur.
  final List<Duration> retryDelays;

  /// Sunucu "hâlâ çiziliyor" derse bekleme ve en fazla bekleme sayısı (toplam ~6 dk).
  final Duration inProgressDelay;
  final int maxInProgressWaits;

  /// Sayfa → kayıtlı resim dosyası ('' = henüz yok).
  final Map<int, String> _files;
  final Map<int, ImageIssue> _missing;
  final Set<int> _drawing = {};
  final Set<int> _paused = {};
  bool _creditRefunded;
  bool _cancelled = false;
  Future<void>? _run;

  List<int> get pageNumbers => _files.keys.toList()..sort();

  String fileFor(int page) => _files[page] ?? '';

  Map<int, String> get files => Map.unmodifiable(_files);

  ImageNotice get notice => ImageNotice(missing: Map.unmodifiable(_missing), creditRefunded: _creditRefunded);

  PageImagePhase phaseOf(int page) {
    if (fileFor(page).isNotEmpty) return PageImagePhase.ready;
    if (_missing.containsKey(page)) return PageImagePhase.failed;
    if (_drawing.contains(page)) return PageImagePhase.drawing;
    return _paused.contains(page) ? PageImagePhase.paused : PageImagePhase.waiting;
  }

  bool _settled(int page) => phaseOf(page) == PageImagePhase.ready || phaseOf(page) == PageImagePhase.failed;

  /// Her sayfanın sonucu kesinleşti (resim geldi ya da olmayacak).
  bool get isFinished => pageNumbers.every(_settled);

  /// Masalı açmak için beklenen ilk iki sayfa belli oldu (ya da beklemenin anlamı kalmadı).
  bool get openingPagesSettled =>
      pageNumbers.take(2).every((p) => _settled(p) || phaseOf(p) == PageImagePhase.paused);

  bool get isCancelled => _cancelled;

  /// Eksik resimleri istemeye başlar (ya da duraklamış olanlara devam eder). Zaten çalışıyorsa
  /// aynı işi döner.
  Future<void> start() {
    if (_cancelled || isFinished) return Future.value();
    final running = _run;
    if (running != null) return running;
    _paused.clear();
    late final Future<void> run;
    run = _drawAll().whenComplete(() {
      if (identical(_run, run)) _run = null;
    });
    return _run = run;
  }

  /// Masal silindi: sonuçlar artık kullanılmaz.
  void cancel() => _cancelled = true;

  /// O anki durumu yeniden yazar (ör. masal kütüphaneye taşındıktan hemen sonra).
  Future<void> sync() async {
    if (_cancelled) return;
    try {
      await _persist(this);
    } catch (e) {
      debugPrint('Masal resimleri kaydedilemedi: $e');
    }
  }

  void _changed() {
    if (!_cancelled) notifyListeners();
  }

  void _failRemaining(ImageIssue issue) {
    for (final page in pageNumbers.where((p) => !_settled(p))) {
      _missing[page] = issue;
    }
    _changed();
    unawaited(sync());
  }

  Future<void> _drawAll() async {
    final pages = pageNumbers;
    if (pages.isEmpty) return;
    if (job.isExpired(_clock())) return _failRemaining(ImageIssue.expired);
    if (job.usesCard) {
      await _drawFromCard(pages);
    } else {
      await _drawFromFirstPage(pages);
    }
    // Bütün sayfalar belli oldu: karta artık gerek yok.
    if (isFinished && !_cancelled) await StoryImages.deleteAll([job.cardFile]);
  }

  /// Önce karakter kartı; gelince bütün sayfalar aynı anda (1 ve 2 önce), hepsi karta bakılarak.
  Future<void> _drawFromCard(List<int> pages) async {
    if (!_hasCard(pages)) {
      final result = await _request(cardPage, null);
      if (_cancelled) return;
      if (result is PageFailed) {
        // Kart yoksa hiçbir sayfa çizilemez: hepsine kartın kendi sebebi yazılır.
        _creditRefunded |= result.creditRefunded;
        return _failRemaining(result.issue);
      }
      if (result is! PageDrawn) return _pauseRemaining();
      _job = job.withCard(result.fileName);
      _creditRefunded |= result.creditRefunded;
      unawaited(sync()); // Uygulama kapanırsa kart yeniden çizilmesin.
    }
    await Future.wait([for (final page in pages) if (!_settled(page)) _drawOne(page, job.cardFile)]);
  }

  /// Kart telefonda duruyor mu? Sayfaların bir kısmı çizildiyse kart yeniden ÇİZİLMEZ (kahraman
  /// değişirdi); dosyası yoksa kalan sayfalar "referans yok" olur.
  bool _hasCard(List<int> pages) {
    if (job.cardFile.isEmpty) return false;
    if (pages.any((p) => fileFor(p).isNotEmpty)) return true;
    return StoryImages.resolve(job.cardFile)?.existsSync() ?? false;
  }

  /// Kart desteklemeyen sunucuyla (ve eski kayıtlarda): 1. sayfa diğerlerinin referansıdır.
  Future<void> _drawFromFirstPage(List<int> pages) async {
    final first = pages.first;
    if (!_settled(first)) await _drawOne(first, null);
    if (_cancelled) return;
    if (phaseOf(first) == PageImagePhase.failed) return _failRemaining(ImageIssue.reference);
    if (phaseOf(first) != PageImagePhase.ready) return _pauseRemaining();
    // Sırayla başlatılır (2 önce), sonuçları beklenmeden: hepsi aynı anda çizilir.
    await Future.wait([for (final page in pages.skip(1)) if (!_settled(page)) _drawOne(page, fileFor(first))]);
  }

  void _pauseRemaining() {
    _paused.addAll(pageNumbers.where((p) => !_settled(p)));
    _changed();
  }

  Future<void> _drawOne(int page, String? referenceFile) async {
    _drawing.add(page);
    _changed();
    final result = await _request(page, referenceFile);
    if (!_cancelled) {
      if (result is PageDrawn) {
        _files[page] = result.fileName;
        _creditRefunded |= result.creditRefunded;
      } else if (result is PageFailed) {
        _missing[page] = result.issue;
        _creditRefunded |= result.creditRefunded;
      } else {
        _paused.add(page);
      }
    }
    _drawing.remove(page);
    _changed();
    // Diske yazma BEKLENMEZ: yavaş bir kayıt sıradaki resmi geciktirmesin. Yazmalar depoların
    // kendi kuyruğunda sırayla yapılır.
    unawaited(sync());
  }

  /// Tek bir resmi (sayfa ya da kart) sonuç alana kadar ister. [PageDrawn], [PageFailed] ya da
  /// null: şimdilik alınamadı (bağlantı) veya masaldan vazgeçildi.
  Future<PageDrawResult?> _request(int page, String? referenceFile) async {
    var failures = 0, waits = 0;
    while (!_cancelled) {
      PageDrawResult result;
      try {
        result = await _drawer.drawPage(ticket: job.ticket, page: page, referenceFile: referenceFile);
      } catch (e) {
        debugPrint('Resim istenemedi: $e');
        result = const PageRetryLater();
      }
      if (_cancelled) {
        // Silinen masalın sonradan gelen resmi diskte kalmasın.
        if (result is PageDrawn) await StoryImages.deleteAll([result.fileName]);
        break;
      }
      if (result is! PageRetryLater) return result;
      final Duration delay;
      if (result.inProgress && waits < maxInProgressWaits) {
        waits++;
        delay = inProgressDelay;
      } else if (!result.inProgress && failures < retryDelays.length) {
        delay = retryDelays[failures++];
      } else {
        break;
      }
      await Future<void>.delayed(delay);
      if (job.isExpired(_clock())) return const PageFailed(ImageIssue.expired);
    }
    return null;
  }
}

/// Çalışan resim sıralarının tek kaynağı: aynı masal için ikinci bir sıra açılmaz.
class IllustrationService {
  IllustrationService._();

  static final Map<String, StoryIllustration> _active = {};

  /// Testlerde sunucu yerine kullanılacak sahte.
  @visibleForTesting
  static PageDrawer? debugDrawer;

  @visibleForTesting
  static void debugReset() {
    for (final illustration in _active.values) {
      illustration.cancel();
    }
    _active.clear();
    debugDrawer = null;
  }

  static StoryIllustration? find(String jobId) => _active[jobId];

  /// Bu masalın sırasını döner; yoksa kayıtlı durumdan kurar. Başlatmak için [StoryIllustration.start].
  static StoryIllustration obtain({
    required IllustrationJob job,
    required Map<int, String> pageImages,
    ImageNotice notice = ImageNotice.none,
    PageDrawer? drawer,
  }) =>
      _active[job.id] ??= StoryIllustration(
        job: job,
        pageImages: pageImages,
        notice: notice,
        drawer: debugDrawer ?? drawer ?? StoryService(),
        persist: _persist,
      );

  /// Masal taslakta da kütüphanede de olabilir (taşınırken kısa süre ikisinde): hangisi varsa güncellenir.
  static Future<void> _persist(StoryIllustration illustration) async {
    await StoryDraftStore.updateImages(illustration);
    await SavedStoriesStore.updateImages(illustration);
  }

  /// Masal silindi: sırayı durdurur.
  static void cancel(String? jobId) => _active.remove(jobId)?.cancel();

  /// Kaydedilmeden vazgeçilen masal: sırayı durdurur ve o ana kadar gelen resimleri siler.
  static Future<void> discard(StoryIllustration? illustration) async {
    if (illustration == null) return;
    cancel(illustration.job.id);
    illustration.cancel();
    await StoryImages.deleteAll([...illustration.files.values, illustration.job.cardFile]);
  }

  /// Uygulama açılırken ve geri gelinince: taslakta ve kütüphanede eksik resmi olan masallara devam eder.
  static Future<void> resumePending() async {
    try {
      final draft = await StoryDraftStore.load();
      final job = draft?.imageJob;
      if (draft != null && job != null) {
        unawaited(obtain(job: job, pageImages: draft.pageImages, notice: draft.notice).start());
      }
      for (final story in await SavedStoriesStore.loadAll()) {
        final job = story.imageJob;
        if (job != null) unawaited(obtain(job: job, pageImages: story.pageImages, notice: story.imageNotice).start());
      }
    } catch (e) {
      debugPrint('Eksik masal resimlerine devam edilemedi: $e');
    }
  }
}
