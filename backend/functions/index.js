const { onCall, onRequest, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret } = require("firebase-functions/params");
const { setGlobalOptions } = require("firebase-functions/v2");
const logger = require("firebase-functions/logger");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp, FieldValue } = require("firebase-admin/firestore");
const { Anthropic } = require("@anthropic-ai/sdk");
const crypto = require("node:crypto");
const { validateStoryInput, validateRequestId, validateReportImages } = require("./validation");
const { dayKey } = require("./time");
const { IMAGES_ENABLED, APPLE_IAP_KEY_ID, APPLE_IAP_ISSUER_ID, appCheckEnforced, dailyStoryLimitPerUser } = require("./config");
const { shapeOf } = require("./logsafe");
const { IMAGE_DATA_URI, MAX_IMAGE_CHARS, canonicalImage, drawPageImage } = require("./images");
const { sealTicket, openTicket } = require("./tickets");
const { PRODUCTS } = require("./credits");
const {
  validatePlatform,
  validateDeviceId,
  platformMatchesApp,
  accountIdFor,
  appAccountTokenFor,
  purchaseDocId,
  appStorePurchaseDocId,
} = require("./identity");
const { createPlayClient, evaluatePurchase, PlayApiError } = require("./play");
const { createAppStoreClient, evaluateTransaction, refundedTransactionIdFrom, AppStoreApiError } = require("./apple");
const { createLedger, REQUEST_RETENTION_DAYS } = require("./ledger");
const { createRefundSync } = require("./refunds");
const { PAGE_COUNT, SYSTEM_PROMPT, STORY_SCHEMA, pickArc, buildUserPrompt, balancePages, pageWordCounts } = require("./story");
const { pickAppearance, resolveCharacterDescription } = require("./appearance");
const { pickCompanionName } = require("./companion");

initializeApp();
const db = getFirestore();

// API anahtarları Firebase Secret Manager'da saklanıyor, kod içinde hiç
// açık yazılmıyor. Kurulum adımları README.md dosyasında.
const claudeApiKey = defineSecret("CLAUDE_API_KEY");
const falApiKey = defineSecret("FAL_API_KEY");
// Cihaz kimliğini geri döndürülemeyen hesap numarasına çeviren gizli anahtar (bkz. identity.js).
// Uzun, rastgele bir değer olmalı ve ASLA değiştirilmemeli: değişirse bütün hesaplar (haklar,
// satın alınmış masallar) sıfırlanır.
const accountIdSalt = defineSecret("ACCOUNT_ID_SALT");
// App Store Server API anahtarı (.p8 dosyasının içeriği). Anahtar kimliği ve düzenleyen kimliği
// config.js'te. Bkz. apple.js ve docs/odeme-sistemi.md.
const appleIapPrivateKey = defineSecret("APPLE_IAP_PRIVATE_KEY");

// Fonksiyonun Google tarafındaki zaman aşımı. Aşağıdaki REQUEST_DEADLINE_MS
// bundan KÜÇÜK olmak zorunda (bkz. generateStory).
const FUNCTION_TIMEOUT_SECONDS = 300;

// App Check zorunluluğu (varsayılan AÇIK). Ayrıntı ve nasıl kapatılacağı: config.js
const ENFORCE_APP_CHECK = appCheckEnforced();
if (!ENFORCE_APP_CHECK) {
  logger.warn("DİKKAT: App Check zorunluluğu KAPALI (APP_CHECK_ENFORCEMENT=off). Yayından önce açılmalı.");
}

setGlobalOptions({
  region: "europe-west1",
  timeoutSeconds: FUNCTION_TIMEOUT_SECONDS,
  memory: "512MiB",
  // Aynı anda en fazla bu kadar sunucu kopyası çalışır. Biri saldırı
  // amaçlı binlerce istek atsa bile maliyet ve paralel çağrı sınırlı kalır.
  maxInstances: 10,
});

const CLAUDE_MODEL = "claude-sonnet-5-5";

// ─── KOTALAR ───
// Masal hakları (3 hoş geldin hediyesi, aylık 1 ücretsiz, satın alınanlar) credits.js ve ledger.js'te.
// Aşağıdakiler yalnızca kötüye kullanım ve maliyet frenleridir.
//
// Bir cihaz, hakkı olsa bile günde en fazla kaç masal üretebilir (kötüye kullanım freni).
const DAILY_STORY_LIMIT_PER_USER = dailyStoryLimitPerUser(); // varsayılan 20; bkz. config.js
// Tüm uygulamada günde en fazla kaç ÜCRETSİZ masal üretilebilir. Bu bir "acil fren": bir şey ters
// gitse bile ücretsiz masalların günlük faturasının üst sınırını belirler. Doldurulduğunda kimsenin
// ücretsiz hakkı silinmez, ertesi gün kullanılır.
const GLOBAL_DAILY_FREE_STORY_LIMIT = 100;
// Satın alınmış masallar için genel acil fren (ücreti ödenmiş masallar; çok yüksek tutuldu).
const GLOBAL_DAILY_PAID_STORY_LIMIT = 3000;
// Bir kullanıcının günde en fazla kaç masalı bildirebileceği (spam koruması).
const DAILY_REPORT_LIMIT_PER_USER = 10;
// Oturum başına sınır tek başına yetmez (yeni anonim oturum bedava): tüm uygulama için de günlük tavan var.
const GLOBAL_DAILY_REPORT_LIMIT = 500;
// Resimler büyük (bildirim başına ~4 MB'a kadar): bu tavan dolunca bildirim yine kabul edilir, resimsiz.
const GLOBAL_DAILY_REPORT_IMAGE_LIMIT = 50;
// Kota belgeleri bu kadar gün sonra silinebilir (Firestore TTL ilkesi açılırsa).
const USAGE_TTL_DAYS = 8;
// Bildirilen masallar (içinde çocuğun adı geçebilir) incelenmek üzere bu kadar gün saklanır,
// sonra Firestore TTL ilkesiyle otomatik silinir. Uygulamadaki gizlilik metniyle aynı olmalı.
const REPORT_TTL_DAYS = 30;

