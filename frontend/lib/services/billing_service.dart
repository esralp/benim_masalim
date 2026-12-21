import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import 'credits_service.dart';
import 'store_platform.dart';

/// Mağazadaki bir ürün: fiyat mağazadan (Google Play / App Store), kullanıcının para biriminde gelir
/// (ör. "₺99,99").
@immutable
class StoreProduct {
  final String id;
  final String price;

  /// Fiyatın sayı hâli (ör. 99.99) ve para birimi simgesi (ör. "₺"); "tanesi X" hesabı için.
  final double? rawPrice;
  final String? currencySymbol;

  /// Mağaza kütüphanesinin kendi nesnesi (ProductDetails); arayüz bunu kullanmaz.
  final Object? raw;

  const StoreProduct({required this.id, required this.price, this.rawPrice, this.currencySymbol, this.raw});

  /// [stories] masallık paketin masal başına fiyatı (ör. "₺20,00"); hesaplanamazsa null.
  String? perStoryPrice(int stories) {
    final total = rawPrice;
    final symbol = currencySymbol;
    if (total == null || symbol == null || symbol.isEmpty || stories <= 0 || total <= 0) return null;
    return '$symbol${(total / stories).toStringAsFixed(2).replaceAll('.', ',')}';
  }
}

enum PurchaseOutcome {
  /// Ödeme doğrulandı, masal hakkı eklendi.
  credited,

  /// Ödeme alındı ama henüz tamamlanmadı ya da doğrulanamadı; tamamlanınca hak otomatik eklenecek.
  pending,

  /// Kullanıcı vazgeçti.
  canceled,

  /// Satın alma olmadı (mağaza yok, hata...). [PurchaseResult.message] açıklar.
  failed,
}

@immutable
class PurchaseResult {
  final PurchaseOutcome outcome;
  final String? message;

  const PurchaseResult(this.outcome, [this.message]);
}

/// Satın alma işlemleri. Arayüz bu soyut sınıfa bağlıdır; testlerde sahtesi verilir.
abstract class BillingGateway {
  /// Ürünü ve fiyatını mağazadan yükler. Mağaza kullanılamıyorsa ya da ürün yoksa null.
  Future<StoreProduct?> loadProduct(String productId);

  /// Birden çok ürünü tek seferde yükler; yalnızca mağazada bulunanlar, [ids] sırasıyla döner.
  /// Mağaza kullanılamıyorsa liste boştur.
  Future<List<StoreProduct>> loadProducts(Iterable<String> ids);

  /// Mağazanın ödeme ekranını açar; ödeme olursa sunucuya doğrulatıp hakkı ekletir.
  Future<PurchaseResult> buy(StoreProduct product);

  /// Tamamlanmış ama henüz hak olarak eklenmemiş satın almaları (ağ kopması, bekleyen ödeme...)
  /// tekrar sunucuya gönderir. Eklenen satın alma sayısını döner.
  Future<int> restore();
}

/// Mağazadan bir satın alma: sunucuya gönderilecek bilgi ve hak eklendikten sonra mağaza tarafında
/// bitirme (Google'da tüketme, App Store'da işlemi bitirme).
class _StorePurchase {
  final String productId;

  /// Google Play'de satın alma jetonu, App Store'da işlem numarası. Aynı anda tek istek için de anahtardır.
  final String key;
  final Future<void> Function() finish;

  const _StorePurchase(this.productId, this.key, this.finish);
}

/// Google Play Faturalandırma (Android) ve App Store (iOS, StoreKit 2) ile [BillingGateway].
///
/// Güvenlik (iki mağazada aynı): ödemenin gerçekliğine uygulama KARAR VERMEZ.
/// - Android: satın alma jetonu sunucuya gönderilir; sunucu Google'a sorar, hakkı ekler ve ürünü tüketir
///   (bkz. backend redeemPurchase). Sunucu tüketemezse uygulama kendi tarafında tüketir.
/// - iOS: işlem numarası sunucuya gönderilir; sunucu Apple'a sorar ve hakkı ekler (bkz. backend
///   redeemAppStorePurchase). İşlemi ancak bundan SONRA uygulama bitirir; bitirilmemiş işlem her açılışta
///   tekrar gönderilir.
/// Her iki durumda hak zaten eklendiği ve jeton/işlem sunucuda kayıtlı olduğu için ikinci kez hak eklenmez.
/// Satın alma mağazaya bu cihazın hesap bağıyla yapılır; sunucu başka cihazın satın almasını reddeder.
///
/// Uygulama açıkken tamamlanan ödemeler (ör. onay bekleyen bir ödeme, iOS'ta "Satın Almak İçin Sor"
/// onaylanınca) satın alma akışından yakalanır; uygulama kapalıyken tamamlananlar bir sonraki açılışta
/// [restore] ile eklenir.
class PlayBilling implements BillingGateway {
  PlayBilling._();

