# Masal Uygulaması — Backend Kurulumu

Backend şu Cloud Function'lardan oluşur:

- `generateStory`: Claude ile masal metnini, fal.ai ile resimleri üretir. Önce bir **masal hakkı**
  harcar (hak yoksa `resource-exhausted` + `reason: no-credits`); masal yazılamazsa hakkı geri verir.
- `getCredits`: Cihazın masal haklarını söyler (hak DÜŞMEZ). Cihaz ilk kez görülüyorsa hesabı açar
  (3 hoş geldin masalı).
- `redeemPurchase`: Google Play satın almasını Google'a sorarak doğrular, hak ekler, ürünü tüketir.
- `syncVoidedPurchases`: 6 saatte bir iade edilen satın almaları kontrol eder (kullanılmamış hak geri alınır).
- `reportStory`: Kullanıcının bildirdiği uygunsuz masalları Firestore'a kaydeder
  (kullanıcı başına günde en fazla 10 bildirim).

Masal hakları ve ödeme sisteminin kuralları, güvenliği ve kurulumu: **`docs/odeme-sistemi.md`**.

Hepsi sadece **giriş yapmış** (Firebase anonim giriş) ve **App Check'ten geçen**
(yani Play Store'daki gerçek uygulamamızdan gelen) istekleri kabul eder. Masal yazdırma ve satın
alma çağrılarında App Check jetonu tek kullanımlıktır.

## Ön koşullar
- Node.js 22
- Firebase CLI: `npm install -g firebase-tools` ve sonra `firebase login`

## 1. Firebase Console ayarları (bir kere yapılır)

Hepsi https://console.firebase.google.com → **masal-app-35811** projesinde:

1. **Authentication → Sign-in method → Anonymous → Etkinleştir.**
   Uygulama kullanıcıdan e-posta istemeden görünmez bir kimlik alır.
2. **Firestore Database → Veritabanı oluştur** (production mode, bölge: `europe-west1`).
   Masal hakları (`accounts`, `purchases`), günlük frenler (`usage`) ve bildirimler (`reports`) burada tutulur.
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

### Geliştirme sırasında App Check'i kapatmak (isteğe bağlı)
Uygulama yayında değilken her telefona debug jetonu tanıtmak (ve yeniden kurulumda yenisini
eklemek) angarya olur. Bunun yerine sunucuda App Check zorunluluğu geçici olarak kapatılabilir:

1. `backend/functions/.env` dosyasına şunları yaz (örnek: `.env.example`):
   ```
   APP_CHECK_ENFORCEMENT=off
   DAILY_STORY_LIMIT_PER_USER=1000
   ```
   İkincisi, bir cihazın günlük masal frenini (varsayılan 20) yükseltir. Masal HAKLARINI değiştirmez
   (3 hediye + ayda 1 + satın alınanlar; bkz. `credits.js`). Pozitif tam sayı olmalı; hatalı bir değer
   varsayılan 20'ye döner (sınırı kazara kaldırmasın).
2. `firebase deploy --only functions`
3. Sunucu günlüğünde "App Check zorunluluğu KAPALI" uyarısı görünür.

`.env` git'e girmez, yani kapatma yalnızca bu bilgisayardan yapılan deploy'u etkiler. Varsayılan
her zaman AÇIK'tır; yalnızca tam olarak `off` kapatır (`config.js`).

Kapalıyken de geçerli olanlar: anonim oturum şartı, masal hakları, ücretsiz masalların günlük genel
freni (`GLOBAL_DAILY_FREE_STORY_LIMIT`, her zaman 300), satın almanın Google'a sorularak doğrulanması
ve Anthropic harcama limiti.

**YAYINDAN ÖNCE:** `.env` dosyasını sil (iki ayar da varsayılana döner: App Check açık, günlük fren 20),
tekrar deploy et ve aşağıdaki
App Check adımlarını (SHA parmak izleri, Play Integrity) tamamla.

## 2. API anahtarları (Secret Manager)
Anahtarlar kodda değil, Google Cloud Secret Manager'da saklanır:
```
firebase functions:secrets:set CLAUDE_API_KEY
firebase functions:secrets:set FAL_API_KEY
```

### Kota atlatmaya karşı Console ayarları (önemli)
Günlük hak kullanıcı kimliğine (anonim `uid`) bağlı. Uygulamayı silip yeniden
kuran biri yeni bir `uid` ve yeni hak alır. Bunu kodla tamamen engellemek mümkün
değil; asıl koruma aşağıdaki ayarlar. Hangisinin açık olduğunu kontrol et:

1. **App Check → Authentication → Enforce.** Böylece gerçek uygulamamız dışında
   biri REST ile sınırsız anonim hesap açamaz. (Uygulamayı Play Store sürümüyle
   test ettikten sonra aç; debug cihazların debug jetonu eklenmiş olmalı.)
2. **Google Cloud Console → APIs & Services → Credentials → Android API anahtarı →
   Application restrictions: Android apps.** Paket adı (`com.albatixsoft.benimmasalim`)
   ve imza SHA-1 parmak izini ekle. Anahtar repoda görünür (normal), ama
   kısıtlanmazsa başkası kendi uygulamasında kullanabilir.
3. `GLOBAL_DAILY_STORY_LIMIT` zaten günlük faturanın üst sınırını belirler
   (aşağıdaki tabloya bak). Bu limit dolarsa herkes o gün masal üretemez; bu
   bilinçli bir "acil fren" tercihi.

### Eski kayıtları otomatik silmek (TTL) — yayından önce ŞART
Kota belgelerine ve bildirilen masallara (`reports`) bir `expireAt` alanı yazılır. Firestore'un
TTL ilkesi bu alana bakarak kayıtları süresi dolunca kendiliğinden siler. İlkeler
`firestore.indexes.json` dosyasında tanımlıdır ve şu komutla uygulanır:
```
firebase deploy --only firestore
```
(Kuralları ve dizinleri birlikte deploy eder. İlk seferde TTL'in etkinleşmesi birkaç dakika sürebilir.)

| Koleksiyon grubu | Ne tutar | Ne kadar saklanır |
|---|---|---|
| `usage`, `users` | Günlük genel ve kullanıcı sayacı | `USAGE_TTL_DAYS` = 8 gün |
| `reportUsers` | Günlük bildirim sayacı | 8 gün |
| `reports` | Bildirilen masal (başlık, metin, neden, anonim kimlik) | `REPORT_TTL_DAYS` = 30 gün |

**Önemli:** Uygulamadaki gizlilik metinleri (Hakkında ekranı, ebeveyn bilgilendirmesi, bildirme
penceresi) bu süreleri söylüyor. TTL ilkesi açılmazsa metinler yanlış olur. Süreleri değiştirirsen
metinleri de değiştir; `frontend/test/about_screen_test.dart` ikisinin uyumunu denetler.
Doğrulamak için: `firebase firestore:indexes` çıktısında dört alan için `"ttl": true` görünmeli.

### Günlüklere (Cloud Logging) ne yazılır?
Çocuk verisi (ad, masal metni, başlık) günlüklere yazılmaz; yalnızca anonim kimlik, sayaçlar ve
hata türleri yazılır. Ham model çıktısı ve masal içeriği yerine yalnızca uzunluk/anahtar adı gibi
"şekil" bilgisi yazılır (`functions/logsafe.js`). `functions/test/logsafe.test.js` bunu denetler:
yeni bir günlük satırı içerik yazarsa test başarısız olur.

## 3. Deploy
```
cd functions
npm install
npm test          # birim testleri (doğrulama, filtre, yeniden deneme)
cd ..
firebase deploy --only functions,firestore
```

## Gizlilik politikası ve kullanım koşulları (Firebase Hosting)
`hosting/` klasöründeki sayfalar (giriş sayfası, `gizlilik.html`, `kullanim-kosullari.html`) metin değişince
şu komutla yayınlanır:
```
firebase deploy --only hosting
```
Site: `benimmasalim` (ilk kez: `firebase hosting:sites:create benimmasalim`). Adresler:
`https://benimmasalim.web.app/gizlilik` ve `/kullanim-kosullari` (uygulamadaki `kPrivacyPolicyUrl` / `kTermsUrl` ve Play Console ile
aynı olmalı). Sayfadaki saklama süreleri ve bölge backend ile aynı olmalı;
`functions/test/privacy-policy.test.js` denetler.

## 4. Güvenliği doğrula
```
node test_backend.js
```
Çıktıda **✅ GÜVENLİ** yazmalı (çıkış kodu 0). Script uygulamasız, kimliksiz bir istek
atar; bunun reddedilmesi gerekir. **⚠️ BELİRSİZ** (çıkış kodu 2) yazarsa fonksiyon
deploy edilmemiş ya da bozuk olabilir; bu "güvenli" anlamına gelmez.

## 5. Harcama sınırları (mutlaka yap)
- **Google Cloud:** Billing → Budgets & alerts → aylık bütçe (ör. 20 $), %50/%90/%100'de e-posta.
- **Anthropic Console:** Settings → Limits → aylık harcama limiti.
- **fal.ai Dashboard:** kredi yüklerken otomatik yüklemeyi (auto top-up) kapalı tut.

## Ayarlanabilir değerler (`functions/index.js`)
| Sabit | Varsayılan | Anlamı |
|---|---|---|
| `DAILY_STORY_LIMIT_PER_USER` | 5 | Bir cihazın günlük masal hakkı (geliştirmede `.env` ile yükseltilebilir, bkz. yukarısı) |
| `GLOBAL_DAILY_STORY_LIMIT` | 300 | Tüm uygulamanın günlük üst sınırı (acil fren) |
| `DAILY_REPORT_LIMIT_PER_USER` | 10 | Bir cihazın günlük bildirim hakkı |
| `maxInstances` | 10 | Aynı anda çalışabilecek sunucu sayısı |
| `CLAUDE_MODEL` | `claude-sonnet-5-5` | Masal metnini yazan model |
| `REQUEST_DEADLINE_MS` | 270 sn | Bir masal isteği en çok bu kadar sürer; dolunca dış çağrılar iptal edilir ve hak iade edilir |
| `CLAUDE_TIMEOUT_MS` / `FAL_TIMEOUT_MS` | 100 sn / 60 sn | Tek bir Claude / fal.ai denemesinin süre sınırı |

Günlük fren "günü" **Türkiye saatine** göre (gece yarısı sıfırlanır).

## Zaman aşımı ve hak iadesi nasıl çalışır?
Masal üretilemezse (Claude/fal.ai hatası, süre dolması) kullanıcının harcanan masal
hakkı (aynı türden: aylık, hediye ya da satın alınan) ve günlük sayaç geri verilir. Google fonksiyonu 300 sn'de sert biçimde öldürdüğü için iade o anda
çalışamaz; bu yüzden kendi sınırımız (270 sn) daha kısa. Süre dolunca ya da bir
görsel isteği hata verince diğer görsel istekleri de iptal edilir, böylece iade
edilmiş bir masal için fal.ai'ye boşuna ücret ödenmez. fal.ai çağrıları yalnızca
geçici hatalarda (ağ, 408, 429, 5xx) bir kez tekrar denenir; 401/402/422 gibi
kalıcı hatalarda denenmez.

## Çocuğa uygun olmayan girdiler
"Kendi ... Yarat" kutuları serbest metin alır. `functions/validation.js` içinde
talimat benzeri ifadeler ve açıkça uygunsuz sözcükler (tam eşleşmeyle) reddedilir.
Liste bilerek kısa: "kan", "savaş", "silah" gibi masallarda meşru geçebilen
sözcükleri system prompt yönetir. Listeyi büyütmek istersen `BLOCKED_WORDS` ve
`BLOCKED_PHRASES`'ı düzenle ve `npm test` ile "meşru sözcükler engellenmiyor"
testinin geçtiğinden emin ol.

## Görselleri açmak
fal.ai'ye kredi yükledikten sonra `frontend/lib/services/flutter_story_service.dart`
içindeki `kImagesEnabled` değerini `true` yap. Backend'de değişiklik gerekmez.

## Loglar ve bildirimler
- Loglar: `firebase functions:log` ya da Console → Functions → Logs
- Bildirilen masallar: Console → Firestore → `reports` koleksiyonu
