// Design → code: the "product card" from docs/design/samples/02-ui/catalog-light.html,
// hand-translated to Flutter using the generated tokens (bs_tokens.g.dart values inlined).
import 'package:flutter/material.dart';

class BsColors {
  static const brand = Color(0xFFF26B1D);
  static const ink = Color(0xFF1A1A1A);
  static const muted = Color(0xFF6E655B);
  static const divider = Color(0xFFE9E2D9);
  static const card = Color(0xFFFFFFFF);
  static const success = Color(0xFF1F9D57);
  static const warning = Color(0xFFB45309);
  static const inkDark = Color(0xFFF4EEE4);
  static const cardDark = Color(0xFF1F1A13);
  static const dividerDark = Color(0xFF2E271D);
}

enum StockLevel { inStock, low, out }

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.name, required this.brand, required this.price,
      required this.stockLabel, required this.stock, required this.swatch, this.onAdd});
  final String name, brand, price, stockLabel;
  final StockLevel stock;
  final Color swatch;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final stockColor = switch (stock) {
      StockLevel.inStock => BsColors.success,
      StockLevel.low => BsColors.warning,
      StockLevel.out => const Color(0xFFCE3A32),
    };
    return Semantics(
      container: true,
      label: '$name, $price, $stockLabel',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: dark ? BsColors.cardDark : BsColors.card,
          border: Border.all(color: dark ? BsColors.dividerDark : BsColors.divider),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(children: [
          Container(width: 72, height: 72, decoration: BoxDecoration(color: swatch, borderRadius: BorderRadius.circular(12))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, height: 1.3, color: dark ? BsColors.inkDark : BsColors.ink)),
              Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: BsColors.muted), children: [
                TextSpan(text: '$brand · '),
                TextSpan(text: stockLabel, style: TextStyle(color: stockColor)),
              ])),
              const SizedBox(height: 4),
              Text(price, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: dark ? BsColors.inkDark : BsColors.ink,
                  fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
          ),
          SizedBox(
            width: 44, height: 44,
            child: FilledButton(
              onPressed: stock == StockLevel.out ? null : onAdd,
              style: FilledButton.styleFrom(backgroundColor: BsColors.brand, padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: const Icon(Icons.add, color: Colors.white, semanticLabel: 'הוסף לסל'),
            ),
          ),
        ]),
      ),
    );
  }
}
