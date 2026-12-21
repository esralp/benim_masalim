const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const {
  BUNDLE_ID,
  AppStoreApiError,
  signAppStoreJwt,
  decodeJwsPayload,
  createAppStoreClient,
  evaluateTransaction,
  refundedTransactionIdFrom,
} = require("../apple");

const { privateKey, publicKey } = crypto.generateKeyPairSync("ec", { namedCurve: "P-256" });
const PEM = privateKey.export({ type: "pkcs8", format: "pem" });
const CREDS = { keyId: "ABC123DEFG", issuerId: "57246542-96fe-1a63-e053-0824d011072a", privateKey: PEM };
const TOKEN = "0123abcd-0123-4567-89ab-0123456789ab";

/** Apple'ın JWS'ine benzeyen imzasız sahte (yalnızca okunan kısmı önemli). */
const jws = (payload) =>
  `${Buffer.from(JSON.stringify({ alg: "ES256" })).toString("base64url")}.${Buffer.from(JSON.stringify(payload)).toString("base64url")}.sig`;

const tx = (extra = {}) => ({
  transactionId: "2000000123",
  originalTransactionId: "2000000123",
  bundleId: BUNDLE_ID,
  productId: "masal_5",
  type: "Consumable",
  quantity: 1,
  appAccountToken: TOKEN,
  purchaseDate: 1766300000000,
  environment: "Production",
  ...extra,
});

