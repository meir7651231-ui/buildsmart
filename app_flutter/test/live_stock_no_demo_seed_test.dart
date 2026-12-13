// #live-stock-customers-seed — on a LIVE server build
// (`useFirebaseBackend && !kSeedFreshBackend`) the `stock` cache must be born
// EMPTY: the 11 demo rows (STK-00..10) must never be shown to a real user, and
// `move()` must never write a demo row into the real collection.
//
// NO Firebase here: the hand-rolled fake source of `stock_firebase_repo_test`
// (unscoped — the whole-collection listen where the base KEEPS the seed on a
// first-empty snapshot, which is exactly the path that leaked the demo rows).

import 'dart:async';

import 'package:buildsmart/data/phaseb_seeds.dart' show kStockDemo;
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/stock_firebase.dart';
import 'package:buildsmart/screens/stock_screen.dart' show StockNotifier;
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

  FirebaseStockRepository make({bool? live, bool? seedFresh}) {
    final r = FirebaseStockRepository(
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

  final demoName = kStockDemo.keys.first;

  group('LIVE server — no demo stock seed', () {
    test('the cache is born EMPTY (no STK-## demo rows)', () {
      final r = make(live: true, seedFresh: false);
      expect(r.seed, isEmpty);
      expect(r.cached(), isEmpty);
      expect(r.stockDemo(), isEmpty);
    });

    test('an EMPTY first snapshot stays empty and pushes NOTHING', () async {
      final r = make(live: true, seedFresh: false)..attach();
      src.emit(const []);
      await Future<void>.delayed(Duration.zero);

      expect(r.stockDemo(), isEmpty);
      expect(src.setIds, isEmpty);
    });

    test('move() of a demo name writes NOTHING to the real collection',
        () async {
      final r = make(live: true, seedFresh: false)
        ..attach()
        ..move(demoName); // before any snapshot
      src.emit(const []);
      await Future<void>.delayed(Duration.zero);
      r.move(demoName); // after the empty snapshot
      await Future<void>.delayed(Duration.zero);

      expect(r.stockDemo(), isEmpty);
      expect(src.setIds, isEmpty);
    });

    test('a REAL doc shows, and a move on it writes exactly that id',
        () async {
      final r = make(live: true, seedFresh: false)..attach();
      src.emit([
        const RemoteDoc('REAL-1', {
          'sku': 'REAL-1',
          'name': 'צינור אמיתי',
          'qty': 4,
          'location': 'warehouse',
          'projectId': 'p1',
        }),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(r.stockDemo(), {'צינור אמיתי': 'warehouse'});

      r.move('צינור אמיתי');
      expect(r.stockDemo(), {'צינור אמיתי': 'site'});
      r.move(demoName); // a demo name is unknown on live → no-op
      await Future<void>.delayed(Duration.zero);

      expect(src.setIds, ['REAL-1']);
    });

    test('a StockNotifier bound to the live repo has EMPTY state', () async {
      final r = make(live: true, seedFresh: false);
      // `stockProvider` passes kStockDemo as the genesis for a non-local repo;
      // the bind must replace it with the (empty) live cache.
      final n = StockNotifier(kStockDemo, r);
      addTearDown(n.dispose);
      expect(n.state, isEmpty);

      n.move(demoName);
      await Future<void>.delayed(Duration.zero);
      expect(n.state, isEmpty);
      expect(src.setIds, isEmpty);
    });
  });

  group('demo / dev-seed / default — the seed is KEPT (zero regression)', () {
    test('live:false keeps the 11 demo rows', () {
      final r = make(live: false);
      expect(r.stockDemo(), kStockDemo);
      expect(r.stockDemo().length, 11);
    });

    test('live:true + seedFresh:true keeps the 11 demo rows', () {
      final r = make(live: true, seedFresh: true);
      expect(r.stockDemo(), kStockDemo);
      expect(r.stockDemo().length, 11);
    });

    test('the default constructor (Firebase-free suite) keeps the 11 rows', () {
      final r = make();
      expect(r.stockDemo(), kStockDemo);
      expect(r.stockDemo().length, 11);
    });
  });
}
