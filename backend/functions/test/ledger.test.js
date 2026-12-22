const test = require("node:test");
const assert = require("node:assert/strict");
const { createLedger } = require("../ledger");
const { purchaseDocId } = require("../identity");
const { dayKey } = require("../time");

/**
 * Bellekte çalışan sahte Firestore: yalnızca ledger.js'in kullandığı kadar (doc, runTransaction,
 * tx.get, tx.set merge). Gerçek Firestore gibi, transaction'da bir YAZMADAN SONRA OKUMA yapılırsa
 * hata verir; yazmalar transaction başarıyla bitince topluca uygulanır.
 */
function fakeDb() {
  const store = new Map();
  return {
    store,
    doc: (path) => ({
      path,
      get: async () => {
        const has = store.has(path);
        return { exists: has, data: () => (has ? structuredClone(store.get(path)) : undefined) };
      },
    }),
    async runTransaction(fn) {
      const writes = [];
      const tx = {
        get: async (ref) => {
          if (writes.length) throw new Error("Firestore: transaction'da yazmadan sonra okuma yapılamaz");
          const has = store.has(ref.path);
          return { exists: has, data: () => (has ? structuredClone(store.get(ref.path)) : undefined) };
        },
        set: (ref, data, opts) => writes.push({ path: ref.path, data: structuredClone(data), merge: opts?.merge === true }),
      };
      const result = await fn(tx);
      for (const w of writes) {
        store.set(w.path, w.merge && store.has(w.path) ? { ...store.get(w.path), ...w.data } : w.data);
      }
      return result;
    },
  };
}

const T = (iso) => Date.parse(iso);
const A = "a".repeat(40);
const B = "b".repeat(40);

function setup({ start = "2026-11-22T10:00:00Z", dailyLimit = 20, globalFree = 300, globalPaid = 3000, collectRefundDebt } = {}) {
  const db = fakeDb();
  let nowMs = T(start);
  const ledger = createLedger({
    db,
    now: () => nowMs,
    ts: (ms) => ({ ms }),
    dayKey,
    dailyLimitPerDevice: dailyLimit,
    globalFreeLimit: globalFree,
    globalPaidLimit: globalPaid,
    ...(collectRefundDebt === undefined ? {} : { collectRefundDebt }),
  });
  return {
    db,
    ledger,
    setNow: (iso) => (nowMs = T(iso)),
    account: (id = A) => db.store.get(`accounts/${id}`),
    ledgerTypes: (id = A) =>
      [...db.store.entries()].filter(([k]) => k.startsWith(`accounts/${id}/ledger/`)).map(([, v]) => v.type).sort(),
  };
}

const reasonOf = (e) => e.details?.reason;
const okEval = (extra = {}) => ({ status: "ok", quantity: 1, consumed: false, test: false, orderId: "GPA.1", purchaseTimeMs: 1, ...extra });

test("ilk açılış: hesap 3 hoş geldin hakkıyla açılır; tekrar sormak hakkı değiştirmez", async () => {
  const s = setup();
  const first = await s.ledger.getOrCreateAccount(A, "uid1");
  assert.equal(first.total, 3);
  assert.equal(first.welcomeLeft, 3);
  assert.equal(first.monthlyAvailable, false);
  assert.equal((await s.ledger.getOrCreateAccount(A, "uid1")).total, 3);
  assert.deepEqual(s.ledgerTypes(), ["welcome"]);
  assert.equal(s.db.store.get("uidBindings/uid1").accountId, A);
});

test("UYGULAMAYI SİLİP YENİDEN YÜKLEMEK hoş geldin hakkını yenilemez (yeni oturum, aynı cihaz)", async () => {
  const s = setup();
  await s.ledger.getOrCreateAccount(A, "uid-ilk");
  for (let i = 0; i < 3; i++) await s.ledger.reserveStoryCredit(A, "uid-ilk");

  // Yeniden yükleme: anonim oturum (uid) yeni, cihaz hesabı aynı.
  const again = await s.ledger.getOrCreateAccount(A, "uid-yeni");
  assert.equal(again.total, 0);
  await assert.rejects(s.ledger.reserveStoryCredit(A, "uid-yeni"), (e) => e.code === "resource-exhausted" && reasonOf(e) === "no-credits");
  assert.deepEqual(s.ledgerTypes().filter((t) => t === "welcome"), ["welcome"], "hediye yalnızca bir kez verilir");
});