function fakeFetch(responses) {
  const calls = [];
  const impl = async (url, init) => {
    calls.push({ url, method: init.method, auth: init.headers.Authorization, body: init.body });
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

const client = (fetchImpl, extra = {}) => createAppStoreClient({ getCredentials: () => CREDS, fetchImpl, ...extra });

test("uygulama kimliği (bundle id) iOS projesindekiyle AYNI", () => {
  const pbx = fs.readFileSync(path.join(__dirname, "..", "..", "..", "frontend", "ios", "Runner.xcodeproj", "project.pbxproj"), "utf8");
  const ids = new Set([...pbx.matchAll(/PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);/g)].map((m) => m[1]).filter((id) => !id.endsWith("RunnerTests")));
  assert.deepEqual([...ids], [BUNDLE_ID], "App Store satın almaları bu kimlikle doğrulanır");
});

test("JWT: Apple'ın istediği başlık ve alanlar; imza anahtarın açık kısmıyla doğrulanır", () => {
  const jwt = signAppStoreJwt({ ...CREDS, nowSec: 1_000_000 });
  const [h, p, s] = jwt.split(".");
  assert.deepEqual(JSON.parse(Buffer.from(h, "base64url")), { alg: "ES256", kid: CREDS.keyId, typ: "JWT" });
  assert.deepEqual(JSON.parse(Buffer.from(p, "base64url")), {
    iss: CREDS.issuerId,
    iat: 1_000_000,
    exp: 1_000_000 + 1200,
    aud: "appstoreconnect-v1",
    bid: BUNDLE_ID,
  });
  const ok = crypto.verify("sha256", Buffer.from(`${h}.${p}`), { key: publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(s, "base64url"));
  assert.ok(ok);
});

test("işlem sorgusu: doğru adres ve yetki; cevaptaki imzalı işlem okunur", async () => {
  const f = fakeFetch([{ status: 200, body: { signedTransactionInfo: jws(tx()) } }]);
  const r = await client(f.impl).getTransaction("2000000123");
  assert.equal(r.transaction.productId, "masal_5");
  assert.equal(r.environment, "Production");
  assert.equal(f.calls.length, 1);
  assert.equal(f.calls[0].method, "GET");
  assert.equal(f.calls[0].url, "https://api.storekit.itunes.apple.com/inApps/v1/transactions/2000000123");
  assert.match(f.calls[0].auth, /^Bearer [\w-]+\.[\w-]+\.[\w-]+$/);
});

test("işlem gerçek mağazada yoksa sandbox'a bakılır (App Review ve TestFlight); kapalıysa bakılmaz", async () => {
  const f = fakeFetch([{ status: 404 }, { status: 200, body: { signedTransactionInfo: jws(tx({ environment: "Sandbox" })) } }]);
  const r = await client(f.impl).getTransaction("2000000123");
  assert.equal(r.environment, "Sandbox");
  assert.ok(f.calls[1].url.startsWith("https://api.storekit-sandbox.itunes.apple.com/"));

  const g = fakeFetch([{ status: 404 }]);
  await assert.rejects(client(g.impl, { allowSandbox: false }).getTransaction("1"), (e) => e.kind === "not-found");
  assert.equal(g.calls.length, 1);
});

test("hata türleri: 404/400 = geçersiz işlem, 401/403 = kurulum eksik, 5xx ve ağ hatası = geçici", async () => {
  const cases = [
    [[{ status: 404 }, { status: 404 }], "not-found"],
    [[{ status: 400 }, { status: 400 }], "not-found"],
    [[{ status: 401 }, { status: 401 }], "auth"],
    [[{ status: 403 }, { status: 403 }], "auth"],
    [[{ status: 401 }, { status: 404 }], "auth"],
    [[{ status: 500 }], "transient"],
    [[{ status: 429 }], "transient"],
    [[new Error("ECONNRESET")], "transient"],
  ];
  for (const [responses, kind] of cases) {
    const f = fakeFetch(responses);
    await assert.rejects(client(f.impl).getTransaction("1"), (e) => e instanceof AppStoreApiError && e.kind === kind, kind);
  }
});

test("gerçek mağaza 401 dönerse (uygulama henüz yayında değil) sandbox'a bakılır; sandbox kapalıysa 'auth'", async () => {
  const f = fakeFetch([{ status: 401 }, { status: 200, body: { signedTransactionInfo: jws(tx({ environment: "Sandbox" })) } }]);
  const r = await client(f.impl).getTransaction("2000000123");
  assert.equal(r.environment, "Sandbox");
  assert.equal(f.calls.length, 2);
  assert.ok(f.calls[1].url.startsWith("https://api.storekit-sandbox.itunes.apple.com/"));

  const g = fakeFetch([{ status: 401 }]);
  await assert.rejects(client(g.impl, { allowSandbox: false }).getTransaction("1"), (e) => e.kind === "auth");
  assert.equal(g.calls.length, 1);
});

test("anahtar tanımlı değilse Apple'a hiç gidilmez: 'auth' (ödeme kaybolmaz, uygulama sonra tekrar dener)", async () => {
  for (const creds of [null, { ...CREDS, keyId: "" }, { ...CREDS, issuerId: "" }, { ...CREDS, privateKey: "" }]) {
    const f = fakeFetch([]);
    const c = createAppStoreClient({ getCredentials: () => creds, fetchImpl: f.impl });
    await assert.rejects(c.getTransaction("1"), (e) => e.kind === "auth");
    assert.equal(f.calls.length, 0);
  }
  const bad = createAppStoreClient({ getCredentials: () => ({ ...CREDS, privateKey: "bozuk" }), fetchImpl: fakeFetch([]).impl });
  await assert.rejects(bad.getTransaction("1"), (e) => e.kind === "auth");
});

test("anahtar Secret Manager'a '\\n' yazısıyla girilmiş olsa da çalışır", async () => {
  const f = fakeFetch([{ status: 200, body: { signedTransactionInfo: jws(tx()) } }]);
  const c = createAppStoreClient({ getCredentials: () => ({ ...CREDS, privateKey: PEM.replace(/\n/g, "\\n") }), fetchImpl: f.impl });
  await c.getTransaction("2000000123");
  assert.equal(f.calls.length, 1);
});

test("iade bildirimi geçmişi: iki ortam, sayfalı; yalnızca REFUND istenir", async () => {
  const f = fakeFetch([
    { status: 200, body: { notificationHistory: [{ signedPayload: "a" }], hasMore: true, paginationToken: "p2" } },
    { status: 200, body: { notificationHistory: [{ signedPayload: "b" }], hasMore: false } },
    { status: 200, body: { notificationHistory: [{ signedPayload: "c" }, { bozuk: 1 }], hasMore: false } },
  ]);
  const list = await client(f.impl, { now: () => 5000 }).listRefundNotifications(1000);
  assert.deepEqual(list, { signedPayloads: ["a", "b", "c"], unauthorized: [] });
  assert.equal(f.calls[0].method, "POST");
  assert.deepEqual(JSON.parse(f.calls[0].body), { startDate: 1000, endDate: 5000, notificationType: "REFUND" });
  assert.ok(f.calls[1].url.endsWith("/inApps/v1/notifications/history?paginationToken=p2"));
  assert.ok(f.calls[2].url.startsWith("https://api.storekit-sandbox.itunes.apple.com/"));
});

test("değerlendirme: tamamlanmış ödeme 'ok'; sipariş yerine işlem numarası; sandbox = test", () => {
  const ok = evaluateTransaction(tx(), { accountToken: TOKEN, productId: "masal_5", transactionId: "2000000123", environment: "Production" });
  assert.deepEqual(ok, { status: "ok", quantity: 1, consumed: false, test: false, orderId: "2000000123", purchaseTimeMs: 1766300000000 });
  const sandbox = evaluateTransaction(tx({ environment: "Sandbox" }), { accountToken: TOKEN, productId: "masal_5", transactionId: "2000000123" });
  assert.equal(sandbox.test, true);
  // Apple UUID'yi büyük harfle de döndürebilir.
  const upper = evaluateTransaction(tx({ appAccountToken: TOKEN.toUpperCase() }), { accountToken: TOKEN, productId: "masal_5", transactionId: "2000000123" });
  assert.equal(upper.status, "ok");
});

test("değerlendirme: başka cihazın, başka ürünün, başka uygulamanın, iade edilmişin işlemi hak vermez", () => {
  const base = { accountToken: TOKEN, productId: "masal_5", transactionId: "2000000123" };
  assert.equal(evaluateTransaction(tx({ appAccountToken: "ffffffff-0123-4567-89ab-0123456789ab" }), base).status, "wrong-account");
  // Ucuz paketin işlemiyle büyük paket istenemez.
  assert.equal(evaluateTransaction(tx({ productId: "masal_1" }), base).status, "invalid");
  assert.equal(evaluateTransaction(tx({ bundleId: "com.baska.uygulama" }), base).status, "invalid");
  assert.equal(evaluateTransaction(tx({ transactionId: "999" }), base).status, "invalid");
  assert.equal(evaluateTransaction(tx({ type: "Auto-Renewable Subscription" }), base).status, "invalid");
  assert.equal(evaluateTransaction(tx({ revocationDate: 1766300100000 }), base).status, "canceled");
  assert.equal(evaluateTransaction(null, base).status, "invalid");
  // Hesap bağı olmayan işlem (ör. promosyon kodu): işlem numarası bir kez kullanılabildiği için kabul.
  assert.equal(evaluateTransaction(tx({ appAccountToken: undefined }), base).status, "ok");
});

test("değerlendirme: adet 1-10 arası, bozuksa 1", () => {
  const base = { accountToken: TOKEN, productId: "masal_5", transactionId: "2000000123" };
  assert.equal(evaluateTransaction(tx({ quantity: 3 }), base).quantity, 3);
  for (const q of [0, -1, 11, 1.5, "x", null]) assert.equal(evaluateTransaction(tx({ quantity: q }), base).quantity, 1, String(q));
});

test("JWS okuma: bozuk girdiler null döner, hata fırlatmaz", () => {
  for (const bad of [undefined, null, 42, "", "a.b", "a.b.c.d", "a.%%%.c", "x".repeat(100_001)]) {
    assert.equal(decodeJwsPayload(bad), null, String(bad).slice(0, 20));
  }
  assert.deepEqual(decodeJwsPayload(jws({ a: 1 })), { a: 1 });
});

test("bildirimden iade edilen işlem: yalnızca REFUND ve bu uygulama; numara biçimi denetlenir", () => {
  const note = (type, data) => jws({ notificationType: type, data });
  const good = note("REFUND", { bundleId: BUNDLE_ID, signedTransactionInfo: jws(tx()) });
  assert.equal(refundedTransactionIdFrom(good), "2000000123");
  assert.equal(refundedTransactionIdFrom(note("CONSUMPTION_REQUEST", { bundleId: BUNDLE_ID, signedTransactionInfo: jws(tx()) })), null);
  assert.equal(refundedTransactionIdFrom(note("REFUND", { bundleId: "com.baska", signedTransactionInfo: jws(tx()) })), null);
  assert.equal(refundedTransactionIdFrom(note("REFUND", { bundleId: BUNDLE_ID, signedTransactionInfo: jws(tx({ transactionId: "../x" })) })), null);
  assert.equal(refundedTransactionIdFrom(note("REFUND", { bundleId: BUNDLE_ID })), null);
  assert.equal(refundedTransactionIdFrom("bozuk"), null);
});

test("iade geçmişi: gerçek mağaza yetki vermezse sandbox yine taranır; hiçbiri vermezse 'auth'", async () => {
  const f = fakeFetch([{ status: 401 }, { status: 200, body: { notificationHistory: [{ signedPayload: "s" }], hasMore: false } }]);
  assert.deepEqual(await client(f.impl).listRefundNotifications(0), { signedPayloads: ["s"], unauthorized: ["Production"] });

  const g = fakeFetch([{ status: 401 }, { status: 403 }]);
  await assert.rejects(client(g.impl).listRefundNotifications(0), (e) => e.kind === "auth");

  const h = fakeFetch([{ status: 500 }]);
  await assert.rejects(client(h.impl).listRefundNotifications(0), (e) => e.kind === "transient");
});
