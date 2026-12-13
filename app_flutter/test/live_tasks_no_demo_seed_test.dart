// #live-finance-tasks-seed — on a LIVE server build
// (`useFirebaseBackend && !kSeedFreshBackend`) the `tasks` cache must be born
// EMPTY: the five demo tasks (`buildTasksSeed()`) must never be shown to a real
// manager (the unscoped god view keeps the seed on a first-empty snapshot), and
// approving one must never write a demo doc into the real collection.
//
// NO Firebase here: a hand-rolled fake source, unscoped like the manager's
// whole-collection listen.

import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/tasks_firebase.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSource implements RemoteCollectionSource {
  final _controller = StreamController<List<RemoteDoc>>.broadcast();

  /// Ids of every remote `set`, in arrival order.
  final List<String> setIds = [];

  void emit(List<RemoteDoc> docs) => _controller.add(docs);

  @override
  Stream<List<RemoteDoc>> snapshots() => _controller.stream;

  @override
  Future<void> set(String id, Map<String, dynamic> data) async =>
      setIds.add(id);

  @override
  Future<void> delete(String id) async {}

  @override
  bool get isScoped => false;

  Future<void> close() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSource src;

  FirebaseTasksRepository make({bool? live, bool? seedFresh}) {
    final r = FirebaseTasksRepository(
      source: src,
      live: live,
      seedFresh: seedFresh,
    );
    addTearDown(r.dispose);
    return r;
  }

  setUp(() {
    src = _FakeSource();
    addTearDown(src.close);
  });

  final demo = buildTasksSeed();

  test('premise: the demo seed really carries tasks', () {
    expect(demo, isNotEmpty);
  });

  group('LIVE server — no demo tasks', () {
    test('the cache is born EMPTY', () {
      final r = make(live: true, seedFresh: false);
      expect(r.seed, isEmpty);
      expect(r.all(), isEmpty);
    });

    test('an EMPTY first snapshot stays empty and pushes NOTHING', () async {
      final r = make(live: true, seedFresh: false)..attach();
      src.emit(const []);
      await Future<void>.delayed(Duration.zero);

      expect(r.all(), isEmpty);
      expect(src.setIds, isEmpty);
    });

    test('a REAL task from the server is shown — and only it', () async {
      final r = make(live: true, seedFresh: false)..attach();
      final doc = demo.first.toJson()
        ..remove('id')
        ..['name'] = 'משימה אמיתית';
      src.emit([RemoteDoc('41', doc)]);
      await Future<void>.delayed(Duration.zero);

      expect(r.all().map((t) => t.id), [41]);
      expect(r.all().single.name, 'משימה אמיתית');
    });
  });

  group('demo / dev-seed — unchanged', () {
    test('default flags (tests / demo): born with the demo tasks', () {
      final r = make();
      expect(r.all().map((t) => t.id), demo.map((t) => t.id));
    });

    test('live:false keeps the demo tasks', () {
      final r = make(live: false, seedFresh: false);
      expect(r.all().length, demo.length);
    });

    test('SEED_FRESH_BACKEND on a live server keeps the demo tasks and seeds '
        'an empty backend', () async {
      final r = make(live: true, seedFresh: true)..attach();
      expect(r.all().length, demo.length);
      src.emit(const []);
      await Future<void>.delayed(Duration.zero);

      expect(r.all().length, demo.length);
    });
  });
}
