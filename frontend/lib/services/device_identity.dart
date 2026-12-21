import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Cihaz kimliği alınamadığında (desteklenmeyen platform, eski cihaz...) fırlatılır.
class DeviceIdentityUnavailable implements Exception {
  const DeviceIdentityUnavailable();

  @override
  String toString() => 'Cihaz kimliği alınamadı';
}

/// Masal haklarını cihaza bağlamak için cihaz kimliği.
///
/// - Android: Android'in uygulamaya özel kimliği (ANDROID_ID / SSAID; bkz. MainActivity.kt).
/// - iOS: ilk açılışta üretilip Anahtar Zinciri'ne "yalnızca bu cihaz" olarak yazılan rastgele kimlik
///   (bkz. ios/Runner/AppDelegate.swift → DeviceIdentity).
///
/// Neden: hoş geldin hediyesi (3 ücretsiz masal) cihaz başına bir kez verilir. Anonim oturum
/// uygulama silinince kaybolur; bu kimlik ise aynı cihazda uygulama yeniden yüklense de değişmez.
///
/// Gizlilik: değer ham olarak hiçbir yere yazılmaz; sunucu onu gizli bir anahtarla geri
/// döndürülemez bir hesap numarasına çevirir. Reklam kimliği değildir, başka uygulamalar aynı
/// değeri göremez, izin gerektirmez (bkz. backend identity.js).
class DeviceIdentity {
  DeviceIdentity._();

  static const _channel = MethodChannel('senin_masalin/device');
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
  static final _validIos = RegExp(r'^[0-9a-f]{32}$');

  /// Sunucuya gönderilen platform adı: iOS'ta "ios", diğerlerinde null (Android; alan gönderilmez,
  /// eski sürümlerle aynı istek).
  static String? get platform => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : null;

  /// Bu platformun cihaz kimliği. Alınamazsa [DeviceIdentityUnavailable] fırlatır.
  static Future<String> deviceId() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) return iosId();
    return androidId();
  }

  /// iPhone'un cihaz kimliği (32 küçük onaltılık karakter). Alınamazsa [DeviceIdentityUnavailable].
  static Future<String> iosId() async {
    final override = debugOverride;
    if (override != null) return override;
    final cached = _cached;
    if (cached != null) return cached;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) throw const DeviceIdentityUnavailable();
    try {
      final id = (await _channel.invokeMethod<String>('iosDeviceId'))?.trim();
      if (id == null || !_validIos.hasMatch(id)) throw const DeviceIdentityUnavailable();
      return _cached = id;
    } on PlatformException {
      throw const DeviceIdentityUnavailable();
    } on MissingPluginException {
      throw const DeviceIdentityUnavailable();
    }
  }

  /// Android cihaz kimliği. Alınamazsa [DeviceIdentityUnavailable] fırlatır.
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
