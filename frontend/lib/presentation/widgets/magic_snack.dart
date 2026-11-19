import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Uygulamanın tasarımına uygun kısa bildirim şeridi: koyu ahşap zemin, altın
/// çerçeve, krem yazı. Varsayılan siyah/gri `SnackBar` yerine bunu kullanın.
///
/// [bottomMargin]: şeridin ekranın altından uzaklığı. Altta oklar/butonlar varsa
/// onları örtmemesi için büyütülür.
///
/// `await` sonrasında kullanılacaksa `ScaffoldMessenger.of(context)` değeri
/// `await`ten ÖNCE alınıp buraya verilmelidir.
void showMagicSnack(ScaffoldMessengerState messenger, String text, {double bottomMargin = 24}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.berkshireSwash(
            fontSize: 16,
            height: 1.3,
            color: const Color(0xFFFFF0D0),
          ),
        ),
        backgroundColor: const Color(0xFF5C3A16), // Koyu ahşap rengi
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFD9B45C), width: 2), // Altın sarısı çerçeve
        ),
        margin: EdgeInsets.fromLTRB(24, 0, 24, bottomMargin),
        elevation: 8,
      ),
    );
}
