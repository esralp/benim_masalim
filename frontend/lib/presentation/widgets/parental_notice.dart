import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/store_platform.dart';
import '../screens/about_screen.dart';
import '../screens/global_state.dart';
import 'magic_dialog.dart';
import 'routes.dart';

/// İlk masaldan önce ebeveyne gösterilen kısa bilgilendirme (KVKK m.10 aydınlatma; tam metin
/// gizlilik politikasında, "Daha fazla bilgi" ile açılır).
///
/// Bu bir AÇIK RIZA penceresi DEĞİLDİR: veriler sözleşmenin ifası ve meşru menfaat sebebiyle
/// işlenir (gizlilik politikası, bölüm 5). Kurul'un 2026/347 sayılı ilke kararına göre başka bir
/// hukuki sebep varken açık rıza istenmez; bu yüzden metin "onaylarsınız" demez, düğme
/// "Okudum, devam et"tir. Okunduğu bilgisi bir kez cihazda saklanır.
///
/// NOT: Metin kısa bir bilgilendirmedir, hukuki bir metin değildir. Yayına
/// çıkmadan önce gizlilik politikasıyla birlikte gözden geçirilmelidir.
/// Metindeki gerçekler (sağlayıcı adı, saklama süreleri) backend'in gerçek davranışıyla
/// aynı olmalıdır: backend/functions/index.js (REPORT_TTL_DAYS) ve about_screen.dart.
/// Resim sağlayıcısı (fal.ai) metinde koşullu anlatılır ("resimli hazırlanırken"): resim üretimi
/// (sunucuda IMAGES_ENABLED) kapalıyken de doğru kalır. Sağlayıcı değişirse burası da güncellenmelidir.
class ParentalNotice {
  ParentalNotice._();

  /// Onay zaten verildiyse hemen true döner. Değilse pencereyi gösterir;
  /// "Okudum, devam et" denirse kaydeder ve true, vazgeçilirse false döner.
  static Future<bool> ensureAccepted(BuildContext context) async {
    if (await GlobalState.hasAcceptedParentalNotice()) return true;
    if (!context.mounted) return false;

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => MagicDialog(
        icon: Icons.family_restroom_rounded,
        title: 'Ebeveyn bilgilendirmesi',
        content: Text(
          'Senin Masalın, masalları yapay zekâ ile yazar; resimli masallarda resimleri de yapay zekâ çizer. '
          'Yapay zekâ bazen beklenmedik şeyler üretebilir; masalları çocuğunuzla birlikte okumanızı öneririz.\n\n'
          '• Çocuğunuzun adı bize ve yapay zekâ hizmetine gönderilmez. Masal yazılırken masalı yazan yapay '
          'zekâ hizmetine (Anthropic) yalnızca yaşı, cinsiyeti ve seçtiği masal öğeleri gönderilir; ad, '
          'masala telefonda eklenir. Bu hizmet verileri Türkiye dışındaki sunucularda işler.\n'
          '• Masal resimli hazırlanırken resimleri çizen yapay zekâ hizmetine (fal.ai) kahramanın uydurulan '
          'görünüşünün ve sahnelerin tarifi gönderilir. Resimler telefona bizim sunucumuz üzerinden gelir. '
          'Bu hizmet de verileri Türkiye dışında işler.\n'
          '• Çocuk profilleri ve kaydedilen masallar telefonda saklanır, bize gönderilmez. '
          '${StorePlatform.isApple ? 'iPhone\'un iCloud Yedekleme\'si açıksa sizin iCloud hesabınızdaki yedeğe de eklenir; '
              'iPhone\'u bu yedekten geri yüklediğinizde geri gelir.' : 'Telefonun Google yedeklemesi açıksa sizin Google '
              'hesabınızdaki yedeğe de eklenir; uygulamayı yeniden yüklediğinizde geri gelir.'}\n'
          '• İlk 3 masal ve her ay 1 masal ücretsizdir; daha fazlası ${StorePlatform.storeName} üzerinden ücretlidir'
          '${StorePlatform.isApple ? ' ve her satın almadan önce bir ebeveyn sorusu sorulur' : ''}. '
          'Haklar, telefonun kimliğinden geri döndürülemez biçimde türetilen bir numarayla bu cihaza '
          'bağlanır.\n'
          '• Uygunsuz bir içerik görürseniz masaldaki bayrak simgesiyle bildirebilirsiniz. '
          'Bildirdiğiniz masalın metni (çocuğun adı çıkarılarak) ve varsa resimleri bize gönderilir ve '
          '30 gün saklanır.\n'
          '• Kendi yazdığınız seçeneklere soyad, adres, okul gibi kişisel bilgiler yazmayın.\n\n'
          'Veri sorumlusu Albatix Software\'dir. İşleme amaçları, hukuki sebepler ve haklarınız gizlilik '
          'politikasında, ücretli masallar ve iade kullanım koşullarında yazar ("Daha fazla bilgi").',
          style: GoogleFonts.fredoka(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.4,
            color: const Color(0xFF6D4C41),
          ),
        ),
        actions: [
          MagicDialogAction(
            'Okudum, devam et',
            () => Navigator.of(ctx).pop(true),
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
