// Closed-loop return leg when the chain STARTS and ENDS on the same product.
//
// `buildInstallation(..., loop: true)` closes a recirculation ring by pathing
// the last anchor back to the first and adding only the connectors BETWEEN
// them: `back.sublist(1, back.length - 1)`. `findShortestPath` returns the
// single-element `[from]` when both ends are the same SKU, so on a chain like
// A → B → A that was `sublist(1, 0)` → RangeError, thrown inside the Install
// Studio's "⚡ צור רשימת קנייה" tap handler (the button looked dead).
//
// A ring whose two ends are the same product is already closed: the return leg
// has nothing to add. The first test THROWS if the guard is removed.
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/data/lipskey_hotwater.dart';
import 'package:buildsmart/logic/install_engine.dart';
import 'package:flutter_test/flutter_test.dart';

LipskeyCatalogProduct _p(String sku) =>
    kCompatCatalog.firstWhere((p) => p.sku == sku);

void main() {
  final a = _p('779096G');
  final b = _p('77778071');

  group('closed loop — same product at both ends', () {
    test('A → B → A with loop does not throw', () {
      expect(
        () => buildInstallation([a, b, a], tempC: 60, loop: true),
        returnsNormally,
      );
    });

    test('the loop leg adds nothing: plan equals the open A → B → A plan', () {
      final open = buildInstallation([a, b, a], tempC: 60);
      final closed = buildInstallation([a, b, a], tempC: 60, loop: true);
      expect(closed.quantities, open.quantities);
      expect(closed.items.map((p) => p.sku), open.items.map((p) => p.sku));
      expect(closed.gaps.length, open.gaps.length);
    });

    test('with auto-compliance (the Install Studio call shape) it still builds',
        () {
      expect(
        () => buildInstallation([a, b, a],
            tempC: 60, loop: true, autoCompliance: true),
        returnsNormally,
      );
    });

    test('a single repeated product [A, A] with loop does not throw', () {
      expect(
        () => buildInstallation([a, a], tempC: 60, loop: true),
        returnsNormally,
      );
    });
  });

  group('closed loop — distinct ends (control: return leg unchanged)', () {
    test('A → B with loop never has FEWER units than the open line', () {
      final open = buildInstallation([a, b], tempC: 60);
      final closed = buildInstallation([a, b], tempC: 60, loop: true);
      int total(InstallationPlan p) =>
          p.quantities.values.fold(0, (s, q) => s + q);
      expect(total(closed), greaterThanOrEqualTo(total(open)));
      // Both endpoints are already in the BOM — the return leg must not
      // re-count them.
      expect(closed.quantities[a.sku], open.quantities[a.sku]);
      expect(closed.quantities[b.sku], open.quantities[b.sku]);
    });
  });
}
