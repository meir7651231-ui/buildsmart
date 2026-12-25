// Regression: with no reception a Firestore write only completes on the
// server's ack, so `repo.save` stays pending. `stampCourierClock` is awaited
// BEFORE the order advance (courier_delivery_detail_sheet · persona_pod_sheet),
// so an unbounded wait left «נמסר» doing nothing until the network came back.
// The stamp is best-effort by contract — it must return within a bounded wait.
import 'dart:async';

import 'package:buildsmart/data/repositories/courier_clock_repository.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/state/courier_clock.dart';
import 'package:flutter_test/flutter_test.dart';

/// A source that behaves like Firestore OFFLINE: the cached read answers, the
/// write is accepted locally but its Future never completes (no server ack).
class _OfflineSource implements RemoteCollectionSource {
  final Map<String, Map<String, dynamic>> queued = {};
  bool hangRead = false;

  @override
  Stream<List<RemoteDoc>> snapshots() => hangRead
      ? StreamController<List<RemoteDoc>>().stream
      : Stream<List<RemoteDoc>>.value(const []);

  @override
  Future<void> set(String id, Map<String, dynamic> data) {
    queued[id] = data;
    return Completer<void>().future; // never acked
  }

  @override
  Future<void> delete(String id) async {}

  @override
  bool get isScoped => true;
}

class _OnlineSource implements RemoteCollectionSource {
  final Map<String, Map<String, dynamic>> docs = {};

  @override
  Stream<List<RemoteDoc>> snapshots() => Stream<List<RemoteDoc>>.value(
        [for (final e in docs.entries) RemoteDoc(e.key, e.value)],
      );

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    docs[id] = {...?docs[id], ...data};
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);

  @override
  bool get isScoped => true;
}

void main() {
  const wait = Duration(milliseconds: 40);

  test('offline (write never acked): the stamp returns, and the write is '
      'still handed to the SDK queue', () async {
    final src = _OfflineSource();
    final repo = CourierClockRepository(src, uid: 'c-1');

    await stampCourierClock('BS-7', delivered: true, repo: repo, serverWait: wait)
        .timeout(const Duration(seconds: 5),
            onTimeout: () => fail('stampCourierClock hung on an un-acked '
                'write — the delivery advance behind it never runs'));

    final entries = src.queued['c-1']!['entries'] as Map;
    expect((entries['BS-7'] as Map)['deliveredAt'], isNotNull,
        reason: 'the stamp was written (queued), only the ack is missing');
  });

  test('a read that never answers does not block the advance either',
      () async {
    final src = _OfflineSource()..hangRead = true;
    final repo = CourierClockRepository(src, uid: 'c-1');

    await stampCourierClock('BS-7', pickedUp: true, repo: repo, serverWait: wait)
        .timeout(const Duration(seconds: 5),
            onTimeout: () => fail('stampCourierClock hung on the read'));
  });

  test('online: the stamp is saved before the call returns (unchanged)',
      () async {
    final src = _OnlineSource();
    final repo = CourierClockRepository(src, uid: 'c-1');

    await stampCourierClock('BS-7', pickedUp: true, repo: repo);
    await stampCourierClock('BS-7', delivered: true, repo: repo);

    final e = (src.docs['c-1']!['entries'] as Map)['BS-7'] as Map;
    expect(e['pickedUpAt'], isNotNull);
    expect(e['deliveredAt'], isNotNull);
  });

  test('the production wait is short enough to feel like a tap', () {
    expect(kCourierClockServerWait, lessThanOrEqualTo(const Duration(seconds: 3)));
  });
}
