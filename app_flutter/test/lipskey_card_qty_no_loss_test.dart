// Nightly 2026-12-19 — the Lipskey list card must never write LESS than the
// cart already holds unless the user asked for it.
//
// 1. «ארגז» stepper: the card derived its count as `cartQty ~/ packQty`. When
//    the cart changed behind the card (the product sheet adds singles, the cart
//    screen has its own +/−) and was no longer a whole number of packs, 25
//    showed as "1" and the next "−" wrote 20 — 5 units gone. The card now falls
//    back to «בודד» and shows / steps the real quantity.
// 2. Quantity wheel: it clamped the opening value to 99, so tapping the number
//    on a 150-unit line and pressing «אישור» wrote 99.
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/screens/lipskey_products_screen.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _p = kLipskeyCatalog.firstWhere((p) => p.sku == '217861'); // pack 20
const _key = 'lip:217861';

SmartCartLine _line(int qty) => SmartCartLine(
  productKey: _key,
  productName: _p.nameHe,
  productEmoji: _p.typeEmoji,
  brandName: _p.brand,
  brandPrice: 0,
  productQty: qty,
  accessories: const [],
);

Widget _app(ProviderContainer c, {Brightness brightness = Brightness.light}) =>
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              child: LipskeyProductCard(product: _p, products: [_p]),
            ),
          ),
        ),
      ),
    );

String _stepperCount(WidgetTester t) {
  final minus = find.byTooltip('הפחת כמות');
  final row = find.ancestor(of: minus, matching: find.byType(Row)).first;
  final nums =
      t
          .widgetList<Text>(
            find.descendant(of: row, matching: find.byType(Text)),
          )
          .map((w) => w.data ?? '')
          .where((s) => RegExp(r'^\d+$').hasMatch(s))
          .toList();
  return nums.single;
}

int _cart(ProviderContainer c) =>
    c.read(smartCartProvider.notifier).qtyForKey(_key);

void main() {
  late ProviderContainer c;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    c = ProviderContainer();
  });
  tearDown(() => c.dispose());

  /// Card in «ארגז» mode with exactly one pack (20) in the cart.
  Future<void> onePack(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(500, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    c.read(smartCartProvider.notifier).setQtyForKey(_line(20));
    await t.pumpWidget(_app(c));
    await t.pumpAndSettle();
    await t.tap(find.text('ארגז'));
    await t.pumpAndSettle();
    expect(_stepperCount(t), '1');
    expect(_cart(c), 20);
  }

  testWidgets('pack mode + 5 singles added elsewhere → card shows 25, '
      '"−" removes ONE unit (was: wrote 20, 5 lost)', (t) async {
    await onePack(t);
    // The product sheet's «הוסף» path: a plain add of 5 singles.
    c.read(smartCartProvider.notifier).add(_line(5));
    await t.pumpAndSettle();
    expect(_cart(c), 25);
    expect(_stepperCount(t), '25');

    await t.tap(find.byTooltip('הפחת כמות'));
    await t.pumpAndSettle();
    expect(_cart(c), 24);
    expect(_stepperCount(t), '24');
  });

  testWidgets('pack mode + 5 singles added elsewhere → "+" adds ONE unit '
      '(was: jumped 25 → 40)', (t) async {
    await onePack(t);
    c.read(smartCartProvider.notifier).add(_line(5));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('הוסף כמות'));
    await t.pumpAndSettle();
    expect(_cart(c), 26);
    expect(_stepperCount(t), '26');
  });

  testWidgets('after the fallback the user can re-pick «ארגז» — rounds UP, '
      'never down', (t) async {
    await onePack(t);
    c.read(smartCartProvider.notifier).add(_line(5));
    await t.pumpAndSettle();
    await t.tap(find.text('ארגז'));
    await t.pumpAndSettle();
    expect(_cart(c), 40);
    expect(_stepperCount(t), '2');
  });

  testWidgets('a whole number of packs keeps pack mode (20 → 40 elsewhere '
      'shows 2, "−" removes one pack)', (t) async {
    await onePack(t);
    c.read(smartCartProvider.notifier).add(_line(20));
    await t.pumpAndSettle();
    expect(_stepperCount(t), '2');
    await t.tap(find.byTooltip('הפחת כמות'));
    await t.pumpAndSettle();
    expect(_cart(c), 20);
    expect(_stepperCount(t), '1');
  });

  testWidgets('a 4-digit quantity is shown whole, and the number is named '
      'for screen readers', (t) async {
    final handle = t.ensureSemantics();
    await t.binding.setSurfaceSize(const Size(500, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    c.read(smartCartProvider.notifier).setQtyForKey(_line(1250));
    await t.pumpWidget(_app(c));
    await t.pumpAndSettle();
    expect(_stepperCount(t), '1250');
    final text = t.renderObject<RenderBox>(find.text('1250'));
    final box = t.renderObject<RenderBox>(
      find.ancestor(of: find.text('1250'), matching: find.byType(Container))
          .first,
    );
    expect(text.size.width, lessThanOrEqualTo(box.size.width));
    expect(find.bySemanticsLabel(RegExp('בחר כמות')), findsOneWidget);
    expect(t.takeException(), isNull);
    handle.dispose();
  });

  test('wheel range: 99 by default, widened to a larger current quantity', () {
    expect(qtyWheelMax(0), 99);
    expect(qtyWheelMax(1), 99);
    expect(qtyWheelMax(99), 99);
    // Above 99: the real quantity is reachable AND can still be raised.
    expect(qtyWheelMax(100), 199);
    expect(qtyWheelMax(150), 249);
  });

  for (final brightness in Brightness.values) {
    testWidgets('wheel on a 150-unit line opens on 150 and «אישור» keeps 150 '
        '(was: 99) — ${brightness.name}', (t) async {
      await t.binding.setSurfaceSize(const Size(500, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      c.read(smartCartProvider.notifier).setQtyForKey(_line(150));
      await t.pumpWidget(_app(c, brightness: brightness));
      await t.pumpAndSettle();
      expect(_stepperCount(t), '150');

      await t.tap(find.text('150'));
      await t.pumpAndSettle();
      expect(find.text('אישור — 150'), findsOneWidget);
      await t.tap(find.text('אישור — 150'));
      await t.pumpAndSettle();
      expect(_cart(c), 150);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('wheel still picks a smaller quantity on purpose (150 → 149)', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(500, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    c.read(smartCartProvider.notifier).setQtyForKey(_line(150));
    await t.pumpWidget(_app(c));
    await t.pumpAndSettle();
    await t.tap(find.text('150'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListWheelScrollView), const Offset(0, 44));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('אישור — '));
    await t.pumpAndSettle();
    expect(_cart(c), lessThan(150));
    expect(_cart(c), greaterThan(140));
  });

  testWidgets('wheel can also RAISE a quantity that is already above 99', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(500, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    c.read(smartCartProvider.notifier).setQtyForKey(_line(150));
    await t.pumpWidget(_app(c));
    await t.pumpAndSettle();
    await t.tap(find.text('150'));
    await t.pumpAndSettle();
    await t.drag(find.byType(ListWheelScrollView), const Offset(0, -44));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('אישור — '));
    await t.pumpAndSettle();
    expect(_cart(c), greaterThan(150));
    expect(_cart(c), lessThan(160));
  });
}
