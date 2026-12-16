import 'dart:io';

import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/library_screen.dart';
import 'package:senin_masalin/presentation/screens/saved_stories.dart';
import 'package:senin_masalin/presentation/widgets/achievement_overlay.dart';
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

  group('bildirimi kaydırarak kapatma', () {
    final achievement = GlobalState.allAchievements.firstWhere((a) => a.id == 'first_story');

    Future<({Future<void> closed})> showBanner(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox.expand();
        })),
      ));
      final closed = showAchievementOverlay(ctx, achievement);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700)); // giriş animasyonu biter
      expect(find.text('İlk İlham'), findsOneWidget);
      return (closed: closed);
    }

    testWidgets('yukarı kaydırınca süre dolmadan kapanır', (tester) async {
      final (:closed) = await showBanner(tester);
      var done = false;
      closed.then((_) => done = true);

      await tester.drag(find.text('İlk İlham'), const Offset(0, -80));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400)); // çıkış animasyonu

      expect(find.text('İlk İlham'), findsNothing);
      await tester.pump();
      expect(done, isTrue, reason: 'sıradaki başarım bekletilmemeli');
      expect(tester.takeException(), isNull);
    });

    testWidgets('azıcık çekip bırakınca yerine döner, sonra kendiliğinden kapanır', (tester) async {
      await showBanner(tester);
      final restingTop = tester.getTopLeft(find.text('İlk İlham')).dy;

      await tester.drag(find.text('İlk İlham'), const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('İlk İlham'), findsOneWidget);
      expect(tester.getTopLeft(find.text('İlk İlham')).dy, moreOrLessEquals(restingTop, epsilon: 0.5));

      await tester.pump(const Duration(seconds: 3));
      expect(find.text('İlk İlham'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dokununca kapanır', (tester) async {
      await showBanner(tester);
      await tester.tap(find.text('İlk İlham'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('İlk İlham'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
