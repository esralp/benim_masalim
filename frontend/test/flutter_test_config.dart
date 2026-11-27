import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bütün test dosyaları için ortak ayar (flutter_test bu dosyayı kendiliğinden kullanır).
///
/// Neden: Uygulama Google Fonts yazı tiplerini (assets/fonts) kullanır. Bir yazı tipi ilk kez
/// yüklendiğinde Flutter "yazı tipleri değişti" diye ekranı yeniden çizmek için bir kare planlar.
/// Bu yükleme bir testin ortasında olur ve test o kare çizilmeden biterse Flutter testi
/// "An animation is still running even after the widget tree was disposed" diye başarısız sayar.
/// Uygulamada bir hata değildir; yalnızca testin bitiş zamanlamasıdır.
///
/// Çözüm: uygulamanın kullandığı bütün yazı tiplerini, hiçbir test ekranı açmadan ÖNCE yükle.
/// Ekranda henüz yazı yokken yapılan yükleme yeniden çizim planlamaz.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    // assets/fonts içindeki dosyaların her biri (google_fonts tam dosya adını arar; başka
    // kalınlık istenirse dosya bulunamaz). Klasöre yeni bir yazı tipi eklenirse buraya da ekleyin.
    GoogleFonts.berkshireSwash(); // BerkshireSwash-Regular
    GoogleFonts.fredoka(fontWeight: FontWeight.w600); // Fredoka-SemiBold
    GoogleFonts.fredoka(fontWeight: FontWeight.w700); // Fredoka-Bold
    GoogleFonts.cinzel(fontWeight: FontWeight.w900); // Cinzel-Black
    GoogleFonts.ebGaramond(fontWeight: FontWeight.w700); // EBGaramond-Bold
    await GoogleFonts.pendingFonts();
  });

  await testMain();
}