// ─── ZAMAN AŞIMLARI ───
// Bir istek ne olursa olsun bu süreden uzun sürmez. Süre dolunca tüm dış
// çağrılar iptal edilir, kota geri verilir ve kullanıcıya hata döner.
// Google fonksiyonu 300 sn'de sert biçimde öldürür; o durumda kota iadesi
// çalışamazdı. Bu yüzden kendi sınırımızı 30 sn önce koyuyoruz.
const REQUEST_DEADLINE_MS = (FUNCTION_TIMEOUT_SECONDS - 30) * 1000;
// Masallar uzadı (sayfa başına ~60-160 kelime, yaşa göre): metin üretimi eskisinden biraz uzun sürer.
const CLAUDE_TIMEOUT_MS = 150_000;

/** Giriş yapmamış (Firebase Auth kimliği olmayan) istekleri reddeder. */
function requireUser(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Lütfen uygulamayı yeniden başlatın.");
  }
  return request.auth.uid;
}

function expireAtTimestamp(days = USAGE_TTL_DAYS) {
  return Timestamp.fromMillis(Date.now() + days * 24 * 60 * 60 * 1000);
}

const ledger = createLedger({
  db,
  ts: (ms) => Timestamp.fromMillis(ms),
  dayKey,
  dailyLimitPerDevice: DAILY_STORY_LIMIT_PER_USER,
  globalFreeLimit: GLOBAL_DAILY_FREE_STORY_LIMIT,
  globalPaidLimit: GLOBAL_DAILY_PAID_STORY_LIMIT,
});

const play = createPlayClient();
// İade eşitleme: zamanlanmış kontrol ve masal hakkı harcanmadan hemen önceki kontrol (bkz. refunds.js).
const refunds = createRefundSync({ ledger, play, hashToken: purchaseDocId, logger });

const appStore = createAppStoreClient({
  getCredentials: () => ({ keyId: APPLE_IAP_KEY_ID, issuerId: APPLE_IAP_ISSUER_ID, privateKey: appleIapPrivateKey.value() }),
});

/**
 * Tek kullanımlık App Check jetonu daha önce kullanılmışsa (yakalanıp yeniden gönderilmişse) isteği
 * reddeder. Firebase kullanılmış jetonu kendisi REDDETMEZ; yalnızca `request.app.alreadyConsumed`
 * ile işaretler. Bakılmazsa yakalanan tek bir jetonla, sahte cihaz kimlikleri gönderilerek hoş geldin
 * hediyesi tekrar tekrar alınabilirdi. Jetonu tüketen (consumeAppCheckToken) her fonksiyon çağırmalı.
 * Uygulama her çağrıda yeni jeton aldığı için gerçek kullanıcı bu hatayı görmez.
 */
function rejectReplayedAppCheckToken(request) {
  if (ENFORCE_APP_CHECK && request.app?.alreadyConsumed === true) {
    logger.warn("Daha önce kullanılmış App Check jetonu reddedildi", { uid: request.auth?.uid ?? null });
    throw new HttpsError("unauthenticated", "Uygulama doğrulanamadı. Lütfen tekrar deneyin.", { reason: "replayed-token" });
  }
}

/**
 * İsteği yapan oturumu ve cihaz hesabını belirler (bkz. identity.js). Android ve iOS kimlikleri ayrı
 * hesaplara düşer. App Check jetonu hangi uygulamadan (Android/iOS) geldiğini söylüyorsa, isteğin
 * söylediği platform onunla aynı olmalı: Android uygulamasından iPhone kimliğiyle (ya da tersi) hesap
 * açılamaz.
 */
function resolveAccount(request) {
  const uid = requireUser(request);
  const platform = validatePlatform(request.data?.platform);
  if (!platformMatchesApp(platform, request.app?.appId)) {
    logger.warn("Platform uyuşmazlığı reddedildi", { uid, platform });
    throw new HttpsError("invalid-argument", "Cihaz doğrulanamadı. Uygulamayı güncelleyip tekrar deneyin.");
  }
  const deviceId = validateDeviceId(request.data?.deviceId, platform);
  return { uid, platform, accountId: accountIdFor(deviceId, accountIdSalt.value(), platform) };
}

/**
 * Masal için hak ayırır. Masal teslim edilince `complete`, üretilemezse `refund` çağrılır.
 * [requestId] aynı masalın tekrar istenmesini tanır (bkz. ledger.js).
 */
async function reserveStory(accountId, uid, requestId) {
  const reservation = await ledger.reserveStoryCredit(accountId, uid, requestId);
  const { claim, requestKey, delivery, redelivery } = reservation;
  let settled = false;
  return {
    credits: reservation.credits,
    claimKind: claim.kind,
    redelivery: redelivery !== null,
    requestKey,
    delivery,
    /** Teslim kaydı yazılamasa bile masal gönderilir. */
    async complete() {
      if (settled || !requestKey) return;
      settled = true;
      try {
        await ledger.completeStoryRequest(requestKey);
      } catch (e) {
        logger.error("Masal teslimi kaydedilemedi", { message: e.message });
      }
    },
    /**
     * Hakkı geri verir (en fazla bir kez). Hak gerçekten geri verildiyse güncel hakları döner, yoksa
     * null. Daha önce teslim edilmiş bir masalın yeniden tesliminde hak geri verilmez.
     */
    async refund({ keepUsage = false } = {}) {
      if (settled) return null; // Aynı hak iki kez iade edilmesin.
      settled = true;
      try {
        if (redelivery?.previousStatus === "delivered") {
          await ledger.releaseRedelivery(accountId, claim, {
            requestKey,
            previousRedeliveries: redelivery.previousRedeliveries,
            keepUsage,
          });
          return null;
        }
        return await ledger.refundStoryCredit(accountId, claim, { keepUsage, requestKey });
      } catch (e) {
        logger.error("Hak iadesi başarısız", { message: e.message });
        return null;
      }
    },
  };
}

