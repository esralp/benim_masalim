// Kahramanın görünümü. Saf fonksiyonlar (Firebase'e bağlı değil); testleri test/appearance.test.js'te.
//
// SORUN: görünümü her seferinde Claude yazıyordu ve her çocuğa aynı "tipik" yüzü veriyordu (ince koyu kahverengi
// saç, iri kahverengi göz, zeytin ten, sarı yağmurluk...). Alperen de Mehmet de, bugünkü masal da yarınki de
// aynı çocuğa benziyordu. ÇÖZÜM: ten, saç, göz, ayırt edici ayrıntı ve kıyafet renkleri sunucuda her masal
// için rastgele seçilir; Claude bunları aynen İngilizce tarife yazar (story.js) ve yalnızca yaşı ile kıyafetin
// türünü ekler. Resim modeline giden yazı böylece her masalda farklıdır.
//
// Aynı çocuğun masalları da birbirinden farklı görünür (seçim masal başınadır, çocuğa bağlı değildir). Çocuğun
// her masalda aynı görünmesi istenirse tek değişiklik: pickAppearance'a adı + cinsiyetten türetilen sabit bir
// rastgele sayı üreteci vermek (index.js callClaude).
//
// Tarifler fal.ai'ye gider: çocuğun adı ya da kişisel bilgisi içermez, yalnızca genel görünüş sözleridir.

/** Ağırlıklı seçim. [rng] 0 ≤ rng() < 1 üretir (test içindir; 1 gelirse de taşmaz). */
function pickWeighted(items, rng) {
  const total = items.reduce((sum, [, weight]) => sum + weight, 0);
  let point = rng() * total;
  for (const [value, weight] of items) {
    point -= weight;
    if (point < 0) return value;
  }
  return items[items.length - 1][0];
}

// Havuzlar Türkiye'deki çocukları yansıtır (koyu saç ve gözler daha sık, açık ve renkli olanlar da var).
// Ten ifadeleri birbirinin içinde geçmez; saç şablonlarındaki {c} saç rengi yerine konur.
const SKIN = [
  ["fair skin", 2],
  ["light skin", 3],
  ["light olive skin", 3],
  ["olive skin", 3],
  ["golden tan skin", 2],
  ["warm brown skin", 1.5],
];

const HAIR_COLOR = [
  ["jet black", 2.5],
  ["dark brown", 4],
  ["chestnut brown", 3],
  ["light brown", 2],
  ["dark blond", 1.2],
  ["golden blond", 1],
  ["auburn", 1],
];

const HAIR_STYLE = {
  erkek: [
    ["short straight {c} hair", 3],
    ["short wavy {c} hair", 3],
    ["short curly {c} hair", 2],
    ["messy tousled {c} hair", 2],
    ["neat side-parted {c} hair", 2],
    ["very short buzz-cut {c} hair", 1.5],
    ["medium-length shaggy {c} hair", 2],
    ["{c} hair in a short cut with a fringe", 2],
  ],
  kiz: [
    ["long straight {c} hair", 2.5],
    ["long wavy {c} hair", 2.5],
    ["shoulder-length curly {c} hair", 2],
    ["a chin-length {c} bob with a fringe", 2],
    ["{c} hair in two braids", 2],
    ["{c} hair in two high pigtails", 2],
    ["{c} hair in a high ponytail", 2],
    ["{c} hair in a long side braid", 1.5],
    ["{c} hair in two small buns", 1.5],
    ["short wavy {c} hair with a headband", 1],
  ],
};

const EYES = [
  ["big dark brown eyes", 3],
  ["almond-shaped dark brown eyes", 2],
  ["round brown eyes", 3],
  ["bright hazel eyes", 2],
  ["light brown eyes", 2],
  ["green eyes", 1.2],
  ["blue eyes", 1],
];

// null: ayırt edici ayrıntı yok. Hepsi çocuğa yakışan, nötr ayrıntılardır.
const FEATURE = [
  ["freckles across the nose and cheeks", 2],
  ["small round glasses", 1.5],
  ["a small gap between the front teeth", 1],
  ["dimples when smiling", 1.5],
  ["a tiny mole on one cheek", 1],
  ["rosy round cheeks", 2],
  ["thick eyebrows", 1.5],
  [null, 1.5],
];

// Kıyafetin iki rengi. Eskiden Claude hep sarı yağmurluk, kırmızı bot ve turkuaz renkleri seçiyordu.
const OUTFIT_COLORS = [
  ["mustard yellow", "navy blue"],
  ["forest green", "cream"],
  ["coral red", "denim blue"],
  ["teal", "orange"],
  ["purple", "pale yellow"],
  ["sky blue", "white"],
  ["burgundy", "beige"],
  ["olive green", "rust orange"],
  ["bright pink", "gray"],
  ["turquoise", "red"],
  ["lime green", "brown"],
  ["maroon", "light blue"],
];

