// Dost karakterin adı. Saf fonksiyonlar (Firebase'e bağlı değil); testleri test/companion.test.js'te.
//
// SORUN: adı her seferinde Claude uyduruyordu ve hep aynı birkaç adı seçiyordu (24 masalın 15'inde Pamuk,
// Pofuk/Pofuduk/Pofi, Bipo ya da Fındık; Tavşana da Köpeğe de Pamuk, Robota da Uzaylıya da Bipo). 30'luk paketi
// alan biri bunu fark eder. ÇÖZÜM: ad sunucuda her masal için bir listeden seçilir ve isteğe yazılır
// (story.js); Claude yalnızca onu kullanır. Liste dost türüne göre ayrılır, çocuğun adıyla aynı ad seçilmez.
//
// Eski sorunlu adlar (Pamuk, Pofuk, Bipo, Fındık, Boncuk, Pıtır ...) bilerek listelerde YOK: yeni masallar
// eskilerden farklı hissettirsin. Listeler kısa, Türkçe okunuşu kolay ve çocuğa uygun sözcüklerdir; tanınmış
// bir çizgi film ya da marka karakteri adı içermez. Liste büyüdükçe iki masalda aynı adın çıkma ihtimali düşer.

/** Hayvan ve genel dostlar (varsayılan; "Kendi Kahramanınızı Yaratın" ile yazılanlar da buradan seçer). */
const GENERAL = [
  "Çıtır", "Tıpış", "Zıpır", "Cırcır", "Minnoş", "Tonton", "Tomurcuk", "Pırpır", "Patpat", "Topaç",
  "Kıpır", "Mırnav", "Hapşu", "Fiyonk", "Cümbüş", "Yumak", "Püskül", "Tombik", "Bıdık", "Pembiş",
  "Kuzu", "Şeker", "Tarçın", "Zeytin", "Fıstık", "Badem", "Ceviz", "Kestane", "Elma", "Limon",
  "Nane", "Lokum", "Simit", "Çilek", "Kiraz", "Mısır", "Karpuz", "Portakal", "Mandalina", "Kayısı",
  "Şeftali", "Üzüm", "Armut", "Muz", "Kakao", "Kurabiye", "Gofret", "Bisküvi", "Helva", "Çikolata",
  "Mercimek", "Nohut", "Fasulye", "Bezelye", "Havuç", "Patates", "Poğaça", "Gözleme", "Çörek", "Kaymak",
  "Ayran", "Sütlaç", "Kömür", "Duman", "Gölge", "Bulut", "Çisenti", "Şimşek", "Esinti", "Sis",
  "Çakıl", "Mantar", "Yosun", "Yonca", "Kekik", "Kozalak", "Palamut", "Tüy", "Pati", "Benek",
  "Çizgi", "Yumuş", "Cimcime", "Fırfır", "Cicibiş", "Mırmır", "Tıkırtı", "Çıngırak", "Hoplak", "Gıdıklı",
  "Kıkır", "Fısıltı", "Gümbür", "Çatır", "Şakır", "Şıngır", "Işıltı", "Kıvırcık", "Alaca", "Karamel",
  "Krema", "Kaşar", "Sakız", "Kıtır", "Kırıntı", "Çırpı", "Tırtıl", "Ponpon", "Cıvıl",
];

/** Robotlar. */
const ROBOT = [
  "Çıtçıt", "Vızvız", "Tıkır", "Cıvata", "Dişli", "Pilli", "Vidalı", "Devre", "Volt", "Kıvılcım",
  "Tıngır", "Çınçın", "Gıcır", "Çip", "Bayt", "Piksel", "Kablo", "Sensör", "Antenli", "Mıknatıs",
  "Tekerlek", "Zımba", "Ampul", "Kıpkıp", "Çarklı", "Düğme",
];

/** Uzaylılar ve uzay dostları. */
const UZAY = [
  "Zuzu", "Vuvu", "Lumo", "Ziko", "Miko", "Zeko", "Kozmo", "Orbi", "Parıltı", "Pırıl",
  "Gezgin", "Meteor", "Astro", "Nebula", "Galaksi", "Uydu", "Yörünge", "Fırıldak", "Kuyruklu", "Zıpzıp",
];

/** Büyücüler, perilerle tekboynuzlar: sihirli ve değerli taş adları. */
const SIHIR = [
  "Efsun", "Tılsım", "Sedef", "Bilge", "Gümüş", "Zümrüt", "Mühür", "Işıl", "Sümbül", "Ezgi",
  "Dolunay", "Gökkuşağı", "Yakut", "Mercan", "Pırıltı", "Hilal", "Kehribar", "Ametist", "Akik", "Firuze",
];

/** Dost türünü (ya da ebeveynin yazdığı serbest metni) uygun listeye bağlar. Yazı ada hiç yansıtılmaz. */
const KINDS = [
  [/robot|makine|android/, ROBOT],
  [/uzayl|uzay|gezegen|ufo/, UZAY],
  [/büyücü|sihirbaz|peri|tekboynuz|unicorn/, SIHIR],
];

function poolFor(dostKarakter) {
  const text = String(dostKarakter ?? "").toLocaleLowerCase("tr");
  return (KINDS.find(([pattern]) => pattern.test(text)) ?? [null, GENERAL])[1];
}

const same = (a, b) => String(a).toLocaleLowerCase("tr") === String(b ?? "").trim().toLocaleLowerCase("tr");

/**
 * Bir masal için dostun adı. [dostKarakter]: seçilen ya da yazılan dost türü; [childName]: kahramanın adı
 * (aynı ad seçilmez); [rng] 0 ≤ rng() < 1 üretir (test içindir; 1 gelirse de taşmaz).
 */
function pickCompanionName(dostKarakter, childName, rng = Math.random) {
  const pool = poolFor(dostKarakter).filter((name) => !same(name, childName));
  return pool[Math.min(pool.length - 1, Math.floor(rng() * pool.length))];
}

/** İstek metnine eklenen satır (buildUserPrompt). */
function companionBrief(name) {
  return `Dostun adı (sunucu seçti): ${name}. Dost karakterin adı olarak yalnızca bunu kullan, başka bir ad uydurma; adına gelen ekleri kesme işaretiyle ayır.`;
}

module.exports = {
  pickCompanionName,
  companionBrief,
  // Test için listeler.
  POOLS: { GENERAL, ROBOT, UZAY, SIHIR },
  poolFor,
};