/**
 * Rapor spam'ini önlemek için günlük rapor haklarından 1 düşer (oturum ve tüm uygulama). Dönen değer:
 * bildirimin resimleri saklanacak mı (resimli bildirimlerin günlük tavanı ayrıdır).
 */
async function reserveReportQuota(uid, hasImages) {
  const day = dayKey();
  const ref = db.doc(`usage/${day}/reportUsers/${uid}`);
  const totalRef = db.doc(`usage/${day}`);
  return db.runTransaction(async (tx) => {
    const [snap, totalSnap] = await Promise.all([tx.get(ref), tx.get(totalRef)]);
    const count = snap.exists ? snap.get("count") || 0 : 0;
    if (count >= DAILY_REPORT_LIMIT_PER_USER) {
      throw new HttpsError("resource-exhausted", "Bugün çok fazla bildirim gönderdiniz. Yarın tekrar deneyebilirsiniz.");
    }
    const total = (totalSnap.exists && totalSnap.get("reportCount")) || 0;
    if (total >= GLOBAL_DAILY_REPORT_LIMIT) {
      logger.error("Günlük genel bildirim sınırı doldu");
      throw new HttpsError("resource-exhausted", "Bugün çok fazla bildirim geldi. Lütfen yarın tekrar deneyin.");
    }
    const imageReports = (totalSnap.exists && totalSnap.get("imageReportCount")) || 0;
    const keepImages = hasImages && imageReports < GLOBAL_DAILY_REPORT_IMAGE_LIMIT;
    tx.set(ref, { count: count + 1, expireAt: expireAtTimestamp() }, { merge: true });
    tx.set(
      totalRef,
      { reportCount: total + 1, imageReportCount: imageReports + (keepImages ? 1 : 0), expireAt: expireAtTimestamp() },
      { merge: true }
    );
    return keepImages;
  });
}

// ─── CLAUDE ───

// Talimatlar, iskelet türleri, çıktı şeması (STORY_SCHEMA), yaşa göre uzunluk ve sayfa dengesi: story.js.
// Yanıt yapılandırılmış çıktıdır (structured outputs): Claude şemaya uymak ZORUNDA, JSON'u regex ile
// ayıklamaya gerek yok. Şemadaki plot_outline alanı modelin sayfalardan önce yazdığı iskelettir; yalnızca
// sayfa metinleri ve görünüş tanımları kullanılır, iskelet ne istemciye gider ne de loglanır.

