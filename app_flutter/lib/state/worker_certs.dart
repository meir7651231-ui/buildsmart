import 'dart:async';
import 'dart:convert';

import 'package:buildsmart/data/repositories/backend.dart';
import 'package:buildsmart/data/repositories/worker_certs_repository.dart';
import 'package:buildsmart/logic/calendar_days.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:buildsmart/state/remote_ledger_gate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// cluster #85ח · ארנק תעודות מקצועיות — the worker's certificate wallet
/// (תיק בטיחות): name / issuer / expiry + an optional photo ref from the
/// camera seam. Expiry drives the red (expired) / amber (≤ a month) badge in
/// `worker_safety_screen.dart`.
///
/// Persisted under [kWorkerCertsKey] with the `board_auth.dart` idiom (lazy
/// `_load()` + one-shot `_userTouched` guard).
/// SERVER-SWAP: becomes the server's verified-certificates store when the
/// backend lands.

/// SharedPreferences key (versioned like the other `bs.*.v1` keys).
const String kWorkerCertsKey = 'bs.worker-certs.v1';

/// Expiry traffic-light for a certificate, derived from [WorkerCert.expiry].
enum CertExpiryStatus { expired, expiringSoon, valid }

class WorkerCert {
  const WorkerCert({
    required this.id,
    required this.username,
    required this.name,
    required this.issuer,
    required this.expiry,
    required this.addedTs,
    this.photo,
    this.employerId = '',
  });

  final String id;

  /// Board login username (`ran` / `omer` / `demo`).
  final String username;

  /// Id of the contractor who EMPLOYS the worker (the worker→contractor LINK,
  /// `session.employerId`) — lets the contractor's view scope to THEIR workers
  /// (see [certsForEmployer]). Default `''` (field-economy: only serialised when
  /// non-empty). Back-compat: old persisted records carry no 'employerId' and
  /// decode as `''` (and are excluded from any non-empty employer query).
  final String employerId;

  /// e.g. "היתר עבודה בגובה".
  final String name;

  /// המנפיק — e.g. "משרד העבודה".
  final String issuer;

  /// Expiry date (date-only semantics — compared by calendar day).
  final DateTime expiry;

  final DateTime addedTs;

  /// Optional photo reference from the camera seam (`pickTaskPhoto`).
  final String? photo;

  /// Red = expired · amber = expires within 31 days · otherwise valid.
  CertExpiryStatus statusAt(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiry.year, expiry.month, expiry.day);
    if (exp.isBefore(today)) return CertExpiryStatus.expired;
    if (daysBetweenDst(today, exp) <= 31) {
      return CertExpiryStatus.expiringSoon;
    }
    return CertExpiryStatus.valid;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'name': name,
        'issuer': issuer,
        'expiry': expiry.toIso8601String(),
        'addedTs': addedTs.toIso8601String(),
        'photo': photo,
        if (employerId.isNotEmpty) 'employerId': employerId,
      };

  /// Defensive decode — a malformed entry is dropped, never crashes the load.
  static WorkerCert? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final username = raw['username'];
    final name = raw['name'];
    final expiry = DateTime.tryParse('${raw['expiry']}');
    final added = DateTime.tryParse('${raw['addedTs']}');
    if (id is! String ||
        username is! String ||
        name is! String ||
        expiry == null ||
        added == null) {
      return null;
    }
    return WorkerCert(
      id: id,
      username: username,
      name: name,
      issuer: raw['issuer'] is String ? raw['issuer'] as String : '',
      expiry: expiry,
      addedTs: added,
      photo: raw['photo'] is String ? raw['photo'] as String : null,
      employerId: raw['employerId'] is String ? raw['employerId'] as String : '',
    );
  }
}

