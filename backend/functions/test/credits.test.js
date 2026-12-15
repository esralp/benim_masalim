const test = require("node:test");
const assert = require("node:assert/strict");
const c = require("../credits");

const T = (iso) => Date.parse(iso);

test("addMonthsUtc: ay sonu yuvarlanır (31 Ocak + 1 ay = 28/29 Şubat), saat korunur", () => {
  assert.equal(new Date(c.addMonthsUtc(T("2026-01-31T10:20:30Z"), 1)).toISOString(), "2026-02-28T10:20:30.000Z");
  assert.equal(new Date(c.addMonthsUtc(T("2028-01-31T00:00:00Z"), 1)).toISOString(), "2028-02-29T00:00:00.000Z");
  assert.equal(new Date(c.addMonthsUtc(T("2026-11-20T08:00:00Z"), 2)).toISOString(), "2027-01-20T08:00:00.000Z");
  assert.equal(new Date(c.addMonthsUtc(T("2026-03-31T00:00:00Z"), 1)).toISOString(), "2026-04-30T00:00:00.000Z");
  assert.equal(new Date(c.addMonthsUtc(T("2026-05-15T00:00:00Z"), 12)).toISOString(), "2027-05-15T00:00:00.000Z");
});

test("aylık dönem: ilk ay 0; tam 1 ay dolunca 1; dönem sınırları hesabın açıldığı güne bağlı", () => {
  const created = T("2026-01-15T12:00:00Z");
  assert.equal(c.monthlyPeriodIndex(created, created), 0);
  assert.equal(c.monthlyPeriodIndex(created, T("2026-02-15T11:59:59Z")), 0);
  assert.equal(c.monthlyPeriodIndex(created, T("2026-02-15T12:00:00Z")), 1);
  assert.equal(c.monthlyPeriodIndex(created, T("2026-03-15T11:59:59Z")), 1);
  assert.equal(c.monthlyPeriodIndex(created, T("2026-03-15T12:00:00Z")), 2);
  assert.equal(c.monthlyPeriodIndex(created, T("2027-01-15T12:00:00Z")), 12);
  // Saat geri alınmış gibi görünen durum (now < created): 0, hata yok.
  assert.equal(c.monthlyPeriodIndex(created, T("2025-12-01T00:00:00Z")), 0);
});

test("aylık dönem: 31'inde açılan hesap kısa aylarda ayın son günü hak kazanır", () => {
  const created = T("2026-01-31T09:00:00Z");
  assert.equal(c.monthlyPeriodIndex(created, T("2026-02-28T08:59:59Z")), 0);
  assert.equal(c.monthlyPeriodIndex(created, T("2026-02-28T09:00:00Z")), 1);
  assert.equal(c.monthlyPeriodIndex(created, T("2026-03-31T09:00:00Z")), 2);
});

test("yeni hesap: 3 hoş geldin hakkı, ilk ay aylık hak yok, sonraki ücretsiz masal tarihi 1 ay sonra", () => {
  const now = T("2026-11-22T10:00:00Z");
  const s = c.creditState(c.newAccount(now), now);
  assert.equal(s.total, 3);
  assert.equal(s.welcomeLeft, 3);
  assert.equal(s.monthlyAvailable, false);
  assert.equal(new Date(s.nextMonthlyAtMs).toISOString(), "2026-12-22T10:00:00.000Z");
  assert.equal(c.chooseCredit(s), "welcome");
});

test("harcama sırası: önce bu ayın ücretsiz masalı, sonra hoş geldin, en son satın alınan", () => {
  const created = T("2026-01-01T00:00:00Z");
  const now = T("2026-02-10T00:00:00Z"); // 1. dönem
  let account = { ...c.newAccount(created), paidCredits: 2 };
  const order = [];
  for (let i = 0; i < 6; i++) {
    const kind = c.chooseCredit(c.creditState(account, now));
    if (!kind) break;
    order.push(kind);
    account = { ...account, ...c.consumeCredit(account, kind, now).update };
  }
  assert.deepEqual(order, ["monthly", "welcome", "welcome", "welcome", "paid", "paid"]);
  assert.equal(c.creditState(account, now).total, 0);
  assert.equal(c.chooseCredit(c.creditState(account, now)), null);
  assert.equal(account.generatedCount, 6);
});

test("aylık hak birikmez: 3 ay kullanılmasa da yalnızca 1 ücretsiz masal", () => {
  const created = T("2026-01-01T00:00:00Z");
  const account = { ...c.newAccount(created), welcomeLeft: 0 };
  const s = c.creditState(account, T("2026-04-05T00:00:00Z"));
  assert.equal(s.period, 3);
  assert.equal(s.monthlyAvailable, true);
  assert.equal(s.total, 1);
});

