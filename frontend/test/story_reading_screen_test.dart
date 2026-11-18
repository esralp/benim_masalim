import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/screens/loading_animation_screen.dart';
import 'package:benim_masalim/presentation/screens/story_reading_screen.dart';
import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/utils/sound_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _request = StoryRequest(childId: 'ela', name: 'Ela', age: 6, gender: 'kız', mekan: 'Büyük Şato');

List<Map<String, dynamic>> _pages(int n) => [
      for (var i = 1; i <= n; i++) {'page': i, 'text': 'Sayfa $i metni', 'imagePath': ''},
    ];

/// Okuma ekranını, geri dönülebilecek bir ana sayfanın üstüne açar.
Future<void> _openReading(
  WidgetTester tester, {
  required bool isSavedStory,
  int pageCount = 2,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => StoryReadingScreen(
                request: _request,
                pages: _pages(pageCount),
                isSavedStory: isSavedStory,
                savedTitle: isSavedStory ? 'Kayıtlı Masal' : null,
              ),
            )),
            child: const Text('MASALI AÇ'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('MASALI AÇ'));
  await tester.pumpAndSettle();
  expect(find.byType(StoryReadingScreen), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ChildProfile ela;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SoundHelper.enabled = false; // Ses eklentisi testlerde yok.
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ela = ChildProfile(id: 'ela', name: 'Ela', age: 6, gender: 'kız');
    GlobalState.profiles
      ..clear()
      ..add(ela);
    GlobalState.activeProfileIndex = 0;
  });

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  group('çıkış', () {
    testWidgets('kütüphaneden açılan masal: kapat butonu soru sormadan geri döner', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: true);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();

      expect(find.byType(StoryReadingScreen), findsNothing);
      expect(find.text('Masaldan çıkılsın mı?'), findsNothing);
    });

    testWidgets('yeni masal: kapat butonu önce kaydetme sorusunu açar; "Okumaya devam" ekranda bırakır', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: false);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      expect(find.text('Masaldan çıkılsın mı?'), findsOneWidget);

      await tester.tap(find.text('Okumaya devam'));
      await tester.pumpAndSettle();

      expect(find.text('Masaldan çıkılsın mı?'), findsNothing);
      expect(find.byType(StoryReadingScreen), findsOneWidget);
    });

    testWidgets('yeni masal: Android geri tuşu da masalı sessizce kaybettirmez, soru sorar', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: false);

      await tester.binding.handlePopRoute(); // sistem geri tuşu
      await tester.pumpAndSettle();

      expect(find.text('Masaldan çıkılsın mı?'), findsOneWidget);
      expect(find.byType(StoryReadingScreen), findsOneWidget);
    });

    testWidgets('yeni masal: "Kaydetmeden çık" ana menüye döner', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: false);

      await tester.tap(find.byTooltip('Kapat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydetmeden çık'));
      await tester.pumpAndSettle();

      expect(find.byType(StoryReadingScreen), findsNothing);
      expect(find.byType(LoadingAnimationScreen), findsOneWidget);
    });

    testWidgets('kütüphaneden açılan masalda Android geri tuşu doğrudan geri döner', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: true);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(StoryReadingScreen), findsNothing);
    });
  });

  group('"Okunan masal" sayacı', () {
    testWidgets('sadece açmak sayılmaz; son sayfaya ulaşınca bir kez artar', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: true, pageCount: 3);
      expect(ela.readCount, 0, reason: 'ekranı açmak masalı "okunmuş" yapmamalı');

      await tester.drag(find.byType(PageView), const Offset(-300, 0)); // 2. sayfa
      await tester.pumpAndSettle();
      expect(ela.readCount, 0, reason: 'son sayfaya gelinmedi');

      await tester.drag(find.byType(PageView), const Offset(-300, 0)); // 3. (son) sayfa
      await tester.pumpAndSettle();
      expect(ela.readCount, 1);

      // Geri-ileri gidip gelmek tekrar saymaz.
      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(ela.readCount, 1);
    });

    testWidgets('tek sayfalık masal açılınca okunmuş sayılır', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: true, pageCount: 1);
      await tester.pumpAndSettle();
      expect(ela.readCount, 1);
    });
  });

  group('resimsiz sayfa', () {
    testWidgets('boş çerçeve yerine küçük bir süs gösterilir; metin görünür', (tester) async {
      phoneSize(tester);
      await _openReading(tester, isSavedStory: true);

      expect(find.byIcon(Icons.auto_awesome), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(find.text('Sayfa 1 metni'), findsOneWidget);
    });
  });
}
