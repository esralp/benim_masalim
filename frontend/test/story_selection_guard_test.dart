import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/presentation/screens/story_selection_screen.dart';
import 'package:benim_masalim/presentation/screens/story_steps.dart';
import 'package:benim_masalim/services/credits_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'test_helpers.dart';

const _baseRequest = StoryRequest(childId: 'test', name: 'Ela', age: 6, gender: 'kız');

/// Açılan sayfaları (rota) kaydeder.
class _PushObserver extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushed.add(route);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Future<void> precacheShelf(WidgetTester tester) async {
    final context = tester.element(find.byType(StorySelectionScreen));
    await tester.runAsync(() => precacheImage(const AssetImage('assets/images/tema_kutusu.webp'), context));
    await tester.pump();
  }

  testWidgets('seçimden sonraki kısa beklemede başka kutuya dokunmak ikinci sayfa AÇMAZ', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const MaterialApp(home: StorySelectionScreen(request: _baseRequest)));
    await precacheShelf(tester);

    final options = find.byType(Draggable<SelectionOption>);
    await tester.tap(options.at(0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(options.at(1)); // bekleme sürerken ikinci dokunuş
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(seconds: 1));

    // Yığında 1. adım + 2. adım olmalı. (Korumasızken üçüncü bir sayfa daha açılıyordu.)
    expect(find.byType(StorySelectionScreen, skipOffstage: false), findsNWidgets(2));
    expect(find.text(storySteps[1].title), findsOneWidget);
  });

  testWidgets('sayfa geçişi TÜM adımlarda aynı: aynı bekleme, aynı hız, aynı eğri; ilk adım artık yavaş değil', (tester) async {
    phoneSize(tester);
    final waits = <int>[];
    final durations = <Duration>[];
    final midTransitionX = <double>[];

    for (var step = 0; step < storySteps.length - 1; step++) {
      final observer = _PushObserver();
      await tester.pumpWidget(MaterialApp(
        navigatorObservers: [observer],
        home: StorySelectionScreen(request: _baseRequest, stepIndex: step, creditsLookup: () async => null),
      ));
      await precacheShelf(tester);
      observer.pushed.clear(); // ana sayfanın kendi açılışını say(ma)

      await tester.tap(find.byType(Draggable<SelectionOption>).first);

      // Seçimden sayfa geçişinin başlamasına kadar geçen süre.
      var waited = 0;
      while (observer.pushed.isEmpty && waited < 2000) {
        await tester.pump(const Duration(milliseconds: 50));
        waited += 50;
      }
      waits.add(waited);
      expect(observer.pushed, hasLength(1), reason: 'adım $step: tam bir sayfa açılmalı');
      durations.add((observer.pushed.single as PageRouteBuilder).transitionDuration);

      // Geçişin ortasında yeni sayfanın yatay konumu (hız + eğriyi birlikte yakalar).
      await tester.pump(const Duration(milliseconds: 150));
      midTransitionX.add(tester.getTopLeft(find.byType(StorySelectionScreen).last).dx);

      // Geçiş 700 ms içinde bitmeli (eskiden ilk adımda 1 sn sürüyordu).
      await tester.pump(const Duration(milliseconds: 550));
      expect(tester.getTopLeft(find.byType(StorySelectionScreen).last).dx, 0, reason: 'adım $step: geçiş 700 ms içinde bitmedi');
      await tester.pump(const Duration(seconds: 1));
    }

    expect(waits.toSet(), hasLength(1), reason: 'bekleme adımlara göre değişmemeli: $waits');
    expect(waits.first, inInclusiveRange(200, 350), reason: 'seçimden sonraki bekleme kısa olmalı (eskiden ilk adımda 750 ms)');
    expect(durations.toSet(), hasLength(1), reason: 'geçiş süresi adımlara göre değişmemeli: $durations');
    expect(durations.first, const Duration(milliseconds: 600));
    expect(midTransitionX.map((x) => x.round()).toSet(), hasLength(1), reason: 'geçiş eğrisi/hızı adımlara göre değişmemeli: $midTransitionX');
  });

  Widget launcher(Widget screen) => MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)),
                child: const Text('BAŞLAT'),
              ),
            ),
          ),
        ),
      );

  const noCredits = CreditsState(total: 0, welcomeLeft: 0, paidCredits: 0, monthlyAvailable: false);

  testWidgets('masal hakkı yoksa EN BAŞTA hak alma penceresi; "Şimdi değil" ana ekrana döner, satın alma denenmez', (tester) async {
    phoneSize(tester);
    final billing = FakeBilling();
    await tester.pumpWidget(launcher(StorySelectionScreen(
      request: _baseRequest,
      creditsLookup: () async => CreditsState(
        total: 0,
        welcomeLeft: 0,
        paidCredits: 0,
        monthlyAvailable: false,
        nextMonthlyAt: DateTime(DateTime.now().year, 12, 22),
      ),
      billing: billing,
    )));
    await tester.tap(find.text('BAŞLAT'));
    await tester.pumpAndSettle();

    expect(find.text('Yeni bir masal için'), findsOneWidget);
    expect(find.textContaining('22 Aralık'), findsOneWidget, reason: 'sonraki ücretsiz masalın tarihi');
    expect(find.text('₺24,99'), findsOneWidget, reason: 'fiyat mağazadan gelir');
    expect(find.text('₺499,99'), findsOneWidget, reason: 'bütün paketler listelenir');

    await tester.tap(find.text('Şimdi değil'));
    await tester.pumpAndSettle();

    expect(find.byType(StorySelectionScreen), findsNothing);
    expect(find.text('BAŞLAT'), findsOneWidget);
    expect(billing.bought, isEmpty);
  });

  testWidgets('hak yokken satın alırsa sihirbaz devam eder (yetişkin sorusu yok)', (tester) async {
    phoneSize(tester);
    final billing = FakeBilling();
    await tester.pumpWidget(launcher(StorySelectionScreen(
      request: _baseRequest,
      creditsLookup: () async => noCredits,
      billing: billing,
    )));
    await tester.tap(find.text('BAŞLAT'));
    await tester.pumpAndSettle();

    await tester.tap(packTile(kStoryProductId));
    await tester.pumpAndSettle();

    expect(find.text('Yetişkin Kapısı'), findsNothing);
    expect(billing.bought, [kStoryProductId]);
    expect(find.text('Temanızı Seçin!'), findsOneWidget, reason: 'sihirbazda kalınmalı');
    expect(find.text('Masal hakkınız eklendi ✨'), findsOneWidget);
  });

  testWidgets('hakkı olan kullanıcıya pencere gösterilmez', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(MaterialApp(
      home: StorySelectionScreen(
        request: _baseRequest,
        creditsLookup: () async => const CreditsState(total: 2, welcomeLeft: 2, paidCredits: 0, monthlyAvailable: false),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Yeni bir masal için'), findsNothing);
    expect(find.text('Temanızı Seçin!'), findsOneWidget);
  });

  testWidgets('hak durumu alınamazsa (null) sessizce devam edilir', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(MaterialApp(
      home: StorySelectionScreen(request: _baseRequest, creditsLookup: () async => null),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Yeni bir masal için'), findsNothing);
    expect(find.text('Temanızı Seçin!'), findsOneWidget);
  });

  testWidgets('özel seçenek penceresi: boşken "Ekle" soluk, yazınca belirgin; Vazgeç kapatır', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const MaterialApp(home: StorySelectionScreen(request: _baseRequest)));
    await precacheShelf(tester);

    await tester.tap(find.text(storySteps[0].customButtonText));
    await tester.pumpAndSettle();
    expect(find.text('Masal Dünyam'), findsOneWidget);

    double addOpacity() => tester.widget<Opacity>(find.ancestor(of: find.text('Ekle'), matching: find.byType(Opacity))).opacity;
    // Soluk ama okunur: 0.45'te yeşil butonun içinde kayboluyordu.
    expect(addOpacity(), allOf(lessThan(1), greaterThanOrEqualTo(0.7)));
    expect(tester.widget<Text>(find.text('Ekle')).style?.shadows, isNotEmpty,
        reason: 'açık sarı yazı yeşil butondan koyu gölgeyle ayrılmalı');

    await tester.enterText(find.byType(TextField), 'Sihirli Bahçe');
    await tester.pump();
    expect(addOpacity(), 1.0);

    await tester.tap(find.text('Vazgeç'), warnIfMissed: false);
    await tester.pumpAndSettle(); // Kapanış animasyonu bitince controller dispose edilir; hata vermemeli.
    expect(find.text('Masal Dünyam'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('özel seçenek penceresi: küfür eklenmez (kutu temizlenir, "Bu kelime olmaz"); masum seçimle devam edilir',
      (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const MaterialApp(home: StorySelectionScreen(request: _baseRequest)));
    await precacheShelf(tester);

    await tester.tap(find.text(storySteps[0].customButtonText));
    await tester.pumpAndSettle();
    String? hint() => tester.widget<TextField>(find.byType(TextField)).decoration?.hintText;
    expect(hint(), 'Kişisel bilgi yazmayın');

    await tester.enterText(find.byType(TextField), 'Piçler Kralı');
    await tester.tap(find.text('Ekle'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Masal Dünyam'), findsOneWidget, reason: 'pencere açık kalmalı');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(hint(), 'Bu kelime olmaz');
    expect(find.text(storySteps[1].title), findsNothing, reason: 'sonraki adıma geçilmemeli');

    // Yeniden yazmaya başlayınca uyarı kalkar; masum ama küfre benzeyen bir seçim kabul edilir.
    await tester.enterText(find.byType(TextField), 'Sıkıcı Ders');
    await tester.pump();
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(hint(), 'Kişisel bilgi yazmayın');
    await tester.enterText(find.byType(TextField), 'Sıkıcı Ders');
    await tester.tap(find.text('Ekle'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Masal Dünyam'), findsNothing);
    expect(find.text(storySteps[1].title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
