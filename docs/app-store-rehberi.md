# App Store sayfası (iPhone) — girilecek bilgiler

App Store Connect → Apps → Senin Masalın. Play Store metninin aynısı; yalnızca Android'e özel cümleler
iPhone karşılığıyla değişti (Apple, başka bir platformdan söz eden metni reddeder, kural 2.3.10).
Satın alma ve sunucu kurulumu: `docs/odeme-sistemi.md` → "iPhone (App Store)".

## Durum (22 Aralık 2026)

- **1.0.10 (build 11) ve 4 paket 22 Aralık 2026'da incelemeye gönderildi.** Sürüm yayını elle ("Manually release"):
  onaydan sonra yayına alma düğmesine basılır.
- Uygulama yalnızca iPhone (iPad, Mac ve Vision Pro kapalı). Kategori: Books + Education. Yaş: 4+, Made for Kids 6-8.
- Yalnızca Türkiye; uygulama ücretsiz. App Privacy yayınlandı. Telif: `2026 Albatix Software`.
- Sunucu bildirimleri adresi girildi; gizlilik politikası iPhone ekleriyle yayında (21 Aralık 2026).

Yayından sonra yapılacaklar:
- Firebase → App Check → Senin Masalın (iOS) → Manage debug tokens: iki simülatör token'ını sil.
- Android'e "Merak Dolu" / "Ejderha Dostu" adlarını içeren yeni sürümü gönder.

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

**Ekran görüntüleri:** App Store Connect'te "iPhone with Dynamic Island (medium display)" kutusu; kabul edilen boyut
1206×2622 ya da 1179×2556 (dikey), 3-10 tane. Simülatörde iPhone 17 Pro Max ile çekilip (1320×2868) 1206×2622'ye
küçültüldü (`xcrun simctl io <cihaz> screenshot`, `sips -z 2622 1206`). Gerçek çocuk adı ve Android ekranı görünmemeli
(`tanitim/` klasöründekiler Android'den alındı, kullanılmaz).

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
  PNG olmalı ve ekran görüntüsü boyutlarından biri olmalı (ör. 1284×2778); telefondan alınan 946×2048 kabul edilmedi.
- Review Notes: `Story credit pack. Shown on the "Masal Haklarım" screen (credit badge on the main menu). One credit = one story.`
- İlk paketler sürümle birlikte gönderilir. Yeni arayüzde sürüm sayfasında paket seçme bölümü yok: her paketin
  sayfasında **Add for Review → Draft Submission** (paket taslağa eklenir, gönderilmez), sonra sürüm sayfasında da
  **Add for Review → aynı Draft Submission**; taslakta "iOS App + In-App Purchases (4)" görününce **Submit for Review**.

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

1. Yeni sürümde `pubspec.yaml`'daki build numarasını artır (aynı numara ikinci kez yüklenemez).
2. `cd frontend && flutter build ipa --export-options-plist=<plist>`: plist'te `method=app-store-connect`,
   `destination=upload`, `teamID=ZHVJG4758Y`, `signingStyle=automatic`. Xcode'da oturum açık hesapla doğrudan
   yükler; sonda Flutter'ın "build/ios/ipa bulunamadı" hatası normaldir (dosya oluşmaz, yükleme yapılmıştır).
   Sonuç: `$TMPDIR/Runner_*.xcdistributionlogs` içinde "Upload succeeded".
3. 10-30 dakika sonra TestFlight'ta "Ready to Submit" görünür; istenirse kendi iPhone'unda dene.
4. Sürüm sayfasında Build'i seç → (paket varsa yukarıdaki taslak adımı) → **Add for Review** → **Submit for Review**.
