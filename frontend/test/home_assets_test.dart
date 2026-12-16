import 'dart:io';

import 'package:senin_masalin/presentation/widgets/home_assets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Ana menü açılışta tek seferde, eksiksiz görünmeli: görselleri ve yazı tipleri uygulama açılırken
/// önceden hazırlanır (bkz. main.dart). Eskiden önce arka plan, 1-2 saniye sonra butonlar geliyordu.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('açılışta çözülen görseller, menüdeki Image.asset\'in aradığı önbellek kayıtlarının TA KENDİSİ', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));

    await tester.runAsync(() => HomeAssets.warmUp(timeout: const Duration(seconds: 30)));

    final cache = PaintingBinding.instance.imageCache;
    for (final path in HomeAssets.images) {
      // Menünün kullandığı yapılandırmayla (ekranın kendisinden) hesaplanan anahtar.
      final key = await tester.runAsync(() => AssetImage(path).obtainKey(createLocalImageConfiguration(context)));
      expect(cache.statusForKey(key!).keepAlive, isTrue, reason: '$path önceden çözülmüş olmalı');
    }
  });

  test('menünün bütün görselleri uygulamanın içinde var', () {
    for (final path in HomeAssets.images) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('menü ekranı görselleri ortak listeden alır (önceden hazırlananla ekrandaki ayrışmasın)', () {
    final source = File('lib/presentation/screens/loading_animation_screen.dart').readAsStringSync();
    for (final path in HomeAssets.images) {
      expect(source.contains("'$path'"), isFalse, reason: '$path yerine HomeAssets sabiti kullanılmalı');
    }
    for (final name in ['background', 'book', 'logo', 'buttonWood', 'buttonSilver', 'buttonDark']) {
      expect(source.contains('HomeAssets.$name'), isTrue, reason: 'HomeAssets.$name menüde kullanılmalı');
    }
  });
}
