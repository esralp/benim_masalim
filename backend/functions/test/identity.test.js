const test = require("node:test");
const assert = require("node:assert/strict");
const { validateDeviceId, accountIdFor, purchaseDocId } = require("../identity");

const SALT = "test-salt-0123456789abcdef";

test("cihaz kimliği: Android kimliği biçimi kabul edilir, küçük harfe çevrilir", () => {
  assert.equal(validateDeviceId("A1B2C3D4E5F60718"), "a1b2c3d4e5f60718");
  assert.equal(validateDeviceId("  0123abcd  "), "0123abcd");
});

test("cihaz kimliği: biçimsiz, boş, sıfır ya da bilinen hatalı değerler reddedilir", () => {
  for (const bad of [undefined, null, 42, "", "xyz", "12345", "g1b2c3d4e5f60718", "a1b2c3d4e5f607189", "0000000000000000", "9774d56d682e549c", "a1b2 c3d4", {}]) {
    assert.throws(() => validateDeviceId(bad), (e) => e.code === "invalid-argument", JSON.stringify(bad));
  }
});

test("hesap numarası: aynı cihaz → aynı numara (yeniden yüklemede değişmez); farklı cihaz → farklı", () => {
  const a = accountIdFor("a1b2c3d4e5f60718", SALT);
  assert.equal(a, accountIdFor("a1b2c3d4e5f60718", SALT));
  assert.notEqual(a, accountIdFor("a1b2c3d4e5f60719", SALT));
  assert.match(a, /^[0-9a-f]{40}$/);
});

test("hesap numarası geri döndürülemez: cihaz kimliğini içermez ve anahtar değişince değişir", () => {
  const id = "a1b2c3d4e5f60718";
  const a = accountIdFor(id, SALT);
  assert.ok(!a.includes(id));
  assert.notEqual(a, accountIdFor(id, SALT + "x"));
});

test("anahtar yoksa ya da kısaysa hesap numarası üretilmez (anahtarsız hash tahmine açık olurdu)", () => {
  for (const salt of [undefined, "", "kisa"]) {
    assert.throws(() => accountIdFor("a1b2c3d4e5f60718", salt), /ACCOUNT_ID_SALT/);
  }
});

test("satın alma belgesi kimliği: jetonun SHA-256'sı (jeton '/' içerse de güvenli)", () => {
  const h = purchaseDocId("abc/def.ghi");
  assert.match(h, /^[0-9a-f]{64}$/);
  assert.equal(h, purchaseDocId("abc/def.ghi"));
  assert.notEqual(h, purchaseDocId("abc/def.ghj"));
});
