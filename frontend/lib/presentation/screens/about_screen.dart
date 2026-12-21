import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/store_platform.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magic_snack.dart';
import '../widgets/parental_gate.dart';

/// Gizlilik politikasının tam metninin adresi (HTTPS olmalı). Boşken (ya da https değilken)
/// ekranda hiçbir bağlantı gösterilmez. Play Console'daki gizlilik politikası alanıyla AYNI olmalı.
///
/// Sayfa kendi Firebase projemizde (Firebase Hosting, "seninmasalin" sitesi) yayınlanır:
/// kaynak metin backend/hosting/gizlilik.html, yayınlamak için backend klasöründe
/// `firebase deploy --only hosting`.
const String kPrivacyPolicyUrl = 'https://seninmasalin.web.app/gizlilik';

/// Kullanım koşullarının adresi (Firebase Hosting; kaynak: backend/hosting/kullanim-kosullari.html).
/// Boşken bağlantı gösterilmez.
const String kTermsUrl = 'https://seninmasalin.web.app/kullanim-kosullari';

/// Verilerin silinmesini isteme adımlarını anlatan sayfa (Play Veri güvenliği formundaki "veri silme
/// URL'si" ile AYNI; kaynak: backend/hosting/veri-silme.html). Boşken bağlantı gösterilmez.
const String kDataDeletionUrl = 'https://seninmasalin.web.app/veri-silme';

/// Verilerin silinmesini istemek ve sorular için iletişim e-postası (gizlilik politikasıyla aynı).
const String kContactEmail = 'developer@albatixsoft.com';

/// Veri sorumlusu ve hizmet sağlayıcı (gizlilik politikası ve kullanım koşullarıyla aynı).
const String kProviderInfo = 'Albatix Software (Batuhan Özyildirim şahıs işletmesi)\n'
    'Orhan Gazi Mahallesi 1683. Sokak No:14A D:22, Esenyurt/İstanbul';

const _ink = Color(0xFF4A2B0F);
const _inkSoft = Color(0xFF6D4C41);
const _gold = Color(0xFFD9B45C);

/// Yasal metinler uygulamanın İÇİNDE, üstünde kapatma düğmesi olan bir tarayıcı penceresinde
/// açılır (Android'de Custom Tabs). Eskiden uygulamadan çıkıp Chrome'a geçiliyordu; kullanıcı
/// uygulamadan atılıyor, Chrome'un kendi açılış pencereleriyle karşılaşıyordu.
const LaunchMode kLinkLaunchMode = LaunchMode.inAppBrowserView;

/// Bağlantıyı açar. Testlerde değiştirilebilir.
Future<bool> _launchExternally(Uri uri) => launchUrl(uri, mode: kLinkLaunchMode);

/// Yalnızca geçerli bir HTTPS adresi bağlantı olarak sunulur.
bool isHttpsLink(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}

