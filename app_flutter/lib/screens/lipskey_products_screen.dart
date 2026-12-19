import 'package:buildsmart/theme/tokens.dart';
import 'dart:math';
import 'package:buildsmart/data/product_images.dart';

import 'package:buildsmart/data/catalog_lens.dart';
import 'package:buildsmart/data/catalog_source.dart'
    show companyCatalogActive, lipskeyScanPool, resolvedCatalogProducts;
import 'package:buildsmart/data/chip_hierarchy.dart';
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/data/polyroll_catalog.dart';
import 'package:buildsmart/data/repositories/catalog_local.dart'
    show catalogRepositoryProvider;
import 'package:buildsmart/screens/_size_norm.dart';
import 'package:buildsmart/screens/catalog_screen.dart' show openSmartProductSheet;
import 'package:buildsmart/screens/lens_selector_row.dart';
import 'package:buildsmart/screens/lipskey_product_sheet.dart';
import 'package:buildsmart/state/catalog_lens_state.dart';
import 'package:buildsmart/state/catalog_settings.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/widgets/confirm_dialog.dart';
import 'package:buildsmart/widgets/studio/cfg_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Category product list. Every product is a rich interactive card:
/// image-tap → fullscreen · card-tap → full sheet · name-word → filtered list
/// · SKU → copy · "+" → inline qty picker (no sheet) · ⓘ → full sheet.
class LipskeyProductsScreen extends StatelessWidget {
  const LipskeyProductsScreen({
    super.key,
    required this.category,
    required this.products,
  });

  final String category;
  final List<LipskeyCatalogProduct> products;

  static Route<void> route({
    required String category,
    required List<LipskeyCatalogProduct> products,
  }) =>
      MaterialPageRoute(
        builder: (_) =>
            LipskeyProductsScreen(category: category, products: products),
      );

  /// Open a filtered list of every catalog product whose name contains [word].
  /// Uses the inverted word-index for exact-word hits (O(1)), with a substring
  /// fallback for partial tokens (צעד 87).
  static void openWordSearch(BuildContext context, String word) {
    final w = word.trim();
    if (w.isEmpty) return;
    final hits = _wordHits(w);
    if (hits.isEmpty) return;
    Navigator.push(
      context,
      route(category: 'תוצאות: $w', products: hits),
    );
  }

  /// Company build — the vocabulary is the company's: with an imported catalog
  /// active, resolve [w] by a direct scan over [resolvedCatalogProducts]
  /// (nameHe.contains — what the index provides); else the const-index path.
  static List<LipskeyCatalogProduct> _wordHits(String w) {
    if (companyCatalogActive) {
      return resolvedCatalogProducts
          .where((p) => p.nameHe.contains(w))
          .toList();
    }
    final indexed = (lipskeyWordIndex()[w] ?? const <String>[]).toSet();
    return indexed.isNotEmpty
        ? lipskeyScanPool.where((p) => indexed.contains(p.sku)).toList()
        : lipskeyScanPool.where((p) => p.nameHe.contains(w)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          foregroundColor: cs.onSurface,
          elevation: 0,
          scrolledUnderElevation: 2,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(category,
                  style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w800,
                      fontSize: 16)),
              Text('${products.length} מוצרים',
                  style: TextStyle(
                      color: cs.onSurface.withOpacity(0.5), fontSize: 12)),
            ],
          ),
        ),
        body: LipskeyProductsList(products: products),
      ),
    );
  }
}

/// The product list body on its own, so it can be embedded in the catalog tab
/// (keeping the app bar and bottom nav fixed) instead of a full-screen route.
/// Honors the catalog `viewMode` (list ↔ grid) and `gridColumns` settings.
class LipskeyProductsList extends ConsumerStatefulWidget {
  const LipskeyProductsList({super.key, required this.products});

  final List<LipskeyCatalogProduct> products;

  @override
  ConsumerState<LipskeyProductsList> createState() =>
      _LipskeyProductsListState();
}

class _LipskeyProductsListState extends ConsumerState<LipskeyProductsList> {
  /// Per-slot override: originalSku → currentlyDisplayedSku.
  /// A slot ends up showing kLipskeyCatalog[currentSku] instead of the
  /// product it was created with.
  final Map<String, String> _swap = {};

  LipskeyCatalogProduct _displayed(LipskeyCatalogProduct orig) {
    final cur = _swap[orig.sku];
    if (cur == null || cur == orig.sku) return orig;
    // T6.3: route through the catalog repository (returns the same const
    // `resolvedCatalogProducts`). `ref.read` (not `.watch`) — this is a build-helper,
    // the const never changes, and `.read` is valid in every lifecycle phase.
    return ref.read(catalogRepositoryProvider).allProducts().firstWhere(
      (q) => q.sku == cur,
      orElse: () => orig,
    );
  }

  /// Build the visible slot list. Each slot has: (origSku, displayedProduct,
  /// allFamilySiblings). All canonical-family siblings collapse into ONE slot
  /// — the card uses [familySiblings] to render a "↻ X" cycle button so the
  /// user can switch between any of them (size/color/model/subtype variants
  /// AND pure SKU duplicates with identical names).
  List<(String origSku, LipskeyCatalogProduct shown, List<LipskeyCatalogProduct> siblings)>
      _visibleSlots() {
    final shown = <(String, LipskeyCatalogProduct, List<LipskeyCatalogProduct>)>[];
    // Pre-compute family → all products in widget.products with that key.
    final byFamily = <String, List<LipskeyCatalogProduct>>{};
    for (final p in widget.products) {
      byFamily.putIfAbsent(productListDedupeKey(p), () => []).add(p);
    }
    final seenFamily = <String>{};
    final seenSku = <String>{};
    for (final orig in widget.products) {
      final cur = _displayed(orig);
      if (seenSku.contains(cur.sku)) continue;
      final family = productListDedupeKey(cur);
      if (seenFamily.contains(family)) continue;
      seenSku.add(cur.sku);
      seenFamily.add(family);
      shown.add((orig.sku, cur, byFamily[family] ?? const []));
    }
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.products.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📦', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            CfgText(
              'lipskey_products_screen.empty_title',
              'אין מוצרים להצגה',
              style: TextStyle(
                color: bsInk(context),
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            CfgText(
              'lipskey_products_screen.empty_hint',
              'נסו לבחור קטגוריה אחרת בקטלוג',
              style: TextStyle(color: Color(0xFF888888), fontSize: 13),
            ),
          ],
        ),
      );
    }
    // Step 3b — list-level lens selector ABOVE the list. Default lens =
    // category → the existing flat list, visually unchanged. A non-category
    // lens re-organises the SAME products into titled groups via groupByLens.
    final available = availableLensesForSet(widget.products);
    final active =
        resolveActiveLens(ref.watch(catalogLensProvider), available);

    final body = active == CatalogLens.category
        ? _flatList()
        : _groupedList(active);

    return Column(
      children: [
        LensSelectorRow(products: widget.products),
        Expanded(child: body),
      ],
    );
  }

  /// The original flat product list (category lens / default) — unchanged.
  Widget _flatList() {
    final settings = ref.watch(catalogSettingsProvider);
    final slots = _visibleSlots();
    if (settings.viewMode == CatalogViewMode.grid) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: settings.gridColumns.clamp(1, 4),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.66,
        ),
        itemCount: slots.length,
        itemBuilder: (_, i) => LipskeyProductGridCard(
          key: ValueKey(slots[i].$1),
          product: slots[i].$2,
          products: widget.products,
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
      itemCount: slots.length,
      itemBuilder: (_, i) {
        final (origSku, shown, siblings) = slots[i];
        return _ProductRow(
          key: ValueKey(origSku),
          product: shown,
          categoryProducts: widget.products,
          familySiblings: siblings,
          onCycle: (next) => setState(() => _swap[origSku] = next.sku),
        );
      },
    );
  }

  /// Grouped view for variant / smart-tree lenses: a titled section per
  /// [LensGroup], products rendered as the standard row card (forced row
  /// style for a clean sectioned list regardless of grid/list setting).
  /// Uses CustomScrollView + SliverList so rows are built lazily (not all
  /// at once like a ListView with an inline children list).
  Widget _groupedList(CatalogLens lens) {
    final groups = groupByLens(widget.products, lens);
    // Build a flat index so SliverChildBuilderDelegate can map index →
    // (header-or-row). Entry is either a _LensGroupHeader or a _ProductRow.
    // We compute this once and pass it as a delegate closure.
    final items = <Object>[]; // _LensGroupHeader | ({lens, p})
    for (final g in groups) {
      items.add(g); // sentinel for the header
      for (final p in g.products) {
        items.add((lens: lens, p: p));
      }
    }
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(
          child: SizedBox(height: 4),
        ),
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final item = items[index];
              if (item is LensGroup) {
                return _LensGroupHeader(
                  title: item.title,
                  count: item.count,
                  smartTree: lens == CatalogLens.smartTree,
                );
              }
              final row = item as ({CatalogLens lens, LipskeyCatalogProduct p});
              return _ProductRow(
                key: ValueKey('${row.lens.name}:${row.p.sku}'),
                product: row.p,
                categoryProducts: widget.products,
                smartLens: row.lens == CatalogLens.smartTree,
              );
            },
            childCount: items.length,
          ),
        ),
        const SliverToBoxAdapter(
          child: SizedBox(height: 24),
        ),
      ],
    );
  }
}

/// Section header for a lens group (title + product count). A 🌳 prefix marks
/// smart-tree groups (a cue that each row opens the rich card via its own
/// "כרטיס חכם" button) — the header itself is a plain label, not tappable.
class _LensGroupHeader extends StatelessWidget {
  const _LensGroupHeader({
    required this.title,
    required this.count,
    this.smartTree = false,
  });

