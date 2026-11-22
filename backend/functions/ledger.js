// Masal haklarının Firestore'daki kaydı. Her değişiklik bir TRANSACTION içinde yapılır: aynı anda gelen
// iki istek (ör. iki sekmede aynı anda "masal yaz") aynı hakkı iki kez harcayamaz, aynı satın alma iki
// kez hak olarak eklenemez.
//
// Veri modeli
//   accounts/{hesap}            Cihaz hesabı: hoş geldin hakkı, satın alınan haklar, aylık hak dönemi.
//   accounts/{hesap}/ledger/{id} Hareket kaydı (hediye, harcama, iade, satın alma, geri alma). Destek için.
//   purchases/{jeton-hash}      Google Play satın alması: bir jeton yalnızca BİR kez hak olarak eklenir.
//   uidBindings/{uid}           Anonim oturum → hesap bağı: tek bir oturum farklı cihaz kimlikleri
//                               deneyerek yeni hesaplar açamaz.
//   usage/{gün}, usage/{gün}/devices/{hesap}   Günlük sayaçlar (kötüye kullanım freni).
//
// Hesap numarası cihaz kimliğinden türetilir (identity.js). `db`, `now` ve `ts` dışarıdan verilir;
// testlerde sahte bir veritabanı kullanılır (test/ledger.test.js).

const crypto = require("node:crypto");
const { HttpsError } = require("firebase-functions/v2/https");
const credits = require("./credits");

const DAY_MS = 24 * 60 * 60 * 1000;
// Satın alınmış hakkı olmayan ve 2 yıl hiç kullanılmayan hesaplar silinir (KVKK: gereğinden uzun
// saklamamak). Satın alınmış, kullanılmamış hakkı olan hesap SİLİNMEZ.
const ACCOUNT_RETENTION_DAYS = 730;
const LEDGER_RETENTION_DAYS = 730;
const PURCHASE_RETENTION_DAYS = 730;
const BINDING_RETENTION_DAYS = 400;
const USAGE_RETENTION_DAYS = 8;

