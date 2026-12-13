// The worker self-ledgers (`workerAttendance/{uid}` · `workerCerts/{uid}` ·
// `workerTrainings/{uid}`) whole-list-write one server doc. Before the
// RemoteLedgerGate, an edit made BEFORE the server ledger had been read — an
// edit racing the first load, or any edit on a fresh/offline device whose read
// failed or came back cache-empty — persisted `[just-this-edit]` and wiped the
// worker's history on the server. Pinned here, Firebase-free, through the real
// repositories over a controllable fake [RemoteCollectionSource].
import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/worker_attendance_repository.dart';
import 'package:buildsmart/data/repositories/worker_certs_repository.dart';
import 'package:buildsmart/state/remote_ledger_gate.dart';
import 'package:buildsmart/state/worker_attendance.dart';
import 'package:buildsmart/state/worker_certs.dart';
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
    docs[id] = {...?docs[id], ...data}; // merge:true — the array is REPLACED
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);

  @override
  bool get isScoped => true;
}

/// A source that also offers the confirmed (cache-aware) stream.
class _ConfirmedSource extends _GatedSource implements ConfirmedSnapshotSource {
  _ConfirmedSource() {
    release();
  }
  bool usedConfirmed = false;

  @override
  Stream<List<RemoteDoc>> confirmedSnapshots() {
    usedConfirmed = true;
    return Stream.value(const [RemoteDoc('u', {'x': 1})]);
  }
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  const uid = 'w-uid-1';
  final history = [
    for (final day in ['2026-11-30', '2026-12-01', '2026-12-02'])
      AttendanceDay(
        username: uid,
        date: day,
        inTs: DateTime.parse('${day}T06:00:00Z'),
        outTs: DateTime.parse('${day}T15:00:00Z'),
      ).toJson(),
  ];

  List<String> datesIn(Map<String, dynamic> doc) => [
        for (final d in doc['days'] as List)
          (d as Map<String, dynamic>)['date'] as String,
      ];

  group('mergeRemoteUnderLocal', () {
    test('server rows the device never saw survive; local wins per key', () {
      final merged = mergeRemoteUnderLocal<(String, int)>(
        [('a', 1), ('b', 1)],
        [('b', 2), ('c', 2)],
        (r) => r.$1,
      );
      expect(merged, [('a', 1), ('b', 2), ('c', 2)]);
    });
  });

  group('readConfirmed', () {
    test('prefers the confirmed (cache-aware) stream when the source has one',
        () async {
      final src = _ConfirmedSource();
      final docs = await readConfirmed(src);
      expect(src.usedConfirmed, isTrue);
      expect(docs.single.id, 'u');
    });

    test('a failed read THROWS (unknown is not empty)', () async {
      final src = _GatedSource()..fail(StateError('permission-denied'));
      final repo = WorkerAttendanceRepository(src,
          currentUid: uid, employerId: '');
      await expectLater(repo.loadMine(), throwsStateError);
    });
  });

  group('attendance — a clock-in never wipes the server history', () {
    test('clock-in BEFORE the first read lands → saved doc = history + today',
        () async {
      final src = _GatedSource();
      src.docs[uid] = {'days': history, 'employerId': 'c-9'};
      final n = WorkerAttendanceNotifier(
        repo: WorkerAttendanceRepository(src,
            currentUid: uid, employerId: 'c-9'),
      );
      addTearDown(n.dispose);

      expect(n.clockIn(uid), isTrue); // the read is still in flight
      await _settle();
      expect(src.writes, isEmpty,
          reason: 'no whole-list write before the server ledger was read');

      src.release();
      await _settle();
      final today = attendanceDateKey(DateTime.now());
      expect(datesIn(src.docs[uid]!),
          ['2026-11-30', '2026-12-01', '2026-12-02', today]);
      expect(n.state.map((d) => d.date),
          ['2026-11-30', '2026-12-01', '2026-12-02', today],
          reason: 'the late server ledger is merged, not discarded');
    });

    test('a FAILED read blocks the write; the next persist reads + merges',
        () async {
      final src = _GatedSource();
      src.docs[uid] = {'days': history};
      final n = WorkerAttendanceNotifier(
        repo: WorkerAttendanceRepository(src, currentUid: uid, employerId: ''),
      );
      addTearDown(n.dispose);

      n.clockIn(uid);
      src.fail(StateError('unavailable'));
      await _settle();
      expect(src.writes, isEmpty, reason: 'unknown ≠ empty — never overwrite');
      expect(datesIn(src.docs[uid]!), hasLength(3));
      expect(n.todayFor(uid)?.inTs, isNotNull, reason: 'the edit stays live');

      expect(n.clockOut(uid), isTrue); // next persist → retry read
      await _settle();
      final saved = datesIn(src.docs[uid]!);
      expect(saved, hasLength(4));
      expect(saved.take(3), ['2026-11-30', '2026-12-01', '2026-12-02']);
      final last = (src.docs[uid]!['days'] as List).last as Map;
      expect(last['outTs'], isNotNull, reason: 'clock-in + clock-out kept');
    });

    test('untouched: the server ledger simply loads (no write)', () async {
      final src = _GatedSource();
      src.docs[uid] = {'days': history};
      final n = WorkerAttendanceNotifier(
        repo: WorkerAttendanceRepository(src, currentUid: uid, employerId: ''),
      );
      addTearDown(n.dispose);
      src.release();
      await _settle();
      expect(n.state, hasLength(3));
      expect(src.writes, isEmpty);
    });
  });

  group('certs — adding a cert before the wallet loads keeps the wallet', () {
    test('saved doc = server certs + the new one', () async {
      final src = _GatedSource();
      src.docs[uid] = {
        'certs': [
          WorkerCert(
            id: 'cert-old',
            username: uid,
            name: 'עבודה בגובה',
            issuer: 'מכון התקנים',
            expiry: DateTime.utc(2027, 5),
            addedTs: DateTime.utc(2026),
          ).toJson(),
        ],
      };
      final n = WorkerCertsNotifier(
        repo: WorkerCertsRepository(src, currentUid: uid, employerId: ''),
      );
      addTearDown(n.dispose);

      final added = n.add(
        username: uid,
        name: 'מלגזה',
        issuer: 'משרד העבודה',
        expiry: DateTime.utc(2028),
      );
      await _settle();
      expect(src.writes, isEmpty);
      src.release();
      expect(await added, isNotNull);
      await _settle();
      final ids = [
        for (final c in src.docs[uid]!['certs'] as List)
          (c as Map<String, dynamic>)['id'],
      ];
      expect(ids.first, 'cert-old');
      expect(ids, hasLength(2));
    });
  });
}
