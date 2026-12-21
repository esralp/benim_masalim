import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SeninMasalinDeviceIdentity") {
      DeviceIdentity.register(with: registrar)
    }
  }
}

/// Masal haklarını bu iPhone'a bağlamak için cihaz kimliği (Android'deki ANDROID_ID'nin karşılığı;
/// bkz. android/.../MainActivity.kt ve backend/functions/identity.js).
///
/// Apple uygulamalara silinip yüklendiğinde de aynı kalan bir kimlik vermez. Bu yüzden ilk açılışta
/// rastgele bir kimlik (128 bit) üretilir ve Anahtar Zinciri'ne (Keychain) yazılır:
/// - Uygulama silinip yeniden yüklense de Anahtar Zinciri kaydı kalır: hediye masallar yenilenmez,
///   satın alınmış haklar korunur.
/// - "Yalnızca bu cihaz" (ThisDeviceOnly) olarak yazılır: iCloud Anahtar Zinciri'ne ve başka telefona
///   taşınmaz. iPhone sıfırlanınca silinir (Android'de fabrika ayarlarına dönmekle aynı).
/// Kimlik reklam kimliği değildir, izin gerektirmez, başka uygulamalar göremez. Sunucu onu gizli bir
/// anahtarla geri döndürülemez bir hesap numarasına çevirir; ham hâli hiçbir yere yazılmaz.
enum DeviceIdentity {
  private static let service = "com.albatixsoft.benimmasalim.device"
  private static let account = "device-id-v1"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "senin_masalin/device", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "iosDeviceId":
        if let id = deviceId() {
          result(id)
        } else {
          result(FlutterError(code: "UNAVAILABLE", message: "Cihaz kimliği alınamadı", details: nil))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Kayıtlı kimlik; yoksa üretilip kaydedilir. Anahtar Zinciri okunamıyorsa (ör. telefon açılıştan beri
  /// hiç kilidi açılmadıysa) nil döner ve YENİ kimlik ÜRETİLMEZ: mevcut kimliğin üzerine yazılıp haklar
  /// kaybolmasın.
  static func deviceId() -> String? {
    switch read() {
    case .found(let id):
      return id
    case .unavailable:
      return nil
    case .missing:
      guard let id = randomId() else { return nil }
      let status = add(id)
      if status == errSecSuccess { return id }
      // Aynı anda iki çağrı: önce yazanın kimliği geçerli.
      if status == errSecDuplicateItem, case .found(let existing) = read() { return existing }
      return nil
    }
  }

  private enum ReadResult {
    case found(String)
    case missing
    case unavailable
  }

  private static func baseQuery() -> [String: Any] {
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
  }

  private static func read() -> ReadResult {
    var query = baseQuery()
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return .missing }
    guard status == errSecSuccess, let data = item as? Data, let id = String(data: data, encoding: .utf8),
      isValid(id)
    else { return .unavailable }
    return .found(id)
  }

  private static func add(_ id: String) -> OSStatus {
    var query = baseQuery()
    query[kSecValueData as String] = Data(id.utf8)
    query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(query as CFDictionary, nil)
  }

  private static func randomId() -> String? {
    var bytes = [UInt8](repeating: 0, count: 16)
    guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { return nil }
    return bytes.map { String(format: "%02x", $0) }.joined()
  }

  private static func isValid(_ id: String) -> Bool {
    return id.count == 32 && id.allSatisfy { $0.isHexDigit }
  }
}
