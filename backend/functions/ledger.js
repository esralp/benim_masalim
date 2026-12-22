// Masal haklarının Firestore'daki kaydı. Her değişiklik bir TRANSACTION içinde yapılır: aynı anda gelen
// iki istek (ör. iki sekmede aynı anda "masal yaz") aynı hakkı iki kez harcayamaz, aynı satın alma iki
// kez hak olarak eklenemez.
//
// Veri modeli
//   accounts/{hesap}            Cihaz hesabı: hoş geldin hakkı, satın alınan haklar, aylık hak dönemi.
//   accounts/{hesap}/ledger/{id} Hareket kaydı (hediye, harcama, iade, satın alma, geri alma). Destek için.
//   purchases/{jeton-hash}      Google Play ya da App Store satın alması: bir jeton/işlem numarası yalnızca
//                               BİR kez hak olarak eklenir.
//   uidBindings/{uid}           Anonim oturum → hesap bağı: tek bir oturum farklı cihaz kimlikleri
//                               deneyerek yeni hesaplar açamaz.
//   usage/{gün}, usage/{gün}/devices/{hesap}   Günlük sayaçlar (kötüye kullanım freni).
//   storyRequests/{hesap+istek-hash}  Masal isteğinin durumu: hangi hak kullanıldı, bitti mi; resimli
//                               masalda hangi sayfanın resminin çizildiği ve 1. resmin parmak izi. MASAL
//                               METNİ ve RESİM YOK. Telefona ulaşmayan masal için aynı istek numarası
//                               tekrar gelince ikinci kez hak düşülmez.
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
// Masal isteği kaydı bu kadar saklanır; yeniden teslim yalnızca bu süre içinde ücretsizdir.
const REQUEST_RETENTION_DAYS = 2;
// "Hazırlanıyor" görünen bir istek bundan eskiyse yarıda kalmıştır (fonksiyon en çok 300 sn çalışır).
const REQUEST_STALE_MS = 6 * 60 * 1000;
// Aynı hakla, ilk denemeden sonra en fazla kaç kez daha masal yazdırılabilir. Kopan bağlantı için
// yeterli; aynı istek numarasını tekrar tekrar göndererek bedava masal almayı sınırlar.
const MAX_FREE_REDELIVERIES = 2;
// Bir sayfanın resmi en fazla kaç kez istenebilir (cevap yolda kaybolursa tekrar istenir). Her istek
// fal.ai ücreti demektir; bu sınır bir masalın resim masrafını sınırlar.
const MAX_PAGE_CALLS = 3;
// "Çiziliyor" görünen sayfa bundan eskiyse yarıda kalmıştır (fonksiyon en çok 300 sn çalışır).
const PAGE_STALE_MS = 6 * 60 * 1000;
// Satın almadan sonra bu süre boyunca iade ihtimali yüksektir (Google kullanıcıya 48 saat iade süresi tanır; pay
// bırakıldı). Bu süre içindeki bir satın alma yüzünden paralı hak harcanacaksa, hak ayrılmadan hemen önce Google'ın
// iade listesine bakılır (needsRefundCheck ve refunds.js).
const REFUND_WATCH_MS = 3 * DAY_MS;

