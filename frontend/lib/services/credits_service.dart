import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend_client.dart';
import 'device_identity.dart';

/// Tek masallık ürün. Google Play'de "tek seferlik ürün", App Store'da "tüketilebilir" (Consumable)
/// olarak aynı kimlikle oluşturulmalı; fiyat mağazadan değiştirilir, uygulamada sabit fiyat YOKTUR.
const String kStoryProductId = 'masal_1';

/// Satın alınabilen bir masal paketi: mağazadaki ürün kimliği (Play ve App Store'da aynı) ve verdiği masal hakkı.
@immutable
class StoryPack {
  final String id;
  final int stories;

  const StoryPack(this.id, this.stories);
}

/// Satın alma ekranındaki paketler, ekranda görünme sırasıyla. Kimlikler ve sayılar sunucudaki
/// `PRODUCTS` (backend/functions/credits.js) ile aynı olmalı; fiyatlar yalnızca Play Console'da ve App Store
/// Connect'tedir. Mağazada bulunmayan ya da etkin olmayan paket ekranda gösterilmez.
const List<StoryPack> kStoryPacks = [
  StoryPack(kStoryProductId, 1),
  StoryPack('masal_5', 5),
  StoryPack('masal_10', 10),
  StoryPack('masal_30', 30),
];

/// [productId] bir masal paketinin kimliği mi?
bool isStoryPackId(String productId) => kStoryPacks.any((p) => p.id == productId);

/// Paketin verdiği masal sayısı; tanınmayan kimlik için null.
int? storiesInPack(String productId) {
  for (final pack in kStoryPacks) {
    if (pack.id == productId) return pack.stories;
  }
  return null;
}

/// Cihazın masal hakları (sunucunun `credits` cevabı).
@immutable
class CreditsState {
  /// Şu an yazılabilecek masal sayısı (aylık + hoş geldin + satın alınan).
  final int total;
  final int welcomeLeft;
  final int welcomeTotal;
  final int paidCredits;

  /// Bu ayın ücretsiz masalı kullanılabilir mi.
  final bool monthlyAvailable;

  /// Bir sonraki aylık ücretsiz masalın açılacağı an (bu ayınki hazırsa, bundan sonrakinin).
  final DateTime? nextMonthlyAt;

  const CreditsState({
    required this.total,
    required this.welcomeLeft,
    this.welcomeTotal = 3,
    required this.paidCredits,
    required this.monthlyAvailable,
    this.nextMonthlyAt,
  });

  bool get hasCredits => total > 0;

  static int _int(Object? v) => v is num && v.isFinite ? v.toInt().clamp(0, 1 << 20) : 0;

  /// Sunucu cevabından; bozuk alanlar güvenli tarafta (0 / yok) yorumlanır.
  factory CreditsState.fromMap(Map<dynamic, dynamic> m) {
    final next = m['nextMonthlyAt'];
    return CreditsState(
      total: _int(m['total']),
      welcomeLeft: _int(m['welcomeLeft']),
      welcomeTotal: m['welcomeTotal'] is num ? _int(m['welcomeTotal']) : 3,
      paidCredits: _int(m['paidCredits']),
      monthlyAvailable: m['monthlyAvailable'] == true,
      nextMonthlyAt: next is String ? DateTime.tryParse(next)?.toLocal() : null,
    );
  }

  /// Telefonda saklamak için; [CreditsState.fromMap] ile aynen geri okunur.
  Map<String, Object?> toMap() => {
        'total': total,
        'welcomeLeft': welcomeLeft,
        'welcomeTotal': welcomeTotal,
        'paidCredits': paidCredits,
        'monthlyAvailable': monthlyAvailable,
        if (nextMonthlyAt != null) 'nextMonthlyAt': nextMonthlyAt!.toUtc().toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      other is CreditsState &&
      other.total == total &&
      other.welcomeLeft == welcomeLeft &&
      other.welcomeTotal == welcomeTotal &&
      other.paidCredits == paidCredits &&
      other.monthlyAvailable == monthlyAvailable &&
      other.nextMonthlyAt == nextMonthlyAt;

  @override
  int get hashCode => Object.hash(total, welcomeLeft, welcomeTotal, paidCredits, monthlyAvailable, nextMonthlyAt);
}

/// Satın almanın sunucudaki sonucu.
enum RedeemStatus {
  /// Hak eklendi (ya da bu satın alma daha önce eklenmişti).
  credited,

