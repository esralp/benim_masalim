import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'about_screen.dart';
import 'story_selection_screen.dart';
import 'library_screen.dart';
import 'profile_screen.dart';
import 'global_state.dart';
import 'story_request.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/magical_clouds.dart';
import '../widgets/parental_notice.dart';
import '../widgets/routes.dart';

/// Ana menü (Maceramı Başlat / Kütüphane / Profil ve Başarılar).
///
/// Çocuk bilgisi her zaman [GlobalState.activeProfile]'dan okunur; bu yüzden
/// ekranın kendi parametresi yok (eskiden ad/yaş/cinsiyet alıp hiç kullanmıyordu).
class LoadingAnimationScreen extends StatefulWidget {
  const LoadingAnimationScreen({super.key});

  @override
  State<LoadingAnimationScreen> createState() => _LoadingAnimationScreenState();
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

  /// "Maceramı Başlat": ilk seferde ebeveyne kısa bir bilgilendirme gösterir
  /// (çocuğun bilgileri masal yazılırken bir yapay zekâ hizmetine gider),
  /// onaydan sonra sihirbazı açar.
  Future<void> _startAdventure() async {
    if (!await ParentalNotice.ensureAccepted(context)) return;
    if (!mounted) return;
    final active = GlobalState.activeProfile;
    Navigator.push(
      context,
      AppRoutes.slide(
        StorySelectionScreen(
          request: StoryRequest(
            childId: active.id,
            name: active.name,
            age: active.age,
            gender: active.gender,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    // İçerik genişliği 9:16'lık bir telefonun genişliğini aşmaz. Telefonlarda
    // (zaten 9:16 ya da daha uzun) bu değer ekran genişliğine eşittir: görünüm
    // değişmez. Tabletlerde ise kitap ve butonlar devasa olup ekrandan taşıyordu
    // ve alttaki "Profil ve Başarılar" butonuna ulaşılamıyordu.
    final w = math.min(MediaQuery.of(context).size.width, h * 0.5625);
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
              // Çok kısa ekranlarda ya da büyük yazı ayarında içerik sığmazsa
              // kaydırılabilsin (alttaki butonlar erişilemez kalmasın).
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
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
                          onTap: _startAdventure,
                        ),
                        SizedBox(height: buttonGap),
                        _tabelaButon(
                          asset: 'assets/images/buton_gumus_yeni.webp',
                          yazi: 'Kütüphane',
                          yaziRengi: const Color(0xFF3E4A55),
                          golgeRengi: const Color(0x88FFFFFF),
                          yaziSolOran: 0.11,
                          onTap: () {
                            Navigator.push(context, AppRoutes.slide(const LibraryScreen()));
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
                            Navigator.push(context, AppRoutes.slide(const ProfileScreen()));
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              ),
            ),
          ),

          // ─── HAKKINDA VE GİZLİLİK ───
          Positioned(
            top: 0,
            right: 8,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    tooltip: 'Hakkında ve gizlilik',
                    icon: const Icon(Icons.info_outline_rounded, color: Color(0xFF5C3A16), size: 26),
                    onPressed: () => Navigator.push(context, AppRoutes.slide(const AboutScreen())),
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
                          // Yazı tabelaya sığmazsa (dar ekran ya da büyük yazı ayarı)
                          // kırpılmak yerine küçülür.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              yazi,
                              maxLines: 1,
                              softWrap: false,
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
