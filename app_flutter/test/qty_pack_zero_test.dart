// qty_pack = 0 (nightly 2026-11-30).
//
// BUG: a company-catalog CSV row with `כמות באריזה` = 0 (or negative) parsed
// fine (`int.tryParse('0')` is a number), so the product reached the catalog
// with qtyPack 0. The products row then ENABLED the 'ארגז' unit, the cart line
// became `qty × 0` and the next build ran `cartQty ~/ _unitMult` → integer
// division by zero (the row threw). A negative size negated the cart qty.
//
// FIX: (1) the importer rejects a non-positive pack/pallet size with a row error
// (atomic — nothing commits); (2) the model's `packQty`/`palletQty`/`saleUnits`
// treat a non-positive size as "no such unit" (defence for any other source —
// authored docs, old data), and every unit multiplier reads those getters.
import 'dart:io';

import 'package:buildsmart/data/company_catalog_import.dart';
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

LipskeyCatalogProduct _p({int? pack, int? pallet}) => LipskeyCatalogProduct(
      sku: 'Z-1',
      nameHe: 'מוצר',
      nameEn: 'Product',
      qtyPack: pack,
      qtyPallet: pallet,
      categoryHe: 'אביזרים',
      categoryEn: 'Accessories',
      categoryEmoji: '🔧',
      page: 1,
    );

void main() {
  group('company CSV import — pack/pallet size must be > 0', () {
    test('0 and negative sizes are row errors that block the commit', () {
      final r = parseCompanyCatalogCsv(
        'מק"ט,שם המוצר,קטגוריה,כמות באריזה,כמות במשטח\n'
        'A-1,כיור,כיורים,12,240\n' // line 2 — fine
        'A-2,ארון,ארונות,0,\n' // line 3 — zero pack
        'A-3,מראה,אביזרים,,-5\n', // line 4 — negative pallet
      );
      final byRow = {for (final e in r.errors) e.row: e.messageHe};
      expect(byRow[3], contains('כמות באריזה חייב להיות גדול מ-0'));
      expect(byRow[4], contains('כמות במשטח חייב להיות גדול מ-0'));
      expect(byRow.containsKey(2), isFalse);
      expect(r.valid.length, 1);
      expect(r.canCommit, isFalse);
    });
  });

  group('LipskeyCatalogProduct — non-positive sizes are "no such unit"', () {
    test('qtyPack 0 → no ארגז unit, no packQty', () {
      final p = _p(pack: 0, pallet: 0);
      expect(p.packQty, isNull);
      expect(p.palletQty, isNull);
      expect(p.saleUnits, {'בודד': 1});
    });

    test('negative sizes are dropped too', () {
      final p = _p(pack: -3, pallet: -1);
      expect(p.saleUnits, {'בודד': 1});
    });

    test('positive sizes are unchanged', () {
      final p = _p(pack: 20, pallet: 400);
      expect(p.packQty, 20);
      expect(p.palletQty, 400);
      expect(p.saleUnits, {'בודד': 1, 'ארגז': 20, 'משטח': 400});
    });
  });

  test('unit multipliers + unit toggles read the guarded getters', () {
    for (final path in [
      'lib/screens/lipskey_products_screen.dart',
      'lib/screens/lipskey_product_sheet.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(RegExp(r'_Unit\.pack\s*=>\s*\S*qtyPack').hasMatch(src), isFalse,
          reason: '$path: raw qtyPack as a multiplier can be 0');
      expect(RegExp(r'_Unit\.pallet\s*=>\s*\S*qtyPallet').hasMatch(src),
          isFalse,
          reason: '$path: raw qtyPallet as a multiplier can be 0');
    }
  });
}
