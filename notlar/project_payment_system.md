---
name: project-payment-system
description: "Masal hakları/ödeme sistemi (2026-11-22): kurallar, mimari, kullanıcının yapması gereken kurulum adımları ve bilinen sınırlar"
metadata:
  node_type: memory
  type: project
  originSessionId: 9c20f86b-8bf8-4420-8d56-c50b1225cd12
  modified: 2026-11-23T13:51:25.213Z
---

2026-11-22'de eklendi, commit 38704d8 (dev-alp, pushlandı): cihaz başına 3 hoş geldin masalı, hesabın açılışından
1 ay sonra her ay 1 ücretsiz (birikmez), sonrası Google Play `masal_1` = 1 hak (fiyat Play Console'da: 40 TL, 2026-11-23;
kodda fiyat yok). Ayrıntılı kurulum ve güvenlik: docs/odeme-sistemi.md.

Mimari: Android ID (MainActivity.kt MethodChannel "senin_masalin/device") → backend HMAC(ACCOUNT_ID_SALT) → accounts/{id}
(credits.js saf kurallar, ledger.js transaction'lar, play.js Google Play Developer API, identity.js). Fonksiyonlar:
getCredits (getQuota kaldırıldı), generateStory (hak harcar/iade eder, consumeAppCheckToken), redeemPurchase
(Google'a sorar, idempotent purchases/{sha256(token)}, server consume; olmazsa client consume), syncVoidedPurchases
(6 saatte bir iade). Frontend: CreditsService (ValueNotifier), PlayBilling (in_app_purchase 3.3.1, autoConsume:false,
applicationUserName=accountTag), CreditsPaywall, CreditsScreen, menü rozeti. Ebeveyn notu v4.
Kullanıcı kararı (2026-11-23): yetişkin kapısı (ParentalGate) uygulamanın HİÇBİR yerinde yok, widget silindi; geri
ekleme (test/parental_notice_test.dart denetler). Metinler ebeveyne Play Store'da satın alma kimlik doğrulamasını öneriyor.
Aynı gün: profil düzenleme (uzun bas → Düzenle/Sil, SplashScreen(editing:)), başarımlar 9→25 (okuma başarımları masal
sonunda, çeşitlilik için ChildProfile.usedPlaces/Tones/Seasons/Friends/Lessons). Snack'lerin hepsi zaten showMagicSnack.
Bunlar commit ee2660b (dev-alp, pushlandı).
Hukuk aşaması (2026-11-23, commit 74ce898 pushlandı): ebeveyn penceresi aydınlatma ("Okudum, devam et"); gizlilik politikası
sürüm 3 aynı adreste (hukuki sebepler m.5/2-c/f, yurt dışı aktarım, haklar); Kullanım Koşulları yayında
https://claude.ai/artifact/PVVrY6KGAspbxD8kpQhYtb (iki sayfa da "linki olan herkes" ile paylaşıldı, doğrulandı); kaynaklar
backend/hosting/*.html, artifact dosyası backend/tools/make-artifact.js ile üretilir. Unvan: Albatix Software (Batuhan
Özyildirim şahıs işletmesi), adres Orhan Gazi Mah. 1683. Sk. No:14A D:22 Esenyurt/İstanbul (soyadı "Özyildirim" doğru, kullanıcı onayladı).
Google Turkish SCC KARARI (2026-11-23): CDPA kabul edildi; konsolda Türkiye seçeneği yok; destek legal-notices@google.com
dedi; kullanıcı BEKLEMEDEN RİSK KABUL etti, yayına devam (tekrar sorma). Sözleşme ileride gelirse: imzala + 5 iş günü
KVKK bildirimi + politikaya geri ekle (terms.test.js "standart sözleşme" testi güncellenir). Politika sürüm 4 artık
standart sözleşme beyan ETMİYOR. Kalan: Anthropic (kredi/limit + destek mesajı).
PAKET ADI DEĞİŞTİ (2026-11-23, commit 270f825 pushlandı): com.albatixsoft.benimmasalim (eski com.benimmasalim.benim_masalim).
Yeni Firebase Android app 1:559041433191:android:ce878bf7ad488f5d61cec2; google-services.json iki istemciyi de içerir;
backend play.js PACKAGE_NAME güncellendi → functions DEPLOY GEREKLİ. App Check (Play Integrity, SHA-256) yeni uygulama
için kurulmalı. Eski Firebase Android uygulaması temizlikte silinecek. Play Console'da uygulama "Senin Masalın" oluşturuluyor.
Günlük cihaz freni varsayılanı 5→20; ücretsiz genel fren 300, ücretli 3000.

**Why:** Resimli masal pahalı (eski tahmin ~$0.17-0.20/masal, Kontext pro; 2026-12-08'den beri FLUX 3 Klein ile
resimler ~$0.05, bkz. [[project-image-models]]); kullanıcı açığı kalmayan bir sistem istedi.

**How to apply:** 2026-11-23 YAPILDI: ACCOUNT_ID_SALT secret, Play Android Developer API açık, deploy (getCredits,
redeemPurchase, syncVoidedPurchases canlı; getQuota silindi; kimliksiz istekler 401). Proje numarası 559041433191 →
servis hesabı 559041433191-compute@developer.gserviceaccount.com. Bekleyenler: telefonda deneme, bu SA'yı Play Console'a davet
(finansal veri + sipariş yönetimi), lisans testçileri (masal_1 ürünü 2026-11-23 OLUŞTURULDU: seçenek satin-al, 40 TL, yalnızca Türkiye, eski sürümlerle uyumlu, etkin), App Check açılınca
SA'ya "Firebase App Check Token Verifier" rolü. Yayındaki Claude gizlilik sayfası henüz eski (hukuk aşamasında
yayımlanacak, bkz. [[project-deploy-state]]). Bilinen sınırlar: fabrika ayarı/yeni Android kullanıcısı yeni hediye
alır (ileride Play Integrity device recall); haklar telefona bağlı, yeni telefona taşıma elle (orderId ile).
Font: Google Fonts Fredoka'nın kendisinde ş Ş ğ Ğ İ yok; aynı commit'te yazı tipinin kendi bileşenleriyle eklendi
(frontend/tool/fredoka, test/fonts_turkish_test.dart). Fredoka yeniden indirilirse bu betikler tekrar çalıştırılmalı.

PAKETLER (2026-12-09): Play Console'da masal_1 (24,99), masal_5 (99,99), masal_10 (179,99), masal_30 (499,99) etkin, yalnızca Türkiye;
%15 hizmet ücreti kademesi KAYITLI; banka hesabı ekli. Kod yazıldı (credits.js PRODUCTS, uygulamada kStoryPacks + StoryPackList), deploy ve commit YOK.
Ayrıntı: docs/odeme-sistemi.md "Paketler ve fiyatlar", docs/yapilmasi-gerekenler.md.

BEKLİYOR (2026-12-03, banka ve %15 kademesi 2026-12-09'da tamamlandı): Play ödeme profiline banka hesabı (TL, IBAN) eklenmedi; kullanıcı ekleyecek. Ayrıca %15 hizmet bedeli
kademesine kayıt (hesap grubu) gerekiyor, yoksa %30 kesilir. Türkiye'de ücretler 31 Aralık 2026'ya kadar değişecek (oranlar
açıklanmadı, yalnızca ek %5 faturalandırma ücreti duyuruldu).
