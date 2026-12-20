// A FAILED server read of `savedProjects/{uid}` is "unknown", not "no projects".
//
// `SavedProjectsRepository.load` used to `catch → []` (and one malformed row
// emptied the whole list). The notifier then held an empty list as if it were
// the truth, and the next "שמור" in the install studio whole-list-wrote
// `[just-the-new-project]` over every project the user had on the server —
// e.g. on a fresh / cache-cleared device with a weak signal on site.
//
// The fix: the read THROWS on failure (via `readConfirmed`, which also
// withholds the cache-empty snapshot), nothing is written until one read
// succeeded, the read is retried on the next persist, and the server list is
// then merged UNDER the edits made meanwhile (local wins per id).
import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show ConfirmedSnapshotSource, RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/saved_projects_repository.dart';
import 'package:buildsmart/state/saved_projects.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

Map<String, dynamic> _project(String id, {int day = 1}) => {
      'id': id,
      'name': 'פרויקט $id',
      'anchorSkus': ['sku-a'],
      'branchSkus': <String>[],
      'tempC': 60,
      'accessories': <String>[],
      'savedAt': DateTime(2026, 1, day).toIso8601String(),
    };

/// The server holds [docs]; while [failReads] > 0 each read errors and counts
/// down. With [hang] set, a read stays pending until [release] (a fresh device
/// offline: Firestore has nothing cached and waits for the server).
class _FlakySource implements RemoteCollectionSource {
  _FlakySource(this.docs, {this.failReads = 0, this.hang = false});
  final Map<String, Map<String, dynamic>> docs;
  int failReads;
  bool hang;
  int writes = 0;
  final List<StreamController<List<RemoteDoc>>> _pending = [];

  List<RemoteDoc> get _now =>
      [for (final e in docs.entries) RemoteDoc(e.key, e.value)];

  @override
  Stream<List<RemoteDoc>> snapshots() {
    if (failReads > 0) {
      failReads--;
      return Stream.error(StateError('read failed'));
    }
    if (hang) {
      final c = StreamController<List<RemoteDoc>>();
      _pending.add(c);
      return c.stream;
    }
    return Stream.value(_now);
  }

  /// Back online — every pending read gets the server truth.
  void release() {
    hang = false;
    for (final c in _pending) {
      c.add(_now);
    }
    _pending.clear();
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    writes++;
    docs[id] = {...?docs[id], ...data};
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);
  @override
  bool get isScoped => true;
}

/// A Firestore-like source: `snapshots()` serves the device cache (EMPTY on a
/// fresh device) while `confirmedSnapshots()` is the server truth.
class _CacheEmptySource extends _FlakySource
    implements ConfirmedSnapshotSource {
  _CacheEmptySource(super.docs);

  @override
  Stream<List<RemoteDoc>> snapshots() => Stream.value(const <RemoteDoc>[]);

  @override
  Stream<List<RemoteDoc>> confirmedSnapshots() => Stream.value(_now);
}

Map<String, Map<String, dynamic>> _server() => {
      'u': {
        'projects': [_project('p1'), _project('p2', day: 2)],
      },
    };

List<String> _serverIds(_FlakySource src) => [
      for (final p in src.docs['u']!['projects'] as List)
        (p as Map)['id'] as String,
    ];

