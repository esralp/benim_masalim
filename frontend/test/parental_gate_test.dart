import 'dart:math';

import 'package:benim_masalim/presentation/screens/global_state.dart';
import 'package:benim_masalim/presentation/widgets/parental_gate.dart';
import 'package:benim_masalim/presentation/widgets/parental_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// Bir düğmeyle [action]'ı çalıştırıp sonucunu ekrana yazan küçük bir uygulama.
Widget _host(Future<Object?> Function(BuildContext) action) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              final result = await action(context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('SONUÇ: $result')));
              }
            },
            child: const Text('AÇ'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('AÇ'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _phone(WidgetTester t, double w, double h, {double scale = 1.0}) {
  t.view.physicalSize = Size(w, h) * 2;
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearTextScaleFactorTestValue();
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

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('yetişkin kapısı', () {
    test('sorular iki basamaklı × tek basamaklı: sonuç 78-261, küçük bir çocuğun kolayca çözemeyeceği aralıkta', () {
      final random = Random(7);
      for (var i = 0; i < 500; i++) {
        final q = ParentalGate.newQuestion(random);
        expect(q.a, inInclusiveRange(13, 29));
        expect(q.b, inInclusiveRange(6, 9));
        expect(q.a * q.b, inInclusiveRange(78, 261));
      }
    });

    testWidgets('doğru cevap kapıyı geçirir (true döner)', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalGate.pass(c)));
      await _open(tester);

      expect(find.text('Yetişkin Kapısı'), findsOneWidget);
      await solveParentalGate(tester);

      expect(find.text('Yetişkin Kapısı'), findsNothing);
      expect(find.text('SONUÇ: true'), findsOneWidget);
    });

    testWidgets('YANLIŞ cevap kapıyı geçirmez: uyarı çıkar, YENİ ve FARKLI bir soru gelir, kutu temizlenir', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalGate.pass(c)));
      await _open(tester);

      final first = tester.widget<Text>(parentalGateQuestion()).data;
      final wrong = parentalGateAnswer(tester) + 1;
      await tester.enterText(find.byType(TextField), '$wrong');
      await tester.tap(find.text('Devam'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Yetişkin Kapısı'), findsOneWidget, reason: 'yanlış cevapta kapı kapanmamalı');
      expect(find.text('Yanlış cevap. Yeni bir soru deneyelim.'), findsOneWidget);
      expect(tester.widget<Text>(parentalGateQuestion()).data, isNot(first), reason: 'aynı soru tekrar sorulmamalı');
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      expect(find.textContaining('SONUÇ'), findsNothing);

      // Ardından doğru cevap yine geçirir.
      await solveParentalGate(tester);
      expect(find.text('SONUÇ: true'), findsOneWidget);
    });

    testWidgets('boş cevap da yanlış sayılır', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalGate.pass(c)));
      await _open(tester);
      await tester.tap(find.text('Devam'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Yanlış cevap. Yeni bir soru deneyelim.'), findsOneWidget);
      expect(find.textContaining('SONUÇ'), findsNothing);
    });

    testWidgets('Vazgeç false döner', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalGate.pass(c)));
      await _open(tester);
      await tester.tap(find.text('Vazgeç'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('SONUÇ: false'), findsOneWidget);
    });

    testWidgets('klavyeden Bitti ile de gönderilir; harf yazılamaz (yalnızca rakam)', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalGate.pass(c)));
      await _open(tester);

      await tester.enterText(find.byType(TextField), 'abc12');
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '12', reason: 'yalnızca rakam girilebilmeli');

      await tester.enterText(find.byType(TextField), '${parentalGateAnswer(tester)}');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('SONUÇ: true'), findsOneWidget);
    });

    testWidgets('dar ekranda ve büyük yazı ayarında taşmaz', (tester) async {
      _phone(tester, 320, 568, scale: 1.6);
      await tester.pumpWidget(_host((c) => ParentalGate.pass(c)));
      await _open(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Devam'), findsOneWidget);
    });
  });

  group('ebeveyn bilgilendirmesi + yetişkin kapısı', () {
    testWidgets('"Anladım" tek başına onaylamaz: yetişkin sorusu çıkar; çocuk geçemezse onay KAYDEDİLMEZ', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);

      await tester.tap(find.text('Anladım, devam et'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Yetişkin Kapısı'), findsOneWidget, reason: 'onaydan önce yetişkin sorusu gelmeli');

      // Çocuk yanlış cevap veriyor.
      await tester.enterText(find.byType(TextField), '${parentalGateAnswer(tester) + 3}');
      await tester.tap(find.text('Devam'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);
      expect(find.textContaining('SONUÇ'), findsNothing, reason: 'bilgilendirme hâlâ açık, sonuç yok');

      // Kapıdan vazgeçince bilgilendirme yerinde durur, onay yine yok.
      await tester.tap(find.text('Vazgeç').last);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Ebeveynler için kısa bilgi'), findsOneWidget);
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);
    });

    testWidgets('yetişkin sorusu doğru cevaplanınca onay kaydedilir ve true döner', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);

      await tester.tap(find.text('Anladım, devam et'));
      await tester.pump(const Duration(milliseconds: 400));
      await solveParentalGate(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(await GlobalState.hasAcceptedParentalNotice(), isTrue);
      expect(find.text('SONUÇ: true'), findsOneWidget);
    });

    testWidgets('bilgilendirmeden Vazgeç: onay yok, false döner', (tester) async {
      await tester.pumpWidget(_host((c) => ParentalNotice.ensureAccepted(c)));
      await _open(tester);
      await tester.tap(find.text('Vazgeç'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);
      expect(find.text('SONUÇ: false'), findsOneWidget);
    });

    testWidgets('eski sürüm (v1, v2) onayları geçerli SAYILMAZ: metin değiştiği için yeniden sorulur', (tester) async {
      SharedPreferences.setMockInitialValues({'parental_notice_v1_accepted': true, 'parental_notice_v2_accepted': true, 'parental_notice_v3_accepted': true});
      expect(await GlobalState.hasAcceptedParentalNotice(), isFalse);
    });
  });
}
