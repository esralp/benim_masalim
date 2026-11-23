import 'package:flutter/material.dart';
import '../../services/achievement_service.dart';
import '../../services/flutter_story_service.dart';
import '../widgets/achievement_overlay.dart';
import '../../utils/sound_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math' as math;
import 'dart:ui';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_dialog.dart';
import '../widgets/magic_snack.dart';
import '../widgets/routes.dart';
import 'global_state.dart';
import 'loading_animation_screen.dart'; // Ana sayfaya dönmek için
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

  const StoryReadingScreen({
    super.key,
    required this.request,
    required this.pages,
    this.isSavedStory = false,
    this.savedTitle,
  });

  @override
  State<StoryReadingScreen> createState() => _StoryReadingScreenState();
}

class _StoryReadingScreenState extends State<StoryReadingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// "Okunan masal" sayacı bu ekranda en fazla bir kez artar.
  bool _readCounted = false;

  @override
  void initState() {
    super.initState();
    // Tek sayfalık bir masalda son sayfa zaten açıktır; sayfa değişimi olmayacağı için burada say.
    if (widget.pages.length <= 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _countRead());
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Masal SONUNA ulaşılınca "Okunan masal" sayısını bir artırır. (Eskiden ekran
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
          pages: widget.pages,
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
        message: 'Bu masalı kaydetmezsen kaybolacak ve bir daha okuyamayacaksın.',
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
        // Kaydedilmeyecek masalın resimleri diskte yetim kalmasın.
        await StoryImages.deleteAll(widget.pages.map((p) => p['imagePath'] as String));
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
      );
      _snack(messenger, 'Teşekkürler, bildiriminiz bize ulaştı.');
    } on StoryGenerationException catch (e) {
      _snack(messenger, e.message); // Kullanıcıya göre yazılmış mesaj.
    } catch (e) {
      // Beklenmeyen hata: teknik metni ekrana değil, yalnızca konsola yaz.
      debugPrint('Bildirim gönderilemedi: $e');
      _snack(messenger, 'Bildirim şu an gönderilemedi. Lütfen biraz sonra tekrar dene.');
    }
  }

  /// Mesajı, alttaki sayfa/ileri-geri oklarının ÜSTÜNDE yüzen bir şerit olarak gösterir.
  /// (Eskiden varsayılan şerit ekranın dibine yapışıp ~4 sn boyunca okları örtüyordu.)
  void _snack(ScaffoldMessengerState messenger, String text) =>
      showMagicSnack(messenger, text, bottomMargin: 96);

  /// Resimsiz sayfalarda (resim üretimi kapalıyken) boş bir kare yerine küçük
  /// bir süs gösterilir; metne daha çok yer kalır.
  Widget _buildNoImageOrnament(double w) {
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
    final image = StoryImages.provider(pageData['imagePath'] as String);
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
        if (image == null)
          _buildNoImageOrnament(w)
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
            // Yazılar uzun olursa diye kaydırılabilir alan
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              // Butonların üstünü örtmemesi için bottom padding'i 100 verdik
              padding: const EdgeInsets.only(left: 14, right: 14, bottom: 100, top: 40),
              child: Column(
                children: [
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.fredoka(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                      color: const Color(0xFF3E2723),
                    ),
                  ),
                  // Masalın yapay zekâ ile yazıldığını ebeveyn de, çocuk da görsün.
                  if (isLastPage) ...[
                    const SizedBox(height: 18),
                    Text(
                      '✨ Bu masal yapay zekâ ile yazıldı.',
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
            ),
          ),
        ),
      ],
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
            'Bildirdiğinizde masalın metni (çocuğun adı çıkarılarak) ve yazdığınız neden bize gönderilir '
            've 30 gün saklanır.',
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
