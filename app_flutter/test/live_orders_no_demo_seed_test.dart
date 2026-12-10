// LIVE BACKEND — no demo orders.
//
// The Firestore orders repo used to be born with the four demo orders
// (BS-1039..1042) on EVERY backend. For an unscoped listener (the manager) on a
// live, empty `orders` collection they stayed on screen, and «קדם» / a claim
// then `set` a demo order into the REAL collection. A live backend must be
// honest-empty; the demo build (and SEED_FRESH_BACKEND) keep the seed.
//
// No Firebase: the seam is a hand-rolled fake that records every write.

import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/orders_firebase.dart';
import 'package:buildsmart/state/orders_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSource implements RemoteCollectionSource {
  final _controller = StreamController<List<RemoteDoc>>.broadcast();
  final List<String> setIds = [];
  final List<String> deletes = [];

  void emit(List<RemoteDoc> docs) => _controller.add(docs);

  @override
  Stream<List<RemoteDoc>> snapshots() => _controller.stream;

  @override
  Future<void> set(String id, Map<String, dynamic> data) async =>
      setIds.add(id);

  @override
  Future<void> delete(String id) async => deletes.add(id);

  @override
  bool get isScoped => false; // the manager's whole-collection listen

  Future<void> close() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ({_FakeSource src, FirebaseOrdersRepository repo}) make({
    required bool live,
    bool seedFresh = false,
  }) {
    final src = _FakeSource();
    final repo = FirebaseOrdersRepository(
      source: src,
      live: live,
      seedFresh: seedFresh,
    )..attach();
    addTearDown(src.close);
    addTearDown(repo.dispose);
    return (src: src, repo: repo);
  }

  group('live backend (unscoped / manager listen)', () {
    test('is born EMPTY — no demo order before the first snapshot', () {
      final t = make(live: true);
      expect(t.repo.all(), isEmpty);
      expect(t.repo.byId('BS-1042'), isNull);
    });

    test('an empty first snapshot keeps it empty and writes nothing', () async {
      final t = make(live: true);
      t.src.emit(const []);
      await Future<void>.delayed(Duration.zero);
      expect(t.repo.all(), isEmpty);
      expect(t.src.setIds, isEmpty);
    });

    test('advance / setStage / claim of a demo id never reach the collection',
        () async {
      final t = make(live: true);
      t.src.emit(const []);
      await Future<void>.delayed(Duration.zero);

      t.repo.advance('BS-1042');
      t.repo.setStage('BS-1041', 'delivered');
      t.repo.claimStore('BS-1040', 'store-uid');
      t.repo.claimCourier('BS-1039', 'courier-uid');
      t.repo.resetToSeed();
      await Future<void>.delayed(Duration.zero);

      expect(t.src.setIds, isEmpty,
          reason: 'a demo order must never be written to the real `orders`');
      expect(t.repo.all(), isEmpty);
    });

    test('real orders from the server still show and can be advanced',
        () async {
      final t = make(live: true);
      t.src.emit(const [
        RemoteDoc('BS-2001', {
          'contractorId': 'דני',
          'siteAddress': 'הרצל 5',
          'items': 2,
          'sum': 300,
          'stage': 'new',
          'ts': '2026-12-01T08:00:00.000',
        }),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(t.repo.all().map((o) => o.id), ['BS-2001']);

      t.repo.advance('BS-2001');
      await Future<void>.delayed(Duration.zero);
      expect(t.src.setIds, ['BS-2001']);
    });
  });

  group('the demo seed is kept where it belongs', () {
    test('demo build (not live) is still born with the four seed orders', () {
      final t = make(live: false);
      expect(t.repo.all().map((o) => o.id).toSet(),
          kOrdersEngineSeed.map((o) => o.id).toSet());
      expect(t.repo.all(), hasLength(4));
    });

    test('SEED_FRESH_BACKEND on a live backend keeps the seed (opt-in)', () {
      final t = make(live: true, seedFresh: true);
      expect(t.repo.all(), hasLength(kOrdersEngineSeed.length));
    });

    test('default constructor (tests / demo: Firebase off) keeps the seed', () {
      final src = _FakeSource();
      final repo = FirebaseOrdersRepository(source: src);
      addTearDown(src.close);
      addTearDown(repo.dispose);
      expect(repo.all(), hasLength(kOrdersEngineSeed.length));
    });
  });
}
