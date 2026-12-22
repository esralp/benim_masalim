/**
 * App Check zorunluluğu.
 *
 * VARSAYILAN: AÇIK (güvenli). İstekler yalnızca gerçek uygulamamızdan geliyorsa kabul edilir.
 *
 * Geliştirme sırasında, uygulama henüz yayında değilken ve telefonlara debug jetonu
 * tanıtmakla uğraşmamak için `functions/.env` dosyasına şu satırı yazarak kapatılabilir:
 *
 *     APP_CHECK_ENFORCEMENT=off
 *
 * `.env` git'e girmez; yani kapatma yalnızca bu bilgisayardan yapılan deploy'u etkiler ve
 * başka biri (ya da yayın sürümü) deploy ederse koruma kendiliğinden açık olur.
 * Yalnızca tam olarak "off" kapatır; "false", "0", boş ya da yanlış yazılmış her değer
 * korumayı AÇIK bırakır (hata durumunda güvenli taraf).
 *
 * Kapalıyken de kimlik doğrulama (anonim oturum), masal hakları, günlük frenler ve Anthropic
 * harcama limiti geçerlidir. Satın alma doğrulaması (Google Play, App Store) her zaman sunucuda yapılır.
 */
function appCheckEnforced(env = process.env) {
  return env.APP_CHECK_ENFORCEMENT !== "off";
}

/**
 * Ortam değişkeninden POZİTİF TAM SAYI okur; yoksa, sayı değilse, 0/negatifse ya da
 * ondalıklıysa [fallback] döner (hatalı bir değer sınırı kazara kaldırmasın).
 */
function positiveIntFromEnv(name, fallback, env = process.env) {
  const raw = env[name];
  if (typeof raw !== "string" || !/^[1-9][0-9]*$/.test(raw.trim())) return fallback;
  const n = Number(raw.trim());
  return Number.isSafeInteger(n) ? n : fallback;
}

/**
 * Bir cihazın günde en fazla kaç masal üretebileceği (hakkı olsa bile). Varsayılan 20.
 *
 * Bu bir KÖTÜYE KULLANIM FRENİDİR, masal hakkı değildir: haklar (3 hoş geldin hediyesi, aylık 1
 * ücretsiz masal, satın alınanlar) credits.js'te. Bir aile için günde 20 masal bol bol yeter; sınırın düşük
 * olması, iade ve hesap kötüye kullanımında günlük zararı da sınırlar (2026-12-19'da 30'dan 20'ye indirildi). Geliştirme sırasında `functions/.env` dosyasında değiştirilebilir:
 *
 *     DAILY_STORY_LIMIT_PER_USER=1000
 *
 * Ücretsiz masallar için günlük genel sınır (GLOBAL_DAILY_FREE_STORY_LIMIT, 100) bundan bağımsızdır
 * ve her zaman geçerlidir: harcamanın acil freni odur.
 */
function dailyStoryLimitPerUser(env = process.env) {
  return positiveIntFromEnv("DAILY_STORY_LIMIT_PER_USER", 20, env);
}

/**
 * Masal resimleri. AÇIK (8 Aralık 2026). `false` yapılırsa masallar yalnızca metin olarak yazılır.
 *
 * Karar yalnızca sunucudadır; uygulama güncellemesi gerekmez, `firebase deploy --only functions`
 * yeterlidir. Bilerek `.env` ile ayarlanmaz (yayından önce `.env` silinir). Her masalın resmi fal.ai
 * bakiyesinden para harcar; bakiye biterse masal metni yine gelir, hak iade edilir.
 */
const IMAGES_ENABLED = true;

/**
 * Resimleri çizen model (images.js → MODELS). Öncelik sırası: "flux3-klein" (şu anki, en ucuz),
 * "flux31-fast", "kontext-pro". Değiştirmek için bu satır ve `firebase deploy --only functions`.
 */
const IMAGE_MODEL = "flux3-klein";

/**
 * App Store satın alma doğrulaması (apple.js) için anahtar bilgileri. GİZLİ DEĞİLDİR (anahtarın kendisi
 * değil, adı); anahtar dosyası (.p8) Secret Manager'da APPLE_IAP_PRIVATE_KEY olarak durur.
 *
 * Nereden: App Store Connect → Kullanıcılar ve Erişim → Entegrasyonlar → Uygulama İçi Satın Alma.
 * - APPLE_IAP_KEY_ID: anahtarın "Anahtar Kimliği" (10 karakter, ör. "2X9R4HXF34")
 * - APPLE_IAP_ISSUER_ID: sayfanın üstündeki "Düzenleyen Kimliği" (UUID)
 *
 * Boşken App Store satın almaları "şu an doğrulanamadı" cevabı alır; ödeme kaybolmaz, uygulama
 * daha sonra tekrar dener (Google Play'de servis hesabı izni eksikken olanla aynı).
 */
const APPLE_IAP_KEY_ID = "PY3W522QVU";
const APPLE_IAP_ISSUER_ID = "4da6d416-d2d7-46e1-bb93-f3331b828ae9";

module.exports = {
  IMAGES_ENABLED,
  IMAGE_MODEL,
  APPLE_IAP_KEY_ID,
  APPLE_IAP_ISSUER_ID,
  appCheckEnforced,
  positiveIntFromEnv,
  dailyStoryLimitPerUser,
};