test("hak bitince 'no-credits' hatası güncel hak bilgisini de taşır (uygulama ödeme ekranını gösterir)", async () => {
  const s = setup();
  for (let i = 0; i < 3; i++) await s.ledger.reserveStoryCredit(A, "u");
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u"), (e) => {
    assert.equal(reasonOf(e), "no-credits");
    assert.equal(e.details.credits.total, 0);
    assert.equal(e.details.credits.nextMonthlyAt, "2026-12-22T10:00:00.000Z");
    return true;
  });
});

test("tek oturum farklı cihaz kimlikleri deneyerek yeni hesap açamaz (device-mismatch)", async () => {
  const s = setup();
  await s.ledger.getOrCreateAccount(A, "uid1");
  await assert.rejects(s.ledger.getOrCreateAccount(B, "uid1"), (e) => e.code === "permission-denied" && reasonOf(e) === "device-mismatch");
  await assert.rejects(s.ledger.reserveStoryCredit(B, "uid1"), (e) => reasonOf(e) === "device-mismatch");
  assert.equal(s.account(B), undefined, "B hesabı açılmamalı");
});

test("aylık ücretsiz masal: ilk ay yok, 1 ay dolunca 1 tane; kullanınca sonraki aya kadar yok; birikmez", async () => {
  const s = setup({ start: "2026-01-15T09:00:00Z" });
  for (let i = 0; i < 3; i++) await s.ledger.reserveStoryCredit(A, "u"); // hoş geldin bitti

  s.setNow("2026-02-15T08:59:00Z");
  assert.equal((await s.ledger.getOrCreateAccount(A, "u")).total, 0);

  s.setNow("2026-02-15T09:00:00Z");
  const feb = await s.ledger.getOrCreateAccount(A, "u");
  assert.equal(feb.monthlyAvailable, true);
  assert.equal(feb.total, 1);
  const r = await s.ledger.reserveStoryCredit(A, "u");
  assert.equal(r.claim.kind, "monthly");
  assert.equal(r.credits.total, 0);
  assert.equal(r.credits.nextMonthlyAt, "2026-03-15T09:00:00.000Z");
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u"), (e) => reasonOf(e) === "no-credits");

  s.setNow("2026-06-20T00:00:00Z"); // Mart, Nisan, Mayıs kullanılmadı: yine yalnızca 1
  assert.equal((await s.ledger.getOrCreateAccount(A, "u")).total, 1);
});

test("hak ayırma ve iade: başarısız masalda AYNI hak ve günlük sayaçlar geri verilir", async () => {
  const s = setup();
  const r = await s.ledger.reserveStoryCredit(A, "u");
  assert.equal(r.claim.kind, "welcome");
  assert.equal(r.credits.total, 2);
  const day = dayKey(new Date(T("2026-11-22T10:00:00Z")));
  assert.equal(s.db.store.get(`usage/${day}/devices/${A}`).count, 1);
  assert.equal(s.db.store.get(`usage/${day}`).freeCount, 1);

  const back = await s.ledger.refundStoryCredit(A, r.claim);
  assert.equal(back.total, 3);
  assert.equal(s.account().welcomeLeft, 3);
  assert.equal(s.account().generatedCount, 0);
  assert.equal(s.db.store.get(`usage/${day}/devices/${A}`).count, 0);
  assert.equal(s.db.store.get(`usage/${day}`).freeCount, 0);
  assert.deepEqual(s.ledgerTypes(), ["consume", "refund", "welcome"]);
});

test("günlük cihaz freni: hak olsa bile sınır dolunca durur (daily-limit); ertesi gün açılır", async () => {
  const s = setup({ dailyLimit: 2 });
  await s.ledger.reserveStoryCredit(A, "u");
  await s.ledger.reserveStoryCredit(A, "u");
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u"), (e) => reasonOf(e) === "daily-limit");
  assert.equal(s.account().welcomeLeft, 1, "reddedilen istek hak harcamamalı");
  s.setNow("2026-11-23T10:00:00Z");
  assert.equal((await s.ledger.reserveStoryCredit(A, "u")).claim.kind, "welcome");
});

