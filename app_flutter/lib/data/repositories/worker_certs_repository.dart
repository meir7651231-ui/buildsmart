// ─────────────────────────────────────────────────────────────────────────────
// worker_certs_repository — worker-HR local→server migration (mirrors
// worker_attendance_repository): a worker's own certificate wallet at
// `workerCerts/{workerUid}`.
//
// TWO-SIDED (worker writes, employer reads), same shape as attendance:
// `workerCerts/{uid}` holds `{ certs: [ WorkerCert.toJson … ], employerId,
// updatedAt }`; the worker WRITES/READS their own doc, the EMPLOYER (the doc's
// employerId equals the reader) and a manager READ it. Certificate photos are
// PII → the read-scope is strict (never the permissive isSignedIn()).
//
// GATED + DORMANT (byte-identity): [workerCertsRepositoryProvider] returns this
// repo ONLY under `kUserDataServer && useFirebaseBackend` for a real (non-demo)
// signed-in WORKER uid; otherwise null (SharedPreferences path, byte-identical).
// The COURIER reuse now has its OWN server twin — [courierCertsRepositoryProvider]
// (self-only, `courierCerts` collection) at the bottom of this file; null on OFF.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:buildsmart/data/repositories/backend.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:buildsmart/state/worker_certs.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FieldPath;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The worker's own certificate wallet at `workerCerts/{workerUid}` — ONE
/// document per worker holding `{ certs, employerId, updatedAt }`.
class WorkerCertsRepository {
  WorkerCertsRepository(
    this._source, {
    required this.currentUid,
    required this.employerId,
  });

  final RemoteCollectionSource _source;
  final String currentUid;
  final String employerId;

  /// Read `workerCerts/{uid}` and decode its `certs` — the empty list ONLY when the
  /// server confirms there is no doc (a cache-only empty snapshot is withheld by
  /// [readConfirmed]). THROWS when the read fails: "unknown" is not "empty", and
  /// the notifier must never whole-list-write over a ledger it could not read
  /// (that overwrote the worker's server history from a fresh/offline device).
  /// Per-entry tolerant (a bad row is skipped).
  Future<List<WorkerCert>> loadMine() async {
    final docs = await readConfirmed(_source);
    for (final d in docs) {
      if (d.id == currentUid) return _certsOf(d.data);
    }
    return const <WorkerCert>[];
  }

  /// Merge-write the worker's WHOLE wallet to `workerCerts/{uid}` as
  /// `{ certs, employerId, updatedAt }` — `employerId` rides every write so the
  /// employer roster query can scope to it.
  Future<void> saveMine(List<WorkerCert> certs) {
    return _source.set(currentUid, <String, dynamic>{
      'certs': certs.map((c) => c.toJson()).toList(),
      'employerId': employerId,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  static List<WorkerCert> _certsOf(Map<String, dynamic> data) {
    final raw = data['certs'];
    if (raw is! List) return const <WorkerCert>[];
    final out = <WorkerCert>[];
    for (final e in raw) {
      final c = WorkerCert.tryFromJson(e);
      if (c != null) out.add(c);
    }
    return out;
  }

  /// FLATTEN one employer-scoped `workerCerts` snapshot (each doc = one worker's
  /// wallet) into a single cert list for the contractor's HR view.
  static List<WorkerCert> flattenEmployerDocs(List<RemoteDoc> docs) => [
        for (final d in docs) ..._certsOf(d.data),
      ];
}

/// The worker-certs repository provider — gated on a real (non-demo) signed-in
/// worker; null on the OFF path (byte-identical). Mirrors
/// workerAttendanceRepositoryProvider.
final workerCertsRepositoryProvider = Provider<WorkerCertsRepository?>((ref) {
  if (kUserDataServer && useFirebaseBackend) {
    final session = ref.watch(boardAuthProvider);
    if (session != null &&
        session.role == BoardRole.worker &&
        !session.demo &&
        session.uid.isNotEmpty) {
      final uid = session.uid;
      final source = FirestoreCollectionSource(
        'workerCerts',
        scope: (c) => c.where(FieldPath.documentId, isEqualTo: uid),
      );
      return WorkerCertsRepository(
        source,
        currentUid: uid,
        employerId: session.employerId,
      );
    }
  }
  return null;
});

/// The EMPLOYER roster stream — every `workerCerts` doc whose `employerId`
/// equals [employerUid], flattened. BOUNDED (`limit(500)`), read proven by the
/// `workerCerts` rule's employer branch. Mirrors employerAttendanceProvider.
final employerCertsProvider =
    StreamProvider.family<List<WorkerCert>, String>((ref, employerUid) {
  final source = FirestoreCollectionSource(
    'workerCerts',
    scope: (c) => c.where('employerId', isEqualTo: employerUid),
    bound: (q) => q.limit(500),
  );
  return source.snapshots().map(WorkerCertsRepository.flattenEmployerDocs);
});

/// The COURIER certificate repository provider — the SAME [WorkerCertsRepository]
/// class, keyed on the courier's own uid at the SEPARATE `courierCerts/{uid}`
/// collection (the driver-certificate wallet: license/insurance/vehicle). Gated
/// on a real (non-demo) signed-in COURIER; null on the OFF path (byte-identical →
/// the `bs.courier-certs.v1` wallet). SELF-ONLY on the server (no store-roster
/// consumer; `employerId` rides the write forward-ready).
final courierCertsRepositoryProvider = Provider<WorkerCertsRepository?>((ref) {
  if (kUserDataServer && useFirebaseBackend) {
    final session = ref.watch(boardAuthProvider);
    if (session != null &&
        session.role == BoardRole.courier &&
        !session.demo &&
        session.uid.isNotEmpty) {
      final uid = session.uid;
      final source = FirestoreCollectionSource(
        'courierCerts',
        scope: (c) => c.where(FieldPath.documentId, isEqualTo: uid),
      );
      return WorkerCertsRepository(
        source,
        currentUid: uid,
        employerId: session.employerId,
      );
    }
  }
  return null;
});

/// The STORE business-certificate repository provider — the SAME
/// [WorkerCertsRepository] class, keyed on the store's own uid at the SEPARATE
/// `storeCerts/{uid}` collection (the business-license/insurance wallet). Gated
/// on a real (non-demo) signed-in STORE; null on the OFF path (byte-identical →
/// the `bs.store-certs.v1` wallet). SELF-ONLY on the server (a store's own
/// business certs; no roster consumer — `employerId` is '' for a store session).
final storeCertsRepositoryProvider = Provider<WorkerCertsRepository?>((ref) {
  if (kUserDataServer && useFirebaseBackend) {
    final session = ref.watch(boardAuthProvider);
    if (session != null &&
        session.role == BoardRole.store &&
        !session.demo &&
        session.uid.isNotEmpty) {
      final uid = session.uid;
      final source = FirestoreCollectionSource(
        'storeCerts',
        scope: (c) => c.where(FieldPath.documentId, isEqualTo: uid),
      );
      return WorkerCertsRepository(
        source,
        currentUid: uid,
        employerId: session.employerId,
      );
    }
  }
  return null;
});
