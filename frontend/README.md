# Senin Masalın (Flutter uygulaması)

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
- **iOS:** kod hazır (cihaz kimliği, App Store satın alma, ebeveyn kapısı, App Attest izin dosyası). Çalışması için
  Firebase'e iOS uygulamasının eklenmesi (`flutterfire configure`) ve App Store Connect kurulumu gerekir; adımlar
  `../docs/odeme-sistemi.md` → "iPhone (App Store)". O zamana kadar uygulama açılır ama masal üretimi ve masal hakları
  çalışmaz. PDF olarak indirme yalnızca Android'de.
- **macOS / web / Windows / Linux:** Firebase yapılandırılmadığı için masal ÜRETİMİ çalışmaz.
  Uygulama yine de açılır; kütüphane ve profil çalışır, masal üretimi "bu cihazda henüz
  kullanılamıyor" der.

## Yayına çıkmadan önce doldurulacaklar
Adım adım yayın listesi ve Play Console formlarının cevapları: `../docs/play-console-rehberi.md`.
Gizlilik politikası taslağı: `../backend/hosting/gizlilik.html` (Firebase Hosting ile yayınlanır).

- **Gizlilik politikası adresi:** `lib/presentation/screens/about_screen.dart` içindeki
  `kPrivacyPolicyUrl` = https://seninmasalin.web.app/gizlilik (Firebase Hosting; kaynak `backend/hosting`).
  Play Console'daki adresle AYNI olmalı. Hakkında ekranında
  "Gizlilik politikasını aç" düğmesi çıkar ve sayfayı tarayıcıda açar.
- **İletişim e-postası:** aynı dosyadaki `kContactEmail` = developer@albatixsoft.com (veri silme talepleri).
- **Ebeveyn bilgilendirme metni:** `lib/presentation/widgets/parental_notice.dart` ve
  `about_screen.dart`'taki metinler kısa bir bilgilendirmedir, hukuki metin DEĞİLDİR. Gizlilik
  politikasıyla birlikte (KVKK / Google Play Aileler politikası vb. açısından) gözden geçirilmeli.
  Metin önemli ölçüde değişirse `GlobalState._parentalNoticeKey` sürümünü artır: ebeveynlerden
  yeniden onay istenir (şu an v6). Metindeki saklama süreleri backend'le aynı olmalı
  (`backend/functions/index.js`: `USAGE_TTL_DAYS`, `REPORT_TTL_DAYS`); `test/about_screen_test.dart` denetler.
