# Benim Masalım – Play Store yayın rehberi

Bu belge, uygulamayı Google Play'e çıkarırken yapılacakları sırasıyla ve Play Console'daki
formlara verilecek cevapları içerir. Cevaplar uygulamanın **şu anki** davranışına göre yazıldı;
uygulama değişirse (ör. resimli masallar açılır, reklam eklenir) burası da güncellenmeli.

> Politikalar değişebilir. Her formu doldururken Play Console'daki güncel açıklamaları da okuyun.
> Bu belge hukuki görüş değildir; gizlilik politikası ve ebeveyn metni bir hukukçuya inceletilmelidir.

---

## 1. Yayın öncesi kontrol listesi (sırasıyla)

1. **Gizlilik politikası**
   - `backend/hosting/gizlilik.html` içindeki `[VERİ SORUMLUSU ADI]`, `[İLETİŞİM E-POSTASI]`,
     `[YÜRÜRLÜK TARİHİ]` alanlarını doldur, metni hukukçuya inceletip baştaki **TASLAK** uyarısını sil.
   - Yayınla: `cd backend` → `firebase deploy --only hosting`
   - Adres: `https://masal-app-35811.web.app/gizlilik`
   - Bu adresi `frontend/lib/presentation/screens/about_screen.dart` → `kPrivacyPolicyUrl` sabitine yaz.
2. **İletişim e-postası:** aynı dosyada `kContactEmail` (veri silme talepleri için gerekli).
3. **Yükleme anahtarı:** `frontend/README.md` → "Yükleme anahtarı" adımları. Sonra
   `flutter build appbundle --release`.
4. **Play Console'da uygulamayı oluştur**, Play Uygulama İmzalama'yı (App signing) kabul et,
   AAB'yi **Dahili test** kanalına yükle.
5. **App Check (Play Integrity):** Firebase Console → App Check → Android uygulaması → Play Integrity.
   Play Console → Kurulum → Uygulama bütünlüğü sayfasındaki **uygulama imzalama anahtarı SHA-256**
   değerini ve kendi **yükleme anahtarının SHA-256** değerini ekle. Aynı sayfada Google Cloud projesini
   (masal-app-35811) Play Integrity için bağla.
6. **API anahtarı kısıtı:** Google Cloud Console → APIs & Services → Credentials → Android anahtarı →
   paket adı `com.benimmasalim.benim_masalim` + SHA-1 parmak izleri.
7. **Backend'i yayın moduna al:** `backend/functions/.env` dosyasını sil →
   `firebase deploy --only functions` → `node test_backend.js` (✅ GÜVENLİ görmelisin).
   Bu adımdan sonra App Check zorunlu ve günlük hak 5'tir.
8. **Dahili testten kur ve dene:** masal üret, oku, kaydet, kütüphaneden aç, bildir.
9. (İsteğe bağlı, en son) Firebase Console → App Check → Authentication → **Enforce**.
10. **Anthropic:** hesapta yeterli kredi ve aylık harcama limiti olduğundan emin ol.
    Çocuklara hizmet veren ürünler için Anthropic'in ayrı bir rehberi var
    ("Responsible use of Anthropic's models: Guidelines for organizations serving minors").
    Oku ve şartlarına uyduğumuzu kontrol et. (Uygulama masalın yapay zekâ ile yazıldığını hem ebeveyn
    penceresinde hem her masalın sonunda söylüyor; bu not bu yüzden kaldırılmamalı.)
11. Aşağıdaki **Uygulama içeriği** formlarını ve **Mağaza girişini** doldur, incelemeye gönder.

---

## 2. Uygulama içeriği (App content) formları

### Gizlilik politikası
`https://masal-app-35811.web.app/gizlilik` (uygulamadaki `kPrivacyPolicyUrl` ile aynı olmalı).

