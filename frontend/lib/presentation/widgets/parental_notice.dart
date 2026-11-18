import 'package:flutter/material.dart';

import '../screens/about_screen.dart';
import '../screens/global_state.dart';
import 'routes.dart';

/// İlk masaldan önce ebeveyne gösterilen kısa bilgilendirme ve onay.
///
/// Çocuğun adı, yaşı ve cinsiyeti masal yazılırken bir yapay zekâ hizmetine
/// gönderildiği için, bunu ebeveynin bilmesi ve onaylaması gerekir. Onay bir kez
/// alınır ve cihazda saklanır.
///
/// NOT: Metin kısa bir bilgilendirmedir, hukuki bir metin değildir. Yayına
/// çıkmadan önce gizlilik politikasıyla birlikte gözden geçirilmelidir.
class ParentalNotice {
  ParentalNotice._();

  /// Onay zaten verildiyse hemen true döner. Değilse pencereyi gösterir;
  /// ebeveyn onaylarsa kaydeder ve true, vazgeçerse false döner.
  static Future<bool> ensureAccepted(BuildContext context) async {
    if (await GlobalState.hasAcceptedParentalNotice()) return true;
    if (!context.mounted) return false;

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Ebeveynler için kısa bilgi'),
        content: const SingleChildScrollView(
          child: Text(
            'Benim Masalım, masalları yapay zekâ ile yazar.\n\n'
            '• Masal yazılırken çocuğunuzun adı, yaşı, cinsiyeti ve seçtiği masal öğeleri bir yapay zekâ '
            'hizmetine gönderilir.\n'
            '• Çocuk profilleri ve kaydedilen masallar yalnızca bu telefonda saklanır.\n'
            '• Uygunsuz bir içerik görürseniz masaldaki bayrak simgesiyle bize bildirebilirsiniz.\n\n'
            'Devam ederek çocuğunuzun uygulamayı bu şekilde kullanmasına izin verdiğinizi onaylarsınız.',
          ),
        ),
        actionsOverflowAlignment: OverflowBarAlignment.end,
        actions: [
          TextButton(
            // Pencerenin üstüne açılır; dönünce pencere hâlâ yerinde olur.
            onPressed: () => Navigator.of(ctx).push(AppRoutes.slide(const AboutScreen())),
            child: const Text('Daha fazla bilgi'),
          ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Anladım, devam et')),
        ],
      ),
    );

    if (accepted != true) return false;
    await GlobalState.acceptParentalNotice();
    return true;
  }
}