/** [usage.billed]: Claude ücreti oluştu mu (oluştuysa başarısız istek de günlük sınıra sayılır). */
async function callClaude(input, apiKey, signal, usage) {
  // SDK'nın varsayılanı 10 dk zaman aşımı ve 2 yeniden deneme: bu, fonksiyonun
  // 300 sn'lik sınırını aşıp kota iadesini engellerdi. Kısa tutuyoruz.
  const client = new Anthropic({ apiKey, timeout: CLAUDE_TIMEOUT_MS, maxRetries: 1 });

  // Her masala rastgele bir iskelet türü verilir: art arda alınan masallar aynı kalıpta çıkmasın.
  const arc = pickArc();
  // Kahramanın ten, saç, göz ve kıyafet renkleri de her masal için rastgele seçilir (appearance.js): Claude'a
  // bırakılınca her çocuğa aynı "tipik" yüzü veriyordu.
  const appearance = pickAppearance(input.childGender);
  // Dostun adı da sunucuda seçilir: Claude'a bırakılınca hep aynı birkaç adı veriyordu (Pamuk, Pofuk, Bipo...).
  const companionName = pickCompanionName(input.dostKarakter, input.childName);

  let response;
  try {
    response = await client.beta.messages.create(
      {
        model: CLAUDE_MODEL,
        max_tokens: 16000,
        // Güvenlik filtresi isteği reddederse Anthropic aynı isteği otomatik
        // olarak uygun bir yedek modelle tekrar dener.
        betas: ["server-side-fallback-2026-07-01"],
        fallbacks: "default",
        output_config: {
          effort: "medium",
          format: { type: "json_schema", schema: STORY_SCHEMA },
        },
        system: SYSTEM_PROMPT,
        messages: [{ role: "user", content: buildUserPrompt(input, { arc, appearance, companionName }) }],
      },
      { signal }
    );
  } catch (error) {
    // Hata koduyla dönen API hataları ücretlendirilmez. Süre aşımı ya da kopan bağlantıda Claude
    // masalı yazmış olabilir: ücretlendirilmiş sayılır.
    usage.billed = !(error instanceof Anthropic.APIError && error.status);
    if (signal?.aborted) {
      logger.error("Claude çağrısı süre sınırında iptal edildi");
      throw new HttpsError("deadline-exceeded", "Masal çok uzun sürdü. Lütfen tekrar deneyin.");
    }
    if (error instanceof Anthropic.APIError) {
      logger.error("Claude API hatası", { status: error.status, message: error.message });
    } else {
      logger.error("Claude çağrısı başarısız", error);
    }
    throw new HttpsError("unavailable", "Masal metni şu an üretilemedi. Lütfen biraz sonra tekrar deneyin.");
  }

  usage.billed = true;

  if (response.stop_reason === "refusal") {
    logger.warn("Claude isteği reddetti", { stop_details: response.stop_details });
    throw new HttpsError("failed-precondition", "Bu seçimlerle masal yazılamadı. Lütfen farklı seçimler deneyin.");
  }
  if (response.stop_reason === "max_tokens") {
    logger.error("Claude yanıtı max_tokens sınırında kesildi");
    throw new HttpsError("internal", "Masal yarıda kesildi. Lütfen tekrar deneyin.");
  }

  const rawText = response.content.find((block) => block.type === "text")?.text ?? "";

  let story;
  try {
    // .normalize("NFC"): Türkçe harfleri (ş, ğ, ı...) tek, standart karaktere
    // birleştirir. Bazı fontlar ayrık işaretleri yanlış konuma koyuyordu.
    story = JSON.parse(rawText.normalize("NFC"));
  } catch (e) {
    // Ham metin (çocuğun adı geçer) ne kullanıcıya gönderilir ne de loglara yazılır;
    // yalnızca şekli (uzunluk) kaydedilir.
    logger.error("JSON ayrıştırma hatası", { response: shapeOf(rawText) });
    throw new HttpsError("internal", "Masal hazırlanırken bir sorun oldu. Lütfen tekrar deneyin.");
  }

  const pagesOk =
    Array.isArray(story.pages) &&
    story.pages.length === PAGE_COUNT &&
    story.pages.every((p) => typeof p.text === "string" && p.text.trim() && typeof p.scene_prompt === "string");
  if (!pagesOk) {
    logger.error("Masal formatı beklenmedik", { story: shapeOf(story), pageCount: Array.isArray(story?.pages) ? story.pages.length : null });
    throw new HttpsError("internal", "Masal hazırlanırken bir sorun oldu. Lütfen tekrar deneyin.");
  }

  // Görünüm tarifi kullanılabilir değilse (boş, Türkçe, çok uzun ya da seçilen görünümü içermiyorsa) sunucunun
  // kurduğu tarif kullanılır: masal bunun yüzünden başarısız olmaz, resim modeline hep seçilen görünüm gider.
  const look = resolveCharacterDescription(story.character_description, appearance, input);
  story.character_description = look.text;

  // Paragraflar tek tipe getirilir; sayfalar belirgin biçimde dengesizse sınırdaki cümleler komşu
  // sayfaya kaydırılır (bkz. story.js). Günlüğe yalnızca sayılar yazılır, metin yazılmaz.
  const before = pageWordCounts(story.pages);
  const balanced = balancePages(story.pages);
  const after = pageWordCounts(balanced.pages);
  // Claude verilen adı kullandı mı? Yalnızca doğru/yanlış günlüğe yazılır, ad ve metin yazılmaz.
  const friendNamed = balanced.pages.some((p) => p.text.includes(companionName));
  logger.info("Masal uzunluğu", { words: before, moved: balanced.moved, after, arc, lookFallback: look.usedFallback, friendNamed });

  // Sayfa numaralarına güvenmek yerine sırayla 1-4 veriyoruz.
  story.pages = balanced.pages.map((p, i) => ({ ...p, page: i + 1 }));
  return story;
}

// ─── FONKSİYONLAR ───

exports.generateStory = onCall(
  {
    secrets: [claudeApiKey, falApiKey, accountIdSalt],
    // App Check: isteğin Play Store'dan indirilmiş GERÇEK uygulamamızdan
    // geldiğini doğrular. Script, Postman veya kopya uygulamalardan gelen
    // istekler fonksiyon kodu hiç çalışmadan reddedilir.
    // (Geliştirme sırasında kapatılabilir: bkz. config.js)
    enforceAppCheck: ENFORCE_APP_CHECK,
    // Tek kullanımlık jeton (replay koruması): yakalanan bir jetonla, sahte cihaz kimlikleri
    // gönderilerek tekrar tekrar hoş geldin hediyesi alınamaz. Fonksiyonun servis hesabında
    // "Firebase App Check Token Verifier" rolü olmalıdır (bkz. docs/odeme-sistemi.md).
    consumeAppCheckToken: ENFORCE_APP_CHECK,
  },
  async (request) => {
    rejectReplayedAppCheckToken(request);
    const input = validateStoryInput(request.data); // Geçersiz istek için hak harcanmaz.
    const requestId = validateRequestId(request.data?.requestId);
    const { uid, accountId } = resolveAccount(request);
    // Resim üretilip üretilmeyeceğine YALNIZCA sunucu karar verir; uygulama sadece resmi veri olarak
    // alabildiğini bildirir. Resimler istek numarasına bağlı olduğundan numarasız (eski) istek resimsizdir.
    const wantsImages = IMAGES_ENABLED && input.inlineImages && requestId !== null;

    // Yakın zamanlı satın alınmış hakla yazılacaksa, hak ayrılmadan önce iade listesine bakılır: satın alıp hemen iade
    // eden, sunucu iadeyi öğrenmeden o hakla masal yazdıramasın. Hata fırlatmaz (bkz. refunds.js).
    await refunds.beforeSpend(accountId);

    const reservation = await reserveStory(accountId, uid, requestId);
    logger.info("Masal üretimi başladı", {
      uid,
      credit: reservation.claimKind,
      redelivery: reservation.redelivery,
      images: wantsImages,
    });

    // Süre dolunca Claude çağrısı iptal edilir; böylece hak iadesi her durumda çalışabilir.
    const abort = new AbortController();
    const deadline = setTimeout(() => abort.abort(new Error("deadline")), REQUEST_DEADLINE_MS);
    const usage = { billed: false };

    try {
      const story = await callClaude(input, claudeApiKey.value(), abort.signal, usage);
      const pages = story.pages.map((p) => ({ page: p.page, text: p.text, imageUrl: null, imageData: null }));

      // Metin HEMEN gönderilir. Resimler ayrı ayrı drawStoryPage ile istenir; sahne tarifleri
      // sunucuda saklanmaz, mühürlü bir biletle telefona verilir (tickets.js).
      // `card`: sayfalardan önce karakter kartı istenebileceğini söyler (eski uygulamalar bakmaz).
      const images = wantsImages
        ? {
            card: true,
            ticket: sealTicket(
              {
                v: 1,
                a: accountId,
                k: reservation.requestKey,
                d: reservation.delivery,
                c: story.character_description,
                f: story.companion_description || "",
                s: story.pages.map((p) => p.scene_prompt),
                w: story.pages.map((p) => p.companion_in_scene === true),
                e: reservation.delivery + REQUEST_RETENTION_DAYS * 24 * 60 * 60 * 1000,
              },
              accountIdSalt.value()
            ),
          }
        : null;

      await reservation.complete();
      return { pages, credits: reservation.credits, images };
    } catch (error) {
      abort.abort();
      await reservation.refund({ keepUsage: usage.billed });
      if (error instanceof HttpsError) throw error;
      logger.error("Beklenmeyen hata", error);
      throw new HttpsError("internal", "Masal oluşturulurken bir sorun oldu. Lütfen tekrar deneyin.");
    } finally {
      clearTimeout(deadline);
    }
  }
);

