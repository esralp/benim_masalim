---
name: project-deploy-state
description: "Senin Masalın backend'in canlı durumu (Firebase projesi, hesap, bölge, resim kapalı) ve bekleyen kurulum adımları"
metadata:
  node_type: memory
  type: project
  originSessionId: 9c20f86b-8bf8-4420-8d56-c50b1225cd12
  modified: 2026-11-22T12:04:01.733Z
---

Firebase projesi `masal-app-35811` yeni bir Google hesabına taşındı; CLI'da bu hesap kullanılıyor
(`firebase login:use`). Blaze planında. Firestore `europe-west1`'de, Cloud Functions (v2)
`generateStory`, `getQuota`, `reportStory` aynı bölgede deploy edildi ve `node test_backend.js`
"GÜVENLİ" verdi (2026-11-19). `CLAUDE_API_KEY` ve `FAL_API_KEY` Secret Manager'da kayıtlı.

Resimli masal KAPALI: `kImagesEnabled = false` (fal.ai kredisi yok); backend `skipImages` ile
yalnızca metin döndürür.

**Why:** Deploy'da Firestore'un yanlışlıkla `nam5`'te açılıp silinmesi, Blaze gereksinimi ve
hesap taşıma yaşandı; konum kalıcı olduğu için tekrar `firebase deploy` öncesi
`(default)` veritabanının var olduğundan emin olunmalı.

