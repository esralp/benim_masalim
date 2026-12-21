const test = require("node:test");
const assert = require("node:assert/strict");
const {
  validatePlatform,
  validateDeviceId,
  platformMatchesApp,
  accountIdFor,
  appAccountTokenFor,
  purchaseDocId,
  appStorePurchaseDocId,
} = require("../identity");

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

test("platform: alan yoksa Android (eski sürümler göndermez); yalnızca android ve ios kabul", () => {
  assert.equal(validatePlatform(undefined), "android");
  assert.equal(validatePlatform(null), "android");
  assert.equal(validatePlatform("android"), "android");
  assert.equal(validatePlatform("ios"), "ios");
  for (const bad of ["IOS", "web", "", 1, {}]) {
    assert.throws(() => validatePlatform(bad), (e) => e.code === "invalid-argument", JSON.stringify(bad));
  }
});

test("iOS cihaz kimliği: tam 32 onaltılık karakter; Android biçimi iOS'ta, iOS biçimi Android'de geçmez", () => {
  const ios = "0123456789ABCDEF0123456789abcdef";
  assert.equal(validateDeviceId(ios, "ios"), ios.toLowerCase());
  for (const bad of ["a1b2c3d4e5f60718", "0".repeat(32), "g".repeat(32), "a".repeat(31), "a".repeat(33), "0123abcd-0123-4567-89ab-0123456789ab"]) {
    assert.throws(() => validateDeviceId(bad, "ios"), (e) => e.code === "invalid-argument", bad);
  }
  assert.throws(() => validateDeviceId(ios, "android"), (e) => e.code === "invalid-argument");
});

test("hesap numarası: aynı kimlik Android'de ve iOS'ta FARKLI hesaba düşer", () => {
  const id = "a1b2c3d4e5f60718";
  assert.notEqual(accountIdFor(id, SALT, "android"), accountIdFor(id, SALT, "ios"));
  // Varsayılan Android: mevcut Android hesapları değişmez.
  assert.equal(accountIdFor(id, SALT), accountIdFor(id, SALT, "android"));
  assert.throws(() => accountIdFor(id, SALT, "web"), /platform/);
});

test("App Check uygulama kimliği platformla uyuşmalı (Android uygulamasından iPhone kimliği gönderilemez)", () => {
  assert.equal(platformMatchesApp("ios", "1:123:ios:abc"), true);
  assert.equal(platformMatchesApp("android", "1:123:android:abc"), true);
  assert.equal(platformMatchesApp("ios", "1:123:android:abc"), false);
  assert.equal(platformMatchesApp("android", "1:123:ios:abc"), false);
  // Projedeki başka (ör. web) uygulamalarından gelen jetonla hesap açılamaz.
  assert.equal(platformMatchesApp("android", "1:123:web:abc"), false);
  // App Check kapalıyken jeton yoktur: karar verilemez.
  assert.equal(platformMatchesApp("ios", undefined), true);
});

test("App Store hesap bağı: hesap numarasından UUID biçiminde, her zaman aynı", () => {
  const account = accountIdFor("0123456789abcdef0123456789abcdef", SALT, "ios");
  const token = appAccountTokenFor(account);
  assert.match(token, /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
  assert.equal(token, appAccountTokenFor(account));
  assert.notEqual(token, appAccountTokenFor(accountIdFor("0123456789abcdef0123456789abcdee", SALT, "ios")));
  assert.throws(() => appAccountTokenFor("kisa"));
});

test("App Store satın alma belgesi kimliği Google jetonlarınınkiyle çakışmaz", () => {
  assert.notEqual(appStorePurchaseDocId("2000000123"), purchaseDocId("2000000123"));
  assert.match(appStorePurchaseDocId("2000000123"), /^[0-9a-f]{64}$/);
});
