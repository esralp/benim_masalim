import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'dart:ui'; // ImageFilter için eklendi

class ParchmentBanner extends StatelessWidget {
  final String title;
  final String subtitle;

  const ParchmentBanner({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Transform.translate(
      offset: const Offset(0, -10), // Sayılara (progress indicator) yaklaştırmak için hafif yukarı çekiyoruz
      child: Stack(
        alignment: Alignment.center,
        children: [
          // ─── GÖLGE KATMANI (Parşömenin şekline tam uyan gölge) ───
          Transform.translate(
            offset: const Offset(4, 6), // Gölgeyi hafif sağa ve aşağı kaydırıyoruz
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 6.0, sigmaY: 6.0), // Gölgeyi yumuşatıyoruz
              child: Image.asset(
                'assets/images/arkaplan_tema.webp',
                width: w * 0.75,
                fit: BoxFit.contain,
                color: Colors.black.withValues(alpha: 0.4), // Yarı saydam siyah renk
              ),
            ),
          ),
          // ─── GERÇEK PARŞÖMEN RESMİ ───
          Image.asset(
            'assets/images/arkaplan_tema.webp',
            width: w * 0.75,
            fit: BoxFit.contain,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Başlık iki rulonun arasındaki kâğıtta kalır (kâğıt, görsel genişliğinin ortadaki
              // ~%74'ü; biraz pay bırakıldı). Uzun başlık ("Hava Durumunu Seç!") rulolara taşmak
              // yerine küçülür; kısa başlıklar eskisi gibi 22 punto.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: w * 0.75 * 0.70),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    maxLines: 1,
                    softWrap: false,
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF4A2B0F), // Koyu kahverengi mürekkep
                      shadows: [
                        const Shadow(
                          color: Colors.black26, // Hafif siyah gölge
                          blurRadius: 3.0,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.berkshireSwash(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF6B421A), // Hafif soluk kahverengi
              ),
            ),
          ],
        ),
      ],
    ));
  }
}
