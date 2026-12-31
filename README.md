# Senin Masalın

Çocuğu kahraman yapan, 4 sayfalık Türkçe masallar yazıp resimleyen bir mobil uygulama. Masalın metnini
Claude (Anthropic) yazar, resimlerini fal.ai'deki FLUX modeli çizer. Android'de Google Play'den, iPhone'da
App Store'dan dağıtılır. Geliştiren: **Albatix Software**.

> Uygulamanın eski adı "Benim Masalım"dı. Paket adı (`com.albatixsoft.benimmasalim`), depo adı ve Firebase
> projesi (`masal-app-35811`) eski adla kaldı. Kullanıcının gördüğü her yerde ad **Senin Masalın**.

---

## Ne için?

Uygulamayı ebeveyn kullanır: yatmadan önce çocuğuna sesli okuyacağı, ona özel bir masal ister. Uygulama
bunu birkaç dokunuşla yapar:

- **Kahraman çocuğun kendisidir.** Masalda çocuğun adı geçer, resimlerde yaşına ve cinsiyetine uygun bir
  kahraman çizilir.
- **Masalın malzemesini ebeveyn seçer:** tema, mekân, görev, verilecek ders (sevgi, dostluk, cesaret,
  sabır...), ton, hava ve yoldaş karakter. İsterse bunların her birini kendisi de yazabilir.
- **Her masal yeniden yazılır.** Aynı seçimlerle bile iki masal birbirine benzemez: sunucu her masal için
  bir olay örgüsü kalıbı, kahramanın görünüşü ve dostun adını rastgele seçer.
- **İçerik çocuğa uygundur:** korku, şiddet, tehlikeli davranış ve yetişkin konuları olmaz. Ders, öğüt
  cümlesiyle verilmez, kahramanın davranışıyla gösterilir.

Masallar yalnızca telefonda saklanır. Uygulamada paylaşma yok, masal PDF olarak telefona kaydedilebilir
(Android). Yaş grubu: Google Play'de 5 yaş altı, 6–8 ve 9–12; App Store'da "Made for Kids, 6–8".

## Kullanıcı açısından nasıl çalışır?

1. **Kahraman eklenir:** ad, yaş (1–12) ve cinsiyet. Birden çok çocuk profili açılabilir.
2. **Ana menü:** *Maceramı Başlat*, *Kütüphane*, *Profil ve Başarılar*. Menüdeki rozet kalan masal
   hakkını gösterir. İlk masaldan önce ebeveyne kısa bir bilgilendirme gösterilir.
3. **7 adımlı sihirbaz:** Tema → Mekân → Görev → Ders → Ton → Hava → Yoldaş. Her adımda raftaki 9
   seçenekten biri seçilir ya da "Kendi ... Yaratın" ile serbest metin yazılır. Ayıcık her seçimi sihirli
   kazana atar.
4. **Bekleme:** masalın metni gelir gelmez okunabilir. Resimler arka planda, sayfa sayfa gelir.
5. **Okuma:** 4 sayfa, sayfa çevirme sesiyle. Uygunsuz bulunan masal okuma ekranından bildirilebilir.
6. **Kaydetme:** masal sonunda kaydedilir ya da silinir. Kaydedilenler Kütüphane'de durur. Android'de PDF
   olarak telefona kaydedilebilir.
7. **Başarımlar:** masal sayısı, seçimlerin çeşitliliği, okuma alışkanlığı gibi 44 başarım. Başarımlar her
   çocuk için ayrı tutulur.
8. **Masal Haklarım:** kalan ücretsiz ve satın alınmış masallar, bir sonraki ücretsiz masalın tarihi ve
   paket satın alma.

### Masal hakları

| Hak | Kural |
|---|---|
| Hoş geldin hediyesi | Bir cihaza ilk kez yükleyene **3 ücretsiz masal**. Uygulamayı silip yeniden yüklemek bu hediyeyi yenilemez. |
| Aylık ücretsiz masal | İlk kullanımdan 1 ay sonra başlar, **her ay 1 masal**. Kullanılmayan hak sonraki aya geçmez. |
| Satın alınan masallar | 4 paket: `masal_1`, `masal_5`, `masal_10`, `masal_30`. Fiyatlar kodda değil, Play Console ve App Store Connect'te ayarlanır. |

Önce bu ayın ücretsiz masalı harcanır, sonra hediye masallar, en son satın alınanlar. Masal yazılamazsa
harcanan hak geri verilir. Bir sayfanın resmi kesin olarak çizilemezse de hak bir kez geri verilir.
Ayrıntılar: [docs/odeme-sistemi.md](docs/odeme-sistemi.md).

