import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../../services/credits_service.dart';
import 'about_screen.dart';
import 'credits_screen.dart';
import 'story_selection_screen.dart';
import 'library_screen.dart';
import 'profile_screen.dart';
import 'global_state.dart';
import 'story_request.dart';
import '../widgets/credits_badge.dart';
import '../widgets/home_assets.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magical_clouds.dart';
import '../widgets/parental_notice.dart';
import '../widgets/routes.dart';
import '../widgets/sign_button.dart';

/// Ana menü (Maceramı Başlat / Kütüphane / Profil ve Başarılar).
///
/// Çocuk bilgisi her zaman [GlobalState.activeProfile]'dan okunur; bu yüzden
/// ekranın kendi parametresi yok (eskiden ad/yaş/cinsiyet alıp hiç kullanmıyordu).
class LoadingAnimationScreen extends StatefulWidget {
  const LoadingAnimationScreen({super.key});

  @override
  State<LoadingAnimationScreen> createState() => _LoadingAnimationScreenState();
}

class _LoadingAnimationScreenState extends State<LoadingAnimationScreen> with WidgetsBindingObserver {
  bool _isPrecaching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Masal hakları (köşedeki rozet). İlk açılışta cihaz hesabı da burada açılır: 3 hoş geldin
    // masalı ve aylık ücretsiz masal takvimi bu andan başlar. Rozet bu sırada telefonda kayıtlı son
    // değeri gösterir (bkz. CreditsService.loadCached); uygulama menüyle açılıyorsa istek main'de
    // zaten başlamıştır, burada ona katılınır. Sorun olursa ve kayıtlı değer de yoksa rozet görünmez.
    CreditsService.instance.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Uygulamaya geri dönülünce (ör. bir gün sonra) aylık ücretsiz masal açılmış olabilir.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) CreditsService.instance.refresh();
  }

  void _openCredits() => Navigator.push(context, AppRoutes.slide(const CreditsScreen()));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isPrecaching) {
      _isPrecaching = true;
      // Menünün kendi görselleri açılışta hazırlanır (bkz. HomeAssets); ileriki sayfalarınkiler
      // menü ilk çizildikten SONRA yüklenir ki onlarla yarışıp menüyü geciktirmesin.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _precacheNextScreens();
      });
    }
  }

  /// İlerideki sayfalarda (hikaye oluşturma, okuma vb.) kullanılacak ağır görselleri önceden
  /// belleğe yüklüyoruz ki sayfa geçişinde gecikme olmasın.
  void _precacheNextScreens() {
    precacheImage(const AssetImage('assets/images/arkaplan.jpg'), context);
    precacheImage(const AssetImage('assets/images/ayicik_karistiriyor.webp'), context);
    precacheImage(const AssetImage('assets/images/ayicik_alt_resim2.webp'), context);
    precacheImage(const AssetImage('assets/images/parsomen_yirtik.webp'), context);
    // Seçim sihirbazı (ilk adım) ve kahraman ekleme ekranı: ağır görseller önceden çözülsün,
    // sayfa geçişinde takılma olmasın.
    precacheImage(const AssetImage('assets/images/ayicik_bos_kazan.webp'), context);
    precacheImage(const AssetImage('assets/images/tema_kutusu.webp'), context);
    precacheImage(const AssetImage('assets/images/gecis_efekti_on.webp'), context);
    precacheImage(const AssetImage('assets/images/gecis_efekti_arka.webp'), context);
    precacheImage(const AssetImage('assets/images/buton_kendi_tema.webp'), context);
    precacheImage(const AssetImage('assets/images/waving_bear.webp'), context);
    precacheImage(const AssetImage('assets/images/cimen.webp'), context);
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
                  image: AssetImage(HomeAssets.background),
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
                  // İçerik dikey ortalanır. Üstte boşluk bırakmayıp ALTA boşluk eklemek bütün
                  // bloğu yukarı iter (eskiden üstte h*0.12 vardı ve içerik aşağıda kalıyordu).
                  // 390x844 ekranda kitap, logo ve butonlar eskisinden ~67 px yukarıda durur
                  // (bir önceki sürümden ~29 px daha yukarı).
                  const SizedBox(height: 0),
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
                                HomeAssets.book,
                                fit: BoxFit.contain,
                                color: const Color(0x735C3A14),
                                colorBlendMode: BlendMode.srcIn,
                              ),
                            ),
                          ),

                          // KİTAP
                          Image.asset(
                            HomeAssets.book,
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
                              HomeAssets.logo,
                              fit: BoxFit.contain,
                              color: const Color(0x735C3A14),
                              colorBlendMode: BlendMode.srcIn,
                            ),
                          ),
                        ),
                        // GERÇEK LOGO
                        Image.asset(
                          HomeAssets.logo,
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
                        SignButton(
                          asset: HomeAssets.buttonWood,
                          label: 'Maceramı Başlat',
                          textColor: const Color(0xFFFFF0D0),
                          shadowColor: const Color(0xCC3A2208),
                          textLeftFraction: 0.22,
                          onTap: _startAdventure,
                        ),
                        SizedBox(height: buttonGap),
                        SignButton(
                          asset: HomeAssets.buttonSilver,
                          label: 'Kütüphane',
                          textColor: const Color(0xFF3E4A55),
                          shadowColor: const Color(0x88FFFFFF),
                          textLeftFraction: 0.11,
                          onTap: () {
                            Navigator.push(context, AppRoutes.slide(const LibraryScreen()));
                          },
                        ),
                        SizedBox(height: buttonGap),
                        SignButton(
                          asset: HomeAssets.buttonDark,
                          label: 'Profil ve Başarılar',
                          textColor: const Color(0xFFF5D9A8),
                          shadowColor: const Color(0xCC241202),
                          textLeftFraction: 0.22,
                          onTap: () {
                            Navigator.push(context, AppRoutes.slide(const ProfileScreen()));
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: h * 0.04),
                ],
              ),
              ),
            ),
          ),

          // ─── MASAL HAKLARI ───
          Positioned(
            top: 0,
            left: 14,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CreditsBadge(onTap: _openCredits),
              ),
            ),
          ),

          // ─── HAKKINDA VE GİZLİLİK ───
          Positioned(
            top: 0,
            right: 14,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: MagicIconButton(
                  icon: Icons.info_outline_rounded,
                  tooltip: 'Hakkında ve gizlilik',
                  onTap: () => Navigator.push(context, AppRoutes.slide(const AboutScreen())),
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
}
