import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../screens/about_screen.dart';
import '../screens/global_state.dart';
import 'magic_dialog.dart';
import 'parental_gate.dart';
import 'routes.dart';

/// İlk masaldan önce ebeveyne gösterilen kısa bilgilendirme ve onay.
///
/// Çocuğun adı, yaşı ve cinsiyeti masal yazılırken bir yapay zekâ hizmetine
/// gönderildiği için, bunu ebeveynin bilmesi ve onaylaması gerekir. Onay bir kez
/// alınır ve cihazda saklanır. Onay düğmesi, çocuğun kendi başına geçemeyeceği bir
/// "yetişkin kapısı" sorusunun arkasındadır ([ParentalGate]).
///
/// NOT: Metin kısa bir bilgilendirmedir, hukuki bir metin değildir. Yayına
/// çıkmadan önce gizlilik politikasıyla birlikte gözden geçirilmelidir.
/// Metindeki gerçekler (sağlayıcı adı, saklama süreleri) backend'in gerçek davranışıyla
/// aynı olmalıdır: backend/functions/index.js (REPORT_TTL_DAYS) ve about_screen.dart.
/// Resim üretimi açılırsa (kImagesEnabled) resim sağlayıcısı (fal.ai) da buraya eklenmelidir.
class ParentalNotice {
  ParentalNotice._();

  /// Onay zaten verildiyse hemen true döner. Değilse pencereyi gösterir;
  /// ebeveyn yetişkin sorusunu geçip onaylarsa kaydeder ve true, vazgeçerse false döner.
  static Future<bool> ensureAccepted(BuildContext context) async {
    if (await GlobalState.hasAcceptedParentalNotice()) return true;
    if (!context.mounted) return false;

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => MagicDialog(
        icon: Icons.family_restroom_rounded,
        title: 'Ebeveynler için kısa bilgi',
        content: Text(
          'Benim Masalım, masalları yapay zekâ ile yazar.\n\n'
          '• Çocuğunuzun adı telefondan çıkmaz. Masal yazılırken masalı yazan yapay zekâ hizmetine '
          '(Anthropic) yalnızca yaşı, cinsiyeti ve seçtiği masal öğeleri gönderilir; ad, masala '
          'telefonda eklenir. Bu hizmet verileri Türkiye dışındaki sunucularda işler.\n'
          '• Çocuk profilleri ve kaydedilen masallar yalnızca bu telefonda saklanır.\n'
          '• İlk 3 masal ve her ay 1 masal ücretsizdir; daha fazlası Google Play üzerinden ücretlidir '
          '(satın almadan önce yetişkin sorusu sorulur). Haklar, telefonun kimliğinden geri döndürülemez '
          'biçimde türetilen bir numarayla bu cihaza bağlanır.\n'
          '• Uygunsuz bir içerik görürseniz masaldaki bayrak simgesiyle bildirebilirsiniz. '
          'Bildirdiğiniz masalın metni (çocuğun adı çıkarılarak) bize gönderilir ve 30 gün saklanır.\n\n'
          'Devam ederek çocuğunuzun uygulamayı bu şekilde kullanmasına izin verdiğinizi onaylarsınız. '
          'Onaylamadan önce size bir yetişkin sorusu soracağız.',
          style: GoogleFonts.fredoka(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.4,
            color: const Color(0xFF6D4C41),
          ),
        ),
        actions: [
          MagicDialogAction(
            'Anladım, devam et',
            () async {
              // Çocuk kendi başına onaylayamasın: önce yetişkin sorusu.
              final adult = await ParentalGate.pass(ctx);
              if (adult && ctx.mounted) Navigator.of(ctx).pop(true);
            },
            kind: MagicActionKind.primary,
          ),
          MagicDialogAction(
            'Daha fazla bilgi',
            // Pencerenin üstüne açılır; dönünce pencere hâlâ yerinde olur.
            () => Navigator.of(ctx).push(AppRoutes.slide(const AboutScreen())),
          ),
          MagicDialogAction(
            'Vazgeç',
            () => Navigator.of(ctx).pop(false),
            kind: MagicActionKind.link,
          ),
        ],
      ),
    );

    if (accepted != true) return false;
    await GlobalState.acceptParentalNotice();
    return true;
  }
}
