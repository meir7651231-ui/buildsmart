// Regression guard — once an order has LEFT the store (handed to the courier,
// on the way, delivered) the picking sheet is read-only: «✓» and «חסר» do
// nothing.
//
// Before: the store opened a «נמסרו» order card → the picking sheet → tapped
// «חסר» on a line. missLine put the DELIVERED order on hold, the store got the
// toast «⏳ הקבלן עודכן — ההזמנה ממתינה להחלטתו», a «ממתינות לבחירת הקבלן» card
// was pinned on the store home, and the contractor was asked to replace /
// remove / cancel goods that were already in their hands.
import 'package:buildsmart/screens/persona_picking_sheet.dart';
import 'package:buildsmart/state/orders_engine.dart';
import 'package:buildsmart/state/persona_fulfillment.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// BS-1042 is a seed id, so the sheet renders its seed lines.
Order _order(String stage) => Order(
      id: 'BS-1042',
      who: 'יוסי כהן',
      site: 'מגדל הרצליה',
      items: 7,
      sum: 1240,
      stage: stage,
    );

Future<ProviderContainer> _pump(
  WidgetTester t,
  String stage, {
  bool dark = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(390, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final o = _order(stage);
  late ProviderContainer container;
  await t.pumpWidget(ProviderScope(
    overrides: [
      ordersEngineProvider.overrideWith(
        (ref) => OrdersEngineNotifier(persist: false, seed: [o]),
      ),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Consumer(builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return PersonaPickingSheet(orderId: o.id);
          }),
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
  return container;
}

Fulfillment _f(ProviderContainer c) =>
    c.read(fulfillmentProvider)['BS-1042'] ?? const Fulfillment();

Finder get _miss => find.widgetWithText(OutlinedButton, 'חסר');
Finder get _pick => find.widgetWithText(OutlinedButton, '✓');

void main() {
  for (final stage in ['pickup', 'transit', 'delivered']) {
    testWidgets('$stage: «חסר» and «✓» are disabled — no hold, no change',
        (t) async {
      final c = await _pump(t, stage);
      expect(_miss, findsWidgets);

      for (final b in t.widgetList<OutlinedButton>(_miss)) {
        expect(b.onPressed, isNull, reason: '«חסר» must be disabled');
      }
      for (final b in t.widgetList<OutlinedButton>(_pick)) {
        expect(b.onPressed, isNull, reason: '«✓» must be disabled');
      }

      await t.tap(_miss.first, warnIfMissed: false);
      await t.tap(_pick.last, warnIfMissed: false);
      await t.pumpAndSettle();

      expect(_f(c).lineStatus, isEmpty);
      expect(_f(c).heldForMissing, isFalse,
          reason: 'an order that left the store is never put on hold');
      expect(find.textContaining('הקבלן עודכן'), findsNothing);
      // The footer no longer claims the order still waits for the courier.
      expect(find.textContaining('ממתינה לאיסוף השליח'), findsNothing);
    });
  }

  for (final stage in ['new', 'preparing', 'ready']) {
    testWidgets('$stage: picking still works', (t) async {
      final c = await _pump(t, stage);
      for (final b in t.widgetList<OutlinedButton>(_miss)) {
        expect(b.onPressed, isNotNull);
      }
      expect(
        find.textContaining('ממתינה לאיסוף השליח'),
        stage == 'ready' ? findsOneWidget : findsNothing,
      );

      await t.tap(_pick.first);
      await t.pumpAndSettle();
      expect(_f(c).lineStatus[0], LineStatus.picked);

      await t.tap(_miss.last);
      await t.pump();
      expect(_f(c).heldForMissing, isTrue,
          reason: 'a real shortage before hand-off still holds the order');
      await t.pump(const Duration(seconds: 5)); // let the toast expire
    });
  }

  // Dark mode: the sheet sits on the theme surface, so a fixed light-theme ink
  // (#1A1A1A / muted) made the order id and every product name invisible.
  for (final stage in ['preparing', 'delivered']) {
    testWidgets('$stage: dark mode paints no light-only ink', (t) async {
      await _pump(t, stage, dark: true);
      final lightOnly = {BsTokens.inkLight, BsTokens.mutedLight};
      final offenders = <String>[];
      var sawDarkInk = false;
      void visit(InlineSpan s, String text) {
        final c = s.style?.color;
        if (lightOnly.contains(c)) offenders.add(text);
        if (c == BsTokens.inkDark) sawDarkInk = true;
        if (s is TextSpan) s.children?.forEach((ch) => visit(ch, text));
      }

      for (final e in find.byType(RichText).evaluate()) {
        final r = e.renderObject;
        if (r is RenderParagraph) visit(r.text, r.text.toPlainText());
      }
      expect(offenders, isEmpty,
          reason: 'invisible on the dark surface: $offenders');
      expect(sawDarkInk, isTrue);
    });
  }
}
