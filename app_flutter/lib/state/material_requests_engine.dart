import 'dart:convert';

import 'package:buildsmart/data/repositories/backend.dart'
    show useFirebaseBackend;
import 'package:buildsmart/data/repositories/material_requests_firebase.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wave E3 · material request (worker → contractor) — a STRUCTURED request,
/// NOT a stock edit. The worker files what materials they need; the employing
/// contractor sees it live in an inbox and advances its status
/// (requested → ordered → supplied / declined); the worker watches the status
/// flip live. Mirrors the cross-persona shared-queue pattern of
/// `vacation_requests.dart` (one provider, two boards read it; a contractor
/// decision flips the worker's own list live).
///
/// CRITICAL: this engine NEVER touches `stockProvider`. A material request is
/// a separate REQUEST entity — the worker stays read-only on the employer's
/// stock (`employer_stock.dart`). אין-המצאות: no fabricated items/prices; the
/// worker types the items themselves, empty lines are dropped.
///
/// Persisted to SharedPreferences under [kMaterialRequestsKey] with the
/// `board_auth.dart` / `vacation_requests.dart` idiom (lazy `_load()` +
/// `_userTouched` guard, `mounted` re-checks, best-effort `_persist`).
/// SERVER-SWAP Z: [MaterialRequestsNotifier.bindRemote] becomes the firebase
/// repo binding — until then it is an empty seam.

/// SharedPreferences key (versioned like the other `bs.*.v1` keys).
const String kMaterialRequestsKey = 'bs.material-requests.v1';

/// Request lifecycle. `requested` until the contractor acts; `ordered` once the
/// contractor has placed the order; `supplied` when delivered; `declined` if
/// the contractor rejects it. The worker writes only [kMatReqRequested]; the
/// contractor advances via [MaterialRequestsNotifier.setStatus].
const String kMatReqRequested = 'requested';
const String kMatReqOrdered = 'ordered';
const String kMatReqSupplied = 'supplied';
const String kMatReqDeclined = 'declined';

/// Every known status — `setStatus` guards against writing anything else, so a
/// typo or a stale server value never lands an invalid status on a request.
const Set<String> kMatReqStatuses = {
  kMatReqRequested,
  kMatReqOrdered,
  kMatReqSupplied,
  kMatReqDeclined,
};

class MaterialRequest {
  const MaterialRequest({
    required this.id,
    required this.employerId,
    required this.workerUid,
    required this.username,
    required this.workerName,
    required this.items,
    required this.createdTs,
    this.note = '',
    this.status = kMatReqRequested,
  });

  /// Unique id — `mat-${micros}-${_seq}` (collision-safe on rapid submit; see
  /// the `_seq` note on the notifier and [[buildsmart-flutter-test-gotchas]]).
  final String id;

  /// The contractor this request is addressed to — `session.employerId`
  /// (the Wave-0 link in `board_auth.dart`). The contractor inbox filters on
  /// this via [requestsForEmployer].
  final String employerId;

  /// The requesting worker's uid (`session.uid`) — the SERVER-READY identity,
  /// '' on the local/seed path (only the Firebase-bind mints it). KEPT for the
  /// SERVER-SWAP; do NOT scope on it — it collides at '' for every seed worker
  /// (that was the cross-user leak). Scope on [username] instead.
  final String workerUid;

  /// The requesting worker's board username (`session.username`) — the LOCAL
  /// scope key, populated for every seed/demo worker. [requestsForWorker]
  /// filters on THIS (the #66 per-username idiom shared by VacationRequest /
  /// AttendanceDay / WorkerCert), so each worker sees only their own requests.
  final String username;

  /// Hebrew display name of the requester (straight off the BoardSession) — so
  /// the contractor inbox shows who asked without a second lookup.
  final String workerName;

  /// The requested materials, one item per entry. Free text the worker typed —
  /// empty lines are dropped on [MaterialRequestsNotifier.submit]. אין-המצאות:
  /// nothing here is seeded or fabricated.
  final List<String> items;

  /// Free-text note — may be empty (e.g. "דחוף, נגמר באתר").
  final String note;

  /// Epoch micros at creation — newest-first ordering key for the derived
  /// providers. An int (not DateTime) so the JSON stays tiny and exact.
  final int createdTs;

  /// One of [kMatReqStatuses]. [kMatReqRequested] on submit; the contractor
  /// advances it.
  final String status;

