import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/flutter_story_service.dart';
import '../widgets/magical_clouds.dart';
import '../widgets/routes.dart';
import 'story_reading_screen.dart';
import 'story_request.dart';

class GeneratingStoryScreen extends StatefulWidget {
  final StoryRequest request;

  /// Normalde null (gerçek servis kullanılır). Testlerde sahte bir servis vermek için.
  @visibleForTesting
  final StoryService? service;

  const GeneratingStoryScreen({
    super.key,
    required this.request,
    this.service,
  });

  @override
  State<GeneratingStoryScreen> createState() => _GeneratingStoryScreenState();
}

class _GeneratingStoryScreenState extends State<GeneratingStoryScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late final StoryService _storyService = widget.service ?? StoryService();
  bool _isGenerating = false;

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
    _controller.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    _isGenerating = true;
    try {
      final generated = await _storyService.generateStory(widget.request);
      if (!mounted) {
        // Kullanıcı beklerken "Çık" demişti: masal hiçbir yerde gösterilmeyecek,
        // indirilen resimler diskte yetim kalmasın.
        await StoryImages.deleteAll(generated.map((p) => p.imagePath));
        return;
      }
      _isGenerating = false;

      final pages = generated
          .map((p) => {'page': p.page, 'text': p.text, 'imagePath': p.imagePath})
          .toList();

      Navigator.of(context).pushReplacement(AppRoutes.fade(
        StoryReadingScreen(request: widget.request, pages: pages),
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

  /// Masal hazırlanırken çıkmak isteyene uyarı. Sunucu çıktıktan sonra da
  /// masalı üretmeye devam eder ve günlük hakkından düşer, masal ise kaybolur.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Masal hazırlanıyor ✨'),
        content: const Text(
          'Şimdi çıkarsan bu masal kaybolacak ve günlük masal hakkından düşülecek. Yine de çıkmak istiyor musun?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Çık')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Beklerim')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  /// Hata penceresi, hatanın türüne göre farklı yollar sunar. "Tekrar Dene"
  /// yalnızca geçici sorunlarda anlamlıdır; hak bittiğinde ya da seçimler
  /// reddedildiğinde aynı isteği yeniden göndermek aynı hatayı verir.
  void _showErrorDialog(StoryGenerationException error) {
    final String title;
    final List<Widget> Function(BuildContext ctx) actions;

    switch (error.kind) {
      case GenerationFailure.quotaExhausted:
        title = 'Bugünlük bu kadar ✨';
        actions = (ctx) => [
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  // Bugün yeni masal yok: tüm sihirbazı kapatıp ana menüye dön.
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                child: const Text('Tamam'),
              ),
            ];
      case GenerationFailure.changeChoices:
        title = 'Seçimlerini değiştirelim 🌈';
        actions = (ctx) => [
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  Navigator.of(context).pop(); // seçim ekranına geri dön
                },
                child: const Text('Seçimlere dön'),
              ),
            ];
      case GenerationFailure.transient:
        title = 'Bir şeyler ters gitti 🌧️';
        actions = (ctx) => [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  Navigator.of(context).pop(); // seçim ekranına geri dön
                },
                child: const Text('Vazgeç'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop(); // dialog'u kapat
                  _generate(); // tekrar dene
                },
                child: const Text('Tekrar Dene'),
              ),
            ];
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title),
        content: Text(error.message),
        actions: actions(ctx),
      ),
    );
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
                            offset: const Offset(0, -10), // Ayıcığı kitaplara oturttuk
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
                                  top: -180, // Balonu bayağı bir yukarı kaldırdık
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
                                              "Sana özel masal\nhazırlıyorum...\nBu sihirli işlem\nbiraz sürebilir.",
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

        // ─── GERİ BUTONU (Kullanıcı beklerken vazgeçmek isterse) ───
          Positioned(
            top: 16,
            left: 0,
            child: SafeArea(
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Geri',
                icon: const Icon(Icons.chevron_left, color: Colors.black, size: 34),
                onPressed: _handleBack,
              ),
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
        ],
      ),
      ),
    );
  }
}
