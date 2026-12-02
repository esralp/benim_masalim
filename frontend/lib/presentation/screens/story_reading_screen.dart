import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/achievement_service.dart';
import '../../services/flutter_story_service.dart';
import '../../services/story_illustrator.dart';
import '../widgets/drawing_image_placeholder.dart';
import '../widgets/achievement_overlay.dart';
import '../../utils/sound_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math' as math;
import 'dart:ui';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_dialog.dart';
import '../widgets/magic_snack.dart';
import '../widgets/missing_images_dialog.dart';
import '../widgets/routes.dart';
import 'global_state.dart';
import 'loading_animation_screen.dart'; // Ana sayfaya dönmek için
import 'story_draft_store.dart';
import 'story_request.dart';
import 'story_save_screen.dart'; // Masalı kaydetme ekranı

/// Yeni üretilmiş bir masaldan çıkarken kullanıcının seçeceği yol.
enum _ExitChoice { save, discard, stay }

class StoryReadingScreen extends StatefulWidget {
  final StoryRequest request;
  // Her sayfa {'page': int, 'text': String, 'imagePath': String} şeklinde.
  final List<Map<String, dynamic>> pages;
  // true ise: Kütüphane'den açılmış, zaten kaydedilmiş bir masal okunuyor demektir
  // (sonunda tekrar "Kaydet mi?" sorulmaz, sadece geri dönülür).
  final bool isSavedStory;
  final String? savedTitle; // Kütüphaneden gelen başlık
  /// Resmi gelmeyen sayfalar ve sebepleri.
  final ImageNotice imageNotice;
  /// Resimleri hâlâ gelen masalda resim sırası; resimler geldikçe ekran güncellenir.
  final StoryIllustration? illustration;

  const StoryReadingScreen({
    super.key,
    required this.request,
    required this.pages,
    this.isSavedStory = false,
    this.savedTitle,
    this.imageNotice = ImageNotice.none,
    this.illustration,
  });

  @override
  State<StoryReadingScreen> createState() => _StoryReadingScreenState();
}