test("genel ücretsiz fren dolunca: ücretsiz hak SİLİNMEZ; satın alınmış hak varsa onunla devam edilir", async () => {
  const s = setup({ globalFree: 1 });
  await s.ledger.getOrCreateAccount(A, "ua"); // uygulama açılışta hesabı açar
  await s.ledger.reserveStoryCredit(B, "ub"); // genel ücretsiz kotayı B doldurdu
  await assert.rejects(s.ledger.reserveStoryCredit(A, "ua"), (e) => reasonOf(e) === "global-limit");
  assert.equal(s.account(A).welcomeLeft, 3);

  await s.ledger.recordPurchase({ accountId: A, uid: "ua", productId: "masal_1", tokenHash: "h1", evaluation: okEval(), allowCreate: true });
  const r = await s.ledger.reserveStoryCredit(A, "ua");
  assert.equal(r.claim.kind, "paid");
  assert.equal(s.account(A).welcomeLeft, 3);
});

test("satın alma: hak bir kez eklenir; aynı jeton tekrar gelirse eklenmez (ağ kopup tekrar denense de)", async () => {
  const s = setup();
  const first = await s.ledger.recordPurchase({ accountId: A, uid: "u", productId: "masal_1", tokenHash: "h1", evaluation: okEval(), allowCreate: true });
  assert.equal(first.alreadyRedeemed, false);
  assert.equal(first.credits.paidCredits, 1);
  assert.equal(first.credits.total, 4);

  const again = await s.ledger.recordPurchase({ accountId: A, uid: "u", productId: "masal_1", tokenHash: "h1", evaluation: okEval(), allowCreate: true });
  assert.equal(again.alreadyRedeemed, true);
  assert.equal(again.credits.paidCredits, 1);
  assert.equal(s.account().paidCredits, 1);
  assert.deepEqual(s.ledgerTypes(), ["purchase", "welcome"]);
});

test("satın alma: başka cihazın jetonu kullanılamaz; Google'da tüketilmiş ama bizde kaydı olmayan jeton reddedilir", async () => {
  const s = setup();
  await s.ledger.recordPurchase({ accountId: A, uid: "ua", productId: "masal_1", tokenHash: "h1", evaluation: okEval(), allowCreate: true });
  await assert.rejects(
    s.ledger.recordPurchase({ accountId: B, uid: "ub", productId: "masal_1", tokenHash: "h1", evaluation: okEval(), allowCreate: true }),
    (e) => reasonOf(e) === "wrong-account"
  );
  await assert.rejects(
    s.ledger.recordPurchase({ accountId: A, uid: "ua", productId: "masal_1", tokenHash: "h2", evaluation: okEval({ consumed: true }), allowCreate: false }),
    (e) => reasonOf(e) === "already-consumed"
  );
  await assert.rejects(
    s.ledger.recordPurchase({ accountId: A, uid: "ua", productId: "bedava_100", tokenHash: "h3", evaluation: okEval(), allowCreate: true }),
    (e) => e.code === "invalid-argument"
  );
  assert.equal(s.account(A).paidCredits, 1);
  assert.equal(s.account(B), undefined);
});

test("satın alma: birden çok adet (quantity) kadar hak; satın alınmış hak varken hesap silinmez (expireAt null)", async () => {
  const s = setup();
  await s.ledger.recordPurchase({ accountId: A, uid: "u", productId: "masal_1", tokenHash: "h1", evaluation: okEval({ quantity: 2 }), allowCreate: true });
  assert.equal(s.account().paidCredits, 2);
  assert.equal(s.account().expireAt, null);
  const p = s.db.store.get("purchases/h1");
  assert.equal(p.accountId, A);
  assert.equal(p.credits, 2);
  assert.equal(p.consumed, false);

  await s.ledger.markConsumed("h1");
  assert.equal(s.db.store.get("purchases/h1").consumed, true);

  await s.ledger.reserveStoryCredit(A, "u"); // hoş geldin
  await s.ledger.reserveStoryCredit(A, "u");
  await s.ledger.reserveStoryCredit(A, "u");
  await s.ledger.reserveStoryCredit(A, "u"); // paid
  await s.ledger.reserveStoryCredit(A, "u"); // paid
  assert.equal(s.account().paidCredits, 0);
  assert.ok(s.account().expireAt && s.account().expireAt.ms > T("2028-11-01T00:00:00Z"), "2 yıl sonra silinecek");
});

