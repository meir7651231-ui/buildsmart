// Regression — on the server path (USER_DATA_SERVER, live in production) the
// vacation queue was read ONCE when the board opened. A decision made on the
// manager's device never reached the requester's «בקשות» list (it stayed on
// «ממתין»), and a request filed after the manager's board opened never reached
// the manager — until the app was restarted. The notifier now follows the
// server stream.
import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/vacation_requests_repository.dart';
import 'package:buildsmart/state/vacation_requests.dart';
import 'package:flutter_test/flutter_test.dart';

/// One shared "server" collection. Every [_Device] gets its own listener, and
/// each write is delivered to all of them — like two phones on one Firestore.
class _Server {
  final Map<String, Map<String, dynamic>> docs = {};
  final _changes = StreamController<void>.broadcast();

  List<RemoteDoc> get snapshot =>
      [for (final e in docs.entries) RemoteDoc(e.key, e.value)];

  void write(String id, Map<String, dynamic> data) {
    docs[id] = {...?docs[id], ...data};
    _changes.add(null);
  }

  /// Re-deliver the current snapshot (e.g. a cache replay / metadata change).
  void replay() => _changes.add(null);
}

class _Device implements RemoteCollectionSource {
  _Device(this.server, {this.holdWrites = false});

  final _Server server;

  /// When true, writes are queued (a device with no signal) until [flush].
  final bool holdWrites;
  final List<void Function()> _queued = [];

  void flush() {
    for (final w in _queued) {
      w();
    }
    _queued.clear();
  }

  @override
  Stream<List<RemoteDoc>> snapshots() async* {
    yield server.snapshot;
    yield* server._changes.stream.map((_) => server.snapshot);
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    if (holdWrites) {
      _queued.add(() => server.write(id, data));
    } else {
      server.write(id, data);
    }
  }

  @override
  Future<void> delete(String id) async {}

  @override
  bool get isScoped => true;
}

VacationRequestsNotifier _board(_Device d) {
  final n = VacationRequestsNotifier(repo: VacationRequestsRepository(d));
  addTearDown(n.dispose);
  return n;
}

VacationRequest _file(VacationRequestsNotifier worker) => worker.submit(
      username: 'w-uid-1',
      workerName: 'רן',
      from: DateTime(2026, 12, 28),
      to: DateTime(2026, 12, 30),
      reason: 'חופשה משפחתית',
      employerId: 'contractor-9',
    );

void main() {
  test("the manager's decision reaches the worker's open list", () async {
    final server = _Server();
    final worker = _board(_Device(server));
    final manager = _board(_Device(server));
    await pumpEventQueue();

    final r = _file(worker);
    await pumpEventQueue();
    expect(worker.state.single.status, kVacationPending);

    expect(manager.approve(r.id), isTrue);
    await pumpEventQueue();

    expect(worker.state.single.status, kVacationApproved);
    expect(worker.state.single.decidedTs, isNotNull);
  });

  test("a request filed after the manager's board opened shows up in the queue",
      () async {
    final server = _Server();
    final manager = _board(_Device(server));
    final worker = _board(_Device(server));
    await pumpEventQueue();
    expect(manager.state, isEmpty);

    final r = _file(worker);
    await pumpEventQueue();

    expect(manager.state.single.id, r.id);
    expect(manager.reject(r.id), isTrue);
    await pumpEventQueue();
    expect(server.docs[r.id]!['status'], kVacationRejected);
    expect(worker.state.single.status, kVacationRejected);
  });

  test('a request filed before the first read keeps the earlier history',
      () async {
    final server = _Server();
    final old = VacationRequest(
      id: 'vac-old',
      username: 'w-uid-1',
      workerName: 'רן',
      from: DateTime(2026, 8, 20),
      to: DateTime(2026, 8, 22),
      reason: '',
      createdTs: DateTime(2026, 8, 13),
      status: kVacationApproved,
    );
    server.docs[old.id] = old.toJson();

    final worker = _board(_Device(server));
    final r = _file(worker); // before the first snapshot is delivered
    await pumpEventQueue();

    expect(worker.state.map((x) => x.id), ['vac-old', r.id]);
  });

  test('a snapshot older than a local write does not undo it', () async {
    final server = _Server();
    final workerDevice = _Device(server, holdWrites: true);
    final worker = _board(workerDevice);
    await pumpEventQueue();

    // Filed with no signal: the server has nothing yet, snapshots keep coming.
    final r = _file(worker);
    server.replay();
    await pumpEventQueue();
    expect(worker.state.single.id, r.id, reason: 'the new request stays listed');

    workerDevice.flush();
    await pumpEventQueue();
    expect(worker.state.single.id, r.id, reason: 'listed once, not twice');

    // The manager decides with no signal: an old «pending» snapshot must not
    // flip the decision back on the manager's own screen.
    final managerDevice = _Device(server, holdWrites: true);
    final manager = _board(managerDevice);
    await pumpEventQueue();
    expect(manager.approve(r.id), isTrue);
    server.replay();
    await pumpEventQueue();
    expect(manager.state.single.status, kVacationApproved);
    expect(manager.approve(r.id), isFalse, reason: 'no double decision');

    managerDevice.flush();
    await pumpEventQueue();
    expect(manager.state.single.status, kVacationApproved);
    expect(worker.state.single.status, kVacationApproved);
  });

  test('the subscription is cancelled with the notifier', () async {
    final server = _Server();
    final n = VacationRequestsNotifier(
      repo: VacationRequestsRepository(_Device(server)),
    );
    await pumpEventQueue();
    n.dispose();
    server.write('vac-x', {'id': 'vac-x'}); // must not touch a disposed notifier
    await pumpEventQueue();
    expect(server._changes.hasListener, isFalse);
  });
}
