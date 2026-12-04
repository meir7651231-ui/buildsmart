// ─────────────────────────────────────────────────────────────────────────────
// remote_ledger_gate — the "read before you whole-list-write" guard for the
// worker self-ledgers that live as ONE server doc per worker
// (`workerAttendance/{uid}` · `workerCerts/{uid}` · `workerTrainings/{uid}`).
//
// THE BUG IT CLOSES: each of those notifiers persists its WHOLE list with a
// merge-write that REPLACES the array. They used to treat a failed / cache-only
// read as "empty" and then let the first edit write `[just-this-edit]` — which
// overwrote the worker's whole server history:
//   • a fresh/reinstalled device with no signal on site (Firestore persistence
//     serves an immediate cache-EMPTY snapshot) → clock-in → history gone;
//   • online, an edit that lands before the load resolves (the `_userTouched`
//     guard then DISCARDED the late server list) → the save holds only the edit.
//
// The gate: a server-path persist first awaits ONE authoritative read
// ([ensureRemoteLoaded]); a late read is MERGED UNDER the local edits (local
// wins per row key) instead of being discarded; and a failed read means "do not
// write yet" (retried on the next persist) — never "write what we have".
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter_riverpod/flutter_riverpod.dart' show StateNotifier;

/// Rows of [remote] whose key is NOT already in [local], followed by [local] —
/// the local edits win per key, every server row the device never saw survives.
/// Pure so the notifiers and tests share one definition.
List<T> mergeRemoteUnderLocal<T>(
  List<T> remote,
  List<T> local,
  Object Function(T row) keyOf,
) {
  final localKeys = {for (final r in local) keyOf(r)};
  return [
    for (final r in remote)
      if (!localKeys.contains(keyOf(r))) r,
    ...local,
  ];
}

/// Mixed into a self-ledger notifier whose server path whole-list-writes.
mixin RemoteLedgerGate<T> on StateNotifier<List<T>> {
  /// True once the user has edited the list in this notifier's lifetime — a
  /// late remote read is then merged under the edits rather than replacing them.
  bool get ledgerTouched;

  /// The identity of a row for [mergeRemoteUnderLocal].
  Object ledgerKeyOf(T row);

  Future<bool>? _remoteReady;

  /// Completes `true` once the server ledger has been read and applied to
  /// `state` (replacing it when untouched, merged under the edits otherwise);
  /// `false` when the read FAILED or the notifier was disposed. Memoised: one
  /// read per lifetime — except after a failure, which the NEXT call retries.
  Future<bool> ensureRemoteLoaded(Future<List<T>> Function() load) =>
      _remoteReady ??= _readRemote(load);

  Future<bool> _readRemote(Future<List<T>> Function() load) async {
    try {
      final remote = await load();
      if (!mounted) return false;
      state = ledgerTouched
          ? mergeRemoteUnderLocal(remote, state, ledgerKeyOf)
          : remote;
      return true;
    } on Object catch (_) {
      _remoteReady = null; // unknown ≠ empty — retry on the next persist
      return false;
    }
  }
}
