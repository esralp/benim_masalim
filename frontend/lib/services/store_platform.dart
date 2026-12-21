import 'package:flutter/foundation.dart';

/// Uygulamanın satıldığı mağaza: Android'de Google Play, iPhone'da App Store. Ödeme ekranları ve
/// ebeveyn metinleri buna göre değişir. Testlerde `debugDefaultTargetPlatformOverride` ile seçilir.
class StorePlatform {
  StorePlatform._();

  /// iPhone/iPad (App Store) mı?
  static bool get isApple => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Mağazanın adı ("Google Play" / "App Store").
  static String get storeName => isApple ? 'App Store' : 'Google Play';

  /// Ödemeyi işleyen şirket ("Google" / "Apple").
  static String get company => isApple ? 'Apple' : 'Google';

  /// Ebeveynin, çocuğun kendi başına satın almasını engellemek için açabileceği ayar.
  static String get purchaseProtectionHint => isApple
      ? 'iPhone Ayarlar → Ekran Süresi → İçerik ve Gizlilik Kısıtlamaları → iTunes ve App Store Satın Alımları '
          'bölümünden uygulama içi satın almaları kapatabilir ya da her seferinde parola istenmesini açabilirsiniz'
      : 'Play Store → Ayarlar → Kimlik doğrulama bölümünden her satın almada parola ya da parmak izi '
          'istenmesini açabilirsiniz';
}
