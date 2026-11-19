import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/presentation/screens/story_selection_screen.dart';
import 'package:benim_masalim/presentation/screens/story_steps.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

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
        home: StorySelectionScreen(request: _baseRequest, stepIndex: step, quotaLookup: () async => null),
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

  testWidgets('günlük hak bitmişse en başta uyarır ve ana ekrana döner', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => StorySelectionScreen(
                  request: _baseRequest,
                  quotaLookup: () async => const QuotaStatus(limit: 5, remaining: 0, globalExhausted: false),
                ),
              )),
              child: const Text('BAŞLAT'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('BAŞLAT'));
    await tester.pumpAndSettle();

    expect(find.text('Bugünlük bu kadar ✨'), findsOneWidget);
    expect(find.textContaining('5 masal'), findsOneWidget);

    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();

    expect(find.byType(StorySelectionScreen), findsNothing);
    expect(find.text('BAŞLAT'), findsOneWidget);
  });

  testWidgets('hakkı olan kullanıcıya uyarı gösterilmez', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(MaterialApp(
      home: StorySelectionScreen(
        request: _baseRequest,
        quotaLookup: () async => const QuotaStatus(limit: 5, remaining: 3, globalExhausted: false),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Bugünlük bu kadar ✨'), findsNothing);
    expect(find.text('Temanı Seç!'), findsOneWidget);
  });

  testWidgets('hak durumu alınamazsa (null) sessizce devam edilir', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(MaterialApp(
      home: StorySelectionScreen(request: _baseRequest, quotaLookup: () async => null),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Bugünlük bu kadar ✨'), findsNothing);
    expect(find.text('Temanı Seç!'), findsOneWidget);
  });

  testWidgets('özel seçenek penceresi: boşken "Ekle" soluk, yazınca belirgin; Vazgeç kapatır', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(const MaterialApp(home: StorySelectionScreen(request: _baseRequest)));
    await precacheShelf(tester);

    await tester.tap(find.text(storySteps[0].customButtonText));
    await tester.pumpAndSettle();
    expect(find.text('Masal Dünyam'), findsOneWidget);

    double addOpacity() => tester.widget<Opacity>(find.ancestor(of: find.text('Ekle'), matching: find.byType(Opacity))).opacity;
    expect(addOpacity(), lessThan(1));

    await tester.enterText(find.byType(TextField), 'Sihirli Bahçe');
    await tester.pump();
    expect(addOpacity(), 1.0);

    await tester.tap(find.text('Vazgeç'), warnIfMissed: false);
    await tester.pumpAndSettle(); // Kapanış animasyonu bitince controller dispose edilir; hata vermemeli.
    expect(find.text('Masal Dünyam'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
