import 'dart:convert';

import 'package:buildsmart/data/repositories/backend.dart';
import 'package:buildsmart/data/repositories/worker_attendance_repository.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:buildsmart/state/remote_ledger_gate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// cluster #85ח · נוכחות עובד — on-device clock-in/out, one [AttendanceDay]
/// per username per calendar day. Persisted to SharedPreferences under
/// [kWorkerAttendanceKey] with the `board_auth.dart` idiom: lazy `_load()` in
/// the constructor + a one-shot `_userTouched` guard so a late prefs read can
/// never clobber a clock-in that landed before prefs resolved (ticket-#24
/// race).
///
/// SERVER-SWAP: becomes the server's attendance ledger when the backend
/// lands; until then the device is the single honest source of truth.

/// SharedPreferences key (versioned like the other `bs.*.v1` keys).
const String kWorkerAttendanceKey = 'bs.worker-attendance.v1';

/// `yyyy-MM-dd` key for [d] — the per-day identity of an [AttendanceDay].
String attendanceDateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// One worker-day: the date key plus the clock-in / clock-out instants.
/// [outTs] stays null while the worker is still clocked in.
class AttendanceDay {
  const AttendanceDay({
    required this.username,
    required this.date,
    this.inTs,
    this.outTs,
    this.inLat,
    this.inLng,
    this.outLat,
    this.outLng,
    this.employerId = '',
  });

  /// Board login username (`ran` / `omer` / `demo`) — the same identity key
  /// `boardAuthProvider` carries.
  final String username;

  /// `yyyy-MM-dd` ([attendanceDateKey]).
  final String date;

  /// Id of the contractor who EMPLOYS the worker (the worker→contractor LINK,
  /// `session.employerId`) — lets the contractor's roster scope to THEIR
  /// workers (see [attendanceForEmployer]). Default `''` (field-economy: only
  /// serialised when non-empty). Back-compat: old persisted rows carry no
  /// 'employerId' and decode as `''` (and are excluded from any non-empty
  /// employer query).
  final String employerId;

  final DateTime? inTs;
  final DateTime? outTs;

  /// Optional GPS coordinates captured at clock-in / clock-out. Null when the
  /// device had no fix (permission denied / unsupported) — we never invent a
  /// coordinate. back-compat: older rows lack these keys and decode to null.
  /// json keys: ilat / ilng / olat / olng.
  final double? inLat;
  final double? inLng;
  final double? outLat;
  final double? outLng;

  /// Completed shift length — null while the day is still open (no clock-out).
  Duration? get worked {
    final i = inTs;
    final o = outTs;
    if (i == null || o == null) return null;
    final d = o.difference(i);
    return d.isNegative ? Duration.zero : d;
  }

  AttendanceDay copyWith({
    DateTime? inTs,
    DateTime? outTs,
    double? inLat,
    double? inLng,
    double? outLat,
    double? outLng,
    String? employerId,
  }) =>
      AttendanceDay(
        username: username,
        date: date,
        inTs: inTs ?? this.inTs,
        outTs: outTs ?? this.outTs,
        inLat: inLat ?? this.inLat,
        inLng: inLng ?? this.inLng,
        outLat: outLat ?? this.outLat,
        outLng: outLng ?? this.outLng,
        employerId: employerId ?? this.employerId,
      );

  Map<String, dynamic> toJson() => {
        'username': username,
        'date': date,
        'inTs': inTs?.toIso8601String(),
        'outTs': outTs?.toIso8601String(),
        'ilat': inLat,
        'ilng': inLng,
        'olat': outLat,
        'olng': outLng,
        if (employerId.isNotEmpty) 'employerId': employerId,
      };

