# Yapılması gerekenler

Yazıldığı tarih: 8 Aralık 2026.

**Durum (9 Aralık 2026):** Fiyat paketleri Play Console'da ve kodda hazır; functions deploy'u ve yeni AAB bekliyor
(bölüm 2). Ad değişikliği (bölüm 1) henüz başlamadı.

---

## 1. Her şeyin adını değiştirmek

**Karar:** Yalnızca uygulamanın görünen adı değil, "Benim Masalım" geçen her şey değişecek.

**Neden:** [benimmasalim.com.tr](https://www.benimmasalim.com.tr/) aynı adla kişiye özel çocuk kitabı satıyor.
Marka tescili olup olmadığına henüz bakılmadı.

**Yeni ad:** _(henüz seçilmedi)_

### Dikkat: paket adı değişirse Play'de yeni uygulama açılır

Google Play'de paket adı (`com.albatixsoft.benimmasalim`) sonradan değiştirilemez. Değiştirilecekse:

- Play Console'da yeni uygulama açılır; mağaza girişi ve formlar baştan doldurulur.
- Kapalı test (12 kişi, 14 gün) yeni uygulama için baştan başlar.
- Uygulama içi ürünler yeni uygulamada yeniden oluşturulur.

Yalnızca görünen ad değişseydi bunların hiçbiri gerekmezdi.

### Adımlar

**Önce ad seçimi**
- [ ] Yeni adı seç.
- [ ] TÜRKPATENT marka araştırmasından kontrol et (9, 16 ve 41. sınıflar).
- [ ] Play Store'da ve internette aynı adda uygulama ya da işletme var mı bak.
- [ ] Web adresi (`yeniad.web.app`) boşta mı bak.

**Kullanıcının gördüğü yerler**
- [ ] Uygulama adı: `AndroidManifest.xml`, `ios/Runner/Info.plist`, `lib/main.dart`.
- [ ] Logo: `frontend/assets/images/logo.webp` (ad görselin içinde yazılı, yeniden çizilecek).
- [ ] Uygulama içi metinler: Hakkında ekranı, ebeveyn bilgilendirmesi, lisans sayfası.
- [ ] PDF bilgileri: `lib/services/story_pdf.dart`.
- [ ] Mağaza görselleri: `frontend/tool/store_graphics/make_store_graphics.py` ile yeniden üret.
- [ ] Mağaza adı ve açıklaması (Play Console); dört uygulama içi ürünün adı ve açıklaması da (uygulama adı geçiyorsa değiştir).
- [ ] Gizlilik, kullanım koşulları, veri silme ve ana sayfa: `backend/hosting/*.html`.
- [ ] Tanıtım görselleri: `videolar/` klasörü.

**Web adresi**
- [ ] Yeni Firebase Hosting sitesi aç, `backend/firebase.json` → `site` değerini değiştir, yayınla.
- [ ] Adresleri güncelle: `about_screen.dart` (gizlilik, koşullar, veri silme) ve Play Console.
- [ ] Eski `benimmasalim.web.app` sitesini ve eski claude.ai sayfalarını kaldır (yenileri çalışınca).

**Paket adı ve Firebase**
- [ ] `android/app/build.gradle.kts` (`namespace`, `applicationId`) ve Kotlin klasörü
      `kotlin/com/albatixsoft/benimmasalim/`.
- [ ] iOS paket kimliği: `ios/Runner.xcodeproj/project.pbxproj`.
- [ ] `backend/functions/play.js` → `PACKAGE_NAME`, sonra functions deploy.
- [ ] Firebase'de yeni Android uygulaması: `google-services.json`, `firebase_options.dart`, App Check kaydı.
- [ ] Play Console'da sunucunun servis hesabına yeni uygulama için izin ver.

**İç adlar (kullanıcı görmez)**
- [ ] Dart paket adı `benim_masalim` (`pubspec.yaml` ve bütün `package:` içe aktarmaları).
- [ ] `BenimMasalimApp` sınıfı.
- [ ] `benim_masalim/device` ve `benim_masalim/files` kanalları (Dart ve Kotlin birlikte değişmeli).
- [ ] `backend/functions/tickets.js` → `KEY_CONTEXT`.
- [ ] Testlerdeki ad beklentileri.
- [ ] README'ler, `docs/`, `notlar/`.
- [ ] Klasör adı ve git deposunun adı.

Firebase proje kimliği (`masal-app-35811`) değiştirilemez; eski adı içermediği için sorun değil.

---

## 2. Fiyat paketleri

Masal başı toplam maliyet **10 TL** kabul edildi. Tutarlar TL.

| Ürün kimliği | Paket | Satış fiyatı | Tanesi | KDV (%20) | Google (%15) | Maliyet | Kalan |
|---|---|---|---|---|---|---|---|
| `masal_1` | 1 masal | 24,99 | 25,00 | 4 | 3 | 10 | **8** |
| `masal_5` | 5 masal | 99,99 | 20,00 | 17 | 12 | 50 | **21** |
| `masal_10` | 10 masal | 179,99 | 18,00 | 30 | 23 | 100 | **27** |
| `masal_30` | 30 masal | 499,99 | 16,70 | 83 | 63 | 300 | **54** |

- Masal başı **14,12 TL'nin** altında satış zarar ettirir.
- "Kalan" tutarına gelir vergisi ve ücretsiz masalların maliyeti dahil değil.
- %15 kademesine kayıt olunmazsa Google %30 keser. Google, Türkiye'deki oranları yıl sonuna kadar değiştirecek.
- Ücretsiz masallar şimdilik aynı: 3 hoş geldin + her ay 1.
- Haklar telefona bağlı; 30'luk paket alan biri telefon değiştirirse haklar elle taşınır.

**Karşılaştırma** ([Sihirli Masal](https://sihirlimasal.app/), sitesindeki fiyatlar, 8 Aralık 2026): 5 masal 149,99,
15 masal 359,99, 30 masal 599,99, 50 masal 899,99.

### Adımlar

Paket adı değişecekse önce yeni uygulama açılmalı; ürünler orada oluşturulur.

- [x] Play Console: banka hesabı ekli, %15 hizmet ücreti kademesine kayıtlı (9 Aralık 2026, Console'da doğrulandı).
- [x] Play Console: `masal_1` fiyatı 24,99; `masal_5`, `masal_10`, `masal_30` oluşturuldu. Dördü de etkin, yalnızca Türkiye (9 Aralık 2026).
- [x] Sunucu: `backend/functions/credits.js` → `PRODUCTS` güncellendi, testler yazıldı (174/174).
- [x] Sunucu yayınlandı (9 Aralık 2026, fiyat paketleri ve yeni masal promptuyla birlikte). Commit henüz yapılmadı.
- [x] Uygulama: hak alma penceresi ve "Masal Haklarım" ekranında 4 paket, fiyatlar Play'den, "tanesi X" altta (`StoryPackList`). Play'de bulunmayan paket gizlenir.
- [x] Testler (uygulama 382, sunucu 174) ve `docs/odeme-sistemi.md` güncellendi. Kullanım koşulları ve gizlilik metni "her masal için 1 hak" dediği için değişmedi.
- [ ] Yeni AAB'yi derle ve kapalı teste yükle; lisans test hesabıyla dört paketi de dene (satın al, hak eklendi mi, iade → kullanılmamış hak geri alındı mı).

---

## 3. Masal promptu v2 (diğerlerinden bağımsız)

A/B denemesi yapıldı, v2 seçildi ve kodda canlı prompt yapıldı. Ayrıntı ve komutlar: [hikaye-prompt-denemesi.md](hikaye-prompt-denemesi.md).

- [x] Deneme aracı (`tools/story-ab.js`), 24 masalluk A/B denemesi ve karar (9 Aralık 2026).
- [x] `story.js` ve `index.js` v2'ye geçirildi, eski prompt `tools/story_v1.js` olarak arşivlendi (sunucu 201/201).
- [x] Kahramanlar birbirine benziyordu (herkes aynı yüz, aynı saç): görünümü artık sunucu her masal için rastgele seçiyor, Claude yalnızca kıyafetin türünü ekliyor (`appearance.js`). Ayrıca bozuk `character_description` (deneme sırasında bir masalda Türkçe iskelet metni buraya taşmıştı) artık resim modeline gitmez; sunucunun kurduğu tarif kullanılır.
- [ ] Resim modeli seçilen görünümleri gerçekten çiziyor mu? Ücretli ama ucuz (her komut ~0,05 $): önce `node tools\resim\5-gorunum.js --kuru` (para harcamaz), sonra `node tools\resim\5-gorunum.js eski` ve `node tools\resim\5-gorunum.js`; `tools\resim\cikti\gorunum-eski.html` ile `gorunum.html` yan yana bakılır. Farkı beğenmezsek resim istemine ek ayar yapılır.
- [ ] Küçük kontrol (2 çağrı, ücretli; "büyüğe haber ver" satırı ve görünüm tarifi için): `node tools\story-ab.js --inputs 4,3 --arms v2`. `ozet.md` sonunda "Görünüm tarifi" ve "Dost adı" satırları çıkar: Claude sunucunun seçtiği görünümü aynen yazmış mı, verilen dost adını kullanmış mı.
- [x] Sunucu yayınlandı (9 Aralık 2026) ve uygulamada denendi: kahramanlar ve dostlar farklı çıkıyor.
- [x] Windows'taki deneme anahtarı değişkeni silindi (9 Aralık 2026).
- [ ] Console'daki deneme anahtarını sil (kullanıcı kendisi silecek; canlı anahtara dokunma).
- [x] Dost adları hep aynı birkaç addı (Pamuk, Pofuk, Bipo, Fındık): ad artık sunucuda tür listesinden seçiliyor (`companion.js`, sunucu 231/231). Deneme aracının özeti ve Cloud Logs'taki `friendNamed` Claude'un adı kullanıp kullanmadığını gösterir.

---

## 4. Canlıya çıkmadan önce: güvenlik ve diğer her şey

Tam liste, bulgular ve adımlar: [canliya-cikis-guvenlik.md](canliya-cikis-guvenlik.md). Özet:

- **Önemli bulgu:** canlıda App Check KAPALI ve günlük cihaz freni 1000 (`backend/functions/.env`). Kapalı test bitince `.env` silinip deploy edilecek.
- [ ] App Check hazırlığı (Play Integrity bağlantısı, SHA-256, Token Verifier rolü, debug jetonları) ve açılışı.
- [ ] Günlük sınırlar (cihaz 30, ücretsiz genel 100: 2026-12-09'da 300'den indirildi, deploy bekliyor).
- [ ] API anahtarları: Anthropic harcama limiti, fal.ai otomatik yüklemenin kapalı olması, Google API anahtarı kısıtı, Console'daki deneme anahtarı.
- [ ] Bütçe uyarıları, hesap güvenliği (2 adımlı doğrulama, eski hesabı projeden çıkarma), yükleme anahtarı yedeği.
- [ ] Firestore yedeği, TTL ilkeleri, bildirilen masalları kimin okuyacağı.
- [ ] `npm audit fix` (8 uyarı, dolaylı paketler), `test_backend.js`'i gerçek App Check testine çevirme.
- [ ] Hukuk: Google Turkish SCC + KVKK bildirimi kaydı, yasal metin tarihleri.

---

## Önerilen sıra

1. Yeni adı seç ve kontrol et.
2. Paket adının da değişeceğini kesinleştir.
3. Ad değişikliği.
4. Fiyat paketleri.
5. Yeni sürüm ve kapalı test.
