// TASKS_SERVER: the task id IS the global Firestore doc-id (`tasks/{id}`), but
// the engine only holds the caller's uid-SCOPED slice. A scoped `max+1` made
// every contractor with no tasks yet mint `tasks/1` — colliding with another
// party's doc, denied by the rules as an update, swallowed by the guarded
// write, and the new task vanished. Pinned: shared ids are unique per create
// and never fall back to the scoped sequence; the local path keeps `max+1`.
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bound-repo surface the engine uses: ChangeNotifier + `all()` + `upsert`.
class _ScopedRepo extends ChangeNotifier {
  final List<TaskItem> items = [];
  List<TaskItem> all() => List.unmodifiable(items);
  void upsert(TaskItem t) {
    items
      ..removeWhere((x) => x.id == t.id)
      ..add(t);
    notifyListeners();
  }
}

void main() {
  group('nextTaskId', () {
    test('local: max+1 (1 on empty) — the verbatim device sequence', () {
      expect(nextTaskId(const [], shared: false, nowMs: 1733300000000), 1);
      expect(nextTaskId(const [1, 5, 3], shared: false, nowMs: 1733300000000), 6);
    });

    test('shared: the creation ms — never the scoped 1 / max+1', () {
      expect(nextTaskId(const [], shared: true, nowMs: 1733300000000),
          1733300000000);
      expect(nextTaskId(const [4], shared: true, nowMs: 1733300000000),
          1733300000000);
    });

    test('shared: two creates in the same ms stay distinct (max+1 floor)', () {
      expect(
          nextTaskId(const [1733300000000], shared: true, nowMs: 1733300000000),
          1733300000001);
    });
  });

  group('TasksNotifier bound to a scoped server repo', () {
    test("a contractor with NO tasks does not mint tasks/1 (another's doc)",
        () {
      final before = DateTime.now().millisecondsSinceEpoch;
      final repo = _ScopedRepo(); // B's scoped slice: empty
      final n = TasksNotifier(persist: false)..bindRemote(repo);
      addTearDown(n.dispose);
      expect(n.state, isEmpty);

      final id = n.createTask(name: 'יציקת רצפה', employerId: 'contractor-b');
      expect(id, isNot(1));
      expect(id, greaterThanOrEqualTo(before));
      expect(repo.items.single.id, id);
      expect(n.state.single.name, 'יציקת רצפה');

      final id2 = n.createTask(name: 'טיח', employerId: 'contractor-b');
      expect(id2, greaterThan(id), reason: 'distinct + ascending');
    });

    test("a worker's proposal does not reuse its scoped max+1", () {
      final repo = _ScopedRepo()
        ..items.add(const TaskItem(
          id: 7,
          name: 'קיים',
          detail: '',
          worker: 2,
          status: 'active',
          days: 1,
          steps: [],
        ));
      final n = TasksNotifier(persist: false)..bindRemote(repo);
      addTearDown(n.dispose);
      final id = n.proposeTask(name: 'הצעה', worker: 2);
      expect(id, isNot(8));
      expect(repo.items.map((t) => t.id), containsAll([7, id]));
    });

    test('unbound (local/demo) keeps max+1 over the seed', () {
      final n = TasksNotifier(persist: false);
      addTearDown(n.dispose);
      final maxSeed = n.state.map((t) => t.id).reduce((a, b) => a > b ? a : b);
      expect(n.createTask(name: 'חדש'), maxSeed + 1);
    });
  });
}
