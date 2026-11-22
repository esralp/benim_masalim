import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/credits_service.dart';
import 'bouncing_button.dart';

/// Ana menünün köşesindeki masal hakkı rozeti ("3 masal hakkı"). Dokununca Masal Haklarım açılır.
/// Haklar henüz bilinmiyorsa (internet yok vb.) görünmez.
class CreditsBadge extends StatelessWidget {
  final VoidCallback onTap;

  const CreditsBadge({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CreditsState?>(
      valueListenable: CreditsService.instance.state,
      builder: (context, credits, _) {
        if (credits == null) return const SizedBox.shrink();
        final label = credits.total > 0 ? '${credits.total} masal hakkı' : 'Masal hakkı al';
        return Semantics(
          button: true,
          label: 'Masal haklarım: $label',
          child: Tooltip(
            message: 'Masal haklarım',
            child: BouncingButton(
              onTap: onTap,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFF9EE), Color(0xFFFBE7BF)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  border: Border.all(color: const Color(0xFF5C3A16), width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x8C5C3A14), blurRadius: 8, offset: Offset(0, 5))],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      credits.total > 0 ? Icons.auto_awesome_rounded : Icons.add_circle_outline_rounded,
                      color: const Color(0xFFB8860B),
                      size: 22,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700, color: const Color(0xFF5C3A16)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
