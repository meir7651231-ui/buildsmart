import 'package:buildsmart/state/smart_cart.dart';
import 'package:buildsmart/widgets/smart_input/keyboard/bs_keyboard_host.dart';
import 'package:buildsmart/widgets/smart_input/order_kb/order_engine.dart';
import 'package:buildsmart/widgets/smart_input/order_kb/order_keyboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _cat = OrderCatalog(const [
  OrderItem(sku: 'b20', name: 'בלוק בטון 20', price: 4, pallet: 60, stock: 340, usual: 60),
  OrderItem(sku: 'b10', name: 'בלוק בטון 10', price: 3, pallet: 120),
  OrderItem(sku: 'blt', name: 'בלטות גרניט', price: 89),
]);

Future<OrderKeyboardState> _pump(WidgetTester t, {required void Function(OrderItem, int) onAdd, TextEditingController? ctl, VoidCallback? onSubmit}) async {
  t.view.physicalSize = const Size(390, 1100);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: OrderKeyboard(catalog: _cat, onAdd: onAdd, controller: ctl, onSubmit: onSubmit, haptics: false),
      ),
    ),
  ));
  return t.state<OrderKeyboardState>(find.byType(OrderKeyboard));
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(ValueKey(key)));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('typing mirrors into the field, rings next letters and shows matches', (t) async {
    final ctl = TextEditingController();
    final s = await _pump(t, onAdd: (_, __) {}, ctl: ctl);
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-ל');
    expect(ctl.text, 'בל');
    expect(s.query, 'בל');
    expect(find.byKey(const ValueKey('order-res-b20')), findsOneWidget);
    expect(find.byKey(const ValueKey('order-res-blt')), findsOneWidget);
    expect(find.text('3 התאמות'), findsOneWidget);
    expect(find.text('↵ ייבחר'), findsOneWidget);
  });

  testWidgets('↵ picks the best match and opens the quantity sheet on the usual amount', (t) async {
    final s = await _pump(t, onAdd: (_, __) {});
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-enter');
    expect(s.mode, OrderKbMode.qty);
    expect(s.current!.sku, 'b20');
    expect(s.entry!.value, 60);
    expect(find.text('= משטח מלא'), findsOneWidget);
    expect(find.text('משטח מלא'), findsOneWidget); // tape reading
  });

  testWidgets('first digit replaces; pallets unit multiplies; add reports the line', (t) async {
    OrderItem? added;
    var qty = 0;
    final ctl = TextEditingController();
    final s = await _pump(t, ctl: ctl, onAdd: (i, q) {
      added = i;
      qty = q;
    });
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-enter');
    await _tap(t, 'order-num-4');
    expect(s.entry!.value, 4);
    await _tap(t, 'order-unit-pallets');
    await _tap(t, 'order-num-2');
    expect(s.entry!.value, 120);
    await _tap(t, 'order-add');
    expect(added!.sku, 'b20');
    expect(qty, 120);
    expect(s.mode, OrderKbMode.text);
    expect(ctl.text, isEmpty);
    expect(find.textContaining('נוסף:'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('over stock asks first; "only what is in stock" adds the stock', (t) async {
    var qty = 0;
    final s = await _pump(t, onAdd: (_, q) => qty = q);
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-enter');
    for (final d in [4, 0, 0]) {
      await _tap(t, 'order-num-$d');
    }
    await _tap(t, 'order-add');
    expect(s.mode, OrderKbMode.confirm);
    expect(qty, 0);
    // rounding up (420) would exceed the stock again, so it is not offered here
    expect(find.byKey(const ValueKey('order-opt-round')), findsNothing);
    await _tap(t, 'order-opt-stock');
    expect(qty, 340);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('"fix the amount" returns to the pad with the value fresh', (t) async {
    final s = await _pump(t, onAdd: (_, __) {});
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-enter');
    for (final d in [4, 0, 0]) {
      await _tap(t, 'order-num-$d');
    }
    await _tap(t, 'order-add');
    await _tap(t, 'order-opt-fix');
    expect(s.mode, OrderKbMode.qty);
    await _tap(t, 'order-num-9');
    expect(s.entry!.value, 9);
  });

  testWidgets('dragging the tape changes the quantity and snaps to a pallet detent', (t) async {
    final s = await _pump(t, onAdd: (_, __) {});
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-enter');
    // ppu = 300/60 = 5 → dragging 290px left adds ~58 → snaps to the 120 detent
    await t.drag(find.byKey(const ValueKey('order-tape-blade')), const Offset(-290, 0));
    await t.pumpAndSettle();
    expect(s.entry!.value, 120);
  });

  testWidgets('אבג returns to letters; ↵ with no match hands off to the host', (t) async {
    var submitted = false;
    final s = await _pump(t, onAdd: (_, __) {}, onSubmit: () => submitted = true);
    await _tap(t, 'order-key-ב');
    await _tap(t, 'order-key-enter');
    await _tap(t, 'order-abc');
    expect(s.mode, OrderKbMode.text);
    await _tap(t, 'order-key-ש');
    await _tap(t, 'order-key-enter');
    expect(submitted, isTrue);
    expect(find.textContaining('אין התאמה בקטלוג'), findsOneWidget);
  });

  testWidgets('BsKeyboardHost(forceOrder) mounts it and adding merges into the cart', (t) async {
    t.view.physicalSize = const Size(390, 1100);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ctl = TextEditingController();
    await t.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: BsKeyboardHost(controller: ctl, focusNode: FocusNode(), forceShow: true, forceOrder: true, onSend: () {}),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byType(OrderKeyboard), findsOneWidget);
    final s = t.state<OrderKeyboardState>(find.byType(OrderKeyboard));
    final first = s.widget.catalog.items.first;
    s.pick(first);
    await t.pumpAndSettle();
    s.add(override: 3);
    s.pick(first);
    s.add(override: 2);
    await t.pump();
    final lines = container.read(smartCartProvider).where((l) => l.productKey == 'lip:${first.sku}').toList();
    expect(lines, hasLength(1));
    expect(lines.single.productQty, 5);
    await t.pump(const Duration(seconds: 4));
  });
}
