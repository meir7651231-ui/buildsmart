// Regression: the AI site summary («✨ סכם התקדמות עם AI») counted defects from
// `siteSnagsProvider` — a store whose screen was removed, so nothing writes to
// it and it stays frozen on its 2-row seed. The contractor opens and closes
// REAL defects through the «רשימת ליקויים» tile (the tasks engine,
// `defectsProvider`), and the summary kept saying "2 פתוחים · 0 טופלו".
// The summary must count the same live list the tile shows.
import 'package:buildsmart/screens/site_hub_screen.dart';
import 'package:buildsmart/state/site_hub_state.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the summary counts follow the live defects, not the snag seed',
      (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Consumer(builder: (_, r, __) {
          ref = r;
          return const SizedBox();
        }),
      ),
    ));
    await tester.pumpAndSettle();

    final tasks = ref.read(tasksProvider.notifier);
    final before = siteLiveDefectCounts(ref);

    // The contractor opens a defect (what the defects sheet does).
    final id = tasks.createTask(
        name: 'נזילה בקומה 2',
        kind: 'defect',
        severity: 'גבוה',
        // an idle worker, so the defect starts «פעיל» and can be fixed below
        assignedWorkerUid: 'w-idle');
    var now = siteLiveDefectCounts(ref);
    expect(now.open, before.open + 1, reason: 'a newly opened defect is open');
    expect(now.fixed, before.fixed);

    // A regular task is not a defect.
    tasks.createTask(name: 'צביעת חדר מדרגות');
    expect(siteLiveDefectCounts(ref).open, before.open + 1);

    // Worker fixes it, contractor approves → handled.
    tasks
      ..startWork(id)
      ..submitForReview(id)
      ..approve(id);
    expect(ref.read(tasksProvider).firstWhere((t) => t.id == id).status, 'done',
        reason: 'guard: the lifecycle really reached done');
    now = siteLiveDefectCounts(ref);
    expect(now.open, before.open);
    expect(now.fixed, before.fixed + 1);

    final lines = siteSummaryReportLines(const [], now, const []);
    expect(lines,
        contains('🔧 ליקויים: ${now.open} פתוחים · ${now.fixed} טופלו'));

    // The orphaned snag store did not move — it can no longer feed the line.
    expect(ref.read(siteSnagsProvider).where((s) => s.status == 'טופל'),
        isEmpty);
  });
}
