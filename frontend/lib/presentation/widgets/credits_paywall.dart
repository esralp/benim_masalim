import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/billing_service.dart';
import '../../services/credits_service.dart';
import '../../utils/turkish_date.dart';
import 'magic_dialog.dart';
import 'magic_snack.dart';
import 'parental_gate.dart';

const _inkSoft = Color(0xFF6D4C41);
const _gold = Color(0xFFD9B45C);

/// Masal hakkı bittiğinde gösterilen pencere ve satın alma akışı.
///
/// Akış: bilgi penceresi (fiyat Google Play'den) → yetişkin kapısı (çocuk kendi başına satın alamasın;
/// Google Play Aileler politikası) → Google Play ödeme ekranı → sunucu doğrulaması → hak eklendi.
class CreditsPaywall {
  CreditsPaywall._();

  /// Hak yokken çağrılır. Satın alma olur ve hak eklenirse true; vazgeçilirse ya da olmazsa false.
  static Future<bool> offer(BuildContext context, {CreditsState? credits, BillingGateway? billing}) async {
    final gateway = billing ?? PlayBilling.gateway;
    final wantsToBuy = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaywallDialog(credits: credits, billing: gateway),
    );
    if (wantsToBuy != true || !context.mounted) return false;
    return buyOneStory(context, billing: gateway);
  }

  /// Yetişkin kapısı → Google Play ödemesi → sunucu doğrulaması. Hak eklenirse true.
  static Future<bool> buyOneStory(BuildContext context, {BillingGateway? billing}) async {
    final gateway = billing ?? PlayBilling.gateway;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (!await ParentalGate.pass(context)) return false;
    if (!context.mounted) return false;

    final product = await _withProgress(context, 'Mağazaya bağlanılıyor', gateway.loadProduct(kStoryProductId));
    if (!context.mounted) return false;
    if (product == null) {
      await _info(
        context,
        'Satın alma kullanılamıyor',
        'Google Play şu an ödeme kabul edemiyor. İnternet bağlantını ve Play Store\'u kontrol edip tekrar dene.',
      );
      return false;
    }

    final result = await _withProgress(context, 'Ödemen onaylanıyor', gateway.buy(product));
    if (!context.mounted) return result.outcome == PurchaseOutcome.credited;
    switch (result.outcome) {
      case PurchaseOutcome.credited:
        if (messenger != null) showMagicSnack(messenger, 'Masal hakkın eklendi ✨');
        return true;
      case PurchaseOutcome.pending:
        await _info(
          context,
          'Ödemen onay bekliyor',
          result.message ?? 'Ödeme tamamlanınca masal hakkın otomatik eklenecek. Bu biraz sürebilir.',
        );
        return false;
      case PurchaseOutcome.canceled:
        return false;
      case PurchaseOutcome.failed:
        await _info(context, 'Satın alma tamamlanamadı', result.message ?? 'Lütfen biraz sonra tekrar dene.');
        return false;
    }
  }

  /// İşlem sürerken kapatılamayan bir bekleme penceresi gösterir.
  static Future<T> _withProgress<T>(BuildContext context, String title, Future<T> work) async {
    final navigator = Navigator.of(context);
    var open = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(canPop: false, child: _ProgressDialog(title: title)),
    ).whenComplete(() => open = false);
    try {
      return await work;
    } finally {
      if (open && navigator.mounted) navigator.pop();
    }
  }

  static Future<void> _info(BuildContext context, String title, String message) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => MagicDialog(
        title: title,
        message: message,
        actions: [MagicDialogAction('Tamam', () => Navigator.of(ctx).pop(), kind: MagicActionKind.primary)],
      ),
    );
  }
}

class _ProgressDialog extends StatelessWidget {
  final String title;

  const _ProgressDialog({required this.title});

  @override
  Widget build(BuildContext context) {
    return MagicDialog(
      title: title,
      content: const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(strokeWidth: 4, color: Color(0xFFB8860B)),
          ),
        ),
      ),
      actions: const [],
    );
  }
}

/// "Masal hakkın kalmadı" penceresi. Satın almak istenirse true ile kapanır (satın almayı çağıran yapar).
class PaywallDialog extends StatefulWidget {
  final CreditsState? credits;
  final BillingGateway billing;

  const PaywallDialog({super.key, required this.credits, required this.billing});

  @override
  State<PaywallDialog> createState() => _PaywallDialogState();
}

class _PaywallDialogState extends State<PaywallDialog> {
  StoreProduct? _product;

  @override
  void initState() {
    super.initState();
    // Fiyat Google Play'den gelir (Play Console'da ayarlanır); uygulamada sabit fiyat yazmaz.
    widget.billing.loadProduct(kStoryProductId).then((p) {
      if (mounted) setState(() => _product = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final next = widget.credits?.nextMonthlyAt;
    final textStyle = GoogleFonts.fredoka(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4, color: _inkSoft);
    final price = _product?.price;
    return MagicDialog(
      icon: Icons.auto_stories_rounded,
      title: 'Yeni bir masal için',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Ücretsiz masal hakların bitti.', textAlign: TextAlign.center, style: textStyle),
          if (next != null) ...[
            const SizedBox(height: 10),
            Text(
              'Bir sonraki ücretsiz masalın ${formatTurkishDate(next)} tarihinde hazır olacak.',
              textAlign: TextAlign.center,
              style: textStyle,
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Şimdi yeni bir masal istersen masal hakkı alabilirsin.',
            textAlign: TextAlign.center,
            style: textStyle,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF3DF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _gold, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_outline_rounded, size: 18, color: Color(0xFFB8860B)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ödeme Google Play ile yapılır. Önce bir yetişkin sorusu sorulur.',
                    style: GoogleFonts.fredoka(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: _inkSoft),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        MagicDialogAction('Şimdi değil', () => Navigator.of(context).pop(false)),
        MagicDialogAction(
          price == null ? 'Masal hakkı al' : '1 masal · $price',
          () => Navigator.of(context).pop(true),
          kind: MagicActionKind.primary,
        ),
      ],
    );
  }
}
