// Masal resimlerinin sırası. Masal metni hemen açılır; resimler arka planda, ekranlardan bağımsız
// olarak gelir ve geldikçe taslağa ya da kütüphanedeki masala yazılır.
//
// SIRA: önce 1. sayfa (kahramanın görünüşünü o belirler). O gelince 2, 3 ve 4 hemen (2 önce) istenir;
// sayfa çevrilmesi beklenmez.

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

  const IllustrationJob({required this.id, required this.ticket, required this.createdAt});

  /// Sunucudaki REQUEST_RETENTION_DAYS ile aynı: bundan sonra resim istenemez.
  static const lifetime = Duration(days: 2);

  bool isExpired(DateTime now) => now.difference(createdAt) >= lifetime;

  Map<String, Object> toJson() => {'id': id, 'ticket': ticket, 'createdAt': createdAt.toIso8601String()};

  /// Bozuk ya da eksik veri null (masal yine okunur).
  static IllustrationJob? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], ticket = json['ticket'], createdAt = DateTime.tryParse('${json['createdAt']}');
    if (id is! String || ticket is! String || createdAt == null) return null;
    return IllustrationJob(id: id, ticket: ticket, createdAt: createdAt);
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

abstract interface class PageDrawer {
  /// [referenceFile]: 2-4. sayfalar için telefona kaydedilmiş 1. sayfa resmi.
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
    required this.job,
    required Map<int, String> pageImages,
    ImageNotice notice = ImageNotice.none,
    required PageDrawer drawer,
    required Future<void> Function(StoryIllustration) persist,
    this.retryDelays = const [Duration(seconds: 2), Duration(seconds: 8)],
    this.inProgressDelay = const Duration(seconds: 10),
    this.maxInProgressWaits = 36,
    DateTime Function() clock = DateTime.now,
  })  : _files = Map.of(pageImages),
        _missing = Map.of(notice.missing),
        _creditRefunded = notice.creditRefunded,
        _drawer = drawer,
        _persist = persist,
        _clock = clock;

  final IllustrationJob job;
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

    final first = pages.first;
    if (!_settled(first)) await _drawOne(first);
    if (_cancelled) return;
    if (phaseOf(first) == PageImagePhase.failed) return _failRemaining(ImageIssue.reference);
    if (phaseOf(first) != PageImagePhase.ready) {
      _paused.addAll(pages.where((p) => !_settled(p)));
      _changed();
      return;
    }
    // Sırayla başlatılır (2 önce), sonuçları beklenmeden: hepsi aynı anda çizilir.
    await Future.wait([for (final page in pages.skip(1)) if (!_settled(page)) _drawOne(page)]);
  }

  Future<void> _drawOne(int page) async {
    _drawing.add(page);
    _changed();
    var failures = 0, waits = 0;
    while (!_cancelled) {
      PageDrawResult result;
      try {
        result = await _drawer.drawPage(
          ticket: job.ticket,
          page: page,
          referenceFile: page == pageNumbers.first ? null : fileFor(pageNumbers.first),
        );
      } catch (e) {
        debugPrint('Resim istenemedi: $e');
        result = const PageRetryLater();
      }
      if (_cancelled) {
        // Silinen masalın sonradan gelen resmi diskte kalmasın.
        if (result is PageDrawn) await StoryImages.deleteAll([result.fileName]);
        break;
      }
      if (result is PageDrawn) {
        _files[page] = result.fileName;
        _creditRefunded |= result.creditRefunded;
        break;
      }
      if (result is PageFailed) {
        _missing[page] = result.issue;
        _creditRefunded |= result.creditRefunded;
        break;
      }
      final Duration delay;
      if (result is PageRetryLater && result.inProgress && waits < maxInProgressWaits) {
        waits++;
        delay = inProgressDelay;
      } else if (result is PageRetryLater && !result.inProgress && failures < retryDelays.length) {
        delay = retryDelays[failures++];
      } else {
        _paused.add(page);
        break;
      }
      await Future<void>.delayed(delay);
      if (job.isExpired(_clock())) {
        _missing[page] = ImageIssue.expired;
        break;
      }
    }
    _drawing.remove(page);
    _changed();
    // Diske yazma BEKLENMEZ: yavaş bir kayıt sıradaki resmi geciktirmesin. Yazmalar depoların
    // kendi kuyruğunda sırayla yapılır.
    unawaited(sync());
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
    await StoryImages.deleteAll(illustration.files.values);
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
