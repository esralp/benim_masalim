import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kReleaseMode, LicenseRegistry, LicenseEntryWithLineBreaks;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'presentation/screens/global_state.dart';
import 'presentation/screens/loading_animation_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'services/flutter_story_service.dart';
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Arayüz dikey telefon ekranına göre tasarlandı; yan çevrilince taşıyordu.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Fontlar uygulamanın içinde (assets/fonts). İnternetten indirmeyi
  // kapatıyoruz: ilk açılışta ve internetsiz ortamda da doğru font görünür.
  GoogleFonts.config.allowRuntimeFetching = false;
  _registerFontLicenses();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check: backend'e giden her isteğe "bu istek gerçek Benim Masalım
  // uygulamasından geliyor" diyen bir jeton ekler. Release'te Google Play
  // Integrity kullanılır; debug'da ise konsola yazılan debug jetonu
  // (Firebase Console > App Check'e eklenmesi gerekir) kullanılır.
  await FirebaseAppCheck.instance.activate(
    androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
    appleProvider: kReleaseMode ? AppleProvider.appAttestWithDeviceCheckFallback : AppleProvider.debug,
  );

  await SoundHelper.preloadSounds(); // Sesleri önceden yükle ki gecikme olmasın
  await StoryImages.init(); // Masal resimlerinin klasörünü hazırla

  // Cihazda daha önce kaydedilmiş çocuk profili var mı diye bak.
  // Varsa splash/tanışma ekranı bir daha gösterilmeyecek (uygulama silinip
  // yeniden yüklenmediği sürece).
  await GlobalState.loadProfiles();
  await GlobalState.loadAchievements();

  runApp(BenimMasalimApp(hasExistingProfile: GlobalState.profiles.isNotEmpty));

}

class BenimMasalimApp extends StatelessWidget {
  final bool hasExistingProfile;

  const BenimMasalimApp({super.key, required this.hasExistingProfile});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Benim Masalım',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C4DFF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: hasExistingProfile
          ? LoadingAnimationScreen(
              name: GlobalState.activeProfile.name,
              age: GlobalState.activeProfile.age,
              gender: GlobalState.activeProfile.gender,
            )
          : const SplashScreen(),
    );
  }
}