---

## Teknik olarak nasıl çalışır?

```mermaid
flowchart LR
  App["Flutter uygulaması<br/>Android · iPhone"]
  subgraph Firebase["Firebase (europe-west1)"]
    Fn["Cloud Functions<br/>Node.js 22"]
    Db[("Firestore<br/>haklar, sayaçlar")]
    Web["Hosting<br/>gizlilik, koşullar"]
  end
  App -- "anonim oturum + App Check" --> Fn
  Fn --> Db
  Fn -- "masal metni" --> Claude["Claude<br/>(Anthropic)"]
  Fn -- "resimler" --> Fal["fal.ai<br/>FLUX 3 Klein"]
  Fn -- "satın alma doğrulama" --> Store["Google Play /<br/>App Store API"]
```

- **Uygulama (`frontend/`):** Flutter (Dart). Arayüz, profiller, kütüphane, başarımlar ve PDF tamamen
  telefonda çalışır. Firestore'a doğrudan hiç erişmez: her işi Cloud Functions üzerinden yapar.
- **Sunucu (`backend/`):** Firebase Cloud Functions (v2, Node.js 22). Yapay zekâ ve mağaza anahtarları
  yalnızca burada, Secret Manager'da durur. Masal hakları ve sayaçlar Firestore'da tutulur.
- **Kimlik:** e-posta ya da şifre istenmez. Firebase anonim oturum açar. Masal hakları cihaza bağlıdır:
  Android'de `ANDROID_ID`, iPhone'da Anahtar Zinciri'ne yazılan rastgele bir kimlik kullanılır. Sunucu bu
  kimliği gizli bir anahtarla (HMAC) geri döndürülemeyen bir hesap numarasına çevirir.
- **App Check:** sunucu yalnızca mağazadan indirilmiş gerçek uygulamadan gelen istekleri kabul eder
  (Android'de Play Integrity, iPhone'da App Attest). Hak harcayan ve hak ekleyen çağrılarda jeton tek
  kullanımlıktır.

### Bir masalın yolculuğu

1. **Telefonda hazırlık.** Çocuğun gerçek adı yerine, aynı Türkçe ses uyumuna sahip bir yer tutucu ad
   konur ([name_privacy.dart](frontend/lib/services/name_privacy.dart)). Böylece Claude'un ada getirdiği
   ekler ("Ela'nın", "Burak'ta") gerçek ada da uyar. Serbest metinler uygunsuz sözcük filtresinden geçer
   ([content_filter.dart](frontend/lib/services/content_filter.dart)).
2. **`generateStory` çağrısı.** Seçimler, yaş, cinsiyet, yer tutucu ad, cihaz kimliği ve bir istek
   numarası gönderilir.
3. **Sunucuda.** Girdi doğrulanır ([validation.js](backend/functions/validation.js)) ve masal hakkı bir
   Firestore işleminde (transaction) ayrılır ([ledger.js](backend/functions/ledger.js)). Ardından sunucu
   üç şeyi rastgele seçer:
   - üç olay örgüsü kalıbından birini: "Üç deneme", "Yanlış anlama" ya da "Dostun küçük derdi",
   - kahramanın ten, saç, göz ve kıyafet renklerini ([appearance.js](backend/functions/appearance.js)),
   - dostun adını ([companion.js](backend/functions/companion.js)).
4. **Claude masalı yazar** ([story.js](backend/functions/story.js)). Yanıt bir JSON şemasına uymak
   zorundadır. Model önce kısa bir olay iskeleti, sonra 4 sayfanın metnini yazar. Her sayfa için bir de
   İngilizce sahne tarifi ve karakterlerin sabit görünüş tarifini ekler. Sayfa uzunlukları çocuğun yaşına
   göre ayarlanır, belirgin biçimde dengesiz sayfalar düzeltilir.
5. **Metin hemen telefona gönderilir.** Sahne tarifleri sunucuda saklanmaz. Sunucunun mühürlediği (HMAC)
   bir "resim bileti" içinde telefona verilir ([tickets.js](backend/functions/tickets.js)). Böylece telefon
   kendi resim tarifini yazamaz.