test("iade (voided): kullanılmamış satın alınmış hak geri alınır, bir kez; kullanılmışsa hak sıfırın altına düşmez", async () => {
  const s = setup();
  const tokA = "token-A-1234567890";
  const tokB = "token-B-1234567890";
  await s.ledger.recordPurchase({ accountId: A, uid: "ua", productId: "masal_1", tokenHash: purchaseDocId(tokA), evaluation: okEval(), allowCreate: true });
  await s.ledger.recordPurchase({ accountId: B, uid: "ub", productId: "masal_1", tokenHash: purchaseDocId(tokB), evaluation: okEval(), allowCreate: true });
  // B hoş geldin + satın alınan hakkını kullandı.
  for (let i = 0; i < 4; i++) await s.ledger.reserveStoryCredit(B, "ub");
  assert.equal(s.account(B).paidCredits, 0);

  const list = [{ purchaseToken: tokA, voidedTimeMillis: "5" }, { purchaseToken: tokB }, { purchaseToken: "bilinmeyen-jeton-123" }, null];
  assert.equal(await s.ledger.applyVoidedPurchases(list, purchaseDocId), 2);
  assert.equal(s.account(A).paidCredits, 0);
  assert.equal(s.account(A).welcomeLeft, 3, "ücretsiz haklara dokunulmaz");
  assert.equal(s.account(B).paidCredits, 0);
  assert.equal(s.account(A).refundedCount, 1);
  assert.equal(s.db.store.get(`purchases/${purchaseDocId(tokA)}`).voided, true);

  // Aynı liste tekrar gelirse hiçbir şey değişmez.
  assert.equal(await s.ledger.applyVoidedPurchases(list, purchaseDocId), 0);
  assert.equal(s.account(A).refundedCount, 1);
});

test("paketler: her ürün kimliği kendi sayısı kadar hak ekler (1, 5, 10, 30); kayıtta kimlik ve hak sayısı durur", async () => {
  const s = setup();
  let expected = 0;
  for (const [productId, count] of [["masal_1", 1], ["masal_5", 5], ["masal_10", 10], ["masal_30", 30]]) {
    expected += count;
    const r = await s.ledger.recordPurchase({ accountId: A, uid: "u", productId, tokenHash: `h-${productId}`, evaluation: okEval(), allowCreate: true });
    assert.equal(r.credits.paidCredits, expected, productId);
    const p = s.db.store.get(`purchases/h-${productId}`);
    assert.equal(p.productId, productId);
    assert.equal(p.credits, count);
  }
  assert.equal(s.account().paidCredits, 46);
});

test("iade (voided): 30'luk paketten 29 masal kullanıldıysa yalnızca kullanılmamış 1 hak geri alınır; ücretsiz haklara dokunulmaz", async () => {
  const s = setup();
  const tok = "token-pack30-1234567890";
  await s.ledger.recordPurchase({ accountId: A, uid: "u", productId: "masal_30", tokenHash: purchaseDocId(tok), evaluation: okEval(), allowCreate: true });
  // 3 hoş geldin hakkı önce harcanır, sonra satın alınanlardan 29'u (toplam 32 masal). Günlük sınır
  // (cihaz başına 20) yüzünden bu en az iki günde olur: ilk gün 20, ertesi gün 12 masal.
  for (let i = 0; i < 20; i++) await s.ledger.reserveStoryCredit(A, "u");
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u"), (e) => e.code === "resource-exhausted");
  s.setNow("2026-11-23T10:00:00Z");
  for (let i = 0; i < 12; i++) await s.ledger.reserveStoryCredit(A, "u");
  assert.equal(s.account().paidCredits, 1);

  assert.equal(await s.ledger.applyVoidedPurchases([{ purchaseToken: tok }], purchaseDocId), 1);
  assert.equal(s.account().paidCredits, 0, "kalan 1 hak geri alındı; kullanılmış 29 masal geri alınamaz");
  assert.equal(s.db.store.get(`purchases/${purchaseDocId(tok)}`).creditsRemoved, 1);
});

test("satın alma, hiç açılmamış bir cihaz hesabında da çalışır (hesap hoş geldin hakkıyla açılır)", async () => {
  const s = setup();
  const r = await s.ledger.recordPurchase({ accountId: A, uid: "u", productId: "masal_1", tokenHash: "h1", evaluation: okEval(), allowCreate: true });
  assert.equal(r.credits.total, 4);
  assert.equal(s.account().welcomeLeft, 3);
});

// ─── YENİDEN TESLİM (telefona ulaşmayan masal) ───

