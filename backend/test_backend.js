// test_backend.js — GÜVENLİK TESTİ
//
// Bu script, uygulamayı kullanmadan sunucuyu doğrudan çağırarak bir saldırganın yapacağı şeyi yapar.
// Çalıştır:
//   node test_backend.js
//
// Üç kontrol yapar:
//   1. KİMLİKSİZ: oturum açmadan masal isteği → 401/403 gelmeli.
//   2. APP CHECK YOK: geçerli bir anonim oturumla ama App Check jetonu OLMADAN `getCredits` → 401/403 gelmeli.
//   3. SAHTE JETON: aynı istek, uydurma bir App Check jetonuyla → 401/403 gelmeli.
//
// 2. ve 3. kontrol için anonim oturum açılır. Firebase API anahtarı (genel bir anahtardır, gizli değil)
// `frontend/lib/firebase_options.dart` dosyasından okunur ve ASLA yazdırılmaz. Anahtar yalnızca bizim
// Android uygulamamıza kısıtlı olduğu için (Google Cloud → Credentials) isteğe uygulamanın imza
// parmak izi eklenmelidir:
//
//   cmd:         set ANDROID_CERT_SHA1=CB:C7:25:...   (Play Console → Uygulama imzalama → Klasik anahtar SHA-1)
//   PowerShell:  $env:ANDROID_CERT_SHA1 = "CB:C7:25:..."
//
// Parmak izi gizli bir bilgi değildir. Verilmezse 2. ve 3. kontrol yapılamaz (BELİRSİZ).
//
// UYARI: App Check KAPALIYKEN 2. kontrol başarılı olur (yani "AÇIK" çıkar) ve sunucuda sahte bir cihaz
// için bir hesap kaydı oluşur (3 hoş geldin hakkı; birkaç gün sonra otomatik silinir). Bu masal ya da
// resim ÜRETMEZ, para harcamaz.
//
// Çıkış kodları (CI / script'lerde kullanılabilir):
//   0 = GÜVENLİ    (her kontrolde 401/403: istek reddedildi)
//   1 = AÇIK       (en az bir kontrolde istek kabul edildi)
//   2 = BELİRSİZ   (başka bir cevap geldi ya da kontrol yapılamadı: fonksiyon deploy edilmemiş, ağ
//                   sorunu, parmak izi eksik olabilir). Güvenli OLDUĞU anlamına gelmez.

const crypto = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");

const BASE_URL = "https://europe-west1-masal-app-35811.cloudfunctions.net";
const ANDROID_PACKAGE = "com.albatixsoft.benimmasalim";

// Her kontrolün sonucu: "safe" | "open" | "unknown"
const results = [];

function report(name, outcome, detail) {
  const icon = { safe: "✅ GÜVENLİ", open: "❌ AÇIK", unknown: "⚠️ BELİRSİZ" }[outcome];
  console.log(`${icon}  ${name}${detail ? `\n      ${detail}` : ""}`);
  results.push(outcome);
}

/** 401/403 → güvenli, 2xx → açık, diğerleri → belirsiz. */
function classify(status) {
  if (status === 401 || status === 403) return "safe";
  if (status >= 200 && status < 300) return "open";
  return "unknown";
}

function readApiKey() {
  const file = path.join(__dirname, "..", "frontend", "lib", "firebase_options.dart");
  const text = fs.readFileSync(file, "utf8");
  const match = text.match(/static const FirebaseOptions android = FirebaseOptions\([\s\S]*?apiKey:\s*'([^']+)'/);
  if (!match) throw new Error("firebase_options.dart içinde Android apiKey bulunamadı");
  return match[1];
}

function normalizeSha1(raw) {
  const hex = String(raw || "").replace(/[^0-9a-fA-F]/g, "").toUpperCase();
  return hex.length === 40 ? hex : null;
}

