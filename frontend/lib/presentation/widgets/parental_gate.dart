import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/store_platform.dart';
import 'magic_dialog.dart';

const _ink = Color(0xFF4A2B0F);
const _inkSoft = Color(0xFF6D4C41);
const _error = Color(0xFFB3261E);

/// Ebeveyn kapısı: yetişkinin kolayca, küçük çocuğun ise çözemeyeceği bir soru.
///
/// App Store "Çocuklar" kategorisindeki uygulamalarda satın almadan ve uygulama dışına çıkan
/// bağlantılardan (gizlilik politikası, kullanım koşulları...) önce zorunludur (App Store İnceleme
/// Kuralları 1.3 ve 5.1.4). Yalnızca iPhone'da sorulur: Android'de yetişkin sorusu kullanıcının kararıyla
/// kaldırıldı (bkz. credits_paywall.dart), ödemeyi Google Play'in kendi ekranı onaylatır.
///
/// Soru her seferinde rastgele bir çarpmadır (ör. 14 × 7); cevabı ezberlenemez.
class ParentalGate {
  ParentalGate._();

  /// Testlerde platformdan bağımsız açıp kapatmak için.
  @visibleForTesting
  static bool? debugRequiredOverride;

  /// Testlerde soruyu sabitlemek için.
  @visibleForTesting
  static Random random = Random();

  /// Bu cihazda ebeveyn kapısı sorulur mu?
  static bool get required => debugRequiredOverride ?? StorePlatform.isApple;

  /// Kapı gerekmiyorsa hemen true. Gerekiyorsa soruyu sorar; doğru cevapta true, vazgeçilirse false.
  static Future<bool> check(BuildContext context) async {
    if (!required) return true;
    final passed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ParentalGateDialog(random: random),
    );
    return passed == true;
  }
}

/// Ebeveyn kapısı penceresi. Doğru cevapta true, "Vazgeç"te false ile kapanır. Yanlış cevapta yeni
/// bir soru gelir.
class ParentalGateDialog extends StatefulWidget {
  final Random random;

  const ParentalGateDialog({super.key, required this.random});

  @override
  State<ParentalGateDialog> createState() => _ParentalGateDialogState();
}

class _ParentalGateDialogState extends State<ParentalGateDialog> {
  final _controller = TextEditingController();
  late int _a;
  late int _b;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _newQuestion();
  }

  void _newQuestion() {
    // İki basamaklı × tek basamaklı: okul öncesi çocuk çözemez, yetişkin birkaç saniyede çözer.
    _a = 12 + widget.random.nextInt(8); // 12-19
    _b = 3 + widget.random.nextInt(7); // 3-9
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (int.tryParse(_controller.text.trim()) == _a * _b) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _wrong = true;
      _controller.clear();
      _newQuestion();
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = GoogleFonts.fredoka(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35, color: _inkSoft);
    return MagicDialog(
      icon: Icons.family_restroom_rounded,
      title: 'Ebeveyn onayı',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Bu bölüm yetişkinler içindir. Devam etmek için işlemin sonucunu yazın.',
            textAlign: TextAlign.center,
            style: text,
          ),
          // Uyarı sorunun üstünde: alttaki alan telefonda klavyenin arkasında kalıyor.
          if (_wrong) ...[
            const SizedBox(height: 10),
            Text(
              'Cevap yanlış. Yeni soruyu deneyin.',
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700, color: _error),
            ),
          ],
          const SizedBox(height: 14),
          Semantics(
            label: '$_a çarpı $_b kaçtır?',
            child: ExcludeSemantics(
              child: Text(
                '$_a × $_b = ?',
                style: GoogleFonts.fredoka(fontSize: 30, fontWeight: FontWeight.w700, color: _ink),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('parental-gate-answer'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            style: GoogleFonts.fredoka(fontSize: 22, fontWeight: FontWeight.w700, color: _ink),
            decoration: magicInputDecoration(hint: 'Cevap'),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        MagicDialogAction('Vazgeç', () => Navigator.of(context).pop(false)),
        MagicDialogAction('Devam', _submit, kind: MagicActionKind.primary),
      ],
    );
  }
}
