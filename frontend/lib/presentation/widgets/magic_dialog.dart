import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'bouncing_button.dart';

// Uygulamanın ortak renkleri (ahşap tabela, altın çerçeve, parşömen).
const Color _ink = Color(0xFF4A2B0F);
const Color _inkSoft = Color(0xFF6D4C41);
const Color _brown = Color(0xFF5C3A16);
const Color _gold = Color(0xFFD9B45C);
const Color _goldDark = Color(0xFFB8860B);

/// Butonun görünümünü belirler.
enum MagicActionKind {
  /// Ana eylem: ahşap tabela görünümlü.
  primary,

  /// İkincil eylem (vazgeç, geri dön): krem, kahverengi çerçeveli.
  secondary,

  /// Geri alınamayan eylem (sil, kaydetmeden çık): kırmızı.
  danger,

  /// Çerçevesiz, yalnızca yazı (önemsiz seçenekler için).
  link,
}

class MagicDialogAction {
  final String label;
  final VoidCallback onPressed;
  final MagicActionKind kind;

  const MagicDialogAction(
    this.label,
    this.onPressed, {
    this.kind = MagicActionKind.secondary,
  });
}

/// Uygulamanın tasarımına uygun popup: altın çerçeveli, parşömen renkli kart;
/// ahşap tabela görünümlü butonlar. `AlertDialog` yerine bunu kullanın; böylece
/// bütün uyarılar aynı görünür.
///
/// İki ya da daha az eylem yan yana, daha fazlası alt alta dizilir.
/// [message] yerine özel bir [content] (ör. metin kutusu) verilebilir.
class MagicDialog extends StatelessWidget {
  final String title;
  final String? message;
  final Widget? content;
  final IconData? icon;
  final Color? iconColor;
  final List<MagicDialogAction> actions;

  const MagicDialog({
    super.key,
    required this.title,
    this.message,
    this.content,
    this.icon,
    this.iconColor,
    required this.actions,
  }) : assert(message == null || content == null, 'message ya da content verin, ikisini birden değil');

  @override
  Widget build(BuildContext context) {
    final body = content ??
        (message == null
            ? null
            : Text(
                message!,
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: _inkSoft,
                ),
              ));

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: DecoratedBox(
          // Dış altın çerçeve
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE9C46A), _goldDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(32),
            boxShadow: const [
              BoxShadow(color: Color(0x8C5C3A14), blurRadius: 18, offset: Offset(0, 10)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: DecoratedBox(
              // İçerideki parşömen
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFFBF2), Color(0xFFFFEFD2)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: _brown.withValues(alpha: 0.35), width: 1.5),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (icon != null) ...[
                      Center(child: _Medallion(icon: icon!, color: iconColor ?? _brown)),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.berkshireSwash(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const _Ornament(),
                    if (body != null) ...[
                      const SizedBox(height: 12),
                      // Uzun metin ya da büyük yazı ayarında kart ekrandan taşmasın.
                      Flexible(child: SingleChildScrollView(child: body)),
                    ],
                    const SizedBox(height: 20),
                    _buildActions(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActions() {
    final buttons = [for (final a in actions) MagicButton(action: a)];
    if (buttons.length <= 2) {
      return Row(
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: buttons[i]),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < buttons.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          buttons[i],
        ],
      ],
    );
  }
}

/// Başlığın üstündeki yuvarlak simge madalyonu.
class _Medallion extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _Medallion({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF9EE), Color(0xFFFBE7BF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border.all(color: _gold, width: 3),
        boxShadow: const [
          BoxShadow(color: Color(0x445C3A14), blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Icon(icon, color: color, size: 34),
    );
  }
}

/// Başlığın altındaki ince altın süs çizgisi.
class _Ornament extends StatelessWidget {
  const _Ornament();

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 2, color: _gold.withValues(alpha: 0.6)));
    return Row(
      children: [
        const SizedBox(width: 36),
        line,
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.auto_awesome, color: _gold, size: 16),
        ),
        line,
        const SizedBox(width: 36),
      ],
    );
  }
}

/// Popup butonu; ekranlarda da (ör. Masal Haklarım) aynı görünüm için kullanılabilir.
class MagicButton extends StatelessWidget {
  final MagicDialogAction action;

  const MagicButton({super.key, required this.action});

  @override
  Widget build(BuildContext context) {
    final BoxDecoration? decoration;
    final TextStyle style;
    switch (action.kind) {
      case MagicActionKind.primary:
        decoration = BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFDDA05A), Color(0xFFA9692C)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _gold, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x665C3A14), blurRadius: 6, offset: Offset(0, 4))],
        );
        style = GoogleFonts.berkshireSwash(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFFFF4DC),
          shadows: const [Shadow(color: Color(0xCC3A2208), offset: Offset(0, 1.5), blurRadius: 3)],
        );
      case MagicActionKind.danger:
        decoration = BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFE57373), Color(0xFFC0392B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _gold, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x665C3A14), blurRadius: 6, offset: Offset(0, 4))],
        );
        style = GoogleFonts.berkshireSwash(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          shadows: const [Shadow(color: Color(0x99600000), offset: Offset(0, 1.5), blurRadius: 3)],
        );
      case MagicActionKind.secondary:
        decoration = BoxDecoration(
          color: const Color(0xFFFBF3DF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _brown, width: 2),
        );
        style = GoogleFonts.berkshireSwash(fontSize: 17, fontWeight: FontWeight.w700, color: _brown);
      case MagicActionKind.link:
        decoration = null;
        style = GoogleFonts.berkshireSwash(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: _inkSoft,
          decoration: TextDecoration.underline,
          decorationColor: _inkSoft.withValues(alpha: 0.5),
        );
    }

    return BouncingButton(
      onTap: action.onPressed,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        alignment: Alignment.center,
        decoration: decoration,
        // Uzun yazı (ör. "Anladım, devam et") butona sığmazsa kırpılmak yerine küçülür.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(action.label, maxLines: 1, softWrap: false, style: style),
        ),
      ),
    );
  }
}

/// Metin kutusu içeren popup'larda kullanılan, uygulamanın giriş kutusu görünümü.
InputDecoration magicInputDecoration({String? hint}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: GoogleFonts.fredoka(color: Colors.grey.shade500, fontWeight: FontWeight.w500),
    filled: true,
    fillColor: const Color(0xFFFBF3DF),
    counterStyle: GoogleFonts.fredoka(color: _inkSoft),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: const BorderSide(color: _brown, width: 2),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: const BorderSide(color: _brown, width: 2),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: const BorderSide(color: _goldDark, width: 2.5),
    ),
  );
}
