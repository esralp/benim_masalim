// Prototip için ayrı giriş noktası. Asıl uygulamaya (main.dart) dokunmaz.
// Çalıştırmak için:  flutter run -t lib/prototype_main.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'prototype/composed_story_demo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: ComposedStoryDemo()));
}