  /// Defensive decode — a malformed entry is dropped, never crashes the load.
  static AttendanceDay? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final username = raw['username'];
    final date = raw['date'];
    if (username is! String || date is! String) return null;
    return AttendanceDay(
      username: username,
      date: date,
      inTs: DateTime.tryParse('${raw['inTs']}'),
      outTs: DateTime.tryParse('${raw['outTs']}'),
      inLat: _tryDouble(raw['ilat']),
      inLng: _tryDouble(raw['ilng']),
      outLat: _tryDouble(raw['olat']),
      outLng: _tryDouble(raw['olng']),
      employerId: raw['employerId'] is String ? raw['employerId'] as String : '',
    );
  }

  /// Lenient numeric decode — accepts num or numeric-string, else null
  /// (missing key / malformed value → null, never throws). back-compat.
  static double? _tryDouble(Object? v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }
}

/// Pure helper — [username]'s records in (year, month), oldest→newest. Kept
/// top-level so the screen and tests share one filter.
List<AttendanceDay> attendanceMonth(
  List<AttendanceDay> all,
  String username,
  int year,
  int month,
) {
  final prefix = '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-';
  return all
      .where((d) => d.username == username && d.date.startsWith(prefix))
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
}

/// Pure helper — sum of the COMPLETED shifts in [days] (open days count 0).
Duration attendanceTotal(List<AttendanceDay> days) => days.fold(
      Duration.zero,
      (sum, d) => sum + (d.worked ?? Duration.zero),
    );

/// Pure helper — the `"lat,lng"` query string for [d]'s clock-in location,
/// suitable as a maps/navigation target, or null when no clock-in coordinate
/// was captured. Top-level so the screen, home and tests share one formatter.
String? mapsQueryForDay(AttendanceDay d) {
  final lat = d.inLat;
  final lng = d.inLng;
  if (lat == null || lng == null) return null;
  return '$lat,$lng';
}

/// How long after its clock-in a still-OPEN shift that started on a PREVIOUS
/// calendar day is still "the current shift" — the night shift that crosses
/// midnight (22:00 → 06:00). Beyond it the open day is a forgotten clock-out,
/// not a live shift: it is left as an honest "משמרת פתוחה" and never turned
/// into an invented 15–30 hour working day by the next morning's tap.
const Duration kOvernightShiftWindow = Duration(hours: 12);

bool _isLiveOvernight(AttendanceDay d, DateTime now) {
  final inTs = d.inTs;
  if (inTs == null || d.outTs != null) return false;
  final open = now.difference(inTs);
  return !open.isNegative && open <= kOvernightShiftWindow;
}

/// Pure helper — the record [username]'s clock button acts on at [now]:
/// today's record when there is one, else a shift that was opened on an
/// earlier date and is still live ([kOvernightShiftWindow]), else null.
///
/// The ledger is keyed by the calendar date of the CLOCK-IN. Looking only at
/// today's key made a shift that crosses midnight un-closable: after 00:00 the
/// worker was offered a fresh "כניסה", the real shift stayed open forever and
/// its hours never reached the monthly total / the report to the contractor.
AttendanceDay? activeAttendanceDay(
  List<AttendanceDay> all,
  String username,
  DateTime now,
) {
  final todayKey = attendanceDateKey(now);
  AttendanceDay? overnight;
  for (final d in all) {
    if (d.username != username) continue;
    if (d.date == todayKey) return d;
    if (_isLiveOvernight(d, now) &&
        (overnight == null || d.inTs!.isAfter(overnight.inTs!))) {
      overnight = d;
    }
  }
  return overnight;
}

/// Pure helper — the workers in [employerDays] currently CLOCKED IN: an OPEN
/// day (today's date, `inTs` set, `outTs` still null). [todayKey] is
/// `attendanceDateKey(now)` passed in by the caller so this stays pure (no
/// `DateTime.now()` inside) and trivially testable with fixed date strings.
/// With [now] given, a night shift opened yesterday and still live
/// ([kOvernightShiftWindow]) counts too — the worker is on site after 00:00.
/// Kept top-level so the contractor sheet and tests share one definition.
List<AttendanceDay> clockedInNow(
  List<AttendanceDay> employerDays,
  String todayKey, {
  DateTime? now,
}) =>
    [
      for (final d in employerDays)
        if (d.inTs != null &&
            d.outTs == null &&
            (d.date == todayKey || (now != null && _isLiveOvernight(d, now))))
          d,
    ];