  static final PlayBilling instance = PlayBilling._();

  /// Testlerde gerçek mağaza yerine kullanılacak sahte.
  @visibleForTesting
  static BillingGateway? debugOverride;

  /// Arayüzün kullandığı mağaza (testlerde sahtesi).
  static BillingGateway get gateway => debugOverride ?? instance;

  /// Bir ödeme arka planda tamamlanınca (o an satın alma ekranı açık değilken) gösterilecek mesaj.
  void Function(String message)? onBackgroundMessage;

  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final Map<String, StoreProduct> _products = {};
  final Set<String> _redeeming = {};
  Completer<PurchaseResult>? _waiting;
  String? _waitingProductId;
  Timer? _retryTimer;

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _ios => StorePlatform.isApple;
  bool get _supported => _android || _ios;

  static final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

  /// Uygulama açılışında bir kez: satın alma akışını dinlemeye başlar.
  void start() {
    if (_subscription != null || !_supported) return;
    try {
      _subscription = InAppPurchase.instance.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) => debugPrint('Satın alma akışı hatası: $e'),
      );
    } catch (e) {
      debugPrint('Mağaza ödemesi başlatılamadı: $e');
    }
  }

  @override
  Future<StoreProduct?> loadProduct(String productId) async {
    final found = await loadProducts([productId]);
    return found.isEmpty ? null : found.first;
  }

  @override
  Future<List<StoreProduct>> loadProducts(Iterable<String> ids) async {
    final wanted = ids.toList();
    final missing = {for (final id in wanted) if (!_products.containsKey(id)) id};
    if (missing.isNotEmpty && _supported) {
      try {
        if (await InAppPurchase.instance.isAvailable()) {
          final response = await InAppPurchase.instance.queryProductDetails(missing);
          for (final details in response.productDetails) {
            _products[details.id] = StoreProduct(
              id: details.id,
              price: details.price,
              rawPrice: details.rawPrice,
              currencySymbol: details.currencySymbol,
              raw: details,
            );
          }
          if (response.notFoundIDs.isNotEmpty) {
            debugPrint('Ürün mağazada bulunamadı: ${response.notFoundIDs} (${response.error?.message ?? 'Play Console / App Store Connect\'te tanımlı ve etkin mi?'})');
          }
        }
      } catch (e) {
        debugPrint('Ürünler yüklenemedi: $e');
      }
    }
    return [for (final id in wanted) if (_products[id] != null) _products[id]!];
  }

  @override
  Future<PurchaseResult> buy(StoreProduct product) async {
    final details = product.raw;
    if (details is! ProductDetails) {
      return const PurchaseResult(PurchaseOutcome.failed, 'Satın alma şu an kullanılamıyor.');
    }
    if (_waiting != null) {
      return const PurchaseResult(PurchaseOutcome.failed, 'Önceki satın alma hâlâ sürüyor. Biraz bekleyip tekrar deneyin.');
    }
    var tag = CreditsService.instance.accountTag;
    if (tag == null) {
      await CreditsService.instance.refresh();
      tag = CreditsService.instance.accountTag;
    }
    // App Store hesap bağını yalnızca UUID olarak kabul eder; değilse sessizce yok sayardı.
    if (tag != null && _ios && !_uuid.hasMatch(tag)) tag = null;
    if (tag == null) {
      return const PurchaseResult(
        PurchaseOutcome.failed,
        'Sihirli kitaba bağlanamadık. İnternet bağlantınızı kontrol edip tekrar deneyin.',
      );
    }

    start();
    final completer = Completer<PurchaseResult>();
    _waiting = completer;
    _waitingProductId = product.id;
    try {
      final started = await InAppPurchase.instance.buyConsumable(
        // Hesap bağı mağazaya verilir (Google: obfuscatedAccountId, Apple: appAccountToken); sunucu
        // satın almanın bu cihaza ait olduğunu doğrular.
        purchaseParam: _ios
            ? PurchaseParam(productDetails: details, applicationUserName: tag)
            : GooglePlayPurchaseParam(productDetails: details, applicationUserName: tag),
        // Android: tüketmeyi sunucu yapar (hak eklendikten SONRA); uygulama kendiliğinden tüketmez.
        // iOS: eklenti bu değerin true olmasını şart koşar ama işlemi kendiliğinden BİTİRMEZ; işlem, hak
        // eklendikten sonra [_finishLocally] ile bitirilir.
        autoConsume: _ios,
      );
      if (!started && !completer.isCompleted) {
        // En sık sebep: önceki bir satın alma yarım kalmış (ürün "zaten sahip olunan" görünür).
        // Onu tamamlamayı dene; olmazsa kullanıcıya söyle.
        final restored = await restore();
        _complete(
          completer,
          restored > 0
              ? const PurchaseResult(PurchaseOutcome.credited)
              : const PurchaseResult(PurchaseOutcome.failed, 'Satın alma başlatılamadı. Lütfen biraz sonra tekrar deneyin.'),
        );
      }
    } on PlatformException catch (e) {
      debugPrint('Satın alma başlatılamadı: ${e.code} ${e.message}');
      if (_ios && e.code == 'storekit_duplicate_product_object') {
        // Bu paketin bitirilmemiş bir işlemi var (ör. ödeme alındı ama hak eklenmeden uygulama kapandı).
        // App Store o paketi yeniden sattırmaz; önce onu tamamla.
        final restored = await restore();
        _complete(
          completer,
          restored > 0
              ? const PurchaseResult(PurchaseOutcome.credited)
              : const PurchaseResult(
                  PurchaseOutcome.pending,
                  'Önceki bir satın almanız tamamlanmayı bekliyor. Birazdan otomatik eklenecek.',
                ),
        );
      } else {
        _complete(
          completer,
          PurchaseResult(PurchaseOutcome.failed, '${StorePlatform.storeName}\'a şu an ulaşılamıyor. Lütfen tekrar deneyin.'),
        );
      }
    } catch (e) {
      debugPrint('Satın alma başlatılamadı: $e');
      _complete(completer, const PurchaseResult(PurchaseOutcome.failed, 'Satın alma başlatılamadı. Lütfen tekrar deneyin.'));
    }

    return completer.future.timeout(
      const Duration(minutes: 10),
      onTimeout: () {
        _clearWaiting(completer);
        return const PurchaseResult(
          PurchaseOutcome.pending,
          'Ödemenin sonucu henüz gelmedi. Ödeme tamamlandıysa hakkınız otomatik eklenecek.',
        );
      },
    );
  }

  @override
  Future<int> restore() async {
    if (!_supported) return 0;
    try {
      if (!await InAppPurchase.instance.isAvailable()) return 0;
      var credited = 0;
      if (_ios) {
        // Bitirilmemiş işlemler: ödemesi alınmış ama hakkı henüz eklenmemiş (ya da eklenmiş ama uygulama
        // işlemi bitiremeden kapanmış) satın almalar.
        for (final t in await SK2Transaction.unfinishedTransactions()) {
          final id = int.tryParse(t.id);
          if (id == null) continue;
          final result = await _redeem(_StorePurchase(t.productId, t.id, () => SK2Transaction.finish(id)));
          if (result.outcome == PurchaseOutcome.credited) credited++;
        }
        return credited;
      }
      final addition = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final response = await addition.queryPastPurchases();
      for (final purchase in response.pastPurchases) {
        // Yalnızca tüketilmemiş satın almalar döner, yani hepsi henüz işlenmemiş ödemelerdir.
        if (purchase.status != PurchaseStatus.purchased && purchase.status != PurchaseStatus.restored) continue;
        final result = await _redeem(_fromDetails(purchase));
        if (result.outcome == PurchaseOutcome.credited) credited++;
      }
      return credited;
    } catch (e) {
      debugPrint('Satın almalar kontrol edilemedi: $e');
      return 0;
    }
  }

  /// Satın alma akışından gelen kaydı sunucuya gönderilecek biçime çevirir.
  _StorePurchase _fromDetails(PurchaseDetails p) {
    if (_ios) return _StorePurchase(p.productID, p.purchaseID ?? '', () => _finishLocally(p));
    return _StorePurchase(p.productID, p.verificationData.serverVerificationData, () => _finishLocally(p));
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      // Hata ve vazgeçme olaylarında ürün kimliği boş gelir; o an bekleyen satın almaya aittir.
      final waiting = (_waiting != null && (p.productID.isEmpty || p.productID == _waitingProductId)) ? _waiting : null;
      switch (p.status) {
        case PurchaseStatus.pending:
          if (waiting != null) _complete(waiting, const PurchaseResult(PurchaseOutcome.pending));
        case PurchaseStatus.canceled:
          if (waiting != null) _complete(waiting, const PurchaseResult(PurchaseOutcome.canceled));
        case PurchaseStatus.error:
          if (waiting != null) _complete(waiting, _resultForError(p.error));
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final purchase = _fromDetails(p);
          if (purchase.key.isEmpty) continue;
          final result = await _redeem(purchase);
          if (waiting != null) {
            _complete(waiting, result);
          } else if (result.outcome == PurchaseOutcome.credited) {
            onBackgroundMessage?.call('Ödemeniz onaylandı: masal hakkınız eklendi ✨');
          }
      }
    }
  }

  /// Satın almayı sunucuya doğrulatır. Aynı jeton/işlem için aynı anda tek istek gider.
  Future<PurchaseResult> _redeem(_StorePurchase p) async {
    if (!isStoryPackId(p.productId)) {
      return const PurchaseResult(PurchaseOutcome.failed, 'Bilinmeyen ürün.');
    }
    final key = p.key;
    if (!_redeeming.add(key)) return const PurchaseResult(PurchaseOutcome.pending);
    try {
      final r = _ios
          ? await CreditsService.instance.redeemAppStore(productId: p.productId, transactionId: key)
          : await CreditsService.instance.redeem(productId: p.productId, purchaseToken: key);
      switch (r.status) {
        case RedeemStatus.credited:
          if (!r.consumed) await p.finish();
          return const PurchaseResult(PurchaseOutcome.credited);
        case RedeemStatus.pending:
          return const PurchaseResult(PurchaseOutcome.pending);
        case RedeemStatus.retryLater:
          _scheduleRetry();
          return const PurchaseResult(
            PurchaseOutcome.pending,
            'Ödemeniz alındı. Masal hakkınız birazdan otomatik eklenecek; eklenmezse uygulamayı yeniden açın.',
          );
        case RedeemStatus.rejected:
          // iOS: Apple'ın iade ettiği işlemden hiçbir zaman hak gelmez; bitirilmezse her açılışta tekrar
          // gelir ve aynı paketin yeniden satın alınmasını engeller. Diğer retlerde (ör. başka cihazın
          // satın alması) işlem bitirilmez: sahibi olan cihaz onu hâlâ tamamlayabilmeli.
          if (_ios && r.reason == 'canceled') await p.finish();
          return PurchaseResult(PurchaseOutcome.failed, r.message);
      }
    } finally {
      _redeeming.remove(key);
    }
  }

  /// Hak eklendikten sonra satın almayı mağaza tarafında kapatır: Android'de sunucu tüketemediyse ürünü
  /// tüketir, iOS'ta işlemi bitirir. Olmazsa bir sonraki açılışta tekrar denenir (hak ikinci kez eklenmez).
  Future<void> _finishLocally(PurchaseDetails p) async {
    try {
      if (_ios) {
        await InAppPurchase.instance.completePurchase(p);
      } else {
        final addition = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
        await addition.consumePurchase(p);
      }
    } catch (e) {
      debugPrint('Satın alma kapatılamadı (bir sonraki açılışta tekrar denenecek): $e');
    }
  }

  /// Doğrulama geçici olarak yapılamadıysa kısa süre sonra bir kez daha dener.
  void _scheduleRetry() {
    if (_retryTimer?.isActive ?? false) return;
    _retryTimer = Timer(const Duration(seconds: 30), () async {
      final credited = await restore();
      if (credited > 0) onBackgroundMessage?.call('Ödemeniz onaylandı: masal hakkınız eklendi ✨');
    });
  }

  PurchaseResult _resultForError(IAPError? error) {
    final code = '${error?.message ?? ''} ${error?.code ?? ''}';
    debugPrint('Satın alma hatası: $code ${error?.details ?? ''}');
    if (code.contains('itemAlreadyOwned')) {
      // Yarım kalmış satın almayı hemen tamamlamayı dene.
      unawaited(restore().then((credited) {
        if (credited > 0) onBackgroundMessage?.call('Ödemeniz onaylandı: masal hakkınız eklendi ✨');
      }));
      return const PurchaseResult(
        PurchaseOutcome.pending,
        'Önceki bir satın almanız tamamlanmayı bekliyor. Birazdan otomatik eklenecek.',
      );
    }
    if (code.contains('billingUnavailable') || code.contains('serviceUnavailable') || code.contains('serviceDisconnected')) {
      return PurchaseResult(
        PurchaseOutcome.failed,
        StorePlatform.isApple
            ? 'App Store\'a şu an ulaşılamıyor. İnternet bağlantınızı kontrol edip tekrar deneyin.'
            : 'Google Play\'e şu an ulaşılamıyor. İnternet bağlantınızı ve Play Store\'u kontrol edip tekrar deneyin.',
      );
    }
    return const PurchaseResult(PurchaseOutcome.failed, 'Satın alma tamamlanamadı. Ücret alınmadı; lütfen tekrar deneyin.');
  }

  void _complete(Completer<PurchaseResult> completer, PurchaseResult result) {
    if (completer.isCompleted) return;
    _clearWaiting(completer);
    completer.complete(result);
  }

  void _clearWaiting(Completer<PurchaseResult> completer) {
    if (identical(_waiting, completer)) {
      _waiting = null;
      _waitingProductId = null;
    }
  }
}
