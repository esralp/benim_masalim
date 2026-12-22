# Senin Masalın – Masal hakları ve ödeme sistemi

## Kurallar

| Kural | Ayrıntı | Nerede |
|---|---|---|
| Hoş geldin hediyesi | Bir cihaza **ilk kez** yükleyen herkese **3 ücretsiz masal**. Uygulamayı silip yeniden yüklemek yenilemez. | `backend/functions/credits.js` → `WELCOME_CREDITS` |
| Aylık ücretsiz masal | Uygulamanın ilk kullanıldığı günden **1 ay sonra** başlar, her ay **1** masal. Birikmez. | `credits.js` |
| Ücretli masal | Google Play'de 4 paket: `masal_1`, `masal_5`, `masal_10`, `masal_30` (ürün kimliğindeki sayı = verdiği masal hakkı). **Fiyatlar Play Console'dan** ayarlanır; uygulama fiyatı Play'den okur, kodda fiyat yoktur. Tablo aşağıda ("Paketler ve fiyatlar"). | `credits.js` → `PRODUCTS`, uygulamada `kStoryPacks` |
| Harcama sırası | Önce bu ayın ücretsiz masalı, sonra hediye, en son satın alınan. Masal yazılamazsa hak geri verilir. | `credits.js` |
| Eksik resim | Resimli masalda bir sayfanın resmi kesin olarak çizilemezse masal hakkı bir kez geri verilir (günlük sayaç denemeyi sayar). Telefona daha önce gönderilmiş bir resmin yeniden çizimi başarısız olursa iade yoktur. Yavaşlık ya da telefonun internetsiz kalması iade sebebi değildir. | `ledger.js` (`finishPageDraw`) |
| Ulaşmayan masal | Aynı istek numarasıyla 2 gün içinde en çok 2 kez yeni hak düşmeden yeniden yazdırılır. O masal için resim istenmişse masal ulaşmış sayılır, yeniden yazdırmak yeni hak ister. | `ledger.js` |
| Günlük fren | Bir cihaz günde en fazla 20 masal yazabilir (kötüye kullanım freni; 19 Aralık 2026'da 30'dan 20'ye indirildi). Ücretsiz masallar için uygulama genelinde günde 100 sınırı. | `config.js`, `index.js` |

## Masal başı maliyet (8 Aralık 2026, kur ~51 TL)

| Kalem | Tutar |
|---|---|
| Masal metni (Claude) | ~2 TL (tahmin) |
| Resimler, FLUX 3 Klein (etkin; kart + 4 sayfa) | 0,05 $ ≈ 2,5 TL (ölçüldü) |
| Resimler, FLUX 3.1 Fast | 0,10 $ ≈ 5 TL (ölçüldü) |
| Resimler, Kontext pro | 0,20 $ ≈ 10 TL (ölçüldü) |

Hediye ve aylık ücretsiz masalların maliyeti de bu tutarlardır. Satıştan kalan tutar için bir alttaki tabloya bak.

## Paketler ve fiyatlar (9 Aralık 2026)

Hesapta masal başı toplam maliyet **10 TL** kabul edildi (gerçek ölçüm Klein ile ~4,5 TL). Tutarlar TL; KDV %20 fiyatın
içindedir, Google hizmet bedeli %15 (kademeye kayıt tamam) KDV'siz tutar üzerinden kesilir. Gelir vergisi ve
ücretsiz masalların maliyeti dahil değil.

| Ürün kimliği | Paket | Satış fiyatı | Tanesi | KDV | Google | Maliyet | Kalan |
|---|---|---|---|---|---|---|---|
| `masal_1` | 1 masal | 24,99 | 25,00 | 4 | 3 | 10 | **8** |
| `masal_5` | 5 masal | 99,99 | 20,00 | 17 | 12 | 50 | **21** |
| `masal_10` | 10 masal | 179,99 | 18,00 | 30 | 23 | 100 | **27** |
| `masal_30` | 30 masal | 499,99 | 16,70 | 83 | 63 | 300 | **54** |

- Masal başı **14,12 TL'nin** altında satış zarar ettirir (10 TL maliyetle).
- Dördü de Play Console'da oluşturuldu ve etkin (9 Aralık 2026; yalnızca Türkiye). Uygulama yalnızca Play'de bulunan
  paketleri gösterir; bir paketi satıştan kaldırmak için Play'de devre dışı bırakmak yeterlidir.
- İade: Google iade verirse yalnızca kullanılmamış haklar geri alınır (kullanılmış masal geri alınamaz). Google
  paketin tamamını iade eder, kısmen iade yoktur.
- Karşılaştırma: Sihirli Masal 5 masal 149,99 / 15 masal 359,99 / 30 masal 599,99 / 50 masal 899,99 TL (8 Aralık 2026).
- Paket eklemek/değiştirmek: Play Console'da ürünü oluştur, `credits.js` → `PRODUCTS` ve uygulamadaki `kStoryPacks`
  listesine ekle (`credits.test.js` ikisinin aynı olduğunu denetler), functions deploy + yeni AAB.

## Nasıl çalışır, neden güvenli

- **Cihaz tanıma:** Uygulama Android'in uygulamaya özel kimliğini (ANDROID_ID) gönderir. Bu kimlik uygulama
  silinip yeniden yüklense de değişmez. Sunucu onu gizli bir anahtarla (`ACCOUNT_ID_SALT`) geri döndürülemez bir
  **hesap numarasına** çevirir; ham kimlik hiçbir yere yazılmaz. Haklar Firestore'da bu hesapta tutulur.
- **Hakları yalnızca sunucu değiştirir.** Uygulama hak sayısını sadece gösterir; Firestore'a uygulamadan erişim
  kapalıdır (`firestore.rules`). Her değişiklik transaction ile yapılır: aynı hak iki kez harcanamaz.
- **Sahte istek:** Masal yazdırma ve satın alma çağrıları App Check ister ve jeton **tek kullanımlıktır**
  (`consumeAppCheckToken`). Uygulamayı kopyalayan ya da değiştiren biri, sahte cihaz kimlikleri göndererek
  tekrar tekrar hediye masal alamaz. Ayrıca bir oturum tek bir cihaz hesabına bağlanır. Daha önce kullanılmış
  bir jeton tekrar gelirse sunucu reddeder (`rejectReplayedAppCheckToken`; Firebase bunu yalnızca işaretler,
  reddi kod yapar — 2026-12-03'te eklendi).
- **Ödeme doğrulama:** Uygulamanın "ödedim" demesine güvenilmez. Satın alma jetonu sunucuya gelir, sunucu
  **Google'a sorar** (Google Play Developer API). Ödeme tamamlanmışsa hak eklenir, sonra ürün Google'da
  tüketilir. Satın alma, Google'a verilen hesap numarasıyla bu cihaza bağlıdır; aynı jeton ikinci kez hak
  eklemez.
- **Yarım kalan ödemeler:** İnternet koparsa ya da ödeme "beklemede" kalırsa, uygulama her açılışta tamamlanmamış
  satın almaları tekrar sunucuya gönderir. "Masal Haklarım → Yarım kalan satın almayı tamamla" düğmesi de aynısını
  yapar.
- **İadeler** (üç katman, ayrıntı: `backend/functions/refunds.js`):
  1. **15 dakikada bir** Google'ın iade listesi kontrol edilir (`syncVoidedPurchases`). İade edilen ödemeden gelen
     hak henüz kullanılmadıysa geri alınır.
  2. **Harcamadan hemen önce:** yakın zamanda (3 gün) satın alma yapmış bir hesap, satın alınmış hakkıyla masal
     yazdırmak üzereyse, hak ayrılmadan önce liste hemen okunur. "Satın al, iade et, hakkı hemen harca" artık
     zamanlayıcıyı beklemez; geriye yalnızca Google'ın iadeyi listeye düşürme gecikmesi kalır. Google'a
     ulaşılamazsa masal engellenmez (hata günlüğe yazılır).
  3. **Hak zaten harcandıysa:** masal geri alınamaz. Harcanan kısım satın alma kaydına (`creditsUnrecovered`) ve
     iade hareketine yazılır, günlüğe UYARI düşer ("hakkı zaten harcanmıştı"). **Borç mantığı yazıldı ama KAPALI**
     (`createLedger({ collectRefundDebt })`, varsayılan false): açılırsa harcanan kısım hesaba borç (`refundDebt`)
     olur ve sonraki satın alma önce borcu kapatır. Google'ın kendi önerisi de bakiyeyi eksiye çekmek
     ([Fight fraud and abuse](https://developer.android.com/google/play/billing/security)); ama bu, bir sonraki
     alımdan kesinti demektir ve **Kullanım Koşulları'nda açıkça yazılmadan açılmamalı**. Açma ölçütü: bir ayda
     3'ten fazla "hakkı zaten harcanmıştı" uyarısı ya da aynı hesapta tekrar. Lisans test siparişleri hiç sayılmaz.
- **Çocuk güvenliği:** Uygulama içinde yetişkin sorusu yok (kullanıcı kararı, 23 Kasım 2026). Ödeme ekranı
  Google Play'indir; Play Store → Ayarlar → Kimlik doğrulama bölümünden her satın almada parola/parmak izi
  istenebilir. Uygulama ve gizlilik politikası ebeveynlere bunu söylüyor. Satın alma penceresi çocuğu
  yönlendirmez (Aileler politikası aldatıcı/yönlendirici satın alma akışlarını yasaklar).

### Bilinen sınırlar (bilerek kabul edilen)
- Cihaz **fabrika ayarlarına** döndürülürse ya da telefonda **yeni bir Android kullanıcısı** açılırsa kimlik
  değişir ve yeniden 3 hediye masal alınabilir. Bunu yapmak zahmetli olduğu için kötüye kullanım beklenmiyor.
  İleride gerekirse Google'ın "Play Integrity – device recall" özelliği eklenebilir (fabrika ayarına dönmede de
  hatırlar).
- Haklar **telefona** bağlıdır. Yeni telefona geçen ya da telefonu sıfırlayan kullanıcının kullanılmamış
  satın alınmış hakları otomatik taşınmaz. Kullanıcı yazarsa Firestore'daki `purchases` kaydından (sipariş
  numarası) bulunup elle taşınabilir. Uygulama ve politika bunu kullanıcıya söylüyor.
- Kullanılmış bir masalın parası iade edilirse masal geri alınamaz; şimdilik yalnızca kaydedilir ve günlüğe
  uyarı düşer (borç mantığı kapalı). Zararı, cihaz başına günde 20 masal sınırı, Google'ın 48 saatlik iade
  kuralı ve Google'ın kötüye kullanımda iade vermemesi sınırlar. Borç mantığı açılsa bile yeni cihaz kimliğiyle
  (fabrika ayarı) açılan hesap borçtan kurtulur; bu, hediye masal sınırıyla aynı zahmetli yoldur.
- Google'ın iadeyi listeye düşürme gecikmesi bilinmiyor (canlıda ölçülür: günlükte "İadeler kontrol edildi").

## Kurulum (bir kez, sırasıyla)

### 1. Gizli anahtar: `ACCOUNT_ID_SALT`
Uzun, rastgele bir değer olmalı ve **ASLA değiştirilmemeli** (değişirse bütün haklar ve satın alınmış masallar
sıfırlanır). `backend` klasöründe, cmd'de:

```
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))" > salt.txt
firebase functions:secrets:set ACCOUNT_ID_SALT --data-file salt.txt
del salt.txt
```

### 2. Google Play Android Developer API'yi aç
https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com?project=masal-app-35811 → **Etkinleştir**.

### 3. Deploy
```
set FUNCTIONS_DISCOVERY_TIMEOUT=60
firebase deploy --only functions,firestore
```
- Yeni fonksiyonlar: `getCredits`, `redeemPurchase`, `syncVoidedPurchases` (zamanlanmış; Cloud Scheduler
  API'si deploy sırasında kendiliğinden açılır).
- Eski `getQuota` silinecek; "Would you like to proceed with deletion?" sorusuna **y**.
- `firestore` kısmı yeni koleksiyonların otomatik silme (TTL) kurallarını yükler.

### 4. Servis hesabına Play Console izni
Sunucunun satın almaları Google'a sorabilmesi için:
1. Firebase Console → Proje ayarları → **Proje numarası**nı kopyala.
2. Play Console → **Kullanıcılar ve izinler** → **Yeni kullanıcı davet et** →
   e-posta: `PROJE_NUMARASI-compute@developer.gserviceaccount.com`
3. **Uygulama izinleri** → Senin Masalın → şunları işaretle:
   - **Finansal verileri, siparişleri ve iptal anketi yanıtlarını görüntüleme**
   - **Siparişleri ve abonelikleri yönetme**
4. Davet et. (İznin etkinleşmesi birkaç saat, bazen 24 saate kadar sürebilir. Bu sürede satın alma
   "doğrulanamadı" görünür; ödeme kaybolmaz, izin gelince uygulama tamamlar.)

### 5. Play Console'da ürünleri oluştur
Önce Dahili test kanalına bir AAB yüklenmiş olmalı (ödeme izni uygulamanın içinde gelir).
Play Console → **Para kazanma** → **Ürünler** → **Uygulama içi ürünler** → **Ürün oluştur**:
- Ürün kimliği: `masal_1`, `masal_5`, `masal_10`, `masal_30` (birebir böyle; sonradan değiştirilemez); her biri için aşağıdakini tekrarla
- Ad: `1 Masal Hakkı` · Açıklama: `Senin Masalın'da 1 yeni masal yazdırma hakkı.`
- Fiyat: tablodaki gibi (₺24,99 / ₺99,99 / ₺179,99 / ₺499,99); yalnızca Türkiye → Kaydet → **Etkinleştir**
Fiyatı daha sonra buradan değiştirebilirsin; uygulama güncellemesi gerekmez.

### 6. Test kullanıcıları
Play Console → **Ayarlar** → **Lisans testi** → kendi Gmail adresini (ve test edecekleri) ekle. Bu hesaplarla
yapılan satın almalardan ücret alınmaz.

### 7. App Check jeton doğrulayıcı rolü (yayından önce, App Check açılınca)
`.env` silinip App Check zorunlu olunca, tek kullanımlık jeton için fonksiyonun servis hesabına rol gerekir:
Google Cloud Console → **IAM** → `PROJE_NUMARASI-compute@developer.gserviceaccount.com` → **Rol ekle** →
**Firebase App Check Token Verifier**. Bu rol yoksa App Check açıkken masal yazma ve satın alma çalışmaz.

## iPhone (App Store)

Kurallar, paketler ve güvenlik Android'le **aynıdır**; aşağıda yalnızca farklar ve kurulum var (21 Aralık 2026).

### Android'deki her önlemin iOS karşılığı

| Android | iOS | Nerede |
|---|---|---|
| Play Integrity (App Check) | App Attest, eski cihazda DeviceCheck (App Check) | `main.dart`, `ios/Runner/Runner.entitlements` |
| Tek kullanımlık App Check jetonu + `rejectReplayedAppCheckToken` | Aynısı (`redeemAppStorePurchase`) | `index.js` |
| ANDROID_ID → HMAC hesap numarası | Anahtar Zinciri'nde "yalnızca bu cihaz" rastgele kimlik → HMAC (önek `ios:`; Android hesaplarıyla karışmaz) | `AppDelegate.swift`, `identity.js` |
| — | App Check jetonu Android uygulamasındansa iOS kimliği (ve tersi) reddedilir | `identity.js` → `platformMatchesApp` |
| Satın alma Google'a sorulur (Play Developer API) | Satın alma Apple'a sorulur (App Store Server API); uygulama yalnızca işlem numarasını gönderir | `apple.js`, `redeemAppStorePurchase` |
| `obfuscatedAccountId` = hesap numarası | `appAccountToken` = hesap numarasından UUID | `identity.js` → `appAccountTokenFor` |
| Ucuz paketin jetonuyla büyük paket istenemez | Aynısı (Apple'ın cevabındaki ürün kimliği); başka uygulamanın işlemi (bundle id) de reddedilir | `apple.js` → `evaluateTransaction` |
| Aynı jeton ikinci kez hak eklemez | Aynı işlem numarası ikinci kez hak eklemez (`purchases/{sha256("apple:"+işlem)}`) | `ledger.js` |
| Sunucu ürünü tüketir | Hak eklendikten SONRA uygulama işlemi bitirir; bitirilmeyen işlem her açılışta yeniden gönderilir | `billing_service.dart` |
| İade listesi 6 saatte bir (`syncVoidedPurchases`) | Apple iade bildirimi anında (`appStoreNotifications`) + 6 saatte bir bildirim geçmişi (`syncAppleRefunds`). Bildirime güvenilmez, işlem Apple'a yeniden sorulur | `index.js` |
| Yetişkin sorusu yok (kullanıcı kararı) | **Ebeveyn kapısı var**: App Store "Çocuklar" kategorisi satın almadan ve dış bağlantılardan önce şart koşar | `parental_gate.dart` |

Bilinen sınırlar Android'dekiyle aynıdır: iPhone **sıfırlanırsa** ya da **yeni iPhone'a** geçilirse kimlik değişir (Anahtar Zinciri
kaydı "yalnızca bu cihaz" olduğu için yedekle taşınmaz). Kullanılmamış satın alınmış haklar `purchases` kaydından (App Store işlem
numarası) bulunup elle taşınır. Kullanıcı Apple makbuzundaki **sipariş numarasını** (Order ID) gönderirse işlem numaraları App Store
Server API'nin "Look Up Order ID" uç noktasıyla bulunur.

Sandbox (App Review, TestFlight, test hesapları) satın almaları da kabul edilir, çünkü Apple inceleme ekibi uygulamayı sandbox'ta dener;
bunlar `test: true` kaydedilir. TestFlight'taki testçiler ücretsiz satın alabildiği için TestFlight'a yalnızca güvenilen kişiler eklenmeli.

### iOS kurulumu (bir kez, sırasıyla)

1. **App Store Connect → Uygulamalar → yeni uygulama.** Paket kimliği (Bundle ID): `com.albatixsoft.benimmasalim`. Kategori: **Çocuklar**
   (yaş aralığı seçilir).
2. **Sözleşmeler (Business):** "Ücretli Uygulamalar Sözleşmesi" (Paid Apps Agreement) imzalanmalı, banka ve vergi bilgileri girilmeli.
   Bunlar olmadan uygulama içi satın alma hiç çalışmaz (ürünler uygulamada görünmez).
3. **Küçük İşletme Programı** (App Store Small Business Program) başvurusu: Apple payı %30 yerine %15 olur. Yukarıdaki fiyat tablosu %15'le
   hesaplandı.
4. **Uygulama içi satın almalar → 4 ürün, tür "Tüketilebilir" (Consumable):** `masal_1`, `masal_5`, `masal_10`, `masal_30` (Play'dekiyle
   birebir aynı kimlikler). Ad, açıklama, Türkiye fiyatı ve her ürün için inceleme ekran görüntüsü girilir.
5. **Uygulama İçi Satın Alma anahtarı:** App Store Connect → Kullanıcılar ve Erişim → Entegrasyonlar → Uygulama İçi Satın Alma → anahtar
   oluştur. `.p8` dosyası **yalnızca bir kez** indirilebilir; güvenli bir yerde sakla.
   - Anahtar Kimliği (Key ID) ve sayfanın üstündeki Düzenleyen Kimliği (Issuer ID) → `backend/functions/config.js`
     (`APPLE_IAP_KEY_ID`, `APPLE_IAP_ISSUER_ID`).
   - Anahtar dosyası Secret Manager'a (`backend` klasöründe):
     ```
     firebase functions:secrets:set APPLE_IAP_PRIVATE_KEY --data-file AuthKey_XXXXXXXXXX.p8
     ```
   Bu gizli değer tanımlanmadan **hiçbir functions deploy'u yapılamaz** (Firebase, fonksiyonun istediği gizli değer yoksa deploy'u reddeder).
   Apple anahtarı hazır olmadan Android için deploy gerekirse geçici bir değer girilebilir:
   `echo henuz-yok | firebase functions:secrets:set APPLE_IAP_PRIVATE_KEY --data-file -`. Bu durumda App Store satın almaları
   "şu an doğrulanamadı" cevabı alır (ödeme kaybolmaz, uygulama sonra tekrar dener); Android hiç etkilenmez.
6. **Firebase'e iOS uygulaması** — YAPILDI (21 Aralık 2026): `firebase apps:create IOS` ile eklendi
   (App ID `1:559041433191:ios:ab64465e7fb82e7061cec2`, App Store kimliği 6850194157) ve ayarları elle
   `lib/firebase_options.dart` → `ios` bölümüne yazıldı. Uygulama Firebase'i bu ayarlarla başlattığı için
   `GoogleService-Info.plist` gerekmez. Firebase bu sırada iOS için yeni bir API anahtarı oluşturdu (adım 8'de kısıtlanacak).
7. YAPILDI (21 Aralık 2026; App Attest + DeviceCheck, Team ID ZHVJG4758Y; simülatör debug jetonu "iPhone Simülatör" eklendi, testler bitince silinebilir). **App Check → iOS uygulaması → App Attest** (ve **DeviceCheck**) → kaydet. DeviceCheck için Apple Developer → Keys → DeviceCheck
   anahtarı (.p8), Anahtar Kimliği ve Ekip Kimliği (Team ID) istenir. Simülatör ve `flutter run` için debug jetonu: uygulama
   açılınca Xcode konsolunda yazan jetonu **App Check → Manage debug tokens**'a ekle (Android'deki gibi).
8. **Google Cloud Console → Credentials → iOS API anahtarı → Application restrictions: iOS apps** → Bundle ID'yi ekle.
9. **Xcode** (`ios/Runner.xcworkspace`) → Runner → Signing & Capabilities: Team'i seç, **In-App Purchase** ve **App Attest**
   yeteneklerini ekle (izin dosyası `Runner.entitlements` hazır).
10. **Deploy:** functions YAPILDI (21 Aralık 2026); hosting, hukuki metinler okunduktan sonra. `firebase deploy --only functions,hosting`. Yeni fonksiyonlar: `redeemAppStorePurchase`, `appStoreNotifications`,
    `syncAppleRefunds`.
11. YAPILDI (21 Aralık 2026). **App Store Connect → Uygulama → Uygulama Bilgileri → App Store Sunucu Bildirimleri**, sürüm 2, hem Üretim hem Sandbox adresi:
    `https://europe-west1-masal-app-35811.cloudfunctions.net/appStoreNotifications`
12. **Sandbox test hesabı:** App Store Connect → Kullanıcılar ve Erişim → Sandbox → Test hesabı. Gerçek iPhone'da Ayarlar → App Store →
    Sandbox Hesabı ile giriş yapılır; satın almalardan ücret alınmaz.

### iPhone test senaryoları (gerçek iPhone, sandbox hesabıyla)
1. İlk açılış: **"3 masal hakkı"** rozeti.
2. 3 masal yaz → "Maceramı Başlat"ta paketler (fiyatlar App Store'dan) → paket seç → **ebeveyn sorusu** → yanlış cevapta yeni soru,
   doğru cevapta App Store ödeme ekranı → "5 masal hakkınız eklendi".
3. Uygulamayı **sil, yeniden yükle** → hediye yenilenmez; satın alınıp kullanılmamış hak durur.
4. Ödeme ekranı açıkken uçak moduna geç → ödeme tamamlanınca/uygulama yeniden açılınca hak eklenir.
5. Ayarlar → Ekran Süresi → "Satın Almak İçin Sor" ile ödeme → onay bekliyor → onaylanınca hak eklenir.
6. Hakkında → "Gizlilik politikasını aç" → ebeveyn sorusu çıkar.
7. App Store Connect'te sandbox işlemini iade et (Sandbox → Test hesabı → işlemler) → kullanılmamış hak geri alınır.

## Test senaryoları (Dahili test sürümüyle)
1. İlk açılış: menüde **"3 masal hakkı"** rozeti.
2. 3 masal yaz → rozet 0 → "Maceramı Başlat"ta **hak alma penceresi** (4 paket, fiyatlar Play'den).
3. Bir paket seç (ör. "5 masal") → Google Play ekranı (test kartı) → "5 masal hakkınız eklendi" → sihirbaz devam eder.
4. Satın alınan hakla masal yaz → rozet 0.
5. Uygulamayı **sil, yeniden yükle** → rozet yine 0 (hediye yenilenmez). Satın alıp kullanmadığın hak varsa korunur.
6. Satın alma ekranında vazgeç → hiçbir şey olmaz. Uçak modunda satın al → internet gelince ya da yeniden
   açınca hak eklenir.
7. Play Console → Sipariş yönetimi → test siparişini iade et → 6 saat içinde (kullanılmadıysa) hak geri alınır.

## Veri modeli (Firestore)
| Koleksiyon | İçerik | Silinme |
|---|---|---|
| `accounts/{hesap}` | hoş geldin hakkı, satın alınan haklar, aylık dönem, hesap açılış tarihi | Satın alınmış hakkı yoksa 2 yıl kullanılmayınca |
| `accounts/{hesap}/ledger/{id}` | hak hareketleri (hediye, harcama, iade, satın alma, geri alma) | 2 yıl |
| `purchases/{jeton-hash}` | sipariş numarası, ürün, hak sayısı, tüketildi mi, iade edildi mi | 2 yıl |
| `uidBindings/{uid}` | anonim oturum → hesap bağı | 400 gün |
| `usage/{gün}`, `usage/{gün}/devices/{hesap}` | günlük frenler | 8 gün |
| `storyRequests/{hesap+istek-hash}` | masal isteğinin durumu: hangi hak, teslim edildi mi, hangi sayfanın resmi çizildi, ilk çizilen resmin parmak izi (masal metni ve resim yok) | 2 gün |

Bu süreler gizlilik politikasında ve Hakkında ekranında yazıyor; değişirse testler hatırlatır.
