import 'dart:ui' show ImageFilter;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'story_reading_screen.dart';

class GeneratingStoryScreen extends StatefulWidget {
  final String name;
  final int age;
  final String gender;

  const GeneratingStoryScreen({
    super.key,
    required this.name,
    required this.age,
    required this.gender,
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

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ─── ARKA PLAN GÖRSELİ ───
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/arkaplan_iki_bulut.jpg'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),

          // ─── YÜKLENİYOR İÇERİĞİ ───
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Ayıcık animasyonu (hafifçe zıplama/büyüme efekti)
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(0, -10 * math.sin(_controller.value * math.pi)),
                        child: child,
                      );
                    },
                    child: SizedBox(
                      width: w * 0.8,
                      child: Image.asset(
                        'assets/images/ayicik_dolu.webp',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  SizedBox(height: h * 0.05),
                  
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
                      style: TextStyle(
                        fontFamily: 'Fredoka',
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
                  SizedBox(height: h * 0.05),
                  
                  // ─── TEST BUTONU (Geliştirme aşaması için) ───
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const StoryReadingScreen()),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD9B45C),
                      foregroundColor: const Color(0xFF5C3A16),
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 4,
                    ),
                    child: const Text(
                      'Test: Masalı Oku',
                      style: TextStyle(
                        fontFamily: 'Fredoka',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // ─── GERİ BUTONU (Kullanıcı beklerken vazgeçmek isterse) ───
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0x66FFF6E4), // Daha şeffaf bir krem rengi (Glassmorphism)
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x99D9B45C), width: 2),
                      // BoxShadow'u kaldırdık çünkü BackdropFilter ile birlikte garip görünebiliyor, şeffaflık kendi başına yeterli
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF5C3A16)),
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                ),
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
    );
  }
}
