import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kReleaseMode, LicenseRegistry, LicenseEntryWithLineBreaks, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'presentation/screens/global_state.dart';
import 'presentation/screens/loading_animation_screen.dart';
import 'presentation/screens/saved_stories.dart';
import 'presentation/screens/splash_screen.dart';
import 'presentation/widgets/home_assets.dart';
import 'presentation/widgets/magic_snack.dart';
import 'services/billing_service.dart';
import 'services/credits_service.dart';
import 'services/flutter_story_service.dart';
import 'services/story_illustrator.dart';
import 'utils/sound_helper.dart';

/// Fontların OFL lisansı, font dosyalarıyla birlikte lisans metninin de
/// dağıtılmasını istiyor. Flutter'ın lisans sayfasına (showLicensePage) eklenir.
void _registerFontLicenses() {
  const fonts = {
    'Berkshire Swash': 'berkshireswash',
    'Cinzel': 'cinzel',
    'EB Garamond': 'ebgaramond',
    'Fredoka': 'fredoka',
  };
  LicenseRegistry.addLicense(() async* {
    for (final entry in fonts.entries) {
      final text = await rootBundle.loadString('assets/fonts/OFL-${entry.value}.txt');
      yield LicenseEntryWithLineBreaks([entry.key], text);
    }
  });
}

/// Ekran bağımsız bildirimler için (ör. arka planda onaylanan bir ödeme).
final GlobalKey<ScaffoldMessengerState> rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Başlatma adımlarından biri hata verirse uygulama AÇILMAMAZLIK etmesin:
/// hatayı kaydedip devam ederiz. Ör. Firebase ayarı eksik bir platformda
/// kütüphane ve profil ekranları yine çalışır, sadece masal üretimi
/// "bu cihazda kullanılamıyor" der.
Future<void> _safely(String what, Future<void> Function() step) async {
  try {
    await step();
  } catch (e, s) {
    debugPrint('Başlatma adımı başarısız ($what): $e\n$s');
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Arayüz dikey telefon ekranına göre tasarlandı; yan çevrilince taşıyordu.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Fontlar uygulamanın içinde (assets/fonts). İnternetten indirmeyi
  // kapatıyoruz: ilk açılışta ve internetsiz ortamda da doğru font görünür.
  GoogleFonts.config.allowRuntimeFetching = false;
  _registerFontLicenses();

  // Ana menünün görselleri ve yazı tipleri hemen çözülmeye başlar (aşağıdaki adımlarla aynı anda);
  // menü açıldığında ilk karede eksiksiz görünür.
  final homeReady = HomeAssets.warmUp();

  // Birbirinden bağımsız açılış adımları aynı anda yürür (Android'in açılış ekranı kısa sürsün).
  await Future.wait([
    // Firebase yalnızca yapılandırılmış platformlarda (Android ve, `flutterfire configure` ile iOS
    // eklendikten sonra, iOS) başlar. Yapılandırılmamış platformda DefaultFirebaseOptions hata
    // fırlatır; bunu yakalayıp uygulamayı yine açıyoruz (masal üretimi ve masal hakları çalışmaz).
    _safely('Firebase', () async {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

      // App Check: backend'e giden her isteğe "bu istek gerçek Senin Masalın
      // uygulamasından geliyor" diyen bir jeton ekler. Release'te Android'de Google Play
      // Integrity, iOS'ta Apple App Attest kullanılır; debug'da ise konsola yazılan debug jetonu
      // (Firebase Console > App Check'e eklenmesi gerekir) kullanılır.
      await FirebaseAppCheck.instance.activate(
        androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
        appleProvider: kReleaseMode ? AppleProvider.appAttestWithDeviceCheckFallback : AppleProvider.debug,
      );
    }),
    _safely('sesler', SoundHelper.preloadSounds), // Sesleri önceden yükle ki gecikme olmasın
    _safely('resim klasörü', StoryImages.init), // Masal resimlerinin klasörünü hazırla
    // Cihazda daha önce kaydedilmiş çocuk profili var mı diye bak.
    // Varsa splash/tanışma ekranı bir daha gösterilmeyecek (uygulama silinip
    // yeniden yüklenmediği sürece). Başarımlar da profillerin içinde yüklenir.
    _safely('profiller', GlobalState.loadProfiles),
    // Menüdeki rozet için son bilinen masal hakları (sunucu cevabı gelene kadar bu görünür).
    _safely('masal hakları', CreditsService.instance.loadCached),
  ]);

  final hasExistingProfile = GlobalState.profiles.isNotEmpty;
  if (hasExistingProfile && Firebase.apps.isNotEmpty) {
    // Uygulama menüyle açılacak: güncel haklar şimdiden istenir (menü açılınca rozet bu isteğe katılır).
    unawaited(CreditsService.instance.refresh());
  }

  // Mağaza ödemeleri (Android: Google Play, iOS: App Store): uygulama açıkken tamamlanan ödemeler (ör. onay
  // bekleyen bir ödeme sonradan onaylanınca) yakalanıp sunucuya doğrulatılır.
  await _safely('ödeme', () async {
    PlayBilling.instance.onBackgroundMessage = (message) {
      final messenger = rootMessengerKey.currentState;
      if (messenger != null) showMagicSnack(messenger, message);
    };
    PlayBilling.instance.start();
  });

  // Menü açılacaksa görselleri hazır olsun (genelde yukarıdaki adımlar bitmeden hazır olur; en fazla
  // birkaç saniye beklenir). İlk kurulumda tanışma ekranı beklemeden açılır, menü görselleri bu sırada hazırlanır.
  if (hasExistingProfile) await homeReady;

  runApp(SeninMasalinApp(hasExistingProfile: hasExistingProfile));

  // Uygulama kapalıyken tamamlanmış ya da yarım kalmış satın almaları tamamla (hak ekletilir).
  if (Firebase.apps.isNotEmpty) {
    unawaited(Future<void>.delayed(const Duration(seconds: 3), () async {
      final credited = await PlayBilling.instance.restore();
      if (credited > 0) {
        final messenger = rootMessengerKey.currentState;
        if (messenger != null) showMagicSnack(messenger, 'Ödemeniz onaylandı: masal hakkınız eklendi ✨');
      }
    }));
  }

  // Resimleri yarıda kalmış masal varsa eksik sayfalar istenmeye devam eder.
  if (Firebase.apps.isNotEmpty) unawaited(IllustrationService.resumePending());

  // Kaydedilmemiş masallardan kalan resimleri sessizce temizle (ilk karenin
  // çizilmesini geciktirmemek için uygulama açıldıktan sonra).
  unawaited(SavedStoriesStore.cleanupOrphanImages());
}

class SeninMasalinApp extends StatelessWidget {
  final bool hasExistingProfile;

  const SeninMasalinApp({super.key, required this.hasExistingProfile});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Senin Masalın',
      scaffoldMessengerKey: rootMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C4DFF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: hasExistingProfile ? const LoadingAnimationScreen() : const SplashScreen(),
    );
  }
}