6. **Resimler (`drawStoryPage`).** Önce bir karakter kartı çizilir: kahraman ve dostu düz bir zeminde.
   Sonra 4 sayfa bu karta bakılarak çizilir, böylece karakterler sayfadan sayfaya aynı kalır
   ([images.js](backend/functions/images.js),
   [story_illustrator.dart](frontend/lib/services/story_illustrator.dart)). Resimler sunucu üzerinden veri
   olarak gelir; telefon fal.ai'ye hiç bağlanmaz. Uygulama kapanırsa eksik resimler 2 gün içinde istenmeye
   devam eder.
7. **Telefonda son adım.** Yer tutucu ad gerçek adla değiştirilir. Masal okunur. Kaydedilirse metni ve
   resimleri yalnızca telefonda saklanır.

**Hata olursa:**

- Metin yazılamazsa harcanan hak aynı türden geri verilir.
- Bağlantı koparsa uygulama aynı istek numarasıyla tekrar dener. Sunucu bu durumda ikinci kez hak düşmez
  (2 gün içinde en çok 2 kez).
- Bir sayfanın resmi kesin olarak çizilemezse sebebi (`timeout`, `unavailable`, `filtered`) ekranda
  gösterilir ve hak bir kez geri verilir.

### Satın alma ve iadeler

- Uygulamanın "ödedim" demesine güvenilmez: sunucu her satın almayı Google'a ya da Apple'a sorar. Aynı
  satın alma ikinci kez hak eklemez ([play.js](backend/functions/play.js),
  [apple.js](backend/functions/apple.js)).
- İadeler birkaç yoldan yakalanır ve kullanılmamış hak geri alınır ([refunds.js](backend/functions/refunds.js)):
  - Google Play'in iade listesi 15 dakikada bir kontrol edilir,
  - yeni satın alınmış bir hak harcanmadan hemen önce bir kez daha bakılır,
  - App Store'da Apple'ın iade bildirimleri alınır; bunlara ek olarak 6 saatte bir bildirim geçmişi
    taranır.

### Sunucu fonksiyonları

| Fonksiyon | Görevi |
|---|---|
| `generateStory` | Masal hakkı harcar, masal metnini Claude'a yazdırır, resim biletini verir |
| `drawStoryPage` | Karakter kartını ya da tek bir sayfanın resmini çizer |
| `getCredits` | Cihazın haklarını söyler; cihaz ilk kez geliyorsa hesabını açar |
| `redeemPurchase` | Google Play satın almasını doğrular, hak ekler, ürünü tüketir |
| `redeemAppStorePurchase` | App Store satın almasını doğrular, hak ekler |
| `syncVoidedPurchases` | 15 dakikada bir Google Play iadelerini uygular |
| `appStoreNotifications` | Apple'ın iade bildirimlerini alır (HTTP adresi) |
| `syncAppleRefunds` | 6 saatte bir App Store iade geçmişini tarar |
| `reportStory` | Bildirilen masalı inceleme için 30 gün saklar |

### Gizlilik ve güvenlik ilkeleri

- **Çocuğun adı telefondan çıkmaz.** Claude'a yer tutucu ad, yaş, cinsiyet ve seçimler gider. fal.ai'ye
  yalnızca İngilizce görünüş ve sahne tarifi gider.
- **Masal içeriği sunucuda saklanmaz.** Firestore'da hesap numarası, hak sayıları, hak hareketleri,
  satın alma kayıtları, günlük sayaçlar ve istek durumları tutulur; masal metni ve resmi tutulmaz.
  Tek istisna, kullanıcının bildirdiği masallardır: 30 gün saklanır, sonra otomatik silinir (Firestore
  TTL).
- **Firestore istemciye tamamen kapalıdır** (`allow read, write: if false`). Yalnızca sunucu yazar.
- **Günlüklere çocuk verisi yazılmaz:** ad, başlık ve masal metni yerine yalnızca uzunluk gibi "şekil"
  bilgisi yazılır ([logsafe.js](backend/functions/logsafe.js)). Testler bunu denetler.
- **İki katmanlı içerik denetimi:** uygunsuz sözcük listesi hem telefonda hem sunucuda uygulanır (iki liste
  aynıdır ve testle karşılaştırılır). Bunun üstünde Claude'a verilen güvenlik kuralları ve resim modelinin
  en sıkı güvenlik filtresi çalışır.
- **Maliyet frenleri:** bir cihaz günde en fazla 20 masal yazdırabilir. Bütün uygulamada günde en fazla 100
  ücretsiz ve 3.000 satın alınmış masal yazılabilir. Aynı anda en fazla 10 sunucu kopyası çalışır. Bir
  sayfanın resmi en fazla 3 kez istenebilir.
