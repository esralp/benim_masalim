// index.js'teki güvenlik açısından kritik ayarların kazara değişmemesi için kaynak taraması.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const source = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");

/** `exports.<ad> = onCall(` ile başlayan fonksiyonun seçenek nesnesi ve gövdesinin başı. */
function functionBlock(name) {
  const start = source.indexOf(`exports.${name} = `);
  assert.ok(start >= 0, `${name} bulunamadı`);
  const next = source.indexOf("\nexports.", start + 10);
  return source.slice(start, next === -1 ? undefined : next);
}

test("masal üretimi ve satın alma: App Check zorunlu ve jeton TEK KULLANIMLIK (replay koruması)", () => {
  for (const name of ["generateStory", "drawStoryPage", "redeemPurchase"]) {
    const block = functionBlock(name);
    assert.match(block, /enforceAppCheck: ENFORCE_APP_CHECK/, name);
    assert.match(block, /consumeAppCheckToken: ENFORCE_APP_CHECK/, name);
    assert.match(block, /accountIdSalt/, `${name} gizli anahtarı kullanmalı`);
  }
  assert.match(functionBlock("getCredits"), /enforceAppCheck: ENFORCE_APP_CHECK/);
});

test("masal üretimi: girdi doğrulanmadan hak harcanmaz; hata olursa hak iade edilir", () => {
  const block = functionBlock("generateStory");
  const validate = block.indexOf("validateStoryInput(request.data)");
  const requestId = block.indexOf("validateRequestId(request.data?.requestId)");
  const reserve = block.indexOf("reserveStory(accountId, uid, requestId)");
  assert.ok(validate >= 0 && requestId >= 0 && reserve > validate && reserve > requestId, "önce doğrulama, sonra hak ayırma");
  const catchPart = block.slice(block.indexOf("} catch (error) {"));
  // Yapay zekâ ücreti oluştuysa hak iade edilir ama günlük sayaç denemeyi saymaya devam eder.
  assert.match(catchPart, /await reservation\.refund\(\{ keepUsage: usage\.billed \}\)/);
  // Başarılı cevap güncel hakları da döner (uygulama rozetini günceller). Davranış: generate-story.test.js.
  assert.match(block, /return \{ pages, credits: reservation\.credits, images \};/);
});

test("satın alma: uygulamanın sözüne değil Google'a sorulur; hak, doğrulamadan SONRA eklenir", () => {
  const block = functionBlock("redeemPurchase");
  const verify = block.indexOf("play.getProductPurchase(");
  const evaluate = block.indexOf("evaluatePurchase(purchase");
  const record = block.indexOf("ledger.recordPurchase(");
  assert.ok(verify >= 0 && evaluate > verify && record > evaluate, "sıra: Google'a sor → değerlendir → kaydet");
  assert.match(block, /if \(evaluation\.status === "pending"\) return \{ status: "pending" \}/);
  assert.match(block, /allowCreate: !evaluation\.consumed/);
  assert.match(block, /Object\.hasOwn\(PRODUCTS, productId\)/, "yalnızca bilinen ürünler");
});

test("eski günlük kota fonksiyonu (getQuota) kaldırıldı; iadeler düzenli kontrol ediliyor", () => {
  assert.doesNotMatch(source, /exports\.getQuota/);
  assert.match(source, /exports\.syncVoidedPurchases = onSchedule\(/);
});

test("günlükler satın alma jetonunu ya da cihaz kimliğini yazmaz", () => {
  for (const call of source.matchAll(/logger\.(info|warn|error)\(([^;]*?)\);/gs)) {
    assert.doesNotMatch(call[2], /purchaseToken|deviceId|tokenHash/, call[0].slice(0, 120));
  }
});