/** drawStoryPage'de karakter kartının "sayfa" numarası. */
const CARD_PAGE = 0;

/** Resmin BAYTLARININ parmak izi (base64 yazımı farklı olsa da aynı resim aynı sonucu verir). */
function imageHash(dataUri) {
  const bytes = Buffer.from(dataUri.slice(dataUri.indexOf(",") + 1), "base64");
  return crypto.createHash("sha256").update(bytes).digest("hex");
}

/**
 * Masalın TEK bir resmini çizer. Uygulama masalı yazdırırken aldığı bileti ve sayfa numarasını gönderir.
 *
 * Karakterler sayfadan sayfaya aynı kalsın diye bir REFERANS resim kullanılır:
 * - `page: 0` karakter kartıdır (kahraman ve dostu düz zeminde). 1-4. sayfalar `reference` olarak bunu alır.
 * - Eski uygulamalar (1.0.7 ve öncesi) kart istemez: 1. sayfa referanssız çizilir, 2-4. sayfalar onu alır.
 * Referans her zaman sunucunun az önce gönderdiği resim olmalı (parmak izi karşılaştırılır).
 *
 * Cevap: `imageData` (veri adresi) ya da `reason` (timeout | unavailable | filtered). Bir sayfa kesin
 * olarak çizilemezse masal hakkı bir kez geri verilir (`creditRefunded`).
 */
exports.drawStoryPage = onCall(
  {
    secrets: [falApiKey, accountIdSalt],
    enforceAppCheck: ENFORCE_APP_CHECK,
    consumeAppCheckToken: ENFORCE_APP_CHECK, // Her çizim ücretlidir: jeton tek kullanımlık.
  },
  async (request) => {
    rejectReplayedAppCheckToken(request);
    if (!IMAGES_ENABLED) {
      throw new HttpsError("failed-precondition", "Resimli masal şu an kapalı.", { reason: "images-disabled" });
    }
    const { uid, accountId } = resolveAccount(request);
    const { page, reference, ticket: token } = request.data || {};
    if (!Number.isInteger(page) || page < CARD_PAGE || page > PAGE_COUNT) {
      throw new HttpsError("invalid-argument", "Geçersiz sayfa.");
    }
    let ticket;
    try {
      ticket = openTicket(token, accountIdSalt.value());
    } catch (e) {
      if (e.kind === "expired") {
        throw new HttpsError("failed-precondition", "Bu masalın resim süresi doldu.", { reason: "expired" });
      }
      throw new HttpsError("invalid-argument", "Geçersiz istek.");
    }
    if (ticket.a !== accountId) {
      throw new HttpsError("permission-denied", "Cihaz doğrulanamadı.", { reason: "wrong-account" });
    }
    // Kartın referansı olmaz; 2-4. sayfalarda zorunlu, 1. sayfada kart varsa gönderilir.
    const sendsReference = page > CARD_PAGE && reference !== undefined && reference !== null;
    if (
      (page > 1 || sendsReference) &&
      !(typeof reference === "string" && reference.length <= MAX_IMAGE_CHARS && IMAGE_DATA_URI.test(reference))
    ) {
      throw new HttpsError("invalid-argument", "İlk resim eksik.");
    }
    // Resim modeline istemcinin yazdığı metin değil, baytlardan yeniden kurulan resim gider (images.js).
    const referenceImage = sendsReference ? canonicalImage(reference) : null;
    if (sendsReference && !referenceImage) throw new HttpsError("invalid-argument", "İlk resim eksik.");
    const draw = { accountId, requestKey: ticket.k, delivery: ticket.d, page };

    const begin = await ledger.beginPageDraw({ ...draw, referenceHash: referenceImage ? imageHash(referenceImage) : null });
    if (begin.action !== "draw") {
      const reason = begin.action === "failed" ? begin.reason : "unavailable";
      return { page, imageData: null, reason, creditRefunded: begin.creditRefunded, credits: null };
    }

    const card = page === CARD_PAGE;
    const result = await drawPageImage({
      characterDescription: ticket.c,
      companionDescription: ticket.f || "",
      companionPresent: !card && ticket.w?.[page - 1] === true,
      card,
      scene: card ? null : ticket.s[page - 1],
      reference: referenceImage,
      apiKey: falApiKey.value(),
    });

    const record = () =>
      ledger.finishPageDraw({
        ...draw,
        reason: result.reason ?? null,
        // Referanssız çizilen resim (kart ya da eski akışta 1. sayfa) sonrakilerin referansıdır.
        imageHash: result.image && !referenceImage ? imageHash(result.image) : null,
      });
    let outcome = { creditRefunded: false, credits: null };
    try {
      // Referansın parmak izi yazılamazsa diğer sayfalar çizilemez: bir kez daha denenir.
      outcome = await record().catch(record);
    } catch (e) {
      logger.error("Resim sonucu kaydedilemedi", { page, message: e.message });
    }
    logger.info("Resim isteği bitti", { uid, page, reason: result.reason ?? null, creditRefunded: outcome.creditRefunded });
    return {
      page,
      imageData: result.image ?? null,
      reason: result.reason ?? null,
      creditRefunded: outcome.creditRefunded,
      credits: outcome.credits,
    };
  }
);

