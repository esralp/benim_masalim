const test = require("node:test");
const assert = require("node:assert/strict");
const { appCheckEnforced, dailyStoryLimitPerUser, positiveIntFromEnv } = require("../config");

test("varsayılan: App Check zorunlu (güvenli)", () => {
  assert.equal(appCheckEnforced({}), true);
});

test("yalnızca tam olarak 'off' korumayı kapatır", () => {
  assert.equal(appCheckEnforced({ APP_CHECK_ENFORCEMENT: "off" }), false);
});

test("yanlış yazılmış ya da başka değerler korumayı AÇIK bırakır (hata durumunda güvenli taraf)", () => {
  for (const value of ["false", "0", "no", "OFF", "Off", " off", "", "kapali", "on", "true"]) {
    assert.equal(appCheckEnforced({ APP_CHECK_ENFORCEMENT: value }), true, `"${value}" korumayı kapatmamalı`);
  }
});

test("günlük cihaz freni: varsayılan 20; .env ile değiştirilebilir", () => {
  assert.equal(dailyStoryLimitPerUser({}), 20);
  assert.equal(dailyStoryLimitPerUser({ DAILY_STORY_LIMIT_PER_USER: "1000" }), 1000);
  assert.equal(dailyStoryLimitPerUser({ DAILY_STORY_LIMIT_PER_USER: " 50 " }), 50);
});

test("günlük cihaz freni: hatalı değerler sınırı KALDIRMAZ, varsayılan 20'ye döner", () => {
  for (const value of ["0", "-3", "abc", "", "2.5", "1e9", "NaN", "Infinity", "10 masal", "99999999999999999999"]) {
    assert.equal(dailyStoryLimitPerUser({ DAILY_STORY_LIMIT_PER_USER: value }), 20, `"${value}" varsayılana dönmeli`);
  }
});

test("positiveIntFromEnv: tanımsız değişken varsayılanı verir", () => {
  assert.equal(positiveIntFromEnv("YOK", 7, {}), 7);
});