- **Resimli masallar** (AÇIK, 8 Aralık 2026; model FLUX 3 Klein): anahtar sunucudadır
  (`../backend/functions/config.js` → `IMAGES_ENABLED`); uygulama güncellemesi gerekmez, ama kullanıcılarda
  resmi cevabın içinde alabilen sürüm (1.0.6'dan sonrası) olmalı; eski sürümler resimsiz masal alır. Resim hizmeti
  (fal.ai) ebeveyn bilgilendirmesinde, Hakkında ekranında, gizlilik politikasında ve kullanım koşullarında
  anlatılıyor. PDF indirmede sayfa resimleri de dosyaya girer. Açarken gözetilen noktalar:
  1. **fal.ai yaş şartı:** son kullanıcılar için 18 yaş şartı var. Karar (2 Aralık 2026): kullanıcı ebeveyn
     sayıldığı için yazılı onay istenmeyecek; kalan risk kabul edildi (`../docs/hukuki-inceleme-notlari.md`,
     "Resimli masallar"). fal.ai itiraz ederse başka sağlayıcı; sağlayıcı değişirse `backend/functions/images.js`,
     bütün metinler ve testler güncellenmeli.
  2. fal.ai kredisi küçük miktarlarla yüklenmeli (hesap kapanma riski), otomatik yükleme kapalı kalmalı.
  3. Deneme (8 Aralık, `backend/tools/resim`): dört model resmi veri olarak döndürdü, filtreye takılan olmadı.
     **Canlı sunucu üzerinden uygulamada henüz denenmedi.** Beklenen veri dönmezse sayfa resimsiz kalır ve hak
     iade edilir; sunucu günlüğünde "beklenen resim verisini döndürmedi" yazar.
  4. Maliyet izlenmeli: resim gelmeyince hak iade edilir ama yapay zekâ ücreti sende kalır.

  **Akış:** metin hemen gelir → karakter kartı (ekranda gösterilmez) → 4 sayfa birlikte istenir → masal 1 ve 2 belli
  olunca açılır (15 sn sonra "Resimleri beklemeden oku"). Kart, resimler bitene kadar telefonda durur, sonra silinir;
  kartsız sunucuda 1. sayfa referanstır. Sıra `lib/services/story_illustrator.dart`; resimler geldikçe taslağa ya da
  kütüphanedeki masala yazılır, yarıda kalanlar uygulama açılınca ve geri gelinince devam eder.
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
  Ebeveynin yazdığı seçimlerde iki isimli çocuğun tek adı, birleşik ekler, Türkçe büyük/küçük harf ve (3 harf ve
  üzeri adlarda) Türkçe karaktersiz yazım da yakalanır. Takma adlar ve yanlış yazımlar YAKALANAMAZ; kutudaki
  "Kişisel bilgi yazmayın" uyarısı bu yüzden kalmalı. Gizleme bilerek geniş, hikâyeye geri koyma sıkıdır ("Durum",
  "Mertçe" gibi kelimeler bozulmasın). Hazır seçenekler değiştirilmez.
  Ad nasıl yazılırsa yazılsın baş harfi büyük kaydedilir ve masala öyle girer (`NamePrivacy.properName`:
  "alperen" → "Alperen", "ilgaz" → "İlgaz"); eski profiller açılışta bir kez düzeltilir. Önceden kaydedilmiş
  masalların metni değiştirilmez.
- **Yetişkin kapısı YOK:** kullanıcı kararıyla (23 Kasım 2026) uygulamanın hiçbir yerinde çarpma sorusu
  yok (ebeveyn bilgilendirmesi, satın alma, dış bağlantılar). Satın almayı Google Play'in ekranı onaylatır;
  metinler ebeveynlere Play Store'da satın alma kimlik doğrulamasını açmayı önerir.
  `test/parental_notice_test.dart` kapının geri gelmediğini denetler.
- **Profil düzenleme:** Profiller ekranında uzun bas → Düzenle / Sil. Düzenle, kahraman formunu
  (`SplashScreen(editing: profil)`) dolu açar; kimlik, masallar, okuma sayısı ve başarımlar korunur.
- **Başarımlar:** 25 başarım (`GlobalState.allAchievements`), kuralları `services/achievement_service.dart`:
  masal kaydedilince sayı/çeşitlilik/zaman/macera, masal sonuna kadar okununca okuma başarımları.
- **Geri düğmesi:** ekranların sol üstünde `MagicIconButton.back` kullanılır (krem zemin, kahverengi
  çerçeve). Düz siyah ok kullanılmaz; `test/magic_dialog_test.dart` denetler.
- **Hata mesajları:** kullanıcıya ham hata metni (`$e`) gösterilmez; teknik ayrıntı `debugPrint` ile
  konsola yazılır. `test/magic_dialog_test.dart` denetler.
- **Hitap "siz":** uygulamayı ebeveyn kullandığı için bütün cümleler, mesajlar, başlıklar ve başarım
  açıklamaları "siz" ile yazılır ("Lütfen tekrar deneyin", "Temanızı Seçin!", "Masalınız hazır"). Sunucudan
  gelen mesajlar da öyle (`backend/functions`). Kısa düğme etiketleri Türkçe arayüz alışkanlığıyla yalın kalır
  ("Kaydet", "Vazgeç", "Tekrar dene", "Okudum, devam et"). Kullanıcı kararı, 3 Aralık 2026.
- **Sayı ekleri:** "3'ten 2 kaldı" gibi sayıya gelen ekler için `withAblative` (`lib/utils/turkish_number.dart`).
- **Okuma sayısı:** profildeki sayı ve okuma başarımları, kaç masalın değil, masalların toplam kaç kez sonuna
  kadar okunduğunu sayar ("Okuma sayısı").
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
- **Sesler (`assets/sounds/`):** `SoundHelper` (`lib/utils/sound_helper.dart`). Telefonda çalan
  başka bir sesi (ör. ninni) durdurmadan onunla birlikte çalar.
  - Buton sesleri yalnızca görseli tahta ya da gümüş olan butonlarda çalar (pencere butonları
    sessiz); düşük gecikmeli oynatıcıyla. Hangi butonun hangi sesi çaldığını `test/button_sound_test.dart`
    denetler. Yeni buton: `BouncingButton(sound: ButtonSound.wood)` ya da `SignButton`/`PlankButton`.
  - `clickwood.wav`: açık ve koyu ahşap tabelalar ve açık renk tahta butonlar; %50 seste.
    Kaynak: https://freesound.org/people/Christopherderp/sounds/342200/ ("Videogame Menu BUTTON
    CLICK", Christopherderp), lisans **CC0**: ticari kullanım serbest, isim yazmak gerekmez.
  - `clickmetal.wav`: gümüş tabela (ana menüde "Kütüphane"); %20 seste (tahta sesten ~8-10 dB güçlü).
    Kaynak: https://freesound.org/people/mobeyee/sounds/394500/ ("Metal Click", mobeyee; 0,283 sn,
    49 KB, dosyayla aynı). Lisans **CC BY 3.0**: ses sahibinin adı yazılmalı. Uygulamada "Hakkında ve
    gizlilik" → "Sesler" bölümünde yazıyor (`test/about_screen_test.dart` denetler); bu satır silinirse
    ses de çıkarılmalı.
  - `page_flip.mp3`: okuma ekranında sayfa çevirme sesi. Kaynağı ve lisansı kayıtlı değil.
