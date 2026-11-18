import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Gizlilik politikasının tam metninin adresi. Yayına çıkmadan önce buraya yazılır;
/// boşken ekranda hiçbir adres gösterilmez (olmayan bir bağlantıya söz vermemek için).
const String kPrivacyPolicyUrl = '';

const _ink = Color(0xFF4A2B0F);
const _inkSoft = Color(0xFF6D4C41);
const _gold = Color(0xFFD9B45C);

/// "Hakkında ve gizlilik": ebeveynler için ne olduğunu açık dille anlatır.
/// Yapay zekâ bildirimi, hangi verinin nereye gittiği, çocuk güvenliği, silme
/// yolları ve yazı tipi lisansları burada.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                  padding: const EdgeInsets.fromLTRB(4, 8, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Geri',
                        icon: const Icon(Icons.chevron_left, color: Colors.black, size: 34),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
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
                            'Bir masal yazılırken çocuğun adı, yaşı, cinsiyeti ve seçtiği masal öğeleri masalı yazan '
                            'yapay zekâ hizmetine gönderilir. Günlük masal hakkını saymak için telefona rastgele, '
                            'kimliksiz bir numara verilir; ad ya da e-posta istenmez.',
                      ),
                      const _Section(
                        icon: Icons.shield_outlined,
                        title: 'Çocuk güvenliği',
                        body: 'Masallar çocuğa uygun olacak şekilde yazdırılır ve uygunsuz seçimler reddedilir. '
                            'Yine de uygunsuz bir şey görürseniz masal ekranındaki bayrak simgesiyle bize '
                            'bildirebilirsiniz. Bildirilen masal incelenmek üzere bize iletilir.',
                      ),
                      const _Section(
                        icon: Icons.delete_outline_rounded,
                        title: 'Silmek için',
                        body: 'Bir masalı silmek için Kütüphane\'de masalın üzerine uzun basın. Bir çocuk profilini '
                            've masallarını silmek için Profiller ekranında profilin üzerine uzun basın.',
                      ),
                      if (kPrivacyPolicyUrl.isNotEmpty)
                        _Section(
                          icon: Icons.link_rounded,
                          title: 'Gizlilik politikası',
                          body: 'Tam metin için:\n$kPrivacyPolicyUrl',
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

  const _Section({required this.icon, required this.title, required this.body, this.selectable = false});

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
        ],
      ),
    );
  }
}
