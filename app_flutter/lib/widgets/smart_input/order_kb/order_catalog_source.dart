// ORDER KEYBOARD — adapts the app's real catalog (resolvedCatalogProducts — the
// sanctioned source: Lipskey · Polyroll · Huliot, or the company catalog when
// active) to [OrderItem]s. Price is the app's category estimate
// (priceFor) until StoreRepo prices go live; stock is unknown here (null), so
// the over-stock guard only fires where a store feed supplies it.
import 'package:buildsmart/data/catalog_source.dart' show resolvedCatalogProducts;
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/data/related_info.dart';

import 'order_engine.dart';

OrderItem orderItemFromCatalog(LipskeyCatalogProduct p) => OrderItem(
      sku: p.sku,
      name: p.nameHe,
      emoji: p.categoryEmoji,
      brand: p.brand,
      price: priceFor(p),
      pallet: (p.qtyPallet ?? 0) > 0 ? p.qtyPallet : null,
      pack: (p.qtyPack ?? 0) > 0 ? p.qtyPack : null,
    );

OrderCatalog? _cached;
List<LipskeyCatalogProduct>? _cachedFrom;

/// The app catalog as an [OrderCatalog]; rebuilt only when the resolved source
/// list changes (e.g. a company catalog becomes active).
OrderCatalog appOrderCatalog() {
  final src = resolvedCatalogProducts;
  if (_cached == null || !identical(src, _cachedFrom)) {
    _cachedFrom = src;
    _cached = OrderCatalog([for (final p in src) orderItemFromCatalog(p)]);
  }
  return _cached!;
}
