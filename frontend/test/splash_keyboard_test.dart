import 'dart:io';
import 'dart:typed_data';

import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kahraman adı ekranında klavye açılırken: sayfa sıçramamalı, yazı kutusu klavyenin
/// altında kalmamalı, tam ekran modu bozulmamalı.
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
    GlobalState.profiles.clear();
    GlobalState.activeProfileIndex = 0;
  });

  /// Mantıksal piksel cinsinden telefon boyutu (devicePixelRatio 2).
  void phone(WidgetTester t, double w, double h) {
    t.view.physicalSize = Size(w, h) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  /// Klavyeyi (mantıksal piksel cinsinden yükseklikte) açar ya da kapatır.
  void keyboard(WidgetTester t, double height) {
    t.view.viewInsets = FakeViewPadding(bottom: height * 2);
  }

  /// Telefonun durum çubuğunun görünmesi/gizlenmesi. Gerçek cihazda hem `padding` hem
  /// `viewPadding` değişir; ikisini birlikte ayarlıyoruz.
  void statusBar(WidgetTester t, double height) {
    t.view.padding = FakeViewPadding(top: height * 2);
    t.view.viewPadding = FakeViewPadding(top: height * 2);
  }

  Future<void> pumpSplash(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pump(const Duration(milliseconds: 100));
  }

  double headingY(WidgetTester t) => t.getTopLeft(find.text('Macera Başlasın!')).dy;

  group('sayfa düzeni', () {
    testWidgets('durum çubuğu gelip gidince ve klavye açılıp kapanınca sayfa SIÇRAMAZ', (tester) async {
      phone(tester, 390, 844);
      await pumpSplash(tester);

      // Telefon durum çubuğunu geri getirdi (klavye açılırken olan buydu).
      statusBar(tester, 30);
      await tester.pump(const Duration(milliseconds: 100));
      final withBar = headingY(tester);

      // Çubuk tekrar gizlendi: düzen eski boyutuna DÖNMEMELİ (sıçrama olmasın).
      statusBar(tester, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(headingY(tester), withBar, reason: 'çubuk gizlenince sayfa yeniden ölçüldü');

      // Çubuk yine geldi: yine aynı yerde.
      statusBar(tester, 30);
      await tester.pump(const Duration(milliseconds: 100));
      expect(headingY(tester), withBar);

      // Klavye açılınca (odaklanmadan) içerik yerinden oynamaz; kapanınca da aynı.
      keyboard(tester, 300);
      await tester.pump(const Duration(milliseconds: 100));
      expect(headingY(tester), withBar, reason: 'klavye açılınca sayfa kaymış');
      keyboard(tester, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(headingY(tester), withBar);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ad kutusuna dokununca klavye açılsa da kutu klavyenin üstünde, görünür yerde kalır (her ekranda)',
        (tester) async {
      for (final size in const [Size(390, 844), Size(360, 640), Size(320, 568)]) {
        phone(tester, size.width, size.height);
        await pumpSplash(tester);

        await tester.tap(find.byType(TextFormField));
        // Klavye açılışı: boyut birkaç karede büyür (Android'in animasyonu gibi).
        const keyboardHeight = 280.0;
        for (final fraction in [0.25, 0.5, 0.75, 1.0]) {
          keyboard(tester, keyboardHeight * fraction);
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pump(const Duration(milliseconds: 500)); // odaklanma kaydırması

        final field = tester.getRect(find.byType(TextFormField));
        expect(field.bottom, lessThanOrEqualTo(size.height - keyboardHeight),
            reason: '$size: yazı kutusu klavyenin altında kalıyor ($field)');
        expect(field.top, greaterThanOrEqualTo(0), reason: '$size: yazı kutusu ekranın üstünden taşmış');
        expect(tester.takeException(), isNull, reason: '$size: taşma/hata');

        keyboard(tester, 0);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('klavye kapalıyken sayfa kaydırılamaz (içerik ekrana tam sığar)', (tester) async {
      phone(tester, 390, 844);
      await pumpSplash(tester);
      final before = headingY(tester);
      await tester.dragFrom(const Offset(1, 400), const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 400));
      expect(headingY(tester), before, reason: 'klavye yokken sayfa kaymış');
    });
  });

  group('tam ekran modu ve ayıcık', () {
    Finder bears() => find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.endsWith('waving_bear.webp'));

    testWidgets('bu ekran tam ekran (immersive) modu İSTEMEZ: durum çubuğu klavyeyle gelip gitmesin', (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

      phone(tester, 390, 844);
      await pumpSplash(tester);
      keyboard(tester, 300);
      await tester.pump(const Duration(milliseconds: 100));
      keyboard(tester, 0);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox()); // ekrandan çık

      final immersive = calls.where((c) =>
          c.method == 'SystemChrome.setEnabledSystemUIMode' && c.arguments.toString().toLowerCase().contains('immersive'));
      expect(immersive, isEmpty, reason: 'tam ekran modu, klavye açılınca durum çubuğunu geri getirip sayfayı sıçratıyordu');
    });

    testWidgets('ayıcık ve gölgesi aynı animasyonu paylaşır; klavye açıkken animasyon durur, kapanınca devam eder',
        (tester) async {
      phone(tester, 390, 844);
      await pumpSplash(tester);

      expect(bears(), findsNWidgets(2), reason: 'ayıcık + gölgesi');
      bool animating() => tester
          .widget<TickerMode>(find.ancestor(of: bears().last, matching: find.byType(TickerMode)).first)
          .enabled;

      expect(animating(), isTrue);
      keyboard(tester, 300);
      await tester.pump(const Duration(milliseconds: 100));
      expect(animating(), isFalse, reason: 'klavye açıkken ayıcık çizilmeye devam ediyor');
      // Gölge de aynı kapsamda durmalı.
      expect(
        tester.widget<TickerMode>(find.ancestor(of: bears().first, matching: find.byType(TickerMode)).first).enabled,
        isFalse,
      );

      keyboard(tester, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(animating(), isTrue, reason: 'klavye kapanınca ayıcık yeniden oynamalı');
    });

    testWidgets('ayıcık ve çimen katmanı kendi katmanında çizilir (animasyon parşömeni yeniden çizdirmez)', (tester) async {
      phone(tester, 390, 844);
      await pumpSplash(tester);
      RenderObject? node = tester.element(bears().last).renderObject;
      while (node != null && !node.isRepaintBoundary) {
        node = node.parent;
      }
      final boundary = node as RenderBox;
      expect(boundary.size.height, lessThan(844 * 0.5), reason: 'ayıcığın en yakın katmanı bütün ekran: her kare her şeyi çizer');
    });
  });

  group('animasyon dosyaları', () {
    /// WebP animasyonunun karelerinin süresini (ms) ve döngü sayısını okur.
    ({List<int> durations, int loops}) readAnimation(String path) {
      final d = ByteData.sublistView(File(path).readAsBytesSync());
      var pos = 12; // RIFF....WEBP
      final durations = <int>[];
      var loops = -1;
      while (pos < d.lengthInBytes - 8) {
        final tag = String.fromCharCodes([for (var i = 0; i < 4; i++) d.getUint8(pos + i)]);
        final size = d.getUint32(pos + 4, Endian.little);
        if (tag == 'ANIM') loops = d.getUint16(pos + 12, Endian.little);
        if (tag == 'ANMF') {
          final o = pos + 8 + 12;
          durations.add(d.getUint8(o) | d.getUint8(o + 1) << 8 | d.getUint8(o + 2) << 16);
        }
        pos += 8 + size + (size & 1);
      }
      return (durations: durations, loops: loops);
    }

    test('kahraman ekleme ekranındaki el sallayan ayıcık ~24 kare/sn ile sonsuz döner (eski Gif fps=24 ile aynı hız)', () {
      final a = readAnimation('assets/images/waving_bear.webp');
      expect(a.durations.length, 100);
      for (final ms in a.durations) {
        expect(ms, inInclusiveRange(40, 44), reason: 'kare süresi 24 kare/sn olmalı (≈42 ms); 100 ms yavaş sallar');
      }
      expect(a.loops, 0, reason: '0 = sonsuz döngü');
    });

    test('diğer ayıcık animasyonları da sonsuza kadar döner', () {
      for (final f in ['ayicik_bos_kazan.webp', 'ayicik_karistiriyor.webp']) {
        expect(readAnimation('assets/images/$f').loops, 0, reason: '$f döngüsü bitmemeli');
      }
    });
  });
}
