const test = require("node:test");
const assert = require("node:assert/strict");
const { createPlayClient, evaluatePurchase, PlayApiError, PACKAGE_NAME } = require("../play");

const ACCOUNT = "a".repeat(40);

function fakeFetch(responses) {
  const calls = [];
  const impl = async (url, init) => {
    calls.push({ url, method: init.method, auth: init.headers.Authorization });
    const next = responses.shift();
    if (next instanceof Error) throw next;
    return {
      ok: next.status >= 200 && next.status < 300,
      status: next.status,
      text: async () => (next.body === undefined ? "" : JSON.stringify(next.body)),
    };
  };
  return { impl, calls };
}

const client = (fetchImpl) => createPlayClient({ getAccessToken: async () => "TOKEN", fetchImpl });

test("paket adı uygulamanınkiyle (Android applicationId ve Firebase yapılandırması) AYNI", () => {
  const fs = require("node:fs");
  const path = require("node:path");
  const app = path.join(__dirname, "..", "..", "..", "frontend", "android", "app");
  const gradle = fs.readFileSync(path.join(app, "build.gradle.kts"), "utf8");
  const applicationId = gradle.match(/applicationId = "([^"]+)"/)[1];
  assert.equal(PACKAGE_NAME, "com.albatixsoft.benimmasalim");
  assert.equal(applicationId, PACKAGE_NAME, "Play satın almaları bu paket adıyla doğrulanır");
  const services = JSON.parse(fs.readFileSync(path.join(app, "google-services.json"), "utf8"));
  const packages = services.client.map((c) => c.client_info.android_client_info.package_name);
  assert.ok(packages.includes(applicationId), `google-services.json bu paket için yapılandırılmalı (şu an: ${packages.join(", ")})`);
});

test("get: doğru adres, yöntem ve yetki başlığı; jeton adres içinde kodlanır", async () => {
  const f = fakeFetch([{ status: 200, body: { purchaseState: 0 } }]);
  const data = await client(f.impl).getProductPurchase("masal_1", "tok/en+1");
  assert.deepEqual(data, { purchaseState: 0 });
  assert.equal(f.calls[0].method, "GET");
  assert.equal(f.calls[0].auth, "Bearer TOKEN");
  assert.equal(
    f.calls[0].url,
    "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/com.albatixsoft.benimmasalim/purchases/products/masal_1/tokens/tok%2Fen%2B1"
  );
});

test("consume: aynı adres + ':consume', POST; boş cevap sorun değil", async () => {
  const f = fakeFetch([{ status: 204 }]);
  assert.deepEqual(await client(f.impl).consumeProductPurchase("masal_1", "abc"), {});
  assert.equal(f.calls[0].method, "POST");
  assert.ok(f.calls[0].url.endsWith("/purchases/products/masal_1/tokens/abc:consume"));
});

test("hata türleri: 404/410/400 = geçersiz jeton, 401/403 = kurulum eksik, 5xx ve ağ hatası = geçici", async () => {
  const cases = [
    [{ status: 404 }, "not-found"],
    [{ status: 410 }, "not-found"],
    [{ status: 400 }, "not-found"],
    [{ status: 401 }, "auth"],
    [{ status: 403 }, "auth"],
    [{ status: 500 }, "transient"],
    [{ status: 503 }, "transient"],
    [new Error("ECONNRESET"), "transient"],
  ];
  for (const [response, kind] of cases) {
    const f = fakeFetch([response]);
    await assert.rejects(client(f.impl).getProductPurchase("masal_1", "abc"), (e) => e instanceof PlayApiError && e.kind === kind, String(kind));
  }
});

test("erişim jetonu alınamazsa 'auth' hatası (servis hesabı yok/yanlış)", async () => {
  const c = createPlayClient({
    getAccessToken: async () => {
      throw new PlayApiError("auth", "yok");
    },
    fetchImpl: async () => assert.fail("istek atılmamalı"),
  });
  await assert.rejects(c.getProductPurchase("masal_1", "abc"), (e) => e.kind === "auth");
});

test("iade listesi: sayfa sayfa okunur, başlangıç zamanı ve tür gönderilir", async () => {
  const f = fakeFetch([
    { status: 200, body: { voidedPurchases: [{ purchaseToken: "a" }], tokenPagination: { nextPageToken: "P2" } } },
    { status: 200, body: { voidedPurchases: [{ purchaseToken: "b" }] } },
  ]);
  const list = await client(f.impl).listVoidedPurchases(1234);
  assert.deepEqual(list.map((v) => v.purchaseToken), ["a", "b"]);
  assert.match(f.calls[0].url, /\/purchases\/voidedpurchases\?startTime=1234&type=0&maxResults=1000$/);
  assert.match(f.calls[1].url, /token=P2/);
});

test("değerlendirme: tamamlanmış ödeme kabul; adet, test ve tüketim bilgisi okunur", () => {
  assert.deepEqual(
    evaluatePurchase(
      { purchaseState: 0, consumptionState: 0, obfuscatedExternalAccountId: ACCOUNT, orderId: "GPA.1", purchaseTimeMillis: "1700000000000" },
      { accountId: ACCOUNT }
    ),
    { status: "ok", quantity: 1, consumed: false, test: false, orderId: "GPA.1", purchaseTimeMs: 1700000000000 }
  );
  const t = evaluatePurchase({ purchaseState: 0, purchaseType: 0, quantity: 2, consumptionState: 1 }, { accountId: ACCOUNT });
  assert.equal(t.test, true);
  assert.equal(t.quantity, 2);
  assert.equal(t.consumed, true);
});

test("değerlendirme: bekleyen, iptal edilen, başka hesaba ait ve bozuk kayıtlar hak vermez", () => {
  assert.equal(evaluatePurchase({ purchaseState: 2 }, { accountId: ACCOUNT }).status, "pending");
  assert.equal(evaluatePurchase({ purchaseState: 1 }, { accountId: ACCOUNT }).status, "canceled");
  assert.equal(evaluatePurchase({ purchaseState: 0, obfuscatedExternalAccountId: "b".repeat(40) }, { accountId: ACCOUNT }).status, "wrong-account");
  assert.equal(evaluatePurchase({}, { accountId: ACCOUNT }).status, "invalid");
  const small = { purchaseState: 0, productId: "masal_1" };
  assert.equal(evaluatePurchase(small, { accountId: ACCOUNT, productId: "masal_30" }).status, "invalid", "başka ürünün jetonu");
  assert.equal(evaluatePurchase(small, { accountId: ACCOUNT, productId: "masal_1" }).status, "ok");
  assert.equal(evaluatePurchase(null, { accountId: ACCOUNT }).status, "invalid");
  assert.equal(evaluatePurchase({ purchaseState: "0" }, { accountId: ACCOUNT }).status, "invalid");
});

test("değerlendirme: saçma adetler 1 sayılır (fazla hak verilmez)", () => {
  for (const q of [0, -1, 1.5, "x", 1000]) {
    assert.equal(evaluatePurchase({ purchaseState: 0, quantity: q }, { accountId: ACCOUNT }).quantity, 1, String(q));
  }
});