const ID = "f".repeat(32);

test("aynı istek numarası: ikinci kez hak DÜŞMEZ; günlük sayaç yine artar", async () => {
  const s = setup();
  const first = await s.ledger.reserveStoryCredit(A, "u", ID);
  assert.equal(first.redelivery, null);
  await s.ledger.completeStoryRequest(first.requestKey);
  const again = await s.ledger.reserveStoryCredit(A, "u", ID);
  assert.equal(again.redelivery.previousStatus, "delivered");
  assert.equal(again.credits.total, 2);
  assert.equal(s.account().welcomeLeft, 2);
  assert.equal(s.db.store.get(`usage/2026-11-22/devices/${A}`).count, 2);
  assert.deepEqual(s.ledgerTypes(), ["consume", "redeliver", "welcome"]);
});

test("son hakkı harcayan masal ulaşmadıysa, hak kalmasa da yeniden teslim edilir", async () => {
  const s = setup();
  await s.ledger.reserveStoryCredit(A, "u");
  await s.ledger.reserveStoryCredit(A, "u");
  const last = await s.ledger.reserveStoryCredit(A, "u", ID);
  await s.ledger.completeStoryRequest(last.requestKey);
  const again = await s.ledger.reserveStoryCredit(A, "u", ID);
  assert.equal(again.credits.total, 0);
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u", "e".repeat(32)), (e) => reasonOf(e) === "no-credits");
});

test("en fazla 2 ücretsiz yeniden teslim; üçüncüsünde yeni hak düşer", async () => {
  const s = setup();
  for (let i = 0; i < 3; i++) await s.ledger.completeStoryRequest((await s.ledger.reserveStoryCredit(A, "u", ID)).requestKey);
  assert.equal(s.account().welcomeLeft, 2);
  const fourth = await s.ledger.reserveStoryCredit(A, "u", ID);
  assert.equal(fourth.redelivery, null);
  assert.equal(s.account().welcomeLeft, 1);
});

test("hazırlanırken aynı istek tekrar gelirse 'in-progress'; yarıda kalmış (eski) istek devralınır", async () => {
  const s = setup();
  await s.ledger.reserveStoryCredit(A, "u", ID);
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u", ID), (e) => e.code === "aborted" && reasonOf(e) === "in-progress");
  s.setNow("2026-11-22T10:07:00Z");
  const taken = await s.ledger.reserveStoryCredit(A, "u", ID);
  assert.equal(taken.redelivery.previousStatus, "running");
  assert.equal(s.account().welcomeLeft, 2);
});

test("hakkı iade edilen isteğin numarası yeniden gelirse normal hak düşer", async () => {
  const s = setup();
  const first = await s.ledger.reserveStoryCredit(A, "u", ID);
  await s.ledger.refundStoryCredit(A, first.claim, { requestKey: first.requestKey });
  assert.equal(s.account().welcomeLeft, 3);
  const again = await s.ledger.reserveStoryCredit(A, "u", ID);
  assert.equal(again.redelivery, null);
  assert.equal(s.account().welcomeLeft, 2);
});

test("2 günden eski istek numarası ücretsiz yeniden teslim vermez", async () => {
  const s = setup();
  await s.ledger.completeStoryRequest((await s.ledger.reserveStoryCredit(A, "u", ID)).requestKey);
  s.setNow("2026-11-24T10:00:00Z");
  assert.equal((await s.ledger.reserveStoryCredit(A, "u", ID)).redelivery, null);
});

test("başka cihaz aynı istek numarasıyla bedava masal alamaz", async () => {
  const s = setup();
  await s.ledger.completeStoryRequest((await s.ledger.reserveStoryCredit(A, "u1", ID)).requestKey);
  const other = await s.ledger.reserveStoryCredit(B, "u2", ID);
  assert.equal(other.redelivery, null);
  assert.equal(s.account(B).welcomeLeft, 2);
});

test("istek kaydında masal metni yok; 2 gün sonra silinir", async () => {
  const s = setup();
  const r = await s.ledger.reserveStoryCredit(A, "u", ID);
  const doc = s.db.store.get(`storyRequests/${r.requestKey}`);
  assert.deepEqual(Object.keys(doc).sort(), ["accountId", "claim", "expireAt", "redeliveries", "startedAtMs", "status"]);
  assert.equal(doc.expireAt.ms, T("2026-11-24T10:00:00Z"));
});

