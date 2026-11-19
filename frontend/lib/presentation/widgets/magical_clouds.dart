import 'package:flutter/material.dart';

/// Ekranın altındaki sihirli bulutlar. Menü ve "masal hazırlanıyor" ekranları
/// aynı çizimi kullanıyor (eskiden iki dosyada birebir kopyaydı).
class MagicalCloudsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24.0);

    // Renkli auralar
    paint.color = const Color(0xFFFFCDD2).withValues(alpha: 0.6); // Uçuk pembe
    canvas.drawCircle(Offset(size.width * 0.15, size.height), 100, paint);

    paint.color = const Color(0xFFB3E5FC).withValues(alpha: 0.6); // Uçuk mavi
    canvas.drawCircle(Offset(size.width * 0.85, size.height), 120, paint);

    paint.color = const Color(0xFFFFF9C4).withValues(alpha: 0.6); // Uçuk sarı
    canvas.drawCircle(Offset(size.width * 0.5, size.height + 20), 140, paint);

    // Beyaz, puf puf bulut merkezleri
    paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
    paint.color = Colors.white.withValues(alpha: 0.9);
    canvas.drawCircle(Offset(size.width * 0.15, size.height + 20), 70, paint);
    canvas.drawCircle(Offset(size.width * 0.4, size.height + 40), 90, paint);
    canvas.drawCircle(Offset(size.width * 0.6, size.height + 30), 80, paint);
    canvas.drawCircle(Offset(size.width * 0.85, size.height + 30), 90, paint);
  }

  /// Bulutlar yalnızca süs: dokunmayı ASLA yakalamamalı. (CustomPaint varsayılan olarak
  /// kendi alanındaki dokunmaları yakalar; bulutlar Stack'te butonların üstünde
  /// durduğu için alttaki butonun alt kısmına basınca dokunma butona ulaşmıyordu.)
  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
