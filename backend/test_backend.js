// test_backend.js — GÜVENLİK TESTİ
//
// Bu script, uygulamayı kullanmadan fonksiyonu doğrudan çağırmaya çalışır
// (yani bir saldırganın yapacağı şeyi yapar). Çalıştır:
//   node test_backend.js
//
// BEKLENEN SONUÇ: HTTP 401 veya 403 (kimliksiz istek reddedilmeli).
//
// Çıkış kodları (CI / script'lerde kullanılabilir):
//   0 = GÜVENLİ    (401/403: istek reddedildi)
//   1 = AÇIK       (istek kabul edildi, masal döndü!)
//   2 = BELİRSİZ   (başka bir cevap geldi: fonksiyon deploy edilmemiş, bozuk
//                   ya da ağ sorunu olabilir. Güvenli OLDUĞU anlamına gelmez.)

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
  } else {
    // 404 (deploy edilmemiş), 5xx (fonksiyon çöküyor), 400 (istek biçimi) vb.
    // Bu cevaplar "güvenli" anlamına GELMEZ: sessizce geçmeyelim.
    console.log(
      `\n⚠️ BELİRSİZ: Beklenen 401/403 yerine ${res.status} geldi. ` +
        "Fonksiyon deploy edilmiş mi? (firebase deploy --only functions) " +
        "Sonra testi tekrar çalıştır."
    );
    process.exitCode = 2;
  }
}

main().catch((err) => {
  console.error("Bir hata oluştu (ağ bağlantısı?):", err);
  process.exitCode = 2;
});
