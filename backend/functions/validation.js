// Girdi doğrulama. Firebase'e bağımlı olmayan saf fonksiyonlar: bu yüzden
// `npm test` ile gerçek Firebase olmadan test edilebilir.

const { HttpsError } = require("firebase-functions/v2/https");
const { IMAGE_DATA_URI } = require("./images");

// Uygulamadaki giriş kutularıyla aynı kural: sadece Türkçe harfler ve boşluk.
// Uygulamadaki kısıtlama tek başına yetmez, çünkü biri uygulamayı atlayıp
// sunucuya doğrudan istek atabilir. Asıl kontrol burada yapılmalı.
const SAFE_TEXT = /^[a-zA-ZğüşıöçĞÜŞİÖÇâîûÂÎÛ ]+$/;
const ALLOWED_GENDERS = ["kız", "erkek"];
const MIN_AGE = 1;
const MAX_AGE = 14;

// ─── ÇOCUĞA UYGUN OLMAYAN İÇERİK FİLTRESİ ───
// "Kendi ... Yarat" kutularına serbest metin yazılabiliyor. System prompt
// zaten uygunsuz değerleri yumuşatıyor, bu liste ise ikinci bir güvenlik
// katmanı: modele hiç ulaşmadan açıkça uygunsuz ya da talimat gibi görünen
// girdileri reddeder.
//
// Sözcükler blocked_words.json'da; uygulama da aynı listeyle (content_filter.dart)
// kullanıcı "Ekle"ye bastığı anda denetler. Buradaki denetim, uygulamayı atlayıp
// doğrudan gelen istekler ve eski uygulama sürümleri için.
//
// "kan", "savaş", "silah" gibi masallarda meşru geçebilen sözcükler listede yok
// (onları system prompt yönetiyor). Madde, şiddet gibi sözcükler TAM eşleşir
// ("Kumarbaz Kedi", "Terörden Uzak" engellenmez); küfürler kelime başından
// eşleşir, böylece ekli ve bitişik hâller (piçler, siktirgit) de yakalanır.
const BLOCKED = require("./blocked_words.json");

const TURKISH_LETTERS = /[çÇşŞğĞöÖüÜıİ]/;
const FOLD_MAP = { ç: "c", ş: "s", ğ: "g", ö: "o", ü: "u", â: "a", î: "i", û: "u" };

/** Türkçe küçük harf: İ→i, I→ı (dilin varsayılan küçültmesi I'yı i yapar). */
function lowerTr(text) {
  return text.replace(/İ/g, "i").replace(/I/g, "ı").toLowerCase();
}

/**
 * Sadeleştirme: ç/ş/ğ/ö/ü/â/î/û → c/s/g/o/u/a/i/u, birleşik işaretler atılır, art arda üç ya da
 * daha fazla aynı harf teke iner ("siiiktir"; doğal çift harfler korunur: "book", "Ammar" küfre
 * dönmesin). ı KORUNUR: ı→i yapılsaydı "sıkıcı", "sıkıştı" gibi yaygın sözcükler küfre benzerdi.
 */
function foldWord(word) {
  return word
    .replace(/[çşğöüâîû]/g, (c) => FOLD_MAP[c])
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/(.)\1{2,}/g, "$1");
}

/**
 * Metnin sadeleştirilmiş kelimeleri, iki okumayla: Türkçe kuralıyla ve "I aslında i" diye.
 * İkincisi Türkçe klavye kullanmadan büyük harfle yazılan "INTIHAR", "SIKTIR" içindir; Türkçe
 * harf içeren kelimede ("SIKIŞTI") I, ı olarak kalır.
 */
function readings(text) {
  const raw = text.trim().split(/\s+/).filter(Boolean);
  const tr = raw.map((w) => foldWord(lowerTr(w)));
  const en = raw.map((w) => (w.includes("I") && !TURKISH_LETTERS.test(w) ? foldWord(w.toLowerCase()) : foldWord(lowerTr(w))));
  return [tr, en];
}

/** Liste girdisinin sadeleştirilmiş biçimi ve ı yerine i yazılmış hâli ("gerizekali", "amcik"). */
function entryForms(list) {
  const out = new Set();
  for (const entry of list) {
    const folded = foldWord(lowerTr(entry.replace(/\s+/g, "")));
    out.add(folded);
    out.add(foldWord(folded.replace(/ı/g, "i")));
  }
  return [...out];
}

const BLOCKED_WORDS = new Set(entryForms(BLOCKED.words));
const BLOCKED_PREFIXES = entryForms(BLOCKED.prefixes);
const BLOCKED_JOINED = entryForms(BLOCKED.joined);
// Model talimatını bozmaya çalışan ifadeler (yalnızca sunucuda; tam eşleşme değil, içerme).
const BLOCKED_PHRASES = ["talimat", "yok say", "ignore", "instruction", "prompt", "jailbreak", "system"];

function hasBlockedWord(words) {
  for (let i = 0; i < words.length; i++) {
    const w = words[i];
    if (BLOCKED_WORDS.has(w) || BLOCKED_PREFIXES.some((p) => w.startsWith(p))) return true;
    // Bu kelimeden başlayıp boşluklar atılınca: "o r o s p u", "amına koyayım".
    const rest = foldWord(words.slice(i).join(""));
    if (BLOCKED_JOINED.some((j) => rest.startsWith(j))) return true;
  }
  return false;
}

