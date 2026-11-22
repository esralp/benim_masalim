import 'dart:async';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'backend_client.dart';
import 'device_identity.dart';

/// Google Play'deki tek masal ürünü (Play Console'da aynı kimlikle, "tek seferlik ürün" olarak
/// oluşturulmalı; fiyatı Play Console'dan değiştirilir, uygulamada sabit fiyat YOKTUR).
const String kStoryProductId = 'masal_1';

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

  /// Geçici sorun (internet, sunucu): ödeme Google'da duruyor, daha sonra tekrar denenecek.
  retryLater,

  /// Kalıcı ret (geçersiz, iptal edilmiş, başka cihaza ait...): tekrar denemek işe yaramaz.
  rejected,
}

@immutable
class RedeemResult {
  final RedeemStatus status;

  /// Google tarafında tüketildi mi; false ise uygulama kendi tarafında tüketmeli.
  final bool consumed;
  final String? message;

  const RedeemResult(this.status, {this.consumed = false, this.message});
}

/// Masal haklarının uygulamadaki tek kaynağı. Değer sunucudan gelir; menüdeki rozet, haklar ekranı ve
/// ödeme penceresi [state]'i dinler. Değer null ise "henüz bilinmiyor" (internet yok vb.) demektir;
/// bu durumda uygulama engellemez, asıl kontrolü masal yazılırken sunucu yapar.
class CreditsService {
  CreditsService._();

  static final CreditsService instance = CreditsService._();

  final ValueNotifier<CreditsState?> state = ValueNotifier<CreditsState?>(null);

  /// Google Play satın almasında hesap numarası olarak verilir (obfuscatedAccountId); sunucu satın
  /// almanın bu cihaza ait olduğunu bununla doğrular.
  String? accountTag;

  Future<CreditsState?>? _inFlight;

  /// Testlerde sunucu yerine kullanılacak sahte çağrı.
  @visibleForTesting
  Future<Map<String, dynamic>> Function(String name, Map<String, Object?> data, {bool limitedUse})? debugCall;

  @visibleForTesting
  void debugReset() {
    state.value = null;
    accountTag = null;
    debugCall = null;
    _inFlight = null;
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
  Future<CreditsState?> refresh() => _inFlight ??= _refresh().whenComplete(() => _inFlight = null);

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
  Future<RedeemResult> redeem({required String productId, required String purchaseToken}) async {
    try {
      final data = await _call('redeemPurchase', {'productId': productId, 'purchaseToken': purchaseToken}, limitedUse: true);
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
          return RedeemResult(
            RedeemStatus.rejected,
            message: BackendClient.reasonOf(e) == 'wrong-account'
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
