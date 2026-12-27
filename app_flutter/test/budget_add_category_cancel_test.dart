// Regression (nightly 2026-12-26): «＋ הוסף» in the budget screen pushed (and
// persisted) a blank category BEFORE the editor opened. Dismissing the editor
// left a nameless ₪0 row on screen and in the finance PDF — and when it was
// the only category it could not be deleted («keep at least one»).
// Now nothing is added until «שמירה».
import 'package:buildsmart/screens/budget_screen.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ProviderContainer> pump(WidgetTester t, {bool dark = false}) async {
    t.view.physicalSize = const Size(1080, 4200);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        home: const Directionality(
            textDirection: TextDirection.rtl, child: BudgetScreen()),
      ),
    ));
    await t.pumpAndSettle();
    return c;
  }

  testWidgets('dismissing the «＋ הוסף» editor adds no category', (t) async {
    final c = await pump(t);
    final before = c.read(budgetProvider).categories;

    await t.tap(find.text('＋ הוסף'));
    await t.pumpAndSettle();
    expect(find.text('קטגוריה חדשה'), findsOneWidget);
    expect(c.read(budgetProvider).categories, hasLength(before.length),
        reason: 'opening the editor must not push a blank row');

    // Dismiss without saving (tap the scrim).
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    expect(find.text('קטגוריה חדשה'), findsNothing);

    final after = c.read(budgetProvider).categories;
    expect(after, hasLength(before.length));
    expect(after.where((x) => x.name.isEmpty), isEmpty,
        reason: 'no nameless ₪0 category is left behind');
  });

  testWidgets('«שמירה» in the new-category editor adds exactly that category',
      (t) async {
    final c = await pump(t);
    final before = c.read(budgetProvider).categories.length;

    await t.tap(find.text('＋ הוסף'));
    await t.pumpAndSettle();
    // A new category has nothing to delete.
    expect(find.text('🗑️ מחיקת קטגוריה'), findsNothing);
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await t.enterText(fields.at(0), 'גינון');
    await t.enterText(fields.at(1), '300');
    await t.tap(find.text('שמירה'));
    await t.pumpAndSettle();

    final after = c.read(budgetProvider).categories;
    expect(after, hasLength(before + 1));
    expect(after.last.name, 'גינון');
    expect(after.last.amount, 300);
    expect(find.textContaining('גינון'), findsWidgets);
  });

  testWidgets('editing an existing category still saves in place', (t) async {
    final c = await pump(t);
    final before = c.read(budgetProvider).categories;

    await t.tap(find.textContaining(before.first.name).first);
    await t.pumpAndSettle();
    expect(find.text('עריכת קטגוריה'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), '4321');
    await t.tap(find.text('שמירה'));
    await t.pumpAndSettle();

    final after = c.read(budgetProvider).categories;
    expect(after, hasLength(before.length));
    expect(after.first.name, before.first.name);
    expect(after.first.amount, 4321);
  });

  test('addNamedCategory appends a filled category', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final n = c.read(budgetProvider.notifier);
    final before = c.read(budgetProvider).categories.length;
    n.addNamedCategory('פיגומים', 1200);
    final cats = c.read(budgetProvider).categories;
    expect(cats, hasLength(before + 1));
    expect(cats.last.name, 'פיגומים');
    expect(cats.last.amount, 1200);
  });

  testWidgets('dark mode: the editor title and typed text are not light-only ink',
      (t) async {
    await pump(t, dark: true);
    await t.tap(find.text('＋ הוסף'));
    await t.pumpAndSettle();
    final title = t.widget<Text>(find.text('קטגוריה חדשה'));
    expect(title.style?.color, isNot(BsTokens.inkLight));
    for (final f in t.widgetList<TextField>(find.byType(TextField))) {
      expect(f.style?.color, isNot(BsTokens.inkLight));
    }
  });
}
