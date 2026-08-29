const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { setGlobalOptions } = require("firebase-functions/v2");
const logger = require("firebase-functions/logger");

// API anahtarları Firebase Secret Manager'da saklanacak, kod içinde hiç
// açık yazılmayacak. Kurulum adımları README.md dosyasında.
const claudeApiKey = defineSecret("CLAUDE_API_KEY");
const falApiKey = defineSecret("FAL_API_KEY");

setGlobalOptions({
  region: "europe-west1",
  timeoutSeconds: 300,
  memory: "512MiB",
});

const CLAUDE_MODEL = "claude-sonnet-5";

/**
 * Claude'dan JSON formatında masal metni ister.
 * character_description: kahramanın sabit görsel tanımı (tüm sayfalarda aynı kalır)
 * pages: her sayfanın metni + o sahneye özel görsel açıklaması
 */
function buildUserPrompt(input) {
  const {
    childName,
    childAge,
    childGender,
    mekan,
    gorev,
    ders,
    ton,
    mevsim,
    dostKarakter,
  } = input;

  return `${childName} isimli, ${childAge} yaşında bir çocuk için Türkçe bir masal yaz.

Masalın özellikleri:
- Mekan: ${mekan}
- Görev/Mesele: ${gorev}
- Verilecek ders: ${ders}
- Ton: ${ton}
- Mevsim/Hava durumu: ${mevsim}
- Dost/Yoldaş karakter: ${dostKarakter}
- Çocuğun cinsiyeti: ${childGender}

Kurallar:
- Kahraman ${childName} olsun.
- Masal tam olarak 4 sayfa olsun.
- Her sayfa 2-4 cümle içersin, ${childAge} yaşındaki bir çocuğun rahatça anlayacağı basit ve akıcı bir dille yazılsın.
- İçerik her zaman çocuğa uygun, şiddet/korku içermeyen, güvenli olsun.

SADECE aşağıdaki JSON formatında yanıt ver. Başka hiçbir açıklama, giriş cümlesi, markdown backtick (\`\`\`) veya ek metin EKLEME:

{
  "character_description": "Kahramanın sabit fiziksel görünüş tanımı (saç rengi, ten rengi, kıyafet, yaklaşık yaş görünümü) - İngilizce, bir görsel üretim aracına verilecek, tüm sayfalarda birebir aynı kullanılacak",
  "pages": [
    { "page": 1, "text": "...", "scene_prompt": "Bu sayfadaki sahnenin İngilizce açıklaması - sadece ortam, aksiyon ve duygu, karakterin fiziksel tanımını TEKRAR ETME" },
    { "page": 2, "text": "...", "scene_prompt": "..." },
    { "page": 3, "text": "...", "scene_prompt": "..." },
    { "page": 4, "text": "...", "scene_prompt": "..." }
  ]
}`;
}

async function callClaude(input, apiKey) {
  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-api-key": apiKey,
      "anthropic-version": "2023-06-01",
    },
    body: JSON.stringify({
      model: CLAUDE_MODEL,
      max_tokens: 2000,
      messages: [{ role: "user", content: buildUserPrompt(input) }],
    }),
  });

  if (!res.ok) {
    const errText = await res.text();
    logger.error("Claude API hatası", errText);
    throw new HttpsError("internal", "Masal metni üretilemedi.");
  }

  const data = await res.json();
  const textBlock = data.content?.find((block) => block.type === "text");
  const rawText = textBlock?.text ?? "";

  if (!rawText) {
    logger.error("Claude'dan metin bloğu bulunamadı", JSON.stringify(data));
    throw new HttpsError(
      "internal",
      `Claude yanıtı beklenmedik. Tam yanıt: ${JSON.stringify(data).slice(0, 800)}`
    );
  }

  let parsed;
  try {
    const cleaned = rawText.replace(/```json|```/g, "").trim();
    parsed = JSON.parse(cleaned);
  } catch (e) {
    logger.error("JSON ayrıştırma hatası", rawText);
    throw new HttpsError(
      "internal",
      `Masal metni ayrıştırılamadı. Ham metin: ${rawText.slice(0, 800)}`
    );
  }

  if (!parsed.character_description || !Array.isArray(parsed.pages)) {
    throw new HttpsError("internal", "Masal formatı beklenmedik.");
  }

  return parsed;
}

