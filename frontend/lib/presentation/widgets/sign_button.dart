import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'bouncing_button.dart';

/// Uygulamanın ahşap/gümüş/koyu "tabela" butonu (ana menüdeki üç büyük buton).
///
/// Görselin kendi siluetini izleyen yumuşak bir gölgesi ve tabelaya sığacak şekilde küçülen
/// bir yazısı vardır. ("Masalın Sonu" ekranı artık daha küçük tahta butonu kullanır: PlankButton.)
class SignButton extends StatelessWidget {
  /// 'assets/images/buton_ahsap_yeni.webp', 'buton_gumus_yeni.webp' ya da 'buton_koyu_yeni.webp'.
  final String asset;
  final String label;
  final Color textColor;
  final Color shadowColor;
  final VoidCallback onTap;

  /// Yazının soldan başladığı yer (tabela genişliğinin oranı): soldaki simgenin bittiği yer.
  final double textLeftFraction;

  const SignButton({
    super.key,
    required this.asset,
    required this.label,
    required this.textColor,
    required this.shadowColor,
    required this.onTap,
    this.textLeftFraction = 0.32,
  });

  /// Üç tabela görselinin de en/boy oranı.
  static const double aspectRatio = 3.066;

  /// Açık ve koyu ahşap tabelalar basınca tahta, gümüş tabela metal tıklama sesi çıkarır.
  static ButtonSound soundFor(String asset) =>
      asset.endsWith('buton_gumus_yeni.webp') ? ButtonSound.metal : ButtonSound.wood;

  @override
  Widget build(BuildContext context) {
    return BouncingButton(
      onTap: onTap,
      sound: soundFor(asset),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: RepaintBoundary(
          child: Stack(
            clipBehavior: Clip.none, // ÖNEMLİ: bulanıklık dışarı taşabilsin
            alignment: Alignment.center,
            children: [
              // GÖLGE — görselin siluetini alır, dikdörtgen değildir
              Transform.translate(
                offset: const Offset(0, 9),
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                  child: Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    color: const Color(0x8C5C3A14), // sıcak kahve, %55 opak
                    colorBlendMode: BlendMode.srcIn, // şekli alıp tek renge boyar
                  ),
                ),
              ),

              // BUTON
              Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),

              // YAZI
              LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth;
                  return Stack(
                    children: [
                      Positioned(
                        left: w * textLeftFraction, // ikonun bittiği yer
                        right: w * 0.06, // sağ kenar payı
                        top: 0,
                        bottom: 0,
                        child: Center(
                          // Yazı tabelaya sığmazsa (dar ekran ya da büyük yazı ayarı)
                          // kırpılmak yerine küçülür.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.berkshireSwash(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                                shadows: [Shadow(color: shadowColor, offset: const Offset(0, 1.5), blurRadius: 3)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
