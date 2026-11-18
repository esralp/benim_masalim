import 'package:benim_masalim/presentation/screens/about_screen.dart';
import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/loading_animation_screen.dart';
import 'package:benim_masalim/presentation/screens/story_selection_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _labels = ['Maceramı Başlat', 'Kütüphane', 'Profil ve Başarılar'];

Future<void> _precacheMenu(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox(key: ValueKey('p')))));
  final ctx = tester.element(find.byKey(const ValueKey('p')));
  await tester.runAsync(() async {
    for (final n in ['arkaplan_iki_bulut.jpg', 'kitap.webp', 'logo.webp', 'buton_ahsap_yeni.webp', 'buton_gumus_yeni.webp', 'buton_koyu_yeni.webp']) {
      await precacheImage(AssetImage('assets/images/$n'), ctx).timeout(const Duration(seconds: 8), onTimeout: () {});
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    GoogleFonts.berkshireSwash();
    GoogleFonts.fredoka(fontWeight: FontWeight.w600);
    await GoogleFonts.pendingFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GlobalState.profiles
      ..clear()
      ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
    GlobalState.activeProfileIndex = 0;
  });

  void phone(WidgetTester t, double w, double h, {double scale = 1.0}) {
    t.view.physicalSize = Size(w, h) * 2;
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearTextScaleFactorTestValue();
    });
  }

  group('menü düzeni', () {
    const sizes = {
      'iPhone SE 320x568': Size(320, 568),
      'Android 360x640': Size(360, 640),
      'iPhone 14 390x844': Size(390, 844),
      'iPhone Pro Max 430x932': Size(430, 932),
      'Tablet 768x1024': Size(768, 1024),
      'iPad Pro 1024x1366': Size(1024, 1366),
    };

    testWidgets('her boyutta ve yazı ölçeğinde: taşma yok, 3 buton erişilebilir, etiketler kutuya sığıyor',
        timeout: const Timeout(Duration(seconds: 120)), (tester) async {
      await _precacheMenu(tester);

      for (final scale in [1.0, 1.4]) {
        for (final entry in sizes.entries) {
          final size = entry.value;
          final tag = '${entry.key} x$scale';
          phone(tester, size.width, size.height, scale: scale);
          await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
          await tester.pump(const Duration(milliseconds: 200));

          expect(tester.takeException(), isNull, reason: '$tag: taşma/hata');

          for (final label in _labels) {
            final text = find.text(label);
            expect(text, findsOneWidget, reason: '$tag: "$label" yok');
            // Ekrana sığmıyorsa kaydırarak ulaşılabilmeli.
            await tester.ensureVisible(text);
            await tester.pump();
            final r = tester.getRect(text);
            expect(r.left >= -0.5 && r.right <= size.width + 0.5 && r.top >= -0.5 && r.bottom <= size.height + 0.5, isTrue,
                reason: '$tag: "$label" ekranda değil ($r)');

            // Yazı, içinde durduğu tabela alanının dışına taşmamalı (küçülerek sığmalı).
            final region = tester.getRect(find.ancestor(of: text, matching: find.byType(FittedBox)).first);
            expect(r.left >= region.left - 1 && r.right <= region.right + 1, isTrue,
                reason: '$tag: "$label" tabelaya sığmıyor (yazı $r, alan $region)');
          }
        }
      }
    });

    testWidgets('tablette de üç buton ekrana sığar; "Profil ve Başarılar" kaydırmadan görünür', (tester) async {
      await _precacheMenu(tester);
      phone(tester, 768, 1024);
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 200));

      final r = tester.getRect(find.text('Profil ve Başarılar'));
      expect(r.bottom, lessThanOrEqualTo(1024), reason: 'tablette son buton kaydırma gerektirmeden görünmeli ($r)');
    });
  });

  group('ebeveyn bilgilendirmesi', () {
    testWidgets('ilk "Maceramı Başlat": bilgi penceresi çıkar; Vazgeç sihirbazı açmaz; onay bir kez istenir', (tester) async {
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 200));

      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);

      // 1) Vazgeç → sihirbaz açılmaz, onay verilmiş sayılmaz.
      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pumpAndSettle();
      expect(find.text('Ebeveynler için kısa bilgi'), findsOneWidget);
      expect(find.textContaining('yapay zekâ hizmetine gönderilir'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(find.byType(StorySelectionScreen), findsNothing);
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);

      // 2) Anladım → sihirbaz açılır, onay kaydedilir.
      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Anladım, devam et'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(StorySelectionScreen), findsOneWidget);
      expect(await GlobalState.hasAcceptedParentalNotice(), isTrue);

      // 3) Geri dönüp tekrar başlatınca bir daha sorulmaz.
      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ebeveynler için kısa bilgi'), findsNothing);
      expect(find.byType(StorySelectionScreen), findsOneWidget);
    });

    testWidgets('"Daha fazla bilgi" Hakkında ekranını açar; dönünce pencere yerinde durur', (tester) async {
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daha fazla bilgi'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Geri'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsNothing);
      expect(find.text('Ebeveynler için kısa bilgi'), findsOneWidget);
    });

    testWidgets('onay zaten verildiyse hiç sorulmaz', (tester) async {
      SharedPreferences.setMockInitialValues({'parental_notice_v1_accepted': true});
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ebeveynler için kısa bilgi'), findsNothing);
      expect(find.byType(StorySelectionScreen), findsOneWidget);
    });
  });

  group('Hakkında ve gizlilik', () {
    testWidgets('menüdeki (i) düğmesi açar; bölümler görünür; boş gizlilik adresi gösterilmez', (tester) async {
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byTooltip('Hakkında ve gizlilik'));
      await tester.pumpAndSettle();

      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.text('Masallar yapay zekâ ile yazılır'), findsOneWidget);
      expect(find.text('Verileriniz nerede?'), findsOneWidget);
      expect(find.text('Çocuk güvenliği'), findsOneWidget);
      expect(find.text('Silmek için'), findsOneWidget);
      expect(kPrivacyPolicyUrl, isEmpty, reason: 'adres yazıldıysa bu test güncellenmeli');
      expect(find.text('Gizlilik politikası'), findsNothing);
    });

    testWidgets('lisans düğmesi lisans sayfasını açar; küçük ekranda da taşmaz', (tester) async {
      phone(tester, 320, 568, scale: 1.4);
      await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);

      final button = find.text('Açık kaynak ve yazı tipi lisansları');
      // ListView tembel çalışır: küçük ekranda düğme henüz oluşturulmamıştır, önce kaydır.
      await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LicensePage), findsOneWidget);
    });
  });
}
