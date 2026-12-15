import 'package:benim_masalim/services/billing_service.dart';
import 'package:benim_masalim/services/credits_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Play Console'daki gerçek fiyatlar gibi sahte paketler (24,99 / 99,99 / 179,99 / 499,99).
const fakeStorePacks = [
  StoreProduct(id: kStoryProductId, price: '₺24,99', rawPrice: 24.99, currencySymbol: '₺'),
  StoreProduct(id: 'masal_5', price: '₺99,99', rawPrice: 99.99, currencySymbol: '₺'),
  StoreProduct(id: 'masal_10', price: '₺179,99', rawPrice: 179.99, currencySymbol: '₺'),
  StoreProduct(id: 'masal_30', price: '₺499,99', rawPrice: 499.99, currencySymbol: '₺'),
];

/// Paket satırı (StoryPackList): ürün kimliğiyle bulunur.
Finder packTile(String productId) => find.byKey(ValueKey('pack-$productId'));

/// Gerçek Google Play yerine sahte mağaza: ne satın alındığını kaydeder, verilen sonucu döner.
class FakeBilling implements BillingGateway {
  FakeBilling({
    this.products = fakeStorePacks,
    this.result = const PurchaseResult(PurchaseOutcome.credited),
    this.restoreCredited = 0,
    this.onBuy,
  });

  /// Mağazada bulunan ürünler; boş liste: mağaza kullanılamıyor (ya da ürünler etkin değil).
  List<StoreProduct> products;
  PurchaseResult result;
  int restoreCredited;

  /// Satın alma sırasında çalışır (ör. sunucunun hakları güncellemesini taklit etmek için).
  void Function()? onBuy;

  final bought = <String>[];
  var restoreCalls = 0;

  @override
  Future<StoreProduct?> loadProduct(String productId) async {
    for (final p in products) {
      if (p.id == productId) return p;
    }
    return null;
  }

  @override
  Future<List<StoreProduct>> loadProducts(Iterable<String> ids) async => [
        for (final id in ids)
          for (final p in products)
            if (p.id == id) p,
      ];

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
