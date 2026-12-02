import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/billing_service.dart';
import '../../services/flutter_story_service.dart';
import '../../services/story_illustrator.dart';
import '../widgets/credits_paywall.dart';
import '../widgets/magic_dialog.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magical_clouds.dart';
import '../widgets/routes.dart';
import 'saved_stories.dart';
import 'story_draft_store.dart';
import 'story_reading_screen.dart';
import 'story_request.dart';

class GeneratingStoryScreen extends StatefulWidget {
  final StoryRequest request;

  /// Resimli masalda "Resimleri beklemeden oku" düğmesi bu süreden sonra çıkar.
  static const skipOfferDelay = Duration(seconds: 15);

  /// Normalde null (gerçek servis kullanılır). Testlerde sahte bir servis vermek için.
  @visibleForTesting
  final StoryService? service;

  /// Testlerde gerçek Google Play yerine sahte mağaza (masal hakkı bittiğinde).
  @visibleForTesting
  final BillingGateway? billing;

  const GeneratingStoryScreen({
    super.key,
    required this.request,
    this.service,
    this.billing,
  });

  @override
  State<GeneratingStoryScreen> createState() => _GeneratingStoryScreenState();
}

class _GeneratingStoryScreenState extends State<GeneratingStoryScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late final StoryService _storyService = widget.service ?? StoryService();
  bool _isGenerating = false;

  /// Masal yazıldı, ilk iki resim bekleniyor: o sıradaki resim işi.
  StoryIllustration? _illustrating;

  bool _offerSkip = false;
  Timer? _skipTimer;

  /// İlk iki resim belli olunca ya da kullanıcı beklemek istemeyince tamamlanır.
  Completer<void>? _opening;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _generate();
  }

  @override
  void dispose() {
    _skipTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _openNow() {
    final opening = _opening;
    if (opening != null && !opening.isCompleted) opening.complete();
  }

  /// Masal, 1. ve 2. sayfanın resmi belli olunca açılır (3 ve 4 arkadan gelir).
  Future<void> _waitForOpeningImages(StoryIllustration illustration) async {
    final opening = _opening = Completer<void>();
    void check() {
      if (illustration.openingPagesSettled) _openNow();
    }

    illustration.addListener(check);
    setState(() => _illustrating = illustration);
    _skipTimer = Timer(GeneratingStoryScreen.skipOfferDelay, () {
      if (mounted) setState(() => _offerSkip = true);
    });
    check();
    await opening.future;
    _skipTimer?.cancel();
    illustration.removeListener(check);
  }

  Future<void> _generate() async {
    _isGenerating = true;
    try {
      final story = await _storyService.generateStory(widget.request);
      final draft = StoryDraft(
        request: widget.request,
        pages: [
          for (final p in story.pages) SavedStoryPage(page: p.page, text: p.text, imagePath: p.imagePath),
        ],
        imageJob: story.imageJob,
      );
      // Masal telefona ulaştı: kaydedilene ya da silinene kadar taslak olarak durur. Kullanıcı
      // beklerken "Çık" demiş olsa da (ekran yok) kaybolmaz; ana menü onu yeniden sunar.
      // (Beklenmez: dosya yazılırken masalın açılması gecikmesin.)
      unawaited(StoryDraftStore.save(draft));

      // Resimli masal: resimler arka planda sırayla istenir; ekran kapansa da sürer.
      final job = story.imageJob;
      StoryIllustration? illustration;
      if (job != null) {
        illustration = IllustrationService.obtain(job: job, pageImages: draft.pageImages, drawer: _storyService);
        unawaited(illustration.start());
      }
      if (!mounted) return;
      if (illustration != null) {
        await _waitForOpeningImages(illustration);
        if (!mounted) return;
      }
      _isGenerating = false;

      Navigator.of(context).pushReplacement(AppRoutes.fade(
        StoryReadingScreen(request: widget.request, pages: draft.pageMaps, illustration: illustration),
        duration: const Duration(milliseconds: 500),
      ));
    } catch (e) {
      if (!mounted) return;
      _isGenerating = false;
      _showErrorDialog(
        e is StoryGenerationException
            ? e
            : StoryGenerationException('Masal oluşturulurken beklenmedik bir sorun oluştu.'),
      );
    }
  }

  void _handleBack() {
    if (_isGenerating) {
      _confirmLeave();
    } else {
      Navigator.of(context).pop();
    }
  }

  /// Masal hazırlanırken çıkmak isteyene uyarı. Masal arka planda hazırlanmaya devam eder: telefona
  /// ulaşınca taslak olarak saklanır; ulaşmazsa sonraki masalda yeni hak düşmez (2 gün içinde).
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => MagicDialog(
        title: 'Masal hazırlanıyor ✨',
        message: _illustrating == null
            ? 'Şimdi çıkarsanız masal hazırlanmaya devam eder; hazır olunca "Maceramı Başlat" dediğinizde sizi bekler. '
                'Yine de çıkmak istiyor musunuz?'
            : 'Masalınız yazıldı, resimleri çiziliyor. Şimdi çıkarsanız "Maceramı Başlat" dediğinizde sizi bekler. '
                'Yine de çıkmak istiyor musunuz?',
        actions: [
          MagicDialogAction('Çık', () => Navigator.of(ctx).pop(true)),
          MagicDialogAction('Beklerim', () => Navigator.of(ctx).pop(false), kind: MagicActionKind.primary),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  /// Ana sayfaya (yığındaki ilk sayfa) döner: tüm masal sihirbazı kapanır.
  void _goHome() => Navigator.of(context).popUntil((route) => route.isFirst);

  /// Hata penceresi, hatanın türüne göre farklı yollar sunar. "Tekrar Dene"
  /// yalnızca geçici sorunlarda anlamlıdır; hak bittiğinde ya da seçimler
  /// reddedildiğinde aynı isteği yeniden göndermek aynı hatayı verir.
  void _showErrorDialog(StoryGenerationException error) {
    if (error.kind == GenerationFailure.noCredits) {
      _offerCredits(error);
      return;
    }
    final String title;
    final List<MagicDialogAction> Function(BuildContext ctx) actions;

    switch (error.kind) {
      case GenerationFailure.noCredits: // _offerCredits ile yukarıda ele alındı
      case GenerationFailure.quotaExhausted:
        title = 'Bugünlük bu kadar ✨';
        actions = (ctx) => [
              MagicDialogAction(
                'Tamam',
                () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  // Bugün yeni masal yok: tüm sihirbazı kapatıp ana menüye dön.
                  _goHome();
                },
                kind: MagicActionKind.primary,
              ),
            ];
      case GenerationFailure.changeChoices:
        title = 'Seçimlerinizi değiştirelim 🌈';
        actions = (ctx) => [
              MagicDialogAction(
                'Seçimlere dön',
                () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  Navigator.of(context).pop(); // seçim ekranına geri dön
                },
                kind: MagicActionKind.primary,
              ),
            ];
      case GenerationFailure.transient:
        title = 'Bir şeyler ters gitti 🌧️';
        actions = (ctx) => [
              MagicDialogAction('Vazgeç', () {
                Navigator.of(ctx).pop(); // dialog'u kapat
                _goHome(); // masal sihirbazından çıkıp ana sayfaya dön
              }),
              MagicDialogAction(
                'Tekrar Dene',
                () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  _generate(); // tekrar dene
                },
                kind: MagicActionKind.primary,
              ),
            ];
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => MagicDialog(
        title: title,
        message: error.message,
        actions: actions(ctx),
      ),
    );
  }

  /// Masal hakkı bitmişse (ör. başka bir yerde kullanıldı): hak alma penceresi. Hak alınırsa masal
  /// kendiliğinden yazılmaya devam eder; alınmazsa ana menüye dönülür (seçimler kaybolmaz diye
  /// sorulmaz: hak olmadan aynı seçimlerle yazılamaz).
  Future<void> _offerCredits(StoryGenerationException error) async {
    final bought = await CreditsPaywall.offer(context, credits: error.credits, billing: widget.billing);
    if (!mounted) return;
    if (bought) {
      _generate();
    } else {
      _goHome();
    }
  }

  // İçerik (ayıcık, kitaplar, düşünce balonu, yazılar) 390x844'lük bir ekrana
  // (iPhone 14) göre elle ayarlanmış mutlak konumlarla yerleştirilmişti. Bu
  // yüzden daha kısa ekranlarda (iPhone SE/8, 360x640/720/780...) balon yazısı
  // ekranın üstünden taşıyordu. Artık içerik bu "tasarım tuvali"nde kurulup
  // ekrana sığacak şekilde orantılı küçültülüyor: 390x844'te görünüm birebir
  // aynı, küçük ekranlarda her şey aynı oranda küçülüyor.
  static const double _designW = 390;
  static const double _designH = 844;
  // 844 - tipik üst (47) ve alt (34) güvenli alan payı.
  static const double _canvasH = 763;

  /// Alttaki bekleme mesajı ve düğmesinin kapladığı yükseklik (büyük yazı ayarında uzar).
  static double _imageWaitHeight(BuildContext context) =>
      80 + 60 * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.7);

  /// Masal yazıldı, ilk resimler bekleniyor. Bir süre sonra beklemeden okuma seçeneği çıkar.
  Widget _buildImageWait() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E7),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD9B45C), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x445C3A14), blurRadius: 8, offset: Offset(0, 4))],
              ),
              child: Text(
                'Masalınız yazıldı! İlk resimler çiziliyor… 🎨',
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFF5C3A16)),
              ),
            ),
            if (_offerSkip) ...[
              const SizedBox(height: 10),
              MagicButton(
                action: MagicDialogAction('Resimleri beklemeden oku', _openNow, kind: MagicActionKind.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const h = _designH;
    const w = _designW;

    // Android'in sistem geri tuşu da önce uyarı göstersin.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ─── ARKA PLAN GÖRSELİ ───
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/arkaplan.jpg'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),

          // ─── YÜKLENİYOR İÇERİĞİ ───
          SafeArea(
            child: Padding(
              // Resimler beklenirken alttaki mesaj ve düğmeye yer açılır; içerik orantılı küçülür.
              padding: EdgeInsets.only(bottom: _illustrating == null ? 0 : _imageWaitHeight(context)),
              child: Center(
              child: FittedBox(
                // Ekran tuvalden küçükse orantılı küçült; büyükse olduğu gibi bırak.
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: _designW,
                  height: _canvasH,
                  child: Padding(
                padding: const EdgeInsets.only(top: h * 0.10 + 14), // (+14: bulutun üst kenarı durum çubuğuna girmesin) Bütün yapıyı (ayıcık ve kitap) biraz yukarı kaldırdık (0.16'dan 0.10'a düştü)
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                  // Ayıcık resmi ve altındaki yeni görsel (Zıplama efekti kaldırıldı, boyutu büyütüldü)
                  Transform.scale(
                    scale: 1.4, // 1.6'dan 1.4'e düşürüldü (ikisi aynı oranda küçüldü)
                    child: SizedBox(
                      width: w * 0.9, 
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        clipBehavior: Clip.none,
                        children: [
                          // Ayıcığın altına eklenen yeni fotoğraf (Kitaplar)
                          Positioned(
                            bottom: -150, // Kitapları daha da aşağı indirdik
                            left: 0,
                            right: 0,
                            child: Center(
                              child: Image.asset(
                                'assets/images/yeni_kitap.webp',
                                width: w * 0.65, // Kitapları biraz küçülttük
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          // Ana ayıcık görseli ve yanındaki bulut
                          Transform.translate(
                            // Ayıcık ve kazan en üstteki kitabın kapağına basar. (-10'da kazanın
                            // ayakları kapağın ön kenarının ~16-30 px (kitap resmi pikseli) önünde,
                            // kitabın sırtının üstünde havada kalıyordu; -20'de ikisinin ayakları da
                            // kapağın ortasına yakın. Ölçümler testte: generating_story_screen_test.)
                            offset: const Offset(0, -20),
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                Image.asset(
                                  'assets/images/ayicik_karistiriyor.webp',
                                  fit: BoxFit.contain,
                                ),
                                // Ayıcığın yanındaki bilgilendirici bulut
                                Positioned(
                                  // Ayıcık 10 yukarı alındığında balon ekranda aynı yerde kalsın diye
                                  // -180'den -170'e (balon ayıcığa göre konumlanır).
                                  top: -170,
                                  right: 60, // Sola doğru kaydırdık
                                  child: SizedBox(
                                    width: w * 0.60, // Bulut genişliği
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Image.asset(
                                          'assets/images/dusunce_balonu.webp',
                                          fit: BoxFit.contain,
                                        ),
                                        // Bulut içindeki bilgilendirme yazısı
                                        Transform.translate(
                                          offset: const Offset(-10, -145), // Çok az daha yukarı aldık
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 20.0),
                                            child: Text(
                                              "Size özel masal\nhazırlıyorum...\nBu sihirli işlem\nbiraz sürebilir.",
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.berkshireSwash(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                                color: const Color(0xFF6D4C41),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: h * 0.24), // Ayıcık yukarı çıktığı için yazıyla arasındaki boşluğu açtık

                  // "Masalınız oluşturuluyor..." metni
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Opacity(
                        opacity: 0.6 + (0.4 * _controller.value),
                        child: child,
                      );
                    },
                    child: Text(
                      'Masalınız\noluşturuluyor...',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fredoka(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        color: const Color(0xFF5C3A16),
                        shadows: [
                          Shadow(
                            color: Colors.white.withValues(alpha: 0.8),
                            offset: const Offset(0, 2),
                            blurRadius: 4,
                          ),
                          const Shadow(
                            color: Color(0x33805020),
                            offset: Offset(0, 4),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: h * 0.02),

                  // Küçük bir yükleme çubuğu veya sihirli noktalar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (index) {
                      return AnimatedBuilder(
                        animation: _controller,
                        builder: (context, child) {
                          double delay = index * 0.2;
                          double val = (_controller.value - delay).clamp(0.0, 1.0);
                          return Transform.scale(
                            scale: 0.8 + (0.4 * math.sin(val * math.pi)),
                            child: Opacity(
                              opacity: 0.5 + (0.5 * math.sin(val * math.pi)),
                              child: child,
                            ),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: Color(0xFF5C3A16), // Yazıyla aynı kahverengi
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x445C3A16), // Gölgelendirmesi de uyumlu kahverengi tonu
                                blurRadius: 6,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
                ),
              ),
          ),
        ),
          ),

        // ─── GERİ BUTONU (Kullanıcı beklerken vazgeçmek isterse) ───
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              child: MagicIconButton.back(onTap: _handleBack),
            ),
          ),

          // ─── EKRANIN EN ALTINDAKİ SİHİRLİ BULUTLAR ───
          Positioned(
            bottom: -20,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: CustomPaint(
                painter: MagicalCloudsPainter(),
              ),
            ),
          ),

          // ─── RESİMLER BEKLENİRKEN (bulutların üstünde, dokunulabilir) ───
          if (_illustrating != null)
            Positioned(
              left: 24,
              right: 24,
              bottom: 20,
              child: SafeArea(child: _buildImageWait()),
            ),
        ],
      ),
      ),
    );
  }
}
