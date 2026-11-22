import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Cihaz kimliği alınamadığında (desteklenmeyen platform, eski cihaz...) fırlatılır.
class DeviceIdentityUnavailable implements Exception {
  const DeviceIdentityUnavailable();

  @override
  String toString() => 'Cihaz kimliği alınamadı';
}

/// Masal haklarını cihaza bağlamak için Android'in uygulamaya özel kimliği (ANDROID_ID / SSAID).
///
/// Neden: hoş geldin hediyesi (3 ücretsiz masal) cihaz başına bir kez verilir. Anonim oturum
/// uygulama silinince kaybolur; bu kimlik ise aynı cihazda uygulama yeniden yüklense de değişmez.
///
/// Gizlilik: değer telefonda SAKLANMAZ ve ham olarak hiçbir yere yazılmaz; sunucu onu gizli bir
/// anahtarla geri döndürülemez bir hesap numarasına çevirir. Reklam kimliği değildir, başka
/// uygulamalar aynı değeri göremez, izin gerektirmez (bkz. MainActivity.kt, backend identity.js).
class DeviceIdentity {
  DeviceIdentity._();

  static const _channel = MethodChannel('benim_masalim/device');
  static String? _cached;

  /// Testlerde gerçek platform kanalı yerine kullanılacak değer.
  @visibleForTesting
  static String? debugOverride;

  @visibleForTesting
  static void debugReset() {
    _cached = null;
    debugOverride = null;
  }

  static final _valid = RegExp(r'^[0-9a-fA-F]{8,16}$');

  /// Cihaz kimliği. Alınamazsa [DeviceIdentityUnavailable] fırlatır.
  static Future<String> androidId() async {
    final override = debugOverride;
    if (override != null) return override;
    final cached = _cached;
    if (cached != null) return cached;
    if (defaultTargetPlatform != TargetPlatform.android) throw const DeviceIdentityUnavailable();
    try {
      final id = (await _channel.invokeMethod<String>('androidId'))?.trim();
      if (id == null || !_valid.hasMatch(id)) throw const DeviceIdentityUnavailable();
      return _cached = id;
    } on PlatformException {
      throw const DeviceIdentityUnavailable();
    } on MissingPluginException {
      throw const DeviceIdentityUnavailable();
    }
  }
}
