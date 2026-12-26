import 'dart:async';
import 'dart:convert';

import 'package:buildsmart/data/repositories/backend.dart';
import 'package:buildsmart/data/repositories/vacation_requests_repository.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// cluster #85ח · בקשות חופשה — the worker (and since #86.3 the courier)
/// files a request (טפסים → בקשת חופשה), the MANAGER decides it in מרכז
/// השליטה → ניהול → בקשות חופשה. All boards read THIS shared provider, so a
/// decision flips the requester's own list live (the cross-persona pattern
/// of `worker_tasks_engine.dart`). [VacationRequest.role] tells the boards
/// apart — filtering "mine" needs `username && role`.
///
/// Persisted to SharedPreferences under [kVacationRequestsKey] with the
/// `board_auth.dart` idiom (lazy `_load()` + `_userTouched` guard).
/// SERVER-SWAP: becomes a server-side HR queue when the backend lands.

/// SharedPreferences key (versioned like the other `bs.*.v1` keys).
const String kVacationRequestsKey = 'bs.vacation-requests.v1';

/// Request lifecycle — `pending` until the manager decides.
const String kVacationPending = 'pending';
const String kVacationApproved = 'approved';
const String kVacationRejected = 'rejected';

class VacationRequest {
  const VacationRequest({
    required this.id,
    required this.username,
    required this.workerName,
    required this.from,
    required this.to,
    required this.reason,
    required this.createdTs,
    this.role = 'worker',
    this.employerId = '',
    this.status = kVacationPending,
    this.decidedTs,
    this.signature = '',
    this.declared = false,
  });

  final String id;

  /// Board login username (`ran` / `omer` / `demo`).
  final String username;

  /// Hebrew display name of the requester — worker or courier (straight off
  /// the BoardSession).
  final String workerName;

  /// Board role of the requester — `'worker'` or `'courier'`. The shared
  /// queue serves both boards (SPEC #86.3); filtering "mine" by username
  /// alone is NOT enough because the demo `username == 'demo'` is shared
  /// across roles. Back-compat: old persisted records carry no 'role' and
  /// decode as `'worker'` (every pre-courier request really was a worker's).
  final String role;

  /// Id of the contractor who EMPLOYS the requester (the worker→contractor
  /// LINK, `session.employerId`) — lets the contractor's HR queue scope to
  /// THEIR workers (see [requestsForEmployer]). Default `''` (field-economy:
  /// only serialised when non-empty). Back-compat: old persisted records carry
  /// no 'employerId' and decode as `''` (and are excluded from any non-empty
  /// employer query).
  final String employerId;

  /// Inclusive vacation range.
  final DateTime from;
  final DateTime to;

  /// Free-text reason — may be empty.
  final String reason;

  final DateTime createdTs;

  /// [kVacationPending] · [kVacationApproved] · [kVacationRejected].
  final String status;

  /// When the manager decided — null while [kVacationPending].
  final DateTime? decidedTs;

  /// PNG data-URL of the requester's handwritten signature — empty until
  /// signed. Back-compat: old persisted requests have no signature.
  final String signature;

  /// Whether the requester ticked the [kDeclarationText] declaration checkbox
  /// (see `worker_forms.dart`). Back-compat: old persisted records → `false`.
  final bool declared;

  /// `12.6.2026–14.6.2026` — the human range both boards render.
  String get range => from.isAtSameMomentAs(to) || _sameDay(from, to)
      ? _d(from)
      : '${_d(from)}–${_d(to)}';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _d(DateTime d) => '${d.day}.${d.month}.${d.year}';

  VacationRequest copyWith({
    String? status,
    DateTime? decidedTs,
    String? signature,
    bool? declared,
    String? employerId,
  }) =>
      VacationRequest(
        id: id,
        username: username,
        workerName: workerName,
        from: from,
        to: to,
        reason: reason,
        createdTs: createdTs,
        role: role,
        employerId: employerId ?? this.employerId,
        status: status ?? this.status,
        decidedTs: decidedTs ?? this.decidedTs,
        signature: signature ?? this.signature,
        declared: declared ?? this.declared,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'workerName': workerName,
        'from': from.toIso8601String(),
        'to': to.toIso8601String(),
        'reason': reason,
        'createdTs': createdTs.toIso8601String(),
        'role': role,
        if (employerId.isNotEmpty) 'employerId': employerId,
        'status': status,
        'decidedTs': decidedTs?.toIso8601String(),
        'signature': signature,
        'declared': declared,
      };

