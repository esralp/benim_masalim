import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/billing_service.dart';
import '../../services/credits_service.dart';
import '../../services/store_platform.dart';
import '../../utils/turkish_date.dart';
import '../../utils/turkish_number.dart';
import '../widgets/credits_paywall.dart';
import '../widgets/magic_dialog.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magic_snack.dart';
import '../widgets/story_pack_list.dart';
import 'about_screen.dart' show kContactEmail, kTermsUrl, isHttpsLink, openExternalLink;

const _ink = Color(0xFF4A2B0F);
const _inkSoft = Color(0xFF6D4C41);
const _goldDark = Color(0xFFB8860B);

/// "Masal Haklarım": kalan ücretsiz ve satın alınmış masallar, bir sonraki ücretsiz masalın tarihi,
/// masal hakkı satın alma ve yarım kalmış satın almaları tamamlama.
class CreditsScreen extends StatefulWidget {
  /// Normalde gerçek mağaza ve sunucu kullanılır; testlerde sahteleri verilir.
  final BillingGateway? billing;
  final Future<CreditsState?> Function()? loadCredits;
  final String contactEmail;
  final String termsUrl;

  /// Bağlantıyı tarayıcıda açar (testlerde sahtesi verilir).
  final Future<bool> Function(Uri uri)? openUrl;

