// Nightly 2026-11-29 — under TASKS_SERVER the server snapshot must not be
// mirrored into the unscoped device key `bs.tasks-runtime.v1`.
//
// While bound, every refresh did `state = r.all()` and the setter persisted all
// non-seed tasks (for a manager: the whole org) to that key. After sign-out —
// or a store/courier signing in on the same device — `tasksRepositoryProvider`
// yields null, the provider rebuilds a LOCAL engine, and its `_load()` restored
// the previous person's tasks from the key. RED without the `_remote == null`
// guard in `_persist` + the purge in `bindRemote`.
import 'dart:convert';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/tasks_firebase.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSource implements RemoteCollectionSource {
  @override
  Stream<List<RemoteDoc>> snapshots() => const Stream.empty();
  @override
  Future<void> set(String id, Map<String, dynamic> data) async {}
  @override
  Future<void> delete(String id) async {}
  @override
  bool get isScoped => false;
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a server-bound session leaves no task on the device for the next one',
      () async {
    SharedPreferences.setMockInitialValues({});
    // User A — bound to the server repo; creates a private task.
    final repo = FirebaseTasksRepository(source: _FakeSource());
    final a = TasksNotifier()..bindRemote(repo);
    await _settle();
    final id = a.createTask(name: 'משימה פרטית של A', employerId: 'uid-A');
    await _settle();
    expect(a.state.any((t) => t.id == id), isTrue);

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kTasksRuntimeKey);
    expect(raw == null || !raw.contains('משימה פרטית של A'), isTrue,
        reason: 'server tasks must not be copied to the unscoped device key');

    // Sign-out / store user: the provider rebuilds an UNBOUND local engine.
    final b = TasksNotifier();
    await _settle();
    expect(b.state.any((t) => t.name == 'משימה פרטית של A'), isFalse,
        reason: "the next person must not inherit A's tasks");
  });

  test('binding purges a runtime copy left by an older build', () async {
    final leaked = TaskItem(
      id: 9999,
      name: 'דליפה ישנה',
      detail: '',
      worker: 0,
      status: 'active',
      days: 1,
      steps: const [],
    );
    SharedPreferences.setMockInitialValues({
      kTasksRuntimeKey: jsonEncode([leaked.toJson()]),
    });
    final repo = FirebaseTasksRepository(source: _FakeSource());
    TasksNotifier().bindRemote(repo);
    await _settle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(kTasksRuntimeKey), isNull);

    final local = TasksNotifier();
    await _settle();
    expect(local.state.any((t) => t.id == 9999), isFalse);
  });

  test('local (unbound) path still persists runtime tasks across a restart',
      () async {
    SharedPreferences.setMockInitialValues({});
    final n = TasksNotifier();
    await _settle();
    final id = n.createTask(name: 'משימה מקומית', employerId: 'emp');
    await _settle();
    final restarted = TasksNotifier();
    await _settle();
    expect(restarted.state.any((t) => t.id == id), isTrue);
  });
}
