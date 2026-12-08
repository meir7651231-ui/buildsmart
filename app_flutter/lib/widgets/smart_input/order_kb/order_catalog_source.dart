// ORDER KEYBOARD — adapts the app's real catalog (kCatalogProducts: Lipskey ·
// Polyroll · Huliot) to [OrderItem]s. Price is the app's category estimate
// (priceFor) until StoreRepo prices go live; stock is unknown here (null), so
// the over-stock guard only fires where a store feed supplies it.
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/data/polyroll_catalog.dart';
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

/// The whole app catalog as an [OrderCatalog] (built once, lazily).
OrderCatalog appOrderCatalog() =>
    _cached ??= OrderCatalog([for (final p in kCatalogProducts) orderItemFromCatalog(p)]);
