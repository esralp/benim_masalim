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
  assert.match(policy, /adı telefondan hiç çıkmaz/);
  assert.match(policy, /Çocuğun adı gönderilmez/);
  assert.match(policy, /çocuğun adı çıkarılarak/);
});

test("politika gerçek sağlayıcıları ve bölgeyi söyler", () => {
  assert.match(policy, /Anthropic/);
  assert.match(policy, /Türkiye dışındaki/);
  assert.match(policy, /Belçika/, "Firestore/Functions bölgesi europe-west1 (Belçika)");
  assert.match(source, /region: "europe-west1"/, "bölge değişirse politikadaki ülke de değişmeli");
});