/**
 * Cihazın masal haklarını söyler (hak DÜŞMEZ). Cihaz ilk kez görülüyorsa hesabı açar: 3 hoş geldin
 * hakkı verilir ve aylık ücretsiz masal dönemleri bu andan sayılır.
 * `accountTag`, Google Play satın almasında hesap numarası (obfuscatedAccountId) olarak kullanılır;
 * sunucu satın almayı doğrularken bunun bu cihaza ait olduğunu kontrol eder.
 */
exports.getCredits = onCall({ enforceAppCheck: ENFORCE_APP_CHECK, secrets: [accountIdSalt] }, async (request) => {
  const { uid, platform, accountId } = resolveAccount(request);
  const credits = await ledger.getOrCreateAccount(accountId, uid);
  // iOS'ta hesap bağı Apple'a UUID olarak verilir (appAccountToken); bkz. redeemAppStorePurchase.
  const accountTag = platform === "ios" ? appAccountTokenFor(accountId) : accountId;
  return { credits, accountTag, products: Object.keys(PRODUCTS) };
});

const PURCHASE_TOKEN = /^[A-Za-z0-9._:\-]{10,1000}$/;

/**
 * Google Play satın almasını doğrular ve masal hakkı olarak ekler.
 *
 * Uygulamanın "ödedim" demesine güvenilmez: jeton Google'a sorulur. Ödeme tamamlanmışsa hak eklenir ve
 * ürün Google'da tüketilir. Aynı jeton ikinci kez gelirse hak EKLENMEZ (ağ kopup uygulama tekrar
 * denese de güvenli). Bekleyen ödemelerde (ör. nakit) hak, ödeme tamamlanınca eklenir: uygulama her
 * açılışta tamamlanmamış satın almaları buraya tekrar gönderir.
 */
exports.redeemPurchase = onCall(
  { enforceAppCheck: ENFORCE_APP_CHECK, consumeAppCheckToken: ENFORCE_APP_CHECK, secrets: [accountIdSalt] },
  async (request) => {
    rejectReplayedAppCheckToken(request);
    const { uid, accountId } = resolveAccount(request);
    const productId = request.data?.productId;
    const purchaseToken = request.data?.purchaseToken;
    if (typeof productId !== "string" || !Object.hasOwn(PRODUCTS, productId)) {
      throw new HttpsError("invalid-argument", "Bilinmeyen ürün.");
    }
    if (typeof purchaseToken !== "string" || !PURCHASE_TOKEN.test(purchaseToken)) {
      throw new HttpsError("invalid-argument", "Satın alma bilgisi geçersiz.");
    }

    let purchase;
    try {
      purchase = await play.getProductPurchase(productId, purchaseToken);
    } catch (e) {
      if (e instanceof PlayApiError && e.kind === "not-found") {
        throw new HttpsError("not-found", "Satın alma bulunamadı.", { reason: "not-found" });
      }
      // Kurulum eksikse (servis hesabı Play Console'a davet edilmemiş) ya da Google'a ulaşılamıyorsa:
      // ödeme Google'da duruyor; uygulama daha sonra tekrar dener, hak kaybolmaz.
      logger.error("Satın alma doğrulanamadı", { kind: e.kind, status: e.status, message: e.message });
      throw new HttpsError("unavailable", "Ödemeniz şu an doğrulanamadı. Hakkınız birazdan otomatik eklenecek.", {
        reason: "verify-unavailable",
      });
    }

    const evaluation = evaluatePurchase(purchase, { accountId, productId });
    if (evaluation.status === "pending") return { status: "pending" };
    if (evaluation.status === "wrong-account") {
      throw new HttpsError("permission-denied", "Bu satın alma başka bir cihaza ait.", { reason: "wrong-account" });
    }
    if (evaluation.status !== "ok") {
      throw new HttpsError("failed-precondition", "Ödeme tamamlanmamış görünüyor.", { reason: evaluation.status });
    }

    const tokenHash = purchaseDocId(purchaseToken);
    const result = await ledger.recordPurchase({
      accountId,
      uid,
      productId,
      tokenHash,
      evaluation,
      // Google ürünü tüketilmiş gösteriyorsa yalnızca bizde zaten kaydı olan jeton kabul edilir.
      allowCreate: !evaluation.consumed,
    });

    let consumed = result.consumed || evaluation.consumed;
    if (!consumed) {
      try {
        await play.consumeProductPurchase(productId, purchaseToken);
        await ledger.markConsumed(tokenHash);
        consumed = true;
      } catch (e) {
        // Hak zaten eklendi; uygulama ürünü kendi tarafında tüketir (consumed: false) ya da bir sonraki
        // açılışta tekrar dener. İkinci deneme hak EKLEMEZ (jeton kayıtlı).
        logger.error("Satın alma tüketilemedi", { kind: e.kind, status: e.status, message: e.message });
      }
    }

    logger.info("Satın alma işlendi", {
      uid,
      productId,
      alreadyRedeemed: result.alreadyRedeemed,
      test: evaluation.test,
    });
    return { status: result.alreadyRedeemed ? "already" : "credited", consumed, credits: result.credits };
  }
);

