# Masal Uygulaması — Backend Kurulumu

Backend iki Cloud Function'dan oluşur:

- `generateStory`: Claude ile masal metnini, fal.ai ile resimleri üretir.
- `reportStory`: Kullanıcının bildirdiği uygunsuz masalları Firestore'a kaydeder.

İkisi de sadece **giriş yapmış** (Firebase anonim giriş) ve **App Check'ten geçen**
(yani Play Store'daki gerçek uygulamamızdan gelen) istekleri kabul eder.

## Ön koşullar
- Node.js 22
- Firebase CLI: `npm install -g firebase-tools` ve sonra `firebase login`

## 1. Firebase Console ayarları (bir kere yapılır)

Hepsi https://console.firebase.google.com → **masal-app-35811** projesinde:

1. **Authentication → Sign-in method → Anonymous → Etkinleştir.**
   Uygulama kullanıcıdan e-posta istemeden görünmez bir kimlik alır.
2. **Firestore Database → Veritabanı oluştur** (production mode, bölge: `europe-west1`).
   Günlük kotalar (`usage`) ve bildirimler (`reports`) burada tutulur.
3. **App Check → Apps → Android uygulaması → Play Integrity → Kaydet.**
   - SHA-256 parmak izi istenir. Play Console → Uygulama bütünlüğü → Uygulama imzalama
     sayfasındaki "App signing key certificate" SHA-256'sını, ayrıca kendi upload
     anahtarınınkini ekle (`keytool -list -v -keystore upload-keystore.jks`).
4. **Debug cihazları için:** Uygulamayı `flutter run` ile çalıştırınca logcat'te
   şöyle bir satır görürsün:
   `Enter this debug secret into the allow list in the Firebase Console for your project: XXXX-...`
   Bu kodu **App Check → Apps → ⋮ → Manage debug tokens** kısmına ekle.
   Eklemezsen debug build'de masal üretimi "Uygulama doğrulanamadı" hatası verir.
   Bu normal, güvenlik böyle çalışıyor.

## 2. API anahtarları (Secret Manager)
Anahtarlar kodda değil, Google Cloud Secret Manager'da saklanır:
```
firebase functions:secrets:set CLAUDE_API_KEY
firebase functions:secrets:set FAL_API_KEY
```

## 3. Deploy
```
cd functions
npm install
cd ..
firebase deploy --only functions,firestore:rules
```

## 4. Güvenliği doğrula
```
node test_backend.js
```
Çıktıda **✅ GÜVENLİ** yazmalı. Script uygulamasız, kimliksiz bir istek atar; bunun
reddedilmesi gerekir.

## 5. Harcama sınırları (mutlaka yap)
- **Google Cloud:** Billing → Budgets & alerts → aylık bütçe (ör. 20 $), %50/%90/%100'de e-posta.
- **Anthropic Console:** Settings → Limits → aylık harcama limiti.
- **fal.ai Dashboard:** kredi yüklerken otomatik yüklemeyi (auto top-up) kapalı tut.

## Ayarlanabilir değerler (`functions/index.js`)
| Sabit | Varsayılan | Anlamı |
|---|---|---|
| `DAILY_STORY_LIMIT_PER_USER` | 5 | Bir cihazın günlük masal hakkı |
| `GLOBAL_DAILY_STORY_LIMIT` | 300 | Tüm uygulamanın günlük üst sınırı (acil fren) |
| `maxInstances` | 10 | Aynı anda çalışabilecek sunucu sayısı |
| `CLAUDE_MODEL` | `claude-sonnet-5-5` | Masal metnini yazan model |

## Görselleri açmak
fal.ai'ye kredi yükledikten sonra `frontend/lib/services/flutter_story_service.dart`
içindeki `kImagesEnabled` değerini `true` yap. Backend'de değişiklik gerekmez.

## Loglar ve bildirimler
- Loglar: `firebase functions:log` ya da Console → Functions → Logs
- Bildirilen masallar: Console → Firestore → `reports` koleksiyonu
