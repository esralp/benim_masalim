const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const root = path.join(__dirname, "..", "..");
const indexes = JSON.parse(fs.readFileSync(path.join(root, "firestore.indexes.json"), "utf8"));
const firebaseJson = JSON.parse(fs.readFileSync(path.join(root, "firebase.json"), "utf8"));
const source = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");

test("firebase.json firestore.indexes.json dosyasını deploy eder", () => {
  assert.equal(firebaseJson.firestore.indexes, "firestore.indexes.json");
  assert.equal(firebaseJson.firestore.rules, "firestore.rules");
});

test("expireAt yazılan her koleksiyon grubu için TTL ilkesi tanımlı", () => {
  // usage/{gün} -> usage, usage/{gün}/users/{uid} -> users, .../reportUsers/{uid} -> reportUsers, reports -> reports
  const expected = ["usage", "users", "reportUsers", "reports"];
  const ttl = indexes.fieldOverrides.filter((f) => f.ttl === true && f.fieldPath === "expireAt").map((f) => f.collectionGroup);
  assert.deepEqual([...ttl].sort(), [...expected].sort());
});

test("her fieldOverride CLI'ın zorunlu alanlarını taşır (collectionGroup, fieldPath, indexes[])", () => {
  for (const f of indexes.fieldOverrides) {
    assert.ok(f.collectionGroup && f.fieldPath && Array.isArray(f.indexes), JSON.stringify(f));
  }
});

test("bildirilen masallar (reports) bitiş tarihiyle kaydedilir ve süre gizlilik metniyle aynı: 30 gün", () => {
  assert.match(source, /const REPORT_TTL_DAYS = 30;/);
  const add = source.slice(source.indexOf('db.collection("reports").add('));
  const block = add.slice(0, add.indexOf("});"));
  assert.match(block, /expireAt: expireAtTimestamp\(REPORT_TTL_DAYS\)/, "reports kaydında expireAt yok: TTL hiçbir şeyi silmez");
});
