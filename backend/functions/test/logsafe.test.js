const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { shapeOf } = require("../logsafe");

test("shapeOf içeriği DEĞİL şekli verir: metnin kendisi sonuçta yer almaz", () => {
  const secret = "Ela'nın sihirli ormandaki macerası";
  const out = JSON.stringify(shapeOf(secret));
  assert.ok(!out.includes("Ela"), out);
  assert.deepEqual(shapeOf(secret), { type: "string", length: secret.length });
});

test("shapeOf nesne ve dizi için yalnızca anahtar adı/uzunluk verir, değer vermez", () => {
  assert.deepEqual(shapeOf([1, 2, 3]), { type: "array", length: 3 });
  const out = shapeOf({ character_description: "Ela adında kız", pages: ["x"] });
  assert.deepEqual(out, { type: "object", keys: ["character_description", "pages"] });
  assert.ok(!JSON.stringify(out).includes("Ela"));
});

test("shapeOf: uç değerler", () => {
  assert.deepEqual(shapeOf(null), { type: "null" });
  assert.deepEqual(shapeOf(undefined), { type: "undefined" });
  assert.deepEqual(shapeOf(5), { type: "number" });
  const longKeys = shapeOf({ ["k".repeat(200)]: 1 });
  assert.equal(longKeys.keys[0].length, 40, "uzun anahtar adı kısaltılmalı");
});

test("index.js günlüklere masal metni, başlık ya da ham model çıktısı yazmaz (regresyon koruması)", () => {
  const source = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");
  const logCalls = source.split("\n").filter((line) => /logger\.(info|warn|error|debug|log)\(/.test(line));
  assert.ok(logCalls.length > 5, "günlük satırları bulunamadı; bu test güncellenmeli");
  for (const original of logCalls) {
    // shapeOf(...) içine alınmış kullanım güvenlidir (yalnızca şekil yazar); onu çıkarıp bakıyoruz.
    // Yalnızca SAYFA SAYISI da güvenlidir (içerik değil).
    const line = original
      .replace(/shapeOf\([^)]*\)/g, "shapeOf()")
      .replace(/Array\.isArray\(story\?\.pages\) \? story\.pages\.length : null/, "PAGECOUNT");
    assert.doesNotMatch(line, /rawText/, `ham model çıktısı günlüğe yazılıyor: ${line.trim()}`);
    assert.doesNotMatch(line, /title/, `başlık (çocuğun adı olabilir) günlüğe yazılıyor: ${line.trim()}`);
    assert.doesNotMatch(line, /JSON\.stringify\((story|data)\)/, `içerik günlüğe yazılıyor: ${line.trim()}`);
    assert.doesNotMatch(line, /\.pages|\.text\b|childName|input\.(?!skipImages\b)/, `masal/çocuk verisi günlüğe yazılıyor: ${line.trim()}`);
  }
});
