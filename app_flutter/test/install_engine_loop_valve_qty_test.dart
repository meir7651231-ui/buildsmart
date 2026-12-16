// Regression: a recirculation loop needs 3 isolation valves. The engine used
// to push the SAME SKU into `plan.items` once per valve AND bump its quantity,
// so every consumer that walks `items` × `qtyOf(sku)` (BOM sheet, add-to-cart,
// budget estimate, copy-to-clipboard) showed 3 rows of "×3" = 9 valves, while
// the header (`totalPieces`) said 3.
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/data/lipskey_hotwater.dart';
import 'package:buildsmart/logic/install_engine.dart';
import 'package:flutter_test/flutter_test.dart';

LipskeyCatalogProduct _find(String sku) =>
    kCompatCatalog.firstWhere((p) => p.sku == sku);

const _shutoffLabel = 'ברז ניתוק ×3 (כניסת דוד + אחרי משאבה + מניפולד)';

/// What the BOM sheet / cart / budget actually order: items × qtyOf.
int _orderedUnits(InstallationPlan plan, String sku) => plan.items
    .where((p) => p.sku == sku)
    .fold(0, (n, p) => n + plan.qtyOf(p.sku));

void _expectDistinctItems(InstallationPlan plan) {
  final skus = plan.items.map((p) => p.sku).toList();
  expect(skus.toSet().length, skus.length,
      reason: 'plan.items must list each SKU once — got $skus');
}

void main() {
  group('loop isolation valves — quantity, not repeated items', () {
    test('no-valve supply loop: one HW-BALL-1 row ×3 (was 3 rows ×3 = 9)', () {
      final plan = buildInstallation(
        [_find('HW-MANIFOLD-4'), _find('779096G')],
        tempC: 60, loop: true, autoCompliance: true,
      );
      _expectDistinctItems(plan);
      expect(plan.items.where((p) => p.sku == 'HW-BALL-1'), hasLength(1));
      expect(plan.qtyOf('HW-BALL-1'), 3);
      expect(_orderedUnits(plan, 'HW-BALL-1'), 3);
      // items × qtyOf agrees with the header count.
      final ordered = plan.items.fold<int>(0, (n, p) => n + plan.qtyOf(p.sku));
      expect(ordered, plan.totalPieces);
    });

    test('loop that already has one shutoff: tops up to 3 units, no dupes', () {
      final plan = buildInstallation(
        [_find('HW-BALL-CU-20'), _find('779096G')],
        tempC: 60, loop: true, autoCompliance: true,
      );
      _expectDistinctItems(plan);
      expect(plan.qtyOf('HW-BALL-1'), 2);
      expect(_orderedUnits(plan, 'HW-BALL-1'), 2);
    });

    test('tree loop keeps the invariant too', () {
      final plan = buildTreeInstallation(
        [_find('HW-BALL-INLET-1'), _find('HW-MANIFOLD-4')],
        [_find('HW-BALL-1'), _find('HW-BALL-15')],
        tempC: 60, autoCompliance: true, loop: true,
      );
      _expectDistinctItems(plan);
    });

    test('the ×3 shutoff check counts units via quantities', () {
      final chain = [
        _find('HW-PUMP-25'),
        _find('HW-BALL-1'),
        _find('779096G'),
      ];
      LineCheck check(Map<String, int>? q) =>
          lineComplianceChecklist(chain, 60, const {}, quantities: q)
              .firstWhere((c) => c.label == _shutoffLabel);
      expect(check(null).satisfied, isFalse, reason: 'one valve is not three');
      expect(check(const {'HW-BALL-1': 2}).satisfied, isFalse);
      expect(check(const {'HW-BALL-1': 3}).satisfied, isTrue);
    });

    test('plan.compliance sees the 3 valves of a recirculation plan', () {
      final plan = buildInstallation(
        [_find('HW-PUMP-25'), _find('779096G')],
        tempC: 60, loop: true, autoCompliance: true,
      );
      _expectDistinctItems(plan);
      final c = plan.compliance(60).firstWhere((c) => c.label == _shutoffLabel);
      expect(c.satisfied, isTrue);
    });
  });
}
