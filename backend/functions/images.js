// Masal resimleri (fal.ai; kullanılan model config.js → IMAGE_MODEL). Firebase'e bağlı değil; `fetchImpl`
// dışarıdan verilebildiği için gerçek ağ olmadan test edilir (test/images.test.js).
//
// Resimler masaldan AYRI ve sayfa sayfa çizilir: masal metni hemen gönderilir, her resim kendi
// çağrısında üretilir (index.js drawStoryPage).
//
// TUTARLILIK: önce bir "karakter kartı" çizilir (kahraman ve dostu düz zeminde); sayfalar AYNI karta
// bakılarak çizilir. Yüz, saç, ten ve vücut sabittir; kıyafet yalnızca sahne gerektirirse değişir. Karta
// ek olarak her istekte iki karakterin yazılı tarifi de gider. Eski uygulamalar kart istemez; onlarda
// 1. sayfa referanstır.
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
const { IMAGE_MODEL } = require("./config");

// Kullandığımız üç model, öncelik sırasıyla (karar: 8 Aralık 2026; denemeler tools/resim/). Etkin olan
// config.js → IMAGE_MODEL. Hepsinin güvenlik filtresi açık ve en sıkı ayardadır; sayfalar kare çizilir.
const MODELS = Object.freeze({
  "flux3-klein": {
    textToImage: "https://fal.run/blackforestlabs/flux-3/klein/text-to-image",
    edit: "https://fal.run/blackforestlabs/flux-3/klein/edit-image",
    // İstem genişletme kapalı: model bizim yazdığımız tarifin dışına çıkmasın.
    settings: { image_size: "square_hd", enable_safety_checker: true, enable_prompt_expansion: false },
    reference: (image) => ({ image_urls: [image] }),
  },
  "flux31-fast": {
    textToImage: "https://fal.run/blackforestlabs/flux-3.1/fast/text-to-image",
    edit: "https://fal.run/blackforestlabs/flux-3.1/fast/edit-image",
    // safety_tolerance: 0 en sıkı (varsayılan 2).
    settings: { resolution: "1k", aspect_ratio: "1:1", safety_tolerance: 0, enable_prompt_expansion: false },
    reference: (image) => ({ image_urls: [image] }),
  },
  "kontext-pro": {
    textToImage: "https://fal.run/fal-ai/flux-pro/kontext/text-to-image",
    edit: "https://fal.run/fal-ai/flux-pro/kontext",
    // safety_tolerance: "1" en sıkı (varsayılan "2").
    settings: { num_images: 1, safety_tolerance: "1" },
    textOnly: { aspect_ratio: "1:1" },
    reference: (image) => ({ image_url: image }),
  },
});

const STYLE_SUFFIX =
  "Flat vector illustration, children's storybook style, soft rounded " +
  "shapes, thick clean outlines, warm inviting color palette, no text, no watermark. " +
  "Wholesome and gentle; the child is always fully and modestly dressed.";

/**
 * Bir sayfanın resmi için en uzun süre. Bekletme süresi değil, takılan isteğin üst sınırı: resim ne
 * zaman gelirse o an gönderilir. Fonksiyonun zaman aşımından (300 sn) küçük olmalı.
 */
const PAGE_BUDGET_MS = 180_000;
/** Bir resmin veri adresi en fazla bu kadar karakter olabilir (yaklaşık 3 MB). */
const MAX_IMAGE_CHARS = 4_000_000;

const IMAGE_DATA_URI = /^data:image\/(jpeg|png);base64,[A-Za-z0-9+/]+={0,2}$/;

/**
 * Uygulamadan gelen resmi BAYTLARINDAN yeniden kurar; JPEG ya da PNG değilse null.
 *
 * Referans resmin parmak izi baytlar üzerinden karşılaştırılır, base64 yazımı ise istemcinin elindedir:
 * sona eklenen fazladan bir karakter baytları değiştirmez ama resim modelini hataya düşürebilir, hata da
 * hak iadesi demektir. Modele bu yüzden istemcinin yazdığı metin değil, bu metin gider.
 */
function canonicalImage(dataUri) {
  const bytes = Buffer.from(dataUri.slice(dataUri.indexOf(",") + 1), "base64");
  let type = null;
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) type = "jpeg";
  else if (bytes.subarray(0, 4).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47]))) type = "png";
  return type ? `data:image/${type};base64,${bytes.toString("base64")}` : null;
}

/**
 * Bir sayfanın resminin neden olmadığı. Uygulama bu kodlara göre açıklama gösterir
 * (frontend/lib/services/image_notice.dart, ImageIssue).
 */