**How to apply:** Masal üretimi telefonda çalışmıyorsa önce App Check'e bak: Firebase Console
> App Check'te Android uygulaması kayıtlı mı ve debug jetonu ("Manage debug tokens") ekli mi.
Debug build'in jetonu `adb shell run-as com.albatixsoft.benimmasalim cat
shared_prefs/com.google.firebase.appcheck.debug.store.*.xml` ile okunabilir (logcat'ten
silinir). Bekleyen: Anthropic harcama limiti, SHA parmak izleri, API anahtarı kısıtı, TTL
kuralları, gizlilik politikası URL'si, Play dahili test, en son App Check "Enforce" ve eski
hesabı projeden çıkarmak.

Performans testi: kullanıcı akıcılığı debug modunda yargılıyordu (çok yavaş). Akıcılık için
`flutter run --profile` kullandır; profile'da App Check debug sağlayıcısı olduğu için masal da çalışır
(`--release` Play Integrity ister, Play dışından kurulunca "doğrulanamadı" der).

GÜNCEL (2026-12-03): App Check 14 günlük kapalı test BİTİNCE açılacak (kullanıcı kararı; yayın öncesi diğer
maddelerle birlikte hatırlat). `.env`'de `APP_CHECK_ENFORCEMENT=off` geri kondu (bir ara silinmişti), yani deploy'lar
App Check'i kapalı tutar. Açarken: Play Integrity (uygulama imzalama SHA-256) + Token Verifier rolü + debug
jetonları → `.env` sil → functions deploy. Tekrar oynatma koruması kodda hazır, yalnızca App Check açıkken çalışır.
App Check geliştirme sırasında KAPATILDI (kullanıcının isteğiyle, uygulama yayında değil):
`backend/functions/.env` içinde `APP_CHECK_ENFORCEMENT=off` ve `DAILY_STORY_LIMIT_PER_USER=1000`
(git'e girmez; varsayılanlar: App Check AÇIK, günlük cihaz freni 20, bkz. `config.js`). Genel günlük sınır 300 hep geçerli. **Yayından önce** bu dosyayı silip `firebase deploy --only functions` yapmak ve
App Check'i (SHA parmak izleri, Play Integrity, Enforce) tamamlamak ŞART; kullanıcıya hatırlat.

Yayın hazırlığı (2026-11-19, Play uyumluluk raporu sonrası): KODDA yapılanlar: reports 30 gün TTL
(`firestore.indexes.json`, `firebase deploy --only firestore`), günlüklerden çocuk verisi çıkarıldı
(`logsafe.js`), yetişkin kapısı (`ParentalGate`), onay v2, dokunulabilir gizlilik bağlantısı
(url_launcher), AAB derlemesi key.properties yokken hata verir, resim URL'si allowlist (fal.media/fal.run).
KULLANICININ yapacakları (bekliyor): backend'i deploy etmek (`--only functions,firestore`), gizlilik
politikası yazıp yayınlamak + `kPrivacyPolicyUrl` (https), `kContactEmail`, upload keystore +
`key.properties`, hukuki inceleme (KVKK/COPPA), Play Console beyanları (hedef kitle, IARC, Veri
güvenliği, reklam yok), App Check kurulumu, `.env` silip redeploy, Anthropic kredisi. Kullanıcıyla
birlikte yapılacak; gizlilik politikası TASLAĞINI ben yazabilirim (hukukçu onayı şart).

2026-11-19 (sonra): c2f4b3a commit+push edildi (dev-alp). TTL kuralları ve son backend canlıda.
Ek hazırlananlar: gizlilik politikası TASLAĞI `backend/hosting/gizlilik.html` (Firebase Hosting,
`firebase deploy --only hosting` → https://masal-app-35811.web.app/gizlilik; köşeli parantezli alanlar
ve hukuki inceleme bekliyor), Play Console rehberi + mağaza metinleri `docs/play-console-rehberi.md`.
Anthropic'in "Guidelines for organizations serving minors" rehberi var; yapay zekâ notu bu yüzden kalmalı.
İçerik eksiği (2026-11-19) GİDERİLDİ: 2026-12-03 kontrolünde 63 sihirbaz seçeneğinin hepsinin kendi görseli var.

Gizlilik politikası (2026-11-20): Claude Artifact olarak yayında ve HERKESE AÇIK:
https://claude.ai/artifact/TSLFLGZ1CG91gMbEvqhqyx (veri sorumlusu Albatix Software, developer@albatixsoft.com,
yalnızca Türkiye). Uygulamada kPrivacyPolicyUrl/kContactEmail ayarlı. Kaynak metin backend/hosting/gizlilik.html
(yedek: Firebase Hosting). Metin değişirse ikisi birlikte güncellenmeli. Hukukçu notu: docs/hukuki-inceleme-notlari.md
(asıl konu KVKK m.9: Anthropic'e düzenli aktarım; alternatif: çocuğun adını göndermeden masal yazdırmak).

Hukuk/Anthropic ön inceleme (2026-11-20, docs/hukuki-inceleme-notlari.md'de): Anthropic DPA yalnızca AB SCC; KVKK m.9 için
Türkiye standart sözleşmesi yok → önerilen çözüm: çocuğun adını göndermemek (ses uyumlu yer tutucu ad, telefonda değiştirme).
Ebeveyn penceresi aydınlatma + rızayı tek metinde birleştiriyor → 2026/347 ilke kararına aykırı olabilir; hizmet rızaya bağlı (2023/1041).
VERBİS büyük ihtimalle muaf (50 çalışan/100M TL altı). Anthropic kredi/limit konsolda, ben erişemiyorum.

ÇOCUĞUN ADI ARTIK GÖNDERİLMİYOR (2026-11-20): frontend/lib/services/name_privacy.dart — aynı ses sınıfından yer tutucu
ad Claude'a gider, telefonda gerçek adla değiştirilir; bildirimlerde ad "[ad]" olur. Onay v3. Politika (Claude sayfası v2 +
backend/hosting/gizlilik.html), rehber (Veri güvenliği: Ad toplanmıyor) ve hukukçu notu güncellendi. Canlı denemede 11/11
yer tutucu geri konabilir biçimdeydi. Backend'e "ad kuralı" + çocuk güvenliği kuralları + genişletilmiş yasaklı liste eklendi
(2026-11-22 deploy: "No changes detected" → canlıdaki kod 45fd432 ile aynı, kurallar canlıda). Deploy için her
cmd penceresinde `set FUNCTIONS_DISCOVERY_TIMEOUT=60` şart (yoksa 10 sn zaman aşımı); CLI oturumu düşerse
`firebase login --reauth` (developer@albatixsoft.com). Kalan aktarım: yaş/cinsiyet/seçimler → Anthropic (ABD), anonim uid/sayaç → Firebase (AB).

Hukuk cevapları (2026-11-22, kullanıcı hukukçu yerine benden istedi; docs/hukuki-inceleme-notlari.md "Araştırma sonucu"):
VERBİS yok (2 çalışan, gelir yok). Anthropic akışı büyük ihtimalle kişisel veri değil. Firebase akışı kişisel veri →
Google CDPA Ek 3 "Turkish SCCs" (fatura adresi TR) + 5 iş günü KVKK bildirimi. Sebep: sözleşmenin ifası + meşru menfaat →
açık rıza yok, pencere yalnızca aydınlatma ("Okudum, devam et"). Kullanım koşulları zorunlu değil, önerildi.
YAPILMADI, kullanıcı kararı (2026-11-22): bunlar Play yayın sürecine girmeden HEMEN ÖNCE yapılacak, şimdi değil:
pencere metni (aydınlatma), politika 5/8/11 (+ Claude sayfası), serbest metin uyarısı, kullanım koşulları, Google
Turkish SCC + KVKK bildirimi, Anthropic kredi/destek mesajı. Play hazırlığına geçilince önce bunları hatırlat.

Play dahili test (2026-11-23): 1.0.0 (+1) yayında, kullanıcının telefonu (adb xclv8heieezl6lqs) Play'den kurdu. Play imzalı
sürümün üstüne yerel derleme KURULAMAZ (imza farklı; silmek profilleri/masalları siler) → telefonda deneme için sürüm
numarası artırılıp AAB dahili teste yüklenir. 1.0.1 (+2) derlendi (açılış hızlandırma: HomeAssets.warmUp + rozet için
CreditsService.loadCached), kullanıcı yükleyecek; commit 25b0301 (pushlandı). masal_1 18:40'ta telefona henüz yayılmamıştı
("Ürün mağazada bulunamadı", Play hata vermeden boş liste döndü).
Claude Artifact'leri (gizlilik + kullanım koşulları) kullanıcının ESKİ Claude hesabına ait: Claude Code başka hesaptayken
"silinmiş/erişim yok" der, güncellenemez (okuma çalışır). Kullanıcı o hesaba dönünce aynı URL'ye yayın çalıştı
(2026-11-24, koşullar v2: haklar cihaza bağlı, yeniden yükleme/ayrı kullanıcı alanı/fabrika ayarı, masallar yalnızca cihazda).
Yedek plan: Firebase Hosting (backend/hosting, cleanUrls; henüz deploy EDİLMEDİ, /gizlilik 404).
Masallar uzatıldı (2026-11-24, commit 6aa0fd9 pushlandı; functions DEPLOY kullanıcı yaptı mı teyit et): talimatlar backend/functions/story.js'e taşındı (yaşa göre
sayfa başı 60-80 / 100-130 / 130-160 kelime, hikâye örgüsü kuralları, 2-3 paragraf), belirgin dengesizlikte sınır cümleleri
kaydırılır (balancePages), Claude zaman aşımı 150 sn. Aynı anda düzeltildi: reportStory'de FieldValue importu 38704d8'de
silinmişti → canlıda "masalı bildir" bozuktu (test/index-load.test.js artık yakalar). Okuma ekranı: StoryPageText (paragraflar,
sola hizalı, devamı varsa solma + ok). AAB 1.0.2 (+3) derlendi.
ANDROID YEDEĞİ AÇILDI (2026-11-24, commit ec6f9da; kullanıcı isteği: silip yükleyince masallar geri gelsin): allowBackup=true + res/xml
data_extraction_rules.xml / backup_rules.xml; YALNIZCA app_flutter/saved_stories.json + FlutterSharedPreferences.xml
(bulut), resimler sadece cihazdan cihaza aktarımda. Yedek kullanıcının kendi Google hesabında, günde ~1 kez → son yedekten
sonra kaydedilenler gelmeyebilir (metinlerde yazıyor). "Çocuğun adı telefondan çıkmaz" ifadesi her yerde "bize ve yapay zekâ
hizmetine gönderilmez" oldu; ebeveyn penceresi v5. Politika v5 + koşullar v3 yayında (aynı URL'ler). AAB 1.0.3 (+4).
Mağaza görselleri ve simge (2026-11-24): kullanıcı "mor gece + hilal" tasarımını seçti (ayıcık masal kitabının arkasında).
Play: frontend/assets_src/play_store/simge-512.png + tanitim-1024x500.png. Uygulama simgesi aynı tasarım:
assets_src/launcher (uyarlanabilir katmanlar, grup güvenli daireye sığdırıldı), pubspec flutter_launcher_icons.
Hepsi tool/store_graphics/make_store_graphics.py ile üretilir (çizimler kaynaktan doğrudan son boyuta küçültülür →
net). AAB 1.0.4 (+5), commit 36e8f34. Eski assets_src/app_icon*.png silindi (git geçmişinde duruyor).
YASAL METİNLER TAŞINDI (2026-11-25, commit 9d22147 pushlandı): Firebase Hosting ikinci site "benimmasalim" (firebase.json
hosting.site) → https://benimmasalim.web.app/gizlilik, /kullanim-kosullari, kök = index.html. Uygulama kPrivacyPolicyUrl/
kTermsUrl, metinlerin çapraz bağlantıları, terms.test.js (adresleri tek yerden denetler), belgeler güncellendi. Kullanıcı
yapacak: `firebase hosting:sites:create benimmasalim` + `firebase deploy --only hosting`, Play Console gizlilik adresini
değiştirmek. Claude artifact'leri yalnızca eski dahili sürümler için açık, artık güncellenmiyor. AAB 1.0.5 (+6).
benimmasalim.web.app 2026-11-25 YAYINDA (3 sayfa 200, içerik doğrulandı).
2026-11-25: benimmasalim.web.app/veri-silme sayfası + ana sayfa bağlantısı + uygulamada 'Silmek için' düğmesi (kDataDeletionUrl). AAB 1.0.6 (+7), commit 3ef364c pushlandı. Kapalı test 7 (1.0.6) 2026-11-25 incelemeye gönderildi (Alpha, Türkiye, benimmasalim listesi ~6 kişi → 12 gerekli). Play Veri güvenliği formu dolduruluyor (tüm veri türleri tamamlandı; finans/sağlık/tacir/mağaza ayarları da yapıldı), sırada mağaza girişi ve kapalı test.
PLAY HEDEF KİTLE KARARI (2026-12-02, kullanıcı onayladı): yaş grupları 5 yaş ve altı, 6–8, 9–12; 18+ ve karma kitle seçilmez.
Uygulamayı ebeveyn kullanır (oluşturur, okur, satın alır), masalı çocuk dinler; metinler ebeveyne hitap eder. Aileler politikası
geçerli; reklam/paylaşma/AD_ID/konum yok, ebeveyn kapısı gerekmiyor (yalnızca sosyal özellikte şart). Ayrıntı:
docs/play-console-rehberi.md "Hedef kitle ve içerik". fal.ai 18+ şartı: kullanıcı ebeveyn sayılır, yazılı onay istenmeyecek (2026-12-02 kararı, risk kabul). PDF indirme (2026-11-30, 5b6d9b1)
yalnızca Android kaydetme penceresiyle telefona yazar, paylaşma değildir.
SİMGE/MAĞAZA RENGİ MAVİ (2026-12-02, kullanıcı seçti): mor gece yerine gece mavisi (make_store_graphics.py SKY_IN #4B6DB2, SKY_OUT #112145;
eski mor #6A4BB3/#1E1245). play_store görselleri + launcher katmanları yeniden üretildi, dart run flutter_launcher_icons çalıştı
(Android+iOS simgeleri). Kullanıcı yapacak: Play Console'da simge-512 + tanitim-1024x500 yükle; telefondaki simge için yeni AAB.
KÜFÜR FİLTRESİ (2026-12-02, kullanıcı istedi): ortak liste backend/functions/blocked_words.json + uygulamada lib/services/content_filter.dart
(aynı liste; testler eşitliği ve ortak örnekleri test/blocked_words_cases.json denetler). Uygulama 'Kendi ... Yarat' penceresinde
(kutu temizlenir, 'Bu kelime olmaz') ve Kahraman Ekle/Düzenle adında (snack) Ekle'ye basınca engeller; ad sunucuya gitmediği için yalnızca
orada. Küfürler kelime başından/bitişik eşleşir, madde/şiddet tam eşleşir; ı korunur (sıkıcı≠sik). Kullanıcı yapacak: firebase deploy
--only functions + yeni AAB. Commit edilmedi.
İNCELEME DÜZELTMELERİ (2026-12-03, kullanıcı istedi; commit 528e60f pushlandı, AAB 1.0.7 (+8) derlendi ve kapalı teste yüklendi; functions deploy kullanıcı yaptı, App Check kapalı): (1) App Check tekrar oynatma koruması:
consumeAppCheckToken kullanılmış jetonu reddetmiyor, yalnızca request.app.alreadyConsumed işaretliyor → index.js
rejectReplayedAppCheckToken (generateStory/drawStoryPage/redeemPurchase ilk satırı; test her korumalı fonksiyonda arar).
(2) Çocuk adı baş harfi büyük: NamePrivacy.properName (Türkçe i/İ, ı/I), kayıtta + masala geri koymada; eski profiller
açılışta bir kez düzeltilir, eski masal metinleri değişmez. (3) Profilde "Okuma sayısı" (toplam sonuna kadar okuma);
okuma başarımları "Toplam N kez bir masalı bitirdiniz." (4) Hediye satırı "3'ten 2 kaldı" (lib/utils/turkish_number.dart).
(5) HİTAP "SİZ" (kullanıcı kararı): bütün uygulama ve sunucu mesajları "siz"; kısa düğme etiketleri yalın ("Kaydet",
"Vazgeç", "Tekrar dene"). Ebeveyn penceresi zaten "siz"di, sürümü (v6) değişmedi. Yasal sayfalar (backend/hosting) zaten
resmî. (6) clickmetal.wav: freesound.org/people/mobeyee/sounds/394500 ("Metal Click", mobeyee), lisans CC BY 3.0 → ad
"Hakkında ve gizlilik" → "Sesler" bölümünde yazıyor (silinmemeli). page_flip gecikmesi: kullanıcı
"sorun yok" dedi. Kullanıcı yapacak: functions deploy (App Check kapalı kalır) → yeni AAB (sürüm 1.0.7+8); App Check testten sonra. (Aşağıdaki "commit edilmedi" notları 528e60f ile çözüldü.) Yeni dosyalar (plank_button.dart,
sounds, turkish_number.dart, testler) git'te izlenmiyor; birlikte commit edilmeli. Diğer oturumun küfür filtresi de
commit edilmedi.
KARAKTER TUTARLILIĞI (2026-12-08, kullanıcı istedi; commit/deploy EDİLMEDİ): sayfalardan önce karakter kartı (drawStoryPage
page 0: kahraman + dost düz zeminde), 4 sayfa karta bakar; Claude companion_description + companion_in_scene yazar; kıyafet
yalnızca sahne gerektirirse değişir. Eski uygulamalar (≤1.0.7) eski akışla çalışır; kart için yeni AAB gerekir (önce functions
deploy, sonra AAB). gizlilik.html'de bir cümle düzeltildi → `firebase deploy --only hosting`. IMAGES_ENABLED hâlâ false;
gerçek fal.ai ile hiç denenmedi. Kullanıcı fal.ai'ye para yükledi; model karşılaştırması (FLUX.1 Kontext vs FLUX.2 pro) sırada.
Nano Banana önerilmedi (Gemini API şartları 18 yaş altına yönelik uygulamayı yasaklıyor).
RESİMLER AÇILDI (2026-12-08, kullanıcı istedi; kod hazır, commit/deploy EDİLMEDİ): IMAGES_ENABLED = true,
IMAGE_MODEL = "flux3-klein" (öncelik sırası ve maliyetler: [[project-image-models]]). Masal talimatına "tekrar eden yan
karakter/nesne her sahnede aynı İngilizce ifadeyle" kuralı eklendi. Gerçek fal.ai denemesi yapıldı (dört model, veri
adresiyle döndü, filtreye takılan yok); yeni sunucu kodu canlıda henüz denenmedi. Yapılacak: functions deploy (+ hosting:
gizlilik cümlesi) → emülatörde resimli masal + PDF denemesi → yeni AAB. Deploy sonrası testçilerin sürümünde de resim
çıkar. App Check hâlâ kapalı: fal otomatik bakiye yükleme kapalı kalmalı.

AD DEĞİŞTİ (2026-12-16): uygulama adı "Senin Masalın". Paket adı com.albatixsoft.benimmasalim, klasör/depo adı ve Firebase projesi aynı. Yeni hosting sitesi seninmasalin henüz açılmadı/yayınlanmadı; eski benimmasalim.web.app canlıda. Kalanlar: docs/yapilmasi-gerekenler.md bölüm 1.
