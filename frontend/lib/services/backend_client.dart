import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'device_identity.dart';

/// Backend'e (Firebase Cloud Functions) cihaz kimliğiyle birlikte yapılan çağrılar.
///
/// Masal hakları cihaza bağlıdır (bkz. [DeviceIdentity]); bu yüzden hak düşen ya da hak ekleyen her
/// çağrıya cihaz kimliği eklenir. Asıl karar her zaman sunucudadır: uygulama yalnızca gösterir.
class BackendClient {
  BackendClient._();

  static FirebaseFunctions get _functions => FirebaseFunctions.instanceFor(region: 'europe-west1');

  /// Firebase bu cihazda başlatılabildi mi (ör. yapılandırılmamış platformda false).
  static bool get isAvailable => Firebase.apps.isNotEmpty;

  /// Backend yalnızca kimliği olan kullanıcılara cevap verir. E-posta/şifre istememek için "anonim
  /// giriş": Firebase cihaza görünmez, rastgele bir kullanıcı numarası verir.
  static Future<void> ensureSignedIn() async {
    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) return;
    await auth.signInAnonymously();
  }

  /// Hata ayrıntısındaki sebep (backend `HttpsError` details.reason).
  static String? reasonOf(FirebaseFunctionsException e) {
    final details = e.details;
    if (details is Map) {
      final reason = details['reason'];
      if (reason is String) return reason;
    }
    return null;
  }

  /// Fonksiyonu cihaz kimliğiyle çağırır.
  ///
  /// [limitedUseAppCheckToken]: hak düşen/ekleyen çağrılarda tek kullanımlık App Check jetonu
  /// (backend'de `consumeAppCheckToken`). Oturum başka bir cihaza bağlı görünürse (ör. telefon
  /// verileri başka bir telefona taşınmış) bir kez yeni bir oturumla tekrar denenir.
  static Future<Map<String, dynamic>> callWithDevice(
    String name,
    Map<String, Object?> data, {
    Duration timeout = const Duration(seconds: 30),
    bool limitedUseAppCheckToken = false,
  }) async {
    final deviceId = await DeviceIdentity.deviceId();
    final platform = DeviceIdentity.platform;
    for (var attempt = 0;; attempt++) {
      await ensureSignedIn();
      try {
        final result = await _functions
            .httpsCallable(
              name,
              options: HttpsCallableOptions(timeout: timeout, limitedUseAppCheckToken: limitedUseAppCheckToken),
            )
            .call<Object?>({...data, 'deviceId': deviceId, 'platform': ?platform});
        final raw = result.data;
        return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
      } on FirebaseFunctionsException catch (e) {
        if (attempt == 0 && reasonOf(e) == 'device-mismatch') {
          await FirebaseAuth.instance.signOut();
          continue;
        }
        rethrow;
      }
    }
  }
}
