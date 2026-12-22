# Yapılması gerekenler

Yazıldığı tarih: 8 Aralık 2026.

**Durum (16 Aralık 2026):** Yeni ad **Senin Masalın**; koddaki ve belgelerdeki değişiklik yapıldı (bölüm 1'de kalanlar).
Fiyat paketleri Play Console'da ve kodda hazır (bölüm 2).

---

## Üretime başvururken hatırlatılacaklar

Not alındı: 16 Aralık 2026. Bu maddeler üretime başvuru sırasında hatırlatılacak; yeni bir AAB daha önce
derlenecekse **ondan önce** de geçerli.

`backend` klasöründe, cmd ile (güvenlik düzeltmeleri de bu deploy ile canlıya çıkar):

```
firebase login --reauth
set FUNCTIONS_DISCOVERY_TIMEOUT=60
firebase deploy --only functions
firebase hosting:sites:create seninmasalin
firebase deploy --only hosting
```

- [x] Yukarıdaki komutları çalıştır (16 Aralık 2026, fonksiyonlar ve yeni site yayında doğrulandı). Hosting yayınlanmadan yeni sürüm çıkarsa uygulamadaki gizlilik ve koşullar
      bağlantıları açılmaz. Deploy anında resmi yarım kalmış bir test masalı varsa kalan resimleri gelmez.
- [x] Play Console'da mağaza adı, açıklama, görseller, gizlilik/veri silme/kullanım koşulları adresleri, web sitesi ve veri güvenliği güncellendi (18 Aralık 2026).
- [x] Sürüm numarası 1.0.10 (+11) yapıldı (17 Aralık 2026). 1.0.9 (+10) yüklenmiş olsa da olmasa da güvenli.

---

## 1. Ad değişikliği: "Benim Masalım" → "Senin Masalın"

**Neden:** [benimmasalim.com.tr](https://www.benimmasalim.com.tr/) eski adla kişiye özel çocuk kitabı satıyor.

**Karar (16 Aralık 2026):** Görünen ad ve iç adlar değişti. **Paket adı `com.albatixsoft.benimmasalim` kalıyor**
(değişseydi Play'de yeni uygulama açılır, 14 günlük kapalı test ve 4 ürün baştan başlardı). Klasör ve depo adı
(`benim_masalim`) ile Firebase proje kimliği de aynı kaldı.

### Yapılanlar
- [x] Uygulama adı (Android, iOS), uygulama içi metinler, PDF bilgileri, lisans sayfası.
- [x] Yasal sayfalar ve ana sayfa (`backend/hosting/*.html`), web adresi kodda `seninmasalin.web.app`.
- [x] İç adlar: Dart paketi `senin_masalin`, `SeninMasalinApp`, platform kanalları, resim bileti anahtar bağlamı.
- [x] Testler ve belgeler.

### Kalanlar (sırayla)
- [x] Logo: `frontend/assets/images/logo.webp` "Senin Masalın" olarak düzeltildi (17 Aralık 2026; son harf n, S'nin üst kıvrımı ve kenarları pürüzsüzleştirildi).
- [x] Mağaza tanıtım görseli yeniden üretildi (`frontend/tool/store_graphics/make_store_graphics.py`; yalnızca `tanitim-1024x500.png` değişti, simgelerde yazı yok). Play Console'a yüklenecek.
- [ ] TÜRKPATENT marka araştırması (9, 16 ve 41. sınıflar).
- [x] Yeni web sitesini aç ve yayınla (**yeni AAB'den önce**, yoksa uygulamadaki yasal bağlantılar açılmaz).
      `backend` klasöründe: `firebase hosting:sites:create seninmasalin`, sonra `firebase deploy --only hosting`.
      Ad alınmışsa `backend/firebase.json`, `about_screen.dart`, yasal sayfalar ve testlerdeki adres birlikte değişir.
- [x] Play Console: mağaza adı ve açıklaması, gizlilik politikası ve veri silme adresleri, dört ürünün adı/açıklaması
      (ürünlerde uygulama adı geçmiyor, değişmedi). 18 Aralık 2026'da bitti; Yayın özeti'nden incelemeye gönderildi.
- [x] Eski `benimmasalim.web.app` sitesi silindi (18 Aralık 2026, kullanıcı isteğiyle; geri alınamaz). 1.0.9 ve öncesi sürümlerdeki gizlilik/koşul bağlantıları artık açılmaz, yeni sürümde adresler yeni siteyi gösteriyor.
- [ ] `videolar/` içindeki eski logo çalışmaları (`benim_masalim_3d*`) uygulamada kullanılmıyor; istenirse silinir.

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
- [x] Yeni AAB derlendi (17 Aralık 2026, 1.0.10 (+11), "Senin Masalın", 74,5 MB): `frontend/build/app/outputs/bundle/release/app-release.aab`.
- [x] AAB kapalı teste yüklendi (18 Aralık 2026, 1.0.10 (11), inceleme bekliyor).
- [x] Üretim erişimi için başvuruldu (18 Aralık 2026 16:02) ve ONAYLANDI (19 Aralık 2026). Sırada: ülke seçimi, üretim sürümü taslağı, telefon testi, gönderme.
- [x] İade koruması yazıldı (19 Aralık 2026): iade kontrolü 15 dakikada bir, masal hakkı harcanmadan hemen önce ek kontrol, hak harcandıktan sonra gelen iade kaydedilir ve günlüğe uyarı düşer (`backend/functions/refunds.js`). Borç mantığı yazıldı ama KAPALI.
- [x] Günlük masal sınırı cihaz başına 30'dan 20'ye indirildi (kod, `backend/functions/.env` ve belgeler; yayın bekliyor).
- [ ] İade korumasını yayınla: `backend` klasöründe cmd'de `set FUNCTIONS_DISCOVERY_TIMEOUT=60` sonra `firebase deploy --only functions`. Yayından sonra Cloud Logs'ta "İadeler kontrol edildi" satırları 15 dakikada bir görünmeli.
- [ ] Borç mantığı açılacaksa önce Kullanım Koşulları'na "iade edilen ödemeye karşılık kullanılmış masallar sonraki satın almadan düşülür" cümlesi yazılıp (gerekirse avukata gösterilip) yayınlanmalı. Açma ölçütü: bir ayda 3'ten fazla "hakkı zaten harcanmıştı" uyarısı ya da aynı hesapta tekrar. Ayar: `createLedger({ collectRefundDebt: true })`.
- [ ] İnceleme bitince Play'den kurulu sürümle telefonda dene: resimli masal, App Check (Play Integrity) geçiyor mu; lisans test hesabıyla dört paketi de dene (satın al, hak eklendi mi, iade → kullanılmamış hak geri alındı mı).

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
- [ ] Hukuk: Google Turkish SCC + KVKK bildirimi kaydı. (Yasal metin tarihleri 19 Aralık 2026 yapıldı ve site yayınlandı; iPhone ekleriyle 21 Aralık 2026 güncellendi.)

---

## Önerilen sıra

1. ~~Logo ve tanıtım görseli~~ (17 Aralık 2026'da bitti).
2. ~~Yeni web sitesi (hosting), sonra functions deploy~~ (16 Aralık 2026'da bitti).
3. Sürüm numarasını belirle, yeni sürüm (AAB) ve kapalı test.
4. Play Console'da ad, adresler ve yeni tanıtım görseli.
