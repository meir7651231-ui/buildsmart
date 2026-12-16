// `carts/{uid}` is ONE server doc holding the whole cart; every change
// merge-writes `lines`, which REPLACES the array. SmartCartNotifier used to
// (a) DISCARD the server cart when an add landed before the first read
// resolved (the PersistOnWrite latch), and (b) treat a failed / cache-empty
// read as an empty cart — either way the next write left the saved cart
// holding just the new line. Second device, reinstall, or a slow network.
// Pinned Firebase-free through the real repository over a controllable fake.
import 'dart:async';

import 'package:buildsmart/data/repositories/carts_repository.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter_test/flutter_test.dart';

/// A one-doc server whose FIRST read is held until [release] (or failed via
/// [fail]) — later reads answer immediately. Records every write.
class _GatedSource implements RemoteCollectionSource {
  final Map<String, Map<String, dynamic>> docs = {};
  final List<Map<String, dynamic>> writes = [];
  Completer<void>? _gate = Completer<void>();
  StateError? _error;

  void release() => _gate?.complete();
  void fail(StateError e) {
    _error = e;
    _gate?.complete();
  }

  @override
  Stream<List<RemoteDoc>> snapshots() async* {
    final g = _gate;
    if (g != null) await g.future;
    final err = _error;
    if (err != null) {
      _error = null;
      _gate = null; // the retry reads normally
      throw err;
    }
    _gate = null;
    yield [for (final e in docs.entries) RemoteDoc(e.key, e.value)];
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    writes.add(data);
    docs[id] = {...?docs[id], ...data}; // merge:true — `lines` is REPLACED
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);

  @override
  bool get isScoped => true;
}

/// The real adapter's offline shape: `snapshots()` answers at once with the
/// cache-EMPTY list, while the confirmed stream waits for the server.
class _CacheEmptySource extends _GatedSource
    implements ConfirmedSnapshotSource {
  final _server = Completer<void>();
  void reconnect() => _server.complete();

  @override
  Stream<List<RemoteDoc>> snapshots() => Stream.value(const []);

  @override
  Stream<List<RemoteDoc>> confirmedSnapshots() async* {
    await _server.future;
    yield [for (final e in docs.entries) RemoteDoc(e.key, e.value)];
  }
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

SmartCartLine _line(String key, {int qty = 1}) => SmartCartLine(
      productKey: key,
      productName: 'מוצר $key',
      productEmoji: '🔩',
      brandName: 'ליפסקי',
      brandPrice: 100,
      productQty: qty,
      accessories: const [],
    );

void main() {
  const uid = 'u-1';

  Map<String, dynamic> savedCart() => {
        'lines': [for (final k in ['a', 'b', 'c']) _line(k).toJson()],
      };
  List<String> keysIn(Map<String, dynamic> doc) => [
        for (final l in doc['lines'] as List)
          (l as Map<String, dynamic>)['productKey'] as String,
      ];

  SmartCartNotifier build(RemoteCollectionSource src) {
    final n = SmartCartNotifier(CartsRepository(src, currentUid: uid));
    addTearDown(n.dispose);
    return n;
  }

  group('server cart — an add never wipes the saved cart', () {
    test('add BEFORE the first read lands → saved cart + the new line',
        () async {
      final src = _GatedSource()..docs[uid] = savedCart();
      final n = build(src)..add(_line('new')); // the read is still in flight
      await _settle();
      expect(src.writes, isEmpty,
          reason: 'no whole-cart write before the server cart was read');
      expect(n.state.map((l) => l.productKey), ['new'],
          reason: 'the add is live in the UI meanwhile');

      src.release();
      await _settle();
      expect(keysIn(src.docs[uid]!), ['a', 'b', 'c', 'new']);
      expect(n.state.map((l) => l.productKey), ['a', 'b', 'c', 'new'],
          reason: 'the late server cart is merged, not discarded');
    });

    test('offline cache-EMPTY read: nothing is written until the server '
        'answers, then saved cart + the new line', () async {
      final src = _CacheEmptySource()..docs[uid] = savedCart();
      final n = build(src);
      await _settle();

      n.add(_line('new'));
      await _settle();
      expect(src.writes, isEmpty, reason: 'cache-empty is not "empty cart"');

      src.reconnect();
      await _settle();
      expect(keysIn(src.docs[uid]!), ['a', 'b', 'c', 'new']);
    });

    test('a FAILED read blocks the write; the next change reads + merges',
        () async {
      final src = _GatedSource()..docs[uid] = savedCart();
      final n = build(src)..add(_line('new'));
      src.fail(StateError('unavailable'));
      await _settle();
      expect(src.writes, isEmpty, reason: 'unknown ≠ empty — never overwrite');
      expect(keysIn(src.docs[uid]!), ['a', 'b', 'c']);
      expect(n.state.single.productKey, 'new', reason: 'the add stays live');

      n.add(_line('new2')); // next persist → retry read
      await _settle();
      expect(keysIn(src.docs[uid]!), ['a', 'b', 'c', 'new', 'new2']);
    });

    test('untouched: the server cart simply loads (no write)', () async {
      final src = _GatedSource()..docs[uid] = savedCart();
      final n = build(src);
      src.release();
      await _settle();
      expect(n.state.map((l) => l.productKey), ['a', 'b', 'c']);
      expect(src.writes, isEmpty);
    });

    test('after the read, edits persist exactly (remove · qty · clear)',
        () async {
      final src = _GatedSource()..docs[uid] = savedCart();
      final n = build(src);
      src.release();
      await _settle();

      n.remove(0);
      await _settle();
      expect(keysIn(src.docs[uid]!), ['b', 'c']);
      n.setLineQty(0, 5);
      await _settle();
      final first = (src.docs[uid]!['lines'] as List).first as Map;
      expect(first['productQty'], 5);
      n.clear();
      await _settle();
      expect(keysIn(src.docs[uid]!), isEmpty);
    });

    test('clear BEFORE the read lands (checkout / "נקה"): the saved cart does '
        'not come back', () async {
      final src = _GatedSource()..docs[uid] = savedCart();
      final n = build(src)
        ..add(_line('new'))
        ..clear();
      src.release();
      await _settle();
      expect(n.state, isEmpty, reason: 'a cleared cart stays cleared');
      expect(keysIn(src.docs[uid]!), isEmpty);
    });

    test('project switch (loadSnapshot) BEFORE the read lands: the other '
        "project's saved lines are not mixed in", () async {
      final src = _GatedSource()..docs[uid] = savedCart();
      final n = build(src)..loadSnapshot([_line('p2-x')]);
      src.release();
      await _settle();
      expect(n.state.map((l) => l.productKey), ['p2-x']);
      expect(keysIn(src.docs[uid]!), ['p2-x']);
    });

    test('no doc yet (new user): the first add is saved', () async {
      final src = _GatedSource();
      final n = build(src);
      src.release();
      await _settle();
      n.add(_line('first'));
      await _settle();
      expect(keysIn(src.docs[uid]!), ['first']);
    });

    test('a doc that was read but does not decode is an empty cart, and the '
        'cart keeps saving (writes are not blocked forever)', () async {
      final src = _GatedSource()
        ..docs[uid] = {
          'lines': ['garbage'],
        };
      final n = build(src);
      src.release();
      await _settle();
      expect(n.state, isEmpty);
      n.add(_line('first'));
      await _settle();
      expect(keysIn(src.docs[uid]!), ['first']);
    });
  });
}
