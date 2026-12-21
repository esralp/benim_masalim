// App Store Server API: App Store satın almalarını SUNUCUDA doğrulamak ve iadeleri öğrenmek.
// Google Play tarafındaki play.js'in karşılığıdır; kurallar aynıdır.
//
// Uygulamadan gelen "satın aldım" bilgisine asla güvenilmez: uygulama yalnızca işlem numarasını
// (transactionId) gönderir, sunucu işlemi Apple'a sorar. Apple'ın cevabındaki ürün, uygulama kimliği
// (bundle id), hesap bağı (appAccountToken) ve iade durumu kontrol edilir; hak ancak bundan sonra eklenir.
// Aynı işlem numarası ikinci kez hak eklemez (ledger.js, purchases koleksiyonu).
//
// Google'dan farkı: App Store'da ürünü "tüketmek" sunucunun işi değildir. Hak eklendikten sonra uygulama
// işlemi kendi tarafında bitirir (StoreKit `finish`). Bitirilmeyen işlem her açılışta yeniden gelir; ikinci
// gelişte hak EKLENMEZ (işlem numarası kayıtlı), uygulama yalnızca işlemi bitirir.
//
// İadeler: Apple iade edince "App Store Server Notifications" ile haber verir (index.js →
// appStoreNotifications) ve 6 saatte bir bildirim geçmişi de taranır (syncAppleRefunds). İki yolda da
// bildirimin kendisine güvenilmez: işlem Apple'a yeniden sorulur, iade tarihi Apple'ın cevabında varsa
// kullanılmamış hak geri alınır.
//
// KURULUM (bir kez): App Store Connect → Kullanıcılar ve Erişim → Entegrasyonlar → Uygulama İçi Satın
// Alma anahtarı. Anahtar Kimliği ve Düzenleyen Kimliği config.js'e, .p8 dosyası Secret Manager'a
// (APPLE_IAP_PRIVATE_KEY) girer. Ayrıntı: docs/odeme-sistemi.md
//
// `getCredentials` ve `fetchImpl` dışarıdan verilebildiği için gerçek ağ olmadan test edilebilir.

const crypto = require("node:crypto");

const BUNDLE_ID = "com.albatixsoft.benimmasalim";
const PRODUCTION_API = "https://api.storekit.itunes.apple.com";
const SANDBOX_API = "https://api.storekit-sandbox.itunes.apple.com";

/** App Store API hatası. kind: "not-found" (geçersiz işlem), "auth" (kurulum eksik), "transient". */
class AppStoreApiError extends Error {
  constructor(kind, message, status) {
    super(message);
    this.kind = kind;
    this.status = status;
  }
}

/**
 * App Store Server API'nin istediği kısa ömürlü imzalı jeton (JWT, ES256).
 * https://developer.apple.com/documentation/appstoreserverapi/generating-json-web-tokens-for-api-requests
 */
function signAppStoreJwt({ keyId, issuerId, privateKey, bundleId = BUNDLE_ID, nowSec = Math.floor(Date.now() / 1000) }) {
  const b64 = (v) => Buffer.from(typeof v === "string" ? v : JSON.stringify(v)).toString("base64url");
  const header = { alg: "ES256", kid: keyId, typ: "JWT" };
  // Apple en fazla 60 dakika kabul eder; 20 dakika yeterli.
  const payload = { iss: issuerId, iat: nowSec, exp: nowSec + 20 * 60, aud: "appstoreconnect-v1", bid: bundleId };
  const input = `${b64(header)}.${b64(payload)}`;
  const signature = crypto.sign("sha256", Buffer.from(input), { key: privateKey, dsaEncoding: "ieee-p1363" });
  return `${input}.${signature.toString("base64url")}`;
}

/**
 * JWS'in içindeki veriyi okur (imza kontrolü YAPMAZ). Yalnızca iki durumda kullanılır: Apple'ın kendi
 * API'sinden TLS ile gelen cevaplar ve bir bildirimden "hangi işlem?" sorusunun cevabını çıkarmak (o
 * işlem ardından Apple'a ayrıca sorulur). Okunamazsa null.
 */
function decodeJwsPayload(jws) {
  if (typeof jws !== "string" || jws.length > 100_000) return null;
  const parts = jws.split(".");
  if (parts.length !== 3) return null;
  try {
    const data = JSON.parse(Buffer.from(parts[1], "base64url").toString("utf8"));
    return data && typeof data === "object" ? data : null;
  } catch {
    return null;
  }
}

/** .p8 dosyasının içeriği; Secret Manager'a "\n" yazısıyla girilmiş olsa da düzeltir. */
function normalizePrivateKey(raw) {
  return typeof raw === "string" ? raw.replace(/\\n/g, "\n").trim() : "";
}