class WorkerAttendanceNotifier extends StateNotifier<List<AttendanceDay>>
    with RemoteLedgerGate<AttendanceDay> {
  WorkerAttendanceNotifier({this.storageKey = kWorkerAttendanceKey, this.repo})
      : super(const []) {
    _load();
  }

  /// The SharedPreferences key this notifier reads/writes. Defaults to the
  /// worker ledger; the courier board passes `'bs.courier-attendance.v1'` so
  /// the two roles never share a ledger (the shared `demo` username would
  /// otherwise leak attendance across boards).
  final String storageKey;

  /// The server store for THIS worker's own ledger (`workerAttendance/{uid}`)
  /// when USER_DATA_SERVER is on for a real signed-in worker; null (the default,
  /// and always for the courier reuse) ⇒ the SharedPreferences path below,
  /// byte-identical to before. Injected by [workerAttendanceProvider].
  final WorkerAttendanceRepository? repo;

  /// One-shot guard (the board_auth idiom): once a clock-in/out has written
  /// state, a late `_load()` becomes non-destructive.
  bool _userTouched = false;

  @override
  bool get ledgerTouched => _userTouched;

  @override
  Object ledgerKeyOf(AttendanceDay row) => '${row.username}|${row.date}';

  Future<void> _load() async {
    final r = repo;
    if (r != null) {
      // Server path (USER_DATA_SERVER): this worker's ledger lives at
      // `workerAttendance/{uid}`. The _userTouched guard still blocks a load
      // from clobbering a clock-in that landed before the read resolved.
      // A read that lands AFTER an edit is merged UNDER it (never discarded —
      // that left the edit's persist holding only the edit); a failed read
      // keeps the in-memory ledger and blocks server writes until a retry reads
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
          if (AttendanceDay.tryFromJson(e) case final d?) d,
      ];
    } on Object catch (_) {
      // Corrupt payload — keep the empty ledger.
    }
  }

  /// Best-effort persist of the WHOLE ledger (every user, full history) on
  /// each clock-in/out — the payload grows unbounded over time (~250 rows per
  /// user per year). Acceptable at on-device demo scale because rows are tiny
  /// JSON (never add heavy fields — no photos in the ledger). SERVER-SWAP:
  /// the server's attendance ledger replaces this full-rewrite persistence.
  Future<void> _persist() async {
    final r = repo;
    if (r != null) {
      // Server path: mirror this worker's WHOLE ledger to `workerAttendance/{uid}`
      // (a worker only ever clocks themself, so `state` is their rows).
      // NEVER whole-list-write over a server ledger this device has not read:
      // that replaced the worker's history with just this edit (fresh/offline
      // device, or an edit racing the first load). Wait for the authoritative
      // read (merged under the edits); a failed read skips this write — the
      // next persist retries, and the edit stays live in memory.
      try {
        if (!await ensureRemoteLoaded(r.loadMine) || !mounted) return;
        await r.saveMine(state);
      } on Object catch (_) {}
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        storageKey,
        jsonEncode([for (final d in state) d.toJson()]),
      );
    } on Object catch (_) {
      // Storage failure (e.g. web quota) — the in-memory ledger stays live;
      // tiny-JSON best-effort, never an unhandled async error.
    }
  }

  /// Today's record for [username], or null when none exists yet.
  AttendanceDay? todayFor(String username) {
    final key = attendanceDateKey(DateTime.now());
    for (final d in state) {
      if (d.username == username && d.date == key) return d;
    }
    return null;
  }

  /// The record the clock button acts on right now — today's, or a night
  /// shift opened yesterday that is still live ([activeAttendanceDay]).
  AttendanceDay? activeFor(String username) =>
      activeAttendanceDay(state, username, DateTime.now());

  /// [username]'s record for the date key [date], or null.
  AttendanceDay? dayFor(String username, String date) {
    for (final d in state) {
      if (d.username == username && d.date == date) return d;
    }
    return null;
  }

  /// Clock IN for today. `false` (no-op) when today already has a clock-in —
  /// one shift per calendar day, honest and simple. [lat]/[lng] are the GPS
  /// fix at clock-in; when null no location is stored (honest — no invented
  /// coordinate). [employerId] is the worker→contractor link (`session
  /// .employerId`) stamped onto the day this is born — it scopes the row to the
  /// employing contractor's roster ([attendanceForEmployer]); default `''`
  /// keeps existing callers (and couriers) working unchanged.
  bool clockIn(String username,
      {double? lat, double? lng, String employerId = ''}) {
    // Also a no-op while a night shift from yesterday is still open: the next
    // tap must close THAT shift, not start a second one on top of it.
    final active = activeFor(username);
    if (active != null && active.inTs != null) return false;
    _userTouched = true;
    final key = attendanceDateKey(DateTime.now());
    state = [
      for (final d in state)
        if (!(d.username == username && d.date == key)) d,
      AttendanceDay(
        username: username,
        date: key,
        inTs: DateTime.now(),
        inLat: lat,
        inLng: lng,
        employerId: employerId,
      ),
    ];
    _persist();
    return true;
  }

  /// Clock OUT of the open shift — today's, or the night shift that started
  /// yesterday ([activeFor]); it is closed under its ORIGINAL date key, so the
  /// hours land on the day the shift began. `false` (no-op) when there is no
  /// open clock-in.
  /// [lat]/[lng] are the GPS fix at clock-out; when null no location is stored
  /// (honest — no invented coordinate). Existing callers that pass no location
  /// keep working.
  bool clockOut(String username, {double? lat, double? lng}) {
    final today = activeFor(username);
    if (today == null || today.inTs == null || today.outTs != null) {
      return false;
    }
    _userTouched = true;
    state = [
      for (final d in state)
        if (d.username == username && d.date == today.date)
          d.copyWith(outTs: DateTime.now(), outLat: lat, outLng: lng)
        else
          d,
    ];
    _persist();
    return true;
  }
}

