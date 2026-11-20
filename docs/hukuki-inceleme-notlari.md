# Benim Masalım – Hukuki inceleme notları

Bu not, uygulamayı inceleyecek hukukçu için hazırlandı: uygulamanın kişisel veriyi nasıl işlediğini
ve karar verilmesi gereken soruları özetler. Teknik ayrıntılar kaynak koddan doğrulanmıştır; hukuki
değerlendirme içermez.

- **Uygulama:** Benim Masalım (Android). Çocuklar için, yapay zekâ ile kişiselleştirilmiş masal yazar.
- **Veri sorumlusu:** Albatix Software · iletişim: developer@albatixsoft.com
- **Yayın:** Google Play, **yalnızca Türkiye**. Ücretsiz, reklamsız, uygulama içi satın alma yok.
- **Yayındaki gizlilik politikası:** https://claude.ai/artifact/TSLFLGZ1CG91gMbEvqhqyx
  (kaynak metin: `backend/hosting/gizlilik.html`)

## Veri akışı

| Veri | Nerede | Kime aktarılır | Saklama |
|---|---|---|---|
| Çocuk profili (ad, yaş, cinsiyet), kaydedilen masallar, başarımlar, ebeveyn onayı | Yalnızca telefonda | Kimseye (Google Drive yedeğine de girmez) | Uygulama kaldırılana kadar |
| Masal yazmak için: yaş, cinsiyet, masal seçimleri, kullanıcının yazdığı serbest seçenek (**ad gönderilmez**, aşağıya bakın) | Her masalda gönderilir | Google Firebase (AB, Belçika) üzerinden **Anthropic PBC (ABD)** yapay zekâ hizmetine | Sunucumuz saklamaz; Anthropic kendi koşullarına göre en geç 30 gün (güvenlik incelemesine takılan içerik daha uzun) |
| Anonim oturum numarası + günlük masal sayacı | Firebase (AB) | — | 8 gün sonra otomatik silinir |
| Bildirilen masal (başlık, metin, neden, anonim numara) | Firebase (AB) | — | 30 gün sonra otomatik silinir |
| Teknik hata kayıtları (masal metni ve başlığı yazılmaz) | Google Cloud (AB) | — | Varsayılan 30 gün |

İlk masaldan önce ebeveyne kısa bir bilgilendirme gösterilir ve "Anladım, devam et" ile onay alınır.
Onay düğmesi, çocuğun geçemeyeceği bir çarpma sorusunun (yetişkin kapısı) arkasındadır.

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
- KVKK – Standart sözleşme bildirim modülü duyurusu: https://www.kvkk.gov.tr/Icerik/8043/Standart-Sozlesme-Bildirim-Modulu-Hakkinda-Kamuoyu-Duyurusu
- Anthropic – Guidelines for organizations serving minors: https://support.claude.com/en/articles/9307344-responsible-use-of-anthropic-s-models-guidelines-for-organizations-serving-minors
- Anthropic – API veri saklama: https://platform.claude.com/docs/en/build-with-claude/api-and-data-retention
- Google Play – Gizlilik politikası şartları: https://support.google.com/googleplay/android-developer/answer/10144311
