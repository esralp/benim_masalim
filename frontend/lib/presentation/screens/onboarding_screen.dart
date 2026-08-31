import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kullanıcının bilgilerini onaylayan / "hoş geldin" ekranı.
/// İleride masal seçimi vs. buraya eklenecek.
class OnboardingScreen extends StatelessWidget {
  final String name;
  final int age;
  final String gender; // 'kiz' | 'erkek'

  const OnboardingScreen({
    super.key,
    required this.name,
    required this.age,
    required this.gender,
  });

  @override
  Widget build(BuildContext context) {
    final emoji = gender == 'kiz' ? '👸' : '🤴';
    final color = gender == 'kiz'
        ? const Color(0xFFFF80AB)
        : const Color(0xFF82B1FF);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF7C4DFF).withValues(alpha: 0.15),
              const Color(0xFFFFF8F0),
              color.withValues(alpha: 0.2),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    emoji,
                    style: const TextStyle(fontSize: 80),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Merhaba, $name! 🌟',
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 32,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF6A1B9A),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Muhteşem maceralar seni bekliyor!\nHadi masalını birlikte yazalım ✨',
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 18,
                      color: const Color(0xFF9575CD),
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
                  // Placeholder - ileride masal listesi gelecek
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C4DFF).withValues(alpha: 0.12),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Text('🎪', style: TextStyle(fontSize: 48)),
                        const SizedBox(height: 12),
                        Text(
                          'Yakında burada\nkişiselleştirilmiş masalların\nolacak!',
                          style: GoogleFonts.berkshireSwash(
                            fontSize: 16,
                            color: const Color(0xFF9575CD),
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
