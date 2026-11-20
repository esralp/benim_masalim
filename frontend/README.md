# Benim Masalım (Flutter uygulaması)

Çocuğun seçtiği öğelerle (tema, mekan, görev, ders, ton, mevsim, yoldaş) yapay zekâ ile
kişiselleştirilmiş masal yazan uygulama. Backend için `../backend/README.md`'ye bak.

## Çalıştırma ve test
```
flutter pub get
flutter run            # bağlı Android cihaz/emülatör
flutter analyze        # 0 bildirim olmalı
flutter test           # tüm testler
```
Debug cihazda masal üretmek için App Check debug jetonunu Firebase Console'a eklemelisin
(adımlar `../backend/README.md` içinde).

## Platformlar
- **Android:** hazır.
- **iOS / macOS / web / Windows / Linux:** Firebase yapılandırılmadığı için masal ÜRETİMİ çalışmaz.
  Uygulama yine de açılır; kütüphane ve profil çalışır, masal üretimi "bu cihazda henüz
  kullanılamıyor" der. iOS için: `flutterfire configure`, Firebase Console'da iOS uygulaması +
  App Check (App Attest/DeviceCheck) kaydı ve `ios/Runner` için entitlements gerekir.

## Yayına çıkmadan önce doldurulacaklar
Adım adım yayın listesi ve Play Console formlarının cevapları: `../docs/play-console-rehberi.md`.
Gizlilik politikası taslağı: `../backend/hosting/gizlilik.html` (Firebase Hosting ile yayınlanır).

- **Gizlilik politikası adresi:** `lib/presentation/screens/about_screen.dart` içindeki
  `kPrivacyPolicyUrl` = Claude'da yayınlanan sayfa (https://claude.ai/artifact/TSLFLGZ1CG91gMbEvqhqyx).
  Herkese açık paylaşılmış olmalı ve Play Console'daki adresle AYNI olmalı. Hakkında ekranında
  "Gizlilik politikasını aç" düğmesi çıkar; çocuk tarayıcıya gidemesin diye önce yetişkin sorusu sorulur.
- **İletişim e-postası:** aynı dosyadaki `kContactEmail` = developer@albatixsoft.com (veri silme talepleri).
- **Ebeveyn bilgilendirme metni:** `lib/presentation/widgets/parental_notice.dart` ve
  `about_screen.dart`'taki metinler kısa bir bilgilendirmedir, hukuki metin DEĞİLDİR. Gizlilik
  politikasıyla birlikte (KVKK / Google Play Aileler politikası vb. açısından) gözden geçirilmeli.
  Metin önemli ölçüde değişirse `GlobalState._parentalNoticeKey` sürümünü artır: ebeveynlerden
  yeniden onay istenir (şu an v2). Metindeki saklama süreleri backend'le aynı olmalı
  (`backend/functions/index.js`: `USAGE_TTL_DAYS`, `REPORT_TTL_DAYS`); `test/about_screen_test.dart` denetler.
- **Resimli masallar:** fal.ai kredisi yüklenince `lib/services/flutter_story_service.dart`
  içindeki `kImagesEnabled` değerini `true` yap. Bunu yapınca: (1) resim sağlayıcısını (fal.ai)
  ebeveyn bilgilendirmesine, Hakkında metnine ve gizlilik politikasına ekle; (2) `isTrustedImageUrl`
  yalnızca `fal.media` ve `fal.run` alan adlarını kabul eder, fal.ai adresleri taşırsa güncelle ve
  bir masalla dene.
