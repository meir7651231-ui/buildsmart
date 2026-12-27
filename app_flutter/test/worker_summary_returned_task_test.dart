// Regression (nightly 2026-12-26): the worker's summary card counted only
// status 'active', while the «🔨 המשימה הנוכחית שלך» list right under it shows
// 'active' + 'rejected'. A task the contractor returned for a fix was therefore
// listed under a card saying «פעילה: 1» (or «אין משימות פתוחות · פעילה: 0»
// when it was the only one). The card now counts what the list shows.
import 'package:buildsmart/screens/worker_app_screen.dart';
import 'package:buildsmart/state/docs_readiness.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'a task returned for a fix is counted in «פעילה» — the card matches '
      'the current-tasks list', (tester) async {
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1':
          '{"role":"worker","username":"ran","displayName":"רן","demo":false}',
    });
    final c = ProviderContainer(
      overrides: [docsGateOverrideProvider.overrideWith((ref) => true)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: WorkerAppScreen()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // רן submits his active task (the next one in the queue is promoted), and
    // the contractor returns it for a fix → TWO current tasks.
    final ran = c.read(tasksProvider).where((t) => t.worker == 0).toList();
    final active = ran.firstWhere((t) => t.status == 'active');
    c.read(tasksProvider.notifier).submitForReview(active.id);
    c.read(tasksProvider.notifier).reject(active.id, reason: 'חסר צילום');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final current = c
        .read(tasksProvider)
        .where((t) =>
            t.worker == 0 && (t.status == 'active' || t.status == 'rejected'))
        .length;
    expect(current, 2, reason: 'one promoted active + one returned for a fix');

    final label = find.text('פעילה');
    await tester.scrollUntilVisible(label, 120,
        scrollable: find.byType(Scrollable).first);
    final stat = find.ancestor(of: label, matching: find.byType(Column)).first;
    expect(find.descendant(of: stat, matching: find.text('2')), findsOneWidget,
        reason: 'the «פעילה» counter shows both current tasks, not a fixed 1');
    expect(find.text('יש לך משימה פעילה'), findsOneWidget);
    expect(find.text('אין משימות פתוחות'), findsNothing);
  });

  testWidgets(
      'a returned task that is the worker\'s ONLY open task is not reported '
      'as «אין משימות פתוחות · פעילה: 0»', (tester) async {
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1': '{"role":"worker","username":"omer",'
          '"displayName":"עומר","demo":false}',
    });
    final c = ProviderContainer(
      overrides: [docsGateOverrideProvider.overrideWith((ref) => true)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: WorkerAppScreen()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // עומר has no active / queued task — only one in review. The contractor
    // returns it for a fix.
    final omer = c.read(tasksProvider).where((t) => t.worker == 1).toList();
    expect(omer.where((t) => t.status == 'active' || t.status == 'pending'),
        isEmpty);
    final inReview = omer.firstWhere((t) => t.status == 'review');
    c.read(tasksProvider.notifier).reject(inReview.id);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final label = find.text('פעילה');
    await tester.scrollUntilVisible(label, 120,
        scrollable: find.byType(Scrollable).first);
    final stat = find.ancestor(of: label, matching: find.byType(Column)).first;
    expect(find.descendant(of: stat, matching: find.text('1')), findsOneWidget);
    expect(find.text('אין משימות פתוחות'), findsNothing);
    expect(find.text('יש לך משימה פעילה'), findsOneWidget);
  });
}