/**
 * İade edilen ya da iptal edilen satın almaları (Google'ın "voided purchases" listesi) düzenli olarak uygular:
 * o satın almadan gelen hak hâlâ kullanılmamışsa geri alınır, harcanmışsa hesaba borç yazılır. Aynı iade iki kez
 * uygulanmaz. Her 15 dakikada bir çalışır; ayrıca satın alınmış hak harcanmadan hemen önce de çalışır
 * (generateStory → refunds.beforeSpend). Ayrıntı: refunds.js.
 */
exports.syncVoidedPurchases = onSchedule(
  { schedule: "every 15 minutes", timeZone: "Europe/Istanbul", timeoutSeconds: 300 },
  async () => {
    await refunds.runScheduled();
  }
);

const APPLE_TRANSACTION_ID = /^[0-9]{1,20}$/;

/**
 * App Store satın almasını doğrular ve masal hakkı olarak ekler (redeemPurchase'ın iOS karşılığı;
 * güvenlik kuralları aynı).
 *
 * Uygulama yalnızca işlem numarasını gönderir; sunucu işlemi Apple'a sorar (App Store Server API).
 * Uygulama kimliği, ürün, hesap bağı (appAccountToken) ve iade durumu Apple'ın cevabından kontrol edilir.
 * Aynı işlem numarası ikinci kez hak EKLEMEZ (ağ kopup uygulama tekrar denese de güvenli). App Store'da
 * ürünü tüketmek uygulamanın işidir: cevap her zaman `consumed: false` döner, uygulama işlemi bitirir.
 */
exports.redeemAppStorePurchase = onCall(
  {
    enforceAppCheck: ENFORCE_APP_CHECK,
    consumeAppCheckToken: ENFORCE_APP_CHECK,
    secrets: [accountIdSalt, appleIapPrivateKey],
  },
  async (request) => {
    rejectReplayedAppCheckToken(request);
    const { uid, platform, accountId } = resolveAccount(request);
    if (platform !== "ios") {
      throw new HttpsError("invalid-argument", "Bu satın alma bu cihazda doğrulanamaz.");
    }
    const productId = request.data?.productId;
    const transactionId = request.data?.transactionId;
    if (typeof productId !== "string" || !Object.hasOwn(PRODUCTS, productId)) {
      throw new HttpsError("invalid-argument", "Bilinmeyen ürün.");
    }
    if (typeof transactionId !== "string" || !APPLE_TRANSACTION_ID.test(transactionId)) {
      throw new HttpsError("invalid-argument", "Satın alma bilgisi geçersiz.");
    }

    let found;
    try {
      found = await appStore.getTransaction(transactionId);
    } catch (e) {
      if (e instanceof AppStoreApiError && e.kind === "not-found") {
        throw new HttpsError("not-found", "Satın alma bulunamadı.", { reason: "not-found" });
      }
      // Kurulum eksikse (anahtar tanımlı değil) ya da Apple'a ulaşılamıyorsa: ödeme Apple'da duruyor;
      // uygulama işlemi bitirmez, daha sonra tekrar dener, hak kaybolmaz.
      logger.error("App Store satın alması doğrulanamadı", { kind: e.kind, status: e.status, message: e.message });
      throw new HttpsError("unavailable", "Ödemeniz şu an doğrulanamadı. Hakkınız birazdan otomatik eklenecek.", {
        reason: "verify-unavailable",
      });
    }

    const evaluation = evaluateTransaction(found.transaction, {
      accountToken: appAccountTokenFor(accountId),
      productId,
      transactionId,
      environment: found.environment,
    });
    if (evaluation.status === "wrong-account") {
      throw new HttpsError("permission-denied", "Bu satın alma başka bir cihaza ait.", { reason: "wrong-account" });
    }
    if (evaluation.status !== "ok") {
      throw new HttpsError("failed-precondition", "Ödeme tamamlanmamış görünüyor.", { reason: evaluation.status });
    }

    const result = await ledger.recordPurchase({
      accountId,
      uid,
      productId,
      tokenHash: appStorePurchaseDocId(transactionId),
      evaluation,
      allowCreate: true,
      store: "apple",
    });

    logger.info("App Store satın alması işlendi", {
      uid,
      productId,
      alreadyRedeemed: result.alreadyRedeemed,
      test: evaluation.test,
    });
    return { status: result.alreadyRedeemed ? "already" : "credited", consumed: false, credits: result.credits };
  }
);

/**
 * Bildirimde adı geçen iade edilmiş App Store işlemini uygular. Bildirime GÜVENİLMEZ: işlem bizde kayıtlıysa
 * Apple'a yeniden sorulur; Apple iade tarihini söylüyorsa kullanılmamış hak geri alınır (aynı iade iki kez
 * uygulanmaz, bkz. ledger.applyVoidedPurchases). Uygulanırsa true.
 */
async function applyAppStoreRefund(transactionId) {
  const hash = appStorePurchaseDocId(transactionId);
  const snap = await db.doc(`purchases/${hash}`).get();
  // Bizde kaydı olmayan ya da zaten uygulanmış iade için Apple'a hiç sorulmaz (sahte bildirimler maliyet çıkarmasın).
  if (!snap.exists || snap.data().voided === true) return false;
  const { transaction } = await appStore.getTransaction(transactionId);
  const revokedAt = Number(transaction?.revocationDate);
  if (String(transaction?.transactionId) !== transactionId || !revokedAt) return false;
  const applied = await ledger.applyVoidedPurchases(
    [{ purchaseToken: `apple:${transactionId}`, voidedTimeMillis: revokedAt }],
    purchaseDocId
  );
  return applied > 0;
}

