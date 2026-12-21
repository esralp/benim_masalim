# App Store sayfası (iPhone) — girilecek bilgiler

App Store Connect → Apps → Senin Masalın. Play Store metninin aynısı; yalnızca Android'e özel cümleler
iPhone karşılığıyla değişti (Apple, başka bir platformdan söz eden metni reddeder, kural 2.3.10).
Satın alma ve sunucu kurulumu: `docs/odeme-sistemi.md` → "iPhone (App Store)".

## Durum (21 Aralık 2026)

- Uygulama yalnızca iPhone (iPad desteği kapalı). Kategori: Books + Education. Yaş: 4+, Made for Kids 6-8.
- 4 paket (masal_1/5/10/30) oluşturuldu; ilk sürümle birlikte incelemeye gider.
- Sunucu bildirimleri adresi girildi; gizlilik politikası iPhone ekleriyle yayında (21 Aralık 2026).

## Sürüm sayfası (iOS App → 1.0)

**Sürüm numarası:** `1.0.10` (pubspec.yaml'daki `version` ile aynı olmalı; App Store Connect'te "1.0" yazıyorsa düzelt).

**Alt başlık (Subtitle, en çok 30):** `Kişiye özel resimli masallar`

**Tanıtım metni (Promotional Text, en çok 170, isteğe bağlı):**
`Çocuğunuzun kahramanı olduğu, kişiye özel ve resimli masallar. Reklamsız, çocuğunuzun adı telefonunuzdan çıkmaz.`

**Anahtar kelimeler (en çok 100):**
`masal,çocuk masalı,uyku masalı,hikaye,kişiye özel,resimli masal,çocuk kitabı,okuma,yapay zeka`

**Açıklama:**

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
• İlk 3 masal hediye; her ay 1 masal daha ücretsiz. Daha fazlası için uygulama içinden masal hakkı alınabilir. Her satın almadan önce bir ebeveyn sorusu sorulur; ayrıca Ayarlar → Ekran Süresi'nden uygulama içi satın almaları kapatabilirsiniz.
• Çocuk profilleri ve kaydedilen masallar telefonunuzda saklanır, bize gönderilmez. iCloud Yedekleme açıksa iPhone yedeğinizle birlikte yedeklenir.
• Uygunsuz bir içerik görürseniz masaldaki bayrak simgesiyle bize bildirebilirsiniz.

Masal yazmak için internet bağlantısı gerekir; kaydedilen masallar internetsiz de okunabilir.
```

**Destek adresi (Support URL):** `https://seninmasalin.web.app`
**Pazarlama adresi (Marketing URL, isteğe bağlı):** boş
**Telif (Copyright):** `2026 Albatix Software`

**Ekran görüntüleri:** iPhone 6,5 inç (1284×2778) ya da 6,9 inç (1320×2868); 3-10 tane.
Gerçek çocuk adı ve Android ekranı görünmemeli (`tanitim/` klasöründekiler Android'den alındı, kullanılmaz).

## Uygulama İnceleme bilgileri (App Review Information)

- Giriş gerekli mi (Sign-in required): **Hayır**
- İletişim: Batuhan Özyıldırım, developer@albatixsoft.com, telefon
- Not (İngilizce, incelemeci için):

```
Senin Masalın is a Turkish-language app for parents to create personalized bedtime stories for their children with AI (Anthropic Claude writes the text, fal.ai draws the illustrations). No account or login is needed.

HOW TO TEST
Open the app, enter any sample child name and age, tap "Maceramı Başlat" (Start my adventure), pick the options (or tap them), and the story is generated in about 30-60 seconds. Every new device gets 3 free stories, so no purchase is needed to test story creation.

PARENTAL GATE (Kids category)
Before every in-app purchase and before every link that leaves the app (the "i" button on the main menu: privacy policy, terms, e-mail), the app shows a parental gate: the parent must solve a multiplication such as "14 x 7". A wrong answer shows a new question.

IN-APP PURCHASES
Four consumable packs of story credits (masal_1, masal_5, masal_10, masal_30). Open them from the credit badge at the top-left of the main menu, then "Masal hakkı al". Each purchase is verified on our server with the App Store Server API before the credits are added; the transaction is finished after that.

PRIVACY AND SAFETY
No ads, no analytics, no third-party tracking. The child's name never leaves the device (a placeholder name is sent to the AI and replaced on the phone). Stories are generated with strict child-safety instructions (no violence, fear, romance or dangerous behavior). Parents can report a story with the flag icon on the reading screen.
```

## Paketler (In-App Purchases) — her biri için

- Review Information → Screenshot: "Masal Haklarım" ekranının (paket listesi) görüntüsü; dördüne aynısı yüklenebilir.
- Review Notes: `Story credit pack. Shown on the "Masal Haklarım" screen (credit badge on the main menu). One credit = one story.`
- Uygulamanın ilk sürümünü gönderirken sürüm sayfasındaki **In-App Purchases** bölümünden dördü seçilir.

## App Privacy (veri toplama)

Gizlilik politikası adresi: `https://seninmasalin.web.app/gizlilik`

"Do you or your third-party partners collect data from this app?" → **Yes**. Hiçbiri izleme (tracking) için
kullanılmaz; hepsinin amacı **App Functionality** (Apple'ın tanımında güvenlik ve sahtekârlığı önleme de buna dahil).

| Apple'daki tür | Bizde ne | Kimlikle bağlantılı (linked) | İzleme |
|---|---|---|---|
| Identifiers → **User ID** | Firebase anonim oturum numarası | Evet | Hayır |
| Identifiers → **Device ID** | Cihaz hesap numarası (Android ID / iPhone'da Anahtar Zinciri'ndeki rastgele kimlikten türetilir) | Evet | Hayır |
| Purchases → **Purchase History** | App Store işlem numarası, ürün, tarih | Evet | Hayır |
| User Content → **Other User Content** | Masal seçimleri ve kendi yazılan seçenek (yapay zekâya gider, Anthropic 30 güne kadar tutabilir); bildirilen masal (30 gün) | Evet | Hayır |
| Other Data → **Other Data Types** | Çocuğun yaşı ve cinsiyeti (yalnızca masal yazdırmak için) | Hayır | Hayır |
| Diagnostics → **Other Diagnostic Data** | Sunucudaki teknik hata kayıtları (hata türü, anonim numara; 30 gün) | Evet | Hayır |

Toplanmayanlar: ad, e-posta, telefon, konum, kişiler, fotoğraf, sağlık, finans (ödemeyi Apple alır), arama ve göz atma
geçmişi, reklam verisi, çökme raporu SDK'sı (yok).

## Gönderme

1. `cd frontend && flutter build ipa` → Xcode Organizer ya da Transporter ile yükle (ya da `xcrun altool`).
2. TestFlight'ta kendi iPhone'unda bir kez dene.
3. Sürüm sayfasında Build'i ve 4 paketi seç → **Add for Review** → **Submit**.