function createAppStoreClient({
  bundleId = BUNDLE_ID,
  // () => ({ keyId, issuerId, privateKey }); her çağrıda okunur (gizli anahtar çalışma anında gelir).
  getCredentials,
  // Çağrı anında okunur (testlerde global fetch sonradan değiştirilebilsin).
  fetchImpl = (...args) => fetch(...args),
  timeoutMs = 15_000,
  // Sandbox: App Review, TestFlight ve test hesaplarının ücretsiz satın almaları. App Review sandbox'ta
  // satın alma dener; kapatılırsa uygulama incelemeden geçemez. Bu satın almalar `test: true` kaydedilir.
  allowSandbox = true,
  now = () => Date.now(),
} = {}) {
  let cached = null; // { jwt, untilMs, keyId }

  function bearer() {
    const creds = getCredentials ? getCredentials() : null;
    const keyId = creds?.keyId;
    const issuerId = creds?.issuerId;
    const privateKey = normalizePrivateKey(creds?.privateKey);
    if (!keyId || !issuerId || !privateKey) {
      throw new AppStoreApiError("auth", "App Store anahtarı tanımlı değil (config.js / APPLE_IAP_PRIVATE_KEY)");
    }
    const nowMs = now();
    if (cached && cached.keyId === keyId && cached.untilMs > nowMs) return cached.jwt;
    let jwt;
    try {
      jwt = signAppStoreJwt({ keyId, issuerId, privateKey, bundleId, nowSec: Math.floor(nowMs / 1000) });
    } catch (e) {
      throw new AppStoreApiError("auth", `App Store anahtarı okunamadı: ${e.message}`);
    }
    // 20 dakikalık jetonu 15 dakika kullan.
    cached = { jwt, untilMs: nowMs + 15 * 60 * 1000, keyId };
    return jwt;
  }

  async function call(method, base, path, body) {
    let res;
    try {
      const token = bearer();
      res = await fetchImpl(`${base}${path}`, {
        method,
        headers: { Authorization: `Bearer ${token}`, "content-type": "application/json" },
        body: body === undefined ? undefined : JSON.stringify(body),
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch (e) {
      if (e instanceof AppStoreApiError) throw e;
      throw new AppStoreApiError("transient", `App Store API'ye ulaşılamadı: ${e.message}`);
    }
    if (res.ok) {
      const text = await res.text();
      return text ? JSON.parse(text) : {};
    }
    const text = (await res.text().catch(() => "")).slice(0, 300);
    if (res.status === 404 || res.status === 400) {
      throw new AppStoreApiError("not-found", `İşlem bulunamadı (HTTP ${res.status}): ${text}`, res.status);
    }
    if (res.status === 401 || res.status === 403) {
      throw new AppStoreApiError("auth", `App Store API yetkisi yok (HTTP ${res.status})`, res.status);
    }
    throw new AppStoreApiError("transient", `App Store API hatası (HTTP ${res.status}): ${text}`, res.status);
  }

  const environments = () => (allowSandbox ? [["Production", PRODUCTION_API], ["Sandbox", SANDBOX_API]] : [["Production", PRODUCTION_API]]);

  return {
    /**
     * İşlemi Apple'a sorar. Önce gerçek mağazaya, orada yoksa (ve izin varsa) sandbox'a bakılır.
     * Döner: { transaction, environment }.
     */
    async getTransaction(transactionId) {
      let notFound = null;
      let unauthorized = null;
      const envs = environments();
      for (const [i, [environment, base]] of envs.entries()) {
        try {
          const data = await call("GET", base, `/inApps/v1/transactions/${encodeURIComponent(transactionId)}`);
          const transaction = decodeJwsPayload(data.signedTransactionInfo);
          if (!transaction) throw new AppStoreApiError("transient", "App Store cevabı okunamadı");
          return { transaction, environment: transaction.environment || environment };
        } catch (e) {
          if (e instanceof AppStoreApiError && e.kind === "not-found") {
            notFound = e;
            continue;
          }
          // Gerçek mağaza, henüz yayınlanmamış bir uygulama için anahtar doğru olsa da 401 döner
          // (21 Aralık 2026'da görüldü). Bu yüzden sandbox'a da bakılır; o da yetki vermezse ya da işlem
          // orada da yoksa "auth" kalır: doğrulanamadı, ödeme kaybolmaz, uygulama sonra tekrar dener.
          if (e instanceof AppStoreApiError && e.kind === "auth" && i < envs.length - 1) {
            unauthorized = e;
            continue;
          }
          throw e;
        }
      }
      throw unauthorized || notFound || new AppStoreApiError("not-found", "İşlem bulunamadı");
    },

    /**
     * Son [sinceMs]'den bu yana gönderilen İADE bildirimleri (her iki ortam). Bildirim adresine
     * ulaşamayan bildirimler de burada görünür.
     * Döner: { signedPayloads: imzalı bildirimler, unauthorized: yetki vermeyen ortamlar }. Bir ortam
     * 401/403 dönerse (gerçek mağaza, uygulama yayınlanana kadar böyle) diğeri yine taranır; hiçbiri
     * yetki vermezse "auth" hatası fırlatılır.
     */
    async listRefundNotifications(sinceMs) {
      const all = [];
      const unauthorized = [];
      const endDate = now();
      const envs = environments();
      for (const [environment, base] of envs) {
        let paginationToken;
        try {
          for (let page = 0; page < 50; page++) {
            const query = paginationToken ? `?paginationToken=${encodeURIComponent(paginationToken)}` : "";
            const data = await call("POST", base, `/inApps/v1/notifications/history${query}`, {
              startDate: sinceMs,
              endDate,
              notificationType: "REFUND",
            });
            for (const item of data.notificationHistory || []) {
              if (typeof item?.signedPayload === "string") all.push(item.signedPayload);
            }
            if (!data.hasMore || !data.paginationToken) break;
            paginationToken = data.paginationToken;
          }
        } catch (e) {
          if (!(e instanceof AppStoreApiError && e.kind === "auth")) throw e;
          unauthorized.push(environment);
          if (unauthorized.length === envs.length) throw e;
        }
      }
      return { signedPayloads: all, unauthorized };
    },
  };
}

/**
 * Apple'ın döndürdüğü işlemi değerlendirir (saf fonksiyon). play.js → evaluatePurchase'ın karşılığı.
 * - "ok": ödeme tamamlandı; quantity adet ürün
 * - "canceled": işlem iade edildi/iptal edildi (revocationDate var)
 * - "wrong-account": satın alma başka bir cihaz hesabına ait
 * - "invalid": başka uygulamanın, başka ürünün ya da beklenmeyen türde bir işlem
 */
function evaluateTransaction(tx, { accountToken, productId, transactionId, environment, bundleId = BUNDLE_ID }) {
  if (!tx || typeof tx !== "object") return { status: "invalid" };
  if (tx.bundleId !== bundleId) return { status: "invalid" };
  if (String(tx.transactionId) !== String(transactionId)) return { status: "invalid" };
  // Kaç hak verileceğini ürün kimliği belirler: ucuz paketin işlemiyle büyük paket istenemesin.
  if (tx.productId !== productId) return { status: "invalid" };
  if (tx.type !== undefined && tx.type !== "Consumable") return { status: "invalid" };
  // Uygulamamızdan yapılan her satın almada hesap bağı Apple'a verilir. Yoksa (ör. App Store'da
  // kullanılan promosyon kodu) işlem numarasının bir kez kullanılabilmesi yeterli korumadır.
  const owner = typeof tx.appAccountToken === "string" ? tx.appAccountToken.toLowerCase() : "";
  if (owner && owner !== String(accountToken).toLowerCase()) return { status: "wrong-account" };
  if (tx.revocationDate) return { status: "canceled" };
  const q = Number(tx.quantity ?? 1);
  const quantity = Number.isInteger(q) && q >= 1 && q <= 10 ? q : 1;
  return {
    status: "ok",
    quantity,
    // App Store'da sunucu tüketmez; uygulama işlemi bitirir.
    consumed: false,
    test: (tx.environment || environment) !== "Production",
    // Apple'da Google'daki gibi sipariş numarası yok; destek için işlem numarası saklanır.
    orderId: String(tx.transactionId),
    purchaseTimeMs: Number(tx.purchaseDate) || null,
  };
}

/**
 * Bir App Store bildiriminden iade edilen işlemin numarasını çıkarır (imzaya bakmaz; numara yalnızca
 * Apple'a yeniden sormak için kullanılır). İade bildirimi değilse ya da başka uygulamanınsa null.
 */
function refundedTransactionIdFrom(signedPayload, bundleId = BUNDLE_ID) {
  const notification = decodeJwsPayload(signedPayload);
  if (!notification || notification.notificationType !== "REFUND") return null;
  const data = notification.data;
  if (!data || data.bundleId !== bundleId) return null;
  const tx = decodeJwsPayload(data.signedTransactionInfo);
  const id = tx?.transactionId;
  return typeof id === "string" && /^[0-9]{1,20}$/.test(id) ? id : null;
}

module.exports = {
  BUNDLE_ID,
  PRODUCTION_API,
  SANDBOX_API,
  AppStoreApiError,
  signAppStoreJwt,
  decodeJwsPayload,
  createAppStoreClient,
  evaluateTransaction,
  refundedTransactionIdFrom,
};
