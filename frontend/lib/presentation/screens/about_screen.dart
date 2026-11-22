import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/magic_icon_button.dart';
import '../widgets/magic_snack.dart';
import '../widgets/parental_gate.dart';

/// Gizlilik politikasının tam metninin adresi (HTTPS olmalı). Boşken (ya da https değilken)
/// ekranda hiçbir bağlantı gösterilmez. Play Console'daki gizlilik politikası alanıyla AYNI olmalı.
///
/// Sayfa Claude'da yayınlandı (Artifact). Play'in şartı gereği herkese açık olmalı: sayfanın
/// Share menüsünden herkese açık paylaşılmalı ve gizli pencerede giriş yapmadan açıldığı
/// doğrulanmalı. Kaynak metin: backend/hosting/gizlilik.html (yedek olarak Firebase Hosting'de de
/// yayınlanabilir).
const String kPrivacyPolicyUrl = 'https://claude.ai/artifact/TSLFLGZ1CG91gMbEvqhqyx';

/// Verilerin silinmesini istemek ve sorular için iletişim e-postası (gizlilik politikasıyla aynı).
const String kContactEmail = 'developer@albatixsoft.com';

const _ink = Color(0xFF4A2B0F);
const _inkSoft = Color(0xFF6D4C41);
const _gold = Color(0xFFD9B45C);

