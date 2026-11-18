import 'package:flutter/material.dart';

/// Uygulamanın tam ekran sayfa geçişleri.
///
/// `PageRouteBuilder` varsayılan olarak `opaque: false` gelir. Bu yüzden eskiden
/// her yeni sayfa açıldığında alttaki sayfalar da çizilmeye, animasyon oynatmaya
/// ve zamanlayıcı çalıştırmaya devam ediyordu (masal sihirbazının 7 adımı
/// üst üste yığılıyordu). `opaque: true` ile geçiş bitince alttaki sayfaların
/// animasyonları (ticker) durur ve çizilmezler. Geçiş sırasında eski sayfa
/// yine görünür, yani görsel olarak hiçbir şey değişmez.
class AppRoutes {
  AppRoutes._();

  /// Sağdan kayarak gelen sayfa.
  static Route<T> slide<T>(
    Widget page, {
    Duration duration = const Duration(milliseconds: 600),
    Curve curve = Curves.easeInOutCubic,
  }) {
    return PageRouteBuilder<T>(
      opaque: true,
      transitionDuration: duration,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final tween = Tween(begin: const Offset(1.0, 0.0), end: Offset.zero).chain(CurveTween(curve: curve));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    );
  }

  /// Yumuşakça beliren sayfa.
  static Route<T> fade<T>(
    Widget page, {
    Duration duration = const Duration(milliseconds: 600),
  }) {
    return PageRouteBuilder<T>(
      opaque: true,
      transitionDuration: duration,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }
}
