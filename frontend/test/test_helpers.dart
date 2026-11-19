import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _gateQuestion = RegExp(r'^(\d+) × (\d+) = \?$');

Finder parentalGateQuestion() =>
    find.byWidgetPredicate((w) => w is Text && w.data != null && _gateQuestion.hasMatch(w.data!));

/// Ekrandaki "yetişkin kapısı" sorusunun doğru cevabı.
int parentalGateAnswer(WidgetTester tester) {
  final m = _gateQuestion.firstMatch(tester.widget<Text>(parentalGateQuestion()).data!)!;
  return int.parse(m[1]!) * int.parse(m[2]!);
}

/// Ekranda açık olan yetişkin kapısını doğru cevapla geçer.
Future<void> solveParentalGate(WidgetTester tester) async {
  expect(parentalGateQuestion(), findsOneWidget, reason: 'yetişkin kapısı açık olmalı');
  await tester.enterText(find.byType(TextField), '${parentalGateAnswer(tester)}');
  await tester.tap(find.text('Devam'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
