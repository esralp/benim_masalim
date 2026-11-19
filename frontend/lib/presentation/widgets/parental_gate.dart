import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'magic_dialog.dart';

/// "Yetişkin kapısı": küçük bir çocuğun kendi başına geçemeyeceği bir soru.
///
/// Çocuklara yönelik uygulamalarda ebeveyn onayı gerektiren işlemlerin (verinin yapay zekâ
/// hizmetine gönderilmesini kabul etmek, uygulamadan çıkıp tarayıcıda bağlantı açmak gibi)
/// çocuk tarafından yanlışlıkla ya da bilerek yapılmaması gerekir (Google Play Aileler
/// politikası). Soru, iki basamaklı bir sayının tek basamaklı bir sayıyla çarpımıdır; cevap
/// kutuya yazılır (seçenek verilmez, tahmin etmek zordur). Yanlış cevapta yeni bir soru gelir.
class ParentalGate {
  ParentalGate._();

  /// Yeni bir çarpma sorusu: a (13-29) × b (6-9). Sonuç 78-261 arasıdır.
  @visibleForTesting
  static ({int a, int b}) newQuestion(Random random) => (a: 13 + random.nextInt(17), b: 6 + random.nextInt(4));

  /// Soruyu gösterir. Doğru cevap verilirse true, vazgeçilirse false döner.
  /// [random] yalnızca testlerde (belirli bir soru için) verilir.
  static Future<bool> pass(BuildContext context, {Random? random}) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ParentalGateDialog(random: random ?? Random()),
    );
    return ok == true;
  }
}

class _ParentalGateDialog extends StatefulWidget {
  final Random random;

  const _ParentalGateDialog({required this.random});

  @override
  State<_ParentalGateDialog> createState() => _ParentalGateDialogState();
}

class _ParentalGateDialogState extends State<_ParentalGateDialog> {
  // Metin kutusunun kumandasını pencere kendisi yönetir: kapanış animasyonu bittikten sonra
  // dispose edilir (diğer pencerelerdeki aynı yaklaşım).
  final _controller = TextEditingController();
  late ({int a, int b}) _question;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _question = ParentalGate.newQuestion(widget.random);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final answer = int.tryParse(_controller.text.trim());
    if (answer == _question.a * _question.b) {
      Navigator.of(context).pop(true);
      return;
    }
    // Yanlış (ya da boş) cevap: ÖNCEKİNDEN FARKLI yeni bir soru, kutu temizlenir.
    final previous = _question;
    var next = ParentalGate.newQuestion(widget.random);
    while (next == previous) {
      next = ParentalGate.newQuestion(widget.random);
    }
    setState(() {
      _wrong = true;
      _question = next;
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MagicDialog(
      icon: Icons.lock_outline_rounded,
      title: 'Yetişkin Kapısı',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Bu bölüm yetişkinler içindir. Devam etmek için işlemin sonucunu yaz.',
            textAlign: TextAlign.center,
            style: GoogleFonts.fredoka(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
              color: const Color(0xFF6D4C41),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '${_question.a} × ${_question.b} = ?',
            style: GoogleFonts.berkshireSwash(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF4A2B0F),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            maxLength: 4,
            textAlign: TextAlign.center,
            onSubmitted: (_) => _submit(),
            style: GoogleFonts.fredoka(
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF4A2B0F),
            ),
            decoration: magicInputDecoration(hint: 'Sonuç').copyWith(counterText: ''),
          ),
          if (_wrong)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Yanlış cevap. Yeni bir soru deneyelim.',
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFB3261E),
                ),
              ),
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
