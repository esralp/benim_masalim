import 'dart:io';

import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/library_screen.dart';
import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('başarım bildirimleri sırayla gösterilir, üst üste binmez ve hatasız kapanır', (tester) async {
    SharedPreferences.setMockInitialValues({});
    GlobalState.profiles
      ..clear()
      ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
    GlobalState.activeProfileIndex = 0;
    final root = Directory.systemTemp.createTempSync('overlay_test_');
    SavedStoriesStore.useDirectory(root);
    addTearDown(() {
      SavedStoriesStore.useDirectory(null);
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(
      home: LibraryScreen(achievementIdsToShow: ['first_story', 'night_owl', 'collector']),
    ));

    // Başlıkların ilk göründüğü anı kaydet.
    const titles = ['İlk İlham', 'Gece Kuşu', 'Koleksiyoncu'];
    final firstSeenAt = <String, int>{};
    var maxVisibleAtOnce = 0;
    for (var ms = 0; ms <= 14000; ms += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      var visible = 0;
      for (final t in titles) {
        if (find.text(t).evaluate().isNotEmpty) {
          visible++;
          firstSeenAt.putIfAbsent(t, () => ms);
        }
      }
      if (visible > maxVisibleAtOnce) maxVisibleAtOnce = visible;
    }

    expect(firstSeenAt.keys.toList(), titles, reason: 'üçü de, kazanılma sırasıyla gösterilmeli');
    expect(firstSeenAt['Gece Kuşu']!, greaterThan(firstSeenAt['İlk İlham']!));
    expect(firstSeenAt['Koleksiyoncu']!, greaterThan(firstSeenAt['Gece Kuşu']!));
    expect(maxVisibleAtOnce, lessThanOrEqualTo(2), reason: 'bandlar üst üste yığılmamalı (geçişte en fazla bir önceki hâlâ çıkıyor olabilir)');

    // Hepsi bitince ekranda başarım bandı kalmamalı.
    for (final t in titles) {
      expect(find.text(t), findsNothing, reason: '"$t" bandı kapanmış olmalı');
    }
    // "An OverlayEntry should be removed only once" gibi hatalar burada yakalanır.
    expect(tester.takeException(), isNull);
  });
}
