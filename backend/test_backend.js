// test_backend.js
//
// Bu dosyayı backend klasörünün İÇİNE (functions'ın değil, bir üst
// klasöre, README.md ile aynı yere) koy ve şu komutla çalıştır:
//   node test_backend.js
//
// Not: Görsel üretimi dahil olduğu için 20-40 saniye sürebilir, sabırlı ol.

const FUNCTION_URL =
  "https://europe-west1-masal-app-35811.cloudfunctions.net/generateStory";

const payload = {
  data: {
    childName: "Ela",
    childAge: 6,
    childGender: "kız",
    mekan: "Büyülü Orman",
    gorev: "Kayıp bir yıldızı bulma",
    ders: "Cesaret",
    ton: "Macera dolu",
    mevsim: "Yıldızlı gece",
    dostKarakter: "Konuşan bir tilki",
    skipImages: false, // önce sadece metni test edelim - hızlı ve ücretsiz
  },
};

async function main() {
  console.log("İstek gönderiliyor, lütfen bekleyin (20-40 saniye sürebilir)...\n");

  const startTime = Date.now();

  const res = await fetch(FUNCTION_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });

  const elapsed = ((Date.now() - startTime) / 1000).toFixed(1);
  const json = await res.json();

  console.log(`Yanıt geldi (${elapsed} saniye sürdü), HTTP durum: ${res.status}\n`);
  console.log(JSON.stringify(json, null, 2));
}

main().catch((err) => {
  console.error("Bir hata oluştu:", err);
});
