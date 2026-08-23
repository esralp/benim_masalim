import 'dart:ui' show ImageFilter;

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
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;
    final buttonWidth = w * 0.70;
    final buttonGap = h * 0.013;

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

          // ─── KİTAP, LOGO VE BUTONLAR ───
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  SizedBox(height: h * 0.12),
                  SizedBox(
                    width: w * 0.70,
                    child: RepaintBoundary(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          // GÖLGE — kitabın siluetini alır, dikdörtgen değildir
                          Transform.translate(
                            offset: const Offset(0, 12),
                            child: ImageFiltered(
                              imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                              child: Image.asset(
                                'assets/images/kitap.png',
                                fit: BoxFit.contain,
                                color: const Color(0x735C3A14),
                                colorBlendMode: BlendMode.srcIn,
                              ),
                            ),
                          ),

                          // KİTAP
                          Image.asset(
                            'assets/images/kitap.png',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: w * 0.55,
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  SizedBox(height: h * 0.035),
                  SizedBox(
                    width: buttonWidth,
                    child: Column(
                      children: [
                        _tabelaButon(
                          asset: 'assets/images/buton_ahsap_yeni.png',
                          yazi: 'Maceramı Başlat',
                          yaziRengi: const Color(0xFFFFF0D0),
                          golgeRengi: const Color(0xCC3A2208),
                          yaziSolOran: 0.22,
                          onTap: () {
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
                        ),
                        SizedBox(height: buttonGap),
                        _tabelaButon(
                          asset: 'assets/images/buton_gumus_yeni.png',
                          yazi: 'Kütüphane',
                          yaziRengi: const Color(0xFF3E4A55),
                          golgeRengi: const Color(0x88FFFFFF),
                          yaziSolOran: 0.11,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Yakında! 📚')),
                            );
                          },
                        ),
                        SizedBox(height: buttonGap),
                        _tabelaButon(
                          asset: 'assets/images/buton_koyu_yeni.png',
                          yazi: 'Profil ve Başarılar',
                          yaziRengi: const Color(0xFFF5D9A8),
                          golgeRengi: const Color(0xCC241202),
                          yaziSolOran: 0.22,
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Yakında! 🏆')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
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
                  color: const Color(0xCCFFF6E4),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x99D9B45C), width: 2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33805020), blurRadius: 8, offset: Offset(0, 2)),
                  ],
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

  Widget _tabelaButon({
    required String asset,
    required String yazi,
    required Color yaziRengi,
    required Color golgeRengi,
    required VoidCallback onTap,
    double yaziSolOran = 0.32,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 3.066,
        child: RepaintBoundary(
          child: Stack(
            clipBehavior: Clip.none,          // ÖNEMLİ: bulanıklık dışarı taşabilsin
            alignment: Alignment.center,
            children: [
              // GÖLGE — görselin siluetini alır, dikdörtgen değildir
              Transform.translate(
                offset: const Offset(0, 9),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                  child: Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    color: const Color(0x8C5C3A14),   // sıcak kahve, %55 opak
                    colorBlendMode: BlendMode.srcIn,  // şekli alıp tek renge boyar
                  ),
                ),
              ),

              // BUTON
              Image.asset(asset, fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium),

              // YAZI
              LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  return Stack(
                    children: [
                      Positioned(
                        left: w * yaziSolOran,   // ikonun bittiği yer
                        right: w * 0.06,         // sağ kenar payı
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Text(
                            yazi,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Fredoka',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: yaziRengi,
                              shadows: [Shadow(color: golgeRengi,
                                               offset: const Offset(0,1.5), blurRadius: 3)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
