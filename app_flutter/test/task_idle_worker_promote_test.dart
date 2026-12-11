// A task the contractor creates for (or reassigns to) a worker who has NO
// current task must start — it used to be minted `pending` unconditionally, and
// the only pending→active promotion was the auto-advance inside
// `submitForReview`, which needs that same worker to submit a current task. An
// idle worker has nothing to submit, so the task sat «בתור» forever and the
// worker could neither start nor submit it. Engine-level (no flag / no Firebase).
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/tasks_firebase.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records every write in order, so "created pending, THEN promoted" is checked
/// rather than assumed (firestore.rules only allows an employer create with
/// status == 'pending').
class _RecordingSource implements RemoteCollectionSource {
  final List<(String id, String? status)> writes = [];
  @override
  Stream<List<RemoteDoc>> snapshots() => const Stream.empty();
  @override
  Future<void> set(String id, Map<String, dynamic> data) async =>
      writes.add((id, data['status'] as String?));
  @override
  Future<void> delete(String id) async {}
  @override
  bool get isScoped => false;
}

String _status(TasksNotifier n, int id) =>
    n.state.firstWhere((t) => t.id == id).status;

void main() {
  group('idle worker — a new task starts instead of queueing forever', () {
    test('demo index: worker with no current task → active, and can be worked',
        () {
      final n = TasksNotifier(persist: false);
      // Seed: worker 1 holds only a `review` and a `done` task — nothing current.
      expect(
        n.state.where((t) =>
            t.worker == 1 && (t.status == 'active' || t.status == 'rejected')),
        isEmpty,
      );
      final id = n.createTask(name: 'התקנת ברז גן', worker: 1);
      expect(_status(n, id), 'active');
      // The whole point: the worker can now actually submit it.
      n.submitForReview(id);
      expect(_status(n, id), 'review');
    });

    test('demo index: worker WITH an active task → the new task queues', () {
      final n = TasksNotifier(persist: false);
      // Seed: worker 0 has task 1 active.
      final id = n.createTask(name: 'x');
      expect(_status(n, id), 'pending');
      expect(n.state.where((t) => t.worker == 0 && t.status == 'active').length,
          1);
    });

    test('a rejected (to-redo) task counts as current → the new task queues',
        () {
      final n = TasksNotifier(persist: false);
      final a = n.createTask(name: 'a', assignedWorkerUid: 'wrk-9');
      n.submitForReview(a);
      n.reject(a);
      expect(_status(n, a), 'rejected');
      final b = n.createTask(name: 'b', assignedWorkerUid: 'wrk-9');
      expect(_status(n, b), 'pending');
    });

    test('uid addressing: one worker\'s task never blocks or starts another\'s',
        () {
      final n = TasksNotifier(persist: false);
      // Both carry the 0 default index (the server shape) — seed worker 0 has an
      // active task, which must NOT make a real, idle worker look busy.
      final a = n.createTask(name: 'a', assignedWorkerUid: 'wrk-9');
      expect(_status(n, a), 'active');
      final b = n.createTask(name: 'b', assignedWorkerUid: 'wrk-9');
      expect(_status(n, b), 'pending', reason: 'wrk-9 is now busy with a');
      final c = n.createTask(name: 'c', assignedWorkerUid: 'wrk-7');
      expect(_status(n, c), 'active', reason: 'wrk-7 is a different, idle worker');
      // Submitting a auto-advances b — exactly one current task per worker.
      n.submitForReview(a);
      expect(_status(n, b), 'active');
    });

    test('assignTask: a queued task handed to an idle worker starts', () {
      final n = TasksNotifier(persist: false);
      final id = n.createTask(name: 'x'); // worker 0 is busy → queued
      expect(_status(n, id), 'pending');
      n.assignTask(id, worker: 1); // worker 1 is idle
      expect(_status(n, id), 'active');
    });

    test('assignTask: handed to a busy worker it stays queued', () {
      final n = TasksNotifier(persist: false);
      final a = n.createTask(name: 'a', assignedWorkerUid: 'wrk-9');
      final b = n.createTask(name: 'b'); // demo worker 0, busy → queued
      n.assignTask(b, assignedWorkerUid: 'wrk-9');
      expect(_status(n, a), 'active');
      expect(_status(n, b), 'pending');
    });

    test('assignTask: taking a worker\'s CURRENT task away starts their queue',
        () {
      final n = TasksNotifier(persist: false);
      final a = n.createTask(name: 'a', assignedWorkerUid: 'wrk-9'); // active
      final b = n.createTask(name: 'b', assignedWorkerUid: 'wrk-9'); // queued
      n.assignTask(a, assignedWorkerUid: 'wrk-7');
      expect(_status(n, a), 'active', reason: 'still current, now for wrk-7');
      expect(_status(n, b), 'active', reason: 'wrk-9 was left idle');
    });

    test('assignTask: moving a QUEUED task away changes nothing for the rest',
        () {
      final n = TasksNotifier(persist: false);
      final a = n.createTask(name: 'a', assignedWorkerUid: 'wrk-9'); // active
      final b = n.createTask(name: 'b', assignedWorkerUid: 'wrk-9'); // queued
      final c = n.createTask(name: 'c', assignedWorkerUid: 'wrk-9'); // queued
      n.assignTask(b, assignedWorkerUid: 'wrk-7');
      expect(_status(n, a), 'active');
      expect(_status(n, b), 'active', reason: 'wrk-7 was idle');
      expect(_status(n, c), 'pending', reason: 'wrk-9 is still busy with a');
    });

    test('a worker proposal is untouched — it still waits for approval', () {
      final n = TasksNotifier(persist: false);
      final id = n.proposeTask(name: 'הצעה', worker: 1);
      expect(_status(n, id), 'proposed');
    });
  });

  group('bound to the server repo', () {
    test('created pending, THEN promoted — two ordered writes', () {
      final src = _RecordingSource();
      final n = TasksNotifier(persist: false)
        ..bindRemote(FirebaseTasksRepository(source: src));
      final id = n.createTask(
          name: 'משימת-שרת', assignedWorkerUid: 'wrk-9', employerId: 'emp-1');
      expect(_status(n, id), 'active');
      expect(
        src.writes.where((w) => w.$1 == '$id').map((w) => w.$2).toList(),
        ['pending', 'active'],
        reason: 'the create must be `pending` (rules), the start a later update',
      );
    });

    test('an UNASSIGNED task (contractor-opened defect) is not started', () {
      final src = _RecordingSource();
      final n = TasksNotifier(persist: false)
        ..bindRemote(FirebaseTasksRepository(source: src));
      final id = n.createTask(name: 'נזילה', kind: 'defect', employerId: 'emp-1');
      expect(_status(n, id), 'pending');
      // …until the contractor assigns it to an idle worker.
      n.assignTask(id, assignedWorkerUid: 'wrk-9');
      expect(_status(n, id), 'active');
    });
  });
}