/**
 * App Store Server Notifications (sürüm 2) adresi. App Store Connect → Uygulama → Uygulama Bilgileri →
 * "App Store Sunucu Bildirimleri" alanına bu fonksiyonun adresi yazılır. Yalnızca iade bildirimleriyle
 * ilgilenilir; iade Apple'a yeniden sorularak uygulanır (bkz. applyAppStoreRefund). Apple 200 dışındaki
 * cevaplarda bildirimi bir süre sonra tekrar gönderir; geçici hatada 500 döner.
 */
exports.appStoreNotifications = onRequest(
  { secrets: [appleIapPrivateKey], maxInstances: 2, timeoutSeconds: 60, memory: "256MiB" },
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).send("");
      return;
    }
    const signedPayload = req.body?.signedPayload;
    const transactionId = refundedTransactionIdFrom(signedPayload);
    if (!transactionId) {
      // İade dışındaki bildirimler (ör. TEST, CONSUMPTION_REQUEST) ve okunamayanlar: alındı de, bir şey yapma.
      res.status(200).send("");
      return;
    }
    try {
      const applied = await applyAppStoreRefund(transactionId);
      logger.info("App Store iade bildirimi işlendi", { applied });
      res.status(200).send("");
    } catch (e) {
      logger.error("App Store iade bildirimi işlenemedi", { kind: e.kind, status: e.status, message: e.message });
      res.status(500).send("");
    }
  }
);

/**
 * Bildirim adresine ulaşamamış iadeler için yedek: 6 saatte bir App Store'un iade bildirimi geçmişi
 * taranır (Google'daki syncVoidedPurchases'ın karşılığı). Aynı iade iki kez uygulanmaz.
 */
exports.syncAppleRefunds = onSchedule(
  { schedule: "every 6 hours", timeZone: "Europe/Istanbul", timeoutSeconds: 300, secrets: [appleIapPrivateKey] },
  async () => {
    if (!APPLE_IAP_KEY_ID || !APPLE_IAP_ISSUER_ID) {
      logger.warn("App Store anahtarı tanımlı değil; iadeler kontrol edilmedi (config.js)");
      return;
    }
    const since = Date.now() - 3 * 24 * 60 * 60 * 1000;
    try {
      const { signedPayloads, unauthorized } = await appStore.listRefundNotifications(since);
      if (unauthorized.length) {
        // Uygulama yayınlanana kadar gerçek mağaza 401 döner (normal). Yayından sonra hâlâ görünüyorsa anahtar sorunlu.
        logger.warn("App Store iade geçmişi bir ortamda okunamadı (yetki yok)", { environments: unauthorized });
      }
      const ids = new Set(signedPayloads.map((n) => refundedTransactionIdFrom(n)).filter(Boolean));
      let applied = 0;
      for (const id of ids) {
        try {
          if (await applyAppStoreRefund(id)) applied++;
        } catch (e) {
          logger.error("App Store iadesi uygulanamadı", { kind: e.kind, status: e.status, message: e.message });
        }
      }
      logger.info("App Store iadeleri kontrol edildi", { seen: ids.size, applied });
    } catch (e) {
      logger.error("App Store iadeleri kontrol edilemedi", { kind: e.kind, status: e.status, message: e.message });
    }
  }
);

/**
 * Google Play, yapay zekâ içerik üreten uygulamalarda kullanıcının uygunsuz
 * içeriği uygulama içinden bildirebilmesini şart koşuyor. Bildirimler
 * Firestore'daki "reports" koleksiyonuna düşer, Firebase Console'dan okunur.
 */
exports.reportStory = onCall({ enforceAppCheck: ENFORCE_APP_CHECK }, async (request) => {
  const uid = requireUser(request);
  const data = request.data || {};

  const asString = (v, max) => (typeof v === "string" ? v.slice(0, max) : "");
  const pages = Array.isArray(data.pages)
    ? data.pages
        .slice(0, 4)
        .map((p) => asString(p, 3000))
        .filter((p) => p.length > 0)
    : [];
  if (pages.length === 0) {
    throw new HttpsError("invalid-argument", "Bildirilecek masal bulunamadı.");
  }

  const sent = validateReportImages(data.images);
  const images = (await reserveReportQuota(uid, sent.length > 0)) ? sent : [];

  const report = await db.collection("reports").add({
    uid,
    title: asString(data.title, 120),
    reason: asString(data.reason, 500),
    pages,
    imagePages: images.map((i) => i.page),
    createdAt: FieldValue.serverTimestamp(),
    // Firestore TTL ilkesi bu alana bakarak kaydı otomatik siler (firestore.indexes.json).
    expireAt: expireAtTimestamp(REPORT_TTL_DAYS),
  });

  // Her resim ayrı belgede (belge sınırı 1 MB), bildirimle aynı gün silinir. Console'da
  // reports/{kimlik}/images/{sayfa} → "data" değeri tarayıcının adres çubuğuna yapıştırılarak görülür.
  for (const image of images) {
    try {
      await db.doc(`reports/${report.id}/images/${image.page}`).set({
        data: image.data,
        expireAt: expireAtTimestamp(REPORT_TTL_DAYS),
      });
    } catch (e) {
      logger.error("Bildirim resmi kaydedilemedi", { page: image.page, message: e.message });
    }
  }

  // Başlık çocuğun adını içerebilir: günlüğe yazılmaz.
  logger.warn("Masal bildirildi", { uid, imageCount: images.length, imagesDropped: sent.length - images.length });
  return { ok: true };
});
