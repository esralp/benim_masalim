const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const root = path.join(__dirname, "..", "..");
const policy = fs.readFileSync(path.join(root, "hosting", "gizlilik.html"), "utf8");
const source = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");
const days = (name) => Number(source.match(new RegExp("const " + name + " = ([0-9]+);"))[1]);

test("gizlilik politikası Firebase Hosting ile /gizlilik adresinde yayınlanır", () => {
  const firebaseJson = JSON.parse(fs.readFileSync(path.join(root, "firebase.json"), "utf8"));
  assert.equal(firebaseJson.hosting.public, "hosting");
  assert.equal(firebaseJson.hosting.cleanUrls, true);
});

test("politikadaki saklama süreleri backend sabitleriyle AYNI", () => {
  assert.match(policy, new RegExp(`${days("USAGE_TTL_DAYS")} gün sonra otomatik silinir`), "günlük sayaç süresi");
  assert.match(policy, new RegExp(`${days("REPORT_TTL_DAYS")} gün sonra otomatik silinir`), "bildirim süresi");
});

test("politika çocuğun adının gönderilmediğini ve bildirimlerden çıkarıldığını söyler", () => {
  assert.match(policy, /adı bize ve yapay zekâ hizmetine hiç gönderilmez/);
  assert.match(policy, /Çocuğun adı gönderilmez/);
  assert.match(policy, /çocuğun adı çıkarılarak/);
});

test("politika masal haklarını ve satın almaları gerçeğe uygun anlatır (süreler ledger.js ile AYNI)", () => {
  const ledgerSource = fs.readFileSync(path.join(__dirname, "..", "ledger.js"), "utf8");
  const ledgerDays = (name) => Number(ledgerSource.match(new RegExp("const " + name + " = ([0-9]+);"))[1]);
  assert.equal(ledgerDays("ACCOUNT_RETENTION_DAYS"), 730, "politika '2 yıl' diyor; değişirse metni güncelle");
  assert.equal(ledgerDays("PURCHASE_RETENTION_DAYS"), 730);
  assert.equal(ledgerDays("LEDGER_RETENTION_DAYS"), 730);
  assert.match(policy, /2 yıl kullanılmazsa otomatik silinir/);
  assert.match(policy, new RegExp(`eşleşme ${ledgerDays("BINDING_RETENTION_DAYS")} gün sonra otomatik silinir`));
  assert.match(policy, /Android ID/);
  assert.match(policy, /geri döndürülemez biçimde/);
  assert.match(policy, /Google Play/);
  assert.match(policy, /kart bilgileri(niz)? bize gelmez/);
  assert.match(policy, /3 ücretsiz masal/);
});

test("politika gerçek sağlayıcıları ve bölgeyi söyler", () => {
  assert.match(policy, /Anthropic/);
  assert.match(policy, /Türkiye dışındaki/);
  assert.match(policy, /Belçika/, "Firestore/Functions bölgesi europe-west1 (Belçika)");
  assert.match(source, /region: "europe-west1"/, "bölge değişirse politikadaki ülke de değişmeli");
});
