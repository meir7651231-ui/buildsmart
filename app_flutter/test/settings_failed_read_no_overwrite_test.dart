// Nightly 2026-12-22 — a server read that FAILED is "unknown", not "empty".
//
// Before: the five settings repos (`store|app|notif|chat|catalog Settings/{uid}`)
// answered a failed read — and the cache-EMPTY snapshot a fresh device gets
// before the server replies — with `null`, exactly like "no doc". The store
// settled on its defaults, and the next toggle merge-wrote the WHOLE
// `defaults + toggle` blob over the user's stored doc: every other setting was
// reset on the server (and on every other device).
// After: the repo throws on a failed read; the store stays un-settled, keeps
// the edit pending (visible, unwritten), retries on its own (5s → 1min), and
// replays the edit on top of what the server really holds.
import 'dart:async';
import 'dart:convert';

import 'package:buildsmart/data/repositories/app_settings_repository.dart';
import 'package:buildsmart/data/repositories/catalog_settings_repository.dart';
import 'package:buildsmart/data/repositories/chat_settings_repository.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/notif_settings_repository.dart';
import 'package:buildsmart/data/repositories/store_settings_repository.dart';
import 'package:buildsmart/state/app_settings.dart';
import 'package:buildsmart/state/catalog_settings.dart';
import 'package:buildsmart/state/chat_settings.dart';
import 'package:buildsmart/state/notif_settings.dart';
import 'package:buildsmart/state/server_read_retry.dart';
import 'package:buildsmart/state/store_settings.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _uid = 'u1';

/// The uid-scoped Firestore seam. [failReads] reads fail first (permission /
/// proxy error), then the real [docs] are served.
class _Source implements RemoteCollectionSource {
  _Source([Map<String, dynamic>? stored]) {
    if (stored != null) docs[_uid] = stored;
  }
  final Map<String, Map<String, dynamic>> docs = {};
  int failReads = 0;
  int reads = 0;
  final List<Map<String, dynamic>> writes = [];

