import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../screens/global_state.dart'; // To get the Achievement model

/// Başarım bildirimini ekranın üstünde gösterir. Bildirim kapandığında
/// (kendiliğinden ya da ekran kapanınca) tamamlanan bir [Future] döner; böylece
/// birden çok başarım sırayla, üst üste binmeden gösterilebilir.
Future<void> showAchievementOverlay(BuildContext context, Achievement achievement) {
  final overlay = Overlay.of(context);
  final done = Completer<void>();
  late OverlayEntry entry;
  var removed = false;

  entry = OverlayEntry(
    builder: (context) {
      return _AchievementBanner(
        achievement: achievement,
        // Bant süresi dolunca girişi kaldırır. Flutter bir girişin yalnızca
        // BİR KEZ kaldırılmasına izin verir; `OverlayEntry.mounted` kaldırıldıktan
        // sonra da (widget gerçekten sökülene kadar) true kalır, bu yüzden
        // kendi bayrağımızı kullanıyoruz.
        onDismiss: () {
          if (removed) return;
          removed = true;
          entry.remove();
        },
        // Bant ağaçtan söküldüğünde (kendiliğinden ya da ekran/overlay kapanınca)
        // sıradaki başarımın gösterilebilmesi için bekleyen Future'ı tamamla.
        onDisposed: () {
          if (!done.isCompleted) done.complete();
        },
      );
    },
  );

  overlay.insert(entry);
  return done.future;
}

class _AchievementBanner extends StatefulWidget {
  final Achievement achievement;
  final VoidCallback onDismiss;
  final VoidCallback onDisposed;

  const _AchievementBanner({
    required this.achievement,
    required this.onDismiss,
    required this.onDisposed,
  });

  @override
  State<_AchievementBanner> createState() => _AchievementBannerState();
}

class _AchievementBannerState extends State<_AchievementBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // Ekrana üstten girme animasyonu
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0.0, -1.5), // Yukarıdan başla
      end: const Offset(0.0, 0.0), // Normal konum
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    ));

    // Animasyonu başlat
    _controller.forward();

    // 3.5 saniye sonra geri çık ve sil
    _dismissTimer = Timer(const Duration(seconds: 3, milliseconds: 500), _dismiss);
  }

  Future<void> _dismiss() async {
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    widget.onDisposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _offsetAnimation,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0), // Açık krem
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD9B45C), width: 3), // Kalın altın sarısı çerçeve
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                // Dinamik renkli daire içindeki ikon
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: widget.achievement.color, // Her başarıma özel renk
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.achievement.icon, // Her başarıma özel ikon
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                // Metinler
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.achievement.title,
                        style: GoogleFonts.berkshireSwash(
                          fontSize: 22,
                          color: const Color(0xFF4A3728), // Koyu kahve
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.achievement.description,
                        style: GoogleFonts.berkshireSwash(
                          fontSize: 16, // Screenshotta alt metin oldukça okunaklı
                          color: const Color(0xFF97785A), // Açık kahve
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