async function callFunction(name, data, headers = {}) {
  const res = await fetch(`${BASE_URL}/${name}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", ...headers },
    body: JSON.stringify({ data }),
  });
  const json = await res.json().catch(() => ({}));
  return { status: res.status, json };
}

/** Anonim oturum açar; başarısız olursa nedenini içeren bir hata fırlatır. İd jetonunu yazdırmaz. */
async function signInAnonymously(apiKey, certSha1) {
  const headers = { "Content-Type": "application/json", "X-Android-Package": ANDROID_PACKAGE };
  if (certSha1) headers["X-Android-Cert"] = certSha1;
  const res = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=${apiKey}`, {
    method: "POST",
    headers,
    body: JSON.stringify({ returnSecureToken: true }),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok || !json.idToken) {
    const reason = json?.error?.message || `HTTP ${res.status}`;
    throw new Error(`anonim oturum açılamadı (${reason})`);
  }
  return json.idToken;
}

async function main() {
  // 1) Kimliksiz istek
  console.log("1/3 Uygulama olmadan, kimliksiz masal isteği gönderiliyor...");
  const anonymous = await callFunction("generateStory", {
    childName: "Ela",
    childAge: 6,
    childGender: "kız",
    tema: "Uzay",
    mekan: "Büyük Şato",
    gorev: "Hazine Bul",
    ders: "Cesaret",
    ton: "Komik",
    skipImages: true,
  });
  report("Kimliksiz masal isteği", classify(anonymous.status), `HTTP ${anonymous.status}`);

  // 2) ve 3) Geçerli oturum, App Check yok / sahte
  console.log("\n2/3 Anonim oturum açılıyor...");
  const certSha1 = normalizeSha1(process.env.ANDROID_CERT_SHA1);
  if (process.env.ANDROID_CERT_SHA1 && !certSha1) {
    console.log("   ANDROID_CERT_SHA1 geçerli bir SHA-1 değil (40 onaltılık karakter olmalı); yok sayıldı.");
  }

  let idToken = null;
  try {
    idToken = await signInAnonymously(readApiKey(), certSha1);
  } catch (err) {
    const blocked = /ANDROID_APP_BLOCKED|API_KEY|PERMISSION/i.test(err.message);
    const hint = blocked
      ? "API anahtarı Android uygulamasına kısıtlı: ANDROID_CERT_SHA1 ortam değişkenini verin (dosyanın başındaki açıklamaya bakın)."
      : "";
    report("App Check jetonsuz istek", "unknown", `${err.message}. ${hint}`.trim());
    report("Sahte App Check jetonlu istek", "unknown", "Oturum açılamadığı için denenemedi.");
  }

  if (idToken) {
    const deviceId = crypto.randomBytes(8).toString("hex"); // 16 onaltılık karakter, sahte cihaz
    const auth = { Authorization: `Bearer ${idToken}` };

    console.log("\n3/3 App Check jetonu olmadan ve sahte jetonla `getCredits` çağrılıyor...");
    const noToken = await callFunction("getCredits", { deviceId }, auth);
    report("App Check jetonsuz istek", classify(noToken.status), `HTTP ${noToken.status}`);

    const fakeToken = await callFunction("getCredits", { deviceId }, { ...auth, "X-Firebase-AppCheck": "sahte.jeton.degeri" });
    report("Sahte App Check jetonlu istek", classify(fakeToken.status), `HTTP ${fakeToken.status}`);
  }

  // Sonuç
  console.log("");
  if (results.includes("open")) {
    console.log("❌ SONUÇ: AÇIK. En az bir istek App Check olmadan kabul edildi.");
    console.log("   App Check kapalıysa bu beklenen durumdur; `.env` içinde APP_CHECK_ENFORCEMENT=off yazıyor olabilir.");
    process.exitCode = 1;
  } else if (results.includes("unknown")) {
    console.log("⚠️ SONUÇ: BELİRSİZ. Her kontrol tamamlanamadı; güvenli olduğu SÖYLENEMEZ.");
    process.exitCode = 2;
  } else {
    console.log("✅ SONUÇ: GÜVENLİ. Kimliksiz, App Check'siz ve sahte jetonlu istekler reddedildi.");
  }
}

main().catch((err) => {
  console.error("Bir hata oluştu (ağ bağlantısı?):", err.message);
  process.exitCode = 2;
});