/// Bağlantıyı uygulama içi tarayıcıda açar; açılamazsa anlaşılır bir bildirim gösterir. iPhone'da (App Store
/// Çocuklar kategorisi) uygulama dışına çıkan her bağlantıdan önce ebeveyn onayı istenir ([ParentalGate]).
Future<void> openExternalLink(BuildContext context, String url, {Future<bool> Function(Uri uri)? openUrl}) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await ParentalGate.check(context)) return;
  var opened = false;
  try {
    opened = await (openUrl ?? _launchExternally)(Uri.parse(url));
  } catch (_) {
    opened = false;
  }
  if (!opened) {
    showMagicSnack(messenger, 'Bağlantı açılamadı. Adresi kopyalayıp tarayıcıya yapıştırabilirsiniz.');
  }
}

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
  final String termsUrl;
  final String dataDeletionUrl;
  final String contactEmail;
  final Future<bool> Function(Uri uri) openUrl;

  const AboutScreen({
    super.key,
    this.privacyPolicyUrl = kPrivacyPolicyUrl,
    this.termsUrl = kTermsUrl,
    this.dataDeletionUrl = kDataDeletionUrl,
    this.contactEmail = kContactEmail,
    this.openUrl = _launchExternally,
  });

  bool get _hasPrivacyPolicy => isHttpsLink(privacyPolicyUrl);
  bool get _hasTerms => isHttpsLink(termsUrl);

  // Platforma göre değişen cümleler. İçerik iki platformda da aynı gerçeği söyler; yalnızca yedekleme
  // hizmetinin ve cihaz kimliğinin adı farklıdır.
  static const _backupGoogle = 'Telefonunuzda Google yedeklemesi açıksa Android profilleri, başarımları ve masalları sizin '
      'Google hesabınızdaki telefon yedeğine de ekler; uygulamayı silip yeniden yüklediğinizde ya da '
      'yeni telefona geçtiğinizde geri gelirler. Bu yedeğe biz erişemeyiz. Yedek genellikle günde '
      'bir kez alınır; son yedekten sonra kaydedilenler geri gelmeyebilir.';
  static const _backupApple = 'iPhone\'unuzda iCloud Yedekleme açıksa iPhone profilleri, başarımları ve masalları sizin '
      'iCloud hesabınızdaki telefon yedeğine de ekler; iPhone\'u bu yedekten geri yüklediğinizde ya da yeni '
      'iPhone\'a geçtiğinizde geri gelirler (uygulamayı silip yeniden yüklemek onları geri getirmez). Bu yedeğe '
      'biz erişemeyiz. Yedek genellikle günde bir kez alınır; son yedekten sonra kaydedilenler geri gelmeyebilir.';
  static const _deviceIdGoogle = 'telefonun uygulamaya özel kimliğinden';
  static const _deviceIdApple = 'uygulamanın bu iPhone\'da oluşturup yalnızca bu cihazda sakladığı rastgele bir kimlikten';

  @override
  Widget build(BuildContext context) {
    final hasContact = contactEmail.trim().isNotEmpty;
    final apple = StorePlatform.isApple;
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
                        body: 'Senin Masalın, masalları bir yapay zekâ ile yazar; resimli masallarda resimleri de yapay '
                            'zekâ çizer. Yapay zekâ bazen beklenmedik ya da yanlış şeyler üretebilir. Çocuğunuzla birlikte '
                            'okumanızı öneririz.',
                      ),
                      // Uzun metin: özet her zaman görünür, ayrıntı "Devamını oku" ile açılır.
                      // Metnin kendisi değişmedi; yalnızca özet öne alındı.
                      _Section(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Verileriniz nerede?',
                        body: 'Çocuk profilleri (ad, yaş, cinsiyet), başarımlar ve kaydedilen masallar bu telefonda '
                            'saklanır; bize gönderilmez.\n\n'
                            'Çocuğun adı bize ve yapay zekâ hizmetine hiç gönderilmez. Bir masal yazılırken masalı yazan '
                            'yapay zekâ hizmetine '
                            '(Anthropic) yalnızca çocuğun yaşı, cinsiyeti ve seçtiği masal öğeleri gönderilir; ad, '
                            'masala telefonda eklenir. Bu hizmet verileri Türkiye dışındaki sunucularda işler.\n\n'
                            'Masal resimli hazırlanırken resimleri çizen yapay zekâ hizmetine (fal.ai) kahramanın uydurulan '
                            'görünüşünün ve sahnelerin tarifi gönderilir; resimler telefona bizim sunucumuz üzerinden '
                            'gelir. Bu hizmet de verileri Türkiye dışında işler.',
                        details: 'Telefonunuz resim hizmetine bağlanmaz; herkese açık bir resim bağlantısı oluşturulmaz '
                            've sunucumuz resimleri saklamaz. Resim hizmeti gönderilen istekleri varsayılan olarak 90 güne '
                            'kadar saklayabilir; saklamamasını her istekte ayrıca bildiririz.\n\n'
                            '${apple ? _backupApple : _backupGoogle}\n\n'
                            'Sunucumuzda şunlar tutulur:\n'
                            '• Masal haklarını bu telefona bağlamak için: ${apple ? _deviceIdApple : _deviceIdGoogle} geri '
                            'döndürülemez biçimde türetilen bir hesap numarası, kalan ücretsiz ve satın alınmış masal '
                            'hakları ve hak hareketleri. Böylece uygulama silinip yeniden yüklense de haklar korunur. '
                            'Satın alınmış hakkı olmayan hesaplar 2 yıl kullanılmazsa otomatik silinir.\n'
                            '• Satın alırsanız: ${apple ? 'App Store işlem numarası' : 'Google Play sipariş numarası'}, ürün ve '
                            'tarih. Ödeme ve kart bilgilerinizi ${StorePlatform.company} işler; bize gelmez. 2 yıl sonra '
                            'otomatik silinir.\n'
                            '• Kötüye kullanımı önlemek için günlük masal sayacı. Yaklaşık 8 gün sonra otomatik silinir. '
                            'Telefona verilen rastgele oturum numarasının hesap numarasıyla eşleşmesi ise 400 gün sonra '
                            'otomatik silinir.\n'
                            '• Bağlantı koparsa hak ikinci kez düşmesin diye masal isteğinin numarasının özeti ve durumu; '
                            'resimli masalda hangi sayfanın resminin çizildiği ve ilk resmin parmak izi '
                            '(masal metni ve resim içermez). 2 gün sonra otomatik silinir.\n'
                            '• Bir masalı bildirirseniz: masalın metni ve başlığı (çocuğun adı çıkarılarak), varsa resimleri, '
                            'yazdığınız neden ve bu numara. '
                            '30 gün sonra otomatik silinir.\n\n'
                            'Teknik hata kayıtlarına masal metni ve başlığı yazılmaz. Ad ya da e-posta istenmez.',
                      ),
                      _Section(
                        icon: Icons.auto_stories_outlined,
                        title: 'Masal hakları',
                        body: 'Uygulamayı ilk kez yükleyen her cihaza 3 ücretsiz masal hediye edilir; uygulamayı ilk '
                            'kullandığınız günden 1 ay sonra başlayarak her ay 1 ücretsiz masal daha kazanılır. Daha fazlası '
                            'için ${StorePlatform.storeName} üzerinden masal hakkı satın alınabilir. '
                            '${apple ? 'Her satın almadan ve uygulama dışına açılan bağlantılardan önce bir ebeveyn sorusu '
                                'sorulur. Ayrıca çocuğunuzun kendi başına satın almaması için iPhone Ayarlar → Ekran Süresi '
                                'bölümünden uygulama içi satın almaları kapatabilirsiniz. ' : 'Çocuğunuzun kendi başına satın '
                                'almaması için Play Store ayarlarından her satın almada kimlik doğrulama isteyebilirsiniz. '}'
                            'Kalan haklar ana menüdeki masal hakkı rozetinde görünür. Resimli masalda resimlerden biri bile '
                            'çizilemezse masal metniyle verilir ve hakkınız geri verilir.',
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
                            'telefondan kaldırabilirsiniz. '
                            '${apple ? 'iCloud\'daki iPhone yedeğini Ayarlar → [adınız] → iCloud → iCloud Yedekleme bölümünden '
                                'yönetebilir ya da silebilirsiniz.' : 'Google hesabınızdaki telefon yedeğini telefonunuzun Google '
                                'yedekleme ayarlarından yönetebilir ya da silebilirsiniz.'}'
                            '${hasContact ? '\n\nSunucumuzdaki kayıtların (masal hakları, sayaçlar, bildirimler) '
                                'silinmesini istemek için bize yazın: $contactEmail' : ''}',
                        selectable: hasContact,
                        footer: !isHttpsLink(dataDeletionUrl)
                            ? null
                            : OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _ink,
                                  side: const BorderSide(color: _gold, width: 2),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                ),
                                icon: const Icon(Icons.open_in_new_rounded),
                                label: const Text('Veri silme adımlarını aç'),
                                onPressed: () => openExternalLink(context, dataDeletionUrl, openUrl: openUrl),
                              ),
                      ),
                      if (_hasPrivacyPolicy)
                        _Section(
                          icon: Icons.link_rounded,
                          title: 'Gizlilik politikası',
                          body: 'Hangi bilgilerin neden ve ne kadar süre işlendiğini anlatan tam metin.',
                          footer: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _ink,
                              side: const BorderSide(color: _gold, width: 2),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Gizlilik politikasını aç'),
                            onPressed: () => openExternalLink(context, privacyPolicyUrl, openUrl: openUrl),
                          ),
                        ),
                      if (_hasTerms)
                        _Section(
                          icon: Icons.gavel_rounded,
                          title: 'Kullanım koşulları',
                          body: 'Masal hakları, ücretler, cayma hakkı ve iade kullanım koşullarında yazar.',
                          footer: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _ink,
                              side: const BorderSide(color: _gold, width: 2),
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Kullanım koşullarını aç'),
                            onPressed: () => openExternalLink(context, termsUrl, openUrl: openUrl),
                          ),
                        ),
                      // CC BY 3.0 lisanslı ses, sahibinin adının uygulamada yazılmasını şart koşar; silinmemeli
                      // (test/about_screen_test.dart denetler). Kaynaklar: frontend/README.md "Sesler".
                      const _Section(
                        icon: Icons.music_note_rounded,
                        title: 'Sesler',
                        body: 'Gümüş düğme sesi: "Metal Click", mobeyee (mobeyee.com). Kaynak: '
                            'freesound.org/people/mobeyee/sounds/394500. Lisans: Creative Commons Attribution 3.0 '
                            '(creativecommons.org/licenses/by/3.0).\n\n'
                            'Tahta düğme sesi: "Videogame Menu BUTTON CLICK", Christopherderp (Freesound), CC0.',
                        selectable: true,
                      ),
                      if (hasContact)
                        _Section(
                          icon: Icons.mail_outline_rounded,
                          title: 'İletişim',
                          body: '$contactEmail\n\n$kProviderInfo',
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
                          onPressed: () => showLicensePage(context: context, applicationName: 'Senin Masalın'),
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

class _Section extends StatefulWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool selectable;

  /// Uzun bölümlerde ayrıntı: kapalı başlar, "Devamını oku" ile açılır.
  final String? details;

  /// Metnin altında görünen isteğe bağlı parça (ör. bir düğme).
  final Widget? footer;

  const _Section({
    required this.icon,
    required this.title,
    required this.body,
    this.selectable = false,
    this.details,
    this.footer,
  });

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final bodyStyle = GoogleFonts.fredoka(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.4,
      color: _inkSoft,
    );
    final icon = widget.icon;
    final title = widget.title;
    final body = widget.body;
    final selectable = widget.selectable;
    final details = widget.details;
    final footer = widget.footer;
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
          if (details != null) ...[
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(details, style: bodyStyle),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB8860B),
                  padding: const EdgeInsets.only(top: 8),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                label: Text(
                  _expanded ? 'Daha az göster' : 'Devamını oku',
                  style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 12),
            Center(child: footer),
          ],
        ],
      ),
    );
  }
}
