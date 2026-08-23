import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'onboarding_screen.dart';
import 'theme_selection_screen.dart';

class LoadingAnimationScreen extends StatefulWidget {
  final String name;
  final int age;
  final String gender;

  const LoadingAnimationScreen({
    super.key,
    required this.name,
    required this.age,
    required this.gender,
  });

  @override
  State<LoadingAnimationScreen> createState() => _LoadingAnimationScreenState();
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

class _LoadingAnimationScreenState extends State<LoadingAnimationScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // 6 saniyede bir tam tur atan periler
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  }

  // Yıldız GIF'lerinin uçup hareket yönüne dönmesini sağlayan yardımcı fonksiyon
  Widget _buildMovingStar(double t, Size size, {
    required double cx, required double cy,
    required double rx, required double ry,
    required double speed, required double phase,
    required Color color, required double starSize,
  }) {
    double time = t * speed * pi * 2 + phase;
    double timeY = t * speed * pi * 4 + phase;
    
    double x = cx + sin(time) * rx;
    double y = cy + sin(timeY) * ry;
    
    double dx = cos(time) * speed * pi * 2 * rx;
    double dy = cos(timeY) * speed * pi * 4 * ry;
    
    // Yön açısı (GIF'in kendi yönüne göre gerekirse pi eklenebilir/çıkarılabilir)
    // Şimdilik GIF sağa doğru uçuyormuş gibi varsayıyoruz. 
    double angle = atan2(dy, dx);
    
    return Positioned(
      left: x - starSize * 4, // Boyuta göre yeniden ortalandı
      top: y - starSize * 4,
      child: Transform.rotate(
        angle: angle,
        child: SizedBox(
          width: starSize * 8, // Yıldızları yaklaşık 2 kat daha büyük göstermek için 4'ten 8'e çıkarıldı
          height: starSize * 8,
          // GIF'i istediğimiz renklere (Sarı, Pembe, Mavi vs.) boyamak için ColorFiltered kullanıyoruz
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
              color.withOpacity(0.8), 
              BlendMode.srcIn, // Beyaz renkli GIF'i tamamen bu renkle kaplar
            ),
            child: Image.asset(
              'assets/images/magic_star.gif',
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 1.1,
            colors: [
              Color(0xFFFFFDF9), // Orta kısım: Neredeyse beyaz, çok uçuk krem
              Color(0xFFFFC070), // Kenarlar: Daha koyu tatlı turuncu/şeftali
            ],
            stops: [0.1, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // ─── EKRANIN EN ARKASINDAKİ (BACKGROUND) UÇUŞAN YILDIZLAR ───
            // Bu sayede butonların veya logonun KESİNLİKLE üstüne çıkamazlar!
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  double t = _controller.value;
                  Size size = MediaQuery.of(context).size;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // TOP STARS (Köşelere hapsedildi, uçuş çapı küçültüldü)
                      _buildMovingStar(t, size, cx: size.width * 0.15, cy: 100, rx: 20, ry: 15, speed: 1.5, phase: 0, color: const Color(0xFFFFD54F), starSize: 35),
                      _buildMovingStar(t, size, cx: size.width * 0.85, cy: 120, rx: 20, ry: 15, speed: 1.2, phase: pi, color: const Color(0xFFFF8A65), starSize: 40),
                      _buildMovingStar(t, size, cx: size.width * 0.05, cy: 40, rx: 15, ry: 10, speed: 1.8, phase: pi / 2, color: const Color(0xFFFF80AB), starSize: 25),
                      _buildMovingStar(t, size, cx: size.width * 0.95, cy: 50, rx: 15, ry: 10, speed: 1.4, phase: pi / 4, color: const Color(0xFF81D4FA), starSize: 30),
                      _buildMovingStar(t, size, cx: size.width * 0.5, cy: 20, rx: 20, ry: 5, speed: 1.6, phase: -pi / 3, color: const Color(0xFFA5D6A7), starSize: 20),
                      
                      // BOTTOM STARS (Butonların çok altına hapsedildi, uçuş çapı küçültüldü)
                      _buildMovingStar(t, size, cx: size.width * 0.15, cy: size.height - 80, rx: 20, ry: 15, speed: 1.5, phase: 0, color: const Color(0xFFFFD54F), starSize: 35),
                      _buildMovingStar(t, size, cx: size.width * 0.85, cy: size.height - 90, rx: 20, ry: 15, speed: 1.2, phase: pi / 2, color: const Color(0xFFFF8A65), starSize: 25),
                      _buildMovingStar(t, size, cx: size.width * 0.35, cy: size.height - 50, rx: 15, ry: 10, speed: 1.8, phase: pi, color: const Color(0xFFFF80AB), starSize: 30),
                      _buildMovingStar(t, size, cx: size.width * 0.65, cy: size.height - 60, rx: 15, ry: 10, speed: 1.4, phase: -pi / 2, color: const Color(0xFF81D4FA), starSize: 30),
                      _buildMovingStar(t, size, cx: size.width * 0.5, cy: size.height - 100, rx: 20, ry: 5, speed: 1.6, phase: pi / 4, color: const Color(0xFFA5D6A7), starSize: 20),
                    ],
                  );
                },
              ),
            ),

          // ─── GİF OYNATICI VE BUTON ───
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              children: [
              // BÜYÜK GİF LOGO
              Align(
                alignment: Alignment.topCenter,
                heightFactor: 0.73, 
                child: Image.asset(
                  'assets/images/adsiztasarim_ezgi.gif',
                  fit: BoxFit.contain,
                  height: 420, 
                ),
              ),
                  
                  // EFSANE 3D ALTIN YAZI 
                  Align(
                    alignment: Alignment.center,
                    heightFactor: 0.6, 
                    child: Image.asset(
                      'assets/images/benim_masalim_3d_v3.png',
                      fit: BoxFit.contain,
                      width: size.width * 0.65, 
                    ),
                  ),
                  
                  const SizedBox(height: 50), // Yazı ile butonlar arasındaki standart boşluk
                  
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).push(PageRouteBuilder(
                            pageBuilder: (context, a1, a2) => ThemeSelectionScreen(
                              name: widget.name,
                              age: widget.age,
                              gender: widget.gender,
                            ),
                            transitionsBuilder: (context, anim, a2, child) =>
                                FadeTransition(opacity: anim, child: child),
                            transitionDuration: const Duration(milliseconds: 500),
                          ));
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFE0B0),
                          foregroundColor: const Color(0xFF263238),
                          elevation: 12,
                          shadowColor: const Color(0xFFFFE0B0).withOpacity(0.45),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22)),
                        ),
                        child: Text(
                          'Maceramı Başlat',
                          style: GoogleFonts.cinzel(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // KÜTÜPHANE BUTONU
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          // TODO: Navigate to Kütüphane
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFE0B0),
                          foregroundColor: const Color(0xFF263238),
                          elevation: 8,
                          shadowColor: const Color(0xFFFFE0B0).withOpacity(0.45),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22)),
                        ),
                        child: Text(
                          'Kütüphane',
                          style: GoogleFonts.cinzel(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // PROFİL VE BAŞARILAR BUTONU
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          // TODO: Navigate to Profil ve Başarılar
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFE0B0),
                          foregroundColor: const Color(0xFF263238),
                          elevation: 8,
                          shadowColor: const Color(0xFFFFE0B0).withOpacity(0.45),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22)),
                        ),
                        child: Text(
                          'Profil ve Başarılar',
                          style: GoogleFonts.cinzel(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 40), // Ekranın en altında biraz nefes boşluğu
                ],
              ),
            ),
          // ─── GERİ BUTONU ───
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE0B0).withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF263238)),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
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
        ], // <-- Closes children of Stack
        ), // <-- Closes Stack
      ), // <-- Closes Container
    ); // <-- Closes Scaffold
  }
}
