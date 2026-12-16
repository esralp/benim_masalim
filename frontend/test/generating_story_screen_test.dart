import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:senin_masalin/presentation/screens/generating_story_screen.dart';
import 'package:senin_masalin/presentation/screens/global_state.dart';
import 'package:senin_masalin/presentation/screens/saved_stories.dart';
import 'package:senin_masalin/presentation/screens/story_draft_store.dart';
import 'package:senin_masalin/presentation/screens/story_reading_screen.dart';
import 'package:senin_masalin/presentation/screens/story_request.dart';
import 'package:senin_masalin/presentation/widgets/magic_dialog.dart';
import 'package:senin_masalin/services/flutter_story_service.dart';
import 'package:senin_masalin/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _request = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız');

class _FakeService extends StoryService {
  _FakeService(this.behavior);

  final Future<GeneratedStory> Function(int call) behavior;
  int calls = 0;

  @override
  Future<GeneratedStory> generateStory(StoryRequest request) => behavior(++calls);
}

/// Üretim ekranındaki noktalar sonsuz animasyon oynattığı için pumpAndSettle bitmez;
/// sabit süreli birkaç kare yeterli.
Future<void> _flush(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

Finder _asset(String name) => find.byWidgetPredicate(
    (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName.contains(name));

/// Ana sayfa → ara sayfa → üretim ekranı. Hata/çıkış davranışlarının hangi sayfaya
/// döndüğünü ayırt edebilmek için araya bir sayfa konur.
Future<void> _open(WidgetTester tester, StoryService service) async {
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (home) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(home).push(MaterialPageRoute(
              builder: (middle) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(middle).push(MaterialPageRoute(
                      builder: (_) => GeneratingStoryScreen(request: _request, service: service),
                    )),
                    child: const Text('ARA SAYFA'),
                  ),
                ),
              ),
            )),
            child: const Text('ANA SAYFA'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('ANA SAYFA'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('ARA SAYFA'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SoundHelper.enabled = false;
    // Gerçek fontlar yüklenmezse testte her harf çok geniş çizilir (sahte taşma/konum hatası).
    GoogleFonts.berkshireSwash();
    GoogleFonts.fredoka(fontWeight: FontWeight.w700);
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

  void phone(WidgetTester t, double w, double h, {double top = 0, double bottom = 0}) {
    t.view.physicalSize = Size(w, h) * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = FakeViewPadding(top: top * 2, bottom: bottom * 2);
    addTearDown(() {
      t.view.reset();
      t.view.resetPadding();
    });
  }

  group('düzen: balon ve yazılar her telefonda ekranda', () {
    // (ad, genişlik, yükseklik, durum çubuğu, alt çubuk)
    const phones = [
      ('iPhone SE/8 375x667', 375.0, 667.0, 20.0, 0.0),
      ('Android 360x640', 360.0, 640.0, 24.0, 0.0),
      ('Android 360x720', 360.0, 720.0, 24.0, 0.0),
      ('Android 360x780', 360.0, 780.0, 28.0, 0.0),
      ('Android 412x915', 412.0, 915.0, 32.0, 0.0),
      ('iPhone 14 390x844', 390.0, 844.0, 47.0, 34.0),
      ('iPhone Pro Max 430x932', 430.0, 932.0, 59.0, 34.0),
      ('Tablet 768x1024', 768.0, 1024.0, 24.0, 0.0),
    ];

    testWidgets('görünen bulut, balon yazısı ve başlık güvenli alanın içinde', timeout: const Timeout(Duration(seconds: 120)),
        (tester) async {
      // Bulutun gerçekten görünen (şeffaf olmayan) kutusunu görselin pikselinden bul:
      // görselin büyük kısmı şeffaf, kutusunun kendisi yanıltıcı.
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox(key: ValueKey('p')))));
      final ctx = tester.element(find.byKey(const ValueKey('p')));
      var cloud = Rect.zero;
      await tester.runAsync(() async {
        for (final n in ['arkaplan.jpg', 'ayicik_karistiriyor.webp', 'yeni_kitap.webp', 'dusunce_balonu.webp']) {
          await precacheImage(AssetImage('assets/images/$n'), ctx).timeout(const Duration(seconds: 8), onTimeout: () {});
        }
        final data = await rootBundle.load('assets/images/dusunce_balonu.webp');
        final img = (await (await ui.instantiateImageCodec(data.buffer.asUint8List())).getNextFrame()).image;
        final bytes = (await img.toByteData())!;
        var minX = img.width, minY = img.height, maxX = 0, maxY = 0;
        for (var y = 0; y < img.height; y++) {
          for (var x = 0; x < img.width; x++) {
            if (bytes.getUint8((y * img.width + x) * 4 + 3) > 24) {
              if (x < minX) minX = x;
              if (x > maxX) maxX = x;
              if (y < minY) minY = y;
              if (y > maxY) maxY = y;
            }
          }
        }
        cloud = Rect.fromLTRB(minX / img.width, minY / img.height, maxX / img.width, maxY / img.height);
      });

      for (final (name, w, h, top, bottom) in phones) {
        phone(tester, w, h, top: top, bottom: bottom);
        // Hiç tamamlanmayan servis: ekran "hazırlanıyor" durumunda kalır, hata penceresi çıkmaz.
        final never = Completer<GeneratedStory>();
        await tester.pumpWidget(MaterialApp(home: GeneratingStoryScreen(request: _request, service: _FakeService((_) => never.future))));
        await tester.pump();

        final box = tester.getRect(_asset('dusunce_balonu').first);
        final visible = Rect.fromLTRB(
          box.left + cloud.left * box.width,
          box.top + cloud.top * box.height,
          box.left + cloud.right * box.width,
          box.top + cloud.bottom * box.height,
        );
        final bubbleText = tester.getRect(find.textContaining('Size özel masal').first);
        final title = tester.getRect(find.textContaining('oluşturuluyor').first);
        final safe = Rect.fromLTRB(0, top, w, h - bottom);

        expect(visible.top, greaterThanOrEqualTo(top), reason: '$name: bulutun üstü durum çubuğunun altında kalmış ($visible)');
        expect(visible.left, greaterThanOrEqualTo(0), reason: '$name: bulut solda taşıyor ($visible)');
        expect(visible.right, lessThanOrEqualTo(w), reason: '$name: bulut sağda taşıyor ($visible)');
        expect(safe.contains(bubbleText.topLeft) && safe.contains(bubbleText.bottomRight), isTrue,
            reason: '$name: balon yazısı güvenli alanın dışında ($bubbleText, güvenli alan $safe)');
        expect(safe.contains(title.topLeft) && safe.contains(title.bottomRight), isTrue,
            reason: '$name: "Masalınız oluşturuluyor" güvenli alanın dışında ($title)');
        expect(tester.takeException(), isNull, reason: '$name: taşma/hata');
      }
    });
  });

  testWidgets('ayıcığın ve kazanın ayakları en üstteki kitabın kapağına basar (sırtın üstünde havada kalmaz)',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox(key: ValueKey('p')))));
    final ctx = tester.element(find.byKey(const ValueKey('p')));
    await tester.runAsync(() async {
      for (final n in ['arkaplan.jpg', 'ayicik_karistiriyor.webp', 'yeni_kitap.webp', 'dusunce_balonu.webp']) {
        await precacheImage(AssetImage('assets/images/$n'), ctx).timeout(const Duration(seconds: 8), onTimeout: () {});
      }
    });
    phone(tester, 412, 915, top: 32);
    final never = Completer<GeneratedStory>();
    await tester.pumpWidget(MaterialApp(home: GeneratingStoryScreen(request: _request, service: _FakeService((_) => never.future))));
    await tester.pump();

    final bear = tester.getRect(_asset('ayicik_karistiriyor').first); // 854x480 resim
    final book = tester.getRect(_asset('yeni_kitap').first); // 1300x1300 resim
    // Ayıcık resmindeki bir noktanın kitap resmindeki karşılığı (piksel).
    Offset inBook(double bx, double by) => Offset(
          (bear.left + bx / 854 * bear.width - book.left) / book.width * 1300,
          (bear.top + by / 480 * bear.height - book.top) / book.height * 1300,
        );
    // Kitap resminde üst kitabın kapağı: arka kenar ~262-300. satır, ön kenar (altın şeritli sırt)
    // sol tarafta ~363-377, sağda ~383-394. satır.
    final cauldronLegs = inBook(360, 439); // kazanın ayakları
    final bearFeet = inBook(500, 432); // ayıcığın ayakları
    expect(cauldronLegs.dy, inInclusiveRange(290, 355), reason: 'kazanın ayakları kapağın üstünde olmalı ($cauldronLegs)');
    expect(bearFeet.dy, inInclusiveRange(305, 370), reason: 'ayıcığın ayakları kapağın üstünde olmalı ($bearFeet)');
  });

  group('hata türüne göre pencere', () {
    testWidgets('geçici hata: "Vazgeç" ve "Tekrar Dene" çıkar; Tekrar Dene yeniden dener', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      final service = _FakeService((call) async => throw StoryGenerationException('Sunucu meşgul.'));
      await _open(tester, service);

      expect(find.text('Bir şeyler ters gitti 🌧️'), findsOneWidget);
      expect(find.text('Sunucu meşgul.'), findsOneWidget);
      expect(find.text('Vazgeç'), findsOneWidget);
      expect(find.text('Tekrar Dene'), findsOneWidget);

      await tester.tap(find.text('Tekrar Dene'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(service.calls, 2);
      expect(find.text('Bir şeyler ters gitti 🌧️'), findsOneWidget);
    });

    testWidgets('geçici hata: "Vazgeç" tüm sihirbazı kapatıp ANA SAYFAYA döner (bir önceki adıma değil)', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      final service = _FakeService((call) async => throw StoryGenerationException('Sunucu meşgul.'));
      await _open(tester, service);
      expect(find.text('Bir şeyler ters gitti 🌧️'), findsOneWidget);

      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();

      expect(find.byType(GeneratingStoryScreen), findsNothing);
      expect(find.text('ANA SAYFA'), findsOneWidget, reason: 'ara sayfada (sihirbazın içinde) değil, en başa dönmeli');
      expect(find.text('ARA SAYFA'), findsNothing);
      expect(service.calls, 1, reason: 'vazgeçince yeniden denememeli');
    });

    testWidgets('hata pencereleri uygulamanın tasarımında (MagicDialog); varsayılan AlertDialog değil', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      await _open(tester, _FakeService((_) async => throw StoryGenerationException('Sunucu meşgul.')));
      expect(find.byType(MagicDialog), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('günlük hak bitti: "Tekrar Dene" YOK; "Tamam" tüm sihirbazı kapatıp ana sayfaya döner', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      final service = _FakeService((_) async =>
          throw StoryGenerationException('Bugünlük masal hakkın doldu (5 masal).', kind: GenerationFailure.quotaExhausted));
      await _open(tester, service);

      expect(find.text('Bugünlük bu kadar ✨'), findsOneWidget);
      expect(find.textContaining('5 masal'), findsOneWidget);
      expect(find.text('Tekrar Dene'), findsNothing);
      expect(find.text('Vazgeç'), findsNothing);

      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();

      expect(find.byType(GeneratingStoryScreen), findsNothing);
      expect(find.text('ANA SAYFA'), findsOneWidget, reason: 'ara sayfada değil, en başa dönmeli');
      expect(service.calls, 1, reason: 'hak bittiyse yeniden denememeli');
    });

    testWidgets('seçimler reddedildi: "Tekrar Dene" YOK; "Seçimlere dön" bir adım geri götürür', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      final service = _FakeService((_) async => throw StoryGenerationException(
          'Bu seçim masal için uygun değil. Lütfen başka bir şey dene.',
          kind: GenerationFailure.changeChoices));
      await _open(tester, service);

      expect(find.text('Seçimlerinizi değiştirelim 🌈'), findsOneWidget);
      expect(find.text('Tekrar Dene'), findsNothing);

      await tester.tap(find.text('Seçimlere dön'));
      await tester.pumpAndSettle();

      expect(find.byType(GeneratingStoryScreen), findsNothing);
      expect(find.text('ARA SAYFA'), findsOneWidget, reason: 'sihirbazın son adımına (bir önceki sayfaya) dönmeli');
    });

    testWidgets('beklenmeyen (StoryGenerationException olmayan) hata geçici sayılır, çökmez', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      await _open(tester, _FakeService((_) async => throw StateError('beklenmedik')));
      expect(find.text('Masal oluşturulurken beklenmedik bir sorun oluştu.'), findsOneWidget);
      expect(find.text('Tekrar Dene'), findsOneWidget);
    });
  });

  group('başarı ve çıkış', () {
    testWidgets('masal gelince okuma ekranı açılır', (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      final service = _FakeService((_) async => GeneratedStory(pages: [
            GeneratedStoryPage(page: 1, text: 'Birinci sayfa', imagePath: ''),
            GeneratedStoryPage(page: 2, text: 'İkinci sayfa', imagePath: ''),
          ]));
      await _open(tester, service);
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.byType(StoryReadingScreen), findsOneWidget);
      expect(find.text('Birinci sayfa'), findsOneWidget);
    });

    testWidgets('beklerken çıkış: onay sorar; "Beklerim" kalır, "Çık" çıkar; sonradan gelen masal TASLAK olarak saklanır',
        (tester) async {
      phone(tester, 390, 844, top: 47, bottom: 34);
      final dir = Directory.systemTemp.createTempSync('gen_leave_');
      StoryImages.debugSetDirectory(dir);
      SavedStoriesStore.useDirectory(dir);
      StoryDraftStore.debugReset();
      addTearDown(() {
        StoryImages.debugSetDirectory(null);
        SavedStoriesStore.useDirectory(null);
        try {
          dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final image = File('${dir.path}/geç_gelen.jpg')..writeAsBytesSync([1, 2, 3]);
      final draftFile = File('${dir.path}/draft_story.json');

      final pending = Completer<GeneratedStory>();
      await _open(tester, _FakeService((_) => pending.future));
      expect(find.byType(GeneratingStoryScreen), findsOneWidget);

      // Geri oku → onay penceresi
      await tester.tap(find.byIcon(Icons.chevron_left));
      await _flush(tester);
      expect(find.text('Masal hazırlanıyor ✨'), findsOneWidget);

      await tester.tap(find.text('Beklerim'));
      await _flush(tester);
      expect(find.byType(GeneratingStoryScreen), findsOneWidget);

      // Android geri tuşu da aynı onayı sormalı
      await tester.binding.handlePopRoute();
      await _flush(tester);
      expect(find.text('Masal hazırlanıyor ✨'), findsOneWidget);

      await tester.tap(find.text('Çık'));
      await _flush(tester);
      expect(find.byType(GeneratingStoryScreen), findsNothing);

      // Kullanıcı çıktıktan SONRA masal gelirse: hak harcandı, masal kaybolmamalı.
      pending.complete(GeneratedStory(pages: [GeneratedStoryPage(page: 1, text: 'x', imagePath: 'geç_gelen.jpg')]));
      // Gerçek dosya G/Ç'si: yazılana kadar en çok ~5 sn bekle.
      for (var i = 0; i < 50 && !draftFile.existsSync(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(draftFile.existsSync(), isTrue);
      expect(draftFile.readAsStringSync(), contains('geç_gelen.jpg'));
      expect(image.existsSync(), isTrue, reason: 'taslağın resmi silinmemeli');
    });
  });

  group('servis: hata türü sınıflandırması', () {
    // exceptionFor doğrudan FirebaseFunctionsException ister; paketin sınıfını import etmeden
    // davranışı StoryGenerationException üzerinden doğruluyoruz.
    test('retryable yalnızca geçici hatada true', () {
      expect(StoryGenerationException('x').retryable, isTrue);
      expect(StoryGenerationException('x', kind: GenerationFailure.changeChoices).retryable, isFalse);
      expect(StoryGenerationException('x', kind: GenerationFailure.quotaExhausted).retryable, isFalse);
    });
  });
}
