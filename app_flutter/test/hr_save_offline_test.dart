// Regression — saving a certificate / training with NO SIGNAL left the sheet on
// «שומר…» for good (USER_DATA_SERVER path, live in production).
//
// `add` awaited the server persist, which (1) waits for the authoritative read
// of the worker's ledger and (2) completes only on the server's ack of the
// write. Offline neither arrives, so the Future never completed and the sheet
// never closed. The write is optimistic on the server path (it cannot report
// `false`), so `add` / `attachDoc` now queue it and return at once.
import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/worker_certs_repository.dart';
import 'package:buildsmart/data/repositories/worker_trainings_repository.dart';
import 'package:buildsmart/state/worker_certs.dart';
import 'package:buildsmart/state/worker_trainings.dart';
import 'package:flutter_test/flutter_test.dart';

/// A source that behaves like Firestore with no signal: the confirmed read
/// stays pending until [goOnline], and a `set` only lands (and its Future only
/// completes) once online.
class _OfflineSource implements RemoteCollectionSource {
  _OfflineSource(this.server);

  final Map<String, Map<String, dynamic>> server;
  final Completer<void> _online = Completer<void>();

  void goOnline() => _online.complete();

  @override
  Stream<List<RemoteDoc>> snapshots() async* {
    await _online.future;
    yield [for (final e in server.entries) RemoteDoc(e.key, e.value)];
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    await _online.future;
    server[id] = {...?server[id], ...data};
  }

  @override
  Future<void> delete(String id) async {
    await _online.future;
    server.remove(id);
  }

  @override
  bool get isScoped => true;
}

const _noSignal = Duration(milliseconds: 200);

void main() {
  group('certificate wallet — save with no signal', () {
    test('add returns the certificate at once instead of waiting for the server',
        () async {
      final src = _OfflineSource({});
      final n = WorkerCertsNotifier(
        repo: WorkerCertsRepository(src, currentUid: 'w1', employerId: 'c9'),
      );
      addTearDown(n.dispose);

      final cert = await n
          .add(
            username: 'w1',
            name: 'היתר עבודה בגובה',
            issuer: 'משרד העבודה',
            expiry: DateTime(2027, 6),
          )
          .timeout(_noSignal);

      expect(cert, isNotNull);
      expect(n.state.single.name, 'היתר עבודה בגובה');
      expect(src.server, isEmpty, reason: 'nothing can reach the server yet');
    });

    test('back online the queued save lands — on top of the server history',
        () async {
      final old = WorkerCert(
        id: 'cert-old',
        username: 'w1',
        name: 'עגורנאי',
        issuer: 'משרד העבודה',
        expiry: DateTime(2028),
        addedTs: DateTime(2025),
      );
      final src = _OfflineSource({
        'w1': {
          'certs': [old.toJson()],
          'employerId': 'c9',
        },
      });
      final n = WorkerCertsNotifier(
        repo: WorkerCertsRepository(src, currentUid: 'w1', employerId: 'c9'),
      );
      addTearDown(n.dispose);

      await n
          .add(
            username: 'w1',
            name: 'היתר עבודה בגובה',
            issuer: 'משרד העבודה',
            expiry: DateTime(2027, 6),
          )
          .timeout(_noSignal);

      src.goOnline();
      await pumpEventQueue();

      final saved = (src.server['w1']!['certs'] as List)
          .map((e) => (e as Map)['name'])
          .toList();
      expect(saved, ['עגורנאי', 'היתר עבודה בגובה']);
      expect(n.state.map((c) => c.name), ['עגורנאי', 'היתר עבודה בגובה']);
    });
  });

  group('safety trainings — save with no signal', () {
    WorkerTrainingsNotifier notifier(_OfflineSource src) =>
        WorkerTrainingsNotifier(
          repo: WorkerTrainingsRepository(
            src,
            currentUid: 'w1',
            employerId: 'c9',
          ),
        );

    test('add returns the training at once instead of waiting for the server',
        () async {
      final src = _OfflineSource({});
      final n = notifier(src);
      addTearDown(n.dispose);

      final t = await n
          .add(
            username: 'w1',
            title: 'עבודה בגובה',
            by: 'ממונה בטיחות',
            date: DateTime(2026, 12, 20),
          )
          .timeout(_noSignal);

      expect(t, isNotNull);
      expect(n.state.single.title, 'עבודה בגובה');
    });

    test('attachDoc returns at once, and the document is saved once back online',
        () async {
      final src = _OfflineSource({});
      final n = notifier(src);
      addTearDown(n.dispose);

      final t = await n
          .add(
            username: 'w1',
            title: 'עבודה בגובה',
            by: 'ממונה בטיחות',
            date: DateTime(2026, 12, 20),
          )
          .timeout(_noSignal);

      final ok =
          await n.attachDoc(t!.id, 'data:image/png;base64,AAAA').timeout(_noSignal);
      expect(ok, isTrue);
      expect(n.state.single.doc, 'data:image/png;base64,AAAA');

      src.goOnline();
      await pumpEventQueue();

      final rows = src.server['w1']!['trainings'] as List;
      expect((rows.single as Map)['doc'], 'data:image/png;base64,AAAA');
    });
  });
}
