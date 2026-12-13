// Screen #2 — once the product is in the line the buy button turns green
// "✓ אשר". Regression (nightly 2026-11-29): its onTap still called `add`, so
// every "confirm" appended another identical `lip:<sku>` line and doubled the
// cart total. "אשר" must be idempotent and apply the card's current unit × qty.
import 'package:buildsmart/data/related_info.dart';
import 'package:buildsmart/features/internal_card/full_internal_card.dart';
import 'package:buildsmart/state/smart_cart.dart' show smartCartProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ProviderContainer> pumpCard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final hero = catalogProductForSku(FullInternalCard.heroSku)!;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: FullInternalCard(product: hero, fillHeight: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  final buy = find.byKey(const Key('internalCardBuy'));

  testWidgets('"אשר" after adding does not duplicate the line', (tester) async {
    final c = await pumpCard(tester);
    await tester.tap(buy); // + הוסף לסל
    await tester.pump();
    expect(c.read(smartCartProvider), hasLength(1));
    expect(find.text('אשר'), findsOneWidget);

    await tester.tap(buy); // ✓ אשר
    await tester.pump();
    await tester.tap(buy); // ✓ אשר again
    await tester.pump();

    final cart = c.read(smartCartProvider);
    expect(cart, hasLength(1), reason: 'confirm must not append lines');
    expect(cart.single.productQty, 1);
    await tester.pump(const Duration(seconds: 5)); // flush toast timers
  });

  testWidgets('"אשר" keeps the added unit × qty (no doubling)', (tester) async {
    final c = await pumpCard(tester);
    // Swipe up twice (= qty 3) BEFORE adding — the documented D6 gesture.
    await tester.fling(buy, const Offset(0, -220), 1200);
    await tester.pump();
    await tester.fling(buy, const Offset(0, -220), 1200);
    await tester.pump();
    await tester.tap(buy); // + הוסף לסל → 3
    await tester.pump();
    expect(c.read(smartCartProvider).single.productQty, 3);

    await tester.tap(buy); // ✓ אשר
    await tester.pump();

    final cart = c.read(smartCartProvider);
    expect(cart, hasLength(1));
    expect(cart.single.productQty, 3, reason: 'confirm must not add 3 more');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('an unpriced line says "מחיר לפי ספק", never "סה״כ ₪0"',
      (tester) async {
    // The SmartLock hero has no category price (priceFor == null).
    final c = await pumpCard(tester);
    await tester.tap(buy);
    await tester.pump();
    expect(c.read(smartCartProvider).single.brandPrice, 0);
    expect(find.text('בסל · מחיר לפי ספק'), findsOneWidget);
    expect(find.textContaining('₪0'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });
}