const genderKey = (gender) => (gender === "kız" ? "kiz" : "erkek");

/**
 * Bir masal için rastgele görünüm. [gender]: "kız" ya da "erkek" (validation.js ikisine izin verir).
 * Döner: { skin, hair, eyes, feature (null olabilir), outfitColors: [ana, ikinci] }.
 */
function pickAppearance(gender, rng = Math.random) {
  const color = pickWeighted(HAIR_COLOR, rng);
  return {
    skin: pickWeighted(SKIN, rng),
    hair: pickWeighted(HAIR_STYLE[genderKey(gender)], rng).replace("{c}", color),
    eyes: pickWeighted(EYES, rng),
    feature: pickWeighted(FEATURE, rng),
    outfitColors: OUTFIT_COLORS[Math.min(OUTFIT_COLORS.length - 1, Math.floor(rng() * OUTFIT_COLORS.length))],
  };
}

/** İstek metnine eklenen görünüm satırları (buildUserPrompt). */
function appearanceBrief(appearance) {
  const [main, second] = appearance.outfitColors;
  return [
    "Kahramanın görünümü (sunucu seçti; ten, saç, göz ve ayırt edici ayrıntıyı değiştirme ya da daha \"tipik\" bir görünüme çevirme):",
    `- Ten: ${appearance.skin}`,
    `- Saç: ${appearance.hair}`,
    `- Göz: ${appearance.eyes}`,
    `- Ayırt edici ayrıntı: ${appearance.feature ?? "yok (ekleme)"}`,
    `- Kıyafetin renkleri: ${main} ve ${second} (kıyafetin türünü masalın temasına ve mevsimine göre sen seç)`,
  ].join("\n");
}

const TURKISH_LETTERS = /[çğıİöşüÇĞÖŞÜ]/;
const MAX_DESCRIPTION_CHARS = 600;

// Karşılaştırmada büyük/küçük harf, noktalama ve fazla boşluk yok sayılır ("short, wavy" = "short wavy").
const squash = (text) => String(text).toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();

const personWord = (gender) => (gender === "kız" ? "girl" : "boy");

/** Claude'un yazamadığı ya da bozduğu tarif yerine sunucunun kurduğu tarif (kıyafet sade ve genel). */
function fallbackDescription(appearance, { childAge, childGender }) {
  const [main, second] = appearance.outfitColors;
  const parts = [appearance.skin, appearance.hair, appearance.eyes, appearance.feature].filter(Boolean);
  return (
    `a ${childAge}-year-old ${personWord(childGender)} with ${parts.join(", ")}, ` +
    `wearing a ${main} sweater, ${second} trousers and comfortable shoes`
  );
}

/**
 * Claude'un yazdığı `character_description` kullanılabilir mi, değilse sunucunun tarifi. Kullanılabilir:
 * yalnızca İngilizce (Türkçe harf yok; A/B denemesinde bir masalda iskelet metni buraya taşmıştı), makul
 * uzunlukta, "N-year-old" ile başlayan bir tarif ve sunucunun seçtiği ten, saç, göz ve ayrıntı sözlerinin
 * hepsini içeriyor. Böylece masal hiçbir zaman görünüm yüzünden başarısız olmaz ve resim modeline hep
 * seçilen görünüm gider.
 * Döner: { text, usedFallback }.
 */
function resolveCharacterDescription(description, appearance, who) {
  const text = typeof description === "string" ? description.trim() : "";
  const squashed = squash(text);
  const required = [appearance.skin, appearance.hair, appearance.eyes, appearance.feature].filter(Boolean);
  const usable =
    text.length > 0 &&
    text.length <= MAX_DESCRIPTION_CHARS &&
    !TURKISH_LETTERS.test(text) &&
    /year[- ]old/i.test(text) &&
    required.every((part) => squashed.includes(squash(part)));
  return usable
    ? { text, usedFallback: false }
    : { text: fallbackDescription(appearance, who), usedFallback: true };
}

module.exports = {
  pickAppearance,
  appearanceBrief,
  resolveCharacterDescription,
  fallbackDescription,
  MAX_DESCRIPTION_CHARS,
  // Test için havuzlar.
  POOLS: { SKIN, HAIR_COLOR, HAIR_STYLE, EYES, FEATURE, OUTFIT_COLORS },
};
