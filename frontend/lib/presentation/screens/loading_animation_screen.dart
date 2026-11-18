import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'story_selection_screen.dart';
import 'library_screen.dart';
import 'profile_screen.dart';
import 'global_state.dart';
import 'story_request.dart';
import '../widgets/bouncing_button.dart';
import '../../utils/sound_helper.dart';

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

class _LoadingAnimationScreenState extends State<LoadingAnimationScreen> {
  bool _isPrecaching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isPrecaching) {
      _isPrecaching = true;
      // İlerideki sayfalarda (hikaye oluşturma, okuma vb.) kullanılacak
      // ağır görselleri önceden belleğe yüklüyoruz ki sayfa geçişinde gecikme olmasın.
      precacheImage(const AssetImage('assets/images/arkaplan.jpg'), context);
      precacheImage(const AssetImage('assets/images/ayicik_karistiriyor.webp'), context);
      precacheImage(const AssetImage('assets/images/ayicik_alt_resim2.webp'), context);
      precacheImage(const AssetImage('assets/images/parsomen_yirtik.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_ahsap_yeni.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_gumus_yeni.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_koyu_yeni.webp'), context);
    }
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
                                'assets/images/kitap.webp',
                                fit: BoxFit.contain,
                                color: const Color(0x735C3A14),
                                colorBlendMode: BlendMode.srcIn,
                              ),
                            ),
                          ),

                          // KİTAP
                          Image.asset(
                            'assets/images/kitap.webp',
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: w * 0.55,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        // LOGO İÇİN GÖLGE KATMANI
                        Transform.translate(
                          offset: const Offset(0, 6),
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Image.asset(
                              'assets/images/logo.webp',
                              fit: BoxFit.contain,
                              color: const Color(0x735C3A14),
                              colorBlendMode: BlendMode.srcIn,
                            ),
                          ),
                        ),
                        // GERÇEK LOGO
                        Image.asset(
                          'assets/images/logo.webp',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: h * 0.035),
                  SizedBox(
                    width: buttonWidth,
                    child: Column(
                      children: [
                        _tabelaButon(
                          asset: 'assets/images/buton_ahsap_yeni.webp',
                          yazi: 'Maceramı Başlat',
                          yaziRengi: const Color(0xFFFFF0D0),
                          golgeRengi: const Color(0xCC3A2208),
                          yaziSolOran: 0.22,
                          onTap: () {
                            SoundHelper.playClickSound(); // Ahşap buton sesini çal
                            final active = GlobalState.activeProfile;
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (context, animation, secondaryAnimation) => StorySelectionScreen(
                                  request: StoryRequest(
                                    childId: active.id,
                                    name: active.name,
                                    age: active.age,
                                    gender: active.gender,
                                  ),
                                ),
                                transitionDuration: const Duration(milliseconds: 600),
                                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0); 
                                  const end = Offset.zero;
                                  const curve = Curves.easeInOutCubic; 
                                  var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                  var offsetAnimation = animation.drive(tween);
                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                        SizedBox(height: buttonGap),
                        _tabelaButon(
                          asset: 'assets/images/buton_gumus_yeni.webp',
                          yazi: 'Kütüphane',
                          yaziRengi: const Color(0xFF3E4A55),
                          golgeRengi: const Color(0x88FFFFFF),
                          yaziSolOran: 0.11,
                          onTap: () {
                            SoundHelper.playClickSound();
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (context, animation, secondaryAnimation) => const LibraryScreen(),
                                transitionDuration: const Duration(milliseconds: 600),
                                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0); 
                                  const end = Offset.zero;
                                  const curve = Curves.easeInOutCubic; 
                                  var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                  var offsetAnimation = animation.drive(tween);
                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                        SizedBox(height: buttonGap),
                        _tabelaButon(
                          asset: 'assets/images/buton_koyu_yeni.webp',
                          yazi: 'Profil ve Başarılar',
                          yaziRengi: const Color(0xFFF5D9A8),
                          golgeRengi: const Color(0xCC241202),
                          yaziSolOran: 0.22,
                          onTap: () {
                            SoundHelper.playClickSound();
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (context, animation, secondaryAnimation) => const ProfileScreen(),
                                transitionDuration: const Duration(milliseconds: 600),
                                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0); 
                                  const end = Offset.zero;
                                  const curve = Curves.easeInOutCubic; 
                                  var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                  var offsetAnimation = animation.drive(tween);
                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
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
    return BouncingButton(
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
                            style: GoogleFonts.berkshireSwash(
                              fontSize: 22, // Biraz büyüttük çünkü Berkshire Swash daha kıvrımlı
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
