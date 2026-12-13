// #ai-budget-insight — the "📊 ניצול תקציב" insight must be computed from the
// user's REAL budget (`budgetProvider`, the one «תקציב הפרויקט» edits), not from
// the demo constants `kBudgetTotal` / `kBudgetSpent`. Before the fix AI Hub ›
// "Analytics חכם" and the assistant always answered "66% · נותרו ₪5,160 מתוך
// ₪15,000", whatever the user's budget was — and invented a budget for a user
// who never set one.

import 'package:buildsmart/data/contractor_seeds.dart'
    show kBudgetSpent, kBudgetTotal;
import 'package:buildsmart/logic/ai_hub_logic.dart';
import 'package:buildsmart/screens/ai_hub_screen.dart';
import 'package:buildsmart/screens/budget_screen.dart' show budgetProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Insight? _budgetRow(List<Insight> ins) {
  for (final i in ins) {
    if (i.ic == '📊') return i;
  }
  return null;
}

void main() {
  group('computeAnalyticsInsights — budget comes from the caller', () {
    test('a real budget (200,000 / 50,000) → 25% · remaining 150,000', () {
      final row = _budgetRow(computeAnalyticsInsights(
        const [],
        budgetTotal: 200000,
        budgetSpent: 50000,
      ));
      expect(row, isNotNull);
      expect(row!.title, 'ניצול תקציב: 25%');
      expect(row.sub, 'נותרו ₪150,000 מתוך ₪200,000');
    });

    test('no budget set (0 / 0) → NO budget row (nothing invented)', () {
      final ins = computeAnalyticsInsights(
        const [],
        budgetTotal: 0,
        budgetSpent: 0,
      );
      expect(_budgetRow(ins), isNull);
    });

    test('spent with no total (0 / 500) → still no row, no division by zero',
        () {
      final ins = computeAnalyticsInsights(
        const [],
        budgetTotal: 0,
        budgetSpent: 500,
      );
      expect(_budgetRow(ins), isNull);
    });

    test('overrun (10,000 / 12,500) → 125% · «חריגה», never a negative «נותרו»',
        () {
      final row = _budgetRow(computeAnalyticsInsights(
        const [],
        budgetTotal: 10000,
        budgetSpent: 12500,
      ))!;
      expect(row.title, 'ניצול תקציב: 125%');
      expect(row.sub, 'חריגה של ₪2,500 מעל ₪10,000');
      expect(row.sub, isNot(contains('-')));
    });

    test('fully spent (8,000 / 8,000) → 100% · remaining ₪0', () {
      final row = _budgetRow(computeAnalyticsInsights(
        const [],
        budgetTotal: 8000,
        budgetSpent: 8000,
      ))!;
      expect(row.title, 'ניצול תקציב: 100%');
      expect(row.sub, 'נותרו ₪0 מתוך ₪8,000');
    });

    test('defaults stay the demo seed (seed-only callers byte-identical)', () {
      final row = _budgetRow(computeAnalyticsInsights(const []))!;
      final pct = (kBudgetSpent / kBudgetTotal * 100).round();
      expect(row.title, 'ניצול תקציב: $pct%');
    });
  });

  group('AI hub › Analytics חכם reads the LIVE budget', () {
    Future<ProviderContainer> openAnalytics(WidgetTester t) async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(home: AIHubScreen()),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Analytics חכם'));
      await t.pumpAndSettle();
      await t.tap(find.text('Analytics חכם'));
      await t.pumpAndSettle();
      return c;
    }

    testWidgets('editing the budget changes the insight (not the 66% seed)',
        (t) async {
      final c = await openAnalytics(t);
      c.read(budgetProvider.notifier).setTotals(200000, 50000);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);

      expect(find.textContaining('ניצול תקציב: 25%'), findsOneWidget);
      expect(find.textContaining('נותרו ₪150,000 מתוך ₪200,000'),
          findsOneWidget);
      expect(find.textContaining('ניצול תקציב: 66%'), findsNothing);
      expect(find.text('📊 לא הוגדר תקציב'), findsNothing);
    });

    testWidgets('a cleared budget (0 / 0) shows no budget insight', (t) async {
      final c = await openAnalytics(t);
      c.read(budgetProvider.notifier).setTotals(0, 0);
      await t.pumpAndSettle();

      expect(find.textContaining('ניצול תקציב'), findsNothing);
      // …and says so, instead of silently dropping the row.
      expect(find.text('📊 לא הוגדר תקציב'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