class _StoryReadingScreenState extends State<StoryReadingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// "Okuma sayısı" sayacı bu ekranda en fazla bir kez artar.
  bool _readCounted = false;

  @override
  void initState() {
    super.initState();
    // Tek sayfalık bir masalda son sayfa zaten açıktır; sayfa değişimi olmayacağı için burada say.
    if (widget.pages.length <= 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _countRead());
    }
    final illustration = widget.illustration;
    // Resmi gelmeyen sayfa varsa sebebi, sonuç kesinleşince BİR kez gösterilir. Kütüphaneden açılan
    // masalda sonuç zaten belliyse kendiliğinden gösterilmez ("Resim neden yok?" düğmesi kalır).
    _missingShown = widget.isSavedStory && (illustration == null || illustration.isFinished);
    if (illustration != null) {
      illustration.addListener(_onIllustration);
      unawaited(illustration.start()); // Duraklamış resimler varsa devam eder.
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowMissingImages());
  }

  bool _missingShown = false;

  ImageNotice get _notice => widget.illustration?.notice ?? widget.imageNotice;

  /// Sayfanın o an bilinen resim dosyası ('' = yok).
  String _imagePathOf(Map<String, dynamic> page) {
    final latest = widget.illustration?.fileFor(page['page'] as int) ?? '';
    return latest.isNotEmpty ? latest : page['imagePath'] as String;
  }

  /// Sayfalar, o ana kadar gelmiş resimleriyle.
  List<Map<String, dynamic>> get _currentPages =>
      [for (final p in widget.pages) {...p, 'imagePath': _imagePathOf(p)}];

  void _onIllustration() {
    if (!mounted) return;
    setState(() {});
    _maybeShowMissingImages();
  }

  void _maybeShowMissingImages() {
    if (!mounted || _missingShown || _notice.isEmpty) return;
    if (!(widget.illustration?.isFinished ?? true)) return;
    // Başka bir ekran ya da pencere üstteyse (ör. kaydetme) onun üstüne açılmaz.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _missingShown = true;
    _showMissingImages();
  }

  void _showMissingImages({int? page}) =>
      MissingImagesDialog.show(context, _notice, pageCount: widget.pages.length, page: page);

  @override
  void dispose() {
    widget.illustration?.removeListener(_onIllustration);
    _pageController.dispose();
    super.dispose();
  }

  /// Masal SONUNA ulaşılınca "Okuma sayısı"nı bir artırır. (Eskiden ekran
  /// açılır açılmaz artıyordu: sadece ilk sayfaya bakmak ya da kütüphaneden
  /// bir masalı açıp kapatmak da "okunmuş" sayılıyordu.)
  Future<void> _countRead() async {
    if (_readCounted) return;
    _readCounted = true;
    GlobalState.profileFor(widget.request.childId).readCount++;
    await GlobalState.saveProfiles();

    // Okuma başarımları ("Kitap Kurdu", "Okuma Şampiyonu"): kazanıldıysa burada gösterilir.
    final unlocked = await AchievementService.awardForRead(widget.request.childId);
    for (final id in unlocked) {
      if (!mounted) return;
      final matches = GlobalState.allAchievements.where((a) => a.id == id);
      if (matches.isNotEmpty) await showAchievementOverlay(context, matches.first);
    }
  }

  void _nextPage() {
    if (_currentPage < widget.pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goHome() {
    // Splash/tanışma ekranına DEĞİL, doğrudan Ana Sayfa'ya (aktif profille) dön.
    Navigator.of(context).pushAndRemoveUntil(
      AppRoutes.fade(const LoadingAnimationScreen()),
      (route) => false,
    );
  }

  void _openSaveScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => StorySaveScreen(
          request: widget.request,
          pages: _currentPages,
          illustration: widget.illustration,
          imageNotice: _notice,
        ),
      ),
    );
  }

  /// Çıkış isteği (kapatma butonu ya da sistem geri tuşu).
  /// Kütüphaneden açılmış masal: doğrudan geri döner. Yeni üretilmiş masal:
  /// kaydedilmeden çıkılırsa masal ve günlük hak boşa gideceği için önce sorar.
  Future<void> _requestExit() async {
    if (widget.isSavedStory) {
      Navigator.of(context).pop();
      return;
    }

    final choice = await showDialog<_ExitChoice>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.menu_book_rounded,
        title: 'Masaldan çıkılsın mı?',
        message: 'Bu masalı kaydetmezseniz kaybolacak ve bir daha okuyamayacaksınız.',
        actions: [
          MagicDialogAction('Kaydet', () => Navigator.of(ctx).pop(_ExitChoice.save), kind: MagicActionKind.primary),
          MagicDialogAction('Okumaya devam', () => Navigator.of(ctx).pop(_ExitChoice.stay)),
          MagicDialogAction(
            'Kaydetmeden çık',
            () => Navigator.of(ctx).pop(_ExitChoice.discard),
            kind: MagicActionKind.danger,
          ),
        ],
      ),
    );
    if (!mounted) return;

    switch (choice) {
      case _ExitChoice.save:
        _openSaveScreen();
      case _ExitChoice.discard:
        // Kaydedilmeyecek masalın taslağı ve resimleri kalmasın.
        unawaited(StoryDraftStore.clear());
        unawaited(IllustrationService.discard(widget.illustration));
        await StoryImages.deleteAll(_currentPages.map((p) => p['imagePath'] as String));
        if (mounted) _goHome();
      case _ExitChoice.stay:
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;

    // Android'in sistem geri tuşu da aynı çıkış mantığını kullansın. Kütüphaneden
    // açılan masalda doğrudan geri dönülür; yeni masalda önce sorulur.
    return PopScope(
      canPop: widget.isSavedStory,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestExit();
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Arka Plan (Rengarenk olmayan, sade ve temiz arka plan)
            Positioned.fill(
              child: Image.asset(
                'assets/images/arkaplan.jpg',
                fit: BoxFit.cover,
              ),
            ),

            // Sayfa İçeriği (PageView)
            Positioned(
              top: 0, // Üst boşluk artık sayfaya göre _buildStoryPage içinde ayarlanıyor
              bottom: 0,
              left: 0,
              right: 0,
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  SoundHelper.playPageFlipSound();
                  setState(() {
                    _currentPage = index;
                  });
                  if (index >= widget.pages.length - 1) _countRead();
                },
                itemCount: widget.pages.length,
                itemBuilder: (context, index) {
                  return _buildStoryPage(widget.pages[index], w, h, index == 0, index == widget.pages.length - 1);
                },
              ),
            ),

            // Alt Gezinme Butonları ve Sayfa Göstergesi
            Positioned(
              bottom: 30,
              left: 20,
              right: 20,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Geri Butonu
                  Opacity(
                    opacity: _currentPage > 0 ? 1.0 : 0.0,
                    child: IgnorePointer(
                      ignoring: _currentPage == 0,
                      child: ExcludeSemantics(
                        excluding: _currentPage == 0,
                        child: BouncingButton(
                          semanticLabel: 'Önceki sayfa',
                          onTap: _prevPage,
                          child: const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: Icon(Icons.arrow_back_ios_new, color: Color(0xFF5C3A16), size: 28),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Sayfa Göstergesi (Sade metin)
                  Container(
                    alignment: Alignment.center,
                    child: Text(
                      'Sayfa ${_currentPage + 1} / ${widget.pages.length}',
                      style: GoogleFonts.fredoka(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF4A2B0F), // Koyu kahverengi
                      ),
                    ),
                  ),

                  // İleri Butonu veya Bitiş Butonu
                  _currentPage < widget.pages.length - 1
                      ? BouncingButton(
                          semanticLabel: 'Sonraki sayfa',
                          onTap: _nextPage,
                          child: const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: Icon(Icons.arrow_forward_ios, color: Color(0xFF5C3A16), size: 28),
                          ),
                        )
                      : BouncingButton(
                          semanticLabel: 'Masalı bitir',
                          onTap: () {
                            if (widget.isSavedStory) {
                              // Zaten kaydedilmiş bir masal, tekrar kaydetme sorulmaz.
                              Navigator.of(context).pop();
                              return;
                            }
                            // Bitiş Aksiyonu -> Kaydetme Ekranına Geç
                            _openSaveScreen();
                          },
                          child: const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: Icon(Icons.check, color: Color(0xFF5C3A16), size: 28),
                          ),
                        ),
                ],
              ),
            ),

            // ─── KAPAT ───
            // Yeni masalda kaydetme sorusuyla, kütüphaneden açılanda doğrudan çıkar.
            // (Eskiden bu buton yoktu: iOS'ta masaldan çıkmanın tek yolu 4 sayfayı
            // bitirmekti.)
            Positioned(
              top: 0,
              left: 4,
              child: SafeArea(
                child: IconButton(
                  tooltip: 'Kapat',
                  icon: const Icon(Icons.close, size: 28, color: Color(0xFF5C3A16)),
                  onPressed: _requestExit,
                ),
              ),
            ),

            // ─── İÇERİĞİ BİLDİR (Google Play yapay zekâ içerik politikası şartı) ───
            Positioned(
              top: 0,
              right: 4,
              child: SafeArea(
                child: IconButton(
                  tooltip: 'Bu masalı bildir',
                  icon: const Icon(Icons.flag_outlined, color: Color(0xFF5C3A16), size: 26),
                  onPressed: _showReportDialog,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReportDialog() async {
    // null = vazgeçildi; "" = nedensiz gönder.
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => const _ReportDialog(),
    );
    if (reason == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await StoryService().reportStory(
        title: widget.savedTitle ?? widget.request.title,
        pages: widget.pages.map((p) => p['text'] as String).toList(),
        reason: reason,
        childName: widget.request.name, // ad sunucuya gönderilmeden metinden çıkarılır
        imagePaths: {
          for (final p in _currentPages)
            if ((p['imagePath'] as String).isNotEmpty) p['page'] as int: p['imagePath'] as String,
        },
      );
      _snack(messenger, 'Teşekkürler, bildiriminiz bize ulaştı.');
    } on StoryGenerationException catch (e) {
      _snack(messenger, e.message); // Kullanıcıya göre yazılmış mesaj.
    } catch (e) {
      // Beklenmeyen hata: teknik metni ekrana değil, yalnızca konsola yaz.
      debugPrint('Bildirim gönderilemedi: $e');
      _snack(messenger, 'Bildirim şu an gönderilemedi. Lütfen biraz sonra tekrar deneyin.');
    }
  }

  /// Mesajı, alttaki sayfa/ileri-geri oklarının ÜSTÜNDE yüzen bir şerit olarak gösterir.
  /// (Eskiden varsayılan şerit ekranın dibine yapışıp ~4 sn boyunca okları örtüyordu.)
  void _snack(ScaffoldMessengerState messenger, String text) =>
      showMagicSnack(messenger, text, bottomMargin: 96);

  /// Resimsiz sayfalarda boş bir kare yerine küçük bir süs gösterilir; metne daha çok yer kalır.
  /// Resim çizilemediyse altında sebebi açan bir düğme çıkar.
  Widget _buildNoImageOrnament(double w, int page) {
    final ornament = _ornament(w);
    if (_notice.issueFor(page) == null) return ornament;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ornament,
        BouncingButton(
          semanticLabel: 'Bu sayfanın resmi neden yok?',
          onTap: () => _showMissingImages(page: page),
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD9B45C), width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.brush_rounded, size: 18, color: Color(0xFF5C3A16)),
                const SizedBox(width: 6),
                Text(
                  'Resim neden yok?',
                  style: GoogleFonts.fredoka(fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF5C3A16)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _ornament(double w) {
    const gold = Color(0xFFD9B45C);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: SizedBox(
        width: w * 0.5,
        child: Row(
          children: [
            Expanded(child: Container(height: 2, color: gold.withValues(alpha: 0.6))),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Icon(Icons.auto_awesome, color: gold, size: 26),
            ),
            Expanded(child: Container(height: 2, color: gold.withValues(alpha: 0.6))),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryPage(Map<String, dynamic> pageData, double w, double h, bool isFirstPage, bool isLastPage) {
    // Resim karesi kısa ekranlarda küçülür (390x844'te 0.72*w ile aynı kalır). Eskiden her
    // ekranda sabit w*0.72 idi; 320x568 gibi ekranlarda metne neredeyse yer kalmıyordu.
    final imageSide = math.min(w * 0.72, math.max(120.0, h * 0.34));
    final page = pageData['page'] as int;
    final image = StoryImages.provider(_imagePathOf(pageData));
    final phase = widget.illustration?.phaseOf(page);
    final text = pageData['text'] as String;

    return Column(
      children: [
        // Üst boşluk: 1. sayfada, soldaki çarpı butonuyla (top: 40) aynı
        // hizada dursun diye aynı değer kullanıldı.
        SizedBox(height: isFirstPage ? 40 : h * 0.08),

        // Başlık Alanı (Sadece ilk sayfada görünür)
        if (isFirstPage)
          Container(
            margin: const EdgeInsets.only(top: 0, bottom: 8),
            width: w * 0.72, // Başlık ve fotoğrafı yukarı/derli topluya almak için küçültüldü
            child: Stack(
              alignment: Alignment.center,
              children: [
                // ─── GÖLGE KATMANI ───
                Transform.translate(
                  offset: const Offset(4, 6), // Gölge sağa ve aşağı düşsün
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0), // Yumuşak gölge
                    child: Image.asset(
                      'assets/images/masal_resim_1.webp',
                      width: w * 0.72,
                      fit: BoxFit.contain,
                      color: Colors.black.withValues(alpha: 0.3), // Yarı saydam siyah
                    ),
                  ),
                ),
                // ─── GERÇEK RESİM ───
                Image.asset(
                  'assets/images/masal_resim_1.webp',
                  width: w * 0.72,
                  fit: BoxFit.contain,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4), // Süslemeden dolayı hafif aşağı ittik
                  child: Text(
                    widget.savedTitle ?? widget.request.title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.fredoka(
                      fontSize: 20, // Başlık büyük ve okunaklı
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF5C3A16), // Koyu kahverengi
                      shadows: [
                        const Shadow(color: Colors.white70, blurRadius: 4, offset: Offset(1, 1))
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Resim Alanı (Üstte) - Tıklanınca büyüme özelliği eklendi.
        // Resim yoksa boş çerçeve yerine küçük bir süs gösterilir.
        // Resim yoldaysa aynı boyutta "çiziliyor" çerçevesi; olmayacaksa süs ve sebep düğmesi.
        if (image == null && (phase == PageImagePhase.waiting || phase == PageImagePhase.drawing))
          DrawingImagePlaceholder(side: imageSide)
        else if (image == null && phase == PageImagePhase.paused)
          DrawingImagePlaceholder(side: imageSide, onRetry: () => widget.illustration!.start())
        else if (image == null)
          _buildNoImageOrnament(w, page)
        else
          GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => Dialog(
                  backgroundColor: Colors.transparent,
                  insetPadding: const EdgeInsets.all(16),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Yakınlaştırılabilir resim alanı
                      InteractiveViewer(
                        panEnabled: true,
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image(image: image, fit: BoxFit.contain),
                        ),
                      ),
                      // Kapatma butonu
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            tooltip: 'Kapat',
                            icon: const Icon(Icons.close, color: Colors.white, size: 28),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: Container(
              width: imageSide,
              height: imageSide,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFDF8EE), // Resim yüklenene kadar görünen renk
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFD9B45C), width: 4),
                image: DecorationImage(image: image, fit: BoxFit.cover),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
            ),
          ),

        // Metin Alanı - Parşömen (Altta Tam Genişlik ve Tabana Oturmuş)
        Expanded(
          child: Container(
            width: w, // Ekranın tam genişliğini kaplasın
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/parsomen_yirtik.webp'),
                fit: BoxFit.fill, // Kenarlara tam otursun
                // Diğer sayfalardaki aydınlık altın/bej tonuyla aynı olması için filtre eklendi
                colorFilter: ColorFilter.mode(Color(0x3DFFD98A), BlendMode.srcATop),
              ),
            ),
            // Yazılar uzun: aşağı kaydırılarak okunur (devamı varsa ok gösterir).
            child: StoryPageText(
              text: text,
              isLastPage: isLastPage,
              illustrated: widget.pages.any((p) => _imagePathOf(p).isNotEmpty),
            ),
          ),
        ),
      ],
    );
  }
}

/// Bir sayfanın masal metni: parşömenin üzerinde, aşağı kaydırılarak okunur.
///
/// Masallar uzadığı için metin çoğu zaman ekrana sığmaz. Devamı varsa altta yumuşak bir solma ve kısaca
/// zıplayan bir ok "devamı aşağıda" der; sayfanın sonuna gelince ikisi de kaybolur. Paragraflar ayrı
/// gösterilir ve metin, uzun okumada gözü yormasın diye sola hizalıdır.
@visibleForTesting
class StoryPageText extends StatefulWidget {
  final String text;
  final bool isLastPage;

  /// Masal resimliyse yapay zekâ notu resimleri de söyler.
  final bool illustrated;

  const StoryPageText({super.key, required this.text, required this.isLastPage, this.illustrated = false});

  @override
  State<StoryPageText> createState() => _StoryPageTextState();
}

class _StoryPageTextState extends State<StoryPageText> with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();

  /// Ok bir kez, birkaç zıplamayla dikkat çeker (sonsuz döngü yok: pil ve dikkat dağınıklığı).
  late final AnimationController _bounce;
  bool _moreBelow = false;

  @override
  void initState() {
    super.initState();
    _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
    _scroll.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _bounce.dispose();
    super.dispose();
  }

  void _update() {
    if (!mounted || !_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final position = _scroll.position;
    final more = position.maxScrollExtent - position.pixels > 24;
    if (more == _moreBelow) return;
    setState(() => _moreBelow = more);
    if (more && _bounce.status == AnimationStatus.dismissed) _bounce.forward();
  }

  static List<String> _paragraphsOf(String text) =>
      text.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.fredoka(
      fontSize: 19,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: const Color(0xFF3E2723),
    );
    final paragraphs = _paragraphsOf(widget.text);

    final scrollView = SingleChildScrollView(
      controller: _scroll,
      physics: const BouncingScrollPhysics(),
      // Alttaki sayfa okları ve göstergenin üstünü örtmemesi için bottom padding'i 100.
      padding: const EdgeInsets.only(left: 22, right: 22, bottom: 100, top: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < paragraphs.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: i == paragraphs.length - 1 ? 0 : 12),
              child: Text(paragraphs[i], textAlign: TextAlign.left, style: style),
            ),
          // Masalın yapay zekâ ile yazıldığını ebeveyn de, çocuk da görsün.
          if (widget.isLastPage) ...[
            const SizedBox(height: 18),
            Text(
              widget.illustrated
                  ? '✨ Bu masal ve resimleri yapay zekâ ile hazırlandı.'
                  : '✨ Bu masal yapay zekâ ile yazıldı.',
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6D4C41),
              ),
            ),
          ],
        ],
      ),
    );

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _update();
        return false;
      },
      child: Stack(
        children: [
          // Devamı varken metin alttaki okların arkasında yumuşakça solar.
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black, Colors.black, _moreBelow ? Colors.transparent : Colors.black],
              stops: [0, rect.height <= 0 ? 0.8 : (1 - 130 / rect.height).clamp(0.0, 1.0), 1],
            ).createShader(rect),
            child: scrollView,
          ),
          if (_moreBelow)
            Positioned(
              left: 0,
              right: 0,
              bottom: 82,
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 250),
                  builder: (context, opacity, child) => Opacity(opacity: opacity, child: child),
                  child: AnimatedBuilder(
                    animation: _bounce,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, 6 * math.sin(_bounce.value * math.pi * 3).abs()),
                      child: child,
                    ),
                    child: Center(
                      child: Semantics(
                        label: 'Masalın devamı aşağıda, kaydırın',
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF8E7).withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFD9B45C), width: 2),
                          ),
                          child: const Icon(
                            Icons.keyboard_double_arrow_down_rounded,
                            color: Color(0xFF5C3A16),
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Bu masalı bildir" popup'ı. Metin kutusunun controller'ını kendisi yönetir:
/// popup'ın kapanış animasyonu bittikten sonra dispose edilir (eskiden
/// `showDialog` döner dönmez dispose edildiği için debug modda hata verebiliyordu).
/// Vazgeçilirse null, gönderilirse yazılan neden ("" olabilir) döner.
class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MagicDialog(
      icon: Icons.flag_rounded,
      title: 'Bu masalı bildir',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Masalda çocuğa uygun olmayan bir şey mi gördünüz? '
            'Bize bildirin, inceleyelim.\n\n'
            'Bildirdiğinizde masalın metni (çocuğun adı çıkarılarak), varsa resimleri ve yazdığınız neden '
            'bize gönderilir ve 30 gün saklanır.',
            textAlign: TextAlign.center,
            style: GoogleFonts.fredoka(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: const Color(0xFF6D4C41),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLength: 300,
            maxLines: 3,
            style: GoogleFonts.fredoka(fontWeight: FontWeight.w600, color: const Color(0xFF4A2B0F)),
            decoration: magicInputDecoration(hint: 'Neyi uygunsuz buldunuz? (isteğe bağlı)'),
          ),
        ],
      ),
      actions: [
        MagicDialogAction('Vazgeç', () => Navigator.of(context).pop()),
        MagicDialogAction(
          'Bildir',
          () => Navigator.of(context).pop(_controller.text.trim()),
          kind: MagicActionKind.primary,
        ),
      ],
    );
  }
}
