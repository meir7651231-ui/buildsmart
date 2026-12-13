// The buyer's delivery address + notes-for-the-courier must reach the courier
// and the store. Checkout captures both onto the engine `Order` (`shipTo` /
// `notes`) and they sync to the server, but the store/courier projection
// (`SysOrder`) dropped them — the courier saw only the project name.
//
//   • projection: `sysOrdersProvider` carries both for a stamped order, '' for
//     an un-stamped one, and they survive a stage advance (copyWith);
//   • render: the courier delivery detail sheet shows both (theme-aware ink,
//     readable in light AND dark), and an order with neither renders nothing.

import 'package:buildsmart/data/supplier_data.dart';
import 'package:buildsmart/screens/courier_delivery_detail_sheet.dart';
import 'package:buildsmart/screens/persona_picking_sheet.dart';
import 'package:buildsmart/state/orders_engine.dart';
import 'package:buildsmart/state/sys_orders.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/widgets/order_ship_notes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _address = 'הנשיא 12, הרצליה — כניסה ב׳, קומה 3';
const _notes = 'לצלצל פעמיים, להשאיר ליד השער';

Order _order({String shipTo = '', String notes = ''}) => Order(
      id: 'BS-1042',
      who: 'יוסי כהן',
      site: 'מגדל הרצליה',
      items: 7,
      sum: 1240,
      stage: 'pickup',
      shipTo: shipTo,
      notes: notes,
    );

ProviderContainer _container(Order o) {
  final c = ProviderContainer(overrides: [
    ordersEngineProvider.overrideWith(
      (ref) => OrdersEngineNotifier(persist: false, seed: [o]),
    ),
  ]);
  addTearDown(c.dispose);
  return c;
}

Future<void> _pumpSheet(WidgetTester t, Order o, ThemeData theme,
    {double width = 400}) async {
  t.view.physicalSize = Size(width, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      ordersEngineProvider.overrideWith(
        (ref) => OrdersEngineNotifier(persist: false, seed: [o]),
      ),
    ],
    child: MaterialApp(
      theme: theme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            child: CourierDeliveryDetailSheet(orderId: o.id),
          ),
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('projection Order → SysOrder', () {
    test('a stamped order carries shipTo + notes to the store/courier', () {
      final c = _container(_order(shipTo: _address, notes: _notes));
      final SysOrder s = c.read(sysOrdersProvider).single;
      expect(s.shipTo, _address);
      expect(s.notes, _notes);
    });

    test('an un-stamped (seed/legacy) order carries empty strings', () {
      final s = _container(_order()).read(sysOrdersProvider).single;
      expect(s.shipTo, '');
      expect(s.notes, '');
    });

    test('copyWith(stage) keeps both', () {
      const s = SysOrder(
        id: 'x',
        who: 'w',
        site: 's',
        items: 1,
        sum: 1,
        stage: OrderStage.pickup,
        haul: 'small',
        lines: [],
        shipTo: _address,
        notes: _notes,
      );
      final next = s.copyWith(stage: OrderStage.transit);
      expect(next.shipTo, _address);
      expect(next.notes, _notes);
    });
  });

  group('courier delivery detail sheet', () {
    for (final (name, theme) in [
      ('light', AppTheme.light()),
      ('dark', AppTheme.dark()),
    ]) {
      testWidgets('shows the address + notes, readable ($name theme)',
          (t) async {
        await _pumpSheet(t, _order(shipTo: _address, notes: _notes), theme);
        final address = find.textContaining(_address, findRichText: true);
        final notes = find.textContaining(_notes, findRichText: true);
        expect(address, findsOneWidget);
        expect(notes, findsOneWidget);
        expect(find.textContaining('כתובת למסירה', findRichText: true),
            findsOneWidget);
        expect(find.textContaining('הערות לשליח', findRichText: true),
            findsOneWidget);

        final ink = t.widget<RichText>(address).text.style!.color!;
        final surface = theme.colorScheme.surface;
        expect(_contrast(ink, surface), greaterThanOrEqualTo(4.5),
            reason: '$ink on $surface');
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('a long address wraps at 320px without overflowing', (t) async {
      await _pumpSheet(
        t,
        _order(shipTo: '$_address · $_address', notes: '$_notes · $_notes'),
        AppTheme.light(),
        width: 320,
      );
      expect(t.takeException(), isNull);
      expect(find.byType(OrderShipNotes), findsOneWidget);
    });

    testWidgets('only an address → no empty notes row', (t) async {
      await _pumpSheet(t, _order(shipTo: _address), AppTheme.light());
      expect(find.textContaining(_address, findRichText: true), findsOneWidget);
      expect(find.textContaining('הערות לשליח', findRichText: true),
          findsNothing);
    });

    testWidgets('an order with neither renders nothing extra (zero height)',
        (t) async {
      await _pumpSheet(t, _order(), AppTheme.light());
      expect(find.textContaining('כתובת למסירה', findRichText: true),
          findsNothing);
      expect(find.textContaining('הערות לשליח', findRichText: true),
          findsNothing);
      expect(t.getSize(find.byType(OrderShipNotes)).height, 0);
    });

    testWidgets('a Latin-led address is isolated as its own bidi run',
        (t) async {
      await _pumpSheet(t, _order(shipTo: 'Herzl 12, Apt. 3.'), AppTheme.light());
      expect(
        find.textContaining('\u2068Herzl 12, Apt. 3.\u2069',
            findRichText: true),
        findsOneWidget,
      );
      // …while the screen-reader label stays clean.
      expect(find.bySemanticsLabel('כתובת למסירה: Herzl 12, Apt. 3.'),
          findsOneWidget);
    });

    testWidgets('screen readers get one "label: value" node per field',
        (t) async {
      final handle = t.ensureSemantics();
      await _pumpSheet(
          t, _order(shipTo: _address, notes: _notes), AppTheme.light());
      expect(find.bySemanticsLabel('כתובת למסירה: $_address'), findsOneWidget);
      expect(find.bySemanticsLabel('הערות לשליח: $_notes'), findsOneWidget);
      handle.dispose();
    });
  });

  group('store picking sheet — the store\'s full view', () {
    testWidgets('shows the whole address + notes, no clamp', (t) async {
      t.view.physicalSize = const Size(320, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final o = _order(shipTo: '$_address · $_address', notes: _notes);
      await t.pumpWidget(ProviderScope(
        overrides: [
          ordersEngineProvider.overrideWith(
            (ref) => OrdersEngineNotifier(persist: false, seed: [o]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: PersonaPickingSheet(orderId: o.id),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final w = t.widget<OrderShipNotes>(find.byType(OrderShipNotes));
      expect(w.compact, isFalse);
      expect(w.shipTo, o.shipTo);
      expect(w.notes, _notes);
    });
  });
}
