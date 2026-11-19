import 'package:flutter/material.dart';

import 'bouncing_button.dart';

/// Köşelerde duran küçük, yuvarlak simge butonu (ör. "Hakkında"). Krem zemin,
/// koyu kahverengi çerçeve ve uygulamanın gölgesiyle diğer kutularla aynı görünür.
class MagicIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  const MagicIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: BouncingButton(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF9EE), Color(0xFFFBE7BF)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border.all(color: const Color(0xFF5C3A16), width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x8C5C3A14), blurRadius: 8, offset: Offset(0, 5)),
            ],
          ),
          child: Icon(icon, color: const Color(0xFF5C3A16), size: size * 0.55),
        ),
      ),
    );
  }
}
