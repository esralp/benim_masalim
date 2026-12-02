
import 'package:benim_masalim/presentation/screens/story_request.dart';
import 'package:benim_masalim/presentation/screens/story_selection_screen.dart';
import 'package:benim_masalim/presentation/screens/story_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _baseRequest = StoryRequest(childId: 'test', name: 'Ela', age: 6, gender: 'kız');

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('7 adımın her biri 9 seçenek içeriyor ve doğru alanı dolduruyor', () {
    expect(storySteps, hasLength(7));
    for (final step in storySteps) {
      expect(step.options, hasLength(9), reason: '${step.title} rafı 3x3 olmalı');
    }

    var request = _baseRequest;
    for (final step in storySteps) {
      request = step.apply(request, step.options.first.name);
    }
    expect(request.tema, 'Orman');
    expect(request.mekan, 'Büyük Şato');
    expect(request.gorev, 'Kralı Kurtar');
    expect(request.ders, 'Sevgi');
    expect(request.ton, 'Komik');
    expect(request.mevsim, 'Güneşli');
    expect(request.dostKarakter, 'Köpek');
    expect(request.usedCustomInput, isFalse);
  });

  testWidgets('seçeneğe dokununca sıradaki adıma geçiliyor', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: StorySelectionScreen(request: _baseRequest)));
    expect(find.text('Temanızı Seçin!'), findsOneWidget);

    // Raf resmi yüklenmeden rafın yüksekliği 0 olur ve altındaki buton
    // kutuların üstüne kayar; gerçek telefondaki gibi önce resmi yükle.
    final context = tester.element(find.byType(StorySelectionScreen));
    await tester.runAsync(() => precacheImage(const AssetImage('assets/images/tema_kutusu.webp'), context));
    await tester.pump();

    // Adım 1 → 6: her adımda ilk seçeneğe dokun, bir sonraki başlık görünmeli
    for (var i = 0; i < storySteps.length - 1; i++) {
      // Kutunun ortasına (resme) dokun. Not: alttaki yazılı tabela kutunun
      // dışına taştığı için dokunmaya tepki vermiyor.
      // Önceki adımlar arkada durmaya devam ettiği için en üstteki sayfayı seç.
      final topScreen = find.byType(StorySelectionScreen).last;
      await tester.tap(find.descendant(of: topScreen, matching: find.byType(Draggable<SelectionOption>)).first);
      await tester.pump(const Duration(milliseconds: 800)); // tema adımındaki bekleme
      await tester.pump(const Duration(seconds: 1)); // sayfa geçiş animasyonu
      expect(find.text(storySteps[i + 1].title), findsOneWidget, reason: '${i + 2}. adım açılmalı');
    }
  });
}