Future<SavedProject> _saveNew(SavedProjectsNotifier n) => n.save(
      name: 'חדש',
      anchorSkus: const ['sku-x'],
      tempC: 45,
      accessories: const <String>{},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('repo.load', () {
    test('THROWS on a failed read (unknown ≠ empty)', () async {
      final repo = SavedProjectsRepository(
          _FlakySource(_server(), failReads: 1),
          currentUid: 'u');
      await expectLater(repo.load('u'), throwsStateError);
      expect((await repo.load('u')).length, 2, reason: 'the next read is true');
    });

    test('reads the SERVER, not a cache-empty snapshot', () async {
      final repo =
          SavedProjectsRepository(_CacheEmptySource(_server()), currentUid: 'u');
      expect((await repo.load('u')).map((p) => p.id), ['p1', 'p2']);
    });

    test('one malformed row is skipped — the others still load', () async {
      final src = _FlakySource({
        'u': {
          'projects': [
            _project('p1'),
            {'id': 'broken'}, // no name / skus / savedAt
            'not-a-map',
            _project('p2', day: 2),
          ],
        },
      });
      final repo = SavedProjectsRepository(src, currentUid: 'u');
      expect((await repo.load('u')).map((p) => p.id), ['p1', 'p2']);
    });
  });

  group('notifier (server path)', () {
    test('a failed read never lets a save overwrite the server list',
        () async {
      final src = _FlakySource(_server(), failReads: 1000);
      final n =
          SavedProjectsNotifier(SavedProjectsRepository(src, currentUid: 'u'));
      addTearDown(n.dispose);

      final p = await _saveNew(n);
      await _settle();

      expect(n.state.map((x) => x.id), [p.id],
          reason: 'the new project stays live in memory');
      expect(src.writes, 0, reason: 'nothing is written over an unread list');
      expect(_serverIds(src), ['p1', 'p2']);
    });

    test('the read is retried on the next save and merged under the edits',
        () async {
      // The constructor read (which the first save joins) and the persist's
      // immediate retry both fail; the second save reaches the server.
      final src = _FlakySource(_server(), failReads: 2);
      final n =
          SavedProjectsNotifier(SavedProjectsRepository(src, currentUid: 'u'));
      addTearDown(n.dispose);

      final a = await _saveNew(n);
      await _settle();
      expect(src.writes, 0);
      final b = await _saveNew(n);
      await _settle();

      expect(n.state.map((x) => x.id).toSet(), {'p1', 'p2', a.id, b.id});
      expect(_serverIds(src).toSet(), {'p1', 'p2', a.id, b.id},
          reason: 'the 2 stored projects survive next to the 2 new ones');
    });

    test('a save made during a failed read reaches the server on its own — '
        'no second edit needed', () {
      fakeAsync((async) {
        final src = _FlakySource(_server(), failReads: 2);
        final n = SavedProjectsNotifier(
            SavedProjectsRepository(src, currentUid: 'u'));

        SavedProject? saved;
        unawaited(_saveNew(n).then((p) => saved = p));
        async.elapse(const Duration(seconds: 1));
        expect(saved, isNotNull);
        expect(src.writes, 0, reason: 'every read so far failed');

        async.elapse(const Duration(seconds: 10)); // the 5s retry fires
        expect(_serverIds(src).toSet(), {'p1', 'p2', saved!.id});
        n.dispose();
      });
    });

    test('offline with nothing cached: "שמור" answers within the 3s bound, '
        'and is flushed with the stored projects once the server answers', () {
      fakeAsync((async) {
        final src = _FlakySource(_server(), hang: true);
        final n = SavedProjectsNotifier(
            SavedProjectsRepository(src, currentUid: 'u'));

        SavedProject? saved;
        unawaited(_saveNew(n).then((p) => saved = p));
        async.elapse(const Duration(milliseconds: 2900));
        expect(saved, isNull, reason: 'still giving the server a chance');
        async.elapse(const Duration(milliseconds: 200));

        expect(saved, isNotNull, reason: 'one bounded wait — not two');
        expect(n.state.map((x) => x.id), [saved!.id]);
        expect(src.writes, 0);

        src.release();
        async.elapse(const Duration(seconds: 1));

        expect(n.state.map((x) => x.id).toSet(), {'p1', 'p2', saved!.id});
        expect(_serverIds(src).toSet(), {'p1', 'p2', saved!.id});
        n.dispose();
      });
    });

    test('the account changes while a save waits: no write, no throw', () {
      fakeAsync((async) {
        final src = _FlakySource(_server(), hang: true);
        final n = SavedProjectsNotifier(
            SavedProjectsRepository(src, currentUid: 'u'));

        Object? error;
        var done = false;
        unawaited(_saveNew(n).then((_) => done = true,
            onError: (Object e) => error = e));
        async.elapse(const Duration(seconds: 1));
        n.dispose(); // sign-out / account wipe invalidated the provider
        async.elapse(const Duration(seconds: 5));
        src.release();
        async.elapse(const Duration(seconds: 1));

        expect(error, isNull);
        expect(done, isTrue);
        expect(src.writes, 0);
        expect(_serverIds(src), ['p1', 'p2']);
      });
    });

    test('online: the stored list loads and a save appends to it', () async {
      final src = _FlakySource(_server());
      final n =
          SavedProjectsNotifier(SavedProjectsRepository(src, currentUid: 'u'));
      addTearDown(n.dispose);

      final p = await _saveNew(n);

      expect(n.state.first.id, p.id, reason: 'newest first');
      expect(_serverIds(src).toSet(), {'p1', 'p2', p.id});
    });

    test('a genuinely absent doc starts empty and the first save writes',
        () async {
      final src = _FlakySource({});
      final n =
          SavedProjectsNotifier(SavedProjectsRepository(src, currentUid: 'u'));
      addTearDown(n.dispose);

      final p = await _saveNew(n);
      expect(_serverIds(src), [p.id]);
    });
  });
}
