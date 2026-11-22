import 'package:benim_masalim/services/billing_service.dart';
import 'package:benim_masalim/services/credits_service.dart';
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

/// Gerçek Google Play yerine sahte mağaza: ne satın alındığını kaydeder, verilen sonucu döner.
class FakeBilling implements BillingGateway {
  FakeBilling({
    this.product = const StoreProduct(id: kStoryProductId, price: '₺30,00'),
    this.result = const PurchaseResult(PurchaseOutcome.credited),
    this.restoreCredited = 0,
    this.onBuy,
  });

  /// null: mağaza kullanılamıyor.
  StoreProduct? product;
  PurchaseResult result;
  int restoreCredited;

  /// Satın alma sırasında çalışır (ör. sunucunun hakları güncellemesini taklit etmek için).
  void Function()? onBuy;

  final bought = <String>[];
  var restoreCalls = 0;

  @override
  Future<StoreProduct?> loadProduct(String productId) async => product;

  @override
  Future<PurchaseResult> buy(StoreProduct product) async {
    bought.add(product.id);
    onBuy?.call();
    return result;
  }

  @override
  Future<int> restore() async {
    restoreCalls++;
    return restoreCredited;
  }
}
