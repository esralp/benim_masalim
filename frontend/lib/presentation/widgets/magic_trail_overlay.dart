import 'dart:math';
import 'package:flutter/material.dart';

class Particle {
  final Offset position;
  final DateTime birthTime;
  final Color color;
  final double size;

  Particle({
    required this.position,
    required this.birthTime,
    required this.color,
    required this.size,
  });
}

class MagicTrailOverlay extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const MagicTrailOverlay({super.key, required this.child, this.enabled = true});

  @override
  State<MagicTrailOverlay> createState() => _MagicTrailOverlayState();
}

class _MagicTrailOverlayState extends State<MagicTrailOverlay>
    with SingleTickerProviderStateMixin {
  final List<Particle> _particles = [];
  late AnimationController _controller;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    // Zamanlayıcı sürekli çalışmaz: sadece ekranda parçacık varken döner.
    // (Eskiden ekran açık kaldığı sürece boşta bile her karede uyanıyordu.)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(() {
        _updateParticles();
      });
  }

  @override
  void didUpdateWidget(covariant MagicTrailOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _stopIfIdle();
  }

  /// Sürükleme bitti ve ekranda parçacık kalmadıysa zamanlayıcıyı durdur.
  void _stopIfIdle() {
    if (_particles.isEmpty && !widget.enabled && _controller.isAnimating) {
      _controller.stop();
    }
  }

  void _updateParticles() {
    final now = DateTime.now();

    // Yarı ömrünü doldurmuş veya çok eskimiş parçacıkları temizle
    _particles.removeWhere((p) {
      final age = now.difference(p.birthTime).inMilliseconds;
      return age > 1200; // 1200ms yaşar (daha uzun ömürlü)
    });

    // Son parçacık da bittiyse bir kez daha çiz (ekran temizlensin), sonra dur.
    setState(() {});
    _stopIfIdle();
  }

  void _addParticle(Offset position) {
    if (!_controller.isAnimating) _controller.repeat();

    // Sürükleme noktasının etrafına rastgele saçılma efekti
    final randomOffset = Offset(
      (_random.nextDouble() - 0.5) * 40,
      (_random.nextDouble() - 0.5) * 40,
    );

    final colors = [
      Colors.yellowAccent,
      const Color(0xFFFFD54F), // Altın sarısı
      Colors.white,
      Colors.orangeAccent,     // Arayüze uygun sıcak turuncu
      const Color(0xFFFFB74D), // Tatlı bir kehribar/şeftali tonu
    ];

    _particles.add(
      Particle(
        position: position + randomOffset,
        birthTime: DateTime.now(),
        color: colors[_random.nextInt(colors.length)],
        size: _random.nextDouble() * 8 + 6, // 6 ile 14 arası (daha büyük ve belirgin)
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        if (widget.enabled) _addParticle(event.position);
      },
      onPointerMove: (event) {
        // Yıldız yoğunluğunu azaltmak için her harekette değil, rastgele (%35 ihtimalle) yıldız ekliyoruz.
        if (widget.enabled && _random.nextDouble() < 0.35) {
          _addParticle(event.position);
        }
      },
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _MagicTrailPainter(_particles),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MagicTrailPainter extends CustomPainter {
  final List<Particle> particles;

  _MagicTrailPainter(this.particles);

  @override
  void paint(Canvas canvas, Size size) {
    final now = DateTime.now();
    for (var particle in particles) {
      final age = now.difference(particle.birthTime).inMilliseconds;
      
      // İlk 800ms tam görünür (%100 opacity), sonra yavaşça solmaya başlar
      final double opacity = age < 800 ? 1.0 : (1.0 - ((age - 800) / 400)).clamp(0.0, 1.0);
      
      final paint = Paint()
        ..color = particle.color.withValues(alpha: opacity)
        ..style = PaintingStyle.fill;
        // Blur filtresi kaldırıldı, böylece "silik" görünmek yerine parlak yıldızlar gibi görünecek.

      // Parçacıklar zamanla yukarı doğru uçar
      final currentY = particle.position.dy - (age / 12);
      final currentSize = particle.size;

      // Yuvarlak yerine "sihirli parıltı/yıldız" şekli çizelim!
      final path = _createSparklePath(particle.position.dx, currentY, currentSize);
      canvas.drawPath(path, paint);
    }
  }

  // 4 köşeli sihirli bir yıldız (sparkle) çizen yardımcı fonksiyon
  Path _createSparklePath(double x, double y, double radius) {
    final path = Path();
    path.moveTo(x, y - radius); // Üst nokta
    path.quadraticBezierTo(x, y, x + radius, y); // Sağ nokta
    path.quadraticBezierTo(x, y, x, y + radius); // Alt nokta
    path.quadraticBezierTo(x, y, x - radius, y); // Sol nokta
    path.quadraticBezierTo(x, y, x, y - radius); // Tekrar Üst nokta
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _MagicTrailPainter oldDelegate) => true;
}
