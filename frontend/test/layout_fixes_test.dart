import 'dart:convert';
import 'dart:io';

import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/library_screen.dart';
import 'package:senin_masalin/presentation/screens/profile_screen.dart';
import 'package:senin_masalin/presentation/screens/saved_stories.dart';
import 'package:senin_masalin/presentation/screens/story_reading_screen.dart';
import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:senin_masalin/presentation/screens/story_save_screen.dart';
import 'package:senin_masalin/presentation/screens/story_selection_screen.dart';
import 'package:senin_masalin/presentation/screens/story_steps.dart';
import 'package:senin_masalin/presentation/widgets/magic_icon_button.dart';
import 'package:senin_masalin/presentation/widgets/plank_button.dart';
import 'package:senin_masalin/presentation/widgets/shrunk_hit_area.dart';
import 'package:senin_masalin/presentation/widgets/sign_button.dart';
import 'package:senin_masalin/services/flutter_story_service.dart';
import 'package:senin_masalin/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _req = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız', mekan: 'Büyük Şato', tema: 'Orman');
const _longText =
    'O sabah Ela pencereden baktığında bütün orman bembeyaz olmuştu. Ama bir tuhaflık vardı: ormanın her kış parıldayan '
    'sihirli ışıkları bu yıl hiç yanmamıştı. Ela atkısını sardı, botlarını giydi ve kalbi merakla küt küt atarak karlı '
    'patikaya çıktı. "Işıkları kim söndürdü acaba?" diye fısıldadı. Karların altından minik bir ses duyuldu.';

late Directory _root;

Future<void> _precache(WidgetTester tester, List<String> names) async {
  await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox(key: ValueKey('p')))));
  final ctx = tester.element(find.byKey(const ValueKey('p')));
  await tester.runAsync(() async {
    for (final n in names) {
      await precacheImage(AssetImage('assets/images/$n'), ctx).timeout(const Duration(seconds: 8), onTimeout: () {});
    }
  });
}

