import 'dart:io';

import 'package:benim_masalim/presentation/screens/about_screen.dart';
import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/loading_animation_screen.dart';
import 'package:benim_masalim/presentation/screens/profile_screen.dart';
import 'package:benim_masalim/presentation/screens/saved_stories.dart';
import 'package:benim_masalim/presentation/screens/story_selection_screen.dart';
import 'package:benim_masalim/presentation/widgets/bouncing_button.dart';
import 'package:benim_masalim/presentation/widgets/magic_icon_button.dart';
import 'package:benim_masalim/presentation/widgets/magical_clouds.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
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

  group('ana menü: dokunma ve konum', () {
    Finder bookImage() => find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.endsWith('kitap.webp'));

    testWidgets('bulut çizimi dokunmayı yakalamaz (alttaki butonun alt kısmına basınca buton çalışmıyordu)', (tester) async {
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++)),
              // Ekranın dibindeki bulutlar, menüdekiyle aynı biçimde butonların ÜSTÜNDE durur.
              Positioned(
                bottom: -20,
                left: 0,
                right: 0,
                child: SizedBox(height: 150, child: CustomPaint(painter: MagicalCloudsPainter())),
              ),
            ],
          ),
        ),
      ));

      // Bulutların bulunduğu bölgeye (alt 100 px) basılınca alttaki dokunma alanı çalışmalı.
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(Offset(size.width / 2, size.height - 40));
      expect(taps, 1);
      expect(MagicalCloudsPainter().hitTest(const Offset(10, 10)), isFalse);
    });

    group('menü ekranında', () {
      late Directory root;

      setUp(() {
        root = Directory.systemTemp.createTempSync('menu_touch_');
        SavedStoriesStore.useDirectory(root);
        StoryImages.debugSetDirectory(Directory('${root.path}/images')..createSync());
        addTearDown(() {
          SavedStoriesStore.useDirectory(null);
          StoryImages.debugSetDirectory(null);
          try {
            root.deleteSync(recursive: true);
          } catch (_) {}
        });
      });

      testWidgets('"Profil ve Başarılar" butonuna alt kenarına yakın yerden de basılır', (tester) async {
        await _precacheMenu(tester);
        var sawOverlapWithClouds = false;
        // Kısa ekranlarda buton bulut bölgesine (alt ~130 px) girer.
        for (final size in const [Size(320, 568), Size(360, 640), Size(390, 844)]) {
          phone(tester, size.width, size.height);
          await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
          await tester.pump(const Duration(milliseconds: 200));

          final button = find.ancestor(of: find.text('Profil ve Başarılar'), matching: find.byType(BouncingButton));
          final rect = tester.getRect(button);
          final tapPoint = Offset(rect.center.dx, rect.bottom - 5);
          if (tapPoint.dy > size.height - 130) sawOverlapWithClouds = true;

          await tester.tapAt(tapPoint);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(find.byType(ProfileScreen), findsOneWidget, reason: '$size: alt kenardan basış butona ulaşmadı');
          await tester.pumpWidget(const SizedBox()); // sıradaki boyut için temizle
        }
        expect(sawOverlapWithClouds, isTrue, reason: 'bu test en az bir ekranda buton-bulut çakışmasını denemeliydi');
      });

      testWidgets('kitap, logo ve butonlar eskisinden yukarıda durur (menü içeriği aşağı kaymıyor)', (tester) async {
        await _precacheMenu(tester);
        phone(tester, 390, 844);
        await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
        await tester.pump(const Duration(milliseconds: 200));

        // Eski düzende (üst boşluk h*0.12) kitabın üstü bu ekranda ~173 px'teydi; bir önceki
        // sürümde ~135 px. Şimdi ~106 px: toplam ~67 px yukarıda.
        final bookTop = tester.getRect(bookImage().last).top;
        expect(bookTop, lessThan(120), reason: 'kitap yeterince yukarı çıkmamış ($bookTop)');
        expect(bookTop, greaterThan(70), reason: 'kitap üst kenara/Hakkında düğmesine yapışmamalı ($bookTop)');
      });

      testWidgets('"Hakkında" düğmesi uygulamanın görünümünde (krem zemin, kahverengi çerçeve) ve çalışır', (tester) async {
        await _precacheMenu(tester);
        phone(tester, 390, 844);
        await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(MagicIconButton), findsOneWidget);
        final size = tester.getSize(find.byType(MagicIconButton));
        expect(size.width, greaterThanOrEqualTo(44), reason: 'parmakla basılabilecek büyüklükte olmalı');

        // Eski düğme yarı saydam beyaz bir daireydi; artık çerçeveli krem zemin.
        final container = tester.widget<Container>(
            find.descendant(of: find.byType(MagicIconButton), matching: find.byType(Container)).first);
        final decoration = container.decoration as BoxDecoration;
        expect(decoration.gradient, isNotNull);
        expect((decoration.border as Border).top.color, const Color(0xFF5C3A16));

        await tester.tap(find.byTooltip('Hakkında ve gizlilik'));
        await tester.pumpAndSettle();
        expect(find.byType(AboutScreen), findsOneWidget);
      });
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
      expect(find.text('Ebeveyn bilgilendirmesi'), findsOneWidget);
      expect(find.textContaining('Anthropic'), findsOneWidget, reason: 'yapay zekâ sağlayıcısı adıyla söylenmeli');
      expect(find.textContaining('Türkiye dışındaki'), findsOneWidget);
      expect(find.textContaining('adı bize ve yapay zekâ hizmetine gönderilmez'), findsOneWidget, reason: 'ebeveyn adın gönderilmediğini bilmeli');
      expect(find.textContaining('30 gün saklanır'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(find.byType(StorySelectionScreen), findsNothing);
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);

      // 2) Anladım → sihirbaz açılır, onay kaydedilir.
      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Okudum, devam et'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Yetişkin Kapısı'), findsNothing, reason: 'Maceramı Başlat\'ta yetişkin sorusu yok');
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
      expect(find.text('Ebeveyn bilgilendirmesi'), findsNothing);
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
      expect(find.text('Ebeveyn bilgilendirmesi'), findsOneWidget);
    });

    testWidgets('onay zaten verildiyse hiç sorulmaz', (tester) async {
      SharedPreferences.setMockInitialValues({'parental_notice_v5_accepted': true});
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LoadingAnimationScreen()));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Maceramı Başlat'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ebeveyn bilgilendirmesi'), findsNothing);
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
      await tester.scrollUntilVisible(find.text('Çocuk güvenliği'), 250, scrollable: find.byType(Scrollable).first);
      expect(find.text('Çocuk güvenliği'), findsOneWidget);
      // ListView tembel çalışır: alttaki bölümler görünene kadar kaydır.
      await tester.scrollUntilVisible(find.text('Silmek için'), 250, scrollable: find.byType(Scrollable).first);
      expect(find.text('Silmek için'), findsOneWidget);
      // Yayın bilgileri dolu: gizlilik politikası bağlantısı ve iletişim adresi görünür.
      expect(Uri.parse(kPrivacyPolicyUrl).scheme, 'https');
      expect(kContactEmail, contains('@'));
      await tester.scrollUntilVisible(find.text('Gizlilik politikasını aç'), 250, scrollable: find.byType(Scrollable).first);
      expect(find.text('Gizlilik politikası'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('İletişim'), 250, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining(kContactEmail), findsWidgets);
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
