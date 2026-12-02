// Cihazı tanıma: masal haklarının uygulama silinip yeniden yüklenince sıfırlanmaması için.
//
// Uygulama, Android'in uygulamaya özel kimliğini (Settings.Secure.ANDROID_ID, "SSAID") gönderir.
// Bu kimlik aynı cihazda, aynı imza anahtarlı uygulama için uygulama silinip yeniden yüklense de
// AYNI kalır; yalnızca cihaz fabrika ayarlarına döndürülürse değişir. Diğer uygulamalar bu değeri
// göremez (her uygulamaya farklı değer verilir).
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

/** Uygulamadan gelen cihaz kimliğini doğrular ve küçük harfe çevirir. Geçersizse hata fırlatır. */
function validateDeviceId(raw) {
  if (typeof raw !== "string") {
    throw new HttpsError("invalid-argument", "Cihaz doğrulanamadı. Uygulamayı güncelleyip tekrar deneyin.");
  }
  const id = raw.trim().toLowerCase();
  if (!/^[0-9a-f]{8,16}$/.test(id) || /^0+$/.test(id) || BOGUS_IDS.has(id)) {
    throw new HttpsError("invalid-argument", "Cihaz doğrulanamadı. Uygulamayı güncelleyip tekrar deneyin.");
  }
  return id;
}

/**
 * Cihaz kimliğinden geri döndürülemeyen hesap numarası (40 onaltılık karakter).
 * [salt] boşsa hata fırlatır: anahtarsız bir hash, kimliği tahmin etmeye açık olurdu.
 * Aynı numara Google Play satın almalarında "obfuscatedAccountId" olarak da kullanılır.
 */
function accountIdFor(deviceId, salt) {
  if (typeof salt !== "string" || salt.length < 16) {
    throw new Error("ACCOUNT_ID_SALT tanımlı değil ya da çok kısa (en az 16 karakter)");
  }
  return crypto.createHmac("sha256", salt).update(`android:${deviceId}`).digest("hex").slice(0, 40);
}

/** Satın alma jetonunun belge kimliği (jeton uzun ve "/" içerebilir; hash'i kullanılır). */
function purchaseDocId(purchaseToken) {
  return crypto.createHash("sha256").update(purchaseToken).digest("hex");
}

module.exports = { validateDeviceId, accountIdFor, purchaseDocId };
