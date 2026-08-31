import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'presentation/screens/global_state.dart';
import 'presentation/screens/loading_animation_screen.dart';
import 'presentation/screens/splash_screen.dart';
import 'utils/sound_helper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await SoundHelper.preloadSounds(); // Sesleri önceden yükle ki gecikme olmasın

  // Cihazda daha önce kaydedilmiş çocuk profili var mı diye bak.
  // Varsa splash/tanışma ekranı bir daha gösterilmeyecek (uygulama silinip
  // yeniden yüklenmediği sürece).
  await GlobalState.loadProfiles();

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
