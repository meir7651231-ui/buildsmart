// Regression — store dashboard · מלאי tab.
//
// A product marked «אזל» through the catalog search is not part of the trading
// inventory (order lines + the supplier's own products). Once the search was
// cleared it vanished from the list: «אזלו» still counted it, the «אזלו» chip
// showed «לא נמצאו מוצרים תואמים.», and there was no row to flip it back from.
import 'package:buildsmart/data/catalog_source.dart'
    show resolvedCatalogProducts;
import 'package:buildsmart/screens/store_dashboard_screen.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _marked = 'מוצר קטלוג שסומן אזל';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpStockTab(WidgetTester t, {bool dark = false}) async {
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1':
          '{"role":"store","username":"shop","displayName":"חנות","demo":false}',
      'bs.store-oos.v1': <String>[_marked],
    });
    await t.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          home: const StoreDashboardScreen(),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    await t.tap(find.text('מלאי').last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
  }

  /// The number shown above a counter [label] («מוצרים» / «זמינים» / «אזלו»).
  int stat(WidgetTester t, String label) {
    final column = find
        .ancestor(of: find.text(label).first, matching: find.byType(Column))
        .first;
    final texts = t.widgetList<Text>(
      find.descendant(of: column, matching: find.byType(Text)),
    );
    return int.parse(texts.first.data!);
  }

  testWidgets('a product marked אזל outside the inventory stays listed', (
    t,
  ) async {
    await pumpStockTab(t);

    // No search typed: the three counters add up…
    expect(stat(t, 'אזלו'), 1);
    expect(stat(t, 'מוצרים'), stat(t, 'זמינים') + stat(t, 'אזלו'));

    // …and the «אזלו» chip shows the product instead of the empty state.
    await t.tap(find.text('אזלו').last);
    await t.pump();
    expect(find.text(_marked), findsOneWidget);
    expect(find.text('❌ אזל מהמלאי'), findsOneWidget);
    expect(find.text('לא נמצאו מוצרים תואמים.'), findsNothing);
  });

  testWidgets('it can be flipped back to available from its own row', (
    t,
  ) async {
    await pumpStockTab(t);
    final total = stat(t, 'מוצרים');
    await t.tap(find.text('אזלו').last);
    await t.pump();

    await t.tap(find.byType(Switch));
    await t.pump();
    await t.pump(const Duration(seconds: 3));

    expect(stat(t, 'אזלו'), 0);
    // No longer out of stock and never part of the inventory ⇒ the row leaves.
    expect(stat(t, 'מוצרים'), total - 1);
    expect(find.text(_marked), findsNothing);
    expect(find.text('לא נמצאו מוצרים תואמים.'), findsOneWidget);
  });

  testWidgets('dark theme: the row is readable, not light-theme ink', (t) async {
    await pumpStockTab(t, dark: true);
    await t.tap(find.text('אזלו').last);
    await t.pump();
    expect(t.takeException(), isNull);
    final name = t.widget<Text>(find.text(_marked));
    expect(name.style!.color, isNot(BsTokens.inkLight));
    expect(name.style!.color!.computeLuminance(), greaterThan(0.5));
  });

  testWidgets('the availability switch names its product for screen readers', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await pumpStockTab(t);
    await t.tap(find.text('אזלו').last);
    await t.pump();
    expect(
      find.bySemanticsLabel(RegExp(RegExp.escape('זמין במלאי — $_marked'))),
      findsWidgets,
    );
    handle.dispose();
  });

  testWidgets('a real catalog product keeps its מק"ט after the search is cleared',
      (t) async {
    final p = resolvedCatalogProducts.first;
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1':
          '{"role":"store","username":"shop","displayName":"חנות","demo":false}',
      'bs.store-oos.v1': <String>[p.nameHe],
    });
    await t.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      const ProviderScope(child: MaterialApp(home: StoreDashboardScreen())),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    await t.tap(find.text('מלאי').last);
    await t.pump();
    await t.tap(find.text('אזלו').last);
    await t.pump();
    // Exactly one row for it (never duplicated), carrying the catalog מק"ט.
    expect(find.text(p.nameHe), findsOneWidget);
    expect(find.textContaining('מק"ט ${p.sku}'), findsOneWidget);
  });
}
