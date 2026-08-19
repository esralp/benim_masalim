import 'package:flutter/material.dart';
import 'onboarding_screen.dart';
import 'theme_selection_screen.dart';

class LoadingAnimationScreen extends StatefulWidget {
  final String name;
  final int age;
  final String gender;

  const LoadingAnimationScreen({
    super.key,
    required this.name,
    required this.age,
    required this.gender,
  });

  @override
  State<LoadingAnimationScreen> createState() => _LoadingAnimationScreenState();
}

class _LoadingAnimationScreenState extends State<LoadingAnimationScreen> {
  @override
  void initState() {
    super.initState();
    // Otomatik geçişi kaldırdık, artık butona basılmasını bekliyor.
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ─── ARKA PLAN GRADİENT (Splash ile aynı) ───
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFFFF3E0), // Biraz daha sıcak krem (bembeyaz değil)
                    Color(0xFFFFCC80), // Tatlı turuncu
                  ],
                  stops: [0.0, 0.6],
                ),
              ),
            ),
          ),

          // ─── GİF OYNATICI VE BUTON ───
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/yeni_saydam.gif',
                    fit: BoxFit.contain,
                    width: 300,
                  ),
                  const SizedBox(height: 40),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).push(PageRouteBuilder(
                            pageBuilder: (context, a1, a2) => ThemeSelectionScreen(
                              name: widget.name,
                              age: widget.age,
                              gender: widget.gender,
                            ),
                            transitionsBuilder: (context, anim, a2, child) =>
                                FadeTransition(opacity: anim, child: child),
                            transitionDuration: const Duration(milliseconds: 500),
                          ));
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFE0B0),
                          foregroundColor: const Color(0xFF263238),
                          elevation: 12,
                          shadowColor: const Color(0xFFFFE0B0).withValues(alpha: 0.45),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22)),
                        ),
                        child: const Text(
                          'Maceramı Başlat',
                          style: TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // ─── GERİ BUTONU ───
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE0B0).withValues(alpha: 0.8),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF263238)),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
