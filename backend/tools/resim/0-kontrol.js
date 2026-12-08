// PARA HARCAMAZ, resim çizmez. Anahtarın Firebase'den okunduğunu, fal.ai'nin onu kabul ettiğini ve dört
// denemenin kullanacağı model adreslerini fal.ai'nin ücretsiz fiyat sorgusuyla kontrol eder. backend klasöründe:
//   node tools\resim\0-kontrol.js
const { readKey } = require("./ortak");

const MODELS = ["1-kontext-pro", "2-flux2-dev", "3-flux31-fast", "4-flux3-klein"].map((file) => require(`./${file}`));

async function main() {
  const key = readKey();
  console.log("Anahtar Firebase'den (FAL_API_KEY) okundu.");

  let problems = 0;
  for (const model of MODELS) {
    console.log(`\n${model.name}`);
    // Adresler deneme dosyalarının kendisinden alınır: burada geçen, denemede de aynısıdır.
    for (const endpoint of [model.card("x")[0], model.page("x", "x")[0]]) {
      const res = await fetch(`https://api.fal.ai/v1/models/pricing?endpoint_id=${encodeURIComponent(endpoint)}`, {
        headers: { Authorization: `Key ${key}` },
        signal: AbortSignal.timeout(30_000),
      });
      if (res.status === 401 || res.status === 403) {
        throw new Error(`fal.ai anahtarı kabul etmedi (HTTP ${res.status}).`);
      }
      const price = res.ok ? (await res.json()).prices?.find((p) => p.endpoint_id === endpoint) : null;
      if (!price) problems++;
      console.log(`  ${endpoint}: ${price ? `${price.unit_price} ${price.currency} / ${price.unit}` : `BULUNAMADI (HTTP ${res.status})`}`);
    }
  }

  console.log(problems ? `\n${problems} adreste sorun var; bu çıktıyı Claude'a gönderin.` : "\nHer şey yolunda.");
  if (problems) process.exitCode = 1;
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