test("aylık hak kullanılınca bir sonraki dönem başlayana kadar yok; sonraki tarih doğru", () => {
  const created = T("2026-01-10T00:00:00Z");
  const now = T("2026-02-20T00:00:00Z");
  let account = { ...c.newAccount(created), welcomeLeft: 0 };
  account = { ...account, ...c.consumeCredit(account, "monthly", now).update };
  const s = c.creditState(account, now);
  assert.equal(s.monthlyAvailable, false);
  assert.equal(new Date(s.nextMonthlyAtMs).toISOString(), "2026-03-10T00:00:00.000Z");
  assert.equal(c.creditState(account, T("2026-03-10T00:00:00Z")).monthlyAvailable, true);
});

test("hak yokken harcama ve yanlış türde harcama reddedilir", () => {
  const now = T("2026-11-22T00:00:00Z");
  const empty = { ...c.newAccount(now), welcomeLeft: 0 };
  assert.throws(() => c.consumeCredit(empty, "welcome", now));
  const onlyWelcome = c.newAccount(now);
  assert.throws(() => c.consumeCredit(onlyWelcome, "paid", now));
  assert.throws(() => c.consumeCredit(onlyWelcome, "monthly", now));
  assert.throws(() => c.consumeCredit(onlyWelcome, "bilinmeyen", now));
});

test("iade: harcanan hakkın AYNISI geri verilir; hoş geldin hakkı 3'ü geçmez", () => {
  const created = T("2026-01-01T00:00:00Z");
  const now = T("2026-02-02T00:00:00Z");
  const start = { ...c.newAccount(created), paidCredits: 1 };

  for (const kind of ["monthly", "welcome", "paid"]) {
    const { update, claim } = c.consumeCredit(start, kind, now);
    const spent = { ...start, ...update };
    const back = { ...spent, ...c.refundCredit(spent, claim) };
    assert.deepEqual(c.creditState(back, now), c.creditState(start, now), kind);
    assert.equal(back.generatedCount, 0, kind);
  }
  const full = c.newAccount(now);
  assert.equal(c.refundCredit(full, { kind: "welcome" }).welcomeLeft, 3);
});

test("iade: aylık hak, dönem değiştiyse eski döneme geri yazılmaz (yeni dönemin hakkı zaten açık)", () => {
  const account = { ...c.newAccount(0), monthlyClaimedPeriod: 3 };
  assert.equal(c.refundCredit(account, { kind: "monthly", period: 2, previousPeriod: 1 }).monthlyClaimedPeriod, undefined);
  assert.equal(c.refundCredit(account, { kind: "monthly", period: 3, previousPeriod: 1 }).monthlyClaimedPeriod, 1);
});

test("bozuk/eksik alanlar güvenli tarafta yorumlanır (negatif hak 0 sayılır)", () => {
  const now = T("2026-11-22T00:00:00Z");
  const s = c.creditState({ createdAtMs: now, welcomeLeft: -2, paidCredits: -5, monthlyClaimedPeriod: "x" }, now);
  assert.equal(s.total, 0);
  assert.equal(s.welcomeLeft, 0);
  assert.equal(s.paidCredits, 0);
});

test("uygulamaya giden bilgi: toplam, ayrıntı ve ISO tarih", () => {
  const now = T("2026-11-22T10:00:00Z");
  const p = c.publicCredits(c.creditState(c.newAccount(now), now));
  assert.deepEqual(p, {
    total: 3,
    welcomeLeft: 3,
    welcomeTotal: 3,
    paidCredits: 0,
    monthlyAvailable: false,
    nextMonthlyAt: "2026-12-22T10:00:00.000Z",
  });
});

test("uygulamadaki paket listesi (kStoryPacks) sunucudaki PRODUCTS ile aynı: kimlikler ve hak sayıları", () => {
  const fs = require("node:fs");
  const path = require("node:path");
  const src = fs.readFileSync(path.join(__dirname, "..", "..", "..", "frontend", "lib", "services", "credits_service.dart"), "utf8");
  const firstId = src.match(/const String kStoryProductId = '(\w+)';/)[1];
  const block = src.slice(src.indexOf("const List<StoryPack> kStoryPacks"), src.indexOf("];", src.indexOf("const List<StoryPack> kStoryPacks")));
  const inApp = {};
  for (const m of block.matchAll(/StoryPack\((?:'(\w+)'|kStoryProductId),\s*(\d+)\)/g)) inApp[m[1] || firstId] = Number(m[2]);
  assert.deepEqual(inApp, { ...c.PRODUCTS }, "uygulama ile sunucu paketleri ayrışmış: biri eksik/fazla hak verir ya da ürünü reddeder");
});

test("ürün listesi: masal_1/5/10/30 paketleri (Play Console'daki ürün kimlikleriyle ve uygulamadaki kStoryPacks ile aynı olmalı)", () => {
  assert.deepEqual({ ...c.PRODUCTS }, { masal_1: 1, masal_5: 5, masal_10: 10, masal_30: 30 });
  // Kimliğin sonundaki sayı verdiği hak sayısıdır; biri yanlış yazılırsa müşteri eksik/fazla hak alır.
  for (const [id, credits] of Object.entries(c.PRODUCTS)) assert.equal(id, `masal_${credits}`);
  assert.throws(() => {
    "use strict";
    c.PRODUCTS.bedava = 100;
  });
});
