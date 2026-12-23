// server_read_retry — backoff for a server read that FAILED.
//
// "Unknown" is not "empty": a store whose first server read failed must not
// settle on its defaults (the next edit would then write a defaults-based blob
// over the user's stored doc). It keeps its edits pending and asks again here —
// 5s, doubling to 1min — until the read lands or the store is disposed.

import 'dart:async';

class ServerReadRetry {
  ServerReadRetry(this._attempt);

  /// The read to run again (the store's own load).
  final Future<void> Function() _attempt;

  static const Duration first = Duration(seconds: 5);
  static const Duration max = Duration(minutes: 1);

  Duration _next = first;
  Timer? _timer;
  bool _cancelled = false;

  /// Arm one retry (no-op while one is already armed, or after [cancel]).
  void schedule() {
    if (_cancelled || _timer != null) return;
    _timer = Timer(_next, () {
      _timer = null;
      unawaited(_attempt());
    });
    final doubled = _next * 2;
    _next = doubled > max ? max : doubled;
  }

  /// Stop for good — call from the store's `dispose`.
  void cancel() {
    _cancelled = true;
    _timer?.cancel();
    _timer = null;
  }
}