- **Ebeveyn kapısı:** iPhone'da satın almadan ve uygulama dışına çıkan bağlantılardan önce, yetişkinin
  kolayca çözeceği bir çarpma sorusu sorulur (App Store "Çocuklar" kuralı).

Yasal metinler: [gizlilik](https://seninmasalin.web.app/gizlilik),
[kullanım koşulları](https://seninmasalin.web.app/kullanim-kosullari),
[veri silme](https://seninmasalin.web.app/veri-silme). Kaynakları `backend/hosting/` içindedir.

---

## Klasör yapısı

```
benim_masalim/
├── frontend/                  Flutter uygulaması
│   ├── lib/
│   │   ├── main.dart          Açılış: Firebase, App Check, sesler, profiller, bekleyen ödemeler
│   │   ├── presentation/
│   │   │   ├── screens/       Ekranlar: tanışma, menü, sihirbaz, bekleme, okuma, kaydetme,
│   │   │   │                  kütüphane, profil, masal hakları, hakkında
│   │   │   └── widgets/       Düğmeler, pencereler, ödeme duvarı, ebeveyn kapısı...
│   │   ├── services/          Sunucu çağrıları, resim sırası, ödeme, haklar, cihaz kimliği,
│   │   │                      ad gizliliği, içerik filtresi, başarımlar, PDF
│   │   ├── utils/             Ses, Türkçe tarih ve sayı yazımı
│   │   └── prototype_main.dart  Ayrı bir prototip ekranının giriş noktası
│   ├── test/                  Widget ve birim testleri
│   ├── assets/                Görseller (webp), sesler, yazı tipleri (OFL lisanslı)
│   ├── assets_src/            Simge, mağaza ve sosyal medya görsellerinin kaynakları
│   ├── tool/store_graphics/   Mağaza ve sosyal medya görsellerini üreten Python betikleri
│   ├── android/               Android projesi (MainActivity.kt: cihaz kimliği, PDF kaydetme penceresi)
│   └── ios/                   iOS projesi (AppDelegate.swift: Anahtar Zinciri cihaz kimliği)
├── backend/                   Firebase projesi
│   ├── functions/             Cloud Functions (index.js ve modüller)
│   │   ├── test/              node --test birim testleri
│   │   └── tools/             Masal istemi A/B deneme aracı (ÜCRETLİ çağrı yapar)
│   ├── hosting/               Web sitesi: giriş, gizlilik, kullanım koşulları, veri silme
│   ├── tools/resim/           Resim modeli karşılaştırma betikleri (ÜCRETLİ çağrı yapar)
│   ├── firestore.rules        İstemciye kapalı kurallar
│   ├── firestore.indexes.json TTL (otomatik silme) ilkeleri
│   ├── test_backend.js        Canlı sunucuya karşı güvenlik denetimi
│   └── README.md              Sunucu kurulumu, ayarlar, deploy (ayrıntılı)
├── docs/                      Ödeme, yayın, güvenlik ve hukuk belgeleri
├── notlar/                    Eski çalışma notları (bir kısmı güncel değil; kodla doğrulayın)
├── tanitim/                   Mağaza tanıtım ekran görüntüleri
└── videolar/                  İlk tasarım görselleri ve animasyon kaynakları
```

### Sunucu modülleri

| Dosya | İçerik |
|---|---|
| `index.js` | Fonksiyonlar, Claude çağrısı, kotalar, zaman aşımları |
| `story.js` | Claude'a verilen talimat (v2), olay örgüsü kalıpları, JSON şeması, sayfa dengesi |
| `appearance.js`, `companion.js` | Kahramanın rastgele görünüşü, dostun adı |
| `images.js`, `tickets.js`, `retry.js` | fal.ai çizimi, mühürlü resim bileti, yeniden deneme |
| `credits.js`, `ledger.js` | Hak kuralları (saf fonksiyonlar), Firestore kayıtları |
| `play.js`, `apple.js`, `refunds.js` | Mağaza doğrulaması ve iadeler |
| `identity.js` | Cihaz kimliği → hesap numarası |
| `validation.js`, `blocked_words.json` | Girdi doğrulama, uygunsuz sözcük listesi |
| `config.js` | App Check, resimler açık/kapalı, resim modeli, günlük fren |
| `logsafe.js`, `time.js` | Güvenli günlük yazımı, Türkiye saatine göre gün |

---

## Geliştirme

### Gerekenler

- Flutter (Dart SDK 3.10 ya da üstü)
- Node.js 22 ve Firebase CLI (`npm install -g firebase-tools`, sonra `firebase login`)
- Firebase projesi `masal-app-35811` üzerinde yetki (Blaze planı)
- iPhone sürümü için macOS ve Xcode

### Uygulamayı çalıştırmak

```
cd frontend
flutter pub get
flutter run              # debug
flutter run --profile    # akıcılığı değerlendirmek için (debug yavaştır)
```

- Sunucuda App Check açıktır. Debug sürümünün App Check jetonu Firebase Console → App Check → *Manage
  debug tokens* listesine eklenmezse masal yazdırma "Uygulama doğrulanamadı" hatası verir. Jeton ilk
  çalıştırmada logcat'e yazılır.
- `--release` sürümü Play Integrity ister: Play dışından kurulan bir release sürümü doğrulanamaz.
- Android imzalama bilgisi `android/key.properties` dosyasındadır (git'e girmez).

### Testler

```
cd backend/functions && npm test     # sunucu birim testleri (ağa çıkmaz, ücretsiz)
cd frontend && flutter test          # uygulama testleri
cd backend && node test_backend.js   # canlı sunucu yetkisiz istekleri reddediyor mu (kullanımı dosyanın başında)
```

Testler, iki tarafın uyması gereken değerleri de denetler. Örneğin paket listesi (`PRODUCTS` ve
`kStoryPacks`) iki tarafta aynı olmalıdır. Uygunsuz sözcük listeleri aynı olmalıdır. Saklama süreleri
gizlilik metinleriyle uyumlu olmalıdır.

### Sunucuyu yayınlamak

```
cd backend
firebase deploy --only functions,firestore   # fonksiyonlar, kurallar ve TTL ilkeleri
firebase deploy --only hosting               # yasal sayfalar değiştiyse
```

- Anahtarlar Secret Manager'dadır: `CLAUDE_API_KEY`, `FAL_API_KEY`, `ACCOUNT_ID_SALT`,
  `APPLE_IAP_PRIVATE_KEY`. `ACCOUNT_ID_SALT` **asla değiştirilmemelidir**: değişirse bütün hesaplar ve
  satın alınmış haklar sıfırlanır.
- `functions/.env` (git'e girmez) iki ayar taşır: `APP_CHECK_ENFORCEMENT` (yalnızca tam olarak `off`
  kapatır) ve `DAILY_STORY_LIMIT_PER_USER`. `.env.local` yalnızca emülatör içindir.
- Resimleri kapatmak ya da modeli değiştirmek `config.js` içinde yapılır (`IMAGES_ENABLED`,
  `IMAGE_MODEL`); uygulama güncellemesi gerekmez.
- Sıra: önce sunucu, sonra yeni uygulama sürümü. Yeni sunucu eski uygulama sürümleriyle uyumludur.

Kurulumun tamamı, ayarlanabilir değerler ve zaman aşımları: [backend/README.md](backend/README.md).

> **Dikkat:** `backend/functions/tools/story-ab.js` ve `backend/tools/resim/` gerçek Claude ve fal.ai
> çağrıları yapar, bakiyeden para harcar. `--dry-run` ve `0-kontrol.js` ücretsizdir.

---

## Belgeler

| Belge | Konu |
|---|---|
| [backend/README.md](backend/README.md) | Sunucu kurulumu, Firebase ayarları, deploy, ayarlanabilir değerler |
| [docs/odeme-sistemi.md](docs/odeme-sistemi.md) | Masal hakları, paketler, maliyet, satın alma kurulumu ve testleri |
| [docs/canliya-cikis-guvenlik.md](docs/canliya-cikis-guvenlik.md) | Yayından önce güvenlik kontrol listesi |
| [docs/yapilmasi-gerekenler.md](docs/yapilmasi-gerekenler.md) | Bekleyen işler ve üretim başvurusunda hatırlatılacaklar |
| [docs/play-console-rehberi.md](docs/play-console-rehberi.md) | Google Play formları ve mağaza metinleri |
| [docs/app-store-rehberi.md](docs/app-store-rehberi.md) | App Store Connect'e girilecek bilgiler |
| [docs/hikaye-prompt-denemesi.md](docs/hikaye-prompt-denemesi.md) | Masal talimatının A/B denemesi ve v2 kararı |
| [docs/hukuki-inceleme-notlari.md](docs/hukuki-inceleme-notlari.md) | Hukukçu için veri akışı ve açık sorular |

İletişim: developer@albatixsoft.com
