import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/billing_service.dart';
import '../../services/credits_service.dart';
import 'bouncing_button.dart';

const _ink = Color(0xFF4A2B0F);
const _inkSoft = Color(0xFF6D4C41);
const _brown = Color(0xFF5C3A16);

/// Satın alınabilir masal paketleri. Her satırda masal sayısı, Google Play'den gelen fiyat ve
/// (birden çok masallık paketlerde) masal başına fiyat görünür; satıra basılınca [onSelect] çağrılır.
///
/// Bilerek "en popüler", "fırsat", "son şans" gibi yönlendirmeler YOKTUR (Aileler politikası):
/// yalnızca masal sayısı ve fiyat bilgisi verilir. Fiyatlar uygulamada yazılı değildir, Play'den gelir.
class StoryPackList extends StatelessWidget {
  /// Mağazada bulunan paketler, ekranda görünecekleri sırayla.
  final List<StoreProduct> products;
  final ValueChanged<StoreProduct> onSelect;

  const StoryPackList({super.key, required this.products, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < products.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _PackTile(product: products[i], onTap: () => onSelect(products[i])),
        ],
      ],
    );
  }
}

class _PackTile extends StatelessWidget {
  final StoreProduct product;
  final VoidCallback onTap;

  const _PackTile({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final stories = storiesInPack(product.id) ?? 1;
    final perStory = stories > 1 ? product.perStoryPrice(stories) : null;
    return BouncingButton(
      key: ValueKey('pack-${product.id}'),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFBF3DF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _brown, width: 2),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$stories masal',
                    style: GoogleFonts.berkshireSwash(fontSize: 20, fontWeight: FontWeight.w700, color: _brown),
                  ),
                  if (perStory != null)
                    Text(
                      'tanesi $perStory',
                      style: GoogleFonts.fredoka(fontSize: 13, fontWeight: FontWeight.w600, color: _inkSoft),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              product.price,
              style: GoogleFonts.berkshireSwash(fontSize: 20, fontWeight: FontWeight.w700, color: _ink),
            ),
          ],
        ),
      ),
    );
  }
}