/// The attendance ledger — every worker-day on this device. Screens filter by
/// the logged username (the worker sees only his own rows, #66).
final workerAttendanceProvider =
    StateNotifierProvider<WorkerAttendanceNotifier, List<AttendanceDay>>(
  (ref) => WorkerAttendanceNotifier(
    repo: ref.watch(workerAttendanceRepositoryProvider),
  ),
);

/// The CONTRACTOR's roster — every WORKER attendance record (worker store
/// only) that names this `employerId`. Couriers use a separate provider/key
/// and are excluded by construction. The contractor's attendance sheet (Wave
/// S) watches this to see who's on-site today. Order: ledger insertion order
/// (oldest→newest, the order rows were clocked in), deterministic and free of
/// timestamp-tie instability; pair with [clockedInNow] for the live list.
final attendanceForEmployer =
    Provider.family<List<AttendanceDay>, String>((ref, employerId) {
  // Server path (USER_DATA_SERVER): the roster is the LIVE employer-scoped
  // query `workerAttendance where employerId == the current contractor's uid`
  // (each worker writes their OWN doc; the rule's employer branch lets the
  // contractor read them). The passed [employerId] is the local demo id — on the
  // server the contractor's own uid is the truth, so it is used instead. Reads
  // the cached stream value (empty until the first snapshot). With
  // kUserDataServer const-false this whole branch is dead code → tree-shaken →
  // the OFF path below is byte-identical.
  if (kUserDataServer && useFirebaseBackend) {
    final myUid = ref.watch(boardAuthProvider)?.uid ?? '';
    if (myUid.isNotEmpty) {
      return ref.watch(employerAttendanceProvider(myUid)).valueOrNull ??
          const [];
    }
  }
  // OFF path (verbatim): filter the device-local ledger by the passed employer.
  final all = ref.watch(workerAttendanceProvider);
  return [for (final d in all) if (d.employerId == employerId) d];
});
