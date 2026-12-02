import 'dart:async';

import 'package:benim_masalim/presentation/screens/generating_story_screen.dart';
import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/story_reading_screen.dart';
import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/services/billing_service.dart';
import 'package:benim_masalim/services/credits_service.dart';
import 'package:benim_masalim/services/flutter_story_service.dart';
import 'package:benim_masalim/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

const _request = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız');

class _FakeService extends StoryService {
  _FakeService(this.behavior);

  final Future<GeneratedStory> Function(int call) behavior;
  int calls = 0;

  @override
  Future<GeneratedStory> generateStory(StoryRequest request) => behavior(++calls);
}

final _noCredits = StoryGenerationException(
  'Masal hakkınız kalmadı.',
  kind: GenerationFailure.noCredits,
  credits: CreditsState(
    total: 0,
    welcomeLeft: 0,
    paidCredits: 0,
    monthlyAvailable: false,
    nextMonthlyAt: DateTime(DateTime.now().year, 12, 22),
  ),
);

GeneratedStory _pages() => GeneratedStory(pages: [
      for (var i = 1; i <= 4; i++) GeneratedStoryPage(page: i, text: 'Sayfa $i', imagePath: ''),
    ]);

/// Üretim ekranındaki noktalar sonsuz animasyon oynattığı için pumpAndSettle bitmez.
Future<void> _flush(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> _open(WidgetTester tester, StoryService service, FakeBilling billing) async {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (home) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(home).push(MaterialPageRoute(
              builder: (_) => GeneratingStoryScreen(request: _request, service: service, billing: billing),
            )),
            child: const Text('ANA SAYFA'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('ANA SAYFA'));
  await _flush(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SoundHelper.enabled = false;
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
    CreditsService.instance.debugReset();
  });

  testWidgets('masal yazılırken hak bittiyse: hak alma penceresi; satın alınca masal KENDİLİĞİNDEN yazılır', (tester) async {
    final billing = FakeBilling();
    final service = _FakeService((call) async => call == 1 ? throw _noCredits : _pages());
    await _open(tester, service, billing);

    expect(find.text('Yeni bir masal için'), findsOneWidget);
    expect(find.textContaining('22 Aralık'), findsOneWidget);
    await tester.tap(find.text('1 masal · ₺30,00'));
    await _flush(tester);
    await _flush(tester);

    expect(billing.bought, [kStoryProductId]);
    expect(service.calls, 2, reason: 'satın almadan sonra masal tekrar istenmeli');
    await _flush(tester);
    expect(find.byType(StoryReadingScreen), findsOneWidget);
  });

  testWidgets('hak bittiyse ve "Şimdi değil" denirse ana menüye dönülür; masal tekrar istenmez', (tester) async {
    final billing = FakeBilling();
    final service = _FakeService((_) async => throw _noCredits);
    await _open(tester, service, billing);

    await tester.tap(find.text('Şimdi değil'));
    await _flush(tester);
    expect(find.byType(GeneratingStoryScreen), findsNothing);
    expect(find.text('ANA SAYFA'), findsOneWidget);
    expect(service.calls, 1);
    expect(billing.bought, isEmpty);
  });

  testWidgets('satın alma olmazsa (ör. bekleyen ödeme) masal yazılmaz, ana menüye dönülür', (tester) async {
    final billing = FakeBilling(result: const PurchaseResult(PurchaseOutcome.pending));
    final service = _FakeService((_) async => throw _noCredits);
    await _open(tester, service, billing);

    await tester.tap(find.text('1 masal · ₺30,00'));
    await _flush(tester);
    await _flush(tester);
    expect(find.text('Ödemeniz onay bekliyor'), findsOneWidget);
    await tester.tap(find.text('Tamam'));
    await _flush(tester);
    expect(service.calls, 1);
    expect(find.text('ANA SAYFA'), findsOneWidget);
  });

  testWidgets('çıkış uyarısı artık "günlük hak" değil, masal hakkından söz eder', (tester) async {
    final never = Completer<GeneratedStory>();
    final service = _FakeService((_) => never.future);
    await _open(tester, service, FakeBilling());
    await tester.tap(find.byTooltip('Geri'));
    await _flush(tester);
    expect(find.textContaining('masal hazırlanmaya devam eder'), findsOneWidget);
    expect(find.textContaining('kaybolacak'), findsNothing, reason: 'masal artık kaybolmuyor');
    expect(find.textContaining('günlük'), findsNothing);
    await tester.tap(find.text('Beklerim'));
    await _flush(tester);
  });
}