const REASONS = Object.freeze({
  TIMEOUT: "timeout",
  UNAVAILABLE: "unavailable",
  FILTERED: "filtered",
});

function requestBody(model, prompt, reference) {
  return {
    prompt,
    output_format: "jpeg",
    sync_mode: true,
    ...model.settings,
    ...(reference ? model.reference(reference) : model.textOnly),
  };
}

/** Tarif sonundaki noktayı atar (cümleler birleşince ".." olmasın). */
const bare = (text) => String(text ?? "").trim().replace(/[.\s]+$/, "");

/** Karakter kartı: sayfaların referansı. Karakterler tam boy, düz zeminde; sahne ve eşya yok. */
function cardPrompt({ characterDescription, companionDescription }) {
  const who = bare(companionDescription)
    ? `two characters standing side by side with a clear gap between them. ` +
      `The child: ${bare(characterDescription)}. The child's companion: ${bare(companionDescription)}.`
    : `one character. The child: ${bare(characterDescription)}.`;
  return (
    `Character reference sheet for a children's picture book, showing ${who} ` +
    `Full body, front view, friendly relaxed pose, plain light cream background, no scenery, no props, ` +
    `no labels. ${STYLE_SUFFIX}`
  );
}

/** Referanssız sayfa (eski uygulamalarda 1. sayfa): karakterler tariften çizilir. */
function firstPagePrompt({ characterDescription, companionDescription, companionPresent, scene }) {
  const companion =
    companionPresent && bare(companionDescription) ? `The companion: ${bare(companionDescription)}. ` : "";
  return `The child: ${bare(characterDescription)}. ${companion}Scene: ${bare(scene)}. ${STYLE_SUFFIX}`;
}

/** Referans resme (karakter kartı ya da 1. sayfa) bakılarak çizilen sayfa. */
function referencedPagePrompt({ characterDescription, companionDescription, companionPresent, scene }) {
  let companion = "";
  if (bare(companionDescription)) {
    companion = companionPresent
      ? `The companion is in this scene and must have exactly this look, identical to the reference ` +
        `wherever it appears there: ${bare(companionDescription)}. `
      : `The companion is not in this scene; do not draw it. `;
  }
  return (
    `Create a new storybook illustration of this scene: ${bare(scene)}. ` +
    `The reference image shows what the characters look like. The child must keep exactly the same face, ` +
    `hairstyle, hair color, eye color, skin tone, age and body proportions: ${bare(characterDescription)}. ` +
    `Keep the same outfit unless the scene calls for different clothing. ${companion}` +
    `Draw a complete background and natural new poses; do not copy the reference's background or layout. ` +
    STYLE_SUFFIX
  );
}

function classify(error, signal) {
  if (signal?.aborted || error?.timedOut || error?.name === "TimeoutError" || error?.name === "AbortError") {
    return REASONS.TIMEOUT;
  }
  if (error?.status === 422 && /content.?policy|safety|nsfw|moderat/i.test(error.message)) return REASONS.FILTERED;
  return REASONS.UNAVAILABLE;
}

/**
 * Tek bir resim çizer. HATA FIRLATMAZ: `{ image }` (veri adresi) ya da `{ reason }` döner.
 * [card] true ise karakter kartıdır ([scene] gerekmez). Değilse sayfadır: [reference] verilirse
 * karakterler o resimdeki gibi kalır. [companionPresent]: dost karakter bu sahnede var mı.
 */
async function drawPageImage({
  characterDescription,
  companionDescription = "",
  companionPresent = false,
  card = false,
  scene,
  reference = null,
  apiKey,
  budgetMs = PAGE_BUDGET_MS,
  fetchImpl = fetch,
  delayMs = 2000,
  model = IMAGE_MODEL,
}) {
  const characters = { characterDescription, companionDescription, companionPresent, scene };
  const chosen = MODELS[model];
  const url = reference ? chosen.edit : chosen.textToImage;
  let prompt;
  if (reference) prompt = referencedPagePrompt(characters);
  else prompt = card ? cardPrompt(characters) : firstPagePrompt(characters);
  const body = requestBody(chosen, prompt, reference);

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

// cardPrompt ve referencedPagePrompt ayrıca tools/resim/ (model denemesi) içindir.
module.exports = {
  MODELS,
  REASONS,
  PAGE_BUDGET_MS,
  MAX_IMAGE_CHARS,
  IMAGE_DATA_URI,
  canonicalImage,
  drawPageImage,
  cardPrompt,
  referencedPagePrompt,
};
