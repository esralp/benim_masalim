# Masal Uygulaması — Backend Kurulumu

Backend şu Cloud Function'lardan oluşur:

- `generateStory`: Claude ile masal metnini yazar ve **hemen** gönderir. Önce bir **masal hakkı** harcar
  (hak yoksa `resource-exhausted` + `reason: no-credits`); masal yazılamazsa hakkı geri verir.
- `drawStoryPage`: (resimler açıksa) masalın **tek bir sayfasının** resmini fal.ai ile çizer. Bir resim kesin
  olarak çizilemezse masal hakkı bir kez geri verilir (bkz. "Zaman aşımı, hak iadesi ve resimler").
- `getCredits`: Cihazın masal haklarını söyler (hak DÜŞMEZ). Cihaz ilk kez görülüyorsa hesabı açar
  (3 hoş geldin masalı).
- `redeemPurchase`: Google Play satın almasını Google'a sorarak doğrular, hak ekler, ürünü tüketir.
- `syncVoidedPurchases`: 15 dakikada bir Google Play'de iade edilen satın almaları kontrol eder (kullanılmamış hak geri alınır; hak zaten harcanmışsa kaydedilir ve günlüğe uyarı düşer). Aynı kontrol, satın alınmış hak harcanmadan hemen önce de çalışır (`refunds.js`).
- `redeemAppStorePurchase`: App Store (iPhone) satın almasını Apple'a sorarak doğrular, hak ekler (`redeemPurchase`'ın iOS karşılığı).
- `appStoreNotifications`: Apple'ın iade bildirimlerini alır (HTTP adresi; App Store Connect'e yazılır). İade Apple'a yeniden sorularak uygulanır.
- `syncAppleRefunds`: 6 saatte bir App Store iade bildirimi geçmişini tarar (bildirim adresine ulaşamamış iadeler için yedek).
- `reportStory`: Kullanıcının bildirdiği uygunsuz masalları Firestore'a kaydeder
  (kullanıcı başına günde en fazla 10 bildirim).

Masal hakları ve ödeme sisteminin kuralları, güvenliği ve kurulumu: **`docs/odeme-sistemi.md`**.

Hepsi sadece **giriş yapmış** (Firebase anonim giriş) ve **App Check'ten geçen**
(yani Play Store'daki ya da App Store'daki gerçek uygulamamızdan gelen) istekleri kabul eder. Masal yazdırma ve satın
alma çağrılarında App Check jetonu tek kullanımlıktır. Firebase daha önce kullanılmış bir jetonu
kendisi reddetmez, yalnızca `request.app.alreadyConsumed` ile işaretler; reddi
`rejectReplayedAppCheckToken` (index.js) yapar. Yeni bir korumalı fonksiyon eklenirse ilk satırına bu
çağrı konmalı (`test/generate-story.test.js` denetler).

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

**Durum (2026-12-03):** App Check 14 günlük kapalı Play testi bitince açılacak; o zamana kadar `.env`'de
`APP_CHECK_ENFORCEMENT=off` duruyor. Açmadan önce Play Integrity, "Firebase App Check Token Verifier" rolü ve
emülatör/geliştirme telefonlarının debug jetonları hazır olmalı; sonra `.env` silinip deploy edilir.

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
3. `GLOBAL_DAILY_FREE_STORY_LIMIT` ücretsiz masalların günlük faturasının üst sınırını belirler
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
| `reports`, `images` | Bildirilen masal (başlık, metin, neden, anonim kimlik) ve varsa resimleri | `REPORT_TTL_DAYS` = 30 gün |
| `storyRequests` | Masal isteğinin durumu (masal metni YOK); ulaşmayan masalda hak ikinci kez düşmesin | 2 gün (`ledger.js`) |