  @override
  Stream<List<RemoteDoc>> snapshots() {
    reads++;
    if (failReads > 0) {
      failReads--;
      return Stream.error(StateError('permission-denied'));
    }
    return Stream.value([for (final e in docs.entries) RemoteDoc(e.key, e.value)]);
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

/// Nested blobs (`appSettings`: `{display: {reduceMotion}}`) → dotted keys.
Map<String, dynamic> _flat(Map<String, dynamic> m, [String prefix = '']) => {
      for (final e in m.entries)
        if (e.value is Map)
          ..._flat((e.value as Map).cast<String, dynamic>(), '$prefix${e.key}.')
        else
          '$prefix${e.key}': e.value,
    };

/// One live settings store under test, type-erased.
class _Live {
  _Live({
    required this.json,
    required this.edit,
    required this.dispose,
    required this.reset,
  });
  final void Function() reset;
  final Map<String, dynamic> Function() json;
  final void Function() edit;
  final void Function() dispose;
}

class _Case {
  _Case({
    required this.name,
    required this.stored,
    required this.keptKey,
    required this.editedKey,
    required this.open,
    required this.load,
  });
  final String name;

  /// What the server holds: the defaults with ONE setting changed ([keptKey]).
  final Map<String, dynamic> stored;
  final String keptKey;

  /// The setting the user toggles in the test (a different one).
  final String editedKey;
  final _Live Function(_Source) open;
  final Future<Object?> Function(_Source) load;
}

final _cases = <_Case>[
  _Case(
    name: 'storeSettings',
    stored: StoreSettings.defaults.copyWith(notifDeals: false).toJson(),
    keptKey: 'notifDeals',
    editedKey: 'confirmLargeOrder',
    load: (s) => StoreSettingsRepository(s, currentUid: _uid).load(_uid),
    open: (s) {
      final n = StoreSettingsNotifier(
        StoreSettingsRepository(s, currentUid: _uid),
      );
      return _Live(
        json: () => _flat(n.state.toJson()),
        edit: () => n.update((x) => x.copyWith(confirmLargeOrder: false)),
        dispose: n.dispose,
        reset: () => unawaited(n.reset()),
      );
    },
  ),
  _Case(
    name: 'appSettings',
    stored: AppSettings.defaults.copyWith(reduceMotion: true).toJson(),
    keptKey: 'display.reduceMotion',
    editedKey: 'delivery.express',
    load: (s) => AppSettingsRepository(s, currentUid: _uid).load(_uid),
    open: (s) {
      final n = AppSettingsNotifier(AppSettingsRepository(s, currentUid: _uid));
      return _Live(
        json: () => _flat(n.state.toJson()),
        edit: () => n.update((x) => x.copyWith(express: true)),
        dispose: n.dispose,
        reset: () => unawaited(n.reset()),
      );
    },
  ),
  _Case(
    name: 'notifSettings',
    stored: NotifSettings.defaults.copyWith(emailEnabled: false).toJson(),
    keptKey: 'emailEnabled',
    editedKey: 'typeOrders',
    load: (s) => NotifSettingsRepository(s, currentUid: _uid).load(_uid),
    open: (s) {
      final n = NotifSettingsNotifier(
        NotifSettingsRepository(s, currentUid: _uid),
      );
      return _Live(
        json: () => _flat(n.state.toJson()),
        edit: () => n.update((x) => x.copyWith(typeOrders: false)),
        dispose: n.dispose,
        reset: () => unawaited(n.reset()),
      );
    },
  ),
  _Case(
    name: 'chatSettings',
    stored: ChatSettings.defaults.copyWith(readReceipts: false).toJson(),
    keptKey: 'readReceipts',
    editedKey: 'typingIndicator',
    load: (s) => ChatSettingsRepository(s, currentUid: _uid).load(_uid),
    open: (s) {
      final n = ChatSettingsNotifier(
        ChatSettingsRepository(s, currentUid: _uid),
      );
      return _Live(
        json: () => _flat(n.state.toJson()),
        edit: () => n.update((x) => x.copyWith(typingIndicator: false)),
        dispose: n.dispose,
        reset: () => unawaited(n.reset()),
      );
    },
  ),
  _Case(
    name: 'catalogSettings',
    stored: CatalogSettings.defaults.copyWith(showVat: false).toJson(),
    keptKey: 'showVat',
    editedKey: 'notifPriceDrop',
    load: (s) => CatalogSettingsRepository(s, currentUid: _uid).load(_uid),
    open: (s) {
      final n = CatalogSettingsNotifier(
        CatalogSettingsRepository(s, currentUid: _uid),
      );
      return _Live(
        json: () => _flat(n.state.toJson()),
        edit: () => n.update((x) => x.copyWith(notifPriceDrop: false)),
        dispose: n.dispose,
        reset: () => unawaited(n.reset()),
      );
    },
  ),
];

void main() {
  for (final c in _cases) {
    group(c.name, () {
      final storedKept = _flat(c.stored)[c.keptKey];
      final storedEdited = _flat(c.stored)[c.editedKey];
      Map<String, dynamic> server(_Source s) => _flat(s.docs[_uid]!);

      test('repo: a failed read THROWS (unknown ≠ absent)', () async {
        final src = _Source(c.stored)..failReads = 1;
        await expectLater(c.load(src), throwsA(isA<StateError>()));
      });

      test('repo: a genuinely absent doc is null', () async {
        expect(await c.load(_Source()), isNull);
      });

      test('repo: a cold EMPTY cache is not "no settings" — the server doc '
          'is read', () async {
        expect(await c.load(_ColdCacheSource(c.stored)), isNotNull);
      });

      test('repo: a doc that was read but is corrupt ⇒ null, not a throw',
          () async {
        final src = _Source({c.keptKey: 12345.6, c.editedKey: 'not-a-bool'});
        // Lenient decoders return an object, strict ones null — never a throw.
        await expectLater(c.load(src), completes);
      });

      test('fixture: the kept and edited settings exist in the blob', () {
        expect(storedKept, isNotNull);
        expect(storedEdited, isNotNull);
      });

      test('a toggle after a FAILED read writes nothing over the stored doc; '
          'the retry replays it on top of the server value', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 1;
          final live = c.open(src);
          async.flushMicrotasks();
          expect(src.reads, 1);

          live.edit();
          async.flushMicrotasks();
          // Shown at once, written nowhere.
          expect(live.json()[c.editedKey], isNot(storedEdited));
          expect(src.writes, isEmpty,
              reason: 'a defaults-based blob must not reach the server');
          expect(server(src)[c.keptKey], storedKept);

          async.elapse(ServerReadRetry.first);
          expect(src.reads, 2);
          // The stored setting survived and the edit sits on top of it.
          expect(live.json()[c.keptKey], storedKept);
          expect(live.json()[c.editedKey], isNot(storedEdited));
          expect(src.writes, hasLength(1));
          expect(server(src)[c.keptKey], storedKept);
          expect(server(src)[c.editedKey], isNot(storedEdited));

          live.dispose();
          expect(async.pendingTimers, isEmpty);
        });
      });

      test('a failed read with NO edit still retries, so the stored settings '
          'show up once the server answers', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 2;
          final live = c.open(src);
          async.flushMicrotasks();
          async.elapse(ServerReadRetry.first); // 2nd read fails too
          expect(src.reads, 2);
          async.elapse(ServerReadRetry.first * 2); // backoff doubled
          expect(src.reads, 3);
          expect(live.json()[c.keptKey], storedKept);
          expect(src.writes, isEmpty);
          live.dispose();
          expect(async.pendingTimers, isEmpty);
        });
      });

      test('reset after a FAILED read is held too, then written once the '
          'server answers', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 1;
          final live = c.open(src);
          async.flushMicrotasks();
          live.reset();
          async.flushMicrotasks();
          expect(src.writes, isEmpty);
          async.elapse(ServerReadRetry.first);
          expect(src.writes, hasLength(1));
          // The user asked for defaults — that is what is stored now.
          expect(server(src)[c.keptKey], isNot(storedKept));
          live.dispose();
        });
      });

      test('dispose while the read is in flight: nothing thrown', () {
        fakeAsync((async) {
          final src = _Source(c.stored)..failReads = 1;
          final live = c.open(src);
          live.dispose(); // before the first read even fails
          async.flushMicrotasks();
          async.elapse(const Duration(minutes: 5));
          expect(src.reads, 1);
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

      test('a genuinely absent doc settles: the first toggle IS written', () {
        fakeAsync((async) {
          final src = _Source();
          final live = c.open(src);
          async.flushMicrotasks();
          live.edit();
          async.flushMicrotasks();
          expect(src.writes, hasLength(1));
          expect(async.pendingTimers, isEmpty);
          live.dispose();
        });
      });
    });
  }

  test('catalogSettings: a toggle BEFORE the load lands is replayed on the '
      'stored value (the store had no load gate)', () {
    fakeAsync((async) {
      final c = _cases.last;
      final src = _Source(c.stored);
      final live = c.open(src);
      live.edit(); // before the first microtask — the read is still in flight
      async.flushMicrotasks();
      expect(live.json()[c.keptKey], false);
      expect(live.json()[c.editedKey], false);
      expect(src.writes, hasLength(1));
      expect(src.docs[_uid]![c.keptKey], false);
      live.dispose();
    });
  });

  test('catalogSettings local path: a toggle BEFORE the prefs load lands keeps '
      'the stored settings (the new gate, repo == null)', () async {
    SharedPreferences.setMockInitialValues({
      'bs.catalog-settings.v1':
          jsonEncode(CatalogSettings.defaults.copyWith(showVat: false).toJson()),
    });
    final n = CatalogSettingsNotifier()
      ..update((x) => x.copyWith(notifPriceDrop: false));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(n.state.showVat, isFalse);
    expect(n.state.notifPriceDrop, isFalse);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('bs.catalog-settings.v1')!)
        as Map<String, dynamic>;
    expect(saved['showVat'], isFalse);
    expect(saved['notifPriceDrop'], isFalse);
    n.dispose();
  });

  test('ServerReadRetry backs off 5s → 10s → … capped at 1min', () {
    fakeAsync((async) {
      var runs = 0;
      late final ServerReadRetry r;
      r = ServerReadRetry(() async {
        runs++;
        r.schedule();
      });
      r.schedule();
      async.elapse(const Duration(seconds: 5));
      expect(runs, 1);
      async.elapse(const Duration(seconds: 10));
      expect(runs, 2);
      async.elapse(const Duration(seconds: 20 + 40));
      expect(runs, 4);
      async.elapse(const Duration(seconds: 59));
      expect(runs, 4);
      async.elapse(const Duration(seconds: 1));
      expect(runs, 5); // capped at 1min
      r.cancel();
      expect(async.pendingTimers, isEmpty);
    });
  });
}
