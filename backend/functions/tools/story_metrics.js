// Masal metni için kaba ölçümler (tools/story-ab.js). Bunlar GÖSTERGEDİR, hüküm değil: sayılar bir
// sorunu işaret ediyorsa metni okuyup karar verin. Saf fonksiyonlar; testleri test/story_v2.test.js'te.

const NOT_LETTER_BEFORE = "(?<![\\p{L}])";
const NOT_LETTER_AFTER = "(?![\\p{L}])";

const words = (text) => (text.match(/\S+/g) || []).length;

// Cümle sonu: . ! ? … (ardından kapanan tırnak olabilir), boşluk ve büyük harfle (ya da açılan tırnak /
// konuşma çizgisiyle) başlayan yeni cümle; story.js'teki bölücüyle aynı.
const SENTENCE_BREAK = /(?<=[.!?…]["”’']?)\s+(?=["“‘'—–-]?[A-ZÇĞİÖŞÜ])/u;

function toSentences(pages) {
  return pages
    .flatMap((p) => p.text.split(/\n\s*\n/))
    .flatMap((paragraph) => paragraph.split(SENTENCE_BREAK))
    .map((s) => s.trim())
    .filter(Boolean);
}

const escapeRegExp = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

// "Duyguyu söyleme, göster" kuralının gösterge listesi: etiket gibi duran duygu bildirimleri.
const EMOTION_LABELS = new RegExp(
  `${NOT_LETTER_BEFORE}(heyecanlandı|heyecanlanmıştı|mutlu oldu|mutlu hissetti|mutlu hissediyordu|mutluydu|çok mutlu|korktu|korkmuştu|korkuyordu|üzüldü|üzgündü|sevindi|şaşırdı|kızdı|utandı|merak etti|endişelendi|gurur duydu)${NOT_LETTER_AFTER}`,
  "giu"
);

// Dersin cümleyle ilan edildiğini gösteren kalıplar ("ders gösterilir, söylenmez" kuralı): "öğrendi ki",
// "bu masalın dersi" gibi açık kalıplar ve genel hüküm cümlesi ekleri ("devam etmektir", "dinlemekmiş",
// "paylaşmaktır": -mak/-mek + tır/mış). A/B denemesinde eski kalıplar yalnızca açık olanları yakalıyor,
// "Adil olmak, herkesi dinlemekmiş" gibi cümleleri kaçırıyordu. "Demek ki" çıkarıldı: sıradan bir bağlaç.
const MORAL_STATED = new RegExp(
  `${NOT_LETTER_BEFORE}(öğrendi ki|anladı ki|unutma ki|işte bu yüzden|bu masalın dersi|dersi öğrendi|önemli olduğunu (?:anladı|öğrendi)|ne kadar önemli|[\\p{L}]+(?:mak|mek)(?:tır|tir|mış|miş))${NOT_LETTER_AFTER}`,
  "giu"
);

// Yönergedeki terimler masal metnine sızmamalı.
const TERM_LEAKS = ["iskelet", "omurga", "merak anı", "ilk deneme", "ikinci deneme", "üçüncü deneme", "nakarat", "plot_outline"];

// <ornek> bölümünden kopyalama göstergeleri (istekte zaten geçiyorlarsa sayılmaz).
// Sözcük başı sınırlıdır ("kirpik" kirpi sayılmasın); "Diken" yalnızca büyük harfli ad olarak aranır
// ("dikenli çalı" sızıntı değildir).
const EXAMPLE_WORDS = [
  { label: "Diken", re: new RegExp(`${NOT_LETTER_BEFORE}Diken${NOT_LETTER_AFTER}`, "u") },
  { label: "kirpi", re: new RegExp(`${NOT_LETTER_BEFORE}kirpi(?!k)`, "iu") },
  // Türkçede kabak → kabağı (ünsüz yumuşaması): ikisi de aranır.
  { label: "kabak", re: new RegExp(`${NOT_LETTER_BEFORE}kaba[kğ]`, "iu") },
  { label: "tok, tok, tok", re: /tok, tok, tok/i },
];

function countMatches(text, regex) {
  return (text.match(regex) || []).length;
}

/** En uzun, [predicate]'i sağlayan ardışık dizinin uzunluğu. */
function longestRun(items, predicate) {
  let best = 0;
  let run = 0;
  for (const item of items) {
    run = predicate(item) ? run + 1 : 0;
    best = Math.max(best, run);
  }
  return best;
}

/**
 * [pages]: [{text}]; [childName]: kahramanın adı; [selections]: istekteki seçim değerleri (örnek
 * sızıntısı sayımında, seçilmiş bir kelime sızıntı sayılmasın diye).
 */
function computeMetrics({ pages, childName, selections = [] }) {
  const pageWords = pages.map((p) => words(p.text));
  const total = pageWords.reduce((a, b) => a + b, 0);
  const sentences = toSentences(pages);
  const sentenceLengths = sentences.map(words);
  const fullText = pages.map((p) => p.text).join("\n\n");
  const lowerFull = fullText.toLocaleLowerCase("tr");
  const picked = selections.join(" ").toLocaleLowerCase("tr");

  const nameRe = new RegExp(`${NOT_LETTER_BEFORE}${escapeRegExp(childName)}${NOT_LETTER_AFTER}`, "iu");
  const nameStartRe = new RegExp(`^["“‘'—–-]?${escapeRegExp(childName)}${NOT_LETTER_AFTER}`, "iu");

  return {
    pageWords,
    totalWords: total,
    balance: Math.min(...pageWords) > 0 ? +(Math.max(...pageWords) / Math.min(...pageWords)).toFixed(2) : null,
    sentences: sentences.length,
    avgSentenceWords: sentences.length ? +(total / sentences.length).toFixed(1) : 0,
    shortSentenceShare: sentences.length ? +(sentenceLengths.filter((n) => n <= 3).length / sentences.length).toFixed(2) : 0,
    longestShortRun: longestRun(sentenceLengths, (n) => n <= 3),
    nameSentenceShare: sentences.length ? +(sentences.filter((s) => nameRe.test(s)).length / sentences.length).toFixed(2) : 0,
    nameStarts: sentences.filter((s) => nameStartRe.test(s)).length,
    emotionLabels: countMatches(fullText, EMOTION_LABELS),
    moralStated: countMatches(fullText, MORAL_STATED),
    termLeaks: TERM_LEAKS.filter((t) => lowerFull.includes(t)),
    exampleLeaks: EXAMPLE_WORDS.filter(({ label, re }) => re.test(fullText) && !picked.includes(label.toLocaleLowerCase("tr"))).map(({ label }) => label),
    dialogParagraphs: fullText.split(/\n\s*\n/).filter((p) => /["“”]/.test(p)).length,
  };
}

module.exports = { computeMetrics, toSentences, words, longestRun, EMOTION_LABELS, MORAL_STATED, TERM_LEAKS, EXAMPLE_WORDS };
