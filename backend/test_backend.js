// test_backend.js — GÜVENLİK TESTİ
//
// Bu script, uygulamayı kullanmadan fonksiyonu doğrudan çağırmaya çalışır
// (yani bir saldırganın yapacağı şeyi yapar). Çalıştır:
//   node test_backend.js
//
// BEKLENEN SONUÇ: HTTP 401 veya 403 ve "unauthenticated" hatası.
// Eğer bir masal dönerse backend hâlâ herkese açık demektir: deploy'u ve
// Firebase Console > App Check ayarlarını kontrol et.

const FUNCTION_URL =
  "https://europe-west1-masal-app-35811.cloudfunctions.net/generateStory";

const payload = {
  data: {
    childName: "Ela",
    childAge: 6,
    childGender: "kız",
    tema: "Uzay",
    mekan: "Büyük Şato",
    gorev: "Hazine Bul",
    ders: "Cesaret",
    ton: "Komik",
    skipImages: true,
  },
};

async function main() {
  console.log("Uygulama olmadan, kimliksiz istek gönderiliyor...\n");

  const res = await fetch(FUNCTION_URL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  const json = await res.json().catch(() => ({}));

  console.log(`HTTP durum: ${res.status}`);
  console.log(JSON.stringify(json, null, 2));

  if (res.status === 401 || res.status === 403) {
    console.log("\n✅ GÜVENLİ: Kimliksiz istek reddedildi.");
  } else if (res.ok) {
    console.log("\n❌ AÇIK: Fonksiyon kimliksiz isteğe yanıt verdi!");
    process.exitCode = 1;
  }
}

main().catch((err) => {
  console.error("Bir hata oluştu:", err);
});
