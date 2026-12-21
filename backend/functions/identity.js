// Cihazı tanıma: masal haklarının uygulama silinip yeniden yüklenince sıfırlanmaması için.
//
// Android: uygulama, Android'in uygulamaya özel kimliğini (Settings.Secure.ANDROID_ID, "SSAID")
// gönderir. Bu kimlik aynı cihazda, aynı imza anahtarlı uygulama için uygulama silinip yeniden
// yüklense de AYNI kalır; yalnızca cihaz fabrika ayarlarına döndürülürse değişir. Diğer uygulamalar bu
// değeri göremez (her uygulamaya farklı değer verilir).
//
// iOS: Apple'da bunun karşılığı yok. Uygulama ilk açılışta rastgele bir kimlik (128 bit, 32 onaltılık
// karakter) üretip iPhone'un Anahtar Zinciri'ne (Keychain) "yalnızca bu cihaz" olarak yazar
// (frontend/ios/Runner/AppDelegate.swift → DeviceIdentity). Anahtar Zinciri kaydı uygulama silinip yeniden yüklense de
// kalır, iCloud'a ya da başka telefona taşınmaz; cihaz sıfırlanınca silinir. Yani Android'le aynı davranır.
// İki platformun kimlikleri HMAC'e farklı önekle girer ("android:" / "ios:"), birbirine karışamaz.
//
// Kimlik HİÇBİR yere ham olarak yazılmaz: sunucudaki gizli bir anahtarla (ACCOUNT_ID_SALT) HMAC'lenip
// geri döndürülemeyen bir hesap numarasına çevrilir. Veritabanına bakan biri bu numaradan cihazın
// kimliğini çıkaramaz.
//
// Sahte kimlik gönderip tekrar tekrar hoş geldin hediyesi almaya karşı asıl koruma App Check'tir:
// masal üreten istek yalnızca Google Play'den indirilmiş, değiştirilmemiş uygulamadan ve tek
// kullanımlık bir jetonla kabul edilir (bkz. index.js, consumeAppCheckToken).

const crypto = require("node:crypto");
const { HttpsError } = require("firebase-functions/v2/https");

// Android 2.2'deki bilinen hatalı, birçok cihazda aynı olan değer.
const BOGUS_IDS = new Set(["9774d56d682e549c"]);

const DEVICE_ERROR = "Cihaz doğrulanamadı. Uygulamayı güncelleyip tekrar deneyin.";

/**
 * İsteğin geldiği platform. Alan yoksa "android" (eski Android sürümleri bu alanı göndermez).
 * Yalnızca "android" ve "ios" kabul edilir.
 */
function validatePlatform(raw) {
  if (raw === undefined || raw === null || raw === "android") return "android";
  if (raw === "ios") return "ios";
  throw new HttpsError("invalid-argument", DEVICE_ERROR);
}

/**
 * Uygulamadan gelen cihaz kimliğini doğrular ve küçük harfe çevirir. Geçersizse hata fırlatır.
 * Android: ANDROID_ID (8-16 onaltılık). iOS: uygulamanın ürettiği rastgele kimlik (tam 32 onaltılık).
 */
function validateDeviceId(raw, platform = "android") {
  if (typeof raw !== "string") {
    throw new HttpsError("invalid-argument", DEVICE_ERROR);
  }
  const id = raw.trim().toLowerCase();
  const shape = platform === "ios" ? /^[0-9a-f]{32}$/ : /^[0-9a-f]{8,16}$/;
  if (!shape.test(id) || /^0+$/.test(id) || BOGUS_IDS.has(id)) {
    throw new HttpsError("invalid-argument", DEVICE_ERROR);
  }
  return id;
}

/**
 * App Check jetonundaki Firebase uygulama kimliği (ör. "1:123:ios:abc") isteğin söylediği platformla
 * uyuşuyor mu? Android uygulamasından "ben iPhone'um" diyen (ya da tersi) istek reddedilir. Jeton yoksa
 * (App Check kapalıyken) karar verilemez, true döner.
 */
function platformMatchesApp(platform, appId) {
  if (typeof appId !== "string" || appId.length === 0) return true;
  if (appId.includes(":ios:")) return platform === "ios";
  if (appId.includes(":android:")) return platform === "android";
  return false;
}

/**
 * Cihaz kimliğinden geri döndürülemeyen hesap numarası (40 onaltılık karakter).
 * [salt] boşsa hata fırlatır: anahtarsız bir hash, kimliği tahmin etmeye açık olurdu.
 * Aynı numara Google Play satın almalarında "obfuscatedAccountId" olarak da kullanılır.
 */
function accountIdFor(deviceId, salt, platform = "android") {
  if (typeof salt !== "string" || salt.length < 16) {
    throw new Error("ACCOUNT_ID_SALT tanımlı değil ya da çok kısa (en az 16 karakter)");
  }
  if (platform !== "android" && platform !== "ios") throw new Error(`Bilinmeyen platform: ${platform}`);
  return crypto.createHmac("sha256", salt).update(`${platform}:${deviceId}`).digest("hex").slice(0, 40);
}

/**
 * App Store satın almasında hesabı tanıtan UUID ("appAccountToken"). Apple bu alanı UUID biçiminde
 * ister; hesap numarasının ilk 32 karakteri UUID biçimine dizilir. Uygulama satın alırken bunu Apple'a
 * verir, sunucu doğrularken satın almanın bu cihaza ait olduğunu bununla kontrol eder (Google Play'deki
 * obfuscatedAccountId'nin karşılığı).
 */
function appAccountTokenFor(accountId) {
  if (typeof accountId !== "string" || !/^[0-9a-f]{40}$/.test(accountId)) throw new Error("Geçersiz hesap numarası");
  const h = accountId.slice(0, 32);
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`;
}

/** Satın alma jetonunun belge kimliği (jeton uzun ve "/" içerebilir; hash'i kullanılır). */
function purchaseDocId(purchaseToken) {
  return crypto.createHash("sha256").update(purchaseToken).digest("hex");
}

/**
 * App Store satın almasının belge kimliği. Önek, Apple işlem numarasının bir Google jetonuyla aynı
 * belgeye düşmesini imkânsız kılar.
 */
function appStorePurchaseDocId(transactionId) {
  return purchaseDocId(`apple:${transactionId}`);
}

module.exports = {
  validatePlatform,
  validateDeviceId,
  platformMatchesApp,
  accountIdFor,
  appAccountTokenFor,
  purchaseDocId,
  appStorePurchaseDocId,
};