function createLedger({
  db,
  now = () => Date.now(),
  ts = (ms) => ms,
  dayKey,
  dailyLimitPerDevice,
  globalFreeLimit,
  globalPaidLimit,
  // Hakkı harcandıktan sonra iade edilen satın almanın harcanan kısmı hesaba BORÇ yazılsın mı (applyVoidedPurchases)?
  // Varsayılan KAPALI: bu, bir sonraki satın almadan kesinti demektir ve Kullanım Koşulları'nda açıkça yazılı olmadan
  // açılmamalı (bkz. docs/odeme-sistemi.md). Kapalıyken harcanan hak yine kaydedilir ve günlüğe uyarı düşer.
  collectRefundDebt = false,
}) {
  const accountRef = (id) => db.doc(`accounts/${id}`);
  const bindingRef = (uid) => db.doc(`uidBindings/${uid}`);
  const purchaseRef = (hash) => db.doc(`purchases/${hash}`);
  const ledgerRef = (id) => db.doc(`accounts/${id}/ledger/${crypto.randomUUID()}`);
  const deviceDayRef = (day, id) => db.doc(`usage/${day}/devices/${id}`);
  const globalDayRef = (day) => db.doc(`usage/${day}`);
  const requestRef = (key) => db.doc(`storyRequests/${key}`);
  const requestKeyFor = (accountId, requestId) =>
    crypto.createHash("sha256").update(`${accountId}:${requestId}`).digest("hex");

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
      refundDebt: Number.isInteger(d.refundDebt) && d.refundDebt > 0 ? d.refundDebt : 0,
      lastPurchaseAtMs: Number.isFinite(d.lastPurchaseAtMs) ? d.lastPurchaseAtMs : 0,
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
        throw new HttpsError("permission-denied", "Cihaz doğrulanamadı. Uygulamayı kapatıp yeniden açın.", {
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
   * Bu istek numarası için daha önce hak ayrılmış ve hâlâ geçerliyse o kaydı döner (yeniden teslim).
   * İstek şu an hazırlanıyorsa hata fırlatır: aynı masal iki kez üretilmesin.
   */
  function redeliveryOf(snap, nowMs) {
    if (!snap?.exists) return null;
    const prior = snap.data();
    if (prior.status === "refunded" || nowMs - prior.startedAtMs >= REQUEST_RETENTION_DAYS * DAY_MS) return null;
    // Resim istenmişse masal telefona ulaşmıştır (resim bileti yalnızca masal cevabında gelir): aynı
    // numarayla yeni bir masal yeni hak ister.
    if (prior.pages) return null;
    if (prior.status === "running" && nowMs - prior.startedAtMs < REQUEST_STALE_MS) {
      throw new HttpsError("aborted", "Masalınız hâlâ hazırlanıyor. Biraz bekleyip tekrar deneyin.", { reason: "in-progress" });
    }
    return (prior.redeliveries || 0) < MAX_FREE_REDELIVERIES ? prior : null;
  }

  /**
   * Bir masal için hak ayırır (harcar). Hak yoksa, günlük cihaz sınırı ya da genel acil fren
   * dolduysa HttpsError fırlatır (details.reason ile). Masal teslim edilince `completeStoryRequest`,
   * üretilemezse `refundStoryCredit` (yeniden teslimde `releaseRedelivery`).
   *
   * [requestId] uygulamanın ürettiği istek numarasıdır. Aynı numara tekrar gelirse (bağlantı koptu,
   * uygulama kapandı) yeni hak DÜŞMEZ; günlük sayaçlar yine artar (yapay zekâ yeniden çalışır).
   */
  async function reserveStoryCredit(accountId, uid, requestId = null) {
    const requestKey = requestId ? requestKeyFor(accountId, requestId) : null;
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const day = dayKey(new Date(nowMs));
      const [bindingSnap, accountSnap, deviceSnap, globalSnap, requestSnap] = await Promise.all([
        tx.get(bindingRef(uid)),
        tx.get(accountRef(accountId)),
        tx.get(deviceDayRef(day, accountId)),
        tx.get(globalDayRef(day)),
        requestKey ? tx.get(requestRef(requestKey)) : null,
      ]);
      const binding = checkBinding(bindingSnap, accountId, nowMs);

      let account = readAccount(accountSnap, nowMs);
      let created = null;
      if (!account) {
        created = newAccountDoc(nowMs);
        account = created.account;
      }
      const reuse = redeliveryOf(requestSnap, nowMs);
      const state = credits.creditState(account, nowMs);
      let kind = reuse ? reuse.claim.kind : credits.chooseCredit(state);
      if (kind === null) {
        throw new HttpsError("resource-exhausted", "Masal hakkınız kalmadı.", {
          reason: "no-credits",
          credits: credits.publicCredits(state),
        });
      }

      const deviceCount = deviceSnap.exists ? deviceSnap.data().count || 0 : 0;
      if (deviceCount >= dailyLimitPerDevice) {
        throw new HttpsError(
          "resource-exhausted",
          `Bugün çok masal yazdık (${dailyLimitPerDevice} masal). Yarın yeni masallar sizi bekliyor!`,
          { reason: "daily-limit" }
        );
      }

      const global = globalSnap.exists ? globalSnap.data() : {};
      const freeCount = global.freeCount || 0;
      const paidCount = global.paidCount || 0;
      if (kind !== "paid" && freeCount >= globalFreeLimit) {
        // Ücretsiz masalların günlük genel freni doldu. Satın alınmış hakkı varsa onunla devam edilir
        // (ücretsiz hakkı silinmez, yarın kullanılır); yoksa yarın denemesi istenir.
        // (Yeniden teslimde yeni hak harcanmadığı için ücretliye geçilmez.)
        if (!reuse && state.paidCredits > 0) {
          kind = "paid";
        } else {
          throw new HttpsError(
            "resource-exhausted",
            "Masal ustamız bugün çok yoruldu. Ücretsiz masal hakkınız duruyor; yarın tekrar deneyin.",
            { reason: "global-limit" }
          );
        }
      }
      if (kind === "paid" && paidCount >= globalPaidLimit) {
        throw new HttpsError("resource-exhausted", "Masal ustamız bugün çok yoruldu, lütfen yarın tekrar deneyin.", {
          reason: "global-limit",
        });
      }

      let update = {};
      let claim;
      if (reuse) {
        const { day: _previousDay, ...previousClaim } = reuse.claim;
        claim = previousClaim;
      } else {
        ({ update, claim } = credits.consumeCredit(account, kind, nowMs));
      }
      const after = { ...account, ...update };
      const usageExpire = expireIn(nowMs, USAGE_RETENTION_DAYS);

      if (created) {
        tx.set(accountRef(accountId), { ...created.doc, ...update, ...accountMeta(after, nowMs) });
        tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "welcome", delta: credits.WELCOME_CREDITS }));
      } else {
        tx.set(accountRef(accountId), { ...update, ...accountMeta(after, nowMs) }, { merge: true });
      }
      if (binding) tx.set(bindingRef(uid), binding);
      tx.set(
        ledgerRef(accountId),
        ledgerEntry(nowMs, reuse ? { type: "redeliver", kind, delta: 0 } : { type: "consume", kind, delta: -1 })
      );
      if (requestKey) {
        tx.set(requestRef(requestKey), {
          accountId,
          status: "running",
          claim: { ...claim, day },
          startedAtMs: nowMs,
          redeliveries: reuse ? (reuse.redeliveries || 0) + 1 : 0,
          expireAt: expireIn(nowMs, REQUEST_RETENTION_DAYS),
        });
      }
      tx.set(deviceDayRef(day, accountId), { count: deviceCount + 1, expireAt: usageExpire }, { merge: true });
      tx.set(
        globalDayRef(day),
        kind === "paid" ? { paidCount: paidCount + 1, expireAt: usageExpire } : { freeCount: freeCount + 1, expireAt: usageExpire },
        { merge: true }
      );

      return {
        claim: { ...claim, day },
        credits: credits.publicCredits(credits.creditState(after, nowMs)),
        requestKey,
        // Bu teslimin kimliği: resim bileti yalnızca verildiği teslimde geçerlidir.
        delivery: nowMs,
        // Yeniden teslimse önceki durum: başarısızlıkta ne yapılacağını belirler (releaseRedelivery).
        redelivery: reuse ? { previousStatus: reuse.status, previousRedeliveries: reuse.redeliveries || 0 } : null,
      };
    });
  }

  /** Masal telefona gönderildi (hak harcanmış kalır). */
  async function completeStoryRequest(requestKey) {
    await db.runTransaction(async (tx) => {
      tx.set(requestRef(requestKey), { status: "delivered" }, { merge: true });
    });
  }

  const expired = () =>
    new HttpsError("failed-precondition", "Bu masalın resim süresi doldu.", { reason: "expired" });

  /** Bilete ait istek kaydı; yoksa, süresi dolduysa ya da masal yeniden teslim edildiyse hata. */
  function requestOfTicket(snap, accountId, delivery, nowMs) {
    if (!snap.exists) throw expired();
    const data = snap.data();
    if (data.accountId !== accountId) {
      throw new HttpsError("permission-denied", "Cihaz doğrulanamadı.", { reason: "wrong-account" });
    }
    if (data.startedAtMs !== delivery || nowMs - data.startedAtMs >= REQUEST_RETENTION_DAYS * DAY_MS) throw expired();
    return data;
  }

  /**
   * Bir sayfanın resmi çizilmeden ÖNCE: izin var mı? Dönen `action`: "draw" (çiz), "failed" (bu sayfa
   * daha önce kesin olarak başarısız oldu; `reason`) ya da "exhausted" (istek sınırı doldu). Sayfa şu an
   * çiziliyorsa hata fırlatır. [page] 0 karakter kartıdır. [referenceHash]: uygulamanın geri gönderdiği
   * referans resmin (kart ya da 1. sayfa) parmak izi; sunucunun gönderdiği resimle aynı olmalı.
   */
  async function beginPageDraw({ accountId, requestKey, delivery, page, referenceHash = null }) {
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const snap = await tx.get(requestRef(requestKey));
      const data = requestOfTicket(snap, accountId, delivery, nowMs);
      const state = data.pages?.[page];
      if (state?.status === "failed") {
        return { action: "failed", reason: state.reason, creditRefunded: data.imagesRefunded === true };
      }
      if (state?.status === "drawing" && nowMs - state.startedAtMs < PAGE_STALE_MS) {
        throw new HttpsError("aborted", "Bu resim hâlâ çiziliyor.", { reason: "in-progress" });
      }
      if ((state?.calls || 0) >= MAX_PAGE_CALLS) {
        return { action: "exhausted", creditRefunded: data.imagesRefunded === true };
      }
      if ((page > 1 || referenceHash) && (!data.referenceHash || data.referenceHash !== referenceHash)) {
        throw new HttpsError("failed-precondition", "İlk resim doğrulanamadı.", { reason: "reference-mismatch" });
      }
      // `served`: bu sayfanın resmi telefona daha önce gönderildi; yeniden çizim başarısız olsa da iade yok.
      const served = state?.served === true || state?.status === "done";
      const next = { status: "drawing", calls: (state?.calls || 0) + 1, startedAtMs: nowMs, ...(served ? { served } : {}) };
      tx.set(requestRef(requestKey), { pages: { ...data.pages, [page]: next } }, { merge: true });
      return { action: "draw" };
    });
  }

  /**
   * Çizim bitti. [reason] null ise resim gönderiliyor. İlk KESİN başarısızlıkta masal hakkı aynı
   * transaction'da BİR kez geri verilir (günlük sayaç denemeyi saymaya devam eder: ücret oluştu).
   * Telefona daha önce gönderilmiş bir resmin yeniden çizimi başarısız olursa iade YOKTUR (yoksa
   * resimlerin hepsini alıp birini yeniden isteyerek hak geri kazanılabilirdi).
   * [imageHash]: sonraki sayfaların referansı olacak resmin parmak izi.
   */
  async function finishPageDraw({ accountId, requestKey, delivery, page, reason = null, imageHash = null }) {
    return db.runTransaction(async (tx) => {
      const nowMs = now();
      const [snap, accountSnap] = await Promise.all([tx.get(requestRef(requestKey)), tx.get(accountRef(accountId))]);
      const data = snap.exists ? snap.data() : null;
      // Bu sırada masal yeniden teslim edildiyse eski çizimin sonucu kayda işlenmez.
      if (!data || data.accountId !== accountId || data.startedAtMs !== delivery) {
        return { creditRefunded: false, credits: null };
      }
      const pageState = { ...data.pages?.[page], status: reason ? "failed" : "done", ...(reason ? { reason } : {}) };
      const update = { pages: { ...data.pages, [page]: pageState } };
      if (!reason) {
        // Karakter kartı masalın resmi sayılmaz: yalnızca kart gitmişse eksik sayfa hâlâ iade edilir.
        if (page > 0) update.served = true;
        if (imageHash) update.referenceHash = imageHash;
      }

      let creditRefunded = data.imagesRefunded === true;
      let credit = null;
      const account = readAccount(accountSnap, nowMs);
      // Karakter kartı masalın resmi sayılmaz: hiçbir sayfa gitmediyse kart için iade sürer.
      const delivered = page === 0 ? data.served === true : data.pages?.[page]?.served === true;
      if (reason && !creditRefunded && !delivered && account) {
        const accountUpdate = credits.refundCredit(account, data.claim);
        const after = { ...account, ...accountUpdate };
        tx.set(accountRef(accountId), { ...accountUpdate, ...accountMeta(after, nowMs) }, { merge: true });
        tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "refund", kind: data.claim.kind, delta: 1 }));
        update.imagesRefunded = true;
        update.status = "refunded"; // Aynı numarayla yeni masal istenirse yeniden hak düşer.
        creditRefunded = true;
        credit = credits.publicCredits(credits.creditState(after, nowMs));
      }
      tx.set(requestRef(requestKey), update, { merge: true });
      return { creditRefunded, credits: credit };
    });
  }

  /** Günlük sayaçlardan bu masalı geri düşer. */
  function releaseUsage(tx, accountId, claim, deviceSnap, globalSnap) {
    if (deviceSnap.exists) {
      tx.set(deviceDayRef(claim.day, accountId), { count: Math.max(0, (deviceSnap.data().count || 0) - 1) }, { merge: true });
    }
    if (globalSnap.exists) {
      const field = claim.kind === "paid" ? "paidCount" : "freeCount";
      tx.set(globalDayRef(claim.day), { [field]: Math.max(0, (globalSnap.data()[field] || 0) - 1) }, { merge: true });
    }
  }

  /**
   * Daha önce teslim edilmiş sayılan bir masalın yeniden teslimi başarısız oldu: hak GERİ VERİLMEZ
   * (yoksa aynı numarayla bilerek hata çıkaran hem masalı hem hakkı alırdı); yeniden teslim hakkı
   * korunur, kullanıcı tekrar deneyebilir. [keepUsage]: yapay zekâ ücreti oluştuysa sayaç düşülmez.
   */
  async function releaseRedelivery(accountId, claim, { requestKey, previousRedeliveries, keepUsage = false }) {
    await db.runTransaction(async (tx) => {
      const [deviceSnap, globalSnap] = await Promise.all([
        tx.get(deviceDayRef(claim.day, accountId)),
        tx.get(globalDayRef(claim.day)),
      ]);
      if (!keepUsage) releaseUsage(tx, accountId, claim, deviceSnap, globalSnap);
      tx.set(requestRef(requestKey), { status: "delivered", redeliveries: previousRedeliveries }, { merge: true });
    });
  }

  /**
   * Masal (ya da resimleri) üretilemediyse ayrılan hakkı geri verir. Hak durumunu döner.
   *
   * [keepUsage]: yapay zekâ ücreti oluştuysa günlük sayaçlar DÜŞÜLMEZ. Yoksa bilerek başarısız
   * ettirilen istekler günlük sınırlara hiç takılmadan faturayı büyütebilirdi.
   */
  async function refundStoryCredit(accountId, claim, { keepUsage = false, requestKey = null } = {}) {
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
      if (!keepUsage) releaseUsage(tx, accountId, claim, deviceSnap, globalSnap);
      if (requestKey) tx.set(requestRef(requestKey), { status: "refunded" }, { merge: true });
      return credits.publicCredits(credits.creditState(after, nowMs));
    });
  }

  /**
   * Doğrulanmış bir Google Play ya da App Store satın almasını hak olarak ekler. Aynı jeton ikinci kez gelirse
   * hak EKLENMEZ (alreadyRedeemed). [allowCreate] false ise (Google ürünü zaten tüketilmiş
   * gösteriyorsa) yalnızca daha önce bizde kaydı olan jeton kabul edilir.
   */
  async function recordPurchase({ accountId, uid, productId, tokenHash, evaluation, allowCreate, store = "google" }) {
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
      // Hakkı harcandıktan sonra iade edilmiş eski satın almaların borcu önce kapanır (applyVoidedPurchases).
      const repaid = Math.min(account.refundDebt, added);
      const after = {
        ...account,
        paidCredits: Math.max(0, account.paidCredits) + added - repaid,
        refundDebt: account.refundDebt - repaid,
        lastPurchaseAtMs: nowMs,
      };

      tx.set(purchaseRef(tokenHash), {
        accountId,
        // Hangi mağaza: "google" (Play) ya da "apple" (App Store). orderId Apple'da işlem numarasıdır.
        store: store === "apple" ? "apple" : "google",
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
        tx.set(accountRef(accountId), {
          ...created.doc,
          paidCredits: after.paidCredits,
          refundDebt: after.refundDebt,
          lastPurchaseAtMs: after.lastPurchaseAtMs,
          ...accountMeta(after, nowMs),
        });
        tx.set(ledgerRef(accountId), ledgerEntry(nowMs, { type: "welcome", delta: credits.WELCOME_CREDITS }));
      } else {
        tx.set(
          accountRef(accountId),
          {
            paidCredits: after.paidCredits,
            refundDebt: after.refundDebt,
            lastPurchaseAtMs: after.lastPurchaseAtMs,
            ...accountMeta(after, nowMs),
          },
          { merge: true }
        );
      }
      if (binding) tx.set(bindingRef(uid), binding);
      tx.set(
        ledgerRef(accountId),
        ledgerEntry(nowMs, {
          type: "purchase",
          productId,
          delta: added,
          orderId: evaluation.orderId || "",
          test: evaluation.test === true,
          ...(repaid > 0 ? { debtRepaid: repaid } : {}),
        })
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
   * Google'ın iade/iptal listesini uygular. O satın almadan gelen hak hâlâ KULLANILMAMIŞSA geri alınır (hak
   * sıfırın altına düşmez). Hak zaten HARCANMIŞSA masal geri alınamaz: harcanan kısım satın alma kaydına
   * (`creditsUnrecovered`) ve iade hareketine yazılır, günlüğe uyarı düşer. `collectRefundDebt` AÇIKSA ayrıca
   * hesaba BORÇ yazılır (`refundDebt`) ve sonraki satın alma önce bu borcu kapatır (recordPurchase). Lisans test
   * satın almalarında (test: true) hiçbiri yazılmaz. Aynı iade iki kez uygulanmaz.
   *
   * Uygulanan iade sayısını döner. [stats] verilirse ayrıntı doldurulur: removed (geri alınan hak),
   * unrecovered (harcandığı için geri alınamayan hak), owed (borç yazılan hak).
   */
  async function applyVoidedPurchases(voidedList, hashToken, stats = {}) {
    let applied = 0;
    stats.removed = 0;
    stats.unrecovered = 0;
    stats.owed = 0;
    for (const v of voidedList) {
      if (!v || typeof v.purchaseToken !== "string") continue;
      const hash = hashToken(v.purchaseToken);
      const outcome = await db.runTransaction(async (tx) => {
        const nowMs = now();
        const pSnap = await tx.get(purchaseRef(hash));
        if (!pSnap.exists || pSnap.data().voided === true) return null;
        const p = pSnap.data();
        const aSnap = await tx.get(accountRef(p.accountId));
        const account = readAccount(aSnap, nowMs);
        const granted = p.credits || 0;
        const removed = account ? Math.min(Math.max(0, account.paidCredits), granted) : 0;
        const unrecovered = account && p.test !== true ? granted - removed : 0;
        const owed = collectRefundDebt ? unrecovered : 0;
        tx.set(
          purchaseRef(hash),
          {
            voided: true,
            voidedAtMs: Number(v.voidedTimeMillis) || nowMs,
            creditsRemoved: removed,
            creditsUnrecovered: unrecovered,
            creditsOwed: owed,
          },
          { merge: true }
        );
        if (account) {
          const after = {
            ...account,
            paidCredits: Math.max(0, account.paidCredits) - removed,
            refundedCount: account.refundedCount + 1,
            refundDebt: account.refundDebt + owed,
          };
          tx.set(
            accountRef(p.accountId),
            { paidCredits: after.paidCredits, refundedCount: after.refundedCount, refundDebt: after.refundDebt, ...accountMeta(after, nowMs) },
            { merge: true }
          );
          tx.set(
            ledgerRef(p.accountId),
            ledgerEntry(nowMs, {
              type: "void",
              delta: -removed,
              orderId: p.orderId || "",
              ...(unrecovered > 0 ? { unrecovered } : {}),
              ...(owed > 0 ? { owed } : {}),
            })
          );
        }
        return { removed, unrecovered, owed };
      });
      if (outcome) {
        applied++;
        stats.removed += outcome.removed;
        stats.unrecovered += outcome.unrecovered;
        stats.owed += outcome.owed;
      }
    }
    return applied;
  }

  /**
   * Bu hesabın bir sonraki masalı satın alınmış hakla mı yazılacak ve o hak yakın zamanlı bir satın almadan mı
   * geliyor olabilir? Öyleyse hak ayrılmadan ÖNCE Google'ın iade listesine bakılmalıdır (refunds.js): kullanıcı
   * satın alıp hemen iade ettiyse, sunucu iadeyi öğrenmeden hak harcanamasın. `lastPurchaseAtMs` yoksa (bu alan
   * eklenmeden önceki satın almalar) güvenli tarafta kalınır ve kontrol yapılır.
   */
  async function needsRefundCheck(accountId) {
    const snap = await accountRef(accountId).get();
    const nowMs = now();
    const account = readAccount(snap, nowMs);
    if (!account) return false;
    if (credits.chooseCredit(credits.creditState(account, nowMs)) !== "paid") return false;
    return account.lastPurchaseAtMs === 0 || nowMs - account.lastPurchaseAtMs < REFUND_WATCH_MS;
  }

  return {
    getOrCreateAccount,
    reserveStoryCredit,
    completeStoryRequest,
    beginPageDraw,
    finishPageDraw,
    releaseRedelivery,
    refundStoryCredit,
    recordPurchase,
    markConsumed,
    applyVoidedPurchases,
    needsRefundCheck,
  };
}

module.exports = {
  createLedger,
  ACCOUNT_RETENTION_DAYS,
  REQUEST_RETENTION_DAYS,
  MAX_FREE_REDELIVERIES,
  MAX_PAGE_CALLS,
  REFUND_WATCH_MS,
};