function isBlocked(text) {
  return readings(text).some((words) => {
    const spaced = words.join(" ");
    return BLOCKED_PHRASES.some((p) => spaced.includes(p)) || hasBlockedWord(words);
  });
}

function cleanText(value, field, { required = true, maxLen = 40 } = {}) {
  if (value === undefined || value === null || value === "") {
    if (required) throw new HttpsError("invalid-argument", `Eksik alan: ${field}`);
    return "";
  }
  if (typeof value !== "string") {
    throw new HttpsError("invalid-argument", `Geçersiz alan: ${field}`);
  }
  const text = value.replace(/\s+/g, " ").trim().normalize("NFC");
  if (text.length === 0 && required) {
    throw new HttpsError("invalid-argument", `Eksik alan: ${field}`);
  }
  if (text.length > maxLen || (text.length > 0 && !SAFE_TEXT.test(text))) {
    throw new HttpsError("invalid-argument", `Geçersiz alan: ${field}`);
  }
  if (text.length > 0 && isBlocked(text)) {
    throw new HttpsError("invalid-argument", "Bu seçim masal için uygun değil. Lütfen başka bir şey deneyin.");
  }
  return text;
}

/** Yaşı sadece sayı ya da sayısal metin olarak kabul eder (true, [], null gibi değerleri reddeder). */
function parseAge(raw) {
  let n = NaN;
  if (typeof raw === "number") n = raw;
  else if (typeof raw === "string" && /^\d{1,2}$/.test(raw.trim())) n = Number(raw);
  if (!Number.isInteger(n) || n < MIN_AGE || n > MAX_AGE) {
    throw new HttpsError("invalid-argument", "Geçersiz alan: childAge");
  }
  return n;
}

function validateStoryInput(data) {
  if (!data || typeof data !== "object") {
    throw new HttpsError("invalid-argument", "Geçersiz istek.");
  }
  const childAge = parseAge(data.childAge);
  // Türkçe büyük/küçük harf kuralı: "KIZ" → "kız" (JS'in varsayılan toLowerCase'i "kiz" yapardı).
  const childGender = String(data.childGender ?? "").trim().toLocaleLowerCase("tr");
  if (!ALLOWED_GENDERS.includes(childGender)) {
    throw new HttpsError("invalid-argument", "Geçersiz alan: childGender");
  }
  return {
    childName: cleanText(data.childName, "childName", { maxLen: 30 }),
    childAge,
    childGender,
    tema: cleanText(data.tema, "tema"),
    mekan: cleanText(data.mekan, "mekan"),
    gorev: cleanText(data.gorev, "gorev"),
    ders: cleanText(data.ders, "ders"),
    ton: cleanText(data.ton, "ton"),
    mevsim: cleanText(data.mevsim, "mevsim", { required: false }) || "Güneşli",
    dostKarakter: cleanText(data.dostKarakter, "dostKarakter", { required: false }) || "Sevimli bir tilki",
    // Uygulama yalnızca resmi VERİ olarak alabildiğini bildirir. Resim üretilip üretilmeyeceğine sunucu
    // karar verir (config.js IMAGES_ENABLED): istemci resmi açtıramaz. Eski sürümlerin gönderdiği
    // `skipImages` artık okunmaz; onlar bu alanı göndermediği için resimsiz masal alır.
    inlineImages: data.inlineImages === true,
  };
}

const REQUEST_ID = /^[a-f0-9]{32}$/;

/** Uygulamanın ürettiği masal isteği numarası; eski sürümler göndermez (null). */
function validateRequestId(value) {
  if (value === undefined || value === null) return null;
  if (typeof value !== "string" || !REQUEST_ID.test(value)) {
    throw new HttpsError("invalid-argument", "Geçersiz istek.");
  }
  return value;
}

/** Bir bildirimle gönderilebilecek en büyük resim (veri adresi uzunluğu; Firestore belgesi 1 MB altı). */
const MAX_REPORT_IMAGE_CHARS = 950_000;

/** Bildirimdeki resimler: en fazla 4 sayfa; bozuk, büyük ya da yinelenen girdiler atlanır. */
function validateReportImages(value) {
  if (!Array.isArray(value)) return [];
  const byPage = new Map();
  for (const item of value.slice(0, 4)) {
    const page = item?.page;
    const data = item?.data;
    if (!Number.isInteger(page) || page < 1 || page > 4) continue;
    if (typeof data !== "string" || data.length > MAX_REPORT_IMAGE_CHARS || !IMAGE_DATA_URI.test(data)) continue;
    byPage.set(page, data);
  }
  return [...byPage].map(([page, data]) => ({ page, data }));
}

module.exports = {
  SAFE_TEXT,
  ALLOWED_GENDERS,
  MAX_REPORT_IMAGE_CHARS,
  cleanText,
  parseAge,
  validateStoryInput,
  validateRequestId,
  validateReportImages,
  isBlocked,
};