function createLedger({
  db,
  now = () => Date.now(),
  ts = (ms) => ms,
  dayKey,
  dailyLimitPerDevice,
  globalFreeLimit,
  globalPaidLimit,
}) {
  const accountRef = (id) => db.doc(`accounts/${id}`);
  const bindingRef = (uid) => db.doc(`uidBindings/${uid}`);
  const purchaseRef = (hash) => db.doc(`purchases/${hash}`);
  const ledgerRef = (id) => db.doc(`accounts/${id}/ledger/${crypto.randomUUID()}`);
  const deviceDayRef = (day, id) => db.doc(`usage/${day}/devices/${id}`);
  const globalDayRef = (day) => db.doc(`usage/${day}`);

  const expireIn = (nowMs, days) => ts(nowMs + days * DAY_MS);

  /** Firestore'daki belgeden hesap nesnesi (eksik alanlar güvenli varsayılanlarla). */
  function readAccount(snap, nowMs) {
    if (!snap.exists) return null;
    const d = snap.data();
    return {
      createdAtMs: Number.isFinite(d.createdAtMs) ? d.createdAtMs : nowMs,
      welcomeLeft: Number.isInteger(d.welcomeLeft) ? d.welcomeLeft : 0,
      paidCredits: Number.isInteger(d.paidCredits) ? d.paidCredits : 0,
      monthlyClaimedPeriod: Number.isInteger(d.monthlyClaimedPeriod) ? d.monthlyClaimedPeriod : 0,
      generatedCount: Number.isInteger(d.generatedCount) ? d.generatedCount : 0,
      refundedCount: Number.isInteger(d.refundedCount) ? d.refundedCount : 0,
      lastSeenAtMs: Number.isFinite(d.lastSeenAtMs) ? d.lastSeenAtMs : 0,
    };
  }

  /** Hesap yazılırken eklenen ortak alanlar (son görülme ve silinme tarihi). */
  function accountMeta(account, nowMs) {
    return {
      lastSeenAtMs: nowMs,
      updatedAt: ts(nowMs),
      // Satın alınmış hak varken null: TTL ilkesi zaman damgası olmayan belgeyi silmez.
      expireAt: account.paidCredits > 0 ? null : expireIn(nowMs, ACCOUNT_RETENTION_DAYS),
    };
  }

  function newAccountDoc(nowMs) {
    const account = credits.newAccount(nowMs);
    return { account, doc: { ...account, createdAt: ts(nowMs), ...accountMeta(account, nowMs) } };
  }

  function ledgerEntry(nowMs, entry) {
    return { ...entry, at: ts(nowMs), expireAt: expireIn(nowMs, LEDGER_RETENTION_DAYS) };
  }

  /** Oturum başka bir cihaz hesabına bağlıysa reddeder. Bağ yoksa yazılacak belgeyi döner. */
  function checkBinding(bindingSnap, accountId, nowMs) {
    if (bindingSnap.exists) {
      if (bindingSnap.data().accountId !== accountId) {
        throw new HttpsError("permission-denied", "Cihaz doğrulanamadı. Uygulamayı kapatıp yeniden aç.", {
          reason: "device-mismatch",
        });
      }
      return null;
    }
    return { accountId, createdAt: ts(nowMs), expireAt: expireIn(nowMs, BINDING_RETENTION_DAYS) };
  }

  /**
   * Hesabın hak durumunu döner; hesap yoksa açar (ilk açılışta 3 hoş geldin hakkı). Aylık hak
   * dönemleri hesabın açıldığı andan sayılır.
   */
  async function getOrCreateAccount(accountId, uid) {
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const [bindingSnap, accountSnap] = await Promise.all([tx.get(bindingRef(uid)), tx.get(accountRef(accountId))]);
      const binding = checkBinding(bindingSnap, accountId, nowMs);

      let account = readAccount(accountSnap, nowMs);
      if (!account) {
        const created = newAccountDoc(nowMs);
        account = created.account;
        tx.set(accountRef(accountId), created.doc);
        tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "welcome", delta: credits.WELCOME_CREDITS }));
      } else if (nowMs - account.lastSeenAtMs > DAY_MS) {
        // Günde en fazla bir kez "son görülme" güncellenir (silinme tarihi ileri alınır).
        tx.set(accountRef(accountId), accountMeta(account, nowMs), { merge: true });
      }
      if (binding) tx.set(bindingRef(uid), binding);
      return credits.publicCredits(credits.creditState(account, nowMs));
    });
  }

  /**
   * Bir masal için hak ayırır (harcar). Hak yoksa, günlük cihaz sınırı ya da genel acil fren
   * dolduysa HttpsError fırlatır (details.reason ile). Masal üretilemezse `refundStoryCredit(claim)`.
   */
  async function reserveStoryCredit(accountId, uid) {
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const day = dayKey(new Date(nowMs));
      const [bindingSnap, accountSnap, deviceSnap, globalSnap] = await Promise.all([
        tx.get(bindingRef(uid)),
        tx.get(accountRef(accountId)),
        tx.get(deviceDayRef(day, accountId)),
        tx.get(globalDayRef(day)),
      ]);
      const binding = checkBinding(bindingSnap, accountId, nowMs);

      let account = readAccount(accountSnap, nowMs);
      let created = null;
      if (!account) {
        created = newAccountDoc(nowMs);
        account = created.account;
      }
      const state = credits.creditState(account, nowMs);
      let kind = credits.chooseCredit(state);
      if (kind === null) {
        throw new HttpsError("resource-exhausted", "Masal hakkın kalmadı.", {
          reason: "no-credits",
          credits: credits.publicCredits(state),
        });
      }

      const deviceCount = deviceSnap.exists ? deviceSnap.data().count || 0 : 0;
      if (deviceCount >= dailyLimitPerDevice) {
        throw new HttpsError(
          "resource-exhausted",
          `Bugün çok masal yazdık (${dailyLimitPerDevice} masal). Yarın yeni masallar seni bekliyor!`,
          { reason: "daily-limit" }
        );
      }

      const global = globalSnap.exists ? globalSnap.data() : {};
      const freeCount = global.freeCount || 0;
      const paidCount = global.paidCount || 0;
      if (kind !== "paid" && freeCount >= globalFreeLimit) {
        // Ücretsiz masalların günlük genel freni doldu. Satın alınmış hakkı varsa onunla devam edilir
        // (ücretsiz hakkı silinmez, yarın kullanılır); yoksa yarın denemesi istenir.
        if (state.paidCredits > 0) {
          kind = "paid";
        } else {
          throw new HttpsError(
            "resource-exhausted",
            "Masal ustamız bugün çok yoruldu. Ücretsiz masal hakkın duruyor; yarın tekrar dene.",
            { reason: "global-limit" }
          );
        }
      }
      if (kind === "paid" && paidCount >= globalPaidLimit) {
        throw new HttpsError("resource-exhausted", "Masal ustamız bugün çok yoruldu, lütfen yarın tekrar dene.", {
          reason: "global-limit",
        });
      }

      const { update, claim } = credits.consumeCredit(account, kind, nowMs);
      const after = { ...account, ...update };
      const usageExpire = expireIn(nowMs, USAGE_RETENTION_DAYS);

      if (created) {
        tx.set(accountRef(accountId), { ...created.doc, ...update, ...accountMeta(after, nowMs) });
        tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "welcome", delta: credits.WELCOME_CREDITS }));
      } else {
        tx.set(accountRef(accountId), { ...update, ...accountMeta(after, nowMs) }, { merge: true });
      }
      if (binding) tx.set(bindingRef(uid), binding);
      tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "consume", kind, delta: -1 }));
      tx.set(deviceDayRef(day, accountId), { count: deviceCount + 1, expireAt: usageExpire }, { merge: true });
      tx.set(
        globalDayRef(day),
        kind === "paid" ? { paidCount: paidCount + 1, expireAt: usageExpire } : { freeCount: freeCount + 1, expireAt: usageExpire },
        { merge: true }
      );

      return {
        claim: { ...claim, day },
        credits: credits.publicCredits(credits.creditState(after, nowMs)),
      };
    });
  }

  /** Masal üretilemediyse ayrılan hakkı ve günlük sayaçları geri verir. Hak durumunu döner. */
  async function refundStoryCredit(accountId, claim) {
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const [accountSnap, deviceSnap, globalSnap] = await Promise.all([
        tx.get(accountRef(accountId)),
        tx.get(deviceDayRef(claim.day, accountId)),
        tx.get(globalDayRef(claim.day)),
      ]);
      const account = readAccount(accountSnap, nowMs);
      if (!account) return null;
      const update = credits.refundCredit(account, claim);
      const after = { ...account, ...update };
      tx.set(accountRef(accountId), { ...update, ...accountMeta(after, nowMs) }, { merge: true });
      tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "refund", kind: claim.kind, delta: 1 }));
      if (deviceSnap.exists) {
        tx.set(deviceDayRef(claim.day, accountId), { count: Math.max(0, (deviceSnap.data().count || 0) - 1) }, { merge: true });
      }
      if (globalSnap.exists) {
        const field = claim.kind === "paid" ? "paidCount" : "freeCount";
        tx.set(globalDayRef(claim.day), { [field]: Math.max(0, (globalSnap.data()[field] || 0) - 1) }, { merge: true });
      }
      return credits.publicCredits(credits.creditState(after, nowMs));
    });
  }

  /**
   * Doğrulanmış bir Google Play satın almasını hak olarak ekler. Aynı jeton ikinci kez gelirse
   * hak EKLENMEZ (alreadyRedeemed). [allowCreate] false ise (Google ürünü zaten tüketilmiş
   * gösteriyorsa) yalnızca daha önce bizde kaydı olan jeton kabul edilir.
   */
  async function recordPurchase({ accountId, uid, productId, tokenHash, evaluation, allowCreate }) {
    const perUnit = credits.PRODUCTS[productId];
    if (!perUnit) throw new HttpsError("invalid-argument", "Bilinmeyen ürün.");
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const [purchaseSnap, bindingSnap, accountSnap] = await Promise.all([
        tx.get(purchaseRef(tokenHash)),
        tx.get(bindingRef(uid)),
        tx.get(accountRef(accountId)),
      ]);

      if (purchaseSnap.exists) {
        const p = purchaseSnap.data();
        if (p.accountId !== accountId) {
          throw new HttpsError("permission-denied", "Bu satın alma başka bir cihaza ait.", { reason: "wrong-account" });
        }
        const account = readAccount(accountSnap, nowMs) || credits.newAccount(nowMs);
        return {
          alreadyRedeemed: true,
          consumed: p.consumed === true,
          credits: credits.publicCredits(credits.creditState(account, nowMs)),
        };
      }
      if (!allowCreate) {
        throw new HttpsError("failed-precondition", "Bu satın alma daha önce kullanılmış.", { reason: "already-consumed" });
      }

      const binding = checkBinding(bindingSnap, accountId, nowMs);
      let account = readAccount(accountSnap, nowMs);
      let created = null;
      if (!account) {
        created = newAccountDoc(nowMs);
        account = created.account;
      }
      const added = perUnit * evaluation.quantity;
      const after = { ...account, paidCredits: Math.max(0, account.paidCredits) + added };

      tx.set(purchaseRef(tokenHash), {
        accountId,
        productId,
        orderId: evaluation.orderId || "",
        quantity: evaluation.quantity,
        credits: added,
        test: evaluation.test === true,
        purchaseTimeMs: evaluation.purchaseTimeMs || null,
        redeemedAt: ts(nowMs),
        consumed: false,
        voided: false,
        expireAt: expireIn(nowMs, PURCHASE_RETENTION_DAYS),
      });
      if (created) {
        tx.set(accountRef(accountId), { ...created.doc, paidCredits: after.paidCredits, ...accountMeta(after, nowMs) });
        tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "welcome", delta: credits.WELCOME_CREDITS }));
      } else {
        tx.set(accountRef(accountId), { paidCredits: after.paidCredits, ...accountMeta(after, nowMs) }, { merge: true });
      }
      if (binding) tx.set(bindingRef(uid), binding);
      tx.set(
        ledgerRef(accountId),
        ledgerEntry(nowMs, { type: "purchase", productId, delta: added, orderId: evaluation.orderId || "", test: evaluation.test === true })
      );
      return {
        alreadyRedeemed: false,
        consumed: false,
        credits: credits.publicCredits(credits.creditState(after, nowMs)),
      };
    });
  }

  /** Google'da tüketildiği doğrulanan satın almayı işaretler. */
  async function markConsumed(tokenHash) {
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(purchaseRef(tokenHash));
      if (snap.exists) tx.set(purchaseRef(tokenHash), { consumed: true }, { merge: true });
    });
  }

  /**
   * Google'ın iade/iptal listesini uygular: o satın almadan gelen hak hâlâ KULLANILMAMIŞSA geri alınır
   * (hak sıfırın altına düşmez; zaten kullanılmış masal geri alınamaz). Aynı iade iki kez uygulanmaz.
   * Uygulanan iade sayısını döner.
   */
  async function applyVoidedPurchases(voidedList, hashToken) {
    let applied = 0;
    for (const v of voidedList) {
      if (!v || typeof v.purchaseToken !== "string") continue;
      const hash = hashToken(v.purchaseToken);
      const did = await db.runTransaction(async (tx) => {
        const nowMs = now();
        const pSnap = await tx.get(purchaseRef(hash));
        if (!pSnap.exists || pSnap.data().voided === true) return false;
        const p = pSnap.data();
        const aSnap = await tx.get(accountRef(p.accountId));
        const account = readAccount(aSnap, nowMs);
        const removed = account ? Math.min(Math.max(0, account.paidCredits), p.credits || 0) : 0;
        tx.set(purchaseRef(hash), { voided: true, voidedAtMs: Number(v.voidedTimeMillis) || nowMs, creditsRemoved: removed }, { merge: true });
        if (account) {
          const after = { ...account, paidCredits: Math.max(0, account.paidCredits) - removed, refundedCount: account.refundedCount + 1 };
          tx.set(
            accountRef(p.accountId),
            { paidCredits: after.paidCredits, refundedCount: after.refundedCount, ...accountMeta(after, nowMs) },
            { merge: true }
          );
          tx.set(ledgerRef(p.accountId), ledgerEntry(nowMs, { type: "void", delta: -removed, orderId: p.orderId || "" }));
        }
        return true;
      });
      if (did) applied++;
    }
    return applied;
  }

  return { getOrCreateAccount, reserveStoryCredit, refundStoryCredit, recordPurchase, markConsumed, applyVoidedPurchases };
}

module.exports = { createLedger, ACCOUNT_RETENTION_DAYS };
