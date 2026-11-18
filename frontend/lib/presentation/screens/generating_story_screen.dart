import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/flutter_story_service.dart';
import 'story_reading_screen.dart';
import 'story_request.dart';

class GeneratingStoryScreen extends StatefulWidget {
  final StoryRequest request;

  const GeneratingStoryScreen({
    super.key,
    required this.request,
  });

  @override
  State<GeneratingStoryScreen> createState() => _GeneratingStoryScreenState();
}

// ─── EKRANIN ALTINDAKİ SİHİRLİ BULUTLAR ───
class MagicalCloudsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24.0);

    // Renkli auralar
    paint.color = const Color(0xFFFFCDD2).withOpacity(0.6); // Uçuk pembe
    canvas.drawCircle(Offset(size.width * 0.15, size.height), 100, paint);

    paint.color = const Color(0xFFB3E5FC).withOpacity(0.6); // Uçuk mavi
    canvas.drawCircle(Offset(size.width * 0.85, size.height), 120, paint);

    paint.color = const Color(0xFFFFF9C4).withOpacity(0.6); // Uçuk sarı
    canvas.drawCircle(Offset(size.width * 0.5, size.height + 20), 140, paint);

    // Beyaz, puf puf bulut merkezleri
    paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
    paint.color = Colors.white.withOpacity(0.9);
    canvas.drawCircle(Offset(size.width * 0.15, size.height + 20), 70, paint);
    canvas.drawCircle(Offset(size.width * 0.4, size.height + 40), 90, paint);
    canvas.drawCircle(Offset(size.width * 0.6, size.height + 30), 80, paint);
    canvas.drawCircle(Offset(size.width * 0.85, size.height + 30), 90, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GeneratingStoryScreenState extends State<GeneratingStoryScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final _storyService = StoryService();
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
      if (!mounted) return;
      _isGenerating = false;

      final pages = generated
          .map((p) => {'page': p.page, 'text': p.text, 'imagePath': p.imagePath})
          .toList();

      Navigator.of(context).pushReplacement(PageRouteBuilder(
        pageBuilder: (context, a1, a2) => StoryReadingScreen(
          request: widget.request,
          pages: pages,
        ),
        transitionsBuilder: (context, anim, a2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ));
    } catch (e) {
      if (!mounted) return;
      _isGenerating = false;
      final message = e is StoryGenerationException
          ? e.message
          : 'Masal oluşturulurken beklenmedik bir sorun oluştu.';
      _showErrorDialog(message);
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

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Bir şeyler ters gitti 🌧️'),
        content: Text(message),
        actions: [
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;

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
              child: Padding(
                padding: EdgeInsets.only(top: h * 0.10), // Bütün yapıyı (ayıcık ve kitap) biraz yukarı kaldırdık (0.16'dan 0.10'a düştü)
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
                            color: Colors.white.withOpacity(0.8),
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

        // ─── GERİ BUTONU (Kullanıcı beklerken vazgeçmek isterse) ───
          Positioned(
            top: 16,
            left: 0,
            child: SafeArea(
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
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