### Reklamlar
**Hayır**, uygulamada reklam yok. (Reklam eklenirse Aileler politikası gereği yalnızca Google'ın
sertifikalı reklam SDK'ları kullanılabilir; ayrıntı için sohbet notlarına bak.)

### Uygulama erişimi
**Tüm işlevler özel erişim gerektirmeden kullanılabilir.** Üyelik ya da giriş yok (anonim oturum
uygulama içinde kendiliğinden açılır). İncelemeci için not: ilk masaldan önce ebeveyn bilgilendirmesi
ve basit bir çarpma sorusu (yetişkin kapısı) çıkar; soruyu çözmek yeterlidir.

### Hedef kitle ve içerik
- Uygulama çocuklar için (profillerde 1–12 yaş). Çocukların gerçekten kullanacağı yaş gruplarını seç
  (ör. **5 yaş ve altı, 6–8, 9–12**). 13 yaş altı herhangi bir grup seçilince uygulama **Aileler
  politikasına** tabi olur; bu beklenen durumdur.
- "Çocuklara yönelik değil" seçmek bu kuralları atlatmaz: görseller ve içerik çocuklara hitap ettiği
  için uygulama reddedilebilir.

### İçerik derecelendirmesi (IARC anketi)
Dürüst ve temkinli cevap ver:
- Kullanıcılar birbiriyle iletişim kurabiliyor / içerik paylaşabiliyor mu? **Hayır.**
- Konum paylaşımı? **Hayır.** Dijital satın alma? **Hayır.** Sınırsız internet erişimi (tarayıcı)? **Hayır.**
- Şiddet / korku: Masallar çocuğa uygun yazdırılır ama ton seçeneklerinde **"Korkunç"** var ve içerik
  yapay zekâ ile üretiliyor. Hafif, fantastik gerilim olabileceğini dikkate alarak cevapla.

### Veri güvenliği (Data safety) formu
Genel sorular:

| Soru | Cevap |
|---|---|
| Uygulama kullanıcı verisi topluyor ya da paylaşıyor mu? | **Evet** (topluyor) |
| Tüm veriler aktarım sırasında şifreleniyor mu? | **Evet** (HTTPS) |
| Kullanıcılar verilerinin silinmesini isteyebilir mi? | **Evet** – `kContactEmail` adresi ve gizlilik politikası üzerinden (önce e-postayı doldur) |
| Aileler politikasına uyuyor musunuz? | **Evet** |

Toplanan veri türleri (hepsi **Toplanıyor / Paylaşılmıyor**, amaç **Uygulama işlevselliği** ve
gerektiği yerde **Dolandırıcılığı önleme, güvenlik**):

| Play'deki veri türü | Bizdeki karşılığı | Not |
|---|---|---|
| Kişisel bilgiler → **Ad** | Çocuğun adı (masal yazılırken gönderilir) | Zorunlu. Geçici işleme **değil** (yapay zekâ hizmeti 30 güne kadar saklayabilir) |
| Kişisel bilgiler → **Diğer bilgiler** | Yaş ve cinsiyet | Zorunlu |
| Uygulama etkinliği → **Diğer kullanıcı içeriği** | Kendi yazılan masal seçeneği; bildirilen masalın metni ve nedeni | İsteğe bağlı |
| Kimlikler → **Kullanıcı kimlikleri** | Firebase anonim oturum numarası | Günlük hak sayımı, kötüye kullanımı önleme |
| Cihaz veya diğer kimlikler | Firebase kurulum kimliği, App Check / Play Integrity | Güvenlik, dolandırıcılığı önleme |

"Paylaşılmıyor" neden doğru: Play'in tanımına göre veriyi **sizin adınıza işleyen hizmet
sağlayıcılara** (bizde Google Firebase ve Anthropic) aktarmak "paylaşım" sayılmaz.

Firebase SDK'larının (Authentication, App Check, Cloud Functions, Installations) kendi topladığı
verileri Google'ın "Firebase – Google Play veri açıklaması" sayfasıyla karşılaştırıp formu ona göre
tamamla.

---

## 3. Mağaza girişi (taslak metinler)

**Uygulama adı** (en çok 30 karakter): `Benim Masalım`

**Kısa açıklama** (en çok 80 karakter):
`Çocuğunuza özel, yapay zekâ ile yazılan rengârenk masallar.`

**Tam açıklama** (en çok 4000 karakter):

```
Benim Masalım, çocuğunuzu masalın kahramanı yapan bir masal uygulamasıdır.

Çocuğunuz temayı, mekânı, görevi, masaldan çıkacak dersi, masalın tonunu, mevsimi ve yol arkadaşını seçer; yapay zekâ bu seçimlere ve çocuğunuzun adına göre ona özel, sayfa sayfa okunan bir masal yazar.

• Sihirli kazana fırlat: Seçimler ayıcığın kazanına sürüklenerek ya da dokunarak yapılır.
• Kendi seçeneğini yaz: Hazır seçenekler yetmezse çocuğunuz kendi fikrini ekleyebilir.
• Kütüphane: Beğendiğiniz masalları kaydedin, istediğiniz zaman yeniden okuyun.
• Birden çok kahraman: Kardeşler için ayrı profiller oluşturun.
• Başarılar: Okudukça ve yeni temalar denedikçe rozetler kazanın.

Ebeveynler için:
• Masallar yapay zekâ ile yazılır; bu, uygulamada ve her masalın sonunda belirtilir. Çocuğunuzla birlikte okumanızı öneririz.
• İlk masaldan önce kısa bir bilgilendirme gösterilir ve onayınız istenir; onay ve uygulama dışına giden bağlantılar bir yetişkin sorusuyla korunur.
• Uygulamada reklam yoktur.
• Çocuk profilleri ve kaydedilen masallar yalnızca telefonunuzda saklanır.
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
- Firebase → Functions günlükleri: "Global günlük masal limiti doldu" uyarısı çıkıyorsa
  `GLOBAL_DAILY_STORY_LIMIT` (300) yükseltilmeli ya da kullanıcı sayısı/maliyet yeniden hesaplanmalı.
- Google Cloud bütçe uyarısı ve Anthropic harcama limitini düzenli kontrol et.
