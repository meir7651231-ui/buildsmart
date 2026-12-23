// Nightly 2026-12-22 — a profile that could not be READ must not be overwritten.
//
// Before: the worker/store/courier profile repos answered a failed server read
// — and the cache-EMPTY snapshot of a fresh device — with `null`, like "no
// profile". The screens then showed blanks, and any save wrote a record built
// on those blanks over `workerProfiles|storeProfiles|courierProfiles/{uid}`:
// a store that only snapped a new logo lost its name, ח.פ, phone and address.
// After: the repo throws on a failed read; the store retries on its own and
// REFUSES a save until the stored profile was actually read.
import 'dart:async';

import 'package:buildsmart/data/repositories/courier_profile_repository.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/store_profile_repository.dart';
import 'package:buildsmart/data/repositories/worker_profile_repository.dart';
import 'package:buildsmart/state/courier_profile_store.dart';
import 'package:buildsmart/state/server_read_retry.dart';
import 'package:buildsmart/state/store_profile_store.dart';
import 'package:buildsmart/state/worker_profile_store.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

const _uid = 'u1';

class _Source implements RemoteCollectionSource {
  _Source([Map<String, dynamic>? stored]) {
    if (stored != null) docs[_uid] = stored;
  }
  final Map<String, Map<String, dynamic>> docs = {};

  /// Reads that fail first (permission / proxy error).
  int failReads = 0;

  /// When set, a read stays in flight until it completes.
  Completer<void>? hold;
  int reads = 0;
  final List<Map<String, dynamic>> writes = [];

  @override
  Stream<List<RemoteDoc>> snapshots() async* {
    reads++;
    if (failReads > 0) {
      failReads--;
      throw StateError('permission-denied');
    }
    if (hold != null) await hold!.future;
    yield [for (final e in docs.entries) RemoteDoc(e.key, e.value)];
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    writes.add(data);
    docs[id] = {...?docs[id], ...data};
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);
  @override
  bool get isScoped => true;
}

/// A fresh device: the plain stream answers from an EMPTY local cache, the
/// confirmed stream answers with what the server holds.
class _ColdCacheSource extends _Source implements ConfirmedSnapshotSource {
  _ColdCacheSource(super.stored);
  @override
  Stream<List<RemoteDoc>> snapshots() => Stream.value(const []);
  @override
  Stream<List<RemoteDoc>> confirmedSnapshots() => super.snapshots();
}

/// One live profile store under test, type-erased.
class _Live {
  _Live({
    required this.json,
    required this.saveBlank,
    required this.refused,
    required this.dispose,
  });

  /// The signed-in user's profile as the screens read it (null = none).
  final Map<String, dynamic>? Function() json;

  /// What a screen saves when it saw blanks: one edited field, the rest empty.
  /// [basisRead] is what a form captured when it seeded its fields.
  final Future<bool> Function({bool? basisRead}) saveBlank;
  final bool Function() refused;
  final void Function() dispose;
}

class _Case {
  _Case({
    required this.name,
    required this.stored,
    required this.keptKey,
    required this.load,
    required this.open,
  });
  final String name;
  final Map<String, dynamic> stored;

  /// A stored field the blank save does NOT carry (it would be wiped).
  final String keptKey;
  final Future<Object?> Function(_Source) load;
  final _Live Function(_Source?) open;
}

