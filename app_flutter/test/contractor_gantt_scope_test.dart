// Contractor Gantt scope under TASKS_SERVER (nightly 2026-11-30).
//
// BUG: tasks_gantt_sheet filtered the contractor's tasks by the hard-coded demo
// constant `kDemoContractorId`, while tasks_screen STAMPS new tasks (and scopes
// its own queues) with `authoringEmployerId(ref)` — the REAL contractor uid when
// TASKS_SERVER + Firebase are on. So under the server flag every task the
// contractor authored was stamped `<uid>` and the Gantt showed it nothing.
//
// FIX: the sheet scopes by `authoringEmployerId(ref)` via the pure
// `contractorGanttTasks` helper. The flag is a compile-time const (and tests
// never initialise Firebase), so the scope is pinned through the pure helper
// with a real-looking uid + a source guard that the sheet feeds it the
// authoring identity rather than the demo constant.
import 'dart:io';

import 'package:buildsmart/screens/tasks_gantt_sheet.dart';
import 'package:buildsmart/state/board_auth.dart' show kDemoContractorId;
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter_test/flutter_test.dart';

TaskItem _t(int id, String employerId) => TaskItem(
      id: id,
      name: 'משימה $id',
      detail: '',
      worker: 0,
      status: 'pending',
      days: 1,
      steps: const [],
      employerId: employerId,
    );

void main() {
  final all = [
    _t(1, ''), // verbatim seed — unstamped
    _t(2, 'uid-contractor-A'), // authored by A on the server path
    _t(3, 'uid-contractor-B'), // another contractor's task
    _t(4, kDemoContractorId), // demo-stamped
  ];

  test('server path: the real contractor uid sees its own tasks + seeds only',
      () {
    final ids = [
      for (final t in contractorGanttTasks(all, 'uid-contractor-A')) t.id
    ];
    expect(ids, [1, 2]);
  });

  test('demo path (flag off): kDemoContractorId scope is unchanged', () {
    final ids = [
      for (final t in contractorGanttTasks(all, kDemoContractorId)) t.id
    ];
    expect(ids, [1, 4]);
  });

  test('the sheet scopes by authoringEmployerId, not the demo constant', () {
    final src =
        File('lib/screens/tasks_gantt_sheet.dart').readAsStringSync();
    expect(src, contains('contractorGanttTasks(all, authoringEmployerId(ref))'));
    expect(
      RegExp(r'employerId\s*==\s*kDemoContractorId').hasMatch(src),
      isFalse,
      reason: 'a hard-coded demo id hides every server-stamped task',
    );
  });
}
