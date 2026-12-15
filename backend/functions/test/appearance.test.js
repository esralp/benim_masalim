const test = require("node:test");
const assert = require("node:assert/strict");
const {
  pickAppearance,
  appearanceBrief,
  resolveCharacterDescription,
  fallbackDescription,
  MAX_DESCRIPTION_CHARS,
  POOLS,
} = require("../appearance");

// Tekrarlanabilir rastgele sayı üreteci (mulberry32).
function seeded(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const key = (a) => JSON.stringify([a.skin, a.hair, a.eyes, a.feature, a.outfitColors]);

test("görünüm: her alan dolu; saç şablonunda yer tutucu kalmaz; kıyafet iki renk", () => {
  for (const gender of ["kız", "erkek"]) {
    const rng = seeded(7);
    for (let i = 0; i < 500; i++) {
      const a = pickAppearance(gender, rng);
      for (const field of ["skin", "hair", "eyes"]) assert.ok(a[field] && typeof a[field] === "string", field);
      assert.ok(a.feature === null || (typeof a.feature === "string" && a.feature.length > 0));
      assert.ok(!a.hair.includes("{"), a.hair);
      assert.match(a.hair, /(black|brown|blond|auburn)/);
      assert.equal(a.outfitColors.length, 2);
      assert.notEqual(a.outfitColors[0], a.outfitColors[1]);
    }
  }
});

test("görünüm: aynı üreteç aynı sonucu verir; uç değerlerde (0 ve 1'e çok yakın) taşmaz", () => {
  assert.equal(key(pickAppearance("kız", seeded(42))), key(pickAppearance("kız", seeded(42))));
  for (const v of [0, 0.5, 0.9999999999, 1]) {
    const a = pickAppearance("erkek", () => v);
    assert.ok(a.skin && a.hair && a.eyes && a.outfitColors[0] && a.outfitColors[1], String(v));
  }
});

test("görünüm: saç modeli cinsiyete uygun havuzdan gelir", () => {
  const boys = new Set(POOLS.HAIR_STYLE.erkek.map(([t]) => t));
  const girls = new Set(POOLS.HAIR_STYLE.kiz.map(([t]) => t));
  const rng = seeded(3);
  const colorless = (hair) => [...POOLS.HAIR_COLOR.map(([c]) => c)].reduce((h, c) => h.replace(c, "{c}"), hair);
  for (let i = 0; i < 300; i++) {
    assert.ok(boys.has(colorless(pickAppearance("erkek", rng).hair)));
    assert.ok(girls.has(colorless(pickAppearance("kız", rng).hair)));
  }
  assert.ok(![...boys].some((t) => girls.has(t)), "kız ve erkek havuzları karışmamalı");
  // Bilinmeyen cinsiyette (validation.js zaten yalnızca kız/erkek kabul eder) erkek havuzu kullanılır, patlamaz.
  assert.ok(pickAppearance("başka", seeded(1)).hair);
});

test("çeşitlilik: aynı kahramanın art arda masalları da, farklı çocuklar da birbirine benzemez", () => {
  const rng = seeded(2026);
  const runs = Array.from({ length: 1000 }, () => pickAppearance("erkek", rng));
  assert.ok(new Set(runs.map(key)).size > 950, "1000 masalın neredeyse hepsi farklı görünmeli");
  // Tek bir özellik çoğunluğu tutmamalı (eski sorun: herkes aynı saç ve göz).
  const share = (pick) => {
    const counts = {};
    for (const r of runs) counts[pick(r)] = (counts[pick(r)] || 0) + 1;
    return Math.max(...Object.values(counts)) / runs.length;
  };
  assert.ok(share((r) => r.skin) < 0.3, "ten");
  assert.ok(share((r) => r.hair) < 0.15, "saç modeli ve rengi");
  assert.ok(share((r) => r.eyes) < 0.25, "göz");
  assert.ok(share((r) => r.outfitColors.join()) < 0.15, "kıyafet renkleri");
  // Art arda iki masalda tüm özelliklerin aynı çıkma ihtimali yok denecek kadar az.
  let sameTraits = 0;
  for (let i = 1; i < runs.length; i++) {
    if (runs[i].skin === runs[i - 1].skin && runs[i].hair === runs[i - 1].hair && runs[i].eyes === runs[i - 1].eyes) sameTraits++;
  }
  assert.ok(sameTraits < 5, `art arda aynı ten+saç+göz: ${sameTraits}`);
});

test("çeşitlilik: havuzlarda gerçekten çok seçenek var", () => {
  assert.ok(POOLS.SKIN.length >= 6);
  assert.ok(POOLS.HAIR_COLOR.length >= 7);
  assert.ok(POOLS.HAIR_STYLE.erkek.length >= 8 && POOLS.HAIR_STYLE.kiz.length >= 10);
  assert.ok(POOLS.EYES.length >= 7);
  assert.ok(POOLS.FEATURE.length >= 8);
  assert.ok(POOLS.OUTFIT_COLORS.length >= 12);
  for (const pool of [POOLS.SKIN, POOLS.HAIR_COLOR, POOLS.EYES, POOLS.FEATURE, ...Object.values(POOLS.HAIR_STYLE)]) {
    for (const [, weight] of pool) assert.ok(weight > 0);
  }
  for (const [template] of [...POOLS.HAIR_STYLE.erkek, ...POOLS.HAIR_STYLE.kiz]) assert.ok(template.includes("{c}"), template);
});

test("havuzlar yalnızca İngilizce, çocuğa uygun, adsız sözlerdir (fal.ai'ye gider)", () => {
  const all = [
    ...POOLS.SKIN,
    ...POOLS.HAIR_COLOR,
    ...POOLS.HAIR_STYLE.erkek,
    ...POOLS.HAIR_STYLE.kiz,
    ...POOLS.EYES,
    ...POOLS.FEATURE.filter(([v]) => v),
    ...POOLS.OUTFIT_COLORS.map((pair) => [pair.join(" "), 1]),
  ].map(([text]) => text);
  for (const text of all) assert.match(text, /^[a-z{}\- ]+$/, text);
});

test("istek satırları: dört özellik ve iki kıyafet rengi; ayrıntı yoksa 'yok'", () => {
  const a = { skin: "fair skin", hair: "long wavy auburn hair", eyes: "blue eyes", feature: "round glasses", outfitColors: ["pink", "gray"] };
  const brief = appearanceBrief(a);
  for (const part of ["- Ten: fair skin", "- Saç: long wavy auburn hair", "- Göz: blue eyes", "- Ayırt edici ayrıntı: round glasses", "pink ve gray"]) {
    assert.ok(brief.includes(part), part);
  }
  assert.match(appearanceBrief({ ...a, feature: null }), /Ayırt edici ayrıntı: yok \(ekleme\)/);
});

// ─── Claude'un yazdığı tarifin doğrulanması ───

const look = { skin: "olive skin", hair: "short wavy chestnut brown hair", eyes: "bright hazel eyes", feature: "freckles across the nose and cheeks", outfitColors: ["teal", "orange"] };
const who = { childAge: 5, childGender: "erkek" };
const good =
  "a 5-year-old boy with olive skin, short wavy chestnut brown hair, bright hazel eyes, freckles across the nose and cheeks, " +
  "wearing a teal raincoat, orange trousers and brown boots";

test("tarif: seçilen görünümü içeren İngilizce tarif olduğu gibi kullanılır", () => {
  assert.deepEqual(resolveCharacterDescription(good, look, who), { text: good, usedFallback: false });
  // Noktalama, büyük/küçük harf ve fazla boşluk fark yaratmaz.
  const loose = "A 5-Year-Old boy: Olive  skin, short, wavy chestnut-brown hair, bright hazel eyes, freckles across the nose and cheeks, in a teal coat.";
  assert.equal(resolveCharacterDescription(`  ${loose}  `, look, who).usedFallback, false);
  // Ayrıntı seçilmediyse (null) tarifte olması gerekmez.
  assert.equal(resolveCharacterDescription(good, { ...look, feature: null }, who).usedFallback, false);
});

test("tarif: A/B denemesindeki taşma (Türkçe iskelet metni) yakalanır ve sunucunun tarifi kullanılır", () => {
  const overflow = "Pıtır sürekli ninni gibi mırıldanır. Nakarat: 'Uyu köyüm, uyu' sayfa 1, 3, 4.";
  const out = resolveCharacterDescription(overflow, look, who);
  assert.equal(out.usedFallback, true);
  assert.equal(out.text, fallbackDescription(look, who));
  assert.doesNotMatch(out.text, /[çğıİöşüÇĞÖŞÜ]/);
});

test("tarif: boş, eksik, çok uzun, 'year-old' içermeyen ya da seçilen özelliği atlayan tarif elenir", () => {
  const cases = {
    boş: "",
    boşluk: "   ",
    yok: undefined,
    sayı: 42,
    "yaşsız": good.replace("5-year-old", "small"),
    "saçı değiştirmiş": good.replace("short wavy chestnut brown hair", "messy black hair"),
    "gözü atlamış": good.replace("bright hazel eyes, ", ""),
    "teni atlamış": good.replace("olive skin, ", ""),
    "ayrıntıyı atlamış": good.replace("freckles across the nose and cheeks, ", ""),
    "çok uzun": `${good} ${"and a very long extra detail ".repeat(30)}`,
  };
  assert.ok(cases["çok uzun"].length > MAX_DESCRIPTION_CHARS);
  for (const [name, value] of Object.entries(cases)) {
    const out = resolveCharacterDescription(value, look, who);
    assert.equal(out.usedFallback, true, name);
    assert.equal(out.text, fallbackDescription(look, who), name);
  }
});

test("sunucunun tarifi: yaş, cinsiyet, dört özellik ve kıyafet renkleri; ayrıntı yoksa yazılmaz", () => {
  const girl = fallbackDescription(look, { childAge: 6, childGender: "kız" });
  assert.match(girl, /^a 6-year-old girl with olive skin, short wavy chestnut brown hair, bright hazel eyes, freckles across the nose and cheeks, wearing a teal sweater, orange trousers and comfortable shoes$/);
  assert.match(fallbackDescription(look, who), /^a 5-year-old boy with /);
  const plain = fallbackDescription({ ...look, feature: null }, who);
  assert.ok(!plain.includes("null") && !plain.includes(", ,"));
  // Kendi doğrulamasından geçer.
  assert.equal(resolveCharacterDescription(girl, look, { childAge: 6, childGender: "kız" }).usedFallback, false);
});
