# Benim Masalım – Hukuki inceleme notları

Bu not, uygulamayı inceleyecek hukukçu için hazırlandı: uygulamanın kişisel veriyi nasıl işlediğini
ve karar verilmesi gereken soruları özetler. Teknik ayrıntılar kaynak koddan doğrulanmıştır; hukuki
değerlendirme içermez.

- **Uygulama:** Benim Masalım (Android). Çocuklar için, yapay zekâ ile kişiselleştirilmiş masal yazar.
- **Veri sorumlusu:** Albatix Software · iletişim: developer@albatixsoft.com
- **Yayın:** Google Play, **yalnızca Türkiye**. Ücretsiz, reklamsız, uygulama içi satın alma yok.
- **Yayındaki gizlilik politikası:** https://benimmasalim.web.app/gizlilik (Firebase Hosting; 25 Kasım 2026'ya kadar Claude sayfasındaydı)
  (kaynak metin: `backend/hosting/gizlilik.html`)

## Veri akışı

| Veri | Nerede | Kime aktarılır | Saklama |
|---|---|---|---|
| Çocuk profili (ad, yaş, cinsiyet), kaydedilen masallar, başarımlar, ebeveyn onayı | Telefonda; telefonun Google yedeklemesi açıksa kullanıcının KENDİ Google hesabındaki Android yedeğinde (24 Kasım 2026'dan beri, silip yükleyince masallar geri gelsin diye) | Bize gönderilmez; yedeği Google kullanıcı adına tutar, biz erişemeyiz | Telefonda uygulama kaldırılana kadar; yedekte kullanıcı silene kadar |
| Masal yazmak için: yaş, cinsiyet, masal seçimleri, kullanıcının yazdığı serbest seçenek (**ad gönderilmez**, aşağıya bakın) | Her masalda gönderilir | Google Firebase (AB, Belçika) üzerinden **Anthropic PBC (ABD)** yapay zekâ hizmetine | Sunucumuz saklamaz; Anthropic kendi koşullarına göre en geç 30 gün (güvenlik incelemesine takılan içerik daha uzun) |
| Anonim oturum numarası + günlük masal sayacı | Firebase (AB) | — | 8 gün sonra otomatik silinir |
| Bildirilen masal (başlık, metin, neden, anonim numara) | Firebase (AB) | — | 30 gün sonra otomatik silinir |
| Teknik hata kayıtları (masal metni ve başlığı yazılmaz) | Google Cloud (AB) | — | Varsayılan 30 gün |

İlk masaldan önce ebeveyne kısa bir bilgilendirme (aydınlatma) gösterilir; düğme "Okudum, devam et". Açık rıza istenmez.
(23 Kasım 2026: yetişkin sorusu (çarpma) kullanıcının kararıyla uygulamanın her yerinden kaldırıldı:
bilgilendirme, satın alma ve gizlilik bağlantısı. Satın almaları Google Play'in kendi ekranı onaylatır; ebeveynlere
Play Store'da satın alma kimlik doğrulamasını açmaları öneriliyor.)

## Karar verilmesi gereken sorular

1. **Yurt dışına aktarım (KVKK m.9, 7499 sayılı Kanun ile 1 Haziran 2024'ten itibaren değişen hâli).**
   **Güncelleme (20 Kasım 2026): çocuğun adı artık gönderilmiyor** (aşağıdaki teknik alternatif uygulandı).
   Her masalda yalnızca yaş, cinsiyet ve masal seçimleri ABD'deki Anthropic'e (ve AB'deki Google'a) aktarılıyor;
   anonim oturum numarası ve sayaçlar AB'deki Firebase'de tutuluyor. Bu verilerin kişisel veri sayılıp sayılmadığı
   ve kalan aktarım için ne gerektiği değerlendirilmeli.
   Bu düzenli bir aktarım. Aktarılan kaynaklara göre olağan faaliyet akışındaki aktarımlar "arızi"
   sayılmıyor; bu durumda açık rıza tek başına yeterli olmayabilir.
   - Anthropic ve Google ile Kurul'un standart sözleşmesi imzalanmalı mı, imzalanabilir mi?
     (Kurul'un 4 tip standart sözleşmesi var; imzadan sonra 5 iş günü içinde Kuruma bildirim gerekiyor.)
   - Bu mümkün değilse hangi yol izlenmeli (ör. çocuğun adını göndermeden masal yazdırmak teknik olarak
     mümkündür; masalda ad sonradan uygulama içinde yerleştirilebilir)?
2. **Aydınlatma ve açık rıza.** Ebeveyn bilgilendirme penceresi hem aydınlatma hem onay işlevi görüyor.
   Bunların ayrı metinler olması gerekir mi? Mevcut onay, çocuk adına velinin açık rızası olarak yeterli mi?
3. **Hukuki sebepler.** Politikanın 5. bölümünde yazılan dayanaklar (ebeveyn onayı, hizmetin sunulması,
   meşru menfaat) doğru mu?
4. **VERBİS.** Albatix Software'in kayıt yükümlülüğü var mı?
5. **Kullanım koşulları.** Uygulamada ayrı bir kullanım koşulları metni yok. Yapay zekâ üretimi içerik
   (yanlış ya da uygunsuz olabilir) ve sorumluluk sınırları için gerekli mi?
6. **Gizlilik politikasının son hâli.** Metin yayında; düzeltme gerekirse kaynak metin ve yayındaki sayfa
   birlikte güncellenir, önemli değişiklikte uygulama ebeveynden yeniden onay ister.

## Araştırma sonucu varılan cevaplar (22 Kasım 2026, hukuki görüş değildir)

Bu bölüm, hukukçu incelemesi yapılmadan, yayımlanmış kaynaklar ve kodun gerçek davranışı üzerinden
hazırlandı. Kesin değildir; özellikle (A) için Google'dan teyit alınmalı.

**A. Yurt dışına aktarım: iki ayrı akış var**

1. *Anthropic (ABD) akışı: büyük ihtimalle kişisel veri aktarımı sayılmaz.* Koddan doğrulandı: Anthropic'e
   giden istekte ad, anonim numara, cihaz bilgisi ya da başka bir tanımlayıcı yok (`callClaude`, metadata
   alanı gönderilmiyor). Giden şey yaş, cinsiyet ve masal seçimleri. Anthropic bunları bir kişiyle
   eşleştiremez; sunucumuz da masal metnini anonim numarayla birlikte saklamaz. KVKK m.3/1-d'deki
   "belirlenebilir kişi" ölçütüne göre bu veri seti tek başına kimseyi belirlemiyor.
   **Kalan risk:** Ebeveynin serbest metin kutularına kimliği belirleyici bir şey yazması (soyad, adres, okul
   adı gibi). Önlem: kutuların altına "kişisel bilgi yazmayın" uyarısı eklenmeli (yapılacak).
2. *Firebase / Google Cloud (AB, Belçika) akışı: kişisel veri aktarımıdır.* Anonim oturum numarası, Google'ın
   işlediği IP adresi, günlük sayaç ve bildirimler takma adlı (pseudonymous) kişisel veri sayılmalı.
   Olağan faaliyet akışında, düzenli bir aktarım olduğu için arızi aktarım + açık rıza yolu uygun değil.
   - **Google, Türkiye standart sözleşmesini (Turkish SCCs) sunuyor.** Cloud Data Processing Addendum,
     Ek 3 "Turkey", m.2.1–2.6 (son değişiklik 23 Ekim 2025): fatura adresi Türkiye'deyse ve Google
     seçimlik ek koşulları kabul için sunmuşsa, bunlar sözleşmeye eklenir. Kuruma bildirim **müşterinin**
     sorumluluğunda: imzadan sonra 5 iş günü içinde (KEP, fiziki ya da Standart Sözleşme Bildirim Modülü).
     İmzalayanın yetki belgesi de bildirime eklenir.
   - Cloud Firestore ve Cloud Functions, Google Cloud hizmeti olarak bu eke girer. Firebase Authentication
     ise Firebase'in kendi veri işleme koşullarına tabi; bu koşullarda Türkiye'ye özgü bir madde bulunamadı.
     Google'a sorulmalı.
   - **Yapılacak:** Faturalandırma hesabının adresinin Türkiye olduğunu kontrol etmek; Cloud Console →
     IAM ve Yönetici → Gizlilik ve Güvenlik sayfasında Türkiye sözleşmesi seçeneğine bakmak; yoksa Google
     Cloud destekten istemek; kabul edilirse 5 iş günü içinde Kuruma bildirmek.

**B. Hukuki sebep ve ebeveyn penceresi: açık rıza değil, yalnızca aydınlatma**

- *Masalın yazılması:* sözleşmenin ifası (m.5/2-c). Ebeveyn, veli sıfatıyla çocuğu için ücretsiz hizmeti
  kullanıyor ve yaş/cinsiyet/seçimler masalı yazmak için gerekli. (Ayrıca A.1'e göre giden veri büyük
  ihtimalle kişisel veri değil.)
- *Anonim numara, günlük sayaç, uygulama doğrulaması:* meşru menfaat (m.5/2-f): kötüye kullanımı ve
  maliyet aşımını önlemek. *Bildirilen masallar:* meşru menfaat (içerik güvenliği).
- Kurum rehberine göre önce açık rıza dışındaki şartlara bakılır. 2026/347 sayılı ilke kararına göre başka
  bir hukuki sebebe dayanılıyorsa ayrıca açık rıza metni sunulmamalı, yalnızca aydınlatma yapılmalı.
- **Sonuç:** Penceredeki "Devam ederek ... izin verdiğinizi onaylarsınız" cümlesi çıkarılmalı. Pencere
  "Ebeveyn bilgilendirmesi" (aydınlatma) olmalı, düğme "Okudum, devam et". (Yetişkin sorusu 23 Kasım 2026'da kaldırıldı.) Önceki öneri: yetişkin sorusu kalmalı (Google
  Play Aileler politikası ve çocuğun kendi başına geçmemesi için). Gizlilik politikasının 5., 8. ve 11.
  bölümlerindeki "ebeveyn onayı" ifadeleri de buna göre düzeltilmeli. 2023/1041 sorunu bu şekilde ortadan
  kalkar, çünkü hizmet artık rızaya bağlanmıyor.

**C. Kullanım koşulları:** KVKK ve Google Play açısından zorunlu değil. Önerilir: yapay zekâ içeriğinin
hatalı olabileceği, ebeveyn gözetiminin yerini tutmadığı, serbest metin kutularının kullanım kuralları,
hizmetin değişebileceği ya da durabileceği, uygulanacak hukuk (Türkiye). Tüketici mevzuatı (6502) nedeniyle
sorumluluğu tamamen dışlayan maddeler haksız şart sayılabilir; metin ölçülü tutulmalı.

**D. VERBİS:** Kayıt yükümlülüğü YOK. Albatix Software'in 2 çalışanı var ve henüz geliri yok, yani 50 çalışan ve
100 milyon TL bilanço eşiklerinin çok altında. Ana faaliyet de özel nitelikli veri işleme değil. Aydınlatma,
veri güvenliği ve başvurulara 30 gün içinde cevap verme yükümlülükleri devam eder.

## Hukuk aşaması (23 Kasım 2026) – yapılanlar ve kalanlar

**Yapıldı (kodda ve yayında):**
- Ebeveyn penceresi açık rıza değil **aydınlatma**: "Ebeveyn bilgilendirmesi", düğme "Okudum, devam et"; "onaylarsınız"
  cümlesi kalktı; veri sorumlusu ve kişisel bilgi uyarısı eklendi (2026/347 ilke kararı).
- **Gizlilik politikası (sürüm 3, aynı adres)**: veri sorumlusunun kimliği ve adresi; hukuki sebepler KVKK m.5/2-c
  (sözleşme) ve m.5/2-f (meşru menfaat), "açık rızaya dayanan işleme yok"; aktarılan kişiler ve yurt dışına aktarım
  bölümü; KVKK m.11 hakları, başvuru yolu ve 30 gün; masal hakları ve satın almalar.
- **Kullanım koşulları** yayımlandı: https://benimmasalim.web.app/kullanim-kosullari (kaynak
  `backend/hosting/kullanim-kosullari.html`): taraflar, yapay zekâ içeriği, masal hakları, ödeme, cayma hakkı istisnası
  (Mesafeli Sözleşmeler Yönetmeliği m.15/1-ğ), iade (Google Play), kullanım kuralları, fikri haklar, hizmetin sona
  ermesi, sorumluluk, uygulanacak hukuk (tüketici hakem heyeti/mahkemesi). Uygulamada Hakkında ve Masal Haklarım'dan açılır.
- Serbest metin kutusunda "Kişisel bilgi yazmayın" uyarısı.
- Metinlerin backend kurallarıyla aynı kaldığını testler denetler (`functions/test/terms.test.js`, `privacy-policy.test.js`).

**Google ile Türkiye standart sözleşmesi – KARAR (23 Kasım 2026):**
- Cloud Data Processing Addendum 23 Kasım 2026'da kabul edildi (developer@albatixsoft.com). Faturalandırma
  hesabı 019962-96EB22-18D25D, ülke Türkiye. Konsolda Türkiye standart sözleşmesi seçeneği yok.
- Google faturalandırma desteğinden Türkiye standart sözleşmesi isteniyor. **Kullanıcı kararı:** Google dönerse
  sözleşme imzalanır ve 5 iş günü içinde KVKK'ya bildirilir; dönmezse **kalan risk bilerek kabul edilir** ve
  yayına devam edilir.
- Gizlilik politikası (sürüm 4) artık standart sözleşme beyan etmiyor; yalnızca gerçekte var olanı söylüyor
  (AB'de barındırma, Google ile veri işleme eki, şifreleme). Sözleşme imzalanırsa politikaya geri eklenir ve
  `functions/test/terms.test.js` içindeki ilgili test güncellenir.
- Kalan risk: KVKK m.9'a tam uyum yok; şikâyet hâlinde idari para cezası riski. Aktarılan veri takma adlı ve az
  (hesap numarası, haklar, sayaçlar); çocuğun ya da ebeveynin adı, e-postası aktarılmaz.

- Sonuç (23 Kasım 2026): Google faturalandırma desteği (canlı sohbet) Türkiye sözleşmesini yapamadığını söyleyip
  legal-notices@google.com adresini önerdi. Kullanıcı beklememeye ve **kalan riski kabul ederek yayına devam etmeye**
  karar verdi. İleride istenirse bu adrese yazılabilir; sözleşme gelirse imzalanır, 5 iş günü içinde KVKK'ya
  bildirilir ve politikaya eklenir.
- Anthropic: kredi/limit kontrolü ve destek mesajı.
- Metinler hukukçu incelemesinden geçmedi; imkân olursa bir avukata okutulması önerilir.

## Resimli masallar (fal.ai) – metinler güncellendi (30 Kasım 2026, hukuki görüş değildir)

Resimli masal AÇIK (8 Aralık 2026; `backend/functions/config.js` → `IMAGES_ENABLED = true`). Model: FLUX 3 Klein
(Black Forest Labs, fal.ai üzerinden); yedekte FLUX 3.1 Fast ve FLUX.1 Kontext pro. Güvenlik filtresi açık.

**fal.ai koşulları ve yaş sınırı – KARAR (2 Aralık 2026)** (koşullar resmî sayfalardan 30 Kasım 2026'da okundu):
- Kullanım Koşulları, 2. madde (https://fal.ai/legal/terms-of-service): hizmeti kullanmak için 18 yaş şartı;
  kendi ürünüyle son kullanıcılara hizmet veren müşteri için: "you are responsible for ensuring that your End Users
  are at least 18 years of age (or the age of legal majority in the jurisdiction of the End Users)". "End Users" =
  müşterinin ürününü kullanan son kullanıcı müşterileri.
- Kabul Edilebilir Kullanım (https://fal.ai/legal/acceptable-use-policy): 18 yaş altı hizmeti kullanamaz; son
  kullanıcılar için yasal olarak gereken yaş doğrulamasının yapılmaması ihlal sayılıyor. İhlalde hesap askıya
  alınabilir ya da kapatılabilir.
- Benim Masalım çocuklar için bir uygulama (sözleşmenin tarafı ebeveyn olsa da) ve uygulamada yetişkin kapısı yok.
  Ebeveyni tek "son kullanıcı" saymanın yeterli olup olmadığı belirsiz.
- **Kullanıcı kararı (2 Aralık 2026): fal.ai'dan yazılı onay istenmeyecek.** Gerekçe: uygulamanın hitap ettiği kişi
  (çocuk) ile uygulamayı kullanan kişi farklı. Masalı ve resmi ebeveyn ister, satın almayı ebeveyn yapar; kullanım
  koşullarında da "kullanıcı ve sözleşmenin tarafı ebeveyn ya da yasal temsilcidir" yazıyor. Çocuk fal.ai'ya hiç
  bağlanmaz; istekler yalnızca sunucudan gider, çocuğun adı, fotoğrafı ve kimliği gitmez.
- Kalan risk bilerek kabul edildi: fal.ai, Play'deki çocuk yaş grubu beyanını ve yaş doğrulaması olmamasını farklı
  yorumlayıp hesabı kapatabilir. Bu durumda resimler gelmez; uygulama masalı resimsiz verir ve hakkı iade eder.
  Hesapta kalan kredi kaybedilebilir, bu yüzden kredi küçük miktarlarla yüklenmeli. fal.ai bir uyarı gönderirse
  çocuklara yönelik uygulamalara açıkça izin veren bir sağlayıcıya geçilir.

**Veri akışı (koddan, 30 Kasım 2026 güncel):**
- Sunucu → fal.ai: Claude'un yazdığı İngilizce karakter görünüşü ve sahne tarifleri (yaş, cinsiyet ve seçimlerden
  üretilir; fotoğraf yok, gerçek ad yok). Sayfalar için ilk çizilen resmin (karakter kartı; eski sürümlerde 1. sayfa)
  verisi de gider. (Karakter kartı 8 Aralık 2026'da eklendi: kahraman ve dost karakter düz zeminde.)
- Resimler sayfa sayfa istenir: sunucu → telefon sahne tariflerini mühürlü bilet olarak verir (sunucuda
  saklanmaz); telefon → sunucu her resim isteğinde bileti ve sayfalar için yapay zekânın ilk çizdiği resmi geri
  gönderir. Bilet telefonda (kaydedilen masalla birlikte, resimler tamamlanana kadar) durur.
- fal.ai → sunucu → telefon: resimler `sync_mode` ile veri olarak döner; herkese açık bağlantı oluşturulmaz,
  **telefon fal.ai'ye bağlanmaz** (IP adresi gitmez), sunucu resmi saklamaz. Bu tasarım canlıda henüz denenmedi.
- fal.ai'nin belgelerine göre: sunucular ABD'de ve başka ülkelerde; istek girdi ve çıktıları varsayılan olarak
  90 gün saklanır; `sync_mode` ile çıktı istek geçmişinde tutulmaz. `X-Fal-Store-IO: 0` başlığı gönderiliyor;
  doğrudan `fal.run` çağrısında etkisi DOĞRULANMADI, bu yüzden metinler "90 güne kadar saklayabilir" diyor.
- fal.ai için KVKK standart sözleşmesi aranmadı/yapılmadı; veri işleme eki (DPA) AB sözleşme maddelerine dayanıyor.
- Yeni sunucu kayıtları: masal isteği durumu (`storyRequests`: hak, teslim, sayfaların çizim durumu, ilk çizilen
  resmin parmak izi; içerik yok, 2 gün) ve bildirilen masalın resimleri
  (`reports/*/images`, 30 gün).

**Güncellenen metinler (henüz YAYINLANMADI):** `backend/hosting/gizlilik.html`, `kullanim-kosullari.html`
(yürürlük tarihi 30 Kasım 2026 yazıldı; yayın günü farklıysa güncellenmeli), `veri-silme.html`, ebeveyn
bilgilendirmesi (v6), Hakkında ekranı, resimli masalın sonundaki yapay zekâ notu. İfadeler koşulludur
("resimli masal hazırlanırken").

## Ücretli masallar eklendi (22 Kasım 2026) – yayından önce bakılacaklar

Uygulamaya masal hakları eklendi: cihaz başına 3 hediye masal, her ay 1 ücretsiz masal, sonrası Google Play
üzerinden uygulama içi satın alma (1, 5, 10 ve 30 masallık paketler; `masal_1/5/10/30`). Ayrıntı: `docs/odeme-sistemi.md`.

- **Yeni işlenen veriler:** Android ID'den sunucuda gizli anahtarla geri döndürülemez biçimde türetilen cihaz
  hesap numarası (takma adlı kişisel veri sayılmalı), hak hareketleri ve Google Play satın alma kaydı (sipariş
  numarası, ürün, zaman, durum; kart bilgisi gelmez). Saklama: 2 yıl (hak/satın alma), 400 gün (oturum
  eşleşmesi). Gizlilik politikasının kaynak metni (`backend/hosting/gizlilik.html`) ve uygulama metinleri
  güncellendi; **Claude'daki yayındaki sayfa henüz güncellenmedi** (hukuk adımlarıyla birlikte yayımlanacak).
- **Hukuki sebep:** hak ve satın alma kayıtları için sözleşmenin ifası (m.5/2-c); cihaz hesap numarasıyla
  kötüye kullanımın önlenmesi için meşru menfaat (m.5/2-f). Yine açık rıza gerekmiyor (bkz. B).
- **Kullanım koşulları artık daha önemli:** ücretli dijital içerik var. Fiyatın satın almadan önce gösterildiği
  (Google Play), masal yazılamazsa hakkın iade edildiği, hakların cihaza bağlı olduğu ve iade yolu (Google Play)
  yazılmalı. Mesafeli Sözleşmeler Yönetmeliği'ne göre anında ifa edilen elektronik hizmetlerde cayma hakkı
  istisnası için tüketicinin önceden bilgilendirilmesi gerekir; bunun Google Play akışında ve kullanım
  koşullarında nasıl karşılanacağı netleştirilmeli.
- **Google Play beyanları:** Veri güvenliği formuna "Cihaz veya diğer kimlikler" ve "Satın alma geçmişi",
  IARC anketine "dijital satın alma: evet" eklendi (`docs/play-console-rehberi.md`).

## Ön inceleme bulguları (20 Kasım 2026, hukuki görüş değildir)

1. **Yurt dışına aktarım (m.9):** Anthropic'in DPA'sı ticari koşullara otomatik dahil ve yalnızca AB standart
   sözleşmelerini (Module 2/3) içeriyor; Türkiye/KVKK'ya özgü bir sözleşme ya da Kurul'un standart sözleşmesi
   bulunamadı. Google Firebase için de KVKK'ya özgü bir sözleşme metni bulunamadı (Google Cloud gizlilik
   bildiriminde KVKK bölümü olduğu bildiriliyor, doğrulanmadı). Kurul'un standart sözleşmesinin bu
   sağlayıcılarla imzalanması pratikte zor görünüyor.
   **Teknik alternatif (UYGULANDI):** Çocuğun adı hiç gönderilmeden masal yazdırılabilir (Claude'a adla aynı ses uyumuna
   sahip bir yer tutucu ad verilir, uygulama masalı telefonda gerçek adla tamamlar). Bu durumda Anthropic'e
   yalnızca yaş, cinsiyet ve masal seçimleri gider; kimliği belirleyen bir bilgi gitmez. Anonim numara ve
   sayaçlar Firebase'de (AB) kalmaya devam eder. Bildirilen masallarda da ad, sunucuya gönderilmeden çıkarılır ("[ad]").
2. **Aydınlatma ve açık rıza:** Kurul'un 18.02.2026 tarihli 2026/347 sayılı ilke kararına göre işleme açık
   rızaya dayanıyorsa aydınlatma ve açık rıza metinleri farklı başlıklar altında ayrı metinler olmalı.
   Uygulamadaki ebeveyn penceresi şu an ikisini tek metinde birleştiriyor ("Devam ederek ... onaylarsınız").
   Ayrıca Kurul kararlarına göre açık rıza hizmet şartına bağlanamaz (2023/1041); masal yazma hizmeti şu an
   onaya bağlı. Hangi hukuki sebebe dayanılacağına göre (açık rıza mı, sözleşmenin ifası mı) pencere
   yeniden tasarlanmalı.
3. **VERBİS:** Genel istisna, yıllık çalışan sayısı 50'den az ve yıllık mali bilanço toplamı 100 milyon TL'den
   az olanlar için (bilanço esasına göre defter tutmayanlarda yalnızca çalışan sayısı). İşlenen veriler özel
   nitelikli değil. Albatix Software bu eşiklerin altındaysa kayıt yükümlülüğü büyük ihtimalle yok; şirketin
   rakamlarıyla teyit edilmeli. İstisna, aydınlatma ve veri güvenliği gibi diğer yükümlülükleri kaldırmaz.
4. **Kullanım koşulları:** KVKK ya da Google Play açısından zorunlu görünmüyor; yapay zekâ içeriğinin yanlış
   olabileceği ve sorumluluk sınırları için önerilir.

## Platform ve sağlayıcı şartları (bilgi için)

- **Google Play Aileler politikası:** çocuklara yönelik uygulama; gizlilik politikası herkese açık bir
  adreste, uygulama içinde bağlantı ve Veri güvenliği formu gerekiyor. Reklam yok.
- **Anthropic – "Guidelines for Organizations Serving Minors" (16 Mart 2026):** kullanıcıya yapay zekâ
  ile etkileşimde olduğunu söylemek ve çocuk güvenliği/gizlilik mevzuatına uyup bunu herkese açık bir
  belgede belirtmek isteniyor. Uygulama yapay zekâ bildirimini üç yerde yapıyor.

## Kaynaklar
- KVKK – 2026/347 sayılı ilke kararı (açık rıza ve aydınlatma ayrı): https://www.kvkk.gov.tr/Icerik/8710/veri-sorumlulari-tarafindan-acik-riza-ve-aydinlatma-metinlerinin-ayri-ayri-duzenlenmesi-gerektigi-hakkinda-kisisel-verileri-koruma-kurulunun-18-02-2026-tarihli-ve-2026-347-sayili-ilke-kararina-iliskin-kamuoyu-duyurusu
- KVKK – 2023/1041 (açık rıza hizmet şartına bağlanamaz): https://kvkk.gov.tr/Icerik/7768/2023-1041
- VERBİS istisnaları (2025/1572 uygulama esasları): https://www.alomaliye.com/2026/01/13/kisisel-verileri-koruma-kurulunun-2025-1572-sayili-kararinin-uygulama-esaslari/
- Anthropic – Data Processing Addendum: https://www.anthropic.com/legal/data-processing-addendum
- KVKK – Yurt dışına aktarım: https://www.kvkk.gov.tr/Icerik/2053/Yurtdisina-Aktarim
- Google Cloud – Data Processing Addendum (Ek 3, Turkey): https://cloud.google.com/terms/data-processing-addendum
- Google Cloud – Gizlilik bildirimi (KVKK bölümü): https://cloud.google.com/terms/cloud-privacy-notice
- Firebase – Data Processing and Security Terms: https://firebase.google.com/terms/data-processing-terms
- KVKK – Standart sözleşmeler: https://www.kvkk.gov.tr/Icerik/7929/Standart-Sozlesmeler
- KVKK – Standart sözleşme bildirim modülü duyurusu: https://www.kvkk.gov.tr/Icerik/8043/Standart-Sozlesme-Bildirim-Modulu-Hakkinda-Kamuoyu-Duyurusu
- Anthropic – Guidelines for organizations serving minors: https://support.claude.com/en/articles/9307344-responsible-use-of-anthropic-s-models-guidelines-for-organizations-serving-minors
- Anthropic – API veri saklama: https://platform.claude.com/docs/en/build-with-claude/api-and-data-retention
- Google Play – Gizlilik politikası şartları: https://support.google.com/googleplay/android-developer/answer/10144311
