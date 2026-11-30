// Masal resimleri (fal.ai, FLUX.1 Kontext). Firebase'e bağlı değil; `fetchImpl` dışarıdan verilebildiği
// için gerçek ağ olmadan test edilir (test/images.test.js).
//
// Resimler masaldan AYRI ve sayfa sayfa çizilir: masal metni hemen gönderilir, her resim kendi
// çağrısında üretilir (index.js drawStoryPage). 1. sayfa kahramanın "referans" resmidir; diğerleri AYNI
// referansa bakılarak çizilir, böylece kahraman her sayfada aynı kalır.
//
// SÜRE: yavaş ama çalışan bir istek yarıda KESİLMEZ. Yalnızca takılan isteğe karşı sayfa başına tek bir
// üst sınır vardır (PAGE_BUDGET_MS); geçici bir hatadan sonraki ikinci deneme de bu süreyi paylaşır.
//
// GİZLİLİK: istekler `sync_mode` ile gönderilir (fal.ai belgesi: resim veri olarak cevabın içinde döner ve
// çıktı istek geçmişinde tutulmaz). Böylece herkese açık bir resim bağlantısı oluşmaz ve telefon fal.ai'ye
// hiç bağlanmaz: resim sunucumuz üzerinden gider, sunucuda saklanmaz. Ayrıca istek saklanmasın diye
// `X-Fal-Store-IO: 0` gönderilir (doğrudan fal.run çağrısında etkisi canlıda henüz doğrulanmadı;
// gizlilik metni bu yüzden saklama süresini kısaltarak YAZMAZ).

const logger = require("firebase-functions/logger");
const { fetchWithRetry } = require("./retry");

const TEXT_TO_IMAGE_URL = "https://fal.run/fal-ai/flux-pro/kontext/text-to-image";
const EDIT_URL = "https://fal.run/fal-ai/flux-pro/kontext";

const STYLE_SUFFIX =
  "Flat vector illustration, children's storybook style, soft rounded " +
  "shapes, thick clean outlines, warm inviting color palette, no text, no watermark.";

/**
 * Bir sayfanın resmi için en uzun süre. Bekletme süresi değil, takılan isteğin üst sınırı: resim ne
 * zaman gelirse o an gönderilir. Fonksiyonun zaman aşımından (300 sn) küçük olmalı.
 */
const PAGE_BUDGET_MS = 180_000;
/** Bir resmin veri adresi en fazla bu kadar karakter olabilir (yaklaşık 3 MB). */
const MAX_IMAGE_CHARS = 4_000_000;

const IMAGE_DATA_URI = /^data:image\/(jpeg|png);base64,[A-Za-z0-9+/]+={0,2}$/;

/**
 * Bir sayfanın resminin neden olmadığı. Uygulama bu kodlara göre açıklama gösterir
 * (frontend/lib/services/image_notice.dart, ImageIssue).
 */
const REASONS = Object.freeze({
  TIMEOUT: "timeout",
  UNAVAILABLE: "unavailable",
  FILTERED: "filtered",
});

function requestBody(prompt, extra) {
  return {
    prompt,
    num_images: 1,
    output_format: "jpeg",
    sync_mode: true,
    safety_tolerance: "1", // 1 en sıkı (varsayılan 2): uygulama çocuklar için.
    ...extra,
  };
}

function classify(error, signal) {
  if (signal?.aborted || error?.timedOut || error?.name === "TimeoutError" || error?.name === "AbortError") {
    return REASONS.TIMEOUT;
  }
  if (error?.status === 422 && /content.?policy|safety|nsfw|moderat/i.test(error.message)) return REASONS.FILTERED;
  return REASONS.UNAVAILABLE;
}

/**
 * Tek bir sayfanın resmini çizer. HATA FIRLATMAZ: `{ image }` (veri adresi) ya da `{ reason }` döner.
 * [reference] verilmezse 1. sayfadır (kahraman sıfırdan çizilir); verilirse kahraman o resimdeki gibi kalır.
 */
async function drawPageImage({
  characterDescription,
  scene,
  reference = null,
  apiKey,
  budgetMs = PAGE_BUDGET_MS,
  fetchImpl = fetch,
  delayMs = 2000,
}) {
  const url = reference ? EDIT_URL : TEXT_TO_IMAGE_URL;
  const body = reference
    ? requestBody(
        `Keep the exact same character - same face, same colors, same outfit, ` +
          `same art style - as shown in the reference image. Only change the scene, ` +
          `pose and background to: ${scene}. ${STYLE_SUFFIX}`,
        { image_url: reference }
      )
    : requestBody(`${characterDescription}. ${scene}. ${STYLE_SUFFIX}`, { aspect_ratio: "1:1" });

  const budget = new AbortController();
  const timer = setTimeout(() => budget.abort(), budgetMs);
  try {
    const res = await fetchWithRetry(
      url,
      {
        method: "POST",
        headers: { Authorization: `Key ${apiKey}`, "content-type": "application/json", "X-Fal-Store-IO": "0" },
        body: JSON.stringify(body),
      },
      // Tek deneme sürenin tamamını kullanabilir.
      { signal: budget.signal, timeoutMs: budgetMs, delayMs, fetchImpl }
    );
    const data = await res.json();
    if (data?.has_nsfw_concepts?.[0] === true) {
      logger.warn("fal.ai resmi uygunsuz olarak işaretledi");
      return { reason: REASONS.FILTERED };
    }
    const image = data?.images?.[0]?.url;
    if (typeof image !== "string" || image.length > MAX_IMAGE_CHARS || !IMAGE_DATA_URI.test(image)) {
      // Adresin kendisi günlüğe yazılmaz; yalnızca neden reddedildiği.
      logger.error("fal.ai beklenen resim verisini döndürmedi", {
        type: typeof image,
        length: typeof image === "string" ? image.length : null,
        isDataUri: typeof image === "string" && image.startsWith("data:"),
      });
      return { reason: REASONS.UNAVAILABLE };
    }
    return { image };
  } catch (error) {
    const reason = classify(error, budget.signal);
    // Hata gövdesi tarifleri geri yansıtabilir: günlüğe yazılmaz.
    logger.error("fal.ai resmi çizilemedi", { status: error?.status ?? null, reason });
    return { reason };
  } finally {
    clearTimeout(timer);
  }
}

module.exports = { REASONS, PAGE_BUDGET_MS, MAX_IMAGE_CHARS, IMAGE_DATA_URI, drawPageImage };
