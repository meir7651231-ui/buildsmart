// Persistent storage for saved install-studio projects.
// A project = list of anchor SKUs + line temperature + accessories selected +
// optional user-chosen name. Stored as JSON in SharedPreferences under one key
// so the user can reopen yesterday's design without rebuilding it from scratch.

import 'dart:async';
import 'dart:convert';

import 'package:buildsmart/data/repositories/saved_projects_repository.dart';
import 'package:buildsmart/state/remote_ledger_gate.dart'
    show mergeRemoteUnderLocal;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kStorageKey = 'bs.saved_projects.v1';

class SavedProject {
  SavedProject({
    required this.id,
    required this.name,
    required this.anchorSkus,
    required this.tempC,
    required this.accessories,
    required this.savedAt,
    this.branchSkus = const [],
  });

  /// Stable identifier (timestamp at creation).
  final String id;
  String name;
  final List<String> anchorSkus;
  final List<String> branchSkus;
  final int tempC;
  final Set<String> accessories;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'anchorSkus': anchorSkus,
        'branchSkus': branchSkus,
        'tempC': tempC,
        'accessories': accessories.toList(),
        'savedAt': savedAt.toIso8601String(),
      };

  factory SavedProject.fromJson(Map<String, dynamic> j) => SavedProject(
        id: j['id'] as String,
        name: j['name'] as String,
        anchorSkus: (j['anchorSkus'] as List).cast<String>(),
        branchSkus: ((j['branchSkus'] ?? const <dynamic>[]) as List).cast<String>(),
        tempC: (j['tempC'] as num).toInt(),
        accessories: ((j['accessories'] ?? const <dynamic>[]) as List)
            .cast<String>()
            .toSet(),
        savedAt: DateTime.parse(j['savedAt'] as String),
      );
}

class SavedProjectsNotifier extends StateNotifier<List<SavedProject>> {
  SavedProjectsNotifier([this._repo]) : super(const []) {
    // A failed load must never wedge the mutators awaiting it.
    _ready = _load().catchError((Object _) {});
  }

  /// The constructor's load. Every mutator awaits it FIRST: Dart runs an async
  /// body synchronously up to its first await, so on a cold provider the
  /// constructor's `_load()` is already parked on prefs / the server read when
  /// the first `save` lands. Without this wait the mutation flipped the
  /// `_loaded` latch, the load then dropped the stored list, and `_persist`
  /// wrote "just the new item" over everything saved (nightly 2026-11-29).
  late final Future<void> _ready;

  /// The server store for the saved projects (`savedProjects/{uid}`) when
  /// USER_DATA_SERVER is on for a real signed-in user; null (the default) ⇒ the
  /// SharedPreferences path below, byte-identical to before. Injected by
  /// [savedProjectsProvider].
  final SavedProjectsRepository? _repo;

  /// True once any mutation has been applied (or _load completes).
  /// Guards against _load clobbering a mutation that arrived before prefs.
  bool _loaded = false;

  /// Monotonic id suffix — web DateTime is ~1ms-precise, so two saves in the
  /// same millisecond would collide on a timestamp-only id, and `remove(id)` /
  /// `rename(id)` would then hit BOTH. Mirrors worker_notifs / worker_trainings.
  int _seq = 0;

  @override
  set state(List<SavedProject> value) {
    _loaded = true; // mutation happened — block any pending _load
    super.state = value;
  }

  /// How long a mutator / persist waits for the server read before going on
  /// with the edit in memory only. Online the read settles well inside it; a
  /// fresh device with no signal would otherwise hang "שמור" forever.
  static const Duration _remoteWait = Duration(seconds: 3);

  /// The one authoritative server read, memoised. `true` once
  /// `savedProjects/{uid}` was read and applied; `false` when the read FAILED —
  /// the memo is then dropped so the next persist retries. Nothing is written
  /// to the server until it succeeded: a list the device never saw must never
  /// be replaced by "what we happen to hold".
  Future<bool>? _remoteRead;

  /// True once the user edited the list — a late server read is then merged
  /// UNDER the edits (local wins per id) instead of replacing them.
  bool _touched = false;

  /// An edit is live in memory but not yet on the server (the read had not
  /// succeeded when it was made) — flushed as soon as a read does succeed.
  bool _unsaved = false;

  Future<bool> _ensureRemote(SavedProjectsRepository repo) =>
      _remoteRead ??= _readRemote(repo);

  Future<bool> _readRemote(SavedProjectsRepository repo) async {
    try {
      final remote = await repo.load(repo.currentUid);
      if (!mounted) return false;
      final merged = _touched
          ? mergeRemoteUnderLocal<SavedProject>(remote, state, (p) => p.id)
          : List.of(remote);
      merged.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      super.state = merged; // bypass the setter — a load is not an edit
      _loaded = true;
      _remoteOk = true;
      _retryIn = _retryFirst;
      if (_unsaved) unawaited(_persist());
      return true;
    } on Object catch (_) {
      _remoteRead = null; // unknown ≠ empty — retry on the next persist
      _scheduleRetry(repo);
      return false;
    }
  }

