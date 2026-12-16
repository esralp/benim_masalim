// Google Play Developer API: satın almaları SUNUCUDA doğrulamak, tüketmek ve iadeleri öğrenmek.
//
// Uygulamadan gelen "satın aldım" bilgisine asla güvenilmez: jeton Google'a sorulur. Ödeme gerçekten
// tamamlanmışsa (purchaseState = 0) hak eklenir, ardından ürün Google tarafında "tüketilir" (aynı ürün
// tekrar satın alınabilsin ve ödeme 3 gün içinde onaylanmadığı için iade edilmesin).
//
// KURULUM (bir kez): Cloud projesinde "Google Play Android Developer API" açık olmalı ve fonksiyonun
// servis hesabı (varsayılan: PROJE_NUMARASI-compute@developer.gserviceaccount.com) Play Console'da
// "Kullanıcılar ve izinler" bölümünden uygulamaya davet edilmeli (finansal verileri görüntüleme +
// siparişleri yönetme izinleri). Ayrıntı: docs/odeme-sistemi.md
//
// `getAccessToken` ve `fetchImpl` dışarıdan verilebildiği için gerçek ağ olmadan test edilebilir.

const PACKAGE_NAME = "com.albatixsoft.benimmasalim";
const API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";
const SCOPE = "https://www.googleapis.com/auth/androidpublisher";

/** Play API hatası. kind: "not-found" (geçersiz jeton), "auth" (kurulum eksik), "transient". */
class PlayApiError extends Error {
  constructor(kind, message, status) {
    super(message);
    this.kind = kind;
    this.status = status;
  }
}

/** Fonksiyonun servis hesabıyla (Application Default Credentials) erişim jetonu alır. */
function defaultAccessTokenProvider() {
  let clientPromise;
  return async () => {
    if (!clientPromise) {
      const { GoogleAuth } = require("google-auth-library");
      clientPromise = new GoogleAuth({ scopes: [SCOPE] }).getClient();
    }
    const client = await clientPromise;
    const { token } = await client.getAccessToken();
    if (!token) throw new PlayApiError("auth", "Play API erişim jetonu alınamadı");
    return token;
  };
}

function createPlayClient({
  packageName = PACKAGE_NAME,
  getAccessToken = defaultAccessTokenProvider(),
  fetchImpl = fetch,
  timeoutMs = 15_000,
} = {}) {
  async function call(method, url) {
    let res;
    try {
      const token = await getAccessToken();
      res = await fetchImpl(url, {
        method,
        headers: { Authorization: `Bearer ${token}`, "content-type": "application/json" },
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch (e) {
      if (e instanceof PlayApiError) throw e;
      throw new PlayApiError("transient", `Play API'ye ulaşılamadı: ${e.message}`);
    }
    if (res.ok) {
      const text = await res.text();
      return text ? JSON.parse(text) : {};
    }
    const body = (await res.text().catch(() => "")).slice(0, 300);
    if (res.status === 404 || res.status === 410 || res.status === 400) {
      throw new PlayApiError("not-found", `Satın alma bulunamadı (HTTP ${res.status})`, res.status);
    }
    if (res.status === 401 || res.status === 403) {
      throw new PlayApiError("auth", `Play API yetkisi yok (HTTP ${res.status}): ${body}`, res.status);
    }
    throw new PlayApiError("transient", `Play API hatası (HTTP ${res.status}): ${body}`, res.status);
  }

  const productUrl = (productId, purchaseToken) =>
    `${API}/${encodeURIComponent(packageName)}/purchases/products/${encodeURIComponent(productId)}` +
    `/tokens/${encodeURIComponent(purchaseToken)}`;

  return {
    /** purchases.products.get: satın almanın durumu. */
    getProductPurchase: (productId, purchaseToken) => call("GET", productUrl(productId, purchaseToken)),

    /** purchases.products.consume: ürünü tüketir (onaylamayı da kapsar). */
    consumeProductPurchase: (productId, purchaseToken) => call("POST", `${productUrl(productId, purchaseToken)}:consume`),

    /** purchases.voidedpurchases.list: son [sinceMs] içinde iade edilen/iptal edilen uygulama içi ürünler. */
    async listVoidedPurchases(sinceMs) {
      const all = [];
      let pageToken;
      for (let page = 0; page < 50; page++) {
        const params = new URLSearchParams({ startTime: String(sinceMs), type: "0", maxResults: "1000" });
        if (pageToken) params.set("token", pageToken);
        const data = await call("GET", `${API}/${encodeURIComponent(packageName)}/purchases/voidedpurchases?${params}`);
        all.push(...(data.voidedPurchases || []));
        pageToken = data.tokenPagination?.nextPageToken;
        if (!pageToken) break;
      }
      return all;
    },
  };
}

/**
 * Google'ın döndürdüğü satın alma kaydını değerlendirir (saf fonksiyon).
 * - "ok": ödeme tamamlandı; quantity adet ürün
 * - "pending": ödeme bekliyor (ör. nakit ödeme); hak henüz eklenmez
 * - "canceled": ödeme iptal edildi
 * - "wrong-account": satın alma başka bir cihaz hesabına ait
 * - "invalid": beklenmeyen kayıt ya da başka bir ürünün kaydı
 */
function evaluatePurchase(purchase, { accountId, productId }) {
  if (!purchase || typeof purchase !== "object") return { status: "invalid" };
  // Kaç hak verileceğini ürün kimliği belirler: ucuz paketin jetonuyla büyük paket istenemesin.
  // Google bu alanı her zaman göndermez; gönderdiyse istenen ürünle aynı olmalı.
  if (purchase.productId && purchase.productId !== productId) return { status: "invalid" };
  const owner = purchase.obfuscatedExternalAccountId;
  // Uygulamamızdan yapılan her satın almada hesap numarası Google'a verilir. Yoksa (ör. Play
  // Store'da kullanılan promosyon kodu) jetonun bir kez kullanılabilmesi yeterli korumadır.
  if (owner && owner !== accountId) return { status: "wrong-account" };
  switch (purchase.purchaseState) {
    case 0: {
      const q = Number(purchase.quantity ?? 1);
      const quantity = Number.isInteger(q) && q >= 1 && q <= 10 ? q : 1;
      return {
        status: "ok",
        quantity,
        consumed: purchase.consumptionState === 1,
        test: purchase.purchaseType === 0,
        orderId: typeof purchase.orderId === "string" ? purchase.orderId : "",
        purchaseTimeMs: Number(purchase.purchaseTimeMillis) || null,
      };
    }
    case 2:
      return { status: "pending" };
    case 1:
      return { status: "canceled" };
    default:
      return { status: "invalid" };
  }
}

module.exports = { PACKAGE_NAME, PlayApiError, createPlayClient, evaluatePurchase };