  /// Ödeme henüz tamamlanmadı (ör. nakit ödeme); tamamlanınca eklenecek.
  pending,

  /// Geçici sorun (internet, sunucu): ödeme mağazada duruyor, daha sonra tekrar denenecek.
  retryLater,

  /// Kalıcı ret (geçersiz, iptal edilmiş, başka cihaza ait...): tekrar denemek işe yaramaz.
  rejected,
}

@immutable
class RedeemResult {
  final RedeemStatus status;

  /// Mağaza tarafında tüketildi mi; false ise uygulama kendi tarafında tüketmeli (App Store'da her zaman
  /// false: işlemi uygulama bitirir).
  final bool consumed;
  final String? message;

  /// Retlerde sunucunun söylediği sebep (ör. "wrong-account", "canceled").
  final String? reason;

  const RedeemResult(this.status, {this.consumed = false, this.message, this.reason});
}

/// Masal haklarının uygulamadaki tek kaynağı. Değer sunucudan gelir; menüdeki rozet, haklar ekranı ve
/// ödeme penceresi [state]'i dinler. Değer null ise "henüz bilinmiyor" (internet yok vb.) demektir;
/// bu durumda uygulama engellemez, asıl kontrolü masal yazılırken sunucu yapar.
///
/// Son bilinen değer telefonda da saklanır ([loadCached]): rozet açılışta sunucuyu beklemeden görünür,
/// sunucunun cevabı gelince güncellenir. Kayıtlı değer YALNIZCA GÖSTERİM içindir; masal yazdırma ve
/// satın alma kararları ([refresh] sonucu, masal üretimi) her zaman sunucunun güncel cevabına bakar.
class CreditsService {
  CreditsService._();

  static final CreditsService instance = CreditsService._();

  static const String _cacheKey = 'credits_cache_v1';

  final ValueNotifier<CreditsState?> state = ValueNotifier<CreditsState?>(null);

  /// Sunucuya haklar sorulurken true. Henüz hiçbir değer yokken (ilk açılış) rozet bu sırada
  /// "yükleniyor" görünümünde bekler.
  final ValueNotifier<bool> loading = ValueNotifier<bool>(false);

  /// Satın almada mağazaya verilen hesap bağı: Google Play'de hesap numarası (obfuscatedAccountId),
  /// App Store'da UUID (appAccountToken). Sunucu satın almanın bu cihaza ait olduğunu bununla doğrular.
  String? accountTag;

  Future<CreditsState?>? _inFlight;
  bool _savesToCache = false;

  /// Testlerde sunucu yerine kullanılacak sahte çağrı.
  @visibleForTesting
  Future<Map<String, dynamic>> Function(String name, Map<String, Object?> data, {bool limitedUse})? debugCall;

  @visibleForTesting
  void debugReset() {
    state.removeListener(_saveToCache);
    _savesToCache = false;
    state.value = null;
    loading.value = false;
    accountTag = null;
    debugCall = null;
    _inFlight = null;
  }

