import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/splash_screen.dart';
import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:senin_masalin/presentation/screens/story_selection_screen.dart';
import 'package:senin_masalin/presentation/widgets/bouncing_button.dart';
import 'package:senin_masalin/presentation/widgets/home_assets.dart';
import 'package:senin_masalin/presentation/widgets/magic_dialog.dart';
import 'package:senin_masalin/presentation/widgets/plank_button.dart';
import 'package:senin_masalin/presentation/widgets/sign_button.dart';
import 'package:senin_masalin/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tahta görselli butonlar tahta, gümüş tabela metal tıklama sesi çalar; diğer butonlar sessizdir.
void main() {
  setUp(SoundHelper.debugPlayed.clear);

  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
  }

  Future<List<ButtonSound>> soundsAfterTap(WidgetTester tester, Widget button, Finder target) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 300, child: button)))));
    SoundHelper.debugPlayed.clear();
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 200));
    return List.of(SoundHelper.debugPlayed);
  }

  SignButton sign(String asset, String label) => SignButton(
        asset: asset,
        label: label,
        textColor: Colors.brown,
        shadowColor: Colors.white,
        onTap: () {},
      );

  testWidgets('ana menü: ahşap ve koyu ahşap tabelalar tahta, gümüş tabela metal sesi çalar', (tester) async {
    expect(await soundsAfterTap(tester, sign(HomeAssets.buttonWood, 'Ahşap'), find.text('Ahşap')), [ButtonSound.wood]);
    expect(await soundsAfterTap(tester, sign(HomeAssets.buttonDark, 'Koyu'), find.text('Koyu')), [ButtonSound.wood]);
    expect(await soundsAfterTap(tester, sign(HomeAssets.buttonSilver, 'Gümüş'), find.text('Gümüş')), [ButtonSound.metal]);
  });

  testWidgets('açık renk tahta buton (Kaydet / PDF / Kaydetme) tahta sesi çalar', (tester) async {
    expect(await soundsAfterTap(tester, PlankButton(label: 'Kaydet', onTap: () {}), find.text('Kaydet')),
        [ButtonSound.wood]);
  });

  testWidgets('pencere butonları tahta görselli olmadığı için ses çıkarmaz (ana buton dahil)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MagicDialog(
          title: 'Başlık',
          message: 'm',
          actions: [
            MagicDialogAction('Ana', () {}, kind: MagicActionKind.primary),
            MagicDialogAction('İkincil', () {}),
            MagicDialogAction('Sil', () {}, kind: MagicActionKind.danger),
            MagicDialogAction('Bağlantı', () {}, kind: MagicActionKind.link),
          ],
        ),
      ),
    ));
    for (final label in ['Ana', 'İkincil', 'Sil', 'Bağlantı']) {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(SoundHelper.debugPlayed, isEmpty);
  });

  /// Ekrandaki her BouncingButton'ın sesi içindeki görsele uymalı: tahta görsel → tahta,
  /// gümüş tabela → metal, ikisi de yoksa sessiz.
  void expectSoundsMatchImages(WidgetTester tester, {required int woodenButtons}) {
    const woodenAssets = {
      'assets/images/buton_kendi_tema.webp',
      HomeAssets.buttonWood,
      HomeAssets.buttonDark,
    };
    String? assetOf(ImageProvider? image) => image is AssetImage ? image.assetName : null;
    final buttons = find.byType(BouncingButton);
    var wooden = 0;
    for (final element in buttons.evaluate()) {
      // Görsel ya Image olarak ya da bir kutunun arka planı (DecorationImage) olarak çizilir.
      final assets = find
          .descendant(of: find.byElementPredicate((e) => e == element), matching: find.byWidgetPredicate((w) => w is Image || w is DecoratedBox))
          .evaluate()
          .map((e) {
            final w = e.widget;
            if (w is Image) return assetOf(w.image);
            final d = (w as DecoratedBox).decoration;
            return d is BoxDecoration ? assetOf(d.image?.image) : null;
          })
          .whereType<String>()
          .toSet();
      final expected = assets.any(woodenAssets.contains)
          ? ButtonSound.wood
          : assets.contains(HomeAssets.buttonSilver)
              ? ButtonSound.metal
              : ButtonSound.none;
      if (expected == ButtonSound.wood) wooden++;
      expect((element.widget as BouncingButton).sound, expected, reason: 'görseller: $assets');
    }
    expect(wooden, woodenButtons);
  }

  testWidgets('kahraman ekranında "Kahraman Ekle" tahta sesi çalar, diğerleri sessiz', (tester) async {
    phone(tester);
    GlobalState.profiles.clear();
    GlobalState.activeProfileIndex = 0;
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expectSoundsMatchImages(tester, woodenButtons: 1);
  });

  testWidgets('seçim ekranında "Kendi … Yarat" tahta sesi çalar, diğerleri sessiz', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MaterialApp(
      home: StorySelectionScreen(
        request: StoryRequest(childId: 'test', name: 'Ela', age: 6, gender: 'kız'),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expectSoundsMatchImages(tester, woodenButtons: 1);
  });
}
