// Regression — contractor edits a task's steps after the worker ticked some.
//
// Done marks are stored by step INDEX. `editTask` replaced the step list but
// kept the old indexes, so shortening 4 steps to 2 showed the worker
// «✓ 3/2 שלבים» (and `toggleStep` refuses an out-of-range index, so the worker
// could not untick it), and inserting / removing a step in the middle moved
// the ticks onto steps that were never done.
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A task with steps א·ב·ג·ד, of which the worker ticked [done].
  (TasksNotifier, int) seeded(Set<int> done) {
    final n = TasksNotifier(persist: false);
    final id = n.createTask(name: 'התקנת כיור', steps: const ['א', 'ב', 'ג', 'ד']);
    for (final i in done) {
      n.toggleStep(id, i);
    }
    return (n, id);
  }

  TaskItem task(TasksNotifier n, int id) =>
      n.state.firstWhere((t) => t.id == id);

  test('shortening the list never leaves more ticks than steps', () {
    final (n, id) = seeded({0, 1, 2});
    n.editTask(id, steps: const ['א', 'ב']);
    final t = task(n, id);
    expect(t.doneSteps, {0, 1});
    expect(t.doneSteps.length, lessThanOrEqualTo(t.steps.length));
  });

  test('removing a middle step keeps the ticks on the steps that were done', () {
    final (n, id) = seeded({0, 2}); // א and ג done
    n.editTask(id, steps: const ['א', 'ג', 'ד']); // ב removed
    expect(task(n, id).doneSteps, {0, 1}); // still א and ג — not ד
  });

  test('inserting a step in the middle does not tick the new step', () {
    final (n, id) = seeded({0, 1}); // א and ב done
    n.editTask(id, steps: const ['א', 'חדש', 'ב', 'ג', 'ד']);
    expect(task(n, id).doneSteps, {0, 2});
  });

  test('a reworded step starts unticked', () {
    final (n, id) = seeded({0, 1});
    n.editTask(id, steps: const ['א', 'ב — עם סיליקון', 'ג', 'ד']);
    expect(task(n, id).doneSteps, {0});
  });

  test('reordering moves each tick with its step', () {
    final (n, id) = seeded({0});
    n.editTask(id, steps: const ['ד', 'ג', 'ב', 'א']);
    expect(task(n, id).doneSteps, {3});
  });

  test('duplicate step texts: an unchanged save keeps the tick where it was',
      () {
    final n = TasksNotifier(persist: false);
    final id =
        n.createTask(name: 'בדיקה', steps: const ['בדיקה', 'בדיקה', 'סיום']);
    n
      ..toggleStep(id, 1)
      ..editTask(id, name: 'שם חדש', steps: const ['בדיקה', 'בדיקה', 'סיום']);
    expect(task(n, id).doneSteps, {1});
  });

  test('duplicate step texts: one tick marks exactly one remaining step', () {
    final n = TasksNotifier(persist: false);
    final id =
        n.createTask(name: 'בדיקה', steps: const ['בדיקה', 'בדיקה', 'סיום']);
    n
      ..toggleStep(id, 1)
      ..toggleStep(id, 2)
      ..editTask(id, steps: const ['סיום', 'בדיקה', 'בדיקה']);
    // «סיום» moved to 0; the ticked «בדיקה» kept its place at 1.
    expect(task(n, id).doneSteps, {0, 1});
  });

  test('saving the same steps keeps every tick', () {
    final (n, id) = seeded({1, 3});
    n.editTask(id, name: 'שם חדש', steps: const ['א', 'ב', 'ג', 'ד']);
    expect(task(n, id).doneSteps, {1, 3});
  });

  test('an edit that does not send steps leaves the ticks alone', () {
    final (n, id) = seeded({1, 3});
    n.editTask(id, name: 'שם חדש', days: 3);
    expect(task(n, id).doneSteps, {1, 3});
  });

  test('the worker can keep ticking after the edit', () {
    final (n, id) = seeded({0, 1, 2});
    n
      ..editTask(id, steps: const ['א', 'ב'])
      ..toggleStep(id, 1);
    expect(task(n, id).doneSteps, {0});
  });
}
