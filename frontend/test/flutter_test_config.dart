import 'dart:async';
import 'dart:io';

import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:benim_masalim/presentation/screens/story_draft_store.dart';
import 'package:benim_masalim/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  // Her test kendi boş ayarları ve geçici klasörüyle başlar: hiçbir test bilgisayarın gerçek
  // klasörlerine yazamaz ya da oradan okuyamaz. Test dosyaları bunları kendi değerleriyle ezebilir.
  late Directory documents;
  setUp(() {
    // Ses eklentisi testlerde yok; tahta butonlar her testte ses çalmayı dener.
    SoundHelper.enabled = false;
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('masal_test_');
    SavedStoriesStore.useDirectory(documents);
    StoryDraftStore.debugReset();
  });
  tearDown(() {
    SavedStoriesStore.useDirectory(null);
    try {
      documents.deleteSync(recursive: true);
    } catch (_) {}
  });

  await testMain();
}
