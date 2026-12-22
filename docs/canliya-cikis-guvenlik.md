# Canlıya çıkmadan önce: güvenlik ve diğer her şey

Hazırlanma tarihi: 9 Aralık 2026. Bu liste depoyu, ayarları ve mevcut belgeleri tarayarak çıkarıldı. Konsollara (Firebase, Google Cloud, Play, Anthropic, fal.ai) erişimim yok; oradaki maddeleri **doğrulayamadım**, "Siz" diye işaretledim.

Kısaltma: **[Ben]** = repoda benim yapabileceğim, **[Siz]** = konsolda sizin yapmanız gereken.

---

## 0. Şu anki durum (bulgular)

| Konu | Durum |
|---|---|
| **App Check** | **Canlıda KAPALI.** `backend/functions/.env` içinde `APP_CHECK_ENFORCEMENT=off` var. Bugünkü deploy bu dosyayla yapıldı. Kodun varsayılanı güvenli (açık), ama `.env` onu eziyor. |
| **Günlük cihaz freni** | Kodda ve `.env` içinde 20 masal/gün/cihaz (19 Aralık 2026'da 30'dan indirildi; deploy bekliyor). Canlıdaki değer, bu deploy'a kadar eski ayardır. |
| **Genel ücretsiz tavan** | 100 masal/gün (kodda, her zaman geçerli; 2026-12-09'da 300'den indirildi, deploy bekliyor). En kötü gün maliyeti ≈ 100 × 4,5 TL ≈ **450 TL**. |
| **Genel ücretli tavan** | 3.000 masal/gün (kodda). |
| **Depoda sır** | **Yok.** `key.properties`, `.jks`, `.env`, `.pem` git'e girmemiş, geçmişte de Claude/fal anahtarı ya da özel anahtar deseni bulunmadı. |
| **Firestore kuralları** | Tüm istemci okuma/yazması kapalı (`allow ... if false`). Doğru. |
| **Sır yönetimi** | `CLAUDE_API_KEY`, `FAL_API_KEY`, `ACCOUNT_ID_SALT` Secret Manager'da, kodda yok. Doğru. |
| **Android** | Yalnızca `INTERNET` izni, reklam kimliği/konum yok, tek dışa açık bileşen `MainActivity`. Yedek (`allowBackup`) bilinçli açık (kullanıcı kararı). |
| **Bağımlılıklar** | `npm audit`: 8 uyarı (2 kritik, 6 orta). Hepsi dolaylı paket; çözüm `npm audit fix` ile mevcut. |
| **`test_backend.js`** | App Check'i ölçmüyor: kimliksiz istek her durumda 401 alır. App Check kapalıyken de "GÜVENLİ" der. |
| **GitHub deposu** | Özel mi, kamuya açık mı bakamadım (`gh` yok). Bkz. 4.4. |

---

## 1. ZORUNLU: canlıya çıkmadan önce

### 1.1 App Check'i aç (en önemli madde)

**Neden:** Açık değilken, uygulamayı hiç kullanmadan anonim oturum açıp rastgele cihaz kimlikleri göndermek mümkün. Her sahte cihaz 3 hediye masal alır. Tek koruma 100/gün genel ücretsiz tavan: saldırgan her gün bu tavanı (~450 TL) doldurabilir.

Sıra önemli. 1-6. adımlar hazırlıktır: davranışı değiştirmez, testçilere zarar vermez. Davranışı yalnızca 7. adım (`.env` silip deploy) değiştirir. Bu adımı **kapalı test bitince (yaklaşık 11 Aralık) yapın** (kullanıcı kararı, 3 Aralık); hazırlığı şimdiden yapabilirsiniz.