- **Yükleme anahtarı (upload keystore) ve imza:** Play Store'a yüklenecek paket (AAB) bir anahtarla
  imzalanmalı. `android/key.properties` yokken AAB derlemesi bilerek HATA verir (debug anahtarıyla
  imzalı paket Play'e yüklenemez); APK derlemeleri (yerel deneme) etkilenmez.
  1. Anahtarı oluştur (repo DIŞINDA, güvenli bir yerde; yedekle, şifreleri kaybetme):
     `keytool -genkey -v -keystore C:/Users/KULLANICI/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
  2. `android/key.properties` dosyasını oluştur (git'e girmez):
     ```
     storePassword=...
     keyPassword=...
     keyAlias=upload
     storeFile=C:/Users/KULLANICI/upload-keystore.jks
     ```
  3. `flutter build appbundle --release`
  4. Parmak izlerini al (`keytool -list -v -keystore ... -alias upload`) ve SHA-256'yı Firebase App
     Check'e (Play Integrity), SHA-1'i Google Cloud API anahtarı kısıtına ekle. Play Uygulama
     İmzalama'nın kendi SHA-256 değerini de ekle.

## Kod yapısı (kısaca)
| Yer | Ne var |
|---|---|
| `lib/presentation/screens/` | Ekranlar (kayıt, menü, seçim sihirbazı, üretim, okuma, kaydetme, kütüphane, profil, hakkında) |
| `lib/presentation/widgets/` | Ortak parçalar (`routes.dart` opak geçişler, `shrunk_hit_area.dart`, `story_cover.dart`, `parental_notice.dart`...) |
| `lib/services/` | `flutter_story_service.dart` (backend + resim indirme + hata türleri), `achievement_service.dart` |
| `lib/presentation/screens/global_state.dart` | Çocuk profilleri, başarımlar (çocuğa özel), ebeveyn onayı |
| `lib/presentation/screens/saved_stories.dart` | Kaydedilen masallar (dosya tabanlı depo, eski SharedPreferences verisini taşır) |

## Tasarım notları
- **Ekran boyutları:** ekranlar 390x844 için tasarlandı. "Masal hazırlanıyor" ekranı bir tasarım
  tuvalinde kurulup küçük ekranlara orantılı küçültülür; menü içeriği 9:16 genişliğini aşmaz ve
  gerekirse kaydırılır; seçim rafındaki dokunma alanları komşularla çakışmaz. Düzen testleri
  (`test/menu_screen_test.dart`, `test/generating_story_screen_test.dart`,
  `test/layout_fixes_test.dart`) gerçek telefon boyutlarını ve büyük yazı ayarını kapsar.
- **Hata türleri:** `StoryGenerationException.kind` ekrana ne gösterileceğini belirler: geçici
  hatalarda "Vazgeç" (ana sayfaya döner) ve "Tekrar Dene", seçim sorunlarında "Seçimlere dön",
  günlük hak bitince "Tamam".
- **Çocuğun adı telefondan çıkmaz:** `lib/services/name_privacy.dart`. Yapay zekâya gerçek ad yerine aynı ses
  sınıfından (son ünlü + bitiş harfi) bir yer tutucu ad gider; masal gelince telefonda gerçek adla değiştirilir,
  böylece Türkçe ekler doğru kalır. Bildirimlerden ad "[ad]" olarak çıkarılır. `test/name_privacy_test.dart`.
- **Yetişkin kapısı:** `ParentalGate` (`widgets/parental_gate.dart`): çocuğun yanlışlıkla ya da
  kendi başına yapmaması gereken işlemlerin (verinin yapay zekâya gönderilmesini onaylamak, dış
  bağlantı açmak) önünde, iki basamaklı × tek basamaklı bir çarpma sorusu sorar. Yeni bir dış
  bağlantı ya da onay eklenirse mutlaka bundan geçirilmelidir.
- **Geri düğmesi:** ekranların sol üstünde `MagicIconButton.back` kullanılır (krem zemin, kahverengi
  çerçeve). Düz siyah ok kullanılmaz; `test/magic_dialog_test.dart` denetler.
- **Hata mesajları:** kullanıcıya ham hata metni (`$e`) gösterilmez; teknik ayrıntı `debugPrint` ile
  konsola yazılır. `test/magic_dialog_test.dart` denetler.
- **Popup ve bildirimler:** uyarı pencereleri için `MagicDialog` (`widgets/magic_dialog.dart`),
  kısa bildirimler için `showMagicSnack` (`widgets/magic_snack.dart`), köşe düğmeleri için
  `MagicIconButton` kullanılır. Varsayılan `AlertDialog` ve `SnackBar` KULLANILMAZ; bunu
  `test/magic_dialog_test.dart` içindeki kural testi denetler.
- **Seçim sayfası kaydırılmaz:** sihirbaz adımları (`story_selection_screen.dart`) sabittir.
  İçerik ekrana sığmıyorsa bütün sayfa orantılı küçülür (FittedBox); modern telefonlarda
  küçülme olmaz. Sürüklenen kutu, küçültme ölçeğini `dragAnchorStrategy` ile hesaba katar.
- **Sihirbaz geçişi hep aynı:** her adımda seçimden sonra 250 ms bekleme, ardından ortak
  `AppRoutes.slide` (600 ms, sağdan kayma). Adıma özel süre/eğri verilmez; `test/story_selection_guard_test.dart`
  tüm adımların aynı davrandığını denetler.
- **Dokunmayı yakalayan süsler:** ekranın üstüne bindirilen süs çizimleri (bulutlar gibi)
  dokunmayı yakalamamalıdır, yoksa altlarındaki butonlar çalışmaz. `MagicalCloudsPainter`
  bunu `hitTest => false` ile yapar.
- **Kahraman adı ekranı ve klavye:** düzen yalnızca ekran boyutuna ve "görülen en büyük" üst
  boşluğa bağlıdır; klavye açılınca sayfa yeniden ölçülmez ve ayıcık animasyonu durur
  (`TickerMode`). Bu ekran tam ekran (immersive) modu KULLANMAZ: bazı telefonlar klavyeyle
  durum çubuğunu geri getirip sayfayı sıçratıyordu. Davranış `test/splash_keyboard_test.dart`
  ile korunur.
- **Animasyonlu WebP'ler (ayıcıklar):** Flutter'ın kendi oynatıcısıyla (`Image.asset`) çalışır;
  kareler ihtiyaç oldukça çözülür. Hız, dosyanın kare sürelerindedir (`waving_bear.webp`:
  42 ms ≈ 24 kare/sn; dosya yeniden dışa aktarılırsa süreleri kontrol et, test denetler).
  Sürekli oynayan animasyon kendi `RepaintBoundary`'sinde olmalıdır; yoksa her kare bütün sayfayı
  yeniden çizer. (Eskiden `gif` paketi 100 karenin hepsini önceden çözüp ~144 MB bellek tutuyordu.)
- **Android pencere zemini:** `values/colors.xml` içindeki `app_window_background` (krem). Klavye
  açılıp kapanırken Android pencereyi yeniden boyutlandırır; çizim geriden gelirse bu zemin görünür,
  beyaz olunca "beyaz çizgi" gibi parlıyordu. Native kaynak değişiklikleri hot restart ile değil,
  uygulamayı yeniden kurarak (`flutter run`) devreye girer.
- **Performansı hangi modda ölçmeli:** debug modu çok yavaştır (özellikle orta seviye
  telefonlarda); akıcılığı `flutter run --profile` ile değerlendir. Profile modunda App Check yine
  debug sağlayıcısını kullanır (`kReleaseMode` false), yani masal üretimi de çalışır. `--release`
  derlemesi Play Integrity ister; Play Store dışından kurulunca masal üretimi "doğrulanamadı" der.
