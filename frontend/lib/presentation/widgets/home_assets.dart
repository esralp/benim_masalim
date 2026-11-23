import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

/// Ana menünün (LoadingAnimationScreen) görselleri ve yazı tipleri.
///
/// Uygulama açılırken (Android'in açılış ekranı dururken) önceden çözülür; böylece menü ilk karede
/// eksiksiz çizilir. Eskiden önce arka plan geliyor, kitap, logo ve butonlar 1-2 saniye sonra
/// beliriyordu: görseller ancak ekran açılınca çözülmeye başlıyor, üstelik ileriki sayfaların
/// görselleriyle aynı anda sıraya giriyordu.
class HomeAssets {
  HomeAssets._();

  static const String background = 'assets/images/arkaplan_iki_bulut.jpg';
  static const String book = 'assets/images/kitap.webp';
  static const String logo = 'assets/images/logo.webp';
  static const String buttonWood = 'assets/images/buton_ahsap_yeni.webp';
  static const String buttonSilver = 'assets/images/buton_gumus_yeni.webp';
  static const String buttonDark = 'assets/images/buton_koyu_yeni.webp';

  /// Menüde ilk karede görünen bütün görseller.
  static const List<String> images = [background, book, logo, buttonWood, buttonSilver, buttonDark];

  /// Menüdeki yazıların yazı tipleri: buton yazıları ve masal hakkı rozeti. (Çağrılınca yüklenmeye başlar.)
  static List<TextStyle> fonts() => [
        GoogleFonts.berkshireSwash(fontWeight: FontWeight.w700),
        GoogleFonts.fredoka(fontWeight: FontWeight.w700),
      ];

  /// Görselleri belleğe çözer ve yazı tiplerini yükler. En fazla [timeout] bekler; bir şey
  /// yüklenemezse sorun değil, ekran yine açılır (o parça yalnızca biraz geç görünür).
  static Future<void> warmUp({Duration timeout = const Duration(seconds: 3)}) async {
    try {
      fonts();
      await Future.wait<void>([
        for (final path in images) _decode(AssetImage(path)),
        GoogleFonts.pendingFonts(),
      ]).timeout(timeout);
    } catch (e) {
      debugPrint('Ana menü önceden yüklenemedi (önemli değil): $e');
    }
  }

  /// [precacheImage]'in ekran (BuildContext) gerektirmeyen hâli. Önbellek anahtarı yalnızca görselin
  /// adına ve paketine bağlı olduğu için menüdeki Image.asset aynı çözülmüş görseli bulur.
  static Future<void> _decode(ImageProvider provider) {
    final completer = Completer<void>();
    final stream = provider.resolve(ImageConfiguration(
      bundle: rootBundle,
      devicePixelRatio: WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio,
      platform: defaultTargetPlatform,
    ));
    late final ImageStreamListener listener;
    void finish(ImageInfo? image) {
      if (!completer.isCompleted) completer.complete();
      // İlk kare çizilene kadar dinlemeye devam: görsel bu sürede önbellekte kalır.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        image?.dispose();
        stream.removeListener(listener);
      });
    }

    listener = ImageStreamListener(
      (image, _) => finish(image),
      onError: (Object error, StackTrace? stack) {
        debugPrint('Menü görseli yüklenemedi: $error');
        finish(null);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }
}
