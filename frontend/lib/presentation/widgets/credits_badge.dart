import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/credits_service.dart';
import 'bouncing_button.dart';

const _brown = Color(0xFF5C3A16);
const _gold = Color(0xFFB8860B);

/// Ana menünün köşesindeki masal hakkı rozeti ("3 masal hakkı"). Dokununca Masal Haklarım açılır.
///
/// Açılışta telefonda kayıtlı son değeri hemen gösterir, sunucunun cevabıyla güncellenir. Hiç değer
/// yokken (ilk kurulum) sunucuya sorulurken yerinde küçük bir yükleniyor simgesi durur; haklar
/// öğrenilemezse (internet yok vb.) rozet görünmez.
class CreditsBadge extends StatelessWidget {
  final VoidCallback onTap;

  const CreditsBadge({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final service = CreditsService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([service.state, service.loading]),
      builder: (context, _) {
        final credits = service.state.value;
        if (credits == null) {
          if (!service.loading.value) return const SizedBox.shrink();
          return _pill(
            semantics: 'Masal haklarım yükleniyor',
            children: const [
              Icon(Icons.auto_awesome_rounded, color: _gold, size: 22),
              SizedBox(width: 8),
              SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: _gold)),
              SizedBox(width: 2),
            ],
          );
        }
        final label = credits.total > 0 ? '${credits.total} masal hakkı' : 'Masal hakkı al';
        return _pill(
          semantics: 'Masal haklarım: $label',
          children: [
            Icon(credits.total > 0 ? Icons.auto_awesome_rounded : Icons.add_circle_outline_rounded, color: _gold, size: 22),
            const SizedBox(width: 6),
            Text(label, style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700, color: _brown)),
          ],
        );
      },
    );
  }

  Widget _pill({required String semantics, required List<Widget> children}) {
    return Semantics(
      button: true,
      label: semantics,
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
              border: Border.all(color: _brown, width: 2),
              boxShadow: const [BoxShadow(color: Color(0x8C5C3A14), blurRadius: 8, offset: Offset(0, 5))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}
