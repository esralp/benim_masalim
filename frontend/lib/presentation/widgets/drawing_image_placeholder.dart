import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'bouncing_button.dart';

const _gold = Color(0xFFD9B45C);
const _brown = Color(0xFF5C3A16);

/// Henüz gelmemiş resmin yeri: resimle AYNI boyutta bir çerçeve (resim gelince sayfa zıplamaz).
///
/// Çizilirken fırça sallanır; bağlantı yoksa ([onRetry] verilince) "Tekrar dene" düğmesi çıkar.
class DrawingImagePlaceholder extends StatefulWidget {
  final double side;
  final VoidCallback? onRetry;

  const DrawingImagePlaceholder({super.key, required this.side, this.onRetry});

  @override
  State<DrawingImagePlaceholder> createState() => _DrawingImagePlaceholderState();
}

class _DrawingImagePlaceholderState extends State<DrawingImagePlaceholder> with SingleTickerProviderStateMixin {
  late final AnimationController _brush =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  bool get _paused => widget.onRetry != null;

  @override
  void initState() {
    super.initState();
    if (!_paused) _brush.repeat();
  }

  @override
  void didUpdateWidget(DrawingImagePlaceholder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_paused) {
      _brush.stop();
    } else if (!_brush.isAnimating) {
      _brush.repeat();
    }
  }

  @override
  void dispose() {
    _brush.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700, color: _brown);
    return Container(
      width: widget.side,
      height: widget.side,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFBF2), Color(0xFFFFEFD2)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _gold, width: 4),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 6))],
      ),
      // Büyük yazı ayarında ya da küçük ekranda içerik çerçeveden taşmasın.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sürekli oynayan animasyon yalnızca kendini yeniden çizer.
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _brush,
                builder: (context, child) {
                  final wave = math.sin(_brush.value * 2 * math.pi);
                  return Transform.translate(
                    offset: Offset(14 * wave, 0),
                    child: Transform.rotate(angle: 0.35 * wave, child: child),
                  );
                },
                child: Icon(_paused ? Icons.cloud_off_rounded : Icons.brush_rounded, size: 52, color: _brown),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _paused ? 'Resim için bağlantı\nbekleniyor' : 'Resmin çiziliyor…',
              textAlign: TextAlign.center,
              style: text,
            ),
            if (_paused) ...[
              const SizedBox(height: 10),
              BouncingButton(
                semanticLabel: 'Resmi tekrar dene',
                onTap: widget.onRetry!,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF3DF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _brown, width: 2),
                  ),
                  child: Text('Tekrar dene', style: text),
                ),
              ),
            ] else ...[
              const SizedBox(height: 6),
              const Icon(Icons.auto_awesome, size: 18, color: _gold),
            ],
          ],
        ),
      ),
    );
  }
}
