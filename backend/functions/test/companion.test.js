const test = require("node:test");
const assert = require("node:assert/strict");
const { pickCompanionName, companionBrief, poolFor, POOLS } = require("../companion");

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

// A/B denemesinde 24 masalın 15'inde çıkan adlar ve onların yazım varyantları: yeni listelerde olmamalı.
const OVERUSED = ["Pamuk", "Pofuk", "Pofuduk", "Pofi", "Bipo", "Bip", "Pip", "Fındık", "Boncuk", "Pıtır"];

test("listeler: ad başına tek sözcük, Türkçe harflerle, makul uzunlukta; hiçbir ad iki listede yok", () => {
  const all = Object.values(POOLS).flat();
  assert.equal(new Set(all).size, all.length, "aynı ad iki yerde");
  for (const name of all) assert.match(name, /^[A-ZÇĞİÖŞÜ][a-zçğıöşü]{1,9}$/u, name);
  for (const name of all) assert.ok(name.length >= 3 && name.length <= 10, name);
});

test("listeler: yeterince büyük; eski sorunlu adlar ve çocuğa söylenen sevgi ekleri yok", () => {
  assert.ok(POOLS.GENERAL.length >= 100, `genel liste ${POOLS.GENERAL.length}`);
  assert.ok(POOLS.ROBOT.length >= 20 && POOLS.UZAY.length >= 20 && POOLS.SIHIR.length >= 20);
  const all = Object.values(POOLS).flat().map((n) => n.toLocaleLowerCase("tr"));
  for (const bad of OVERUSED) assert.ok(!all.includes(bad.toLocaleLowerCase("tr")), `eski ad listede: ${bad}`);
  // "Fındık" kökünden türeyen adlar da olmasın.
  assert.ok(!all.some((n) => n.startsWith("fındık") || n.startsWith("pamuk") || n.startsWith("pofu") || n.startsWith("bipo")));
});

test("tür eşleşmesi: robot, uzaylı ve büyücü kendi listesinden; diğer her şey genel listeden", () => {
  assert.equal(poolFor("Robot"), POOLS.ROBOT);
  assert.equal(poolFor("Sevimli bir robot"), POOLS.ROBOT);
  assert.equal(poolFor("Uzaylı"), POOLS.UZAY);
  assert.equal(poolFor("küçük UZAYLI"), POOLS.UZAY);
  for (const kind of ["Büyücü", "Tekboynuz", "Peri", "sihirbaz"]) assert.equal(poolFor(kind), POOLS.SIHIR, kind);
  for (const kind of ["Köpek", "Kedi", "Tavşan", "Tilki", "Ayı", "Ejderha", "Kardan adam", "", undefined, null]) {
    assert.equal(poolFor(kind), POOLS.GENERAL, String(kind));
  }
});

test("seçilen ad hep ilgili listeden gelir", () => {
  const rng = seeded(11);
  for (let i = 0; i < 300; i++) {
    assert.ok(POOLS.ROBOT.includes(pickCompanionName("Robot", "Ela", rng)));
    assert.ok(POOLS.UZAY.includes(pickCompanionName("Uzaylı", "Ela", rng)));
    assert.ok(POOLS.SIHIR.includes(pickCompanionName("Büyücü", "Ela", rng)));
    assert.ok(POOLS.GENERAL.includes(pickCompanionName("Tavşan", "Ela", rng)));
  }
});

test("seçim: uç değerlerde (0 ve 1) taşmaz; aynı üreteç aynı adı verir", () => {
  for (const v of [0, 0.5, 0.9999999999, 1]) {
    for (const kind of ["Köpek", "Robot", "Uzaylı", "Büyücü"]) assert.ok(pickCompanionName(kind, "Ela", () => v), `${kind} ${v}`);
  }
  assert.equal(pickCompanionName("Köpek", "Ela", seeded(5)), pickCompanionName("Köpek", "Ela", seeded(5)));
  assert.equal(pickCompanionName("Köpek", "Ela", () => 0), POOLS.GENERAL[0]);
  assert.equal(pickCompanionName("Köpek", "Ela", () => 1), POOLS.GENERAL.at(-1));
});

test("çocuğun adıyla aynı ad seçilmez (büyük/küçük harf ve Türkçe i/ı fark etmez)", () => {
  const first = POOLS.GENERAL[0]; // rng() = 0 normalde bunu seçerdi
  assert.notEqual(pickCompanionName("Köpek", first, () => 0), first);
  assert.notEqual(pickCompanionName("Köpek", ` ${first.toLocaleUpperCase("tr")} `, () => 0), first);
  const last = POOLS.GENERAL.at(-1);
  assert.notEqual(pickCompanionName("Köpek", last, () => 1), last);
  // Çocuğun adı hiçbir listede yoksa liste olduğu gibi kullanılır.
  assert.equal(pickCompanionName("Köpek", "Defne", () => 0), first);
  // Çocuğun adı dost listesindeki her ad olsa bile ad seçilebilir.
  for (const name of POOLS.SIHIR) assert.notEqual(pickCompanionName("Büyücü", name, seeded(1)), name);
});

test("çeşitlilik: 30'luk paket gibi art arda masallarda aynı dost adı sık tekrar etmez; tek ad baskın olmaz", () => {
  const rng = seeded(2026);
  const names = Array.from({ length: 2000 }, () => pickCompanionName("Tavşan", "Defne", rng));
  const counts = {};
  for (const n of names) counts[n] = (counts[n] || 0) + 1;
  assert.ok(Math.max(...Object.values(counts)) / names.length < 0.03, "tek bir ad %3'ten fazla çıkmamalı");
  assert.ok(Object.keys(counts).length >= 105, `2000 masalda ${Object.keys(counts).length} farklı ad`);
  // Eskiden (Claude seçerken) 24 masalın 15'i aynı birkaç addı; art arda iki masalda aynı ad ihtimali artık yaklaşık %1.
  let sameNext = 0;
  for (let i = 1; i < names.length; i++) if (names[i] === names[i - 1]) sameNext++;
  assert.ok(sameNext / names.length < 0.03, `art arda aynı ad: ${sameNext}`);
});

test("istek satırı: adı verir, başka ad uydurmamayı ve kesme işaretini söyler", () => {
  const line = companionBrief("Çıtır");
  assert.match(line, /^Dostun adı \(sunucu seçti\): Çıtır\./);
  assert.match(line, /yalnızca bunu kullan, başka bir ad uydurma/);
  assert.match(line, /kesme işaretiyle/);
});
