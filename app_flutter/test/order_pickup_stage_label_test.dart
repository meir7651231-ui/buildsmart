// Nightly 2026-12-19 — the contractor's order list called the `pickup` stage
// «ממתין לאיסוף 🏪» ("waiting for pickup"). `pickup` is set by the store's
// «מסור לשליח»: the goods have already LEFT the store. Every other surface —
// the store, the manager, and the contractor's own timeline inside the same
// order — calls it «נאסף». So one order read "waiting for pickup" in the list
// and "נאסף ✓" in its detail. The list label (and its copy for the keyboard
// order chips) now says «נאסף 🏪».
import 'dart:io';

import 'package:buildsmart/data/supplier_data.dart';
import 'package:buildsmart/screens/keyboard_store_deriver.dart';
import 'package:buildsmart/state/orders_engine.dart' show Order;
import 'package:buildsmart/state/store_location.dart';
import 'package:flutter_test/flutter_test.dart';

Order _order(String id, String stage) =>
    Order(id: id, who: 'דוד', site: 'אתר', items: 1, sum: 100, stage: stage);

/// The body of `String _stageLabelFor(...) => switch (stage) { … };` in [path].
String _labelSwitch(String path) {
  final src = File(path).readAsStringSync();
  final start = src.indexOf('String _stageLabelFor(String stage)');
  expect(start, isNonNegative, reason: '$path lost _stageLabelFor');
  return src.substring(start, src.indexOf('};', start));
}

void main() {
  String chipFor(String stage) => deriveStoreContext(
    const OrdersLocation(),
    orders: [_order('BS-1', stage)],
  ).row.chips.single;

  test('pickup chip says «נאסף», not «ממתין לאיסוף»', () {
    expect(chipFor('pickup'), 'BS-1 · נאסף 🏪');
  });

  test('the pickup label is the canonical stage label + an emoji', () {
    final canonical = kOrderStageLabel[OrderStage.pickup]!;
    expect(canonical, 'נאסף');
    expect(chipFor('pickup'), startsWith('BS-1 · $canonical'));
  });

  test('ready (still in the store) is not labelled as collected', () {
    expect(chipFor('ready'), 'BS-1 · מוכן 📦');
    expect(chipFor('transit'), 'BS-1 · בדרך 🚛');
  });

  test('the contractor list and the keyboard chips share one label table '
      '(the documented lockstep copy)', () {
    final list = _labelSwitch('lib/screens/store_screen.dart');
    final chips = _labelSwitch('lib/screens/keyboard_store_deriver.dart');
    expect(list, chips);
    expect(list, contains("'pickup' => 'נאסף 🏪'"));
    expect(list, isNot(contains('ממתין לאיסוף')));
  });
}