  /// True once a server read succeeded — from then on persists write through.
  bool _remoteOk = false;

  static const Duration _retryFirst = Duration(seconds: 5);
  static const Duration _retryMax = Duration(minutes: 1);
  Duration _retryIn = _retryFirst;
  Timer? _retryTimer;

  /// An edit is waiting on a read that FAILED: try again on our own (5s,
  /// doubling to 1min) instead of only when the user happens to edit again —
  /// otherwise a single save made during a hiccup would never reach the server.
  void _scheduleRetry(SavedProjectsRepository repo) {
    if (!_unsaved || !mounted || _retryTimer != null) return;
    _retryTimer = Timer(_retryIn, () {
      _retryTimer = null;
      if (!mounted || _remoteOk) return;
      unawaited(_ensureRemote(repo));
    });
    final next = _retryIn * 2;
    _retryIn = next > _retryMax ? _retryMax : next;
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  /// [_ensureRemote], but never waiting longer than [_remoteWait]: `false` on
  /// a failed read AND on a read still pending (offline, nothing cached).
  Future<bool> _remoteWithin(SavedProjectsRepository repo) =>
      _ensureRemote(repo).timeout(_remoteWait, onTimeout: () => false);

  /// What every mutator awaits first — the stored list. Local path: the
  /// constructor's load. Server path: the server read, bounded.
  Future<void> _beforeMutation() async {
    final repo = _repo;
    if (repo == null) return _ready;
    await _remoteWithin(repo);
    _touched = true;
  }

  Future<void> _load() async {
    final repo = _repo;
    if (repo != null) {
      // Server path (USER_DATA_SERVER): the projects live at `savedProjects/{uid}`
      // — one 0-or-1 doc read, sorted savedAt desc.
      await _ensureRemote(repo);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kStorageKey);
    if (raw == null) {
      _loaded = true;
      return;
    }
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => SavedProject.fromJson(e as Map<String, dynamic>))
          .toList();
      list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      if (!_loaded) {
        super.state = list; // bypass setter so we don't re-persist on load
        _loaded = true;
      }
    } catch (_) {
      // corrupted entry — ignore
      _loaded = true;
    }
  }

  Future<void> _persist() async {
    final repo = _repo;
    if (repo != null) {
      // Server path: mirror the whole list to `savedProjects/{uid}` — but only
      // on top of a list we actually read. Until then the edit stays live in
      // memory and [_readRemote] flushes it once a read succeeds.
      // The mutator already waited (bounded) for the read — never wait twice.
      if (!_remoteOk) {
        _unsaved = true;
        if (_remoteRead == null) {
          unawaited(_ensureRemote(repo)); // the last read failed — retry now
        }
        return;
      }
      _unsaved = false;
      try {
        await repo.save(repo.currentUid, state);
      } catch (_) {
        // write failure — swallow (do not surface as unhandled async error)
      }
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _kStorageKey, jsonEncode(state.map((p) => p.toJson()).toList()));
    } catch (_) {
      // write failure — swallow (do not surface as unhandled async error)
    }
  }

  Future<SavedProject> save({
    required String name,
    required List<String> anchorSkus,
    required int tempC,
    required Set<String> accessories,
    List<String> branchSkus = const [],
  }) async {
    await _beforeMutation(); // never mutate before the stored list is in
    final p = SavedProject(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      name: name,
      anchorSkus: List.of(anchorSkus),
      branchSkus: List.of(branchSkus),
      tempC: tempC,
      accessories: Set.of(accessories),
      savedAt: DateTime.now(),
    );
    if (!mounted) return p; // the account changed while we waited
    state = [p, ...state];
    await _persist();
    return p;
  }

  Future<void> remove(String id) async {
    await _beforeMutation(); // never mutate before the stored list is in
    if (!mounted) return;
    state = state.where((p) => p.id != id).toList();
    await _persist();
  }

  Future<void> rename(String id, String newName) async {
    await _beforeMutation(); // never mutate before the stored list is in
    if (!mounted) return;
    state = [
      for (final p in state)
        if (p.id == id)
          SavedProject(
            id: p.id,
            name: newName,
            anchorSkus: p.anchorSkus,
            branchSkus: p.branchSkus,
            tempC: p.tempC,
            accessories: p.accessories,
            savedAt: p.savedAt,
          )
        else
          p,
    ];
    await _persist();
  }
}

final savedProjectsProvider =
    StateNotifierProvider<SavedProjectsNotifier, List<SavedProject>>(
  // Injects the server store (`savedProjects/{uid}`) when USER_DATA_SERVER is on
  // for a real signed-in user; null (the default) ⇒ the SharedPreferences path,
  // byte-identical to before (the provider value stays null → no rebuild).
  (ref) => SavedProjectsNotifier(ref.watch(savedProjectsRepositoryProvider)),
);