  const CreditsScreen({
    super.key,
    this.billing,
    this.loadCredits,
    this.contactEmail = kContactEmail,
    this.termsUrl = kTermsUrl,
    this.openUrl,
  });

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen> {
  bool _loading = true;
  bool _busy = false;
  /// null: mağazadan yükleniyor; boş: mağaza kullanılamıyor ya da paket yok.
  List<StoreProduct>? _products;

  BillingGateway get _billing => widget.billing ?? PlayBilling.gateway;

  @override
  void initState() {
    super.initState();
    _load();
    _billing.loadProducts([for (final p in kStoryPacks) p.id]).then(
      (list) {
        if (mounted) setState(() => _products = list);
      },
      onError: (Object _) {
        if (mounted) setState(() => _products = const []);
      },
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await (widget.loadCredits ?? CreditsService.instance.refresh)();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _buy(String productId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await CreditsPaywall.buyPack(context, productId, billing: _billing);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final credited = await _billing.restore();
      if (credited == 0) await (widget.loadCredits ?? CreditsService.instance.refresh)();
      showMagicSnack(
        messenger,
        credited > 0 ? 'Yarım kalan satın almanız tamamlandı ✨' : 'Tamamlanmayı bekleyen bir satın alma bulunamadı.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: Image.asset('assets/images/arkaplan_iki_bulut.jpg', fit: BoxFit.cover)),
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
                          'Masal Haklarım',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.berkshireSwash(fontSize: 24, fontWeight: FontWeight.w700, color: _ink),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ValueListenableBuilder<CreditsState?>(
                    valueListenable: CreditsService.instance.state,
                    builder: (context, credits, _) => ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                      children: [
                        _summary(credits),
                        _buyCard(),
                        _Card(
                          icon: Icons.help_outline_rounded,
                          title: 'Nasıl çalışır?',
                          child: _bodyText(
                            '• Uygulamayı ilk kez yükleyen her cihaza 3 ücretsiz masal hediye edilir.\n'
                            '• Uygulamayı ilk kullandığınız günden 1 ay sonra başlayarak her ay 1 ücretsiz masal '
                            'kazanırsınız. Kullanılmayan aylık masal bir sonraki aya geçmez.\n'
                            '• Önce bu ayın ücretsiz masalı, sonra hediye masallar, en son satın aldığınız masallar '
                            'kullanılır.\n'
                            '• Masal yazılamazsa kullanılan hak otomatik olarak geri verilir.\n'
                            '• Çocuğunuzun kendi başına satın almaması için ${StorePlatform.purchaseProtectionHint}.'
                            '${StorePlatform.isApple ? ' Ayrıca her satın almadan önce uygulama bir ebeveyn sorusu sorar.' : ''}\n'
                            '• Haklarınız bu telefona bağlıdır; uygulamayı silip yeniden yükleseniz de korunur. '
                            'Telefonu sıfırlarsanız ya da yeni telefona geçerseniz kullanılmamış satın alınmış '
                            'haklarınız için bize yazın: ${widget.contactEmail}',
                            selectable: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(CreditsState? c) {
    if (c == null) {
      return _Card(
        icon: Icons.auto_awesome_rounded,
        title: 'Masal haklarınız',
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator(color: _goldDark)),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _bodyText('Masal haklarınız şu an yüklenemedi. İnternet bağlantınızı kontrol edip tekrar deneyin.'),
                  const SizedBox(height: 12),
                  MagicButton(action: MagicDialogAction('Tekrar dene', _load)),
                ],
              ),
      );
    }
    final next = c.nextMonthlyAt;
    return _Card(
      icon: Icons.auto_awesome_rounded,
      title: 'Masal haklarınız',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Text(
              '${c.total}',
              style: GoogleFonts.berkshireSwash(fontSize: 56, fontWeight: FontWeight.w700, color: _ink, height: 1.1),
            ),
          ),
          Center(
            child: Text(
              c.total > 0 ? 'masal yazabilirsiniz' : 'masal hakkınız kalmadı',
              style: GoogleFonts.fredoka(fontSize: 17, fontWeight: FontWeight.w700, color: _inkSoft),
            ),
          ),
          const SizedBox(height: 14),
          _Row(
            icon: Icons.card_giftcard_rounded,
            label: 'Hoş geldiniz hediyesi',
            // "1 / 3" "1 kullanıldı" diye de okunabiliyordu: kalanı açıkça yazar ("3'ten 1 kaldı").
            value: c.welcomeLeft > 0 ? '${withAblative(c.welcomeTotal)} ${c.welcomeLeft} kaldı' : 'Kullanıldı',
          ),
          _Row(
            icon: Icons.event_available_rounded,
            label: 'Aylık ücretsiz masal',
            value: c.monthlyAvailable ? 'Hazır!' : (next == null ? '—' : formatTurkishDate(next)),
          ),
          _Row(icon: Icons.shopping_bag_outlined, label: 'Satın aldığınız', value: '${c.paidCredits}'),
          if (c.monthlyAvailable && next != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Bir sonraki aylık masal: ${formatTurkishDate(next)}',
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(fontSize: 13, fontWeight: FontWeight.w600, color: _inkSoft),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buyCard() {
    final products = _products;
    return _Card(
      icon: Icons.shopping_bag_outlined,
      title: 'Masal hakkı al',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bodyText('Bir paket seçebilirsiniz; her masal için 1 hak kullanılır. Ödeme ${StorePlatform.storeName} ile yapılır.'),
          const SizedBox(height: 14),
          if (products == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Center(child: CircularProgressIndicator(color: _goldDark)),
            )
          else if (products.isEmpty)
            // Paketler yüklenemedi (mağaza yok): basınca mağaza hatası anlaşılır biçimde gösterilir.
            MagicButton(
              action: MagicDialogAction('Masal hakkı al', () => _buy(kStoryProductId), kind: MagicActionKind.primary),
            )
          else
            StoryPackList(products: products, onSelect: (p) => _buy(p.id)),
          const SizedBox(height: 10),
          MagicButton(action: MagicDialogAction('Yarım kalan satın almayı tamamla', _restore, kind: MagicActionKind.link)),
          if (isHttpsLink(widget.termsUrl))
            MagicButton(
              action: MagicDialogAction(
                'Kullanım koşulları',
                () => openExternalLink(context, widget.termsUrl, openUrl: widget.openUrl),
                kind: MagicActionKind.link,
              ),
            ),
        ],
      ),
    );
  }

  Widget _bodyText(String text, {bool selectable = false}) {
    final style = GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4, color: _inkSoft);
    return selectable ? SelectableText(text, style: style) : Text(text, style: style);
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _Row({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 22, color: _goldDark),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w600, color: _inkSoft)),
          ),
          Text(value, style: GoogleFonts.fredoka(fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
        ],
      ),
    );
  }
}

/// Hakkında ekranındaki kartlarla aynı görünüm.
class _Card extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _Card({required this.icon, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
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
              Icon(icon, color: _goldDark, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: GoogleFonts.berkshireSwash(fontSize: 18, fontWeight: FontWeight.w700, color: _ink)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