Future<void> _settleIo(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 25 && !done(); i++) {
    await _settleIo(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SoundHelper.enabled = false;
    GoogleFonts.berkshireSwash();
    GoogleFonts.fredoka(fontWeight: FontWeight.w700);
    GoogleFonts.fredoka(fontWeight: FontWeight.w600);
    GoogleFonts.cinzel(fontWeight: FontWeight.w900);
    GoogleFonts.ebGaramond(fontWeight: FontWeight.w700);
    await GoogleFonts.pendingFonts();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GlobalState.profiles
      ..clear()
      ..add(ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız'));
    GlobalState.activeProfileIndex = 0;
    _root = Directory.systemTemp.createTempSync('layout_fixes_');
    SavedStoriesStore.useDirectory(_root);
    StoryImages.debugSetDirectory(Directory('${_root.path}/images')..createSync());
    addTearDown(() {
      SavedStoriesStore.useDirectory(null);
      StoryImages.debugSetDirectory(null);
      try {
        _root.deleteSync(recursive: true);
      } catch (_) {}
    });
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

  group('seçim rafı', () {
    const sizes = {
      'iPhone SE 320x568': Size(320, 568),
      'Android 360x640': Size(360, 640),
      'iPhone 14 390x844': Size(390, 844),
      'Pro Max 430x932': Size(430, 932),
      'Tablet 768x1024': Size(768, 1024),
    };

    Rect hitRect(WidgetTester t, Finder f) {
      final layout = t.getRect(f);
      // Sayfa kısa ekranlarda orantılı küçültülür (FittedBox). hitSize küçültülmemiş (yerel)
      // ölçüdür; ekrandaki karşılığı için aynı ölçekle çarpılır. Kutunun yerel boyu 110'dur.
      final scale = layout.width / 110.0;
      final h = t.widget<ShrunkHitArea>(f).hitSize * scale;
      return Rect.fromCenter(center: layout.center, width: h.width.clamp(0, layout.width).toDouble(), height: h.height.clamp(0, layout.height).toDouble());
    }

    testWidgets('ayıcığın ayakları her ekran genişliğinde raf tahtasına basar (havada kalmaz, gömülmez)',
        timeout: const Timeout(Duration(seconds: 90)), (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'ayicik_bos_kazan.webp']);
      for (final e in sizes.entries) {
        phone(tester, e.value.width, e.value.height);
        await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
        await tester.pump(const Duration(milliseconds: 300));

        // Gerçekte çizilen konumlar (sayfa kısa ekranda küçültülür; ölçek oranı ikisine de uygulanır).
        final bear = tester.getRect(find.image(const AssetImage('assets/images/ayicik_bos_kazan.webp')));
        final shelf = tester.getRect(find.image(const AssetImage('assets/images/tema_kutusu.webp')).last);
        final feet = bear.top + bear.width * 437 / 854; // resimde ayak tabanı 437. satır (854 genişlik)
        final plank = shelf.top + shelf.width * 159 / 1300; // rafta üst tahtanın kenarı 159. satır
        final scale = shelf.width / (e.value.width - 10); // FittedBox küçültmesi
        expect((feet - plank) / scale, moreOrLessEquals(3, epsilon: 1),
            reason: '${e.key}: ayaklar tahtanın ${(feet - plank) / scale} birim altında (3 olmalı)');
      }
    });

    testWidgets('9 kutunun dokunma alanları hiçbir ekranda birbirine binmez ve kutunun içinde kalır',
        timeout: const Timeout(Duration(seconds: 90)), (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp']);
      for (final e in sizes.entries) {
        phone(tester, e.value.width, e.value.height);
        await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
        await tester.pump(const Duration(milliseconds: 300));

        final areas = find.byType(ShrunkHitArea);
        expect(areas, findsNWidgets(9), reason: e.key);
        final rects = [for (var i = 0; i < 9; i++) hitRect(tester, areas.at(i))];
        for (var i = 0; i < rects.length; i++) {
          // Kutu ne kadar daralırsa daralsın dokunulabilecek kadar büyük olmalı (~parmak ucu).
          // (Yerelde en az 56; en dar ekranda sayfa ~0.77'ye küçüldüğü için ekranda ~43.)
          expect(rects[i].width, greaterThanOrEqualTo(40), reason: '${e.key}: kutu $i dokunma alanı çok küçük');
          for (var j = i + 1; j < rects.length; j++) {
            final x = rects[i].intersect(rects[j]);
            expect(x.width > 0.5 && x.height > 0.5, isFalse, reason: '${e.key}: kutu $i ve $j dokunma alanları çakışıyor ($x)');
          }
        }
      }
    });

    testWidgets('sayfa SABİT: kaydırılamaz; 9 kutu ve alttaki buton hiçbir ekranda ekranın dışına çıkmaz',
        timeout: const Timeout(Duration(seconds: 90)), (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp', 'ayicik_bos_kazan.webp']);
      for (final e in sizes.entries) {
        final screen = Offset.zero & e.value;
        phone(tester, e.value.width, e.value.height);
        await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(Scrollable), findsNothing, reason: '${e.key}: sayfada kaydırılabilir alan olmamalı');
        expect(tester.takeException(), isNull, reason: '${e.key}: taşma/hata');

        final button = tester.getRect(find.text(storySteps[0].customButtonText));
        expect(screen.contains(button.topLeft) && screen.contains(button.bottomRight), isTrue,
            reason: '${e.key}: "${storySteps[0].customButtonText}" ekranın dışında ($button)');
        for (var i = 0; i < 9; i++) {
          final box = tester.getRect(find.byType(ShrunkHitArea).at(i));
          expect(screen.contains(box.topLeft) && screen.contains(box.bottomRight), isTrue,
              reason: '${e.key}: kutu $i ekranın dışında ($box)');
        }

        // Boş bir yerden yukarı/aşağı sürüklemek sayfayı oynatmamalı.
        final before = tester.getRect(find.text(storySteps[0].customButtonText));
        await tester.dragFrom(Offset(1, e.value.height * 0.5), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.dragFrom(Offset(1, e.value.height * 0.5), const Offset(0, 300));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.getRect(find.text(storySteps[0].customButtonText)), before, reason: '${e.key}: sayfa kaymış');
      }
    });

    testWidgets('telefonlarda sayfa küçültülmeden, eski görünümle sığar; yalnız çok kısa ekranlar küçülür', (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp']);
      double scaleAt(Size size) {
        phone(tester, size.width, size.height);
        return tester.getRect(find.byType(ShrunkHitArea).first).width / 110.0;
      }

      for (final size in const [Size(390, 844), Size(412, 915), Size(430, 932)]) {
        phone(tester, size.width, size.height);
        await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
        await tester.pump(const Duration(milliseconds: 300));
        expect(scaleAt(size), closeTo(1.0, 0.001), reason: '$size: sığıyor, küçültülmemeli');
      }

      phone(tester, 320, 568);
      await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.byType(ShrunkHitArea).first).width / 110.0, lessThan(1.0), reason: 'çok kısa ekranda küçülmeli');
    });

    testWidgets('sürüklenen kutu parmağın altında kalır: küçültülmüş sayfada da, küçültülmemişte de',
        timeout: const Timeout(Duration(seconds: 60)), (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp', 'ayicik_bos_kazan.webp']);
      for (final size in const [Size(390, 844), Size(320, 568)]) {
        phone(tester, size.width, size.height);
        await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
        await tester.pump(const Duration(milliseconds: 300));

        final box = tester.getRect(find.byType(Draggable<SelectionOption>).first);
        // Kutuyu merkezinden değil, sol-üstüne yakın bir yerinden tutuyoruz: tutuş noktası
        // yanlış ölçeklenirse kayma en çok orada görünür.
        final grab = box.topLeft + Offset(box.width * 0.30, box.height * 0.30);
        final gesture = await tester.startGesture(grab);
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();

        final feedback = tester.getRect(find.descendant(of: find.byType(ValueListenableBuilder<double>), matching: find.byType(Material)).first);
        final pointer = grab + const Offset(0, 60);
        final grabbedAt = pointer - feedback.topLeft; // sürüklenen kutunun neresini tuttuk
        expect(grabbedAt.dx / feedback.width, closeTo(0.30, 0.02), reason: '$size: tutuş noktası (x) kaymış');
        expect(grabbedAt.dy / feedback.height, closeTo(0.30, 0.02), reason: '$size: tutuş noktası (y) kaymış');
        expect(feedback.width, closeTo(box.width, 0.5), reason: '$size: sürüklenen kutu, raftaki kutuyla aynı boyda olmalı');

        await gesture.cancel(); // bırakmadan iptal: kazana düşüp seçim yapmasın
        await tester.pump();
      }
    });

    testWidgets('animasyonlu ayıcık ve bulanık gölgeli raf kendi katmanlarında: ayıcığın her karesi sayfayı yeniden çizmez',
        (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp', 'ayicik_bos_kazan.webp']);
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
      await tester.pump(const Duration(milliseconds: 300));

      Finder asset(String name) => find.byWidgetPredicate(
          (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.endsWith(name));
      Size boundarySize(Finder f) {
        RenderObject? node = tester.element(f.last).renderObject;
        while (node != null && !node.isRepaintBoundary) {
          node = node.parent;
        }
        return (node! as RenderBox).size;
      }

      // 320 karelik ayıcık sayfa açık kaldıkça oynar: katmanı yalnızca ayıcığın kendisi olmalı.
      final bear = boundarySize(asset('ayicik_bos_kazan.webp'));
      expect(bear.height, lessThan(844 * 0.5), reason: 'ayıcığın en yakın katmanı sayfanın büyük kısmı: her karede hepsi yeniden çizilir ($bear)');
      // Raf ve gölgesi hiç değişmez: ayrı katmanda saklanmalı.
      final shelf = boundarySize(asset('tema_kutusu.webp'));
      expect(shelf.height, lessThan(844 * 0.6), reason: 'raf bütün sayfayla aynı katmanda ($shelf)');
    });

    testWidgets('komşu kutuyla binen kenara dokunmak hiçbirini seçmez; kutunun ortası seçer', (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp']);
      phone(tester, 320, 568); // en dar ekran: yerleşim kutuları 42 px binişir
      await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
      await tester.pump(const Duration(milliseconds: 300));

      final draggables = find.byType(Draggable<SelectionOption>);
      final r0 = tester.getRect(draggables.at(0));
      final r1 = tester.getRect(draggables.at(1));
      expect(r0.right, greaterThan(r1.left), reason: 'bu ekranda yerleşim kutuları gerçekten biniyor olmalı');

      // Binen şeridin ortası: eskiden komşu kutuyu seçerdi.
      await tester.tapAt(Offset((r1.left + r0.right) / 2, r0.center.dy));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(StorySelectionScreen, skipOffstage: false), findsOneWidget, reason: 'bir şey seçilmemeliydi');

      // Kutunun ortası seçer.
      await tester.tapAt(r0.center);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(storySteps[1].title), findsOneWidget);
    });

    testWidgets('ekran okuyucu: her kutu adıyla okunan bir düğme; "Orman" çift dokunuşla seçilir', (tester) async {
      final semantics = tester.ensureSemantics();
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'gecis_efekti_on.webp', 'gecis_efekti_arka.webp']);
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(home: StorySelectionScreen(request: _req, creditsLookup: () async => null)));
      await tester.pump(const Duration(milliseconds: 300));

      for (final option in storySteps[0].options) {
        expect(find.bySemanticsLabel(option.name), findsOneWidget, reason: '"${option.name}" ekran okuyucuya tanıtılmamış');
      }
      final node = tester.getSemantics(find.bySemanticsLabel('Orman'));
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      // Ekran okuyucunun yaptığı gibi: anlamsal ağaçtaki düğmeye "dokun" eylemi gönder.
      tester.semantics.performAction(find.semantics.byLabel('Orman'), SemanticsAction.tap);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(storySteps[1].title), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('her adımda başlık parşömenin rulolarına, "Kendi ... Yarat" yazısı tahtanın kenarlarına taşmaz',
        timeout: const Timeout(Duration(seconds: 90)), (tester) async {
      await _precache(tester, ['tema_kutusu.webp', 'arkaplan.jpg', 'arkaplan_tema.webp', 'buton_kendi_tema.webp']);
      for (final size in const [Size(360, 780), Size(390, 844)]) {
        phone(tester, size.width, size.height);
        final cx = size.width / 2;
        // Parşömen: ekranın %75'i; kâğıt, görselin ortadaki %74'ü (rulolar iki yanda %13).
        final pw = size.width * 0.75;
        final paper = (left: cx - pw / 2 + pw * 0.13, right: cx + pw / 2 - pw * 0.13);
        // Tahta: 400 px'lik görselin x 141–632 / 801 arası; köşe süsleri için 12 px pay.
        final plank = (left: cx - 200 + 400 * 141 / 801 + 12, right: cx - 200 + 400 * 633 / 801 - 12);
        for (var i = 0; i < storySteps.length; i++) {
          final step = storySteps[i];
          await tester.pumpWidget(MaterialApp(
              home: StorySelectionScreen(key: ValueKey('$size$i'), request: _req, stepIndex: i, creditsLookup: () async => null)));
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull, reason: '$size ${step.title}');

          final title = tester.getRect(find.text(step.title));
          expect(title.left >= paper.left && title.right <= paper.right, isTrue,
              reason: '$size: "${step.title}" parşömenden taşıyor ($title, kâğıt $paper)');
          final custom = tester.getRect(find.text(step.customButtonText));
          expect(custom.left >= plank.left && custom.right <= plank.right, isTrue,
              reason: '$size: "${step.customButtonText}" tahtadan taşıyor ($custom, tahta $plank)');
        }
      }
    });
  });

  group('okuma ekranı', () {
    List<Map<String, dynamic>> pages(List<String> images) => [
          for (var i = 0; i < images.length; i++) {'page': i + 1, 'text': _longText, 'imagePath': images[i]}
        ];

    List<String> makeImages(int n) {
      final dir = Directory('${_root.path}/images');
      return [
        for (var i = 0; i < n; i++)
          (File('${dir.path}/p$i.jpg')..writeAsBytesSync(File('assets/images/magical_forest.webp').readAsBytesSync())).uri.pathSegments.last
      ];
    }

    testWidgets('resimli sayfada resim kısa ekranlarda küçülür; metin penceresi okunur kalır', timeout: const Timeout(Duration(seconds: 90)),
        (tester) async {
      await _precache(tester, ['arkaplan.jpg', 'masal_resim_1.webp', 'parsomen_yirtik.webp']);
      final images = makeImages(4);
      // (boyut, yazı ölçeği, metin penceresinin en az yüksekliği)
      final cases = [
        (const Size(320, 568), 1.0, 70.0),
        (const Size(360, 640), 1.0, 90.0),
        (const Size(390, 844), 1.0, 250.0),
        (const Size(320, 568), 1.4, 50.0),
      ];
      for (final (size, scale, minWindow) in cases) {
        phone(tester, size.width, size.height, scale: scale);
        await tester.pumpWidget(MaterialApp(home: StoryReadingScreen(request: _req, pages: pages(images))));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: '$size x$scale');

        final scroll = find.descendant(of: find.byType(PageView), matching: find.byType(SingleChildScrollView)).first;
        final window = tester.getRect(scroll).height - 140; // 40 üst + 100 alt dolgu
        expect(window, greaterThanOrEqualTo(minWindow), reason: '$size x$scale: metin penceresi çok dar ($window px)');
      }
    });

    testWidgets('390x844\'te resim karesi eskisi gibi 0.72*genişlik (görünüm değişmedi)', (tester) async {
      await _precache(tester, ['arkaplan.jpg', 'masal_resim_1.webp', 'parsomen_yirtik.webp']);
      final images = makeImages(1);
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(home: StoryReadingScreen(request: _req, pages: pages(images))));
      await tester.pump(const Duration(milliseconds: 300));

      final square = find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).image != null);
      expect(tester.getSize(square.first).width, closeTo(390 * 0.72, 0.5));
    });

    testWidgets('"Bu masal yapay zekâ ile yazıldı" notu yalnızca SON sayfada görünür', (tester) async {
      await _precache(tester, ['arkaplan.jpg', 'masal_resim_1.webp', 'parsomen_yirtik.webp']);
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(home: StoryReadingScreen(request: _req, pages: pages(['', '']))));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('yapay zekâ ile yazıldı'), findsNothing, reason: '1. sayfada olmamalı');
      await tester.tap(find.byIcon(Icons.arrow_forward_ios));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('yapay zekâ ile yazıldı'), findsOneWidget);
    });

    testWidgets('bildirim mesajı alttaki ileri/geri oklarını ÖRTMEZ (yüzen şerit okların üstünde)', (tester) async {
      await _precache(tester, ['arkaplan.jpg', 'masal_resim_1.webp', 'parsomen_yirtik.webp']);
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(home: StoryReadingScreen(request: _req, pages: pages(['', '']))));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('Bu masalı bildir'));
      await tester.pump(const Duration(milliseconds: 400));
      // Neyin gönderildiği ve ne kadar saklandığı bildirmeden ÖNCE söylenmeli.
      expect(find.textContaining('masalın metni (çocuğun adı çıkarılarak), varsa resimleri ve yazdığınız neden bize gönderilir'), findsOneWidget);
      await tester.tap(find.text('Bildir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      // Firebase olmayan ortamda bildirime özgü, doğru mesaj çıkar (üretim mesajı değil).
      expect(find.textContaining('Bildirim bu cihazda şu an gönderilemiyor'), findsOneWidget);
      expect(find.textContaining('Masal üretimi'), findsNothing);

      // (SnackBar widget'ının dış kutusu margin dahil ekranın dibine uzanır; görünen çubuğun
      // konumunu metnin konumu verir.)
      final snackText = tester.getRect(find.textContaining('Bildirim bu cihazda şu an gönderilemiyor'));
      final arrow = tester.getRect(find.byIcon(Icons.arrow_forward_ios));
      expect(snackText.bottom, lessThanOrEqualTo(arrow.top), reason: 'şerit ok düğmesini örtüyor (şerit metni $snackText, ok $arrow)');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('profil ve kütüphane', () {
    testWidgets('profil: düzenleme/silme ipucu her zaman görünür (tek çocuk da düzenlenebilir)', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg']);
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);
      expect(find.text('Düzenlemek ya da silmek için profilin üzerine uzun basın.'), findsOneWidget);

      GlobalState.profiles.add(ChildProfile(id: 'can', name: 'Can', age: 7, gender: 'erkek'));
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);
      expect(find.text('Düzenlemek ya da silmek için profilin üzerine uzun basın.'), findsOneWidget);
    });

    testWidgets('profil: başarım kartları küçük ekranda ve büyük yazıda taşmaz', timeout: const Timeout(Duration(seconds: 90)),
        (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg']);
      for (final (size, scale) in [
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 1.4),
        (const Size(360, 640), 1.4),
        (const Size(390, 844), 1.4),
        (const Size(768, 1024), 1.4),
      ]) {
        phone(tester, size.width, size.height, scale: scale);
        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await _settleIo(tester);
        expect(tester.takeException(), isNull, reason: '$size x$scale');
      }
    });

    testWidgets('profil: her kategoride kazanılanlar başta (kendi sırasıyla); sayaçlar doğru; "Yeni!" ve "Son kazanılanlar" yok',
        (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg']);
      phone(tester, 390, 844);
      // Alışkanlıklar'da Gece Kuşu listede 2. sırada; Masal Yazma'da Koleksiyoncu 3. sırada.
      final profile = GlobalState.activeProfile;
      profile.achievements
        ..clear()
        ..addAll(['night_owl', 'collector', 'first_story']);
      addTearDown(profile.achievements.clear);
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);

      final total = GlobalState.allAchievements.length;
      expect(find.text('3 / $total'), findsOneWidget);
      for (final c in AchievementCategory.values) {
        expect(find.text(c.label), findsOneWidget, reason: c.label);
      }
      expect(find.text('Son kazanılanlar'), findsNothing);
      expect(find.text('Yeni!', skipOffstage: false), findsNothing);

      Offset at(String text) => tester.getTopLeft(find.text(text, skipOffstage: false));
      List<String> titlesOf(AchievementCategory c) =>
          GlobalState.allAchievements.where((a) => a.category == c).map((a) => a.title).toList();
      // Kartları ekrandaki okuma sırasına (satır, sonra sütun) göre dizer.
      List<String> onScreen(AchievementCategory c) {
        final titles = titlesOf(c);
        titles.sort((x, y) {
          final dy = at(x).dy - at(y).dy;
          if (dy.abs() > 40) return dy.sign.toInt(); // farklı satır
          return (at(x).dx - at(y).dx).sign.toInt();
        });
        return titles;
      }

      // Alışkanlıklar: kazanılan Gece Kuşu ilk sırada, kilitliler kendi sırasıyla ardından.
      final habit = onScreen(AchievementCategory.habit);
      expect(habit.first, 'Gece Kuşu');
      expect(habit.skip(1).toList(), titlesOf(AchievementCategory.habit).where((t) => t != 'Gece Kuşu').toList());
      // Masal Yazma: kazanılan İlk İlham ve Koleksiyoncu kendi sıralarıyla başta.
      final writing = onScreen(AchievementCategory.writing);
      expect(writing.take(2).toList(), ['İlk İlham', 'Koleksiyoncu']);
      // Kategori sayacı.
      final habitTotal = titlesOf(AchievementCategory.habit).length;
      expect(find.text('1 / $habitTotal'), findsWidgets);
      expect(find.byIcon(Icons.lock_rounded, skipOffstage: false), findsNWidgets(total - 3));
    });

    testWidgets('profil: kilitli kartta ilerleme çubuğu; dokununca ayrıntı penceresi açılır', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg']);
      phone(tester, 390, 844);
      final profile = GlobalState.activeProfile;
      profile.achievements.clear();
      profile.readCount = 3;
      addTearDown(() => profile.readCount = 0);
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await _settleIo(tester);

      expect(find.text('3 / 5', skipOffstage: false), findsOneWidget, reason: 'Kitap Kurdu ilerlemesi');
      await tester.scrollUntilVisible(find.text('Kitap Kurdu'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Kitap Kurdu'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Şu ana kadar: 3 / 5'), findsOneWidget);
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Şu ana kadar'), findsNothing);
    });

    testWidgets('kütüphane: silme ipucu masal varken görünür, boşken görünmez', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'masal_resim_1.webp']);
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LibraryScreen()));
      await _pumpUntil(tester, () => find.textContaining('Henüz kaydedilmiş').evaluate().isNotEmpty);
      expect(find.textContaining('uzun bas'), findsNothing);

      await tester.runAsync(() => SavedStoriesStore.save(SavedStory(
            id: '1',
            childId: 'ela',
            childName: 'Ela',
            title: 'Büyük Şato Macerası',
            pages: [SavedStoryPage(page: 1, text: 'x', imagePath: '')],
            createdAt: DateTime(2026, 11, 18),
          )));
      await tester.pumpWidget(const MaterialApp(home: LibraryScreen(key: ValueKey('yeni'))));
      await _pumpUntil(tester, () => find.text('Büyük Şato Macerası').evaluate().isNotEmpty);
      expect(find.text('PDF olarak indirmek ya da silmek için masalın üzerine uzun basın.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('kütüphane: başlık Profiller gibi; plaka resmi yok, "Kütüphanem" geri butonunun hemen yanında', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg']);
      phone(tester, 390, 844);
      await tester.pumpWidget(const MaterialApp(home: LibraryScreen()));
      await _pumpUntil(tester, () => find.textContaining('Henüz kaydedilmiş').evaluate().isNotEmpty);

      final plaque = find.byWidgetPredicate((w) =>
          w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.contains('masal_resim_1'));
      expect(plaque, findsNothing);

      final back = tester.getRect(find.byType(MagicIconButton));
      final title = tester.getRect(find.text('Kütüphanem'));
      expect(title.left - back.right, closeTo(12, 1)); // Profiller'daki gibi 12 piksel boşluk
      expect(title.center.dy, closeTo(back.center.dy, 2)); // aynı satırda
      expect(tester.widget<Text>(find.text('Kütüphanem')).style!.fontSize, 28);
      expect(tester.takeException(), isNull);
    });
  });

  group('kütüphane kartı', () {
    testWidgets('masal adı büyük (15), tarih adın hemen altında: aradaki boşluk küçük (tek satırlık adda da)', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'masal_resim_1.webp']);
      phone(tester, 390, 844);
      await tester.runAsync(() => SavedStoriesStore.save(SavedStory(
            id: '1',
            childId: 'ela',
            childName: 'Ela',
            title: 'Kısa Ad',
            pages: [SavedStoryPage(page: 1, text: 'x', imagePath: '')],
            createdAt: DateTime(2026, 11, 18),
          )));
      await tester.pumpWidget(const MaterialApp(home: LibraryScreen()));
      await _pumpUntil(tester, () => find.text('Kısa Ad').evaluate().isNotEmpty);

      final title = find.text('Kısa Ad');
      expect(tester.widget<Text>(title).style!.fontSize, 15, reason: 'ad biraz büyütüldü (13 → 15)');
      final gap = tester.getRect(find.text('18.11.2026')).top - tester.getRect(title).bottom;
      expect(gap, lessThan(6), reason: 'ad ile tarih arasında çok boşluk var ($gap px)');
      expect(tester.takeException(), isNull);
    });

    testWidgets('iki satırlık uzun ad ve büyük yazı ayarında kart taşmaz', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'masal_resim_1.webp']);
      for (final (size, scale) in [(const Size(390, 844), 1.0), (const Size(320, 568), 1.4), (const Size(360, 640), 1.4)]) {
        phone(tester, size.width, size.height, scale: scale);
        await tester.runAsync(() => SavedStoriesStore.save(SavedStory(
              id: '${size.width}$scale',
              childId: 'ela',
              childName: 'Ela',
              title: 'Ormandaki Sihirli Işıkların Gizemli Hikâyesi',
              pages: [SavedStoryPage(page: 1, text: 'x', imagePath: '')],
              createdAt: DateTime(2026, 11, 18),
            )));
        await tester.pumpWidget(MaterialApp(home: LibraryScreen(key: ValueKey('$size$scale'))));
        await _pumpUntil(tester, () => find.textContaining('Ormandaki').evaluate().isNotEmpty);
        expect(tester.takeException(), isNull, reason: '$size x$scale');
      }
    });
  });

  group('kaydetme ekranı', () {
    final pagesArg = [
      {'page': 1, 'text': 'x', 'imagePath': ''}
    ];

    testWidgets('küçük ekran ve büyük yazıda taşmaz; "Kaydetme" butonuna kaydırarak ulaşılır', timeout: const Timeout(Duration(seconds: 90)),
        (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'buton_kendi_tema.webp']);
      for (final (size, scale) in [
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 1.4),
        (const Size(360, 640), 1.4),
        (const Size(390, 844), 1.0),
        (const Size(768, 1024), 1.0),
      ]) {
        phone(tester, size.width, size.height, scale: scale);
        await tester.pumpWidget(MaterialApp(home: StorySaveScreen(request: _req, pages: pagesArg)));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: '$size x$scale');

        await tester.ensureVisible(find.text('Kaydetme'));
        await tester.pump();
        final r = tester.getRect(find.text('Kaydetme'));
        expect(r.bottom <= size.height && r.top >= 0, isTrue, reason: '$size x$scale: "Kaydetme" ulaşılamıyor ($r)');
      }
    });

    testWidgets('butonlar açık tahta (buton_kendi_tema): büyük değil; aralarındaki boşluk ana menüdekiyle aynı, ekrana sığar',
        (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'buton_kendi_tema.webp']);
      for (final size in const [Size(390, 844), Size(412, 915), Size(360, 780)]) {
        phone(tester, size.width, size.height);
        await tester.pumpWidget(MaterialApp(home: StorySaveScreen(request: _req, pages: pagesArg)));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: '$size');

        expect(find.byType(SignButton), findsNothing, reason: '$size: eski büyük tabelalar kalmamalı');
        final buttons = find.byType(PlankButton);
        expect(buttons, findsNWidgets(3), reason: '$size: Masalı Kaydet + PDF Olarak İndir + Kaydetme');
        final assets = tester
            .widgetList<Image>(find.descendant(of: buttons.first, matching: find.byType(Image)))
            .map((i) => (i.image as AssetImage).assetName)
            .toSet();
        expect(assets, {'assets/images/buton_kendi_tema.webp'}, reason: '$size');

        final save = tester.getRect(buttons.at(0));
        final pdf = tester.getRect(buttons.at(1));
        final discard = tester.getRect(buttons.at(2));
        // Tahta, seçim ekranındaki "Kendi seçeneğini oluştur" tahtası boyunda (~ekranın %63'ü, ~55 px).
        expect(save.width, closeTo(size.width * 0.63, 1), reason: '$size: buton genişliği');
        expect(save.height, lessThan(65), reason: '$size: buton fazla büyük olmamalı');
        // Ana menüde tabelalar arası boşluk ekran yüksekliğinin %1,3'ü (buttonGap); burada da aynı.
        expect(pdf.top - save.bottom, closeTo(size.height * 0.013, 0.5), reason: '$size: üst boşluk');
        expect(discard.top - pdf.bottom, closeTo(size.height * 0.013, 0.5), reason: '$size: alt boşluk');
        // Kaydırmadan, hepsi ekranda.
        expect(Rect.fromLTWH(0, 0, size.width, size.height).contains(discard.bottomRight), isTrue, reason: '$size: alttaki buton ekran dışında ($discard)');
        expect(find.text('Masalı Kaydet'), findsOneWidget);
        expect(find.text('PDF Olarak İndir'), findsOneWidget);
        expect(find.text('Kaydetme'), findsOneWidget);
      }
    });

    testWidgets('kayıt başarısız olursa çocuğa TEKNİK hata metni gösterilmez; anlaşılır mesaj çıkar, tekrar denenebilir', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'buton_kendi_tema.webp']);
      // Klasör yerine bir DOSYA veriyoruz: kayıt yazılamaz (disk hatası benzetimi).
      final notADir = File('${_root.path}/klasor_degil')..writeAsStringSync('x');
      SavedStoriesStore.useDirectory(Directory(notADir.path));
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(home: StorySaveScreen(request: _req, pages: pagesArg)));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Masalı Kaydet'));
      await _pumpUntil(tester, () => find.textContaining('Masal kaydedilemedi').evaluate().isNotEmpty);

      expect(find.textContaining('Masal kaydedilemedi'), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing, reason: 'teknik hata metni ekrana sızmamalı');
      expect(find.textContaining('klasor_degil'), findsNothing, reason: 'dosya yolu ekrana sızmamalı');
      expect(find.text('Masalı Kaydet'), findsOneWidget, reason: 'buton yeniden kullanılabilir olmalı (Kaydediliyor... kalmamalı)');
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('kayıt sürerken geri tuşu çıkışı ENGELLER (çift kayıt yarışı); bitince kütüphaneye geçer', (tester) async {
      await _precache(tester, ['arkaplan_iki_bulut.jpg', 'buton_kendi_tema.webp', 'masal_resim_1.webp']);
      phone(tester, 390, 844);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (home) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(home).push(MaterialPageRoute(builder: (_) => StorySaveScreen(request: _req, pages: pagesArg))),
                child: const Text('AÇ'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('AÇ'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Masalı Kaydet'));
      await tester.pump(); // dosya yazımı (gerçek G/Ç) henüz bitmedi: ekran "kaydediliyor" durumunda
      expect(find.text('Kaydediliyor...'), findsOneWidget);

      await tester.binding.handlePopRoute(); // Android geri tuşu
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(StorySaveScreen), findsOneWidget, reason: 'kayıt sürerken geri tuşu ekranı kapatmamalı');

      await _pumpUntil(tester, () => find.byType(LibraryScreen).evaluate().isNotEmpty);
      expect(find.byType(LibraryScreen), findsOneWidget);
      // Masal tam bir kez kaydedildi. (Dosyayı senkron okuyoruz: testte gerçek ve sahte zaman
      // bölgelerini aynı kayıt kilidinde karıştırmak testi kilitler.)
      final saved = jsonDecode(File('${_root.path}/saved_stories.json').readAsStringSync()) as List;
      expect(saved.length, 1);
      await tester.pump(const Duration(seconds: 15)); // başarım bildirimleri kapansın
    });
  });
}