  /// Defensive decode — a malformed entry is dropped, never crashes the load.
  static VacationRequest? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final username = raw['username'];
    final workerName = raw['workerName'];
    final from = DateTime.tryParse('${raw['from']}');
    final to = DateTime.tryParse('${raw['to']}');
    final created = DateTime.tryParse('${raw['createdTs']}');
    if (id is! String ||
        username is! String ||
        workerName is! String ||
        from == null ||
        to == null ||
        created == null) {
      return null;
    }
    return VacationRequest(
      id: id,
      username: username,
      workerName: workerName,
      from: from,
      to: to,
      reason: raw['reason'] is String ? raw['reason'] as String : '',
      createdTs: created,
      role: raw['role'] is String ? raw['role'] as String : 'worker',
      employerId: raw['employerId'] is String ? raw['employerId'] as String : '',
      status: raw['status'] is String ? raw['status'] as String : kVacationPending,
      decidedTs: DateTime.tryParse('${raw['decidedTs']}'),
      signature: raw['signature'] is String ? raw['signature'] as String : '',
      declared: raw['declared'] == true,
    );
  }
}

class VacationRequestsNotifier extends StateNotifier<List<VacationRequest>> {
  VacationRequestsNotifier({this.repo}) : super(const []) {
    _load();
  }

  /// The server store for the shared queue (`vacationRequests/{requestId}`) when
  /// USER_DATA_SERVER is on for a real signed-in board session; null (the
  /// default) ⇒ the SharedPreferences path, byte-identical. Injected by
  /// [vacationRequestsProvider], scoped to the session role (own queue for a
  /// worker/courier, the whole queue for a manager — see the repo provider).
  /// CROSS-PARTY: submit CREATES a doc, decide UPDATES it; the firestore rule
  /// guarantees a worker can only create their own pending request and never
  /// self-approve.
  final VacationRequestsRepository? repo;

  /// One-shot guard (the board_auth idiom): once a submit/decision has written
  /// state, a late `_load()` becomes non-destructive.
  bool _userTouched = false;

  /// Monotonic id suffix — on web DateTime precision is ~1ms, so two rapid
  /// submits could collide on a timestamp-only id (a decision would then hit
  /// BOTH requests; caught by the 'decision touches ONLY the given id' test).
  int _seq = 0;

  /// The live server subscription (server path only) — see [_applyRemote].
  StreamSubscription<List<VacationRequest>>? _remoteSub;

  /// Requests filed / decided on THIS device that the server has not echoed
  /// back yet. A snapshot that predates the write must not drop the new request
  /// or flip the decision back to pending; once the server shows the write the
  /// entry is dropped and the server is the truth again.
  final Map<String, VacationRequest> _unsentSubmits = {};
  final Map<String, VacationRequest> _unsentDecisions = {};

