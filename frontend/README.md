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
- **Gizlilik politikası adresi:** `lib/presentation/screens/about_screen.dart` içindeki
  `kPrivacyPolicyUrl`. Boşken ekranda hiçbir adres gösterilmez.
- **Ebeveyn bilgilendirme metni:** `lib/presentation/widgets/parental_notice.dart` ve
  `about_screen.dart`'taki metinler kısa bir bilgilendirmedir, hukuki metin DEĞİLDİR. Gizlilik
  politikasıyla birlikte (KVKK / Google Play Aileler politikası vb. açısından) gözden geçirilmeli.
  Metin önemli ölçüde değişirse `GlobalState._parentalNoticeKey` sürümünü artır: ebeveynlerden
  yeniden onay istenir.
- **Resimli masallar:** fal.ai kredisi yüklenince `lib/services/flutter_story_service.dart`
  içindeki `kImagesEnabled` değerini `true` yap.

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
  hatalarda "Tekrar Dene", seçim sorunlarında "Seçimlere dön", günlük hak bitince "Tamam".
- **Testlerde fontlar:** düzen ölçen testlerde `GoogleFonts.pendingFonts()` beklenmeli; aksi halde
  Flutter her harfi çok geniş çizen test fontunu kullanır ve sahte taşma görülür.