/// Dış bağlantıyı tarayıcıda açar. Testlerde değiştirilebilir.
Future<bool> _launchExternally(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// "Hakkında ve gizlilik": ebeveynler için ne olduğunu açık dille anlatır.
/// Yapay zekâ bildirimi, hangi verinin nereye gittiği, çocuk güvenliği, silme
/// yolları ve yazı tipi lisansları burada.
///
/// NOT: Buradaki gerçekler (neyin ne kadar saklandığı) backend'in gerçek davranışıyla aynı
/// olmalıdır (backend/functions/index.js: USAGE_TTL_DAYS, REPORT_TTL_DAYS). Değişirse
/// gizlilik politikası ve Play Veri güvenliği formu da güncellenmelidir.
class AboutScreen extends StatelessWidget {
  /// Normalde sabitler kullanılır; testlerde farklı değerler verilebilir.
  final String privacyPolicyUrl;
  final String contactEmail;
  final Future<bool> Function(Uri uri) openUrl;

  const AboutScreen({
    super.key,
    this.privacyPolicyUrl = kPrivacyPolicyUrl,
    this.contactEmail = kContactEmail,
    this.openUrl = _launchExternally,
  });

  /// Yalnızca geçerli bir HTTPS adresi bağlantı olarak sunulur.
  bool get _hasPrivacyPolicy {
    final uri = Uri.tryParse(privacyPolicyUrl);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  /// Çocuk uygulamadan çıkıp tarayıcıya gidemesin: önce yetişkin sorusu.
  Future<void> _openPrivacyPolicy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await ParentalGate.pass(context)) return;
    var opened = false;
    try {
      opened = await openUrl(Uri.parse(privacyPolicyUrl));
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      showMagicSnack(messenger, 'Bağlantı açılamadı. Adresi kopyalayıp tarayıcıya yapıştırabilirsin.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasContact = contactEmail.trim().isNotEmpty;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset('assets/images/arkaplan_iki_bulut.jpg', fit: BoxFit.cover),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 16, 0),
                  child: Row(
                    children: [
                      MagicIconButton.back(onTap: () => Navigator.of(context).maybePop()),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Hakkında ve gizlilik',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.berkshireSwash(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      const _Section(
                        icon: Icons.auto_awesome_rounded,
                        title: 'Masallar yapay zekâ ile yazılır',
                        body: 'Benim Masalım, masalları bir yapay zekâ ile yazar. Yapay zekâ bazen beklenmedik '
                            'ya da yanlış şeyler yazabilir. Çocuğunuzla birlikte okumanızı öneririz.',
                      ),
                      const _Section(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Verileriniz nerede?',
                        body: 'Çocuk profilleri (ad, yaş, cinsiyet), başarımlar ve kaydedilen masallar yalnızca bu '
                            'telefonda saklanır. Uygulamayı silerseniz hepsi silinir.\n\n'
                            'Çocuğun adı telefondan hiç çıkmaz. Bir masal yazılırken masalı yazan yapay zekâ hizmetine '
                            '(Anthropic) yalnızca çocuğun yaşı, cinsiyeti ve seçtiği masal öğeleri gönderilir; ad, '
                            'masala telefonda eklenir. Bu hizmet verileri Türkiye dışındaki sunucularda işler.\n\n'
                            'Sunucumuzda şunlar tutulur:\n'
                            '• Masal haklarını bu telefona bağlamak için: telefonun uygulamaya özel kimliğinden geri '
                            'döndürülemez biçimde türetilen bir hesap numarası, kalan ücretsiz ve satın alınmış masal '
                            'hakları ve hak hareketleri. Böylece uygulama silinip yeniden yüklense de haklar korunur. '
                            'Satın alınmış hakkı olmayan hesaplar 2 yıl kullanılmazsa otomatik silinir.\n'
                            '• Satın alırsanız: Google Play sipariş numarası, ürün ve tarih. Ödeme ve kart bilgilerinizi '
                            'Google işler; bize gelmez. 2 yıl sonra otomatik silinir.\n'
                            '• Kötüye kullanımı önlemek için günlük masal sayacı. Yaklaşık 8 gün sonra otomatik silinir. '
                            'Telefona verilen rastgele oturum numarasının hesap numarasıyla eşleşmesi ise 400 gün sonra '
                            'otomatik silinir.\n'
                            '• Bir masalı bildirirseniz: masalın metni ve başlığı (çocuğun adı çıkarılarak), yazdığınız '
                            'neden ve bu numara. '
                            '30 gün sonra otomatik silinir.\n\n'
                            'Teknik hata kayıtlarına masal metni ve başlığı yazılmaz. Ad ya da e-posta istenmez.',
                      ),
                      const _Section(
                        icon: Icons.auto_stories_outlined,
                        title: 'Masal hakları',
                        body: 'Uygulamayı ilk kez yükleyen her cihaza 3 ücretsiz masal hediye edilir; uygulamayı ilk '
                            'kullandığınız günden 1 ay sonra başlayarak her ay 1 ücretsiz masal daha kazanılır. Daha fazlası '
                            'için Google Play üzerinden masal hakkı satın alınabilir; satın almadan önce bir yetişkin sorusu '
                            'sorulur. Kalan haklar ana menüdeki masal hakkı rozetinde görünür.',
                      ),
                      const _Section(
                        icon: Icons.shield_outlined,
                        title: 'Çocuk güvenliği',
                        body: 'Masallar çocuğa uygun olacak şekilde yazdırılır ve uygunsuz seçimler reddedilir. '
                            'Yine de uygunsuz bir şey görürseniz masal ekranındaki bayrak simgesiyle bize '
                            'bildirebilirsiniz. Bildirilen masal incelenmek üzere bize iletilir.',
                      ),
                      _Section(
                        icon: Icons.delete_outline_rounded,
                        title: 'Silmek için',
                        body: 'Bir masalı silmek için Kütüphane\'de masalın üzerine uzun basın. Bir çocuk profilini '
                            've masallarını silmek için Profiller ekranında profilin üzerine uzun basın. '
                            'Uygulamada en az bir profil kalmak zorundadır; her şeyi silmek için uygulamayı '
                            'telefondan kaldırabilirsiniz.'
                            '${hasContact ? '\n\nSunucumuzdaki kayıtların (masal hakları, sayaçlar, bildirimler) '
                                'silinmesini istemek için bize yazın: $contactEmail' : ''}',
                        selectable: hasContact,
                      ),
                      if (_hasPrivacyPolicy)
                        _Section(
                          icon: Icons.link_rounded,
                          title: 'Gizlilik politikası',
                          body: 'Tam metin için aşağıdaki düğmeye dokunun. Tarayıcıda açılır; önce bir yetişkin '
                              'sorusu sorulur.\n$privacyPolicyUrl',
                          selectable: true,
                          footer: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _ink,
                              side: const BorderSide(color: _gold, width: 2),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Gizlilik politikasını aç'),
                            onPressed: () => _openPrivacyPolicy(context),
                          ),
                        ),
                      if (hasContact)
                        _Section(
                          icon: Icons.mail_outline_rounded,
                          title: 'İletişim',
                          body: contactEmail,
                          selectable: true,
                        ),
                      const SizedBox(height: 4),
                      Center(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _ink,
                            side: const BorderSide(color: _gold, width: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          ),
                          icon: const Icon(Icons.description_outlined),
                          label: const Text('Açık kaynak ve yazı tipi lisansları'),
                          onPressed: () => showLicensePage(context: context, applicationName: 'Benim Masalım'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool selectable;

  /// Metnin altında görünen isteğe bağlı parça (ör. bir düğme).
  final Widget? footer;

  const _Section({
    required this.icon,
    required this.title,
    required this.body,
    this.selectable = false,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final bodyStyle = GoogleFonts.fredoka(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.4,
      color: _inkSoft,
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EE),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD1B6), width: 2),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFFB8860B), size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.berkshireSwash(fontSize: 18, fontWeight: FontWeight.w700, color: _ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          selectable ? SelectableText(body, style: bodyStyle) : Text(body, style: bodyStyle),
          if (footer != null) ...[
            const SizedBox(height: 12),
            Center(child: footer),
          ],
        ],
      ),
    );
  }
}