test("iadede keepUsage: hak döner, günlük sayaçlar düşmez", async () => {
  const s = setup();
  const r = await s.ledger.reserveStoryCredit(A, "u");
  await s.ledger.refundStoryCredit(A, r.claim, { keepUsage: true });
  assert.equal(s.account().welcomeLeft, 3);
  assert.equal(s.db.store.get(`usage/2026-11-22/devices/${A}`).count, 1);
  assert.equal(s.db.store.get("usage/2026-11-22").freeCount, 1);
});

// ─── İADE KORUMASI: borç ve harcama öncesi kontrol ───

const buy = (s, productId, tokenHash, extra = {}, accountId = A) =>
  s.ledger.recordPurchase({ accountId, uid: "u", productId, tokenHash, evaluation: okEval(extra), allowCreate: true });

test("iade (borç AÇIKKEN): hak zaten HARCANMIŞSA harcanan kısım borç yazılır; sonraki satın alma önce borcu kapatır", async () => {
  const s = setup({ collectRefundDebt: true });
  const tok = "token-borc-1234567890";
  await buy(s, "masal_5", purchaseDocId(tok));
  for (let i = 0; i < 8; i++) await s.ledger.reserveStoryCredit(A, "u"); // 3 hoş geldin + 5 satın alınan
  assert.equal(s.account().paidCredits, 0);

  const stats = {};
  assert.equal(await s.ledger.applyVoidedPurchases([{ purchaseToken: tok }], purchaseDocId, stats), 1);
  assert.deepEqual([stats.removed, stats.unrecovered, stats.owed], [0, 5, 5]);
  assert.equal(s.account().refundDebt, 5);
  const p = s.db.store.get(`purchases/${purchaseDocId(tok)}`);
  assert.deepEqual([p.creditsRemoved, p.creditsOwed], [0, 5]);

  // 1'lik paket tamamen borca gider: hak gelmez.
  const one = await buy(s, "masal_1", "t1");
  assert.equal(one.credits.paidCredits, 0);
  assert.equal(s.account().refundDebt, 4);
  await assert.rejects(s.ledger.reserveStoryCredit(A, "u"), (e) => reasonOf(e) === "no-credits");

  // 5'lik paket: 4'ü borç, 1'i hak.
  const five = await buy(s, "masal_5", "t2");
  assert.equal(five.credits.paidCredits, 1);
  assert.equal(s.account().refundDebt, 0);

  // Borç bitti: sonraki satın alma tam hak verir.
  assert.equal((await buy(s, "masal_10", "t3")).credits.paidCredits, 11);
  const repaid = [...s.db.store.entries()]
    .filter(([k, v]) => k.startsWith(`accounts/${A}/ledger/`) && v.type === "purchase" && v.debtRepaid)
    .map(([, v]) => v.debtRepaid)
    .sort();
  assert.deepEqual(repaid, [1, 4]);
  assert.ok([...s.db.store.values()].some((v) => v.type === "void" && v.owed === 5), "iade kaydında borç görünür");
});

test("iade (borç AÇIKKEN): haklar birbirinin yerine geçer; iki paketten biri iade edilince kalan hak düşer, ikincisi borç olur", async () => {
  const s = setup({ collectRefundDebt: true });
  const [ta, tb] = ["token-A-borc-123456789", "token-B-borc-123456789"];
  await buy(s, "masal_5", purchaseDocId(ta));
  await buy(s, "masal_5", purchaseDocId(tb));
  for (let i = 0; i < 8; i++) await s.ledger.reserveStoryCredit(A, "u"); // 3 hoş geldin + 5 satın alınan
  assert.equal(s.account().paidCredits, 5);

  const first = {};
  await s.ledger.applyVoidedPurchases([{ purchaseToken: ta }], purchaseDocId, first);
  assert.deepEqual([first.removed, first.owed], [5, 0]);
  const second = {};
  await s.ledger.applyVoidedPurchases([{ purchaseToken: tb }], purchaseDocId, second);
  assert.deepEqual([second.removed, second.owed], [0, 5]);
  assert.deepEqual([s.account().paidCredits, s.account().refundDebt, s.account().refundedCount], [0, 5, 2]);
});