  final String title;
  final int count;
  final bool smartTree;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: smartTree ? const Color(0xFFF0FBF4) : const Color(0xFFF7F7F8),
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
      child: Row(
        children: [
          if (smartTree) ...[
            const Text('🌳', style: TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: BsTokens.inkLight,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '$count',
            style: const TextStyle(
              color: Color(0xFF888888),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// A single product card, for embedding products beneath the drill rows.
/// Switches between the rich row and the compact grid cell per `viewMode`.
class LipskeyProductCard extends ConsumerWidget {
  const LipskeyProductCard({
    super.key,
    required this.product,
    required this.products,
  });

  final LipskeyCatalogProduct product;
  final List<LipskeyCatalogProduct> products;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grid =
        ref.watch(catalogSettingsProvider.select((s) => s.viewMode)) ==
            CatalogViewMode.grid;
    return grid
        ? LipskeyProductGridCard(product: product, products: products)
        : _ProductRow(product: product, categoryProducts: products);
  }
}

/// Pure: grid-card image inner padding + fallback-emoji size per
/// [CatalogImageSize]. Larger size ⇒ less padding (bigger image) + bigger emoji.
({double pad, double emoji}) gridCardImageMetrics(CatalogImageSize size) =>
    switch (size) {
      CatalogImageSize.small => (pad: 14, emoji: 30),
      CatalogImageSize.medium => (pad: 6, emoji: 40),
      CatalogImageSize.large => (pad: 0, emoji: 52),
    };

/// Compact vertical grid card — mirrors the legacy Preact `.product` card:
/// square image (✓ when in cart) · name (2 lines) · price · add/stepper bar.
class LipskeyProductGridCard extends ConsumerWidget {
  const LipskeyProductGridCard({
    super.key,
    required this.product,
    required this.products,
  });

  final LipskeyCatalogProduct product;
  final List<LipskeyCatalogProduct> products;

  static const _brand = BsTokens.brand;
  static const _ok = Color(0xFF1F8A4C);

  String get _key => 'lip:${product.sku}';

  SmartCartLine _line(int qty) => SmartCartLine(
        productKey: _key,
        productName: product.nameHe,
        productEmoji: product.typeEmoji,
        brandName: product.brand,
        brandPrice: 0,
        productQty: qty,
        accessories: const [],
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final cart = ref.watch(smartCartProvider.notifier);
    final qty = ref.watch(smartCartProvider
        .select((lines) => lines
            .where((l) => l.productKey == _key)
            .fold<int>(0, (s, l) => s + l.productQty)));
    final inCart = qty > 0;
    final settings = ref.watch(catalogSettingsProvider);
    final compact = settings.compactMode;
    final img = gridCardImageMetrics(settings.imageSize);

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: inCart ? _ok : cs.outline.withOpacity(0.2),
          width: inCart ? 1.4 : 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // image (tap = sheet) + ✓ in-cart badge
          Expanded(
            child: GestureDetector(
              onTap: () => showLipskeyProductSheet(context, product, products),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: Theme.of(context).colorScheme.surface,
                    alignment: Alignment.center,
                    padding: EdgeInsets.all(img.pad),
                    child: product.imageAsset != null
                        ? productImage(product.imageAsset!,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Text(product.typeEmoji,
                                style: TextStyle(fontSize: img.emoji)))
                        : Text(product.typeEmoji,
                            style: TextStyle(fontSize: img.emoji)),
                  ),
                  if (inCart)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: _ok,
                        child: Text('✓',
                            style: TextStyle(
                                color: bsOnAccent(context),
                                fontSize: 13,
                                fontWeight: FontWeight.w900)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // name + price (tap = sheet)
          GestureDetector(
            onTap: () => showLipskeyProductSheet(context, product, products),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, compact ? 3 : 6, 8, compact ? 2 : 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: compact ? 26 : 32,
                    child: Text(
                      product.nameHe,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  CfgText(
                    'lipskey_products_screen.price_by_supplier_grid',
                    'מחיר לפי ספק',
                    style: TextStyle(
                      color: Color(0xFF45575E),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // stepper / add bar
          Container(
            padding: EdgeInsets.all(compact ? 4 : 6),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: cs.outline.withOpacity(0.15)),
              ),
            ),
            child: inCart
                ? Row(
                    children: [
                      _StepBtn(
                        icon: Icons.remove,
                        filled: false,
                        onTap: () => cart.setQtyForKey(_line(qty - 1)),
                      ),
                      Expanded(
                        child: Semantics(
                          button: true,
                          label: 'בחר כמות',
                          child: Tooltip(
                            message: 'בחר כמות',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => showQtyWheel(context, qty,
                                  (n) => cart.setQtyForKey(_line(n))),
                              // ≥48dp tap target around the qty number (a11y).
                              child: SizedBox(
                                height: 48,
                                child: Center(
                                  child: Text(
                                    '$qty',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: cs.onSurface,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _StepBtn(
                        icon: Icons.add,
                        filled: true,
                        onTap: () => cart.setQtyForKey(_line(qty + 1)),
                      ),
                    ],
                  )
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => cart.setQtyForKey(_line(1)),
                    // ≥48dp tap target: transparent vertical padding around
                    // the 32dp visible bar (a11y).
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Container(
                        height: 32,
                        decoration: BoxDecoration(
                          color: _brand,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add, color: bsOnAccent(context), size: 16),
                            const SizedBox(width: 4),
                            CfgText(
                              'lipskey_products_screen.to_cart',
                              'לסל',
                              style: TextStyle(
                                color: bsOnAccent(context),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, required this.filled, required this.onTap});
  final IconData icon;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const brand = BsTokens.brand;
    final label = icon == Icons.add ? 'הוסף כמות' : 'הפחת כמות';
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          // ≥48dp tap target around the 30dp visible circle (a11y).
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: filled ? brand : Theme.of(context).colorScheme.surface,
                  shape: BoxShape.circle,
                  border: filled ? null : Border.all(color: brand, width: 1.2),
                ),
                child: Icon(icon,
                    color: filled ? bsOnAccent(context) : brand, size: 18),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many values the quantity wheel offers: 99 by default. A line that
/// already holds more gets its real quantity plus 99 of headroom — so it is
/// never cut, and can still be raised from the wheel.
int qtyWheelMax(int current) => current > 99 ? current + 99 : 99;

// ───────────────────────────────────────────────────────────────────────────
/// Wheel quantity picker — tap the number to set ANY quantity in one spin
/// instead of tapping +/− N times. [onPick] receives the chosen quantity.
///
/// The wheel offers 1–99, but never less than [current]: a line that already
/// holds more (150 from two pallets, or "+" in the cart screen) opens ON its
/// real quantity. It used to clamp to 99, so opening the wheel and pressing
/// «אישור» silently wrote 99 over 150.
void showQtyWheel(BuildContext context, int current, void Function(int) onPick) {
  final maxQty = qtyWheelMax(current);
  var sel = current < 1 ? 1 : current;
  final wheelCtrl = FixedExtentScrollController(initialItem: sel - 1);
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SizedBox(
        height: 280,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: CfgText('lipskey_products_screen.choose_qty', 'בחר כמות',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            Expanded(
              child: ListWheelScrollView.useDelegate(
                itemExtent: 44,
                perspective: 0.004,
                physics: const FixedExtentScrollPhysics(),
                controller: wheelCtrl,
                onSelectedItemChanged: (i) => setSheet(() => sel = i + 1),
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: maxQty,
                  builder: (_, i) => Center(
                    child: Text('${i + 1}',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    onPick(sel);
                    Navigator.pop(ctx);
                  },
                  child: Text('אישור — $sel'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ).whenComplete(() => wheelCtrl.dispose());
}

class _ProductRow extends ConsumerStatefulWidget {
  const _ProductRow({
    super.key,
    required this.product,
    required this.categoryProducts,
    this.familySiblings = const [],
    this.onCycle,
    this.smartLens = false,
  });

  final LipskeyCatalogProduct product;
  final List<LipskeyCatalogProduct> categoryProducts;

  /// When true (the 🌳 smart-tree lens is active), the row's details button
  /// opens the rich SmartProduct card for this product's fixture instead of
  /// the standard Lipskey sheet — and is labelled "כרטיס חכם".
  final bool smartLens;
  /// Every product in the same canonical-family (collapsed into this row).
  /// When length > 1 the card shows a ↻ button to cycle through them.
  final List<LipskeyCatalogProduct> familySiblings;
  /// Called when the user taps an attribute chip and cycles to a new sibling.
  /// The parent should update its swap state so the displayed product changes.
  final void Function(LipskeyCatalogProduct next)? onCycle;

  @override
  ConsumerState<_ProductRow> createState() => _ProductRowState();
}

enum _Unit { single, pack, pallet }

class _ProductRowState extends ConsumerState<_ProductRow> {
  bool _open = false;
  int _qty = 1;
  _Unit _unit = _Unit.single;
  /// Cached in-cart state — written once per build() frame so _image() can
  /// read the value without calling ref.watch again.
  bool _inCart = false;
  /// Local cycle state for standalone cards (when no onCycle parent callback).
  LipskeyCatalogProduct? _localProduct;
  /// Inline attribute picker state — non-null when picker is open.
  AttrKind? _pickerKind;
  List<LipskeyCatalogProduct>? _pickerSiblings;
  /// PPR hierarchy picker: chip-index in the parsed path that's currently open.
  int? _hPickerIndex;
  String? _hPickerTitle;

  static const _brand = BsTokens.brand;
  static const _teal = Color(0xFF3DD9B0);
  Color get _muted => Theme.of(context).colorScheme.onSurface.withOpacity(0.45);
  Color get _line => Theme.of(context).colorScheme.outline.withOpacity(0.2);

  /// Currently-displayed product — uses local state for standalone cards.
  LipskeyCatalogProduct get p => _localProduct ?? widget.product;

  @override
  void didUpdateWidget(_ProductRow old) {
    super.didUpdateWidget(old);
    if (old.product.sku != widget.product.sku) {
      _localProduct = null;
      _pickerKind = null;
      _pickerSiblings = null;
      _hPickerIndex = null;
      _hPickerTitle = null;
      // Reset the stepper/unit state so a recycled row doesn't leak the previous
      // product's selection; build() then re-derives _qty from the live cart for
      // the new product (mirrors the grid card's cart-driven state).
      _open = false;
      _qty = 1;
      _unit = _Unit.single;
    }
  }

  /// The attribute value(s) of [product] for the given [kind].
  /// color    → base color only (modifier is a separate colorMod chip).
  /// colorMod → modifier word or "רגיל".
  /// others   → longest-match entry from the relevant list.
  String _attrVal(LipskeyCatalogProduct product, AttrKind kind) {
    if (kind == AttrKind.maker) return _makerOf(product);
    if (kind == AttrKind.color) return _baseColor(product);
    if (kind == AttrKind.colorMod) return _colorModifier(product) ?? 'רגיל';
    final words = product.nameHe.split(RegExp(r'\s+'));
    final entries = switch (kind) {
      AttrKind.model => kLipskeyModels,
      AttrKind.subtype => kLipskeySubtypes,
      _ => const <String>[],
    };
    final sorted = [...entries]..sort((a, b) => b.length.compareTo(a.length));
    for (final entry in sorted) {
      if (entry.split(RegExp(r'\s+')).every(words.contains)) return entry;
    }
    return words.where((w) => _attrKindFor(w) == kind).join(' ');
  }

  /// Base color word of [product] — color sub-words that are NOT modifiers.
  String _baseColor(LipskeyCatalogProduct product) => product.nameHe
      .split(RegExp(r'\s+'))
      .where((w) => _kColorWords.contains(w) && !_kColorModifiers.contains(w))
      .join(' ');

  /// Finish modifier word ("מוברש", "מט") of [product], or null.
  String? _colorModifier(LipskeyCatalogProduct product) {
    final w = product.nameHe
        .split(RegExp(r'\s+'))
        .firstWhere((w) => _kColorModifiers.contains(w), orElse: () => '');
    return w.isEmpty ? null : w;
  }

  /// Navigate to the sibling with [base] color, keeping the current modifier
  /// when possible; falls back to any sibling with that base.
  void _selectBase(List<LipskeyCatalogProduct> siblings, String base) {
    final curMod = _colorModifier(p);
    final next = siblings.firstWhere(
      (s) => _baseColor(s) == base && _colorModifier(s) == curMod,
      orElse: () => siblings.firstWhere(
        (s) => _baseColor(s) == base,
        orElse: () => p,
      ),
    );
    _selectFromPicker(next);
  }

  void _cycleAttr(String word, AttrKind kind) {
    final siblings = kind == AttrKind.type
        ? findTypeSiblings(p)
        : findAttrSiblings(p, word, kind);
    if (siblings.length <= 1) return;
    setState(() {
      if (_pickerKind == kind) {
        _pickerKind = null;
        _pickerSiblings = null;
      } else {
        _pickerKind = kind;
        _pickerSiblings = siblings;
      }
    });
  }

  /// §21 — open the faceted picker for the chip at [chipIndex] in the
  /// current product's parsed path. Returns siblings that match every chip
  /// to the left and differ at chipIndex.
  void _cycleHierarchy(int chipIndex) {
    final path = parseChips(p.nameHe).path;
    if (chipIndex >= path.length) return;
    // Unified catalog so Huliot/PPR products find their own-brand siblings
    // (kPolyrollCatalog excluded Huliot → dead picker — lesson T4).
    final sibs = findHierarchySiblings(
      p, chipIndex,
      // T6.3: route through the catalog repository (same const `resolvedCatalogProducts`).
      all: ref.read(catalogRepositoryProvider).allProducts(),
      nameOf: (q) => q.nameHe,
      brandOf: (q) => q.brand,
    );
    // Dedupe by value-at-chipIndex (keep first occurrence of each distinct value).
    final byVal = <String, LipskeyCatalogProduct>{};
    for (final q in sibs) {
      final qp = parseChips(q.nameHe).path;
      if (chipIndex >= qp.length) continue;
      byVal.putIfAbsent(qp[chipIndex], () => q);
    }
    if (byVal.length <= 1) return;
    setState(() {
      if (_hPickerIndex == chipIndex) {
        _hPickerIndex = null;
        _hPickerTitle = null;
        _pickerSiblings = null;
        _pickerKind = null;
      } else {
        _pickerKind = null; // close any old kind-picker
        _hPickerIndex = chipIndex;
        _hPickerTitle = _hierarchyPickerTitle(chipIndex, path[chipIndex]);
        _pickerSiblings = byVal.values.toList();
      }
    });
  }

  String _hierarchyPickerTitle(int chipIndex, String currentValue) {
    // §21.C — name the dimension being picked (חיבור / צורה / תכונה / תבריג /
    // מידה) so the user knows whether this is the primary, secondary or final
    // filter. Without this the header read a generic "בחר ערך" and every chip
    // looked the same — "אני לא יודע מה הוא בורר ראשי ומה משני ומה אחרון".
    final label = parseChips(p.nameHe).levelLabelOf(chipIndex);
    return label.isEmpty ? 'בחר ערך:' : 'בחר $label:';
  }

  void _selectFromPicker(LipskeyCatalogProduct next) {
    final cb = widget.onCycle;
    setState(() {
      _pickerKind = null;
      _pickerSiblings = null;
      _hPickerIndex = null;
      _hPickerTitle = null;
      if (next.sku != p.sku) {
        if (cb != null) {
          // parent list owns the state — close and report
        } else {
          _localProduct = next;
        }
      }
    });
    if (next.sku != p.sku && cb != null) cb(next);
  }

  int get _unitMult => switch (_unit) {
        _Unit.single => 1,
        _Unit.pack => p.packQty ?? 1,
        _Unit.pallet => p.palletQty ?? 1,
      };

  SmartCartLine _cartLine(int qty) => SmartCartLine(
        productKey: 'lip:${p.sku}',
        productName: p.nameHe,
        productEmoji: p.typeEmoji,
        brandName: p.brand,
        brandPrice: 0,
        productQty: qty,
        accessories: const [],
      );

  void _addToCart() {
    // setQtyForKey (not add): idempotent on the product key, so re-tapping + after
    // a ListView recycle — when this row's _open is fresh but the product is
    // already in the cart — sets the line instead of appending a duplicate.
    // Matches the grid card's add path (setQtyForKey) and _setQty.
    ref
        .read(smartCartProvider.notifier)
        .setQtyForKey(_cartLine(_qty * _unitMult));
  }

  /// Stepper change while the card is open (the product is already in the cart):
  /// update the local count AND mirror it to the cart via setQtyForKey, so the
  /// list card's stepper drives the real cart quantity — matching the grid card
  /// (was: setState-only, so qty changes were silently lost — W5).
  void _setQty(int n) {
    setState(() => _qty = max(1, n));
    ref.read(smartCartProvider.notifier).setQtyForKey(_cartLine(_qty * _unitMult));
  }

  /// Unit chip (בודד / ארגז / משטח). When the product is already in the cart
  /// the stepper is DERIVED from the cart (`cartQty ~/ _unitMult` in build), so
  /// a bare `setState(_unit = u)` left them disagreeing: 30 units → "1 ארגז"
  /// (20) on screen, and the next "−" silently wrote 20 to the cart (10 units
  /// lost). Now the switch converts: the cart is rounded UP to whole units of
  /// the new size (never loses quantity) and the stepper equals the cart.
  void _switchUnit(_Unit u) {
    if (u == _unit) return;
    final cartQty = ref
        .read(smartCartProvider)
        .where((l) => l.productKey == 'lip:${p.sku}')
        .fold<int>(0, (s, l) => s + l.productQty);
    setState(() => _unit = u);
    if (cartQty <= 0) return;
    final mult = _unitMult;
    _qty = max(1, (cartQty + mult - 1) ~/ mult);
    if (_qty * mult != cartQty) {
      ref
          .read(smartCartProvider.notifier)
          .setQtyForKey(_cartLine(_qty * mult));
    }
  }

  /// Cancel the selection — clears every line of this product and collapses
  /// the card back to its unselected (+) state.
  Future<void> _removeFromCart() async {
    final ok = await confirmDestructive(
      context,
      title: 'הסרה מהסל?',
      message: '"${p.nameHe}" יוסר מהסל.',
      confirmLabel: 'הסר',
    );
    if (!ok || !mounted) return;
    ref.read(smartCartProvider.notifier).setQtyForKey(_cartLine(0));
    setState(() => _open = false);
  }

  /// Cycle to the next product in the canonical family (handles identical-name
  /// duplicates as well as attribute variants).
  void _cycleFamily() {
    final sibs = widget.familySiblings;
    if (sibs.length < 2) return;
    final idx = sibs.indexWhere((q) => q.sku == p.sku);
    final next = sibs[(idx < 0 ? 0 : (idx + 1) % sibs.length)];
    if (next.sku == p.sku) return;
    final cb = widget.onCycle;
    if (cb != null) {
      cb(next);
    } else {
      setState(() => _localProduct = next);
    }
  }

  void _openSheet() {
    // Option א (per-row) — under the 🌳 smart-tree lens, the details button
    // opens the rich SmartProduct card for this product's fixture. Falls back
    // to the standard Lipskey sheet when not in smart-tree lens or unmapped.
    if (widget.smartLens) {
      // T6.3: route through the catalog repository (same const-derived helper).
      final sp = ref.read(catalogRepositoryProvider).smartProductForSku(p.sku);
      if (sp != null) {
        openSmartProductSheet(context, sp);
        return;
      }
    }
    showLipskeyProductSheet(context, p, widget.categoryProducts);
  }

  void _openImage() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => GestureDetector(
        onTap: () => Navigator.pop(context),
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4,
          child: Center(
            child: p.imageAsset != null
                ? productImage(p.imageAsset!, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        productImage(p.specImageAsset, fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Text(p.typeEmoji,
                                style: const TextStyle(fontSize: 96))))
                : productImage(p.specImageAsset, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Text(p.typeEmoji,
                        style: const TextStyle(fontSize: 96))),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final compact =
        ref.watch(catalogSettingsProvider.select((s) => s.compactMode));
    // Selected = product is in the cart → render the whole card as "pressed".
    // Use .select so only THIS row rebuilds when its own cart membership changes
    // (not on every cart change from unrelated products). Uses the currently
    // displayed product's SKU (p = _localProduct ?? widget.product).
    // Live cart qty for this product — mirrors the grid card
    // (LipskeyProductGridCard), whose single source of truth is the live cart.
    // .select so only THIS row rebuilds when its own cart qty changes.
    final cartQty = ref.watch(smartCartProvider.select((lines) => lines
        .where((l) => l.productKey == 'lip:${p.sku}')
        .fold<int>(0, (s, l) => s + l.productQty)));
    final inCart = cartQty > 0;
    _inCart = inCart; // cache for _image() helper which runs in the same frame
    // Drive the stepper's local qty from the live cart so a product already in
    // the cart (after a ListView recycle / re-entry / relaunch) shows its real
    // quantity — the + button only renders when NOT in cart, so it can never
    // reset an in-cart qty back to 1 (W-recycle overwrite).
    if (inCart) {
      // The cart can change behind this card (the product sheet adds singles,
      // the cart screen has its own +/−). When it is no longer a whole number
      // of the chosen unit, "1 ארגז" would hide the remainder and the next
      // "−" would write 20 over 25 (5 units lost). Fall back to «בודד» so the
      // stepper shows — and steps — the real quantity.
      if (cartQty % _unitMult != 0) _unit = _Unit.single;
      _qty = max(1, cartQty ~/ _unitMult);
    }
    final selected = inCart;
    final highlight = selected || _open;
    final surface = Theme.of(context).colorScheme.surface;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 3 : 6),
      constraints: BoxConstraints(minHeight: compact ? 104 : 138),
      decoration: BoxDecoration(
        color: selected
            ? Color.alphaBlend(_brand.withOpacity(0.07), surface)
            : surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight ? _brand : _line,
          width: highlight ? 1.5 : 0.8,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.07),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                  spreadRadius: 0,
                ),
              ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _image(),
                Expanded(child: _body()),
                _side(),
              ],
            ),
          ),
          if (_pickerKind != null && _pickerSiblings != null)
            _attrPicker(),
          if (_hPickerIndex != null && _pickerSiblings != null)
            _hierarchyPicker(),
        ],
      ),
    );
  }

  /// §21 hierarchy picker: shows distinct values at the open chip's level
  /// and tapping one swaps the rendered product to that sibling.
  Widget _hierarchyPicker() {
    final idx = _hPickerIndex!;
    final siblings = _pickerSiblings!;
    final title = _hPickerTitle ?? 'בחר ערך:';
    return _pickerShell(children: [
      _pickerLabel(title),
      const SizedBox(height: 6),
      _pickerRow(
        items: siblings,
        label: (s) {
          final qp = parseChips(s.nameHe).path;
          return idx < qp.length ? qp[idx] : s.sku;
        },
        isSelected: (s) => s.sku == p.sku,
        onTap: _selectFromPicker,
      ),
    ]);
  }

  Widget _attrPicker() {
    final siblings = _pickerSiblings!;
    final kind = _pickerKind!;

    // Color picker: deduplicate by base color, navigate with modifier-preservation.
    if (kind == AttrKind.color) {
      final bases = <String>[];
      final seenBases = <String>{};
      for (final s in siblings) {
        final b = _baseColor(s);
        if (b.isNotEmpty && seenBases.add(b)) bases.add(b);
      }
      return _pickerShell(children: [
        _pickerLabel('בחר צבע:'),
        const SizedBox(height: 6),
        _pickerRow(
          items: bases,
          label: (b) => b,
          isSelected: (b) => b == _baseColor(p),
          onTap: (b) => _selectBase(siblings, b),
        ),
      ]);
    }

    if (kind == AttrKind.type) {
      return _pickerShell(children: [
        _pickerLabel('בחר סוג:'),
        const SizedBox(height: 6),
        _pickerRow(
          items: siblings,
          label: (s) {
            final ct = _getCompoundType(s);
            return ct.isEmpty ? s.sku : ct;
          },
          isSelected: (s) => s.sku == p.sku,
          onTap: _selectFromPicker,
        ),
      ]);
    }

    final label = switch (kind) {
      AttrKind.size => 'מידה',
      AttrKind.colorMod => 'גימור',
      AttrKind.model => 'דגם',
      AttrKind.subtype => 'תת-סוג',
      AttrKind.color => 'צבע',
      AttrKind.type => 'סוג',
      AttrKind.material => 'חומר',
      AttrKind.pressure => 'לחץ',
      AttrKind.sdr => 'SDR',
      AttrKind.maker => 'יצרן',
    };
    // Dedupe by the displayed value so the same value isn't listed more than
    // once (e.g. 3 sibling products that all read "דו כיווני" → one option).
    final byVal = <String, LipskeyCatalogProduct>{};
    for (final s in siblings) {
      final v = _attrVal(s, kind);
      byVal.putIfAbsent(v.isEmpty ? s.sku : v, () => s);
    }
    final unique = byVal.values.toList();
    return _pickerShell(children: [
      _pickerLabel('בחר $label:'),
      const SizedBox(height: 6),
      _pickerRow(
        items: unique,
        label: (s) {
          final v = _attrVal(s, kind);
          return v.isEmpty ? s.sku : v;
        },
        isSelected: (s) => _attrVal(s, kind) == _attrVal(p, kind),
        onTap: _selectFromPicker,
      ),
    ]);
  }

  Widget _pickerShell({required List<Widget> children}) => Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: _line, width: 0.8)),
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      );

  Widget _pickerLabel(String text) => Text(
        text,
        style: TextStyle(color: _muted, fontSize: 11, fontWeight: FontWeight.w600),
      );

  Widget _pickerRow<T>({
    required List<T> items,
    required String Function(T) label,
    required bool Function(T) isSelected,
    required void Function(T) onTap,
  }) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in items)
              GestureDetector(
                onTap: () => onTap(item),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected(item)
                        ? _brand.withOpacity(0.12)
                        : Theme.of(context).colorScheme.onSurface.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected(item)
                          ? _brand
                          : Theme.of(context).colorScheme.outline.withOpacity(0.3),
                      width: isSelected(item) ? 1.5 : 1.0,
                    ),
                  ),
                  child: Text(
                    label(item),
                    style: TextStyle(
                      color: isSelected(item)
                          ? _brand
                          : Theme.of(context).colorScheme.onSurface,
                      fontSize: 12,
                      fontWeight: isSelected(item) ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  // ── image (tap = fullscreen) + ✓ in-cart badge ───────────────────────────
  Widget _image() {
    final sz = ref.watch(catalogSettingsProvider.select((s) => s.imageSize));
    final w = switch (sz) {
      CatalogImageSize.small => 64.0,
      CatalogImageSize.medium => 88.0,
      CatalogImageSize.large => 112.0,
    };
    final h = switch (sz) {
      CatalogImageSize.small => 60.0,
      CatalogImageSize.medium => 84.0,
      CatalogImageSize.large => 106.0,
    };
    return GestureDetector(
      onTap: _openImage,
      child: ClipRRect(
        borderRadius:
            const BorderRadius.horizontal(right: Radius.circular(14)),
        child: SizedBox(
          width: w,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                color: Theme.of(context).colorScheme.surface,
                alignment: Alignment.center,
                child: p.imageAsset != null
                    ? productImage(p.imageAsset!,
                        height: h,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Text(p.typeEmoji,
                            style: const TextStyle(fontSize: 36)))
                    : Text(p.typeEmoji,
                        style: const TextStyle(fontSize: 36)),
              ),
              if (_inCart)
                Positioned(
                  top: 0,
                  right: 0,
                  // Tap the badge to cancel the selection (remove from cart).
                  child: Semantics(
                    button: true,
                    label: 'הסר מהסל',
                    child: Tooltip(
                      message: 'הסר מהסל',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _removeFromCart,
                        // ≥48dp tap target; the 24dp badge keeps its exact
                        // original spot (6,6 from the corner).
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Padding(
                            padding: EdgeInsets.only(top: 6, right: 6),
                            child: Align(
                              alignment: Alignment.topRight,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: _teal,
                                child: Text('✓',
                                    style: TextStyle(
                                        color: Color(0xFF06251C),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ── body: card-tap = sheet · name words tappable · price · brand · sku ────
  Widget _body() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // line 1: category type + price — tapping this row opens the sheet
          GestureDetector(
            onTap: _openSheet,
            behavior: HitTestBehavior.opaque,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(_externalTitle(p),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.2)),
                ),
                const SizedBox(width: 8),
                CfgText('lipskey_products_screen.price_by_supplier_row',
                    'מחיר לפי ספק',
                    style: TextStyle(
                        color: _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // line 2: chips. Polyroll/חוליות/ליפסקי use the hierarchy breadcrumb
          // (§21); after gate 117 9/9 + the compound-type lookahead in
          // parseChips, Lipski products produce clean breadcrumbs too. AQUATEC
          // stays on the word-by-word extractor (its names lack structure).
          if (p.brand == kPolyrollBrand || p.brand == 'חוליות' || p.brand == 'ליפסקי')
            _HierarchyChips(
                product: p,
                onChipTap: _cycleHierarchy,
                openIndex: _hPickerIndex)
          else
            _NameWords(product: p, onAttrTap: _cycleAttr, openKind: _pickerKind),
          const SizedBox(height: 8),
          // brand + sku
          Row(
              children: [
                Text(
                    p.brand == 'AQUATEC'
                        ? '💧 AQUATEC'
                        : p.brand == kPolyrollBrand
                            ? '🔵 ${p.brand}'
                            : p.brand == 'חוליות'
                                ? '🟢 ${p.brand}'
                                : '🏭 ${p.brand}',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
                        fontSize: 10)),
                const SizedBox(width: 10),
                Semantics(
                  button: true,
                  label: 'העתק מק"ט',
                  child: Tooltip(
                    message: 'העתק מק"ט',
                    child: GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: p.sku));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: CfgText('lipskey_products_screen.sku_copied', 'מק"ט הועתק'),
                          duration: const Duration(seconds: 1),
                          behavior: SnackBarBehavior.floating,
                        ));
                      },
                      child: Text('#${p.sku}',
                          style: TextStyle(
                              color: _muted,
                              fontSize: 10,
                              fontFamily: 'monospace')),
                    ),
                  ),
                ),
                if (p.dims?['PN'] != null || p.dims?['SDR'] != null) ...[
                  const SizedBox(width: 10),
                  Text(
                      [
                        if (p.dims?['PN'] != null) 'PN${p.dims!['PN']}',
                        if (p.dims?['SDR'] != null) 'SDR${p.dims!['SDR']}',
                      ].join(' · '),
                      style: TextStyle(color: _muted, fontSize: 10)),
                ],
                if (widget.familySiblings.length > 1) ...[
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'החלף וריאנט',
                    child: Tooltip(
                      message: 'החלף וריאנט',
                      child: GestureDetector(
                        onTap: _cycleFamily,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0x22FF7A18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0x55FF7A18)),
                          ),
                          child: Text(
                            '${(widget.familySiblings.indexWhere((q) => q.sku == p.sku) + 1)}/${widget.familySiblings.length}',
                            style: const TextStyle(
                              color: Color(0xFFCC6614),
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
  }

  // ── side column: closed(+middle/details bottom) · open(units/qty/details) ─
  Widget _side() {
    return Container(
      width: 100,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: _line)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // top zone
          SizedBox(
            height: 34,
            child: Center(
                child: (_open || _inCart)
                    // scaleDown-only: unchanged when the 3 unit chips fit the
                    // 100px side column, shrinks a hair (never grows) rather
                    // than overflow when the label metrics run a few px wide.
                    ? FittedBox(fit: BoxFit.scaleDown, child: _unitToggle())
                    : const SizedBox()),
          ),
          // middle zone
          (_open || _inCart)
              ? FittedBox(fit: BoxFit.scaleDown, child: _stepper())
              : _plusBtn(),
          // bottom zone — details (opens sheet)
          GestureDetector(
            onTap: _openSheet,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .outline
                            .withOpacity(0.4)),
                  ),
                  alignment: Alignment.center,
                  child: Text(widget.smartLens ? '🌳' : 'ⓘ',
                      style: TextStyle(
                          color: widget.smartLens
                              ? const Color(0xFF0F766E)
                              : _muted,
                          fontSize: 10)),
                ),
                const SizedBox(width: 4),
                Text(widget.smartLens ? 'כרטיס חכם' : 'פרטים',
                    style: TextStyle(
                        color: widget.smartLens
                            ? const Color(0xFF0F766E)
                            : _muted,
                        fontSize: 10,
                        fontWeight: widget.smartLens
                            ? FontWeight.w700
                            : FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _plusBtn() {
    return Semantics(
      button: true,
      label: 'הוסף לסל',
      child: Tooltip(
        message: 'הוסף לסל',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            setState(() {
              _open = true;
              _qty = 1;
            });
            _addToCart();
          },
          // ≥48dp tap target around the 40dp visible button (a11y).
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: _brand, borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: const Text('+',
                    style: TextStyle(
                        color: Color(0xFF1A1200),
                        fontSize: 24,
                        fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _unitToggle() {
    Widget opt(String label, _Unit u, {required bool enabled}) {
      final sel = _unit == u;
      // Screen readers: a real button with its selected/disabled state (was a
      // bare GestureDetector → read as plain text, state invisible).
      return Semantics(
        button: true,
        selected: sel,
        enabled: enabled,
        label: 'יחידת מכירה: $label',
        // excludeSemantics drops the GestureDetector's own tap action, so the
        // node must carry it or a screen reader can't switch the unit.
        excludeSemantics: true,
        onTap: enabled ? () => _switchUnit(u) : null,
        child: GestureDetector(
        onTap: enabled ? () => _switchUnit(u) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          color: sel ? _brand : Colors.transparent,
          child: Text(label,
              style: TextStyle(
                  fontSize: 9,
                  color: sel
                      ? const Color(0xFF1A1200)
                      : (enabled ? _muted : const Color(0xFF44495A)),
                  fontWeight: sel ? FontWeight.w800 : FontWeight.w400)),
        ),
      ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          opt('בודד', _Unit.single, enabled: true),
          opt('ארגז', _Unit.pack, enabled: p.packQty != null),
          opt('משטח', _Unit.pallet, enabled: p.palletQty != null),
        ],
      ),
    );
  }

  Widget _stepper() {
    Widget btn(String s, VoidCallback onTap) {
      final label = s == '+' ? 'הוסף כמות' : 'הפחת כמות';
      return Semantics(
        button: true,
        label: label,
        child: Tooltip(
          message: label,
          child: GestureDetector(
            onTap: onTap,
            child: SizedBox(
              width: 28,
              height: 30,
              child: Center(
                  child: Text(s,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 17))),
            ),
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        border: Border.all(color: _brand),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn('−', () => _setQty(_qty - 1)),
          // Named for screen readers like the grid card's number («בחר כמות»);
          // min-width (not fixed) so a 4-digit quantity is never clipped.
          Semantics(
            button: true,
            label: 'בחר כמות',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => showQtyWheel(context, _qty, _setQty),
              child: Container(
                constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                child: Text('$_qty',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
              ),
            ),
          ),
          btn('+', () => _setQty(_qty + 1)),
        ],
      ),
    );
  }
}


/// Hebrew noise words / prepositions that shouldn't be clickable search links.
/// Bare measurement units belong here too: "ס\"מ" / "מ\"מ" / "מ׳" detach from
/// their number on whitespace-split and would otherwise float as green junk.
const Set<String> kSearchStopWords = {
  'עם', 'של', 'את', 'או', 'ל', 'ה', 'ו', 'ב', 'כ', 'מ', 'על', 'אל',
  'ללא', 'בלי', 'כמות', 'באריזה', 'במשטח', 'יח', 'יחידות',
  'ס"מ', 'מ"מ', 'מ׳', 'מס.',
};

/// Size / dimension token — these define compatibility ("what connects to
/// what"), so they ARE clickable (find every part of the same size).
/// Examples: DN50 · 3/4" · 1¼" · 110 · 130/50 · 50/40 · 45° · 90°.
bool isSizeToken(String w) {
  if (RegExp(r'^DN', caseSensitive: false).hasMatch(w)) return true;
  // A leading Ø (diameter symbol) is a noise prefix on inch sizes —
  // strip it and re-test so `Ø1/2"` is recognised the same as `1/2"`.
  final stripped = w.startsWith('Ø') ? w.substring(1) : w;
  // numbers, fractions, ratios, inch marks, degrees, with × / x / X /
  // - separators (capital X appears in PPR product names like `160X25X1/2"`).
  // A leading bare fraction glyph counts as numeric too, so `½"` (no leading
  // digit) is recognised the same as `parseSizeTokens` does — keeping the two
  // tokenizers in agreement (no chip the finder surfaces that the card's
  // word-classifier would treat as a plain link).
  return RegExp(r'^[\d¼½¾⅛⅜⅝⅞]+([./×xX\-"׳״⅛¼½¾⅜⅝⅞°]+[\d"׳״°]*)*[\"׳״°]?$')
          .hasMatch(stripped) &&
      RegExp(r'[\d¼½¾⅛⅜⅝⅞]').hasMatch(stripped);
}

/// A plain word is a meaningful tappable link if it isn't a stop-word, has
/// length ≥ 2, and isn't a number-bearing spec fragment (sizes are handled by
/// [isSizeToken]; other digit tokens like "2,4)" / "ו-3" / "L=50" are noise).
bool isLinkableWord(String w) {
  if (w.length < 2) return false;
  if (kSearchStopWords.contains(w)) return false;
  if (isSizeToken(w)) return false; // styled as a size chip instead
  if (RegExp(r'\d').hasMatch(w)) return false; // non-size digit fragment, not a link
  return true;
}

/// Kinds of attributes that are cyclable variants on a product card.
/// [colorMod] is the finish/modifier word of a compound colour (e.g. "מוברש"
/// from "ניקל מוברש") — shown as a separate chip from the base colour.
enum AttrKind { size, color, colorMod, model, subtype, type, material, pressure, sdr, maker }

/// PPR material grades — a critical chip for pipe systems (what the part is
/// made of). Shown as a 🧪 chip distinct from colour/model.
// PPR-only grades — NOT נחושת/פליז/PP (those are existing Lipskey color/subtype
// words; reclassifying them would change Lipskey chips).
const _kPprMaterials = {'PPR', 'PPRCT'};

/// Detect which attribute kind a word belongs to (or null for none).
AttrKind? _attrKindFor(String word) {
  if (isSizeToken(word)) return AttrKind.size;
  if (_kPprMaterials.contains(word)) return AttrKind.material;
  if (RegExp(r'^PN\d').hasMatch(word)) return AttrKind.pressure;
  if (RegExp(r'^SDR', caseSensitive: false).hasMatch(word)) return AttrKind.sdr;
  if (_kColorModifiers.contains(word)) return AttrKind.colorMod;
  if (kLipskeyColors.contains(word)) return AttrKind.color;
  if (kLipskeyModels.contains(word)) return AttrKind.model;
  if (kLipskeySubtypes.contains(word)) return AttrKind.subtype;
  return null;
}

/// Drop every word that belongs to [kind] from a name. What remains is the
/// "frame" — the part of the name that should match between siblings.
/// Uses per-kind sub-word sets so that modifier words like "מוברש" (part of
/// "זהב מוברש" or "ניקל מוברש") are also stripped, giving consistent frames.
String _stripWordsOfKind(String name, AttrKind kind) {
  var result = name;
  // Strip multi-word subtype/color entries first (e.g. "דו כיווני", "ניקל מוברש").
  if (kind == AttrKind.subtype) {
    for (final s in kLipskeySubtypes) {
      if (s.contains(' ')) result = result.replaceAll(s, ' ');
    }
  } else if (kind == AttrKind.color) {
    for (final c in kLipskeyColors) {
      if (c.contains(' ')) result = result.replaceAll(c, ' ');
    }
  }
  final Set<String> wordSet = switch (kind) {
    AttrKind.color => _kColorWords,
    AttrKind.colorMod => _kColorModifiers,
    AttrKind.model => _kModelWords,
    AttrKind.subtype => _kSubtypeWords,
    AttrKind.size => const {},
    AttrKind.type => <String>{for (final v in kLipskeyTypes) v},
    AttrKind.material => _kPprMaterials,
    AttrKind.pressure => const {},
    AttrKind.sdr => const {},
    AttrKind.maker => const {},
  };
  return result
      .split(RegExp(r'\s+'))
      .where((w) =>
          w.isNotEmpty &&
          (kind == AttrKind.size
              ? !isSizeToken(w)
              : (kind == AttrKind.pressure || kind == AttrKind.sdr)
                  ? _attrKindFor(w) != kind
                  : !wordSet.contains(w)))
      .join(' ')
      .trim();
}

/// All individual words that appear in any attribute-value entry (including
/// sub-words of multi-word entries such as "מוברש" from "ניקל מוברש").
/// Used by [productListDedupeKey] so that "שחור מט" and "שחור" collapse to the
/// same frame (both "מט" and "שחור" are stripped).
final _kAttrWordSet = <String>{
  for (final v in [...kLipskeyColors, ...kLipskeyModels, ...kLipskeySubtypes])
    ...v.split(RegExp(r'\s+')).where((w) => w.length >= 2),
};

// Per-kind sub-word sets — used by _stripWordsOfKind to strip ALL sub-words
// of a multi-word entry (e.g. "מוברש" from "ניקל מוברש") so that frames
// match across all color variants of a product family.
final _kColorWords = <String>{
  for (final v in kLipskeyColors) ...v.split(RegExp(r'\s+')).where((w) => w.length >= 2),
};

/// Finish/modifier words that appear as the second word in compound color entries.
/// These are treated as a separate dimension from the base color.
const _kColorModifiers = {'מוברש', 'מט'};
final _kModelWords = <String>{
  for (final v in kLipskeyModels) ...v.split(RegExp(r'\s+')).where((w) => w.length >= 2),
};
final _kSubtypeWords = <String>{
  for (final v in kLipskeySubtypes) ...v.split(RegExp(r'\s+')).where((w) => w.length >= 2),
};

/// Deduplication key for the product list view.  Two products get the same key
/// when they are variants of each other (same product, different attribute
/// values such as colour/size/model).
///
/// Intentionally does NOT include catalog page, pack qty or pallet qty —
/// variant products are sometimes printed on different catalogue pages.
String productListDedupeKey(LipskeyCatalogProduct p) {
  // Material (PPR/PPRCT) is a variant dimension like size — collapse it so the
  // faser pipe shows once (PPR), with the material chip switching to PPRCT.
  final stripped = p.nameHe
      .split(RegExp(r'\s+'))
      .where((w) =>
          w.isNotEmpty &&
          !isSizeToken(w) &&
          !_kAttrWordSet.contains(w) &&
          !_kPprMaterials.contains(w))
      .join(' ');
  return '${p.brand}||${p.categoryHe}||$stripped';
}

/// Find sibling products for a given attribute kind.
///
/// Model is top-level (chip 1): any product in the same category with a
/// different model word qualifies — no frame matching needed.
///
/// Color / colorMod / subtype / size are frame-based (chip 2+): the frame
/// (name minus words of [kind]) must match so that only same-type/same-model
/// variants appear in the picker.
/// Manufacturer (יצרן) of a Polyroll product — e.g. Heliroma / Aquatherm.
/// Stored in dims (not the name), so the maker chip is synthetic.
String _makerOf(LipskeyCatalogProduct p) =>
    (p.dims?['יצרן'] as String?)?.trim() ?? '';

/// Nominal bore (dn) used to match the same product across manufacturers.
String _nominalBore(LipskeyCatalogProduct p) {
  final d = p.dims;
  final raw = (d?['dn נומינלי'] ?? d?['קוטר חיצוני'] ?? d?['de קוטר חיצוני'])
      ?.toString();
  final src = raw ?? p.nameHe;
  return RegExp(r'\d+(?:\.\d+)?').firstMatch(src)?.group(0) ?? '';
}

/// Spec signature identical for the same product from different manufacturers,
/// so the maker picker pairs e.g. the Heliroma and Aquatherm faser 20×2.8.
String _makerSignature(LipskeyCatalogProduct p) =>
    '${p.categoryHe}|${_getCompoundType(p)}|${_nominalBore(p)}'
    '|${p.dims?['PN'] ?? ''}|${p.dims?['SDR'] ?? ''}';

List<LipskeyCatalogProduct> findAttrSiblings(
  LipskeyCatalogProduct p,
  String word,
  AttrKind kind,
) {
  // Manufacturer: same spec from a different maker (cross-line, cross-category).
  if (kind == AttrKind.maker) {
    final sig = _makerSignature(p);
    final seen = <String>{};
    final res = <LipskeyCatalogProduct>[];
    // stage-3.1 — follows the ACTIVE catalog source (v2-aware).
    for (final q in resolvedCatalogProducts) {
      if (q.brand != kPolyrollBrand || _makerSignature(q) != sig) continue;
      final m = _makerOf(q);
      if (m.isEmpty || !seen.add(m)) continue;
      res.add(q);
    }
    return res.length <= 1 ? [p] : res;
  }
  // PPR: every chip is a pickable dimension. Scope = whole brand within the
  // same product type, so the picker offers the real alternatives — material
  // (PPR/PPRCT), line/subtype (פייזר ↔ אספקת מים), size, etc. — even across the
  // separate per-line categories.
  if (p.brand == kPolyrollBrand) {
    final pType = _getCompoundType(p);
    // Size is a within-line dimension: a faser pipe's size variants are the
    // other faser sizes — never another line's (drainage 160/200…). Restrict
    // it to the same category so the picker isn't flooded with every pipe
    // size in the brand. Material/subtype stay cross-line so the picker can
    // still switch PPR↔PPRCT or faser↔supply.
    final sameLineOnly = kind == AttrKind.size;
    final seen = <String>{};
    final res = <LipskeyCatalogProduct>[];
    for (final q in resolvedCatalogProducts) {
      if (q.brand != kPolyrollBrand || _getCompoundType(q) != pType) continue;
      if (sameLineOnly && q.categoryHe != p.categoryHe) continue;
      final v = q.nameHe
          .split(RegExp(r'\s+'))
          .where((w) => _attrKindFor(w) == kind)
          .join(' ');
      if (v.isEmpty || !seen.add(v)) continue;
      res.add(q);
    }
    return res.length <= 1 ? [p] : res;
  }
  if (kind == AttrKind.model) {
    // Category-wide: one representative per distinct model word.
    final seen = <String>{};
    final result = <LipskeyCatalogProduct>[];
    for (final q in resolvedCatalogProducts) {
      if (q.categoryHe != p.categoryHe) continue;
      final modelWord = q.nameHe
          .split(RegExp(r'\s+'))
          .firstWhere((w) => _attrKindFor(w) == AttrKind.model,
              orElse: () => '');
      if (modelWord.isEmpty) continue;
      if (seen.add(modelWord)) result.add(q);
    }
    return result.length <= 1 ? [p] : result;
  }

  final pFrame = _stripWordsOfKind(p.nameHe, kind);
  if (pFrame.length < 2) return [p];
  return resolvedCatalogProducts.where((q) {
    if (q.categoryHe != p.categoryHe) return false;
    if (_stripWordsOfKind(q.nameHe, kind) != pFrame) return false;
    if (kind == AttrKind.colorMod) return true;
    return q.nameHe
        .split(RegExp(r'\s+'))
        .any((w) => _attrKindFor(w) == kind);
  }).toList();
}

/// Compound type of a product.
/// Multi-word kLipskeyTypes entries (e.g. "מוט מגבת") are matched first via
/// substring. Single-word entries follow the "type + next unclassified word"
/// heuristic (e.g. "ברז" + "נשלף" → "ברז נשלף").
String _getCompoundType(LipskeyCatalogProduct p) {
  final name = p.nameHe;
  final words = name.split(RegExp(r'\s+'));

  // Multi-word types — longest match first.
  final multiWord = kLipskeyTypes.where((t) => t.contains(' ')).toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final t in multiWord) {
    if (name.contains(t)) return t;
  }

  // Single-word types + optional trailing qualifier.
  for (final typeWord in kLipskeyTypes) {
    if (typeWord.contains(' ')) continue;
    final idx = words.indexOf(typeWord);
    if (idx < 0) continue;
    if (idx + 1 >= words.length) return typeWord;
    final next = words[idx + 1];
    if (_attrKindFor(next) != null) return typeWord;
    if (_kColorModifiers.contains(next)) return typeWord;
    if (next.length > 2 && (next.startsWith('ל') || next.startsWith('ב'))) return typeWord;
    return '$typeWord $next';
  }
  return '';
}

/// External-card title. PPR/PPRCT is shown as a chip (not in the title), so for
/// Polyroll we strip it from the תיאור/categoryHe fallback (e.g. "מצמדים PPR" →
/// "מצמדים"). The internal sheet keeps it in the full name.
String _externalTitle(LipskeyCatalogProduct p) {
  if (p.brand == kPolyrollBrand) {
    // Per §21: title = the singular type noun (`ברך`/`מסעף`/…). Drill-down
    // qualifiers live in the chip breadcrumb instead.
    final type = parseChips(p.nameHe).type;
    if (type != null) return type;
  }
  final t = (p.dims?['תיאור'] as String?) ?? p.categoryHe;
  if (p.brand != kPolyrollBrand) return t;
  return t
      .replaceAll(RegExp(r'\bPPRCT\b|\bPPR\b'), '')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
}

/// First kLipskeyTypes word as it appears in the name (left-to-right) — the real
/// leading product type, unlike _getCompoundType which scans kLipskeyTypes in
/// list-order and can grab a secondary word (רקורד/מצרה) in PPR fitting names.
String _leadingType(LipskeyCatalogProduct p) {
  for (final w in p.nameHe.split(RegExp(r'\s+'))) {
    if (kLipskeyTypes.contains(w)) return w;
  }
  return _getCompoundType(p);
}

/// Type siblings: one representative per distinct compound type in the same
/// category. Type is the top-level dimension — no frame restriction needed.
List<LipskeyCatalogProduct> findTypeSiblings(LipskeyCatalogProduct p) {
  final compound = _getCompoundType(p);
  if (compound.isEmpty) return [p];
  // Same category only — no cross-product (pipe→valve→drill). For PPR, key by
  // the LEADING type word (not _getCompoundType, which matches whichever
  // kLipskeyTypes word comes first in list-order and so fragments e.g. "מתאם …
  // רקורד" into fake types). This keeps real splits (collar↔flange) but collapses
  // duplicates.
  final ppr = p.brand == kPolyrollBrand;
  String keyOf(LipskeyCatalogProduct q) => ppr ? _leadingType(q) : _getCompoundType(q);
  final byCompound = <String, LipskeyCatalogProduct>{};
  byCompound[keyOf(p)] = p;
  for (final q in resolvedCatalogProducts) {
    if (q.categoryHe != p.categoryHe) continue;
    final qc = keyOf(q);
    if (qc.isEmpty) continue;
    if (!byCompound.containsKey(qc)) byCompound[qc] = q;
  }
  if (byCompound.length <= 1) return [p];
  return byCompound.values.toList();
}

// ── name split into tappable chips: attribute chips (orange) + words (teal) ─
class _NameWords extends StatelessWidget {
  const _NameWords({required this.product, this.onAttrTap, this.openKind});
  final LipskeyCatalogProduct product;
  /// Tap handler for any attribute chip. Receives the clicked word and its
  /// kind so the card can cycle to the next sibling for that attribute.
  final void Function(String word, AttrKind kind)? onAttrTap;
  /// The attribute kind whose picker is currently open — that chip gets orange styling.
  final AttrKind? openKind;

  @override
  Widget build(BuildContext context) {
    // Strip wrapping punctuation so "(סיפון)" → "סיפון" instead of a green
    // pill carrying the parens; drop fragments that become empty.
    final words = product.nameHe
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'^[(\[*,]+|[)\]*,]+$'), ''))
        .where((w) => w.isNotEmpty)
        .toList();
    final compound = _getCompoundType(product);
    final typeWords = compound.isNotEmpty
        ? compound.split(RegExp(r'\s+')).toSet()
        : <String>{};

    // Multi-word subtypes for two-word chip detection (e.g. "דו כיווני").
    final multiSubtypes = kLipskeySubtypes.where((s) => s.contains(' ')).toSet();

    final chips = <Widget>[];
    final seen = <String>{}; // dedupe repeated chips (e.g. "לחץ"/"יציאה"/"+")
    bool compoundEmitted = false;
    int? afterSubtypeIdx; // where to slot the maker chip — right after פייזר
    int i = 0;

    while (i < words.length) {
      final w = words[i];

      // ── Compound type — emit ONCE as a single chip ──────────────────────
      if (typeWords.contains(w)) {
        if (!compoundEmitted && compound.isNotEmpty) {
          compoundEmitted = true;
          chips.add(_AttrChip(
            word: compound,
            kind: AttrKind.type,
            product: product,
            onTap: onAttrTap,
            isOpen: openKind == AttrKind.type,
          ));
        }
        // Skip all words that belong to this compound.
        i++;
        continue;
      }

      // ── Two-word subtype (e.g. "דו כיווני") ──────────────────────────────
      if (i + 1 < words.length) {
        final two = '$w ${words[i + 1]}';
        if (multiSubtypes.contains(two)) {
          if (seen.add(two)) {
            chips.add(_AttrChip(
              word: two,
              kind: AttrKind.subtype,
              product: product,
              onTap: onAttrTap,
              isOpen: openKind == AttrKind.subtype,
            ));
            afterSubtypeIdx = chips.length;
          }
          i += 2;
          continue;
        }
      }

      // ── Multi-word size token — `200 ס"מ` / `300 מ׳` / `40 מ"מ` ─────────
      // Card used to split by whitespace and lose the unit suffix, so the
      // chip read `200` while the finder filter read `200 ס"מ` (P17). Look
      // ahead: if joining `w` with the next word produces a finder size
      // token, emit ONE chip and skip the consumed pair.
      if (i + 1 < words.length) {
        final two = '$w ${words[i + 1]}';
        final twoTokens = parseSizeTokens(two);
        // Only collapse if the joined form yields exactly one size token AND
        // that token spans the unit suffix (i.e. `w` alone wouldn't have
        // produced it). Guards against accidental merges like `25 שנים`.
        if (twoTokens.length == 1 &&
            twoTokens.first.label.endsWith(words[i + 1])) {
          final label = twoTokens.first.label;
          if (seen.add(label)) {
            chips.add(_AttrChip(
              word: label,
              kind: AttrKind.size,
              product: product,
              onTap: onAttrTap,
              isOpen: openKind == AttrKind.size,
            ));
          }
          i += 2;
          continue;
        }
      }

      // ── Single-word attribute chip ───────────────────────────────────────
      final kind = _attrKindFor(w);
      // Cross-inch like `1/2"×3/8"` (a reducing tee) is one word that yields
      // TWO finder tokens (`½"` + `3/8"`). Mirror that on the card so the
      // user can filter by either dim — emit a chip per token.
      if (kind == AttrKind.size) {
        final tokens = parseSizeTokens(w);
        if (tokens.length > 1) {
          for (final t in tokens) {
            if (seen.add(t.label)) {
              chips.add(_AttrChip(
                word: t.label,
                kind: AttrKind.size,
                product: product,
                onTap: onAttrTap,
                isOpen: openKind == AttrKind.size,
              ));
            }
          }
          i++;
          continue;
        }
      }
      if (!seen.add(w)) {
        i++; // already shown this chip on this card — skip the duplicate
        continue;
      }
      if (kind != null) {
        chips.add(_AttrChip(
          word: w,
          kind: kind,
          product: product,
          onTap: onAttrTap,
          isOpen: openKind == kind,
        ));
        if (kind == AttrKind.subtype) afterSubtypeIdx = chips.length;
      } else if (isLinkableWord(w)) {
        chips.add(GestureDetector(
          onTap: () => LipskeyProductsScreen.openWordSearch(context, w),
          child: Text(w,
              style: const TextStyle(
                  color: Color(0xFF3DD9B0),
                  fontSize: 12,
                  height: 1.3,
                  decoration: TextDecoration.underline,
                  decorationColor: Color(0x552A5E52))),
        ));
      } else {
        chips.add(Text(w,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                fontSize: 12,
                height: 1.3)));
      }
      i++;
    }

    // Manufacturer chip — synthetic (value from dims, not the name). Slots right
    // after the subtype (פייזר) chip; falls back to the end if there is none.
    final maker = _makerOf(product);
    if (maker.isNotEmpty) {
      final makerChip = _AttrChip(
        word: maker,
        kind: AttrKind.maker,
        product: product,
        onTap: onAttrTap,
        isOpen: openKind == AttrKind.maker,
      );
      if (afterSubtypeIdx != null && afterSubtypeIdx <= chips.length) {
        chips.insert(afterSubtypeIdx, makerChip);
      } else {
        chips.add(makerChip);
      }
    }

    // Diameter from dims (e.g. DN110) — informational gray chip. Many fittings
    // (elbows, seals, covers) carry their bore ONLY in dims, never in the name,
    // so without this the finder's DN size axis is invisible on the card and the
    // collapsed size variants (cycled via the "N/M" family badge) look
    // identical. Sourced from tokensFromDims so the label matches the finder
    // size chip verbatim. We add each dims DN whose label isn't already one of
    // the name's own size chips — this mirrors the finder exactly (which also
    // shows e.g. BOTH `4"` from the name AND `DN110` from dims) while never
    // duplicating a DN the name already states. (An angle like `90°` is a size
    // token but not a diameter, so an elbow still gets its dims DN chip.)
    if (product.dims != null) {
      final nameSizeLabels = product.nameHe
          .split(RegExp(r'\s+'))
          .where(isSizeToken)
          .expand((w) => parseSizeTokens(w).map((t) => t.label))
          .toSet();
      for (final t in tokensFromDims(product.dims!)) {
        if (t.family == SizeFamily.dnDiameter &&
            !nameSizeLabels.contains(t.label)) {
          chips.add(_grayInfoChip(t.label));
        }
      }
    }

    // Length — informational gray chip (e.g. "4 מ׳"), never pickable.
    final length = product.dims?['אורך'] as String?;
    if (length != null && length.isNotEmpty) {
      chips.add(_grayInfoChip(length));
    }

    return Wrap(
      spacing: 4,
      runSpacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: chips,
    );
  }
}

/// A small, non-pickable informational chip (gray) — used for the dims-derived
/// diameter (DN) and the length, neither of which is a tappable variant axis.
Widget _grayInfoChip(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0x10888888),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0x30888888), width: 0.9),
      ),
      child: Text(text,
          textDirection: chipLabelDirection(text),
          style: const TextStyle(
              color: Color(0xFF909090),
              fontSize: 12,
              fontWeight: FontWeight.w600)),
    );

/// One attribute chip in the product name.
/// • Has siblings → orange border; shows `word · N` where N = picker option count.
/// • No siblings  → gray border; shows just `word`.
/// Tapping an orange chip opens the inline picker for that dimension.
/// PPR hierarchy chips per protocol §21: renders the parseChips path
/// (connection ‹ shape ‹ feature ‹ thread ‹ size) as a breadcrumb. Replaces
/// `_NameWords` for Polyroll products only; Lipskey keeps `_NameWords`.
/// Tapping a chip calls [onChipTap] with the chip's path index.
/// Display-only cleanup for a chip word: strips a wrapping parenthesis so a
/// verbatim catalog finish like "(ציפוי כרום - ללא ידית)" reads as a clean
/// breadcrumb chip. nameHe stays verbatim (R8) and the raw path is unchanged
/// for the faceted-filter matching — this only affects the rendered label.
String _chipDisplayLabel(String word) {
  var w = word.trim();
  if (w.startsWith('(') && w.endsWith(')')) {
    w = w.substring(1, w.length - 1).trim();
  }
  return w;
}

/// Bare unit/noise tokens that are classified (so they don't become parser
/// leftover) but add nothing as a breadcrumb chip — hidden from display only.
bool _isNoiseChip(String word) {
  const noise = {'מ"מ', 'מ”מ', 'mm'};
  return noise.contains(word.trim());
}

class _HierarchyChips extends StatelessWidget {
  const _HierarchyChips({required this.product, this.onChipTap, this.openIndex});
  final LipskeyCatalogProduct product;
  final void Function(int chipIndex)? onChipTap;
  final int? openIndex;

  @override
  Widget build(BuildContext context) {
    final chips = parseChips(product.nameHe);
    final rawPath = chips.path;
    // Render with the ORIGINAL index preserved (so a tap maps back to the
    // right faceted-filter level), but skip noise chips (bare unit tokens like
    // מ"מ) and clean wrapping parens for display.
    final shown = <MapEntry<int, String>>[];
    for (var i = 0; i < rawPath.length; i++) {
      if (_isNoiseChip(rawPath[i])) continue;
      shown.add(MapEntry(i, _chipDisplayLabel(rawPath[i])));
    }
    if (shown.isEmpty) return const SizedBox.shrink();
    // Dims-derived DN — only when the breadcrumb carries NO size of its own.
    // Hierarchy products usually expose their size in the name (PPR `20`,
    // חוליות `32`), but covers/risers/grates (e.g. הגבהה/מכסה/רשת) carry their
    // bore ONLY in dims, so without this their card shows no size at all while
    // the finder filters them by DN. Gated on "no path size" so a PPR valve
    // (whose name already states the OD) never gets a second, possibly
    // less-reliable, dims-DN chip. Sourced from tokensFromDims → matches the
    // finder chip verbatim.
    final pathHasSize =
        rawPath.any((seg) => seg.split(RegExp(r'\s+')).any(isSizeToken));
    final dnInfoChips = (!pathHasSize && product.dims != null)
        ? tokensFromDims(product.dims!)
            .where((t) => t.family == SizeFamily.dnDiameter)
            .map((t) => t.label)
            .toList()
        : const <String>[];
    // §21.C — each chip is stacked: tiny grey label on top (חיבור / צורה /
    // תכונה / תבריג / מידה) + the value pill below. The label makes the
    // hierarchy visible at a glance — primary (חיבור) reads first in RTL,
    // מידה reads last — and the separator stays at pill-level so the
    // breadcrumb still flows.
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        for (var j = 0; j < shown.length; j++) ...[
          if (j > 0)
            const Padding(
              padding: EdgeInsets.only(left: 2, right: 2, bottom: 4),
              child: Text('‹',
                  style: TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 13,
                      fontWeight: FontWeight.w700)),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                chips.levelLabelOf(shown[j].key),
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 2),
              _HierarchyChipPill(
                word: shown[j].value,
                isOpen: shown[j].key == openIndex,
                onTap: onChipTap == null ? null : () => onChipTap!(shown[j].key),
              ),
            ],
          ),
        ],
        // Informational dims-DN (covers/risers with no name size) — a stacked
        // "מידה" label + gray pill, non-tappable (not a navigable level).
        for (final dn in dnInfoChips)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CfgText(
                'lipskey_products_screen.size_label',
                'מידה',
                style: TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 2),
              _grayInfoChip(dn),
            ],
          ),
      ],
    );
  }
}

class _HierarchyChipPill extends StatelessWidget {
  const _HierarchyChipPill(
      {required this.word, this.onTap, this.isOpen = false});
  final String word;
  final VoidCallback? onTap;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final isSize = RegExp(r'^["”]?\d|^\d').hasMatch(word);
    final bg = isOpen
        ? BsTokens.brand
        : (isSize ? BsTokens.brand : const Color(0xFFF1F1F4));
    final fg = (isOpen || isSize) ? bsOnAccent(context) : const Color(0xFF1C1C1E);
    final border = isOpen
        ? BsTokens.brand
        : (isSize
            ? BsTokens.brand
            : const Color(0xFFE0E0E5));
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: border, width: 1),
        ),
        child: Text(
          word,
          textDirection: word.contains(RegExp(r'\d')) ? TextDirection.ltr : null,
          style: TextStyle(
            color: fg,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _AttrChip extends StatelessWidget {
  const _AttrChip({
    required this.word,
    required this.kind,
    required this.product,
    required this.onTap,
    this.isOpen = false,
  });
  final String word;
  final AttrKind kind;
  final LipskeyCatalogProduct product;
  final void Function(String word, AttrKind kind)? onTap;
  final bool isOpen;

  static const _orange = BsTokens.brand;

  /// Number of choices shown in the picker for [kind].
  /// Color picker deduplicates by base colour, so count distinct bases.
  int _pickerCount(List<LipskeyCatalogProduct> siblings) {
    if (kind == AttrKind.color) {
      return siblings
          .map((s) => s.nameHe
              .split(RegExp(r'\s+'))
              .where((w) => _kColorWords.contains(w) && !_kColorModifiers.contains(w))
              .join(' '))
          .where((b) => b.isNotEmpty)
          .toSet()
          .length;
    }
    return siblings.length;
  }

  @override
  Widget build(BuildContext context) {
    final siblings = onTap != null
        ? (kind == AttrKind.type
            ? findTypeSiblings(product)
            : findAttrSiblings(product, word, kind))
        : <LipskeyCatalogProduct>[];
    final count = _pickerCount(siblings);
    final hasSiblings = count > 1;

    final Color bgColor;
    final Color borderColor;
    final Color textColor;
    if (isOpen) {
      bgColor = const Color(0x33FF7A18);
      borderColor = _orange.withOpacity(0.75);
      textColor = _orange;
    } else if (hasSiblings) {
      bgColor = const Color(0x10888888);   // gray fill, orange border
      borderColor = const Color(0xAAFF7A18);
      textColor = _orange;
    } else {
      bgColor = const Color(0x10888888);
      borderColor = const Color(0x30888888);
      textColor = const Color(0xFF909090);
    }
    return GestureDetector(
      onTap: hasSiblings ? () => onTap!(word, kind) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: borderColor,
            width: hasSiblings ? 1.2 : 0.9,
          ),
        ),
        // Editable chips (have siblings) carry a ▾ cue so a layman sees they
        // can be tapped to change that dimension.
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              // Card and finder share one display function so the chip on the
              // product card and the chip in the filter row always read the
              // same canonical form for the same physical size (P9, P12).
              kind == AttrKind.size ? displaySizeLabel(word) : word,
              // LTR for digit-bearing labels — shared with the finder filter
              // chip via chipLabelDirection so the two paths stay in sync.
              textDirection: chipLabelDirection(word),
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (hasSiblings) ...[
              const SizedBox(width: 1),
              Icon(Icons.expand_more, size: 13, color: textColor),
            ],
          ],
        ),
      ),
    );
  }
}

/// Strip size tokens from a product name to get its "base name" (the model
/// without dimensions). Used to find sibling products at different sizes.
String _stripSizeTokens(String name) {
  return name
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !isSizeToken(w))
      .join(' ')
      .trim();
}

/// Same-model siblings at different sizes. Two products are siblings when they
/// share the same category and the same name with size tokens removed.
/// Returns [p] alone when [p] has no size token (so we don't invent siblings
/// out of unrelated same-named products).
List<LipskeyCatalogProduct> findSizeSiblings(LipskeyCatalogProduct p) {
  final base = _stripSizeTokens(p.nameHe);
  if (base.length < 3) return [p];
  if (base == p.nameHe) return [p]; // no size token in name → no variants
  return kLipskeyCatalog
      .where((q) => q.categoryHe == p.categoryHe && _stripSizeTokens(q.nameHe) == base)
      .toList();
}

