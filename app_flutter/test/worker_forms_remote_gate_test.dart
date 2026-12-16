// `workerForms/{uid}` (and the courier twin `courierForms/{uid}`) is ONE server
// doc holding `{forms, sick}`; every save merge-writes the WHOLE state, which
// REPLACES both arrays. The notifier used to treat a failed / cache-empty /
// still-in-flight read as "empty" and let the first edit write just that edit —
// erasing the worker's signed 101 forms and earlier sick notes on the server.
// Same bug class RemoteLedgerGate closed for attendance / certs / trainings.
// Pinned Firebase-free through the real repository over a controllable fake.
import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/worker_forms_repository.dart';
import 'package:buildsmart/state/worker_forms.dart';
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
    docs[id] = {...?docs[id], ...data}; // merge:true — arrays are REPLACED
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

void main() {
  const uid = 'w-uid-1';

  Form101 form(int year, {String name = 'רן ישראלי'}) => Form101(
        username: uid,
        year: year,
        fullName: name,
        idNumber: '123456782',
        phone: '0501234567',
        specialty: 'אינסטלציה',
        maritalStatus: 'נשוי/אה',
        savedTs: DateTime.utc(year, 1, 14, 10, 30),
        signature: 'data:image/png;base64,AAA=',
        declared: true,
      );
  SickNote note(String id) => SickNote(
        id: id,
        username: uid,
        ts: DateTime.utc(2026, 6, 2),
        photo: 'data:image/png;base64,BBB=',
        declared: true,
      );

  Map<String, dynamic> serverDoc() => WorkerFormsState(
        forms: [form(2025), form(2026)],
        sickNotes: [note('sick-old-1'), note('sick-old-2')],
      ).toJson();

  List<int> yearsIn(Map<String, dynamic> doc) => [
        for (final f in doc['forms'] as List)
          (f as Map<String, dynamic>)['year'] as int,
      ];
  List<String> sickIn(Map<String, dynamic> doc) => [
        for (final s in doc['sick'] as List)
          (s as Map<String, dynamic>)['id'] as String,
      ];

  WorkerFormsNotifier build(RemoteCollectionSource src) {
    final n = WorkerFormsNotifier(
        repo: WorkerFormsRepository(src, currentUid: uid));
    addTearDown(n.dispose);
    return n;
  }

  group('worker forms — an upload never wipes the server history', () {
    test('sick note added BEFORE the first read lands → history + the note',
        () async {
      final src = _GatedSource()..docs[uid] = serverDoc();
      final n = build(src);

      final pending = n.addSickNote(username: uid, photo: 'data:x');
      await _settle();
      expect(src.writes, isEmpty,
          reason: 'no whole-state write before the server doc was read');

      src.release();
      final added = await pending;
      await _settle();
      expect(added, isNotNull);
      expect(yearsIn(src.docs[uid]!), [2025, 2026],
          reason: 'the signed 101 forms survive');
      expect(sickIn(src.docs[uid]!), ['sick-old-1', 'sick-old-2', added!.id]);
      expect(n.state.forms, hasLength(2),
          reason: 'the late server state is merged, not discarded');
      expect(n.state.sickNotes, hasLength(3));
    });

    test('offline cache-EMPTY read: nothing is written until the server '
        'answers, then history + the note', () async {
      final src = _CacheEmptySource()..docs[uid] = serverDoc();
      final n = build(src);
      await _settle();

      final pending = n.addSickNote(username: uid, photo: 'data:x');
      await _settle();
      expect(src.writes, isEmpty, reason: 'cache-empty is not "no forms"');
      expect(n.state.sickNotes, hasLength(1), reason: 'the edit stays live');

      src.reconnect();
      final added = await pending;
      await _settle();
      expect(yearsIn(src.docs[uid]!), [2025, 2026]);
      expect(sickIn(src.docs[uid]!), ['sick-old-1', 'sick-old-2', added!.id]);
    });

    test('a FAILED read blocks the write; the next save reads + merges',
        () async {
      final src = _GatedSource()..docs[uid] = serverDoc();
      final n = build(src);

      final pending = n.addSickNote(username: uid, photo: 'data:x');
      src.fail(StateError('unavailable'));
      final added = await pending;
      await _settle();
      expect(src.writes, isEmpty, reason: 'unknown ≠ empty — never overwrite');
      expect(sickIn(src.docs[uid]!), ['sick-old-1', 'sick-old-2']);
      expect(n.state.sickNotes.single.id, added!.id);

      n.saveForm101(form(2027)); // next persist → retry read
      await _settle();
      expect(yearsIn(src.docs[uid]!), [2025, 2026, 2027]);
      expect(sickIn(src.docs[uid]!), ['sick-old-1', 'sick-old-2', added.id]);
    });

    test('a 101 re-saved before the read wins over the server copy of that '
        'year; other years survive', () async {
      final src = _GatedSource()..docs[uid] = serverDoc();
      build(src).saveForm101(form(2026, name: 'רן ישראלי-כהן'));
      src.release();
      await _settle();
      final forms =
          (src.docs[uid]!['forms'] as List).cast<Map<String, dynamic>>();
      expect(yearsIn(src.docs[uid]!), [2025, 2026]);
      expect(forms.last['fullName'], 'רן ישראלי-כהן');
      expect(sickIn(src.docs[uid]!), ['sick-old-1', 'sick-old-2']);
    });

    test('untouched: the server state simply loads (no write)', () async {
      final src = _GatedSource()..docs[uid] = serverDoc();
      final n = build(src);
      src.release();
      await _settle();
      expect(n.state.forms, hasLength(2));
      expect(n.state.sickNotes, hasLength(2));
      expect(src.writes, isEmpty);
    });

    test('after the read, removing a sick note really removes it', () async {
      final src = _GatedSource()..docs[uid] = serverDoc();
      final n = build(src);
      src.release();
      await _settle();
      n.removeSickNote('sick-old-1');
      await _settle();
      expect(sickIn(src.docs[uid]!), ['sick-old-2']);
      expect(yearsIn(src.docs[uid]!), [2025, 2026]);
    });
  });
}