  MaterialRequest copyWith({
    String? employerId,
    String? workerUid,
    String? username,
    String? workerName,
    List<String>? items,
    String? note,
    int? createdTs,
    String? status,
  }) =>
      MaterialRequest(
        id: id,
        employerId: employerId ?? this.employerId,
        workerUid: workerUid ?? this.workerUid,
        username: username ?? this.username,
        workerName: workerName ?? this.workerName,
        items: items ?? this.items,
        note: note ?? this.note,
        createdTs: createdTs ?? this.createdTs,
        status: status ?? this.status,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'employerId': employerId,
        'workerUid': workerUid,
        'username': username,
        'workerName': workerName,
        'items': items,
        'note': note,
        'createdTs': createdTs,
        'status': status,
      };

  /// Defensive decode — a malformed entry is dropped, never crashes the load
  /// (mirrors `VacationRequest.tryFromJson`). Back-compat: an unknown/missing
  /// status decodes as [kMatReqRequested]; a missing note as ''.
  static MaterialRequest? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final employerId = raw['employerId'];
    final workerUid = raw['workerUid'];
    final workerName = raw['workerName'];
    final createdTs = raw['createdTs'];
    if (id is! String ||
        employerId is! String ||
        workerUid is! String ||
        workerName is! String ||
        createdTs is! int) {
      return null;
    }
    final rawItems = raw['items'];
    final items = rawItems is List
        ? [for (final e in rawItems) if (e is String) e]
        : const <String>[];
    final status = raw['status'];
    return MaterialRequest(
      id: id,
      employerId: employerId,
      workerUid: workerUid,
      // Back-compat: a pre-username payload has no key → '' (those old seed
      // records carried workerUid '' anyway, so they correctly fall out of the
      // per-username scope — that empty-key collision WAS the leak).
      username: raw['username'] is String ? raw['username'] as String : '',
      workerName: workerName,
      items: items,
      note: raw['note'] is String ? raw['note'] as String : '',
      createdTs: createdTs,
      status: status is String && kMatReqStatuses.contains(status)
          ? status
          : kMatReqRequested,
    );
  }
}

class MaterialRequestsNotifier extends StateNotifier<List<MaterialRequest>> {
  MaterialRequestsNotifier() : super(const []) {
    _load();
  }

  /// One-shot guard (the board_auth idiom): once a submit/setStatus has written
  /// state, a late `_load()` becomes non-destructive.
  bool _userTouched = false;