  Future<void> _load() async {
    final r = repo;
    if (r != null) {
      // Server path (USER_DATA_SERVER): FOLLOW the session-scoped slice of the
      // shared queue (own for a worker/courier, all for a manager). It used to
      // be read once, so a decision made on another device never reached the
      // requester's list (and a new request never reached the manager's) until
      // the app restarted. A failed stream keeps the queue as it is.
      try {
        _remoteSub = r.watchScoped().listen(
          _applyRemote,
          onError: (Object _) {},
        );
      } on Object catch (_) {
        // Could not subscribe — keep the queue as it is.
      }
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final raw = prefs.getString(kVacationRequestsKey);
    if (raw == null || _userTouched) return;
    try {
      final list = jsonDecode(raw) as List;
      if (!mounted || _userTouched) return;
      state = [
        for (final e in list)
          if (VacationRequest.tryFromJson(e) case final r?) r,
      ];
    } on Object catch (_) {
      // Corrupt payload — keep the empty queue.
    }
  }

  /// Replace the queue with a server snapshot, keeping this device's writes
  /// the server has not echoed yet (see [_unsentSubmits]).
  void _applyRemote(List<VacationRequest> remote) {
    if (!mounted) return;
    final next = <VacationRequest>[];
    for (final r in remote) {
      _unsentSubmits.remove(r.id);
      final mine = _unsentDecisions[r.id];
      if (mine != null && r.status == kVacationPending) {
        next.add(mine);
      } else {
        _unsentDecisions.remove(r.id);
        next.add(r);
      }
    }
    state = [...next, ..._unsentSubmits.values];
  }

  @override
  void dispose() {
    _remoteSub?.cancel();
    super.dispose();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kVacationRequestsKey,
        jsonEncode([for (final r in state) r.toJson()]),
      );
    } on Object catch (_) {
      // Storage failure (e.g. web quota) — the in-memory queue stays live;
      // tiny-JSON best-effort, never an unhandled async error.
    }
  }

  /// WORKER/COURIER write — file a new pending request. Returns the created
  /// request. [role] is the requester's board role ('worker' default; the
  /// courier forms screen passes 'courier').
  VacationRequest submit({
    required String username,
    required String workerName,
    required DateTime from,
    required DateTime to,
    required String reason,
    String role = 'worker',
    String employerId = '',
    String signature = '',
    bool declared = false,
  }) {
    _userTouched = true;
    _seq++;
    final r = VacationRequest(
      id: 'vac-${DateTime.now().microsecondsSinceEpoch}-$_seq',
      username: username,
      workerName: workerName,
      from: from,
      to: to,
      reason: reason.trim(),
      createdTs: DateTime.now(),
      role: role,
      employerId: employerId,
      signature: signature,
      declared: declared,
    );
    state = [...state, r];
    final repo0 = repo;
    if (repo0 != null) {
      _unsentSubmits[r.id] = r;
      repo0.submit(r); // server: create vacationRequests/{r.id}
    } else {
      _persist();
    }
    return r;
  }

  /// MANAGER/CONTRACTOR write — approve a pending request. Returns true iff a
  /// real pending→decided transition happened (false on an already-decided row),
  /// so the UI fires its bell/chat/toast EXACTLY once — a double-tap or a second
  /// surface deciding the same request can't double-notify the worker (A2).
  bool approve(String id) => _decide(id, kVacationApproved);

  /// MANAGER/CONTRACTOR write — reject a pending request. Returns true iff it
  /// actually transitioned (see [approve]).
  bool reject(String id) => _decide(id, kVacationRejected);

  bool _decide(String id, String status) {
    // Re-read the LIVE state: only a row that is ACTUALLY still pending
    // transitions, and a repeat decide reports false so the caller skips the
    // duplicate side-effects (the re-read-then-fire idiom).
    if (!state.any((r) => r.id == id && r.status == kVacationPending)) {
      return false;
    }
    _userTouched = true;
    final decidedTs = DateTime.now();
    state = [
      for (final r in state)
        if (r.id == id && r.status == kVacationPending)
          r.copyWith(status: status, decidedTs: decidedTs)
        else
          r,
    ];
    final repo0 = repo;
    if (repo0 != null) {
      _unsentDecisions[id] = state.firstWhere((r) => r.id == id);
      // server: MANAGER/EMPLOYER merges the status flip onto the request doc.
      repo0.decide(id, status, decidedTs);
    } else {
      _persist();
    }
    return true;
  }
}

/// The shared vacation-request queue — the worker board writes (submit), the
/// manager board decides (approve/reject), both watch the same list.
final vacationRequestsProvider =
    StateNotifierProvider<VacationRequestsNotifier, List<VacationRequest>>(
  (ref) =>
      VacationRequestsNotifier(repo: ref.watch(vacationRequestsRepositoryProvider)),
);

/// The CONTRACTOR's HR queue — every WORKER vacation request that names this
/// `employerId` (the worker→contractor LINK), newest-first. The contractor's
/// approval surface (Wave H1b) watches this to decide on THEIR workers only;
/// a request with an empty/other employerId is excluded (scope). Reuses the
/// shared [vacationRequestsProvider] — decisions still flow through
/// `approve`/`reject`, so the requester's own list flips live.
final requestsForEmployer =
    Provider.family<List<VacationRequest>, String>((ref, employerId) {
  // Server path (USER_DATA_SERVER): the LIVE employer-scoped query
  // `vacationRequests where employerId == the current contractor's uid` (the
  // certsForEmployer pattern). Dead code (tree-shaken) when kUserDataServer
  // const-false → the OFF filter below is byte-identical. Reads the cached
  // stream value (empty until the first snapshot).
  if (kUserDataServer && useFirebaseBackend) {
    final myUid = ref.watch(boardAuthProvider)?.uid ?? '';
    if (myUid.isNotEmpty) {
      return [
        for (final r
            in (ref.watch(employerVacationProvider(myUid)).valueOrNull ??
                const <VacationRequest>[]).reversed)
          if (r.role == 'worker') r,
      ];
    }
  }
  final all = ref.watch(vacationRequestsProvider);
  // Newest-first, DETERMINISTIC: iterate the insertion-ordered list in reverse
  // (last-submitted = newest). Avoids the createdTs-tie instability when two
  // requests share a microsecond (List.sort isn't stable) — the _seq/timestamp
  // gotcha. Reload preserves insertion order, so this stays newest-first.
  return [
    for (final r in all.reversed)
      if (r.role == 'worker' && r.employerId == employerId) r,
  ];
});