1. **[Siz]** Play Console → **Uygulama bütünlüğü**: Play Integrity API'yi Google Cloud projesine (`masal-app-35811`) bağlayın.
2. **[Siz]** Google Cloud'da **Play Integrity API** etkin olsun.
3. **[Siz]** Firebase Console → App Check → Android uygulaması → **Play Integrity** sağlayıcısını açın.
4. **[Siz]** Play Console → **Uygulama imzalama** sayfasındaki SHA-256 değerlerini ve yükleme anahtarının SHA-256 değerini Firebase'deki Android uygulamasının ayarlarına ekleyin (değerler daha önce Console'dan kopyalanmıştı).
5. **[Siz]** Google Cloud → IAM → `559041433191-compute@developer.gserviceaccount.com` → **Firebase App Check Token Verifier** rolü ekleyin. **Bu rol yoksa App Check açıldığında masal yazma ve satın alma tamamen durur** (tek kullanımlık jeton doğrulanamaz).
6. **[Siz]** Firebase Console → App Check → Android → **Manage debug tokens**: eski ve gereksiz debug jetonlarını silin. Debug jetonu, sahibine Play Integrity'yi atlatma izni verir; kimin elinde olduğu belli olmayanı bırakmayın.
7. **[Siz + Ben]** (2026-12-09 DERS: `.env`'yi silmek ya da `.env.local` yapmak YETMEDİ; deploy sonrası kayıtlarda hâlâ "App Check KAPALI" çıktı, çünkü sunucuda eski `off` değeri kaldı. Çözüm: `.env` içine açıkça `APP_CHECK_ENFORCEMENT=on` ve `DAILY_STORY_LIMIT_PER_USER=30` yazıp yeniden deploy. YAPILDI 2026-12-09; `test_backend.js` 3/3 GÜVENLİ.) Eski tarif: `backend/functions/.env` dosyasını silin (ya da dev ayarlarını `.env.local` adıyla saklayın; `firebase.json` `*.local` dosyalarını deploy dışı bırakır). Sonra cmd'de:
   ```
   set FUNCTIONS_DISCOVERY_TIMEOUT=60
   firebase deploy --only functions
   ```
   Deploy'dan sonra Cloud Logs'ta **"App Check zorunluluğu KAPALI"** uyarısı görünmemeli.
8. **[Siz]** Play'den kurulu uygulamayla dene: bir resimli masal, bir paket satın alma (lisans test hesabıyla).
9. **[Ben, yapıldı 2026-12-09]** `backend/test_backend.js` artık gerçek koruma testi (kimliksiz, App Check'siz ve sahte jetonlu istek; anonim oturum için `ANDROID_CERT_SHA1` ortam değişkeni gerekir, dosyanın başında anlatılıyor). Eski tarif: anonim oturum açıp App Check jetonu OLMADAN ücretsiz bir fonksiyonu (`getCredits`) çağırır; 401/403 gelirse "korumalı". Şu anki test bunu ölçmüyor.
10. **[Siz]** (Birkaç gün sonra) Firebase Console → App Check → **Authentication → Enforce**: sahte anonim hesap açmayı da kapatır. Önce App Check **Ölçümler** sayfasında doğrulanmış istek oranının %100'e yakın olduğunu görün.

**Bilmeniz gerekenler:**
- (2026-12-09) Release derlemesinde R8, Firebase'in App Check bileşenlerini siliyordu; uygulama jeton üretemiyor, sunucu her isteği reddediyordu. `frontend/android/app/proguard-rules.pro` bunu düzeltir; dosyayı silmeyin. Her yeni sürümde Play'den kurulu release ile bir masal ve bir satın alma deneyin; telefonda `adb logcat` içinde "Could not instantiate" geçmemeli.
- Play Integrity yalnızca **Play'den kurulu** uygulamada çalışır. `adb install` ya da yerel release derlemesi "doğrulanamadı" der; kendi telefonunuzda denemek için debug jetonu gerekir.
- Her tek kullanımlık jeton yeni bir Play Integrity doğrulaması ister. Play Integrity API'nin günlük kotası sınırlıdır (varsayılan yaklaşık 10.000 çağrı; güncel değere Google Cloud → APIs → Play Integrity → Kotalar'dan bakın). Trafik büyürse artış isteyin.

### 1.2 Günlük masal sınırları

Kodda hepsi var; ek kod gerekmiyor. `.env` silinince **cihaz başına günde 20 masal** sınırı (varsayılan) geri gelir.

| Sınır | Değer | Not |
|---|---|---|
| Cihaz başına günde masal | 30 | Kötüye kullanım freni; satın alan ebeveyni engellemeyecek kadar yüksek |
| Genel ücretsiz masal / gün | 100 | Acil fren; dolunca ücretsiz haklar silinmez, ertesi gün kullanılır |
| Genel ücretli masal / gün | 3.000 | |
| Hak sistemi | 3 hoş geldin + ayda 1 + satın alınan | `credits.js` |
| Sayfa başına çizim | en çok 3 | Bir masalın en kötü resim maliyeti ≈ 15 çizim ≈ 7 TL |
| Masal bildirme | 10/gün/kullanıcı | |

**Karar (2026-12-09):** lansmanda genel ücretsiz tavan **100**. Kodda yapıldı (`index.js`, `GLOBAL_DAILY_FREE_STORY_LIMIT`), deploy bekliyor.
- 300 olsaydı en kötü gün ≈ 1.350 TL; 100'de ≈ 450 TL. Anthropic'teki 25 $ aylık limit asıl fren: 300'de saldırıda ~2 günde dolar (ücretli masallar da hata verir), 100'de ~5 günde.
- 100 ≈ günde 33 yeni kullanıcının 3'er hoş geldin masalı. Dolarsa yeni kullanıcı "bugün doldu" görür, ertesi gün kullanır.
- Trafik görülünce artırılır (Anthropic limitiyle birlikte).

### 1.3 API anahtarlarını güvenceye al

| # | Ne | Kim | Ayrıntı |
|---|---|---|---|
| a | **Anthropic aylık harcama limiti + uyarı** | Siz | Console → Limits. Bekleyen eski madde. Kod yorumları "Anthropic harcama limiti geçerlidir" diyor, ama ayarlandığını doğrulayamadım. Önerilen: beklenen aylık harcamanın 2-3 katı. |
| b | **Anthropic: canlı için ayrı Workspace/anahtar** | Siz | Deneme anahtarı Windows'ta silindi; Console'daki **deneme anahtarını da silin** (canlı anahtara dokunmayın). |
| c | **fal.ai otomatik bakiye yükleme KAPALI** | Siz | Küçük bakiye tutun. Bakiye biterse masal metni yine gelir, hak iade edilir. Anahtarın yetkisi dar olsun (yönetici değil). |
| d | **Firebase/Google API anahtarını kısıtlayın** | Siz | Google Cloud → APIs & Services → Credentials → Android anahtarı → Application restrictions: **Android apps** → paket `com.albatixsoft.benimmasalim` + SHA-1 parmak izleri (Play uygulama imzalama + yükleme anahtarı). API restrictions: yalnızca kullanılanlar (Identity Toolkit, Token Service, Firebase Installations, Firebase App Check, Play Integrity). Bu anahtar `google-services.json` ve `firebase_options.dart` içinde herkese görünür; koruma kısıtla sağlanır. Kısıttan sonra **anonim girişin çalıştığını test edin**, yanlış kısıt girişi bozar. |
| e | **`ACCOUNT_ID_SALT` yedeği** | Siz | Değiştirilirse bütün haklar ve satın alınmış masallar sıfırlanır. Dosyayı kurulumda sildiniz; yani tek kopya Secret Manager'da. Bir parola yöneticisine yedeklemeyi düşünün (`firebase functions:secrets:access ACCOUNT_ID_SALT` ile okunur; ben okumam, yazdırmam). Secret'ı silme yetkisi olan kişi sayısını en aza indirin. **Not (2026-12-09):** değer bir Claude Code oturumuna yapıştırıldı. Kullanıcı riski bilerek **değiştirmemeye** karar verdi (değer yalnızca kendi makinesindeki oturum kaydında ve Anthropic sohbet kaydında duruyor). Bu anahtar resim biletlerinin mührü olduğu için gerçekten sızarsa sahte bilet ile bedava resim çizdirilebilir; o durumda değiştirmek gerekir (`firebase functions:secrets:set ACCOUNT_ID_SALT` + deploy; tüm hesapların hakları sıfırlanır). |
| f | **Sızıntı planı** | Bilgi | Anahtar sızarsa: Console'dan eskisini sil → yenisini oluştur → `firebase functions:secrets:set CLAUDE_API_KEY` → `firebase deploy --only functions`. fal.ai için aynısı. |

### 1.4 Bütçe ve uyarılar (para sızıntısını erken görmek)

- **[Siz]** Google Cloud Billing → **Bütçeler ve uyarılar**: ör. aylık 1.000 TL, %50 / %90 / %100'de e-posta.
- **[Siz]** Cloud Monitoring → log tabanlı uyarılar:
  - `"App Check zorunluluğu KAPALI"` (canlıda asla görünmemeli),
  - `"Daha önce kullanılmış App Check jetonu reddedildi"` (art arda görünürse saldırı işareti),
  - fonksiyon hata oranı.
- **[Siz]** Anthropic ve fal.ai bakiyelerini haftada bir kontrol edin (fal.ai'de harcama uyarısı var mı bakın).
- Cloud Logs'ta izlenecek iki gösterge: `lookFallback` (çoğunlukla `false`) ve `friendNamed` (çoğunlukla `true`). Yeni masal sisteminin sağlığını gösterirler.

### 1.5 Hesap güvenliği

Bir hesabın ele geçirilmesi, kod ne kadar sağlam olursa olsun her şeyi alır götürür.

- **[Siz]** **2 adımlı doğrulama** açık olsun: Firebase/Google hesabı (developer@albatixsoft.com), Play Console, Anthropic, fal.ai, GitHub, e-posta ve alan adı. Google için yedek kodları kaydedin.
- **[Siz]** **Eski Google hesabını Firebase projesinden çıkarın** (bekleyen eski madde): IAM'de eski hesabın rolünü kaldırın. Hesap taşımadan kalan bir yetki, görünmez bir arka kapıdır.
- **[Siz]** Play Console kullanıcı listesi: yalnızca gerekenler; Play API servis hesabında yalnızca "finansal veriler" ve "siparişleri yönetme" izinleri olsun (belgelerde böyle).
- **[Siz]** **Yükleme anahtarını (`upload-keystore.jks`) ve şifrelerini iki ayrı yere yedekleyin** (dış disk + parola yöneticisi). Bir kez kaybettiniz (30 Kasım) ve Play'de sıfırlama isteği gerekti; bir daha olursa yayın güncellemesi günlerce durur. Dosya depo dışında, doğru.

### 1.6 Veriyi koru

- **[Siz]** Firestore **Point-in-time recovery** (ya da zamanlanmış yedek) açın. Satın alınmış haklar (`accounts`, `purchases`) silinir ya da bozulursa kullanıcıya para borçlu olursunuz.
- **[Siz]** Firestore → **TTL ilkelerinin** gerçekten etkin olduğunu doğrulayın (`accounts`, `devices`, `images`, `ledger`, `purchases`, `reportUsers`, `reports`, `storyRequests`, `uidBindings`, `usage`, `users`: hepsi `expireAt` alanıyla). `firestore.indexes.json` doğru; "deploy edildi mi" bekleyen listede duruyordu. Gizlilik metni süreleri vaat ediyor, ilkeler yoksa vaat tutmaz.
- **[Siz]** Bildirilen masallar (`reports`) için **kimin, ne sıklıkla** bakacağını belirleyin (30 gün sonra otomatik silinir). Anthropic çocuk güvenliği rehberi bir bildirim yolu ve izleme bekliyor; bildirimin okunmaması bir boşluktur.

### 1.7 Bağımlılıklar

- **[Ben]** `npm audit fix` + testler + deploy. 8 uyarının hepsi dolaylı paketlerde: `websocket-driver` (Realtime Database istemcisinden gelir, biz kullanmıyoruz), `cross-spawn`/`glob`/`rimraf`/`google-gax` zinciri. Doğrudan istismar yolu görünmüyor, ama lansmandan önce temizlensin.
- **[Ben]** Uygulama tarafı: `flutter pub outdated` ve Android hedef sürümü kontrolü.

---

## 2. Önerilen: lansmandan hemen sonra (ilk hafta)

1. **Çalışma hesabını daralt (IAM).** Fonksiyonlar varsayılan Compute hesabıyla çalışır; bu hesap çoğu projede geniş yetkilidir (Editor). Yalnızca gereken rollerle (Secret Accessor, Firestore, Token Verifier) ayrı bir servis hesabı kullanmak, bir fonksiyon açığının zararını sınırlar.
2. **Authentication → App Check Enforce** (1.1 adım 10) yapılmadıysa yapın.
3. **Hosting güvenlik başlıkları** (`X-Content-Type-Options`, `Referrer-Policy`, çerçeveleme engeli): `firebase.json`'a eklenir. **[Ben]** Yasal sayfalar statik, risk düşük.
4. **Kapasite:** `maxInstances: 10` aynı anda en çok 10 masal demek (~dakikada 10). İlk haftalara yeter; popülerleşirse artırın (maliyet freniyle bir ödünleşim).
5. **Prompt önbellekleme:** her masalda ~8.500 giriş tokenı gidiyor, çoğu sabit sistem komutu; önbellek giriş maliyetini düşürür.
6. **Dart kod gizleme:** `flutter build appbundle --release --obfuscate --split-debug-info=<klasör>` (sembol klasörünü saklayın). İsteğe bağlı.
7. **Derleme ayarları:** `build.gradle.kts`'te küçültme (R8) açıkça ayarlı değil; Flutter varsayılanına güveniyor. Çıktı AAB'de doğrulanabilir.

---

## 3. Yayın süreci ve hukuk (güvenlik dışı, yine de lansmanı bloklar)

1. **Kapalı test:** 12 test kullanıcısı × 14 gün (yaklaşık 11 Aralık'ta tamamlanır) → Play Console'dan **üretime erişim için başvur**.
2. **Yeni AAB** (`1.0.8+9` ya da sonrası; Play'e yüklenen son sürümden yüksek olmalı) ve **lisans testi:** dört paketi satın al, hak eklendi mi, iade → kullanılmamış hak geri alındı mı.
3. **Commit:** bu oturumdaki değişiklikler (v2 prompt, görünüm, dost adı, testler, belgeler) henüz commit edilmedi. **[Ben]** isterseniz yaparım.
4. **KVKK / Google Turkish SCC:** `hukuki-inceleme-notlari.md` Google CDPA Ek 3 "Turkish SCC" kabulü ve **5 iş günü içinde Kurul'a bildirim** gerektiriyor. Yapıldığına dair kayıt bulamadım; yaptıysanız belgeye işlenmeli.
5. **Yasal metin tarihleri:** gizlilik ve kullanım koşulları "30 Kasım 2026" yürürlük tarihi taşıyor; yayın günü farklıysa güncellenmeli.
6. **fal.ai KVKK sözleşmesi** aranmadı; DPA AB sözleşme maddelerine dayanıyor (belgede yazılı). Yazılı onay konusu kapalı (karar verildi); bu madde farklı: yalnızca hukuki incelemede not olarak kalsın.
7. **Veri güvenliği formu** son kontrol: "Cihaz veya diğer kimlikler" ve "Satın alma geçmişi" işaretli mi, yeni özellikler (görünüm/dost adı sunucuda) yeni veri toplamıyor.
8. **Play hedef API uyarısı:** Console'da "Uygulama içeriği" ya da Gösterge Tablosu'nda hedef API sürümü uyarısı var mı bakın.
9. **Anthropic:** kredi ve limit (1.3a), isteğe bağlı olarak "çocuk güvenliği sistem komutu" talebi (rehberde öneriliyor).

---

## 4. Bilerek kabul edilmiş, değişmeyenler

- Fabrika ayarı ya da yeni Android kullanıcısıyla yeni hediye masal alınabilmesi (belgelenmiş sınır; ileride Play Integrity "device recall").
- Haklar telefona bağlı; yeni telefona geçince elle taşınır.
- fal.ai 18+ şartı için yazılı onay istenmez (2 Aralık kararı, risk kabul).
- Keystore şifresi değişmeyecek (kullanıcı kararı).
- Android yedeği açık (silip yükleyince masallar geri gelsin diye).
- Uzun başarımlar olduğu gibi kalır.
- Uygulamada ebeveyn kapısı yok.

### 4.4 Bakıp söyleyeceğiniz tek şey

GitHub deposu (`github.com/esralp/benim_masalim`) **özel mi**? Settings → General → en altta "Danger Zone" ya da depo sayfasında "Private/Public" rozetine bakın. Kamuya açıksa masal talimatları (fikri mülkiyet) ve yapılandırma herkese görünür; sır olmadığı için acil değil ama özel olması tercih edilir.

---

## Önerilen sıra

1. **Bugün-yarın (sadece sizin konsollarınız, risksiz):** 1.3a/b/c, 1.4, 1.5, 1.6; App Check hazırlığı 1.1 adım 1-6.
2. **Ben:** `npm audit fix`, `test_backend.js` gerçek test, günlük tavan kararınıza göre sabit, commit.
3. **Kapalı test bitince (~11 Aralık):** 1.1 adım 7-8 (`.env` sil, deploy, dene), API anahtarı kısıtı 1.3d, yeni AAB, üretime başvuru.
4. **Üretim onayı geldikten sonra:** 1.1 adım 10 ve bölüm 2.