class WorkerCertsNotifier extends StateNotifier<List<WorkerCert>>
    with RemoteLedgerGate<WorkerCert> {
  WorkerCertsNotifier({this.storageKey = kWorkerCertsKey, this.repo})
      : super(const []) {
    _load();
  }

  /// The SharedPreferences key this notifier reads/writes. Defaults to the
  /// worker wallet; the courier board passes `'bs.courier-certs.v1'` so the
  /// two roles never share a wallet (the shared `demo` username would
  /// otherwise leak certificates across boards).
  final String storageKey;

  /// The server store for THIS worker's own wallet (`workerCerts/{uid}`) when
  /// USER_DATA_SERVER is on for a real signed-in worker; null (the default, and
  /// always for the courier reuse) ⇒ the SharedPreferences path, byte-identical.
  /// Injected by [workerCertsProvider].
  final WorkerCertsRepository? repo;

  /// One-shot guard (the board_auth idiom): once an add/remove has written
  /// state, a late `_load()` becomes non-destructive.
  bool _userTouched = false;

  @override
  bool get ledgerTouched => _userTouched;

  @override
  Object ledgerKeyOf(WorkerCert row) => row.id;

  /// Monotonic id suffix — web DateTime is ~1ms-precise, so two adds in the same
  /// millisecond would collide on a timestamp-only id, and `remove(id)` (delete
  /// every row with that id) would then wipe BOTH. Mirrors vacation_requests /
  /// worker_trainings / material_requests.
  int _seq = 0;

  Future<void> _load() async {
    final r = repo;
    if (r != null) {
      // Server path (USER_DATA_SERVER): this worker's wallet lives at
      // `workerCerts/{uid}`. The _userTouched guard still blocks a load from
      // clobbering an add that landed before the read resolved.
      // A read that lands AFTER an edit is merged UNDER it (never discarded —
      // that left the edit's persist holding only the edit); a failed read
      // keeps the in-memory wallet and blocks server writes until a retry reads
      // (see [RemoteLedgerGate]).
      await ensureRemoteLoaded(r.loadMine);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final raw = prefs.getString(storageKey);
    if (raw == null || _userTouched) return;
    try {
      final list = jsonDecode(raw) as List;
      if (!mounted || _userTouched) return;
      state = [
        for (final e in list)
          if (WorkerCert.tryFromJson(e) case final c?) c,
      ];
    } on Object catch (_) {
      // Corrupt payload — keep the empty wallet.
    }
  }

  /// True when the write actually landed; false on a storage failure — most
  /// commonly the web localStorage quota rejecting a too-large certificate
  /// photo data-URL. Honest: callers must NOT pretend the cert was saved.
  Future<bool> _persist() async {
    final r = repo;
    if (r != null) {
      // Server path: mirror this worker's WHOLE wallet to `workerCerts/{uid}`.
      // Firestore has no localStorage photo-quota, so the write is optimistic —
      // return true (a rare server failure is swallowed, never rolls back the
      // UI; the other migrations take the same optimistic stance).
      // NEVER whole-list-write over a server wallet this device has not read:
      // that replaced the worker's history with just this edit (fresh/offline
      // device, or an edit racing the first load). Wait for the authoritative
      // read (merged under the edits); a failed read skips this write — the
      // next persist retries, and the edit stays live in memory.
      try {
        if (!await ensureRemoteLoaded(r.loadMine) || !mounted) return true;
        await r.saveMine(state);
      } on Object catch (_) {}
      return true;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        storageKey,
        jsonEncode([for (final c in state) c.toJson()]),
      );
    } on Object catch (_) {
      return false; // quota exceeded / platform failure — nothing persisted
    }
  }

  /// Add a certificate to [username]'s wallet. Returns the created cert, or
  /// null when the persist FAILED (e.g. the localStorage quota rejected an
  /// oversized photo data-URL) — the in-memory state is rolled back so the
  /// UI never shows a cert that would not survive a reload.
  Future<WorkerCert?> add({
    required String username,
    required String name,
    required String issuer,
    required DateTime expiry,
    String? photo,
    String employerId = '',
  }) async {
    _userTouched = true;
    final cert = WorkerCert(
      id: 'cert-${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      username: username,
      name: name.trim(),
      issuer: issuer.trim(),
      expiry: expiry,
      addedTs: DateTime.now(),
      photo: photo,
      employerId: employerId,
    );
    final before = state;
    state = [...state, cert];
    if (repo != null) {
      // Server path: the write is optimistic (it can never report `false`), and
      // it completes only on the SERVER's ack — after the authoritative read.
      // With no signal neither arrives, so awaiting here left the caller's
      // «שומר…» sheet stuck for good. Start the write and return now: it is
      // sent once the device is back online. LIMIT: until the first server
      // read lands the edit lives in memory only — closing the app before the
      // signal returns loses it (as it did while the sheet was stuck).
      unawaited(_persist());
      return cert;
    }
    final ok = await _persist();
    if (!ok) {
      if (mounted) state = before;
      return null;
    }
    return cert;
  }

  /// Remove a certificate (confirmed destructive in the UI).
  void remove(String id) {
    _userTouched = true;
    state = [
      for (final c in state)
        if (c.id != id) c,
    ];
    _persist();
  }
}

/// The certificate wallet — screens filter by the logged username (#66).
final workerCertsProvider =
    StateNotifierProvider<WorkerCertsNotifier, List<WorkerCert>>(
  (ref) => WorkerCertsNotifier(repo: ref.watch(workerCertsRepositoryProvider)),
);

/// The CONTRACTOR's view of their workers' certifications — every cert that
/// names this `employerId` (the worker→contractor link), newest-first.
/// Deterministic via `all.reversed` (insertion order; avoids createdTs-tie
/// instability). Read-only — the contractor does not edit worker certs.
/// Reuses [WorkerCert.statusAt] for the expiry traffic-light.
final certsForEmployer = Provider.family<List<WorkerCert>, String>((ref, employerId) {
  // Server path (USER_DATA_SERVER): the LIVE employer-scoped query
  // `workerCerts where employerId == the current contractor's uid`. Dead code
  // (tree-shaken) when kUserDataServer const-false → OFF path below is
  // byte-identical. Reads the cached stream value (empty until first snapshot).
  if (kUserDataServer && useFirebaseBackend) {
    final myUid = ref.watch(boardAuthProvider)?.uid ?? '';
    if (myUid.isNotEmpty) {
      return ref.watch(employerCertsProvider(myUid)).valueOrNull ?? const [];
    }
  }
  final all = ref.watch(workerCertsProvider);
  return [for (final c in all.reversed) if (c.employerId == employerId) c];
});
