import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'bouncing_button.dart';

/// Açık renk tahta buton (buton_kendi_tema.webp: "Kendi seçeneğini oluştur" ve "Kahraman Ekle"
/// butonlarındaki tahta).
///
/// Görselin etrafında geniş saydam boşluk var ve tahta görselin ortasında değil. Bu widget
/// yalnızca tahtanın kendisini kutusuna sığdırır: genişlik, yükseklik, dokunma alanı ve butonlar
/// arasındaki boşluk doğrudan tahtaya göre ölçülür; yazı da tahtanın tam ortasına gelir.
class PlankButton extends StatelessWidget {
  static const String asset = 'assets/images/buton_kendi_tema.webp';

  /// Görselde (801x312) tahtanın kapladığı alan: x 141–632, y 116–223 (görselin oranı olarak).
  static const Rect _plank = Rect.fromLTRB(141 / 801, 116 / 312, 633 / 801, 224 / 312);

  /// Tahtanın en/boy oranı (≈ 4,56).
  static const double aspectRatio = (633 - 141) / (224 - 116);

  final String label;
  final VoidCallback onTap;

  const PlankButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BouncingButton(
      onTap: onTap,
      sound: ButtonSound.wood,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: RepaintBoundary(
          child: LayoutBuilder(
            builder: (context, c) {
              // Görselin tamamı, tahta kutuyu tam dolduracak şekilde büyütülüp kaydırılır
              // (saydam kenarlar kutunun dışında kalır, görünmez).
              final fullW = c.maxWidth / _plank.width;
              final fullH = c.maxHeight / _plank.height;
              Widget whole(Widget image) => Positioned(
                    left: -_plank.left * fullW,
                    top: -_plank.top * fullH,
                    width: fullW,
                    height: fullH,
                    child: image,
                  );
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // GÖLGE: tahtanın siluetini alır (ana menüdeki tabelalarla aynı sıcak kahve).
                  whole(Transform.translate(
                    offset: const Offset(0, 6),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                      child: Image.asset(
                        asset,
                        fit: BoxFit.fill,
                        color: const Color(0x8C5C3A14),
                        colorBlendMode: BlendMode.srcIn,
                      ),
                    ),
                  )),
                  whole(Image.asset(asset, fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                  // YAZI: köşe süslerine değmez; sığmazsa (dar ekran, büyük yazı) kırpılmadan küçülür.
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: c.maxWidth * 0.13),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.berkshireSwash(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF4A2B0F),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