**Önemli:** Uygulamadaki gizlilik metinleri (Hakkında ekranı, ebeveyn bilgilendirmesi, bildirme
penceresi) bu süreleri söylüyor. TTL ilkesi açılmazsa metinler yanlış olur. Süreleri değiştirirsen
metinleri de değiştir; `frontend/test/about_screen_test.dart` ikisinin uyumunu denetler.
Doğrulamak için: `firebase firestore:indexes` çıktısında `firestore.indexes.json` içindeki her koleksiyon grubu
için `"ttl": true` görünmeli.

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
Site: `seninmasalin` (ilk kez: `firebase hosting:sites:create seninmasalin`). Adresler:
`https://seninmasalin.web.app/gizlilik` ve `/kullanim-kosullari` (uygulamadaki `kPrivacyPolicyUrl` / `kTermsUrl` ve Play Console ile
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
| `DAILY_STORY_LIMIT_PER_USER` | 20 | Bir cihazın günlük masal hakkı (geliştirmede `.env` ile yükseltilebilir, bkz. yukarısı) |
| `GLOBAL_DAILY_FREE_STORY_LIMIT` | 300 | Tüm uygulamada ücretsiz masalların günlük üst sınırı (acil fren) |
| `GLOBAL_DAILY_PAID_STORY_LIMIT` | 3000 | Satın alınmış masalların günlük acil freni |
| `IMAGES_ENABLED` (`config.js`) | `true` | Resimli masal; yalnızca sunucu karar verir |
| `IMAGE_MODEL` (`config.js`) | `flux3-klein` | Resimleri çizen fal.ai modeli (`images.js` → `MODELS`) |
| `DAILY_REPORT_LIMIT_PER_USER` | 10 | Bir cihazın günlük bildirim hakkı |
| `maxInstances` | 10 | Aynı anda çalışabilecek sunucu sayısı |
| `CLAUDE_MODEL` | `claude-sonnet-5-5` | Masal metnini yazan model |
| `REQUEST_DEADLINE_MS` | 270 sn | Bir masal isteği en çok bu kadar sürer; dolunca dış çağrılar iptal edilir ve hak iade edilir |
| `CLAUDE_TIMEOUT_MS` | 150 sn | Tek bir Claude denemesinin süre sınırı |
| `PAGE_BUDGET_MS` (`images.js`) | 180 sn | Bir sayfanın resmi için takılma sınırı (yavaş deneme erken kesilmez) |
| `MAX_PAGE_CALLS` (`ledger.js`) | 3 | Bir sayfanın resmi en fazla kaç kez istenebilir (masraf sınırı) |

Günlük fren "günü" **Türkiye saatine** göre (gece yarısı sıfırlanır).

## Zaman aşımı, hak iadesi ve resimler
**Metin yazılamazsa** (Claude hatası, süre dolması, model reddi) harcanan hak aynı türden (aylık, hediye ya da
satın alınan) geri verilir. Google fonksiyonu 300 sn'de sert biçimde öldürdüğü için kendi sınırımız (270 sn) daha
kısadır.

**Günlük sayaç:** Claude ücreti oluştuysa (cevap geldi, süre doldu ya da bağlantı koptu) hak iade edilse de
günlük sayaç bu denemeyi saymaya devam eder; yalnızca Claude hata koduyla döndüğünde sayaç da geri alınır.
Böylece bilerek başarısız ettirilen istekler faturayı sınırsız büyütemez.

**Resimler masaldan ayrı, sayfa sayfa çizilir** (`images.js`, `tickets.js`). `generateStory` metni hemen
gönderir; sahne tariflerini sunucuda saklamaz, **mühürlü bir biletle** (HMAC) telefona verir. Telefon her resim
için `drawStoryPage` çağırır: önce `page: 0` (**karakter kartı**), o gelince 1-4 birlikte. Telefon bileti ve
sayfalar için referans resmi geri gönderir. Sunucu şunları denetler: bilet bizim ve süresi dolmamış mı, bu
telefonun mu, gelen referans sunucunun gönderdiği resim mi (parmak izi), bu resim daha önce kaç kez istendi.
Telefon resim tarifi yazamaz.

**Karakterlerin aynı kalması:** Claude kahramanın (`character_description`) ve dost karakterin
(`companion_description`) sabit görünüşünü, her sayfa için de dostun o resimde olup olmadığını
(`companion_in_scene`) yazar. Kart ikisini düz zeminde gösterir; her sayfa karta bakılarak ve iki yazılı
tarifle birlikte çizilir. Yüz, saç, ten ve vücut sabittir; kıyafet yalnızca sahne gerektirirse değişir. Kart
bir resim daha demektir (masal başı 5 resim). Kart istemeyen eski uygulamalarda (1.0.7 ve öncesi) 1. sayfa
referanssız çizilir, 2-4 ona bakar; sunucu iki akışı da kabul eder (`generateStory` cevabında
`images.card: true`). Yalnızca kartı gelmiş masalda eksik sayfa yine iade edilir.

Her sayfanın **kendi süresi** vardır (180 sn, yalnızca takılmaya karşı); yavaşlık tek başına hata sayılmaz.
fal.ai çağrıları yalnızca geçici hatalarda (ağ, 408, 429, 5xx) bir kez tekrar denenir. Bir sayfa **kesin** olarak
çizilemezse (hizmet hatası, kredi bitmesi, yanıt gelmemesi, uygunsuz bulunması) cevapta sebebi döner
(`timeout`, `unavailable`, `filtered`) ve **masal hakkı o anda, bir kez geri verilir**; uygulama sebebi
popup'ta gösterir. 1. resim çizilemezse diğerleri istenmez. Resimler `sync_mode` ile veri olarak alınıp telefona
iletilir; sunucuda saklanmaz. Uygulama kapalıyken eksik kalan resimler 2 gün içinde istenmeye devam eder.

**Telefona ulaşmayan masal:** uygulama her isteğe bir numara verir. Bağlantı kopar ya da uygulama kapanırsa
sonraki istek aynı numarayla gelir ve **ikinci kez hak düşülmez** (2 gün içinde, en çok 2 kez; `ledger.js`).
Masal metni sunucuda saklanmaz: masal yeniden yazılır. Daha önce teslim edilmiş bir numarada hata olursa hak
iade edilmez (yoksa aynı numarayla hem masal hem hak alınabilirdi).

**Deploy sırası:** yeni sunucu eski uygulama sürümleriyle uyumludur (onlar resimsiz masal alır). Yeni koleksiyonlar
için `firebase deploy --only functions,firestore` kullan.

## Çocuğa uygun olmayan girdiler
"Kendi ... Yarat" kutuları serbest metin alır. `functions/validation.js` içinde
talimat benzeri ifadeler (`BLOCKED_PHRASES`) ve `functions/blocked_words.json`
listesindeki uygunsuz sözcükler reddedilir. Madde ve şiddet sözcükleri tam
eşleşir ("Kumarbaz Kedi" geçer); küfürler kelime başından eşleşir, böylece ekli,
bitişik, harfleri ayrık ya da uzatılmış hâlleri de yakalanır. "kan", "savaş",
"silah" gibi masallarda meşru geçebilen sözcükleri system prompt yönetir.

Uygulama aynı listeyi `frontend/lib/services/content_filter.dart` içinde taşır ve
"Ekle"ye basıldığı anda denetler; çocuğun adı sunucuya gitmediği için ad yalnızca
orada denetlenir. Listeyi değiştirirken ikisini birlikte değiştir, örnekleri
`functions/test/blocked_words_cases.json`'a ekle; `npm test` ve `flutter test`
iki listenin aynı olduğunu ve masum sözcüklerin engellenmediğini denetler.

## Resimler
Açık (8 Aralık 2026). Kapatmak için `functions/config.js` içinde `IMAGES_ENABLED = false` + deploy.

Üç model, öncelik sırasıyla; etkin olan `IMAGE_MODEL`:

| Değer | Model | Ölçülen: 1 masal (kart + 4 sayfa) |
|---|---|---|
| `flux3-klein` (etkin) | FLUX 3 Klein | 0,05 $ |
| `flux31-fast` | FLUX 3.1 Fast | 0,10 $ |
| `kontext-pro` | FLUX.1 Kontext pro | 0,20 $ |

Model değiştirmek: `IMAGE_MODEL` + `firebase deploy --only functions`. Modelleri aynı örnek masalla denemek:
`tools/resim/` (gerçek istek atar, fal bakiyesinden harcar; `0-kontrol.js` ücretsizdir).

## Loglar ve bildirimler
- Loglar: `firebase functions:log` ya da Console → Functions → Logs
- Bildirilen masallar: Console → Firestore → `reports` koleksiyonu
