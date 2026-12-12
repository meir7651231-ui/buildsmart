// #live-stock-customers-seed — on a LIVE server build
// (`useFirebaseBackend && !kSeedFreshBackend`) the `customers` cache must be
// born EMPTY: the four demo customers (`mgrCustomerList()`) must never reach a
// real manager's list / dashboard / copilot grounding / search, nor lend their
// demo `used` / `orderCount` to a real buyer through the `computeCredit`
// fallback.
//
// NO Firebase here: the hand-rolled fake source of `customers_firebase_repo_test`
// (unscoped — the whole-collection listen where the base KEEPS the seed on a
// first-empty snapshot, which is exactly the path that leaked the demo rows).

import 'dart:async';

import 'package:buildsmart/data/repositories/customers_firebase.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/logic/manager_dashboard.dart';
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

  FirebaseCustomersRepository make({bool? live, bool? seedFresh}) {
    final r = FirebaseCustomersRepository(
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

  final seedCustomers = mgrCustomerList();
  // The top-spend demo buyer — real demo numbers, so a leak is non-zero.
  final seedName = seedCustomers.first.name;

  test('premise: the demo seed really carries non-zero numbers', () {
    expect(seedCustomers.length, 4);
    expect(seedCustomers.first.totalSpend, greaterThan(0));
    expect(seedCustomers.first.orderCount, greaterThan(0));
  });

  group('LIVE server — no demo customers seed', () {
    test('the cache is born EMPTY; byName(seed name) is null', () {
      final r = make(live: true, seedFresh: false);
      expect(r.seed, isEmpty);
      expect(r.all(), isEmpty);
      expect(r.byName(seedName), isNull);
    });

    test('an EMPTY first snapshot stays empty and pushes NOTHING', () async {
      final r = make(live: true, seedFresh: false)..attach();
      src.emit(const []);
      await Future<void>.delayed(Duration.zero);

      expect(r.all(), isEmpty);
      expect(src.setIds, isEmpty);
    });

    test('computeCredit fallback reports NO demo used/orderCount for a real '
        'buyer whose name matches a seed name', () async {
      final r = make(live: true, seedFresh: false); // no gateway → fallback
      final res = await r.computeCredit(seedName);
      expect(res.name, seedName);
      expect(res.used, 0);
      expect(res.orderCount, 0);
      expect(res.creditLimit, 0);
    });

    test('a REAL doc shows (and feeds the computeCredit fallback)', () async {
      final r = make(live: true, seedFresh: false)..attach();
      src.emit([
        const RemoteDoc('לקוח אמיתי', {
          'name': 'לקוח אמיתי',
          'used': 777,
          'creditLimit': 9000,
          'orderCount': 3,
        }),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(r.all().map((c) => c.name).toList(), ['לקוח אמיתי']);
      expect(r.byName(seedName), isNull);
      final res = await r.computeCredit('לקוח אמיתי');
      expect(res.used, 777);
      expect(res.orderCount, 3);
      expect(src.setIds, isEmpty); // a read path writes nothing
    });
  });

  group('demo / dev-seed / default — the seed is KEPT (zero regression)', () {
    List<String> names(FirebaseCustomersRepository r) =>
        r.all().map((c) => c.name).toList();
    final seedNames = seedCustomers.map((c) => c.name).toList();

    test('live:false keeps the four demo customers', () {
      expect(names(make(live: false)), seedNames);
    });

    test('live:true + seedFresh:true keeps the four demo customers', () {
      expect(names(make(live: true, seedFresh: true)), seedNames);
    });

    test('the default constructor (Firebase-free suite) keeps the seed', () {
      final r = make();
      expect(names(r), seedNames);
      expect(r.byName(seedName)?.totalSpend, seedCustomers.first.totalSpend);
    });
  });
}
