const test = require("node:test");
const assert = require("node:assert/strict");
const {
  PAGE_COUNT,
  SYSTEM_PROMPT,
  BALANCE_RATIO,
  lengthGuide,
  buildUserPrompt,
  balancePages,
  pageWordCounts,
  normalizeParagraphs,
} = require("../story");

const input = {
  childName: "Defne",
  childAge: 5,
  childGender: "kız",
  tema: "Dostluk",
  mekan: "Orman",
  gorev: "Kayıp yıldızı bulmak",
  ders: "Paylaşmak",
  ton: "Neşeli",
  mevsim: "Kış",
  dostKarakter: "Tilki",
};

test("uzunluk yaşa göre: küçükler kısa, büyükler daha uzun masal okur", () => {
  assert.deepEqual(lengthGuide(1), { sentences: "6-8", words: "60-80" });
  assert.deepEqual(lengthGuide(3), { sentences: "6-8", words: "60-80" });
  assert.deepEqual(lengthGuide(4), { sentences: "8-10", words: "100-130" });
  assert.deepEqual(lengthGuide(6), { sentences: "8-10", words: "100-130" });
  assert.deepEqual(lengthGuide(7), { sentences: "10-12", words: "130-160" });
  assert.deepEqual(lengthGuide(14), { sentences: "10-12", words: "130-160" });
});

test("istek: seçimler kendi bloğunda; uzunluk talimatı blok DIŞINDA ve yaşa göre", () => {
  const prompt = buildUserPrompt(input);
  const block = prompt.slice(prompt.indexOf("<secimler>"), prompt.indexOf("</secimler>"));
  for (const value of Object.values(input)) assert.ok(block.includes(String(value)), String(value));
  const after = prompt.slice(prompt.indexOf("</secimler>"));
  assert.match(after, /Her sayfa yaklaşık 100-130 kelime \(8-10 cümle\)/);
  assert.match(after, /dört sayfanın uzunluğu birbirine yakın/);
  assert.match(buildUserPrompt({ ...input, childAge: 9 }), /130-160 kelime/);
});

test("sistem komutu güçlü bir hikâye örgüsü ister ve eski kısa uzunluk kuralı kalmadı", () => {
  for (const rule of [
    "Masal tam 4 sayfa",
    "neden-sonuç",
    "kendi fikri, çabası ya da iyiliğiyle çözsün",
    "tesadüf",
    "anlamlı bir iş görsün",
    "Tutarlı ol",
    "son sayfada ona geri dön",
    "dolguyla değil",
    "2-3 kısa paragrafa böl",
    "uzunluğu birbirine yakın",
  ]) {
    assert.ok(SYSTEM_PROMPT.includes(rule), `eksik: ${rule}`);
  }
  assert.ok(!SYSTEM_PROMPT.includes("4-5 cümle"), "eski uzunluk kuralı istekteki yaşa göre hedefle çelişir");
  assert.equal(PAGE_COUNT, 4);
});

test("paragraflar tek tipe getirilir: aralarında bir boş satır, fazla boşluk yok", () => {
  assert.equal(normalizeParagraphs("  Bir.\nİki.\n\n\n  Üç.  "), "Bir.\n\nİki.\n\nÜç.");
  assert.equal(normalizeParagraphs("Tek paragraf."), "Tek paragraf.");
});

const sentences = (n, prefix) => Array.from({ length: n }, (_, i) => `${prefix} ${i + 1} burada güzel bir cümle var.`).join(" ");
const allSentences = (pages) => pages.flatMap((p) => p.text.split(/\n\n|(?<=\.) (?=[A-ZÇĞİÖŞÜ])/)).map((s) => s.trim());

test("dengeli sayfalar olduğu gibi kalır (sayfa sınırları hikâyenin kendi bölümleridir)", () => {
  const pages = [1, 2, 3, 4].map((n) => ({ text: sentences(8 + (n % 2), `Sayfa${n}`), scene_prompt: `s${n}` }));
  const { pages: out, moved } = balancePages(pages);
  assert.equal(moved, 0);
  assert.deepEqual(out.map((p) => p.text), pages.map((p) => p.text));
});

test("belirgin dengesizlikte cümleler komşu sayfaya kayar; hiçbir cümle kaybolmaz, bölünmez, sırası değişmez", () => {
  const pages = [
    { text: sentences(2, "A"), scene_prompt: "s1" },
    { text: `${sentences(8, "B")}\n\n${sentences(8, "C")}`, scene_prompt: "s2" },
    { text: sentences(9, "D"), scene_prompt: "s3" },
    { text: sentences(3, "E"), scene_prompt: "s4" },
  ];
  const { pages: out, moved } = balancePages(pages);
  assert.ok(moved > 0);
  const counts = pageWordCounts(out);
  assert.ok(Math.max(...counts) <= Math.min(...counts) * BALANCE_RATIO, `hâlâ dengesiz: ${counts}`);
  assert.deepEqual(allSentences(out), allSentences(pages), "cümleler aynı ve aynı sırada");
  assert.deepEqual(out.map((p) => p.scene_prompt), ["s1", "s2", "s3", "s4"]);
  assert.equal(pageWordCounts(out).reduce((a, b) => a + b), pageWordCounts(pages).reduce((a, b) => a + b));
});

test("konuşmalar cümle ortasından bölünmez", () => {
  const talk = '"Hadi gidelim!" dedi Ece. Tilki kuyruğunu salladı. "Ben de geliyorum," diye bağırdı.';
  const pages = [
    { text: talk, scene_prompt: "" },
    { text: `${talk} ${talk} ${talk} ${talk} ${talk}`, scene_prompt: "" },
    { text: `${talk} ${talk}`, scene_prompt: "" },
    { text: `${talk} ${talk}`, scene_prompt: "" },
  ];
  const { pages: out } = balancePages(pages);
  for (const p of out) {
    assert.ok(!/^dedi|^diye/m.test(p.text), `konuşma bölündü: ${p.text}`);
    assert.ok(!/(^|\n)Hadi gidelim/.test(p.text));
  }
});

test("tek cümlelik sayfalar boşaltılmaz", () => {
  const pages = [
    { text: "Kısa.", scene_prompt: "" },
    { text: sentences(12, "Uzun"), scene_prompt: "" },
    { text: "Kısa.", scene_prompt: "" },
    { text: "Kısa.", scene_prompt: "" },
  ];
  const { pages: out } = balancePages(pages);
  for (const p of out) assert.ok(p.text.trim().length > 0);
});