final _cases = <_Case>[
  _Case(
    name: 'workerProfiles',
    stored: const WorkerProfile(
      name: 'דני',
      phone: '0501234567',
      idNumber: '123456782',
      address: 'הרצל 1',
    ).toJson(),
    keptKey: 'idNumber',
    load: (s) => WorkerProfileRepository(s, uid: _uid).load(),
    open: (s) {
      final n = WorkerProfileStore(
        persist: s != null,
        repo: s == null ? null : WorkerProfileRepository(s, uid: _uid),
      );
      return _Live(
        json: () => n.state[_uid]?.toJson(),
        saveBlank: ({bool? basisRead}) =>
            n.save(_uid, const WorkerProfile(phone: '0529999999'), basisRead: basisRead),
        refused: () => n.lastSaveRefusedUnread,
        dispose: n.dispose,
      );
    },
  ),
  _Case(
    name: 'storeProfiles',
    stored: const StoreProfile(
      businessName: 'חומרי בניין כהן',
      businessId: '514123456',
      phone: '0501234567',
      address: 'התעשייה 5',
    ).toJson(),
    keptKey: 'bid',
    load: (s) => StoreProfileRepository(s, uid: _uid).load(),
    open: (s) {
      final n = StoreProfileStore(
        persist: s != null,
        repo: s == null ? null : StoreProfileRepository(s, uid: _uid),
      );
      return _Live(
        json: () => n.state[_uid]?.toJson(),
        // The dashboard's "snap a logo": every other field copied from blanks.
        saveBlank: ({bool? basisRead}) =>
            n.save(_uid, const StoreProfile(logo: 'data:logo'), basisRead: basisRead),
        refused: () => n.lastSaveRefusedUnread,
        dispose: n.dispose,
      );
    },
  ),
  _Case(
    name: 'courierProfiles',
    stored: const CourierProfile(
      displayName: 'יוסי',
      phone: '0501234567',
    ).toJson(),
    keptKey: 'displayName',
    load: (s) => CourierProfileRepository(s, uid: _uid).load(),
    open: (s) {
      final n = CourierProfileStore(
        persist: s != null,
        repo: s == null ? null : CourierProfileRepository(s, uid: _uid),
      );
      return _Live(
        json: () => n.state[_uid]?.toJson(),
        saveBlank: ({bool? basisRead}) =>
            n.save(_uid, const CourierProfile(phone: '0529999999'), basisRead: basisRead),
        refused: () => n.lastSaveRefusedUnread,
        dispose: n.dispose,
      );
    },
  ),
];