test("iade: lisans test satın almasının (test: true) iadesi hiçbir şey kaydetmez; borç açık olsa bile borç yazılmaz", async () => {
  const s = setup({ collectRefundDebt: true });
  const tok = "token-test-1234567890";
  await buy(s, "masal_1", purchaseDocId(tok), { test: true });
  for (let i = 0; i < 4; i++) await s.ledger.reserveStoryCredit(A, "u");
  const stats = {};
  await s.ledger.applyVoidedPurchases([{ purchaseToken: tok }], purchaseDocId, stats);
  assert.deepEqual([stats.unrecovered, stats.owed], [0, 0]);
  assert.equal(s.account().refundDebt, 0, "test siparişi borç bırakmaz");
});

test("iade: borç KAPALIYKEN (varsayılan) harcanmış hak yalnızca KAYDEDİLİR; hesaba borç yazılmaz, sonraki satın alma tam hak verir", async () => {
  const s = setup();
  const tok = "token-kayit-1234567890";
  await buy(s, "masal_5", purchaseDocId(tok));
  for (let i = 0; i < 8; i++) await s.ledger.reserveStoryCredit(A, "u"); // 3 hoş geldin + 5 satın alınan

  const stats = {};
  assert.equal(await s.ledger.applyVoidedPurchases([{ purchaseToken: tok }], purchaseDocId, stats), 1);
  assert.deepEqual([stats.removed, stats.unrecovered, stats.owed], [0, 5, 0]);
  const p = s.db.store.get(`purchases/${purchaseDocId(tok)}`);
  assert.deepEqual([p.voided, p.creditsRemoved, p.creditsUnrecovered, p.creditsOwed], [true, 0, 5, 0]);
  const voidEntry = [...s.db.store.values()].find((v) => v.type === "void");
  assert.equal(voidEntry.unrecovered, 5, "iade hareketinde harcanan hak görünür");
  assert.equal(voidEntry.owed, undefined);
  assert.equal(s.account().refundDebt, 0);
  assert.equal(s.account().refundedCount, 1, "iade sayılır");

  assert.equal((await buy(s, "masal_1", "t1")).credits.paidCredits, 1, "sonraki satın almadan kesinti yok");
});

test("satın alma hesaba son satın alma zamanını yazar; borcu olmayan hesapta yeni hak aynen eklenir", async () => {
  const s = setup();
  await buy(s, "masal_1", "h1");
  assert.equal(s.account().lastPurchaseAtMs, T("2026-11-22T10:00:00Z"));
  assert.equal(s.account().refundDebt, 0);
  s.setNow("2026-11-25T10:00:00Z");
  await buy(s, "masal_5", "h2");
  assert.equal(s.account().lastPurchaseAtMs, T("2026-11-25T10:00:00Z"));
  assert.equal(s.account().paidCredits, 6);
});

test("needsRefundCheck: yalnızca satın alınmış hak harcanacaksa VE satın alma yakınsa true", async () => {
  const s = setup();
  assert.equal(await s.ledger.needsRefundCheck(A), false, "hesap yok");
  await s.ledger.getOrCreateAccount(A, "u");
  assert.equal(await s.ledger.needsRefundCheck(A), false, "hoş geldin hakkı önce harcanır");
  await buy(s, "masal_1", "h1");
  assert.equal(await s.ledger.needsRefundCheck(A), false, "satın alınmış hak henüz sırada değil");
  for (let i = 0; i < 3; i++) await s.ledger.reserveStoryCredit(A, "u");
  assert.equal(await s.ledger.needsRefundCheck(A), true, "sıradaki hak satın alınmış ve yeni");

  s.setNow("2026-11-24T09:00:00Z"); // 2 gün 23 saat sonra
  assert.equal(await s.ledger.needsRefundCheck(A), true);
  s.setNow("2026-11-25T10:00:01Z"); // 3 günü geçti
  assert.equal(await s.ledger.needsRefundCheck(A), false, "eski satın alma: zamanlanmış kontrol yeter");
});

test("needsRefundCheck: satın alma zamanı kayıtlı olmayan eski hesapta güvenli tarafta kalır (kontrol yapılır)", async () => {
  const s = setup();
  s.db.store.set(`accounts/${B}`, {
    createdAtMs: T("2026-11-22T10:00:00Z"),
    welcomeLeft: 0,
    paidCredits: 2,
    monthlyClaimedPeriod: 0,
    generatedCount: 3,
    refundedCount: 0,
  });
  assert.equal(await s.ledger.needsRefundCheck(B), true);
});
