import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'credits_service.dart';

/// Mağazadaki bir ürün: fiyat Google Play'den, kullanıcının para biriminde gelir (ör. "₺40,00").
@immutable
class StoreProduct {
  final String id;
  final String price;

  /// Mağaza kütüphanesinin kendi nesnesi (ProductDetails); arayüz bunu kullanmaz.
  final Object? raw;

  const StoreProduct({required this.id, required this.price, this.raw});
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

  /// Google Play ödeme ekranını açar; ödeme olursa sunucuya doğrulatıp hakkı ekletir.
  Future<PurchaseResult> buy(StoreProduct product);

  /// Tamamlanmış ama henüz hak olarak eklenmemiş satın almaları (ağ kopması, bekleyen ödeme...)
  /// tekrar sunucuya gönderir. Eklenen satın alma sayısını döner.
  Future<int> restore();
}

/// Google Play Faturalandırma ile [BillingGateway].
///
/// Güvenlik: ödemenin gerçekliğine uygulama KARAR VERMEZ. Satın alma jetonu sunucuya gönderilir;
/// sunucu Google'a sorar, hakkı ekler ve ürünü tüketir (bkz. backend redeemPurchase). Sunucu tüketemezse
/// uygulama kendi tarafında tüketir: hak zaten eklendiği ve jeton sunucuda kayıtlı olduğu için ikinci
/// kez hak eklenmez.
///
/// Uygulama açıkken tamamlanan ödemeler (ör. onay bekleyen bir ödeme sonradan onaylanınca) satın alma
/// akışından yakalanır; uygulama kapalıyken tamamlananlar bir sonraki açılışta [restore] ile eklenir.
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

  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Uygulama açılışında bir kez: satın alma akışını dinlemeye başlar.
  void start() {
    if (_subscription != null || !_supported) return;
    try {
      _subscription = InAppPurchase.instance.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) => debugPrint('Satın alma akışı hatası: $e'),
      );
    } catch (e) {
      debugPrint('Google Play ödeme başlatılamadı: $e');
    }
  }

  @override
  Future<StoreProduct?> loadProduct(String productId) async {
    final cached = _products[productId];
    if (cached != null) return cached;
    if (!_supported) return null;
    try {
      if (!await InAppPurchase.instance.isAvailable()) return null;
      final response = await InAppPurchase.instance.queryProductDetails({productId});
      if (response.productDetails.isEmpty) {
        debugPrint('Ürün mağazada bulunamadı: $productId (${response.error?.message ?? 'Play Console\'da tanımlı mı?'})');
        return null;
      }
      final details = response.productDetails.first;
      return _products[productId] = StoreProduct(id: details.id, price: details.price, raw: details);
    } catch (e) {
      debugPrint('Ürün yüklenemedi: $e');
      return null;
    }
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
        // Hesap numarası Google'a verilir; sunucu satın almanın bu cihaza ait olduğunu doğrular.
        purchaseParam: GooglePlayPurchaseParam(productDetails: details, applicationUserName: tag),
        // Tüketmeyi sunucu yapar (hak eklendikten SONRA); uygulama kendiliğinden tüketmez.
        autoConsume: false,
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
      _complete(completer, const PurchaseResult(PurchaseOutcome.failed, 'Google Play\'e şu an ulaşılamıyor. Lütfen tekrar deneyin.'));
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
      final addition = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final response = await addition.queryPastPurchases();
      var credited = 0;
      for (final purchase in response.pastPurchases) {
        // Yalnızca tüketilmemiş satın almalar döner, yani hepsi henüz işlenmemiş ödemelerdir.
        if (purchase.status != PurchaseStatus.purchased && purchase.status != PurchaseStatus.restored) continue;
        final result = await _redeem(purchase);
        if (result.outcome == PurchaseOutcome.credited) credited++;
      }
      return credited;
    } catch (e) {
      debugPrint('Satın almalar kontrol edilemedi: $e');
      return 0;
    }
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
          if (p.verificationData.serverVerificationData.isEmpty) continue;
          final result = await _redeem(p);
          if (waiting != null) {
            _complete(waiting, result);
          } else if (result.outcome == PurchaseOutcome.credited) {
            onBackgroundMessage?.call('Ödemeniz onaylandı: masal hakkınız eklendi ✨');
          }
      }
    }
  }

  /// Satın almayı sunucuya doğrulatır. Aynı jeton için aynı anda tek istek gider.
  Future<PurchaseResult> _redeem(PurchaseDetails p) async {
    if (p.productID != kStoryProductId) {
      return const PurchaseResult(PurchaseOutcome.failed, 'Bilinmeyen ürün.');
    }
    final token = p.verificationData.serverVerificationData;
    if (!_redeeming.add(token)) return const PurchaseResult(PurchaseOutcome.pending);
    try {
      final r = await CreditsService.instance.redeem(productId: p.productID, purchaseToken: token);
      switch (r.status) {
        case RedeemStatus.credited:
          if (!r.consumed) await _consumeLocally(p);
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
          return PurchaseResult(PurchaseOutcome.failed, r.message);
      }
    } finally {
      _redeeming.remove(token);
    }
  }

  /// Sunucu tüketemediyse ürünü uygulama tarafında tüketir (hak zaten eklendi).
  Future<void> _consumeLocally(PurchaseDetails p) async {
    try {
      final addition = InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      await addition.consumePurchase(p);
    } catch (e) {
      debugPrint('Satın alma tüketilemedi (bir sonraki açılışta tekrar denenecek): $e');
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
      return const PurchaseResult(
        PurchaseOutcome.failed,
        'Google Play\'e şu an ulaşılamıyor. İnternet bağlantınızı ve Play Store\'u kontrol edip tekrar deneyin.',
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