void main() {
  for (final c in _cases) {
    group(c.name, () {
      final kept = c.stored[c.keptKey];

      test('fixture: the stored profile carries the kept field', () {
        expect(kept, isNotNull);
        expect(kept, isNot(''));
      });

      test('repo: a failed read THROWS (unknown ≠ absent)', () async {
        final src = _Source(c.stored)..failReads = 1;
        await expectLater(c.load(src), throwsA(isA<StateError>()));
      });

      test('repo: a genuinely absent doc is null', () async {
        expect(await c.load(_Source()), isNull);
      });

      test('repo: a cold EMPTY cache is not "no profile" — the server doc is '
          'read', () async {
        expect(await c.load(_ColdCacheSource(c.stored)), isNotNull);
      });

      test('a save after a FAILED read is refused: nothing is written and the '
          'stored profile survives; the retry then shows it', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 2;
          final live = c.open(src);
          async.flushMicrotasks();
          expect(src.reads, 1);
          expect(live.json(), isNull, reason: 'the screens show blanks');

          bool? ok;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.flushMicrotasks(); // the save's own read attempt fails too
          expect(ok, isFalse);
          expect(live.refused(), isTrue);
          expect(src.writes, isEmpty);
          expect(src.docs[_uid]![c.keptKey], kept);
          expect(live.json(), isNull, reason: 'no optimistic state either');

          async.elapse(ServerReadRetry.first);
          expect(live.json()?[c.keptKey], kept);
          expect(src.writes, isEmpty);
          live.dispose();
          expect(async.pendingTimers, isEmpty);
        });
      });

      test('a save while the read is still in flight waits, then gives up '
          'without writing', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..hold = Completer<void>();
          final live = c.open(src);
          async.flushMicrotasks();

          bool? ok;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.elapse(const Duration(seconds: 5));
          expect(ok, isNull, reason: 'still waiting for the server');
          async.elapse(const Duration(seconds: 1));
          expect(ok, isFalse);
          expect(live.refused(), isTrue);
          expect(src.writes, isEmpty);
          live.dispose();
        });
      });

      test('the read lands DURING the save and finds a stored profile: the '
          'blank-based save is refused and the real profile is shown', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..hold = Completer<void>();
          final live = c.open(src);
          async.flushMicrotasks();

          bool? ok;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.elapse(const Duration(seconds: 1));
          src.hold!.complete();
          async.flushMicrotasks();
          expect(ok, isFalse);
          expect(live.refused(), isTrue);
          expect(src.writes, isEmpty);
          expect(live.json()?[c.keptKey], kept);
          live.dispose();
        });
      });

      test('once the profile was read, a save is written as before', () {
        fakeAsync((async) {
          final src = _Source(c.stored);
          final live = c.open(src);
          async.flushMicrotasks();
          expect(live.json()?[c.keptKey], kept);

          bool? ok;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.flushMicrotasks();
          expect(ok, isTrue);
          expect(live.refused(), isFalse);
          expect(src.writes, hasLength(1));
          live.dispose();
        });
      });

      test('a new user (no doc on the server) can save — even when the read '
          'only lands during the save', () {
        fakeAsync((async) {
          final src = _Source()..hold = Completer<void>();
          final live = c.open(src);
          async.flushMicrotasks();

          bool? ok;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.elapse(const Duration(seconds: 1));
          src.hold!.complete();
          async.flushMicrotasks();
          expect(ok, isTrue);
          expect(live.refused(), isFalse);
          expect(src.writes, hasLength(1));
          live.dispose();
        });
      });

      test('a refusal is not sticky: the next save after the read succeeds',
          () {
        fakeAsync((async) {
          final src = _Source()..failReads = 2;
          final live = c.open(src);
          async.flushMicrotasks();
          bool? ok;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.flushMicrotasks();
          expect(ok, isFalse);
          expect(live.refused(), isTrue);

          async.elapse(ServerReadRetry.first); // the retry reads: no doc
          ok = null;
          unawaited(live.saveBlank().then((v) => ok = v));
          async.flushMicrotasks();
          expect(ok, isTrue);
          expect(live.refused(), isFalse);
          expect(src.writes, hasLength(1));
          live.dispose();
        });
      });

      test('the hole the first cut left: a form seeded from blanks stays '
          'refused AFTER the read lands — tapping save again must not wipe', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 1;
          final live = c.open(src);
          async.flushMicrotasks();
          // The sheet opens now: seeded from blanks (profile not read).
          bool? ok;
          unawaited(live.saveBlank(basisRead: false).then((v) => ok = v));
          async.elapse(ServerReadRetry.first); // the retry reads the profile
          expect(ok, isFalse);
          expect(live.json()?[c.keptKey], kept);

          // "נסו שוב": same open form, same blank-based record.
          ok = null;
          unawaited(live.saveBlank(basisRead: false).then((v) => ok = v));
          async.flushMicrotasks();
          expect(ok, isFalse);
          expect(live.refused(), isTrue);
          expect(src.writes, isEmpty);
          expect(src.docs[_uid]![c.keptKey], kept);

          // A form re-opened now is seeded from the real profile ⇒ allowed.
          ok = null;
          unawaited(live.saveBlank(basisRead: true).then((v) => ok = v));
          async.flushMicrotasks();
          expect(ok, isTrue);
          expect(src.writes, hasLength(1));
          live.dispose();
        });
      });

      test('the read lands while the user is typing (no refusal yet): the '
          'blank-seeded form is still refused', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..hold = Completer<void>();
          final live = c.open(src);
          async.flushMicrotasks();
          src.hold!.complete(); // lands after the form was seeded
          async.flushMicrotasks();
          bool? ok;
          unawaited(live.saveBlank(basisRead: false).then((v) => ok = v));
          async.flushMicrotasks();
          expect(ok, isFalse);
          expect(src.writes, isEmpty);
          live.dispose();
        });
      });

      test('dispose while the read is in flight: nothing thrown, nothing '
          'written', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..hold = Completer<void>();
          final live = c.open(src);
          async.flushMicrotasks();
          live.dispose();
          src.hold!.complete();
          async.flushMicrotasks();
          expect(src.writes, isEmpty);
          expect(async.pendingTimers, isEmpty);
        });
      });

      test('dispose cancels the pending retry', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 99;
          final live = c.open(src);
          async.flushMicrotasks();
          expect(async.pendingTimers, hasLength(1));
          live.dispose();
          expect(async.pendingTimers, isEmpty);
          async.elapse(const Duration(minutes: 5));
          expect(src.reads, 1);
        });
      });

      test('local path (no server repo) is untouched: a save goes through',
          () async {
        final live = c.open(null);
        expect(await live.saveBlank(), isTrue);
        expect(live.refused(), isFalse);
        expect(live.json(), isNotNull);
        live.dispose();
      });
    });
  }
}