  /// Telefonda kayıtlı son hakları yükler (uygulama açılırken bir kez) ve bundan sonra gelen her
  /// yeni değerin kaydedilmesini başlatır. Sunucudan daha yeni bir değer gelmişse ona dokunmaz.
  Future<void> loadCached() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
      if (raw != null && state.value == null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) state.value = CreditsState.fromMap(decoded);
      }
    } catch (e) {
      debugPrint('Kayıtlı masal hakları okunamadı (önemli değil): $e');
    }
    if (!_savesToCache) {
      _savesToCache = true;
      state.addListener(_saveToCache);
    }
  }

  void _saveToCache() {
    final value = state.value;
    if (value == null) return;
    final json = jsonEncode(value.toMap());
    unawaited(SharedPreferences.getInstance().then((prefs) => prefs.setString(_cacheKey, json)).catchError((Object e) {
      debugPrint('Masal hakları kaydedilemedi (önemli değil): $e');
      return false;
    }));
  }

  Future<Map<String, dynamic>> _call(String name, Map<String, Object?> data, {bool limitedUse = false}) {
    final fake = debugCall;
    if (fake != null) return fake(name, data, limitedUse: limitedUse);
    return BackendClient.callWithDevice(name, data, limitedUseAppCheckToken: limitedUse);
  }

  /// Sunucu cevabındaki `credits` alanıyla durumu günceller (masal üretimi ve satın alma cevapları).
  void apply(Object? credits) {
    if (credits is Map) state.value = CreditsState.fromMap(credits);
  }

  /// Hakları sunucudan yeniden okur. Sorun olursa null döner ve mevcut değer korunur. Aynı anda
  /// gelen çağrılar tek isteğe birleştirilir.
  Future<CreditsState?> refresh() {
    final running = _inFlight;
    if (running != null) return running;
    late final Future<CreditsState?> request;
    request = _refresh().whenComplete(() {
      if (identical(_inFlight, request)) _inFlight = null;
      loading.value = false;
    });
    _inFlight = request;
    // "Yükleniyor" bildirimi hemen değil, sıradaki fırsatta: refresh bir ekranın initState'inden
    // (ekran çizilirken) çağrılabilir; o an rozeti yeniden çizdirmek Flutter'da hatadır.
    scheduleMicrotask(() {
      if (identical(_inFlight, request)) loading.value = true;
    });
    return request;
  }

  Future<CreditsState?> _refresh() async {
    if (debugCall == null && !BackendClient.isAvailable) return null;
    try {
      final data = await _call('getCredits', const {});
      final tag = data['accountTag'];
      if (tag is String && tag.isNotEmpty) accountTag = tag;
      apply(data['credits']);
      return state.value;
    } on DeviceIdentityUnavailable {
      return null;
    } catch (e) {
      debugPrint('Masal hakları okunamadı (önemli değil): $e');
      return null;
    }
  }

  /// Google Play satın almasını sunucuya doğrulatır ve hak olarak ekletir.
  Future<RedeemResult> redeem({required String productId, required String purchaseToken}) =>
      _redeem('redeemPurchase', {'productId': productId, 'purchaseToken': purchaseToken});

  /// App Store satın almasını sunucuya doğrulatır ve hak olarak ekletir. Uygulama yalnızca işlem
  /// numarasını gönderir; sunucu işlemi Apple'a sorar.
  Future<RedeemResult> redeemAppStore({required String productId, required String transactionId}) =>
      _redeem('redeemAppStorePurchase', {'productId': productId, 'transactionId': transactionId});

  Future<RedeemResult> _redeem(String function, Map<String, Object?> args) async {
    try {
      final data = await _call(function, args, limitedUse: true);
      apply(data['credits']);
      switch (data['status']) {
        case 'credited':
        case 'already':
          return RedeemResult(RedeemStatus.credited, consumed: data['consumed'] == true);
        case 'pending':
          return const RedeemResult(RedeemStatus.pending);
        default:
          return const RedeemResult(RedeemStatus.retryLater);
      }
    } on FirebaseFunctionsException catch (e) {
      switch (e.code) {
        case 'not-found':
        case 'failed-precondition':
        case 'permission-denied':
        case 'invalid-argument':
          final reason = BackendClient.reasonOf(e);
          return RedeemResult(
            RedeemStatus.rejected,
            reason: reason,
            message: reason == 'wrong-account'
                ? 'Bu satın alma başka bir cihazda yapılmış. O cihazda uygulamayı açınca tamamlanır.'
                : 'Bu satın alma doğrulanamadı. Ödeme tamamlanmadıysa ücret alınmaz; sorun sürerse bize yazın.',
          );
        default:
          return const RedeemResult(RedeemStatus.retryLater);
      }
    } on DeviceIdentityUnavailable {
      return const RedeemResult(RedeemStatus.rejected, message: 'Bu cihaz doğrulanamadı.');
    } on SocketException {
      return const RedeemResult(RedeemStatus.retryLater);
    } catch (e) {
      debugPrint('Satın alma doğrulanamadı: $e');
      return const RedeemResult(RedeemStatus.retryLater);
    }
  }
}