  /// Monotonic id suffix — on web DateTime precision is ~1ms, so two rapid
  /// submits could collide on a timestamp-only id (a later `setStatus` would
  /// then hit BOTH requests). Mirrors `vacation_requests.dart`.
  int _seq = 0;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final raw = prefs.getString(kMaterialRequestsKey);
    if (raw == null || _userTouched) return;
    try {
      final list = jsonDecode(raw) as List;
      if (!mounted || _userTouched) return;
      state = [
        for (final e in list)
          if (MaterialRequest.tryFromJson(e) case final r?) r,
      ];
    } on Object catch (_) {
      // Corrupt payload — keep the empty queue.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kMaterialRequestsKey,
        jsonEncode([for (final r in state) r.toJson()]),
      );
    } on Object catch (_) {
      // Storage failure (e.g. web quota) — the in-memory queue stays live;
      // best-effort persist, never an unhandled async error.
    }
  }

  /// WORKER write — file a new material request. Empty/whitespace-only item
  /// lines are dropped (אין-המצאות: only what the worker actually typed). The
  /// id is minted via micros+[_seq] (collision-safe on rapid submit). Status
  /// starts at [kMatReqRequested]. Returns the new request's id.
  String submit({
    required String employerId,
    required String workerUid,
    required String username,
    required String workerName,
    required List<String> items,
    String note = '',
  }) {
    // SERVER-SWAP Z — bound to Firestore: delegate to the repo's verbatim port
    // (same drop-empty + id-mint + append); its optimistic cache notifies back
    // synchronously → [_refreshFromRemote] already mirrored it into state.
    final remote = _remote;
    if (remote != null) {
      _userTouched = true;
      return remote.submit(
        employerId: employerId,
        workerUid: workerUid,
        username: username,
        workerName: workerName,
        items: items,
        note: note,
      );
    }
    _userTouched = true;
    _seq++;
    final cleaned = [
      for (final raw in items)
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    final id = 'mat-${DateTime.now().microsecondsSinceEpoch}-$_seq';
    final r = MaterialRequest(
      id: id,
      employerId: employerId,
      workerUid: workerUid,
      username: username,
      workerName: workerName,
      items: cleaned,
      note: note.trim(),
      createdTs: DateTime.now().microsecondsSinceEpoch,
      status: kMatReqRequested,
    );
    state = [...state, r];
    _persist();
    return id;
  }

  /// CONTRACTOR write — advance a request's status. Guarded: [status] must be a
  /// known [kMatReqStatuses] value, and a request that is already terminal
  /// ([kMatReqSupplied] / [kMatReqDeclined]) is not re-opened — only a
  /// non-terminal request moves (requested/ordered → ordered/supplied/declined).
  /// A no-op (unknown status, missing id, or terminal request) leaves state
  /// untouched.
  ///
  /// Returns true only on a REAL transition (the request exists, is not
  /// terminal, and its status actually changed) — the caller notifies the
  /// worker on `true` only, so a double-tap can't double-notify (the
  /// vacation/training A2 idiom).
  bool setStatus(String id, String status) {
    if (!kMatReqStatuses.contains(status)) return false;
    // SERVER-SWAP Z — bound: delegate to the repo's verbatim port (same guards);
    // the optimistic cache mirrors back synchronously.
    final remote = _remote;
    if (remote != null) {
      _userTouched = true;
      return remote.setStatus(id, status);
    }
    final moves = state.any(
      (r) => r.id == id && !_isTerminal(r.status) && r.status != status,
    );
    if (!moves) return false;
    _userTouched = true;
    state = [
      for (final r in state)
        if (r.id == id && !_isTerminal(r.status))
          r.copyWith(status: status)
        else
          r,
    ];
    _persist();
    return true;
  }

  static bool _isTerminal(String status) =>
      status == kMatReqSupplied || status == kMatReqDeclined;

  /// SERVER-SWAP Z — the bound Firestore-backed repo, or null on the local/demo
  /// path (no Firebase → this engine itself stays the store, byte-identical).
  FirebaseMaterialRequestsRepository? _remote;

  /// SERVER-SWAP Z — bind the Firestore-backed repo so this queue mirrors a
  /// server-side `material_requests` collection (worker writes ↔ contractor
  /// advances, both watch live). Mirrors `orders_engine.dart:bindRemote`
  /// (bind-once + `addListener(_refreshFromRemote)` + immediate refresh).
  /// Nothing calls this on the local/demo path, so the engine stays the
  /// byte-identical store.
  void bindRemote(FirebaseMaterialRequestsRepository repo) {
    if (identical(_remote, repo)) return; // same repo — no-op
    _remote?.removeListener(_refreshFromRemote);
    _remote = repo;
    repo.addListener(_refreshFromRemote);
    _refreshFromRemote();
  }

  /// SERVER-SWAP Z — rebuild engine state from the bound repo's SYNC snapshot
  /// (mirrors `orders_engine.dart:_refreshFromRemote`). No-op while unbound;
  /// flips [_userTouched] so a late `_load()` never clobbers server state.
  void _refreshFromRemote() {
    final r = _remote;
    if (r == null) return;
    _userTouched = true;
    state = List<MaterialRequest>.of(r.all());
  }

  @override
  void dispose() {
    _remote?.removeListener(_refreshFromRemote);
    super.dispose();
  }
}

/// The shared material-request queue — the worker board writes (submit), the
/// contractor board advances (setStatus), both watch the same list.
final materialRequestsProvider =
    StateNotifierProvider<MaterialRequestsNotifier, List<MaterialRequest>>(
  (ref) {
    final n = MaterialRequestsNotifier();
    // SERVER-SWAP Z — under the live Firebase backend bind the Firestore repo so
    // the queue syncs both ways (worker submit ↔ contractor advance). On the
    // Firebase-free path (demo + the whole test suite) nothing is bound and the
    // engine behaves byte-identically. The repo's snapshot listener is cancelled
    // on dispose.
    if (useFirebaseBackend) {
      final repo = FirebaseMaterialRequestsRepository()..attach();
      n.bindRemote(repo);
      ref.onDispose(repo.dispose);
    }
    return n;
  },
);

/// CONTRACTOR inbox — every request addressed to [employerId], newest-first.
/// (E3b reads this for the contractor's inbox sheet.)
final requestsForEmployer =
    Provider.family<List<MaterialRequest>, String>((ref, employerId) {
  final all = ref.watch(materialRequestsProvider);
  final mine = [
    for (final r in all)
      if (r.employerId == employerId) r,
  ]..sort((a, b) => b.createdTs.compareTo(a.createdTs));
  return mine;
});

/// WORKER view — every request this [username] filed, newest-first. The worker
/// stock sheet renders this so the worker sees their own requests + live status.
/// Scopes on the board USERNAME (not workerUid): session.uid is '' for every
/// seed/demo worker, so keying on it collided at '' and leaked every worker's
/// requests to every other (the #66 per-username idiom — mirrors how the worker
/// forms/attendance/certs stores scope — fixes that).
final requestsForWorker =
    Provider.family<List<MaterialRequest>, String>((ref, username) {
  final all = ref.watch(materialRequestsProvider);
  final mine = [
    for (final r in all)
      if (r.username == username) r,
  ]..sort((a, b) => b.createdTs.compareTo(a.createdTs));
  return mine;
});
