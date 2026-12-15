// Kahraman görünümü denemesi: resim modeli seçilen görünümleri gerçekten çiziyor mu?
// DİKKAT: gerçek fal.ai isteği atar ve fal bakiyesinden para harcar (FLUX 3 Klein, kart başına ~0,009 $).
// Anahtar Firebase'den (FAL_API_KEY) okunur, hiçbir yere yazdırılmaz. backend klasöründe:
//
//   node tools\resim\5-gorunum.js --kuru     istemleri yazdırır, fal.ai'ye GİTMEZ, ücretsiz
//   node tools\resim\5-gorunum.js            6 rastgele görünüm, 6 kart (~0,05 $)
//   node tools\resim\5-gorunum.js eski       ESKİ davranış: 6 kartın hepsi aynı "tipik" tarifle (~0,05 $)
//   node tools\resim\5-gorunum.js 10         kart sayısını değiştirir (en fazla 12)
//
// Karşılaştırma: önce "eski", sonra yeni çalıştırılır. "Eski"de aynı istemle çizilen yüzler birbirine çok
// benziyorsa sorun resim modelinin kendisindedir; yeni görünümlerde yüzler ve saçlar ayrışıyorsa çözüm işe
// yarıyordur. Sonuç cikti/gorunum.html dosyasında; kartların altında fal.ai'ye giden tarif yazar.
// Klasör `functions` dışında olduğu için yayımlanmaz.

const fs = require("fs");
const path = require("path");
const { execSync } = require("child_process");
const { cardPrompt } = require("../../functions/images");
const { pickAppearance, fallbackDescription } = require("../../functions/appearance");
const { readKey, draw, escapeHtml, money, STYLE, OUT_DIR } = require("./ortak");

const args = process.argv.slice(2);
const dry = args.includes("--kuru");
const old = args.includes("eski");
const count = Math.min(12, Number(args.find((a) => /^\d+$/.test(a))) || 6);
const COST = 0.009;

// Eskiden Claude'un her çocuğa yazdığı tipik tarif (A/B denemesindeki 24 masaldan).
const OLD_TYPICAL =
  "a 5-year-old boy with light olive skin, short messy dark brown hair, big brown eyes, rosy cheeks, " +
  "wearing a yellow raincoat, a teal scarf, dark blue trousers and red boots";

const cards = Array.from({ length: count }, (_, i) => {
  if (old) return { gender: "erkek", description: OLD_TYPICAL };
  const gender = i % 2 === 0 ? "erkek" : "kız";
  const who = { childAge: 5, childGender: gender };
  return { gender, description: fallbackDescription(pickAppearance(gender), who) };
});

const prompt = (card) => cardPrompt({ characterDescription: card.description, companionDescription: "" });

if (dry) {
  cards.forEach((card, i) => console.log(`${i + 1}. ${prompt(card)}\n`));
  console.log(`${count} kart, tahmini ${money(count * COST)} (bu kuru çalıştırmada para harcanmadı).`);
  process.exit(0);
}

async function main() {
  const key = readKey();
  const dir = path.join(OUT_DIR, old ? "gorunum-eski" : "gorunum");
  fs.mkdirSync(dir, { recursive: true });
  const items = [];
  for (const [i, card] of cards.entries()) {
    const file = `kart${i + 1}.jpg`;
    fs.rmSync(path.join(dir, file), { force: true });
    try {
      const { bytes, seconds } = await draw(
        ["blackforestlabs/flux-3/klein/text-to-image", { prompt: prompt(card), image_size: "square_hd", enable_safety_checker: true, enable_prompt_expansion: false }],
        key
      );
      fs.writeFileSync(path.join(dir, file), bytes);
      console.log(`  kart ${i + 1}: ${seconds.toFixed(1)} sn`);
      items.push({ ok: true, file, card });
    } catch (error) {
      console.log(`  kart ${i + 1}: OLMADI - ${error.message}`);
      items.push({ ok: false, error: error.message, card });
    }
  }
  const cell = (item) =>
    `<td width="33%">${item.ok ? `<img src="${path.basename(dir)}/${item.file}">` : `olmadı: ${escapeHtml(item.error)}`}<br><small>${escapeHtml(item.card.description)}</small></td>`;
  const rows = [];
  for (let i = 0; i < items.length; i += 3) rows.push(`<tr>${items.slice(i, i + 3).map(cell).join("")}</tr>`);
  const drawn = items.filter((i) => i.ok).length;
  const file = path.join(OUT_DIR, old ? "gorunum-eski.html" : "gorunum.html");
  fs.writeFileSync(
    file,
    `<!doctype html>${STYLE}<title>Görünüm denemesi</title><h2>${old ? "ESKİ: aynı tarif" : "YENİ: rastgele görünümler"}</h2>
<p>${drawn}/${items.length} kart · tahmini ${money(drawn * COST)}</p><table>${rows.join("")}</table>`
  );
  console.log(`\n${drawn} kart çizildi, tahmini harcama ${money(drawn * COST)}\nSonuç: ${file}`);
  if (process.platform === "win32" && process.stdout.isTTY) execSync(`start "" "${file}"`);
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