const STYLE_SUFFIX =
  "Flat vector illustration, children's storybook style, soft rounded " +
  "shapes, thick clean outlines, warm inviting color palette, no text, no watermark.";

/**
 * 1. sayfa için: karakterin "referans" görselini sıfırdan üretir.
 * Bu görsel, sonraki sayfalar için tutarlılık referansı olacak.
 */
async function generateReferenceImage(characterDescription, scenePrompt, apiKey) {
  const fullPrompt = `${characterDescription}. ${scenePrompt}. ${STYLE_SUFFIX}`;

  const res = await fetch("https://fal.run/fal-ai/flux-pro/kontext/text-to-image", {
    method: "POST",
    headers: {
      Authorization: `Key ${apiKey}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({ prompt: fullPrompt }),
  });

  if (!res.ok) {
    const errText = await res.text();
    logger.error("fal.ai (text-to-image) hatası", errText);
    throw new HttpsError("internal", "Referans görsel üretilemedi.");
  }

  const data = await res.json();
  const imageUrl = data.images?.[0]?.url;
  if (!imageUrl) {
    throw new HttpsError("internal", "Görsel URL'si alınamadı.");
  }
  return imageUrl;
}

/**
 * 2, 3, 4. sayfalar için: referans görseldeki karakteri koruyarak
 * sadece sahneyi/pozu değiştirir (gerçek karakter tutarlılığı buradan geliyor).
 */
async function editSceneKeepingCharacter(referenceImageUrl, scenePrompt, apiKey) {
  const editPrompt =
    `Keep the exact same character - same face, same colors, same outfit, ` +
    `same art style - as shown in the reference image. Only change the scene, ` +
    `pose and background to: ${scenePrompt}. ${STYLE_SUFFIX}`;

  const res = await fetch("https://fal.run/fal-ai/flux-pro/kontext", {
    method: "POST",
    headers: {
      Authorization: `Key ${apiKey}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({ prompt: editPrompt, image_url: referenceImageUrl }),
  });

  if (!res.ok) {
    const errText = await res.text();
    logger.error("fal.ai (image-to-image) hatası", errText);
    throw new HttpsError("internal", "Sayfa görseli üretilemedi.");
  }

  const data = await res.json();
  const imageUrl = data.images?.[0]?.url;
  if (!imageUrl) {
    throw new HttpsError("internal", "Görsel URL'si alınamadı.");
  }
  return imageUrl;
}

exports.generateStory = onCall(
  { secrets: [claudeApiKey, falApiKey] },
  async (request) => {
    const input = request.data;

    // Temel doğrulama - eksik veri varsa erken hata ver
    const required = ["childName", "childAge", "mekan", "gorev", "ders", "ton"];
    for (const field of required) {
      if (!input[field]) {
        throw new HttpsError("invalid-argument", `Eksik alan: ${field}`);
      }
    }

    logger.info("Masal üretimi başladı", { childName: input.childName });

    // 1. Claude'dan masal metnini al
    const story = await callClaude(input, claudeApiKey.value());

    // DEBUG: sadece metni test etmek için (görsel üretimini atlar, hızlı+ücretsiz)
    if (input.skipImages) {
      logger.info("Görseller atlandı (debug modu)", { childName: input.childName });
      return { debug: true, story };
    }

    const fk = falApiKey.value();

    // 2. Önce 1. sayfanın "referans" görselini üret (karakterin ilk hali)
    const [firstPage, ...restPages] = story.pages;
    const referenceImageUrl = await generateReferenceImage(
      story.character_description,
      firstPage.scene_prompt,
      fk
    );

    // 3. Diğer sayfaları, referans görseldeki karakteri koruyarak üret.
    // Sıralı değil paralel çalıştırıyoruz ama hepsi AYNI referansa bakıyor
    // (birbirine değil) - bu, sapmanın (drift) birikmesini engelliyor.
    const restImageUrls = await Promise.all(
      restPages.map((page) =>
        editSceneKeepingCharacter(referenceImageUrl, page.scene_prompt, fk)
      )
    );

    const pagesWithImages = [
      { page: firstPage.page, text: firstPage.text, imageUrl: referenceImageUrl },
      ...restPages.map((page, i) => ({
        page: page.page,
        text: page.text,
        imageUrl: restImageUrls[i],
      })),
    ].sort((a, b) => a.page - b.page);

    logger.info("Masal üretimi tamamlandı", { childName: input.childName });

    return { pages: pagesWithImages };
  }
);
