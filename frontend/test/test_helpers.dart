import 'package:benim_masalim/services/billing_service.dart';
import 'package:benim_masalim/services/credits_service.dart';
import 'package:flutter_test/flutter_test.dart';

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
