# Senin Masalın – Play Store yayın rehberi

Bu belge, uygulamayı Google Play'e çıkarırken yapılacakları sırasıyla ve Play Console'daki
formlara verilecek cevapları içerir. Cevaplar uygulamanın **şu anki** davranışına göre yazıldı;
uygulama değişirse (ör. resimli masallar açılır, reklam eklenir) burası da güncellenmeli.

> Politikalar değişebilir. Her formu doldururken Play Console'daki güncel açıklamaları da okuyun.
> Bu belge hukuki görüş değildir; gizlilik politikası ve ebeveyn metni bir hukukçuya inceletilmelidir.

---

## 1. Yayın öncesi kontrol listesi (sırasıyla)

1. **Gizlilik politikası** – kendi Firebase projemizde (Firebase Hosting, `seninmasalin` sitesi): `https://seninmasalin.web.app/gizlilik`
   (veri sorumlusu Albatix Software, iletişim developer@albatixsoft.com, yürürlük 23 Kasım 2026,
   yalnızca Türkiye). **Kullanım koşulları**: `https://seninmasalin.web.app/kullanim-kosullari`
   (Play bunu zorunlu tutmaz ama uygulama içinden açılıyor). **Veri silme** (Veri güvenliği formundaki "veri silme
   URL'si"): `https://seninmasalin.web.app/veri-silme`. Kök adres `https://seninmasalin.web.app` üçüne bağlanır.
   - Kaynak metinler `backend/hosting/*.html`; metin değişince `backend` klasöründe
     `firebase deploy --only hosting` ile yayınlanır (ilk kez: `firebase hosting:sites:create seninmasalin`).
   - Play adresin herkese açık, giriş istemeyen ve düzenlenemeyen bir sayfa olmasını şart koşar; bir
     **gizli pencerede** açılıp açılmadığını kontrol et. Uygulamadaki `kPrivacyPolicyUrl` ve Play Console'daki
     adres AYNI olmalı (`functions/test/terms.test.js` uygulama, metinler ve Firebase ayarını denetler).
   - Eski Claude sayfaları (claude.ai/artifact/...) yalnızca 1.0.4 ve öncesindeki dahili test sürümleri için
     açık bırakıldı; artık güncellenmiyor.
   - Hukuki inceleme: `docs/hukuki-inceleme-notlari.md`.
2. **İletişim e-postası:** `kContactEmail` = developer@albatixsoft.com (uygulamada ayarlı).
3. **Yükleme anahtarı:** `frontend/README.md` → "Yükleme anahtarı" adımları. Sonra
   `flutter build appbundle --release`.
4. **Play Console'da uygulamayı oluştur**, Play Uygulama İmzalama'yı (App signing) kabul et,
   AAB'yi **Dahili test** kanalına yükle.
5. **App Check (Play Integrity):** Firebase Console → App Check → Android uygulaması → Play Integrity.
   Play Console → Kurulum → Uygulama bütünlüğü sayfasındaki **uygulama imzalama anahtarı SHA-256**
   değerini ve kendi **yükleme anahtarının SHA-256** değerini ekle. Aynı sayfada Google Cloud projesini
   (masal-app-35811) Play Integrity için bağla.
6. **API anahtarı kısıtı:** Google Cloud Console → APIs & Services → Credentials → Android anahtarı →
   paket adı `com.albatixsoft.benimmasalim` + SHA-1 parmak izleri.
7. **Ödeme sistemi (masal hakları):** `docs/odeme-sistemi.md` adımlarını uygula. Kısaca:
   `ACCOUNT_ID_SALT` gizli anahtarı, Play Console'da `masal_1/5/10/30` ürünleri (24,99 / 99,99 / 179,99 / 499,99 TL), "Google Play Android
   Developer API" ve servis hesabına Play Console izni, App Check jeton doğrulayıcı rolü, lisans test
   kullanıcıları.
8. **Backend'i yayın moduna al:** `backend/functions/.env` dosyasını sil →
   `firebase deploy --only functions,firestore` → `node test_backend.js` (✅ GÜVENLİ görmelisin).
   (2026-12-03 kararı: App Check 14 günlük kapalı test bitince açılır; o zamana kadar `.env` duruyor.)
   Bu adımdan sonra App Check zorunlu, masal üretimi ve satın alma tek kullanımlık jeton ister,
   günlük cihaz freni 20'dir.
9. **Dahili testten kur ve dene:** masal üret (3 hediye masal), oku, kaydet, kütüphaneden aç, bildir;
   haklar bitince lisans test hesabıyla masal hakkı satın al; uygulamayı silip yeniden yükleyince
   hediye masalların YENİLENMEDİĞİNİ ve satın alınmış hakkın korunduğunu kontrol et.
10. (İsteğe bağlı, en son) Firebase Console → App Check → Authentication → **Enforce**.
11. **Anthropic:** hesapta yeterli kredi ve aylık harcama limiti olduğundan emin ol (console.anthropic.com).
    Anthropic'in "Guidelines for Organizations Serving Minors" rehberi (16 Mart 2026) okundu:
    - **Zorunlu:** kullanıcıya yapay zekâ ile etkileşimde olduğunu söylemek. Uygulama bunu ebeveyn
      bilgilendirmesinde, Hakkında ekranında ve her masalın sonunda söylüyor; bu not KALMALI.
    - **Zorunlu:** çocuk güvenliği ve gizlilik mevzuatına uymak ve bunu herkese açık belgede belirtmek.
      Gizlilik politikasında KVKK kapsamı ve çocuk güvenliği bölümü var (uygulama yalnızca Türkiye'de).
    - **Önerilen:** içerik filtreleri (var: yasaklı kelime listesi, sistem komutu kuralları), izleme ve
      bildirim yolu (var: bayrak simgesi). Anthropic bir "çocuk güvenliği sistem komutu" sağlayabileceğini
      söylüyor; destekten istenip mevcut komuta eklenmesi değerlendirilebilir.
    - Anthropic uyumu dönem dönem denetleyebilir; ihlal oranı yüksek olursa hesap askıya alınabilir.
12. Aşağıdaki **Uygulama içeriği** formlarını ve **Mağaza girişini** doldur, incelemeye gönder.

---

## 2. Uygulama içeriği (App content) formları

### Gizlilik politikası
`https://seninmasalin.web.app/gizlilik` (uygulamadaki `kPrivacyPolicyUrl` ile aynı olmalı).

### Reklamlar
**Hayır**, uygulamada reklam yok. (Reklam eklenirse Aileler politikası gereği yalnızca Google'ın
sertifikalı reklam SDK'ları kullanılabilir; ayrıntı için sohbet notlarına bak.)

### Uygulama erişimi
**Tüm işlevler özel erişim gerektirmeden kullanılabilir.** Üyelik ya da giriş yok (anonim oturum
uygulama içinde kendiliğinden açılır). İncelemeci için not: ilk masaldan önce ebeveyn bilgilendirmesi
çıkar; "Okudum, devam et" yeterlidir. Uygulamada yetişkin sorusu (çarpma sorusu) yoktur.

### Ülkeler
Yalnızca **Türkiye** (gizlilik politikası buna göre yazıldı; başka ülke eklenirse COPPA/GDPR için politika ve uygulama yeniden ele alınmalı).

### Hedef kitle ve içerik
Karar (2026-12-02): hedef yaş grupları **5 yaş ve altı, 6–8, 9–12** (uygulamadaki profiller 1–12 yaş).
13+, 16–17, 18+ ve karma kitle (çocuk + yetişkin) **seçilmez**.

- Uygulamayı **ebeveyn kullanır**: masalı o oluşturur, okur, satın alır. Masalı dinleyen çocuktur. Google'ın
  "5 yaş ve altı" ölçütü zaten "ebeveynlere açık bir rol ya da ebeveynlere açık bilgi" istiyor; yani bu durum
  çocuk kategorisine uygun. Mağaza metni ve uygulama içi metinler ebeveyne "siz" diye hitap eder ("Çocuğunuza özel masal",
  "Masalınız hazır" gibi; 2026-12-03 kararı).
- "Çocuklara yönelik değil" ya da yalnızca 18+ seçmek kuralları atlatmaz: Google beyana değil görsel ve içeriğe
  de bakar (oyuncak ayı, masal görselleri). Uygulama reddedilebilir; yanlış beyan kaldırma ya da askıya almaya yol açar.
- 13 yaş altı grup seçildiği için uygulama **Aileler politikasına** tabidir. 2026-12-02 itibarıyla karşılananlar:
  - Reklam yok; paylaşma ya da sosyal özellik yok.
  - Reklam kimliği (AD_ID) ve konum izni yok (release APK'nın izinleri kontrol edildi).
  - Android ID'den türetilen cihaz numarası gizlilik politikasında yazıyor.
  - Korku ve dövüş çağrıştıran seçenekler kaldırıldı (2026-12-21 kararı, App Store "Made for Kids" için iki mağazada
    aynı): "Korkunç" tonu **"Merak Dolu"**, "Ejderhayı Yen" görevi **"Ejderhayla Dost Ol"** oldu. Masal talimatı
    eski adlarla gelen istekleri de (eski uygulama sürümleri) "asla gerçekten korkutma" ve "yaratıklarla dövüşülmez"
    diye yumuşatıyor.
  - Yetişkin kontrolü (ebeveyn kapısı) yalnızca çocukların kişisel bilgi paylaşabildiği sosyal özelliklerde
    gerekli; uygulamada böyle bir özellik ve ebeveyn kapısı yok.
- Reklam, paylaşma, analitik ya da reklam SDK'sı, konum gibi bir şey eklenirse bu bölüm yeniden ele alınmalı.
- fal.ai'ın "son kullanıcı 18+" şartı: kullanıcı ebeveyn sayıldığı için yazılı onay istenmeyecek (2026-12-02 kararı,
  ayrıntı `docs/hukuki-inceleme-notlari.md` "Resimli masallar").

Kaynak: [Hedef kitle ayarları](https://support.google.com/googleplay/android-developer/answer/9867159),
[Aileler politikası](https://support.google.com/googleplay/android-developer/answer/9893335).

### İçerik derecelendirmesi (IARC anketi)
Dürüst ve temkinli cevap ver:
- Kullanıcılar birbiriyle iletişim kurabiliyor / içerik paylaşabiliyor mu? **Hayır.** ("PDF Olarak İndir" yalnızca
  Android'in kaydetme penceresiyle telefona kaydeder; uygulamada paylaşma düğmesi yoktur. Paylaşma eklenirse bu cevap ve
  Aileler politikasının "sosyal özellik" şartları yeniden ele alınmalı.)
- Konum paylaşımı? **Hayır.** Sınırsız internet erişimi (tarayıcı)? **Hayır.**
- Dijital satın alma? **Evet** (uygulama içi masal hakkı, Google Play ödemesi).
- Şiddet / korku: Masallar çocuğa uygun yazdırılır; korku ve dövüş çağrıştıran seçenekler 2026-12-21'de kaldırıldı
  ("Merak Dolu", "Ejderhayla Dost Ol"). App Store anketinde korku ve fantastik şiddet **NONE** cevaplandı (4+);
  Play anketi de bununla tutarlı olmalı.

### Veri güvenliği (Data safety) formu
Genel sorular:

| Soru | Cevap |
|---|---|
| Uygulama kullanıcı verisi topluyor ya da paylaşıyor mu? | **Evet** (topluyor) |
| Tüm veriler aktarım sırasında şifreleniyor mu? | **Evet** (HTTPS) |
| Kullanıcılar verilerinin silinmesini isteyebilir mi? | **Evet** – developer@albatixsoft.com (gizlilik politikasında ve uygulamada yazıyor) |
| Aileler politikasına uyuyor musunuz? | **Evet** |

Toplanan veri türleri (hepsi **Toplanıyor / Paylaşılmıyor**, amaç **Uygulama işlevselliği** ve
gerektiği yerde **Dolandırıcılığı önleme, güvenlik**):

| Play'deki veri türü | Bizdeki karşılığı | Not |
|---|---|---|
| Kişisel bilgiler → **Ad** | **Toplanmıyor**: çocuğun adı bize ve yapay zekâ hizmetine gönderilmez (yapay zekâya yer tutucu ad gider, bildirimlerden ad çıkarılır). Profiller ve masallar Android'in kendi yedeğiyle kullanıcının Google hesabına yedeklenir; bu yedek geliştiriciye gelmez. Formu doldururken Google'ın Android yedeği hakkındaki güncel açıklamasını kontrol et | Formda işaretleme |
| Kişisel bilgiler → **Diğer bilgiler** | Yaş ve cinsiyet (masal yazılırken gönderilir) | Zorunlu. Geçici işleme **değil** (yapay zekâ hizmeti 30 güne kadar saklayabilir) |
| Uygulama etkinliği → **Diğer kullanıcı içeriği** | Kendi yazılan masal seçeneği; bildirilen masalın metni ve nedeni | İsteğe bağlı |
| Kimlikler → **Kullanıcı kimlikleri** | Firebase anonim oturum numarası | Kötüye kullanımı önleme |
| **Cihaz veya diğer kimlikler** | Android ID'den sunucuda geri döndürülemez biçimde türetilen cihaz hesap numarası; Firebase kurulum kimliği, App Check / Play Integrity | Uygulama işlevselliği (masal hakları), dolandırıcılığı önleme. Ham Android ID saklanmaz ama form "toplanıyor" kabul eder |
| Finansal bilgiler → **Satın alma geçmişi** | Google Play sipariş numarası, ürün, zaman, durum (kart bilgisi bize gelmez) | Uygulama işlevselliği (hak ekleme), dolandırıcılığı önleme (iade edilen ödeme) |

"Paylaşılmıyor" neden doğru: Play'in tanımına göre veriyi **sizin adınıza işleyen hizmet
sağlayıcılara** (bizde Google Firebase, Anthropic ve resimler için fal.ai) aktarmak "paylaşım" sayılmaz.

**Resimli masallar açıldı (8 Aralık 2026):** resim hizmeti (fal.ai) yaş sınırı için karar
`docs/hukuki-inceleme-notlari.md` → "Resimli masallar" bölümünde. Bu form yeniden gözden geçirilmeli: sağlayıcının
hizmet sağlayıcı sayılıp sayılmadığı kontrol edilmeli (telefon sağlayıcıya bağlanmaz; resimler sunucumuz üzerinden
gelir). Bildirimde masalın resimleri de gönderiliyor: "Diğer kullanıcı içeriği" satırı buna göre değerlendirilmeli.
Mağaza açıklamasına "resimli" ifadesi sunucu yayımlanıp resimlerin geldiği görülünce eklenebilir.

Firebase SDK'larının (Authentication, App Check, Cloud Functions, Installations) kendi topladığı
verileri Google'ın "Firebase – Google Play veri açıklaması" sayfasıyla karşılaştırıp formu ona göre
tamamla.

---

## 3. Mağaza girişi (taslak metinler)

**Uygulama adı** (en çok 30 karakter): `Senin Masalın`

**Kısa açıklama** (en çok 80 karakter):
`Çocuğunuzun kahraman olduğu, yapay zekâ ile yazılan kişiye özel masallar.`

**Tam açıklama** (en çok 4000 karakter):

```
Senin Masalın, çocuğunuzu masalın kahramanı yapan bir masal uygulamasıdır.

Çocuğunuz temayı, mekânı, görevi, masaldan çıkacak dersi, masalın tonunu, mevsimi ve yol arkadaşını seçer; yapay zekâ bu seçimlere ve çocuğunuzun yaşına göre ona özel, sayfa sayfa okunan bir masal yazar. Çocuğunuzun adı bize ve yapay zekâ hizmetine gönderilmez; masala telefonunuzda eklenir.

• Sihirli kazana fırlat: Seçimler ayıcığın kazanına sürüklenerek ya da dokunarak yapılır.
• Kendi seçeneğinizi yazın: Hazır seçenekler yetmezse çocuğunuzla birlikte kendi fikrinizi ekleyebilirsiniz.
• Kütüphane: Beğendiğiniz masalları kaydedin, istediğiniz zaman yeniden okuyun.
• Birden çok kahraman: Kardeşler için ayrı profiller oluşturun.
• Başarılar: Okudukça ve yeni temalar denedikçe rozetler kazanın.

Ebeveynler için:
• Masallar yapay zekâ ile yazılır; bu, uygulamada ve her masalın sonunda belirtilir. Çocuğunuzla birlikte okumanızı öneririz.
• İlk masaldan önce ebeveynlere kısa bir bilgilendirme gösterilir.
• Uygulamada reklam yoktur.
• İlk 3 masal hediye; her ay 1 masal daha ücretsiz. Daha fazlası için uygulama içinden masal hakkı alınabilir. Çocuğunuzun kendi başına satın almaması için Play Store ayarlarından satın almalarda kimlik doğrulamayı açmanızı öneririz.
• Çocuk profilleri ve kaydedilen masallar telefonunuzda saklanır, bize gönderilmez. Telefonunuzun Google yedeklemesi açıksa uygulamayı yeniden yüklediğinizde geri gelir.
• Uygunsuz bir içerik görürseniz masaldaki bayrak simgesiyle bize bildirebilirsiniz.

Masal yazmak için internet bağlantısı gerekir; kaydedilen masallar internetsiz de okunabilir.
```

**Önerilen kategori:** Kitaplar ve Başvuru Kaynakları (alternatif: Eğitim).

**Gereken görseller:**
- Uygulama simgesi 512×512 PNG
- Özellik grafiği 1024×500
- En az 2 telefon ekran görüntüsü (menü, seçim sihirbazı, okuma ekranı, kütüphane iyi seçenekler).
  Seçim sihirbazındaki seçeneklerin çoğunda henüz kendi görseli olmadığı (hepsi orman resmi) için
  ekran görüntüsü almadan önce görselleri tamamlamak iyi olur.

---

## 4. Yayından sonra

- Play Console → **Android vitals**: çökme ve donma (ANR) oranlarını izle.
- Firebase → Functions günlükleri: kullanıcılar "Masal ustamız bugün çok yoruldu" görüyorsa ücretsiz
  masalların günlük genel freni (`GLOBAL_DAILY_FREE_STORY_LIMIT`, 100) dolmuştur; kullanıcı sayısı ve
  maliyete göre yükseltilmeli. "Satın alma doğrulanamadı" / "İadeler kontrol edilemedi" hataları servis
  hesabının Play Console iznini gösterir (`docs/odeme-sistemi.md`).
- Firestore → `purchases` koleksiyonu: satın almalar; `accounts`: cihaz hesapları ve haklar. Bir
  ebeveyn "ödedim ama hak gelmedi" derse sipariş numarasıyla (`orderId`) `purchases` içinde arayın.
- Google Cloud bütçe uyarısı ve Anthropic harcama limitini düzenli kontrol et.
