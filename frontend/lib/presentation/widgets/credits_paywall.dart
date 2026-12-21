import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/billing_service.dart';
import '../../services/credits_service.dart';
import '../../services/store_platform.dart';
import '../../utils/turkish_date.dart';
import 'magic_dialog.dart';
import 'magic_snack.dart';
import 'parental_gate.dart';
import 'story_pack_list.dart';

const _inkSoft = Color(0xFF6D4C41);
const _gold = Color(0xFFD9B45C);

/// Masal hakkı bittiğinde gösterilen pencere ve satın alma akışı.
///
/// Akış: paket seçme penceresi (paketler ve fiyatlar mağazadan) → [iPhone'da ebeveyn kapısı] → mağazanın
/// ödeme ekranı → sunucu doğrulaması → hak eklendi.
///
/// Android: yetişkin sorusu kullanıcının kararıyla kaldırıldı; ödemeyi Google Play'in kendi ekranı
/// onaylatır. Ebeveynler Play Store ayarlarından her satın almada kimlik doğrulama isteyebilir.
/// iPhone: uygulama App Store "Çocuklar" kategorisinde; Apple satın almadan önce ebeveyn kapısını şart
/// koşar ([ParentalGate]).
class CreditsPaywall {
  CreditsPaywall._();

  /// Hak yokken çağrılır. Satın alma olur ve hak eklenirse true; vazgeçilirse ya da olmazsa false.
  static Future<bool> offer(BuildContext context, {CreditsState? credits, BillingGateway? billing}) async {
    final gateway = billing ?? PlayBilling.gateway;
    final productId = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaywallDialog(credits: credits, billing: gateway),
    );
    if (productId == null || !context.mounted) return false;
    return buyPack(context, productId, billing: gateway);
  }

  /// Seçilen paketin mağaza ödemesi → sunucu doğrulaması. Hak eklenirse true.
  static Future<bool> buyPack(BuildContext context, String productId, {BillingGateway? billing}) async {
    final gateway = billing ?? PlayBilling.gateway;
    final messenger = ScaffoldMessenger.maybeOf(context);

    // iPhone (Çocuklar kategorisi): satın almadan önce ebeveyn onayı. Android'de hemen geçer.
    if (!await ParentalGate.check(context)) return false;
    if (!context.mounted) return false;

    final product = await _withProgress(context, 'Mağazaya bağlanılıyor', gateway.loadProduct(productId));
    if (!context.mounted) return false;
    if (product == null) {
      await _info(
        context,
        'Satın alma kullanılamıyor',
        StorePlatform.isApple
            ? 'App Store şu an ödeme kabul edemiyor. İnternet bağlantınızı ve uygulama içi satın almaların '
                'açık olduğunu (Ayarlar → Ekran Süresi) kontrol edip tekrar deneyin.'
            : 'Google Play şu an ödeme kabul edemiyor. İnternet bağlantınızı ve Play Store\'u kontrol edip tekrar deneyin.',
      );
      return false;
    }

    final result = await _withProgress(context, 'Ödemeniz onaylanıyor', gateway.buy(product));
    if (!context.mounted) return result.outcome == PurchaseOutcome.credited;
    switch (result.outcome) {
      case PurchaseOutcome.credited:
        final stories = storiesInPack(productId) ?? 1;
        if (messenger != null) {
          showMagicSnack(messenger, stories > 1 ? '$stories masal hakkınız eklendi ✨' : 'Masal hakkınız eklendi ✨');
        }
        return true;
      case PurchaseOutcome.pending:
        await _info(
          context,
          'Ödemeniz onay bekliyor',
          result.message ?? 'Ödeme tamamlanınca masal hakkınız otomatik eklenecek. Bu biraz sürebilir.',
        );
        return false;
      case PurchaseOutcome.canceled:
        return false;
      case PurchaseOutcome.failed:
        await _info(context, 'Satın alma tamamlanamadı', result.message ?? 'Lütfen biraz sonra tekrar deneyin.');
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

/// "Masal hakkınız kalmadı" penceresi: paketleri listeler. Bir paket seçilirse onun ürün kimliğiyle,
/// "Şimdi değil" denirse null ile kapanır (satın almayı çağıran yapar).
class PaywallDialog extends StatefulWidget {
  final CreditsState? credits;
  final BillingGateway billing;

  const PaywallDialog({super.key, required this.credits, required this.billing});

  @override
  State<PaywallDialog> createState() => _PaywallDialogState();
}

class _PaywallDialogState extends State<PaywallDialog> {
  /// null: mağazadan yükleniyor; boş: mağaza kullanılamıyor ya da paket yok.
  List<StoreProduct>? _products;

  @override
  void initState() {
    super.initState();
    // Fiyatlar mağazadan gelir (Play Console / App Store Connect'te ayarlanır); uygulamada sabit fiyat yazmaz.
    widget.billing.loadProducts([for (final p in kStoryPacks) p.id]).then(
      (list) {
        if (mounted) setState(() => _products = list);
      },
      onError: (Object _) {
        if (mounted) setState(() => _products = const []);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final next = widget.credits?.nextMonthlyAt;
    final textStyle = GoogleFonts.fredoka(fontSize: 16, fontWeight: FontWeight.w600, height: 1.4, color: _inkSoft);
    final products = _products;
    return MagicDialog(
      icon: Icons.auto_stories_rounded,
      title: 'Yeni bir masal için',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Ücretsiz masal haklarınız bitti.', textAlign: TextAlign.center, style: textStyle),
          if (next != null) ...[
            const SizedBox(height: 10),
            Text(
              'Bir sonraki ücretsiz masalınız ${formatTurkishDate(next)} tarihinde hazır olacak.',
              textAlign: TextAlign.center,
              style: textStyle,
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Şimdi yeni bir masal isterseniz bir paket seçerek masal hakkı alabilirsiniz.',
            textAlign: TextAlign.center,
            style: textStyle,
          ),
          const SizedBox(height: 14),
          if (products == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(strokeWidth: 3.5, color: Color(0xFFB8860B)),
              ),
            )
          else if (products.isNotEmpty)
            StoryPackList(products: products, onSelect: (p) => Navigator.of(context).pop(p.id)),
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
                const Icon(Icons.verified_user_outlined, size: 18, color: Color(0xFFB8860B)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ödeme ${StorePlatform.storeName} ile güvenle yapılır.',
                    style: GoogleFonts.fredoka(fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: _inkSoft),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        MagicDialogAction('Şimdi değil', () => Navigator.of(context).pop()),
        // Paketler yüklenemediyse (mağaza yok) tek bir düğme kalır; basınca mağaza hatası anlaşılır biçimde gösterilir.
        if (products != null && products.isEmpty)
          MagicDialogAction(
            'Masal hakkı al',
            () => Navigator.of(context).pop(kStoryProductId),
            kind: MagicActionKind.primary,
          ),
      ],
    );
  }
}
