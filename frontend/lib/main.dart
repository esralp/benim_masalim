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
import 'presentation/widgets/magic_snack.dart';
import 'services/billing_service.dart';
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

  // Firebase yalnızca yapılandırılmış platformlarda (şu an Android) başlar.
  // iOS/macOS için `flutterfire configure` çalıştırılana kadar
  // DefaultFirebaseOptions hata fırlatır; bunu yakalayıp uygulamayı yine açıyoruz.
  await _safely('Firebase', () async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

    // App Check: backend'e giden her isteğe "bu istek gerçek Benim Masalım
    // uygulamasından geliyor" diyen bir jeton ekler. Release'te Google Play
    // Integrity kullanılır; debug'da ise konsola yazılan debug jetonu
    // (Firebase Console > App Check'e eklenmesi gerekir) kullanılır.
    await FirebaseAppCheck.instance.activate(
      androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
      appleProvider: kReleaseMode ? AppleProvider.appAttestWithDeviceCheckFallback : AppleProvider.debug,
    );
  });

  await _safely('sesler', SoundHelper.preloadSounds); // Sesleri önceden yükle ki gecikme olmasın
  await _safely('resim klasörü', StoryImages.init); // Masal resimlerinin klasörünü hazırla

  // Cihazda daha önce kaydedilmiş çocuk profili var mı diye bak.
  // Varsa splash/tanışma ekranı bir daha gösterilmeyecek (uygulama silinip
  // yeniden yüklenmediği sürece). Başarımlar da profillerin içinde yüklenir.
  await _safely('profiller', GlobalState.loadProfiles);

  // Google Play ödemeleri: uygulama açıkken tamamlanan ödemeler (ör. onay bekleyen bir ödeme sonradan
  // onaylanınca) yakalanıp sunucuya doğrulatılır.
  await _safely('ödeme', () async {
    PlayBilling.instance.onBackgroundMessage = (message) {
      final messenger = rootMessengerKey.currentState;
      if (messenger != null) showMagicSnack(messenger, message);
    };
    PlayBilling.instance.start();
  });

  runApp(BenimMasalimApp(hasExistingProfile: GlobalState.profiles.isNotEmpty));

  // Uygulama kapalıyken tamamlanmış ya da yarım kalmış satın almaları tamamla (hak ekletilir).
  if (Firebase.apps.isNotEmpty) {
    unawaited(Future<void>.delayed(const Duration(seconds: 3), () async {
      final credited = await PlayBilling.instance.restore();
      if (credited > 0) {
        final messenger = rootMessengerKey.currentState;
        if (messenger != null) showMagicSnack(messenger, 'Ödemen onaylandı: masal hakkın eklendi ✨');
      }
    }));
  }

  // Kaydedilmemiş masallardan kalan resimleri sessizce temizle (ilk karenin
  // çizilmesini geciktirmemek için uygulama açıldıktan sonra).
  unawaited(SavedStoriesStore.cleanupOrphanImages());
}

class BenimMasalimApp extends StatelessWidget {
  final bool hasExistingProfile;

  const BenimMasalimApp({super.key, required this.hasExistingProfile});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Benim Masalım',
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
