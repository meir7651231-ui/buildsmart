// TASKS ENGINE (T3.A · proto §6 [L8023-8200]) — the full משימות screen state:
// the 5-state machine (pending · active · review · done · rejected), the
// manager/worker views, AUTO-ADVANCE (a worker submit promotes that worker's
// next pending task to active), and the WORK_LOG day buckets.
//
// REUSE: this is the same shared-list / 5-state pattern as
// `state/worker_tasks_engine.dart` (the cross-persona W3 bridge) and the
// orders-engine. The existing `workerTasksProvider` powers the 🦺 worker app +
// the manager's approvals badge; THIS engine powers the full §6 משימות SCREEN,
// which additionally needs the verbatim per-task `detail` + `steps` strings and
// the prototype's auto-advance on submit (`taskActionClick` :8133-8145) — fields
// the lean `PersonaTask` doesn't carry. The state machine + statuses are
// byte-identical (`taskStatusInfo` [L8048] = `kTaskStatusLabel`).
//
// VERBATIM seeds: names/workers/days from `data/persona_data.dart`
// (`kPersonaTasks` / `kWorkers`), step lists from `data/phaseb_seeds.dart`
// (`kTaskSteps`), `detail` strings from the prototype §6 (inlined below — they
// live only in the prototype `TASKS` array, not yet in a Dart seed). WORK_LOG
// history from `kWorkLog`. No string invented (R6/R8).

import 'dart:convert';

import 'package:buildsmart/data/persona_data.dart';
import 'package:buildsmart/data/phaseb_seeds.dart';
import 'package:buildsmart/data/repositories/tasks_firebase.dart';
import 'package:buildsmart/state/orders_engine.dart';
import 'package:buildsmart/state/rewards_state.dart';
import 'package:buildsmart/state/worker_notifs.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Verbatim per-task `detail` strings — proto §6 `TASKS[i].detail` [L8024-8033].
/// Keyed by task id (1..5). These live only in the prototype array; inlined here
/// (the only place the §6 screen needs them).
const Map<int, String> kTaskDetail = {
  1: 'חיבור צנרת PEX מהדוד לנקודות. לוודא אטימה בכל חיבור.',
  2: 'התקנת המיכל בקיר לפי הסימון. בדיקת מפלס.',
  3: 'מריחת 2 שכבות איטום + חיזוק פינות.',
  4: 'מיקום הנקז לפי השיפוע. חיבור לקו ניקוז 50 מ"מ.',
  5: 'התקנת הברז וחיבור צינורות גמישים דרך ברזי ניל.',
};

/// One live §6 task — name/worker/days/status from [kPersonaTasks], the verbatim
/// `detail` from [kTaskDetail], step strings from [kTaskSteps]. `photo`/`note`
/// are the worker's runtime report (proto `TASKS[i].photo/.note`).
class TaskItem {
  const TaskItem({
    required this.id,
    required this.name,
    required this.detail,
    required this.worker,
    required this.status,
    required this.days,
    required this.steps,
    this.photo,
    this.note = '',
    this.startedAt,
    this.completedAt,
    this.doneSteps = const {},
    this.orderId,
    this.employerId = '',
    this.assignedWorkerUid = '',
    this.createdBy = '',
    this.scheduledStart,
    this.kind = 'task',
    this.location = '',
    this.severity = '',
  });

  final int id;
  final String name;
  final String detail;
  final int worker; // index into kWorkers (demo fallback identity)
  final String status; // pending·active·review·done·rejected·proposed
  final int days;
  final List<String> steps;

  /// Who AUTHORED the task (Wave G1a, additive) — `'contractor'` (the employer
  /// minted it via [TasksNotifier.createTask]), `'worker'` (the worker PROPOSED
  /// it via [TasksNotifier.proposeTask] → status `'proposed'`, awaiting the
  /// contractor's [TasksNotifier.approveProposal]), or `''` on the verbatim demo
  /// seed (no author recorded). Field-economy: persisted write-when-non-empty so
  /// the seed's overlay stays byte-identical.
  final String createdBy;

  /// Optional link to a shared-engine order (`Order.id`, e.g. `BS-1040`),
  /// carried verbatim from the [kPersonaTasks] seed. When a linked task is
  /// APPROVED, [TasksNotifier.approve] advances that order one stage on the
  /// shared `ordersEngineProvider` (the W3 fold) — so a completed install moves
  /// its order live. Null for tasks with no order binding (the default).
  final String? orderId;

  /// SERVER-READY identity (Wave T1, additive) — the employer (contractor) this
  /// task belongs to, mirroring `Order.contractorUid`. Empty on the verbatim
  /// demo seed; stamped write-when-non-empty when a real session acts (so the
  /// seed + overlay stay byte-identical on the offline/demo path).
  final String employerId;

  /// SERVER-READY identity (Wave T1, additive) — the uid of the worker the task
  /// is assigned to. Empty on the demo seed (the int [worker] is the fallback);
  /// stamped write-when-non-empty when a real worker first acts on it.
  final String assignedWorkerUid;

  /// The worker's proof photo (#85ב): a REAL data-URL
  /// ('data:image/...;base64,…' captured via `services/task_photo.dart`) once
  /// the worker shoots one, the legacy `'demo'` marker for seeded/placeholder
  /// photos, or null when nothing is attached (proto `photo`). Renderers must
  /// handle both forms (data-URL → Image.memory · 'demo' → honest
  /// placeholder — see the submission-history rows in
  /// `screens/worker_reports_tab.dart`).
  final String? photo;
  final String note;

  /// ⏱️ TASK CLOCK (#85ו) — runtime-only stamps, null on the verbatim seed
  /// (no invented history): 'התחל עבודה' ([TasksNotifier.startWork]) sets
  /// [startedAt]; the worker submit sets [completedAt]; a manager reject
  /// clears [completedAt] (the task is back in work).
  final DateTime? startedAt;
  final DateTime? completedAt;

  /// ☑️ Per-step completion (#3) — the indexes into [steps] the worker ticked.
  /// Lives on the engine (NOT widget state) so the checklist survives sheet
  /// close/reopen and an app restart (persisted in the overlay as a
  /// `List<int>`). Empty on the verbatim seed.
  final Set<int> doneSteps;

  /// 📅 GANTT anchor (Wave G2a, additive) — the OPTIONAL planned start date for
  /// the timeline. Null means the task isn't placed on the timeline: the gantt
  /// (G2b) lists it as UNSCHEDULED rather than inventing a date (R6/R8 — no
  /// fabricated date). Serialized exactly like [startedAt]/[completedAt]
  /// (ISO-8601, write-when-non-null), so a pre-G2a / demo payload (no key)
  /// decodes as null and the verbatim seed's overlay stays byte-identical.
  final DateTime? scheduledStart;

  /// 🔧 task vs DEFECT (Wave G3a, additive) — `'task'` (the default, a regular
  /// §6 משימה) or `'defect'` (a ליקוי). A defect reuses the ENTIRE task
  /// lifecycle (authoring / proposal / approval / gantt) — the user's decision
  /// "ליקויים same as משימות". Field-economy: persisted WRITE-WHEN-NON-DEFAULT
  /// (the key appears only for a defect), so the verbatim seed + every regular
  /// task stay byte-identical. Decode → 'task' on a missing/garbage value.
  final String kind;

  /// 📍 the defect's place / מיקום (Wave G3a, additive) — e.g. 'אמבטיה ראשית'.
  /// Empty on a regular task (and any pre-G3a payload). Field-economy: persisted
  /// write-when-non-empty; defensive decode → ''.
  final String location;

  /// ⚠️ the defect's severity / חומרה (Wave G3a, additive) — e.g. 'חמור' /
  /// 'בינוני'. Empty on a regular task (and any pre-G3a payload). Field-economy:
  /// persisted write-when-non-empty; defensive decode → ''.
  final String severity;

  TaskItem copyWith({
    String? status,
    Object? photo = _sentinel,
    String? note,
    Object? startedAt = _sentinel,
    Object? completedAt = _sentinel,
    Set<int>? doneSteps,
    String? employerId,
    String? assignedWorkerUid,
    String? createdBy,
    Object? scheduledStart = _sentinel,
    String? kind,
    String? location,
    String? severity,
  }) =>
      TaskItem(
        id: id,
        name: name,
        detail: detail,
        worker: worker,
        status: status ?? this.status,
        days: days,
        steps: steps,
        photo: photo == _sentinel ? this.photo : photo as String?,
        note: note ?? this.note,
        startedAt:
            startedAt == _sentinel ? this.startedAt : startedAt as DateTime?,
        completedAt: completedAt == _sentinel
            ? this.completedAt
            : completedAt as DateTime?,
        doneSteps: doneSteps ?? this.doneSteps,
        // [orderId] is seed-immutable (never mutated at runtime) — propagate.
        orderId: orderId,
        employerId: employerId ?? this.employerId,
        assignedWorkerUid: assignedWorkerUid ?? this.assignedWorkerUid,
        createdBy: createdBy ?? this.createdBy,
        // 📅 GANTT anchor (Wave G2a) — sentinel-guarded like the other nullable
        // DateTimes, so a date can be CLEARED (pass `scheduledStart: null`).
        scheduledStart: scheduledStart == _sentinel
            ? this.scheduledStart
            : scheduledStart as DateTime?,
        // 🔧 task vs defect (Wave G3a) — plain pass-through (Strings, not
        // sentinel-nullable): a defect's kind is PRESERVED through every
        // copyWith (so approveProposal keeps it a defect), location/severity
        // patchable via editTask.
        kind: kind ?? this.kind,
        location: location ?? this.location,
        severity: severity ?? this.severity,
      );

  static const _sentinel = Object();

  /// Wave A1 — FULL serialization (every field). Seed tasks ride the compact
  /// id-keyed mutation overlay ([TasksNotifier._persist]); only RUNTIME tasks
  /// (contractor-created / worker-proposed, non-seed ids) need the whole record
  /// to survive a restart. Field-economy mirrors the overlay
  /// (write-when-non-empty/non-default).
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'detail': detail,
        'worker': worker,
        'status': status,
        'days': days,
        'steps': steps,
        if (photo != null) 'photo': photo,
        if (note.isNotEmpty) 'note': note,
        if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
        if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
        if (doneSteps.isNotEmpty) 'doneSteps': (doneSteps.toList()..sort()),
        if (orderId != null) 'orderId': orderId,
        if (employerId.isNotEmpty) 'employerId': employerId,
        if (assignedWorkerUid.isNotEmpty) 'assignedWorkerUid': assignedWorkerUid,
        if (createdBy.isNotEmpty) 'createdBy': createdBy,
        if (scheduledStart != null)
          'scheduledStart': scheduledStart!.toIso8601String(),
        if (kind != 'task') 'kind': kind,
        if (location.isNotEmpty) 'location': location,
        if (severity.isNotEmpty) 'severity': severity,
      };

  /// Defensive decode of a full record (mirrors the other engines' tryFromJson)
  /// — a malformed entry returns null and is dropped, never crashes the load.
  static TaskItem? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! int || name is! String) return null;
    return TaskItem(
      id: id,
      name: name,
      detail: raw['detail'] is String ? raw['detail'] as String : '',
      worker: raw['worker'] is int ? raw['worker'] as int : 0,
      status: raw['status'] is String ? raw['status'] as String : 'pending',
      days: raw['days'] is int ? raw['days'] as int : 0,
      steps: raw['steps'] is List
          ? [for (final s in raw['steps'] as List) if (s is String) s]
          : const [],
      photo: raw['photo'] is String ? raw['photo'] as String : null,
      note: raw['note'] is String ? raw['note'] as String : '',
      startedAt: DateTime.tryParse('${raw['startedAt']}'),
      completedAt: DateTime.tryParse('${raw['completedAt']}'),
      doneSteps: raw['doneSteps'] is List
          ? {
              for (final s in raw['doneSteps'] as List)
                if (s is num) s.toInt(),
            }
          : <int>{},
      orderId: raw['orderId'] is String ? raw['orderId'] as String : null,
      employerId:
          raw['employerId'] is String ? raw['employerId'] as String : '',
      assignedWorkerUid: raw['assignedWorkerUid'] is String
          ? raw['assignedWorkerUid'] as String
          : '',
      createdBy: raw['createdBy'] is String ? raw['createdBy'] as String : '',
      scheduledStart: DateTime.tryParse('${raw['scheduledStart']}'),
      kind: raw['kind'] is String ? raw['kind'] as String : 'task',
      location: raw['location'] is String ? raw['location'] as String : '',
      severity: raw['severity'] is String ? raw['severity'] as String : '',
    );
  }
}

/// Build the verbatim §6 seed by joining the existing Dart seeds (R6 reuse).
List<TaskItem> _seedTasks() => [
      for (final t in kPersonaTasks)
        TaskItem(
          id: t.id,
          name: t.name,
          detail: kTaskDetail[t.id] ?? '',
          worker: t.worker,
          status: t.status,
          days: t.days,
          steps: kTaskSteps[t.id] ?? const [],
          // proto seeds photo='demo' for the review/done tasks (3,4); null else.
          photo: (t.status == 'review' || t.status == 'done') ? 'demo' : null,
          note: t.note,
          // W3 fold (Wave T1): carry the seed's order binding so the unified
          // notifier's approve can advance the bound order. Seed-derived only
          // (not persisted) → the overlay payload stays byte-identical.
          orderId: t.orderId,
        ),
    ];

/// Wave T3 (increment 2) — does task [t] belong to the worker viewing the board?
/// OR-TOLERANT by the uid economy: the demo `int worker` index OR the real
/// `assignedWorkerUid`. With [workerUid] empty (OFF / a demo/seed session, whose
/// `board.uid` is '') this is EXACTLY `t.worker == workerIndex` — byte-identical
/// to the pre-T3 filter. Once `kTasksServer` scopes the repo to
/// `assignedWorkerUid == uid`, a contractor-assigned task (whose demo `worker`
/// index may be the 0 default) still shows because its uid matches. Pure ⇒
/// unit-tested; the single predicate every worker surface filters through.
bool workerOwnsTask(TaskItem t, int workerIndex, String workerUid) =>
    t.worker == workerIndex ||
    (workerUid.isNotEmpty && t.assignedWorkerUid == workerUid);

/// PUBLIC accessor for the verbatim §6 seed (Wave T3) — the Firebase tasks repo
/// (`data/repositories/tasks_firebase.dart`) is BORN with this so the cache is
/// non-empty before the first Firestore snapshot (identical genesis to the local
/// engine), and a fresh backend is seeded from it. Returns a fresh list each call
/// (the seed is runtime-built from `kPersonaTasks`, not a const).
List<TaskItem> buildTasksSeed() => _seedTasks();

const String kTasksScreenKey = 'bs.tasks-screen.v1';

/// Wave A1 — FULL records of RUNTIME-created tasks (non-seed ids), so a
/// contractor-created / worker-proposed task survives an app restart (the
/// [kTasksScreenKey] overlay only re-derives the const seeds 1..5). SERVER-READY:
/// the Wave-T1 bindRemote seam syncs these once the Firebase tasks repo lands.
const String kTasksRuntimeKey = 'bs.tasks-runtime.v1';

/// ⏱️ #85ו cross-cluster side-map MIRROR of the clock stamps —
/// `{taskId: {startedAt: iso, completedAt: iso}}`. The reports tab
/// (`screens/worker_reports_tab.dart`, key `kTaskClockKey`) reads it
/// read-only; the engine's [TasksNotifier._persist] is the writer ("the
/// writers live with the engines"). Source of truth stays on [TaskItem].
const String kTaskClockSideMapKey = 'bs.task-clock.v1';

/// 📝 #85ו cross-cluster side-map of manager rejection reasons —
/// `{taskId: reason}`. Read by the reports tab ("דחיות + סיבה",
/// `kTaskRejectNoteKey` there); written by [TasksNotifier.reject] when the
/// manager actually gave a reason (no invented reason otherwise).
const String kTaskRejectNoteSideMapKey = 'bs.task-reject-note.v1';

/// 🪙 DEMO (#85ו): coins credited to the rewards balance per manager-approved
/// task. A fixed demo tariff — the real per-task value comes with the server.
const int kTaskApprovalCoins = 20;

/// The AUTHORED fields of a seed task that differ from the verbatim [seed]
/// (empty when unedited, or for a runtime task with no seed counterpart —
/// those persist as full records under [kTasksRuntimeKey]).
Map<String, Object> _authoredDiff(TaskItem t, TaskItem? seed) {
  if (seed == null) return const {};
  return {
    if (t.name != seed.name) 'name': t.name,
    if (t.detail != seed.detail) 'detail': t.detail,
    if (t.days != seed.days) 'days': t.days,
    if (!listEquals(t.steps, seed.steps)) 'steps': t.steps,
    if (t.worker != seed.worker) 'worker': t.worker,
  };
}

/// Re-apply a persisted [_authoredDiff] onto seed [t] (defensive decode: a
/// missing / wrong-typed key keeps the seed value, so pre-fix payloads load
/// unchanged). Built directly because [TaskItem.copyWith] does not expose the
/// authored fields — the [TasksNotifier.editTask] idiom.
TaskItem _withAuthoredOverlay(Map<dynamic, dynamic> o, TaskItem t) {
  final steps = o['steps'];
  return TaskItem(
    id: t.id,
    name: o['name'] is String ? o['name'] as String : t.name,
    detail: o['detail'] is String ? o['detail'] as String : t.detail,
    worker: o['worker'] is num ? (o['worker'] as num).toInt() : t.worker,
    status: t.status,
    days: o['days'] is num ? (o['days'] as num).toInt() : t.days,
    steps: steps is List ? [for (final s in steps) if (s is String) s] : t.steps,
    photo: t.photo,
    note: t.note,
    startedAt: t.startedAt,
    completedAt: t.completedAt,
    doneSteps: t.doneSteps,
    orderId: t.orderId,
    employerId: t.employerId,
    assignedWorkerUid: t.assignedWorkerUid,
    createdBy: t.createdBy,
    scheduledStart: t.scheduledStart,
    kind: t.kind,
    location: t.location,
    severity: t.severity,
  );
}

/// The id for a new task. LOCAL (no server repo): `max(ids)+1` (or 1), the
/// verbatim device-only sequence. SHARED (TASKS_SERVER — the id IS the global
/// Firestore doc-id `tasks/{id}`): the engine only holds the caller's
/// uid-SCOPED slice, so a scoped `max+1` collided with another party's task —
/// every contractor with no tasks yet minted `tasks/1`; the `set(merge:true)`
/// then hit someone else's doc, the rules denied it as an update, the guarded
/// write swallowed the error and the new task vanished on the next snapshot
/// (same for a worker's proposal). So shared ids are the creation millisecond
/// (globally unique in practice, still ascending/chronological, exact in a
/// JS double) — never below `max+1`, so two creates in one ms stay distinct.
int nextTaskId(Iterable<int> ids, {required bool shared, required int nowMs}) {
  var maxId = 0;
  for (final id in ids) {
    if (id > maxId) maxId = id;
  }
  final next = maxId + 1;
  if (!shared) return next;
  return nowMs > next ? nowMs : next;
}

/// The done marks of [t] re-pointed at an edited [steps] list. A mark follows
/// its step's text: a step that is still in the list stays ticked at its new
/// position, a removed step drops its mark, and a new step starts unticked.
///
/// Steps that did not move keep their mark first, so saving an unchanged list
/// (the edit sheet always sends the steps) never shifts a tick between two
/// steps with the same text. The rest are matched in order, one mark per step.
Set<int> carryDoneSteps(TaskItem t, List<String> steps) {
  final done = t.doneSteps.where((i) => i >= 0 && i < t.steps.length).toList()
    ..sort();
  final taken = <int>{};
  final moved = <int>[];
  for (final i in done) {
    if (i < steps.length && steps[i] == t.steps[i]) {
      taken.add(i);
    } else {
      moved.add(i);
    }
  }
  for (final i in moved) {
    for (var j = 0; j < steps.length; j++) {
      if (steps[j] == t.steps[i] && taken.add(j)) break;
    }
  }
  return taken;
}

class TasksNotifier extends StateNotifier<List<TaskItem>> {
  TasksNotifier({this.persist = true, Ref? ref})
      : _ref = ref,
        super(_seedTasks()) {
    if (persist) _load();
  }

  final bool persist;

  /// Engine→app hooks (#85ו: coins + worker notifications on REAL
  /// transitions). Null in unit tests (`TasksNotifier(persist: false)`) —
  /// hooks are skipped and the state machine behaves exactly as before.
  final Ref? _ref;

  bool _loaded = false;

  /// SERVER-SWAP seam (Wave T1, EMPTY): the bound Firestore-backed tasks repo,
  /// or null on the local/demo path (no Firebase → this engine itself stays the
  /// store, byte-identical). Typed `dynamic` so no Firebase symbol is imported
  /// here — Wave T3 fills `tasks_firebase.dart` + binds via [bindRemote],
  /// mirroring `orders_engine.dart`. Unused until then.
  dynamic _remote;

  /// Persist a compact `{id: {status, photo, note, startedAt, completedAt,
  /// doneSteps}}` overlay onto the verbatim seed — resilient to seed edits
  /// (the worker-tasks-engine pattern). `doneSteps` (#3) rides the overlay as
  /// a plain `List<int>` of ticked step indexes.
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_loaded) return;
      final raw = prefs.getString(kTasksScreenKey);
      final m = (raw != null && raw.isNotEmpty)
          ? jsonDecode(raw) as Map<String, dynamic>
          : const <String, dynamic>{};
      {
        super.state = [
          for (final t in _seedTasks())
            if (m['${t.id}'] is Map)
              _withAuthoredOverlay(m['${t.id}'] as Map, t).copyWith(
                status: (m['${t.id}'] as Map)['status'] as String?,
                photo: (m['${t.id}'] as Map)['photo'] as String?,
                note: (m['${t.id}'] as Map)['note'] as String?,
                startedAt: DateTime.tryParse(
                    (m['${t.id}'] as Map)['startedAt'] as String? ?? ''),
                completedAt: DateTime.tryParse(
                    (m['${t.id}'] as Map)['completedAt'] as String? ?? ''),
                // ☑️ #3 — restore the ticked steps; a pre-#3 payload simply
                // has no key (null → keep the empty default).
                doneSteps: (m['${t.id}'] as Map)['doneSteps'] is List
                    ? {
                        for (final s
                            in (m['${t.id}'] as Map)['doneSteps'] as List)
                          if (s is num) s.toInt(),
                      }
                    : null,
                // SERVER-READY identity (Wave T1) — restore a stamped uid; a
                // pre-T1 / demo payload has no key (null → keep '' default), so
                // the seed stays byte-identical.
                employerId: (m['${t.id}'] as Map)['employerId'] as String?,
                assignedWorkerUid:
                    (m['${t.id}'] as Map)['assignedWorkerUid'] as String?,
                // AUTHOR (Wave G1a) — defensive decode; a pre-G1a / demo payload
                // has no key or a non-String (null → keep '' default), so old
                // persisted tasks decode unchanged and never crash.
                createdBy: (m['${t.id}'] as Map)['createdBy'] is String
                    ? (m['${t.id}'] as Map)['createdBy'] as String
                    : '',
                // 📅 GANTT anchor (Wave G2a) — defensive decode mirroring
                // startedAt/completedAt: tryParse over a missing/garbage value
                // yields null (the seed default = unscheduled), so a pre-G2a /
                // demo payload (no key) decodes back-compat as null and never
                // crashes. The sentinel-guarded copyWith carries null through.
                scheduledStart: DateTime.tryParse(
                    (m['${t.id}'] as Map)['scheduledStart'] as String? ?? ''),
                // 🔧 task vs defect (Wave G3a) — defensive decode mirroring
                // createdBy: a pre-G3a / demo / regular-task payload has no
                // 'kind'/'location'/'severity' key (or a non-String), so it
                // decodes back-compat as 'task'/''/'' and is NOT a defect.
                kind: (m['${t.id}'] as Map)['kind'] is String
                    ? (m['${t.id}'] as Map)['kind'] as String
                    : 'task',
                location: (m['${t.id}'] as Map)['location'] is String
                    ? (m['${t.id}'] as Map)['location'] as String
                    : '',
                severity: (m['${t.id}'] as Map)['severity'] is String
                    ? (m['${t.id}'] as Map)['severity'] as String
                    : '',
              )
            else
              t,
        ];
        // Wave A1 — restore RUNTIME tasks (non-seed ids: contractor createTask /
        // worker proposeTask) from their FULL records, so they survive a restart
        // (the overlay above only rebuilds the const seeds). bindRemote (T1)
        // will sync these live once the Firebase tasks repo lands.
        final rawRt = prefs.getString(kTasksRuntimeKey);
        if (rawRt != null && rawRt.isNotEmpty) {
          final seedIds = {for (final t in kPersonaTasks) t.id};
          final runtime = [
            for (final e in jsonDecode(rawRt) as List)
              if (TaskItem.tryFromJson(e) case final t?
                  when !seedIds.contains(t.id))
                t,
          ];
          if (runtime.isNotEmpty) super.state = [...state, ...runtime];
        }
        _loaded = true;
      }
    } on Object catch (_) {
      _loaded = true;
    }
  }

  Future<void> _persist() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final seeds = {for (final t in _seedTasks()) t.id: t};
      await prefs.setString(
        kTasksScreenKey,
        jsonEncode({
          for (final t in state)
            '${t.id}': {
              // ✏️ Nightly 2026-11-27 — a contractor's editTask/assignTask on a
              // SEED task (name/detail/days/steps/worker) was memory-only: the
              // overlay never carried these and seed ids are excluded from the
              // runtime full-record key, so F5 reverted the edit. Written
              // WRITE-WHEN-DIFFERENT from the seed ⇒ an unedited seed's payload
              // stays byte-identical.
              ..._authoredDiff(t, seeds[t.id]),
              'status': t.status,
              'photo': t.photo,
              'note': t.note,
              'startedAt': t.startedAt?.toIso8601String(),
              'completedAt': t.completedAt?.toIso8601String(),
              // ☑️ #3 — the ticked step indexes, sorted for a stable payload.
              'doneSteps': t.doneSteps.toList()..sort(),
              // SERVER-READY identity (Wave T1) — WRITE-WHEN-NON-EMPTY (the uid
              // economy): the keys appear ONLY once a real session stamps them,
              // so the verbatim demo seed's overlay payload stays byte-identical.
              if (t.employerId.isNotEmpty) 'employerId': t.employerId,
              if (t.assignedWorkerUid.isNotEmpty)
                'assignedWorkerUid': t.assignedWorkerUid,
              // AUTHOR (Wave G1a) — same field-economy: the key appears only
              // once an author is recorded (createTask='contractor',
              // proposeTask='worker'), so the verbatim demo seed stays
              // byte-identical.
              if (t.createdBy.isNotEmpty) 'createdBy': t.createdBy,
              // 📅 GANTT anchor (Wave G2a) — WRITE-WHEN-NON-NULL (the same
              // field-economy): the key appears only once a task is actually
              // scheduled, so an unscheduled task + the verbatim demo seed stay
              // byte-identical. ISO-8601, mirroring startedAt/completedAt.
              if (t.scheduledStart != null)
                'scheduledStart': t.scheduledStart!.toIso8601String(),
              // 🔧 task vs DEFECT (Wave G3a) — `kind` rides WRITE-WHEN-NON-
              // DEFAULT (the key appears only for a 'defect'), location/severity
              // write-when-non-empty: a regular task's payload omits all three,
              // so the verbatim seed + every regular task stay byte-identical.
              if (t.kind != 'task') 'kind': t.kind,
              if (t.location.isNotEmpty) 'location': t.location,
              if (t.severity.isNotEmpty) 'severity': t.severity,
            },
        }),
      );
      // Wave A1 — persist RUNTIME tasks (non-seed ids) as FULL records so they
      // survive a restart; the overlay above only re-derives the const seeds.
      // LOCAL PATH ONLY: while a server repo is bound, `state` IS the server
      // snapshot (for a manager the whole org's tasks) — the server is the
      // store, and this unscoped device key outlives the session: after
      // sign-out (repo → null) the rebuilt local engine restored the previous
      // person's tasks from it (nightly 2026-11-29). Never write it bound.
      if (_remote == null) {
        final seedIds = {for (final t in kPersonaTasks) t.id};
        await prefs.setString(
          kTasksRuntimeKey,
          jsonEncode([
            for (final t in state)
              if (!seedIds.contains(t.id)) t.toJson(),
          ]),
        );
      }
      // ⏱️ #85ו: mirror the clock stamps into the bs.task-clock.v1 side-map
      // for the read-only consumer (worker_reports_tab.dart). Tasks with no
      // stamp are omitted — an empty/missing entry IS the honest "no
      // measurement" state there.
      await prefs.setString(
        kTaskClockSideMapKey,
        jsonEncode({
          for (final t in state)
            if (t.startedAt != null || t.completedAt != null)
              '${t.id}': {
                'startedAt': t.startedAt?.toIso8601String(),
                'completedAt': t.completedAt?.toIso8601String(),
              },
        }),
      );
    } on Object catch (_) {}
  }

  @override
  set state(List<TaskItem> value) {
    _loaded = true;
    super.state = value;
    _persist();
  }

  TaskItem? _byId(int id) {
    final i = state.indexWhere((t) => t.id == id);
    return i < 0 ? null : state[i];
  }

  void _patch(int id, TaskItem Function(TaskItem) f) {
    final idx = state.indexWhere((t) => t.id == id);
    if (idx < 0) return;
    // Route the patched task through _commit so a bound repo (Wave T3) gets the
    // write; unbound this is the same local replace-by-id as before.
    _commit(f(state[idx]));
  }

  /// WORKER attaches a proof photo — `taskUpload` (proto :8147). [photo] is
  /// the REAL captured data-URL ('data:image/...;base64,…', #85ב via
  /// `services/task_photo.dart`); the legacy 'demo' marker remains the default
  /// so older callers keep their honest placeholder rendering.
  void attachPhoto(int id, [String photo = 'demo']) =>
      _patch(id, (t) => t.copyWith(photo: photo));

  /// WORKER step checklist (#3) — toggle ONE step's done mark on the engine
  /// (the worker sheet's checkbox). Persists with the overlay, so the ticks
  /// survive sheet close/reopen and an app restart. A no-op on an unknown
  /// task or an out-of-range index.
  void toggleStep(int taskId, int stepIndex) {
    final t = _byId(taskId);
    if (t == null) return;
    if (stepIndex < 0 || stepIndex >= t.steps.length) return;
    _patch(taskId, (x) {
      final next = Set<int>.from(x.doneSteps);
      if (!next.add(stepIndex)) next.remove(stepIndex);
      return x.copyWith(doneSteps: next);
    });
  }

  /// WORKER 'התחל עבודה' (#85ו) — stamps the task clock. Allowed on the
  /// current bucket only (`active`/`rejected`); one-shot — the clock keeps
  /// counting through a reject-and-fix cycle so the elapsed figure stays one
  /// honest number. [submitForReview] stamps [TaskItem.completedAt].
  ///
  /// Identity (Wave T1, additive): [workerUid]/[employerId] are OPTIONAL — when
  /// a real session passes a non-empty value, the worker's first touch stamps
  /// [TaskItem.assignedWorkerUid]/[TaskItem.employerId] (write-when-non-empty).
  /// Null/empty (every existing caller + unit test) → no stamp, back-compat.
  /// The clock guard is unchanged: the stamp rides the same one-shot _patch, so
  /// it lands on the FIRST 'התחל עבודה' only (a re-entry returns before the patch).
  void startWork(int id, {String? workerUid, String? employerId}) {
    final t = _byId(id);
    if (t == null) return;
    if (t.status != 'active' && t.status != 'rejected') return;
    if (t.startedAt != null) return;
    _patch(
      id,
      (x) => _stampIdentity(
        x.copyWith(startedAt: DateTime.now()),
        workerUid: workerUid,
        employerId: employerId,
      ),
    );
  }

  /// Write-when-non-empty identity stamp (Wave T1) — mirrors the uid economy on
  /// `Order.contractorUid`: a non-empty [workerUid]/[employerId] overwrites the
  /// task's field; null/empty leaves it as-is (so the demo seed + overlay stay
  /// byte-identical on the offline path). Pure — returns the patched [TaskItem].
  TaskItem _stampIdentity(TaskItem t, {String? workerUid, String? employerId}) {
    final uid = workerUid?.trim();
    final emp = employerId?.trim();
    if ((uid == null || uid.isEmpty) && (emp == null || emp.isEmpty)) return t;
    return t.copyWith(
      assignedWorkerUid: (uid != null && uid.isNotEmpty) ? uid : null,
      employerId: (emp != null && emp.isNotEmpty) ? emp : null,
    );
  }

  /// WORKER "שלח לאישור" — `taskActionClick` (proto :8133-8145): a current task
  /// (`active`/`rejected`) → `review`; the photo defaults to 'demo' if missing;
  /// the worker's [note] is saved. AUTO-ADVANCE: that worker's next `pending`
  /// task becomes `active`. A no-op unless the task is in a worker-owned status.
  ///
  /// Identity (Wave T1, additive): [workerUid]/[employerId] are OPTIONAL — when
  /// non-empty (a real session), the submit stamps the task's
  /// [TaskItem.assignedWorkerUid]/[TaskItem.employerId] (write-when-non-empty).
  /// The `id`/`note` signature is FROZEN; null identity (existing callers +
  /// unit tests) → no stamp, fully back-compat.
  void submitForReview(int id,
      {String? note, String? workerUid, String? employerId}) {
    final t = _byId(id);
    if (t == null) return;
    if (t.status != 'active' && t.status != 'rejected') return;
    _patch(
      id,
      (x) => _stampIdentity(
        x.copyWith(
          status: 'review',
          photo: x.photo ?? 'demo',
          note: note ?? x.note,
          // ⏱️ task clock (#85ו): the submit stamps the completion time.
          completedAt: DateTime.now(),
        ),
        workerUid: workerUid,
        employerId: employerId,
      ),
    );
    // auto-advance: promote the same worker's next queued task.
    // Same worker = same uid when the task carries one (on the server every real
    // worker shares the 0 index, so an index-only match promoted ANOTHER
    // worker's queued task and left this worker's own queue stuck).
    final next = state
        .where((x) => _sameWorker(t, x) && x.status == 'pending')
        .toList();
    if (next.isNotEmpty) {
      _patch(next.first.id, (x) => x.copyWith(status: 'active'));
      // 🔔 #85ו: the auto-advance IS the new-assignment event — the worker's
      // next queued task just became their live task.
      _ref?.read(workerNotifsProvider.notifier).addForWorker(
            t.worker,
            emoji: '📋',
            title: 'משימה חדשה הוקצתה',
            body: next.first.name,
          );
    }
  }

  /// MANAGER approve — `taskApprove` (proto :8149): `review` → `done` (✅ אושר).
  /// #85ו side-effects (skipped without a [_ref], i.e. in unit tests): 🪙 DEMO
  /// coins onto the rewards balance + a 🔔 runtime notification for the task's
  /// worker. Both fire only on the real review→done transition (the status
  /// guard), so a re-approve can never double-award.
  ///
  /// W3 ORDER FOLD (Wave T1): when the approved task is bound to an order
  /// ([TaskItem.orderId], carried from the seed), the approval also advances
  /// that order ONE stage on the shared [ordersEngineProvider] — folded in from
  /// the former `WorkerTasksNotifier.approve` so a completed install still moves
  /// its order live. The `review`-status guard above gates it, so a re-approve
  /// (e.g. the legacy dual-call from the manager dashboard) can never advance
  /// twice. Skipped without a [_ref] (unit tests with no provider graph).
  void approve(int id) {
    final t = _byId(id);
    if (t == null || t.status != 'review') return;
    final orderId = t.orderId;
    _patch(id, (x) => x.copyWith(status: 'done'));
    final r = _ref;
    if (r == null) return;
    if (orderId != null) {
      r.read(ordersEngineProvider.notifier).advance(orderId);
    }
    r.read(rewardsProvider.notifier).awardCoins(kTaskApprovalCoins);
    r.read(workerNotifsProvider.notifier).addForWorker(
          t.worker,
          emoji: '✅',
          title: 'המשימה אושרה — +$kTaskApprovalCoins מטבעות',
          body: t.name,
        );
  }

  /// MANAGER reject — `taskReject` (proto :8150): `review` → `rejected`, clearing
  /// the photo (proto sets `photo=null`) so the worker re-shoots. #85ו: also
  /// clears the completion stamp (the task is back in work) and notifies the
  /// worker — with the manager's [reason] when one was given (UI seam; no
  /// invented reason otherwise). A real reason is also mirrored into the
  /// [kTaskRejectNoteSideMapKey] side-map for the reports tab.
  void reject(int id, {String? reason}) {
    final t = _byId(id);
    if (t == null || t.status != 'review') return;
    _patch(
      id,
      (x) => x.copyWith(status: 'rejected', photo: null, completedAt: null),
    );
    final why = reason?.trim();
    if (why != null && why.isNotEmpty) _saveRejectNote(id, why);
    final r = _ref;
    if (r == null) return;
    r.read(workerNotifsProvider.notifier).addForWorker(
          t.worker,
          emoji: '🔁',
          title: (why == null || why.isEmpty)
              ? 'הוחזרה לתיקון — צלם שוב ושלח לאישור'
              : 'הוחזרה לתיקון: $why',
          body: t.name,
        );
  }

  /// Merge ONE manager rejection reason into the bs.task-reject-note.v1
  /// side-map (`{taskId: reason}`) — read by the reports tab ("דחיות + סיבה").
  /// Read-modify-write so earlier reasons for other tasks survive.
  Future<void> _saveRejectNote(int id, String reason) async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kTaskRejectNoteSideMapKey);
      final m = (raw == null || raw.isEmpty)
          ? <String, dynamic>{}
          : jsonDecode(raw) as Map<String, dynamic>;
      m['$id'] = reason;
      await prefs.setString(kTaskRejectNoteSideMapKey, jsonEncode(m));
    } on Object catch (_) {}
  }

  void resetToSeed() {
    final r = _remote;
    if (r != null) {
      r.replaceAll(buildTasksSeed()); // whole-cache optimistic replace + reseed
      return;
    }
    state = _seedTasks();
  }

  // ───────────────────────────────────────────────────────────────────────
  // CONTRACTOR AUTHORING (Wave T2a, ADDITIVE) — the employer creates / edits /
  // (re)assigns a task on the SINGLE [tasksProvider], so the worker board
  // (filtered by [TaskItem.worker] / [assignedWorkerUid]) reflects it LIVE.
  // These do NOT touch the seed/overlay/persist machinery above — they ride the
  // public `state` setter (which persists) exactly like the existing mutators.
  // ───────────────────────────────────────────────────────────────────────

  /// The id for a newly created/proposed task — [nextTaskId] over the live list,
  /// in SHARED mode while a server repo is bound (doc-id = `tasks/{id}`).
  int _nextId() => nextTaskId(
        state.map((t) => t.id),
        shared: _remote != null,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );

  /// CONTRACTOR "משימה חדשה" — mint a fresh task and append it to the live list.
  /// The id is `max(existing ids)+1` (1 on an empty list) on the local path, a
  /// globally-unique creation-ms id while a server repo is bound
  /// ([nextTaskId]); the initial status is
  /// the seed's not-yet-started bucket (`'pending'`, matching the [kPersonaTasks]
  /// queued seeds). [employerId]/[assignedWorkerUid] are stamped
  /// WRITE-WHEN-NON-EMPTY (the uid economy — empty leaves the field '' so the
  /// demo path stays byte-identical). The int [worker] is the demo-fallback
  /// addressing the worker board filters on. Returns the new task's id.
  int createTask({
    required String name,
    String detail = '',
    int days = 1,
    List<String> steps = const [],
    int worker = 0,
    String assignedWorkerUid = '',
    String employerId = '',
    DateTime? scheduledStart,
    String kind = 'task',
    String location = '',
    String severity = '',
  }) {
    final id = _nextId();
    final emp = employerId.trim();
    final uid = assignedWorkerUid.trim();
    _commit(
      TaskItem(
        id: id,
        name: name,
        detail: detail,
        worker: worker,
        status: 'pending',
        days: days,
        steps: steps,
        employerId: emp,
        assignedWorkerUid: uid,
        createdBy: 'contractor',
        // 📅 GANTT anchor (Wave G2a) — additive, default null (unscheduled), so
        // every existing caller keeps today's behavior (no invented date).
        scheduledStart: scheduledStart,
        // 🔧 task vs DEFECT (Wave G3a) — the contractor "opens a defect" via
        // createTask(kind:'defect', location:, severity:); default 'task'/''/''
        // keeps every existing caller a regular task (byte-identical payload).
        kind: kind,
        location: location,
        severity: severity,
      ),
    );
    // A task minted for a worker who has NOTHING on their plate must not sit
    // «בתור» forever — see [_promoteIfIdle].
    _promoteIfIdle(id);
    return id;
  }

  /// Is [x] addressed to the same worker as [t]? The uid when [t] carries one,
  /// else the demo int index among uid-less tasks.
  static bool _sameWorker(TaskItem t, TaskItem x) =>
      t.assignedWorkerUid.isNotEmpty
          ? x.assignedWorkerUid == t.assignedWorkerUid
          : x.assignedWorkerUid.isEmpty && x.worker == t.worker;

  /// Start a queued task when its worker is idle. A queued (`'pending'`) task
  /// only ever became `'active'` as the auto-advance inside [submitForReview] —
  /// i.e. when THAT worker submitted a current task. A worker with no current
  /// task (`active`/`rejected`) has nothing to submit, so a task the contractor
  /// created for (or reassigned to) them stayed queued forever and the worker
  /// could neither start nor submit it. Called right after such a write.
  ///
  /// Identity is the uid when the task carries one, else the demo int index
  /// among uid-less tasks — on the server every real worker shares index 0, so
  /// an int-only match would conflate them. A uid-less task on a BOUND repo is
  /// unassigned (a contractor-opened defect "starts unassigned") → left queued
  /// until it is assigned. The worker's EARLIEST queued task is the one promoted
  /// (same order as the auto-advance), which also releases a task stuck by this
  /// bug before the fix. The create stays `'pending'` and the promotion is a
  /// separate write on purpose: `firestore.rules` only lets an employer CREATE
  /// with `status == 'pending'`, and the worker's server bell
  /// (`functions/src/taskNotifs.ts`) keys on the pending→active UPDATE.
  void _promoteIfIdle(int id) {
    final t = _byId(id);
    if (t == null || t.status != 'pending') return;
    final uid = t.assignedWorkerUid;
    if (uid.isEmpty && _remote != null) return;
    final mine = state.where((x) => _sameWorker(t, x)).toList();
    if (mine.any((x) => x.status == 'active' || x.status == 'rejected')) return;
    final next = mine.firstWhere((x) => x.status == 'pending');
    _patch(next.id, (x) => x.copyWith(status: 'active'));
    // The local bell is keyed by the DEMO index → usernames. A uid-addressed
    // task carries the 0 default index, so it would ring demo worker 0 on the
    // contractor's own device; the real worker's bell is the server function.
    if (next.assignedWorkerUid.isNotEmpty) return;
    _ref?.read(workerNotifsProvider.notifier).addForWorker(
          next.worker,
          emoji: '📋',
          title: 'משימה חדשה הוקצתה',
          body: next.name,
        );
  }

  // ───────────────────────────────────────────────────────────────────────
  // WORKER PROPOSAL (Wave G1a, ADDITIVE) — the REVERSE direction of authoring:
  // the WORKER proposes their own next job, which enters a NEW `'proposed'`
  // bucket awaiting the CONTRACTOR's approval ([approveProposal] → `'active'`)
  // or rejection ([rejectProposal] → `'rejected'`). These ride the same public
  // `state` setter (persists) as every other mutator. They are kept SEPARATE
  // from [approve]/[reject] (which guard `'review'` = the worker's COMPLETION
  // submit) so the two lifecycles never collide.
  // ───────────────────────────────────────────────────────────────────────

  /// WORKER "הצע משימה" — mint a worker-PROPOSED task on the live list. Mirrors
  /// [createTask] (id = `max(existing ids)+1`, write-when-non-empty identity)
  /// but the initial status is the NEW `'proposed'` bucket and the author is
  /// stamped `'worker'`. The worker proposes their OWN next job → the caller
  /// passes [worker]/[assignedWorkerUid] = self, so it auto-addresses the
  /// proposer's board scope. Awaits the contractor's [approveProposal]. Returns
  /// the new task's id.
  int proposeTask({
    required String name,
    required int worker,
    String detail = '',
    int days = 1,
    List<String> steps = const [],
    String assignedWorkerUid = '',
    String employerId = '',
    DateTime? scheduledStart,
    String kind = 'task',
    String location = '',
    String severity = '',
  }) {
    final id = _nextId();
    final emp = employerId.trim();
    final uid = assignedWorkerUid.trim();
    _commit(
      TaskItem(
        id: id,
        name: name,
        detail: detail,
        worker: worker,
        status: 'proposed',
        days: days,
        steps: steps,
        employerId: emp,
        assignedWorkerUid: uid,
        createdBy: 'worker',
        // 📅 GANTT anchor (Wave G2a) — additive, default null (unscheduled); a
        // worker can propose a job with a planned start, else it stays off the
        // timeline (no invented date).
        scheduledStart: scheduledStart,
        // 🔧 task vs DEFECT (Wave G3a) — the worker "reports a defect" via
        // proposeTask(kind:'defect', location:, severity:) → it enters the SAME
        // 'proposed' bucket awaiting the contractor's approveProposal (a
        // worker-reported defect runs the G1 approval flow). Default keeps it a
        // regular proposed task.
        kind: kind,
        location: location,
        severity: severity,
      ),
    );
    return id;
  }

  /// CONTRACTOR approve-proposal — `proposed` → `active` (the proposed job
  /// enters the worker's active queue). Guarded on the `'proposed'` status (a
  /// no-op otherwise), so it can never collide with the `'review'` completion
  /// path of [approve]. Fires the SAME worker bell [approve] uses
  /// (`workerNotifsProvider.addForWorker` keyed by the int `worker`, skipped
  /// without a [_ref] in unit tests). Does NOT advance orders — a proposal has
  /// no order binding.
  void approveProposal(int id) {
    final t = _byId(id);
    if (t == null || t.status != 'proposed') return;
    _patch(id, (x) => x.copyWith(status: 'active'));
    _ref?.read(workerNotifsProvider.notifier).addForWorker(
          t.worker,
          emoji: '✅',
          title: 'ההצעה אושרה — המשימה פעילה',
          body: t.name,
        );
  }

  /// CONTRACTOR reject-proposal — `proposed` → `rejected`. Guarded on the
  /// `'proposed'` status (a no-op otherwise). Mirrors [reject]'s reason side-map
  /// (a real [reason] is merged into the [kTaskRejectNoteSideMapKey] side-map)
  /// and fires the SAME worker bell. Kept separate from [reject] (which guards
  /// `'review'`) so the two lifecycles stay isolated.
  void rejectProposal(int id, {String? reason}) {
    final t = _byId(id);
    if (t == null || t.status != 'proposed') return;
    _patch(id, (x) => x.copyWith(status: 'rejected'));
    final why = reason?.trim();
    if (why != null && why.isNotEmpty) _saveRejectNote(id, why);
    _ref?.read(workerNotifsProvider.notifier).addForWorker(
          t.worker,
          emoji: '🔁',
          title: (why == null || why.isEmpty)
              ? 'ההצעה נדחתה'
              : 'ההצעה נדחתה: $why',
          body: t.name,
        );
  }

  /// CONTRACTOR edit — patch a task's authored fields
  /// (name/detail/days/steps/scheduledStart), leaving the runtime state
  /// (status/photo/note/clock/doneSteps/identity/order) untouched. A null arg
  /// keeps the current value. No-op on an unknown id. Builds a new [TaskItem]
  /// directly because [TaskItem.copyWith] (the worker-runtime patcher)
  /// intentionally does not expose these authored fields.
  ///
  /// New [steps] carry the worker's done marks over by step TEXT (see
  /// [carryDoneSteps]) — the marks are stored by index, so keeping them as-is
  /// after a step was removed or inserted ticked the wrong step, or left
  /// «3/2 שלבים» that the worker could not untick.
  ///
  /// 📅 GANTT (Wave G2a): a non-null [scheduledStart] SETS / re-anchors the
  /// task's planned start; null keeps the current value. To CLEAR a date back to
  /// unscheduled, use [TaskItem.copyWith] (`scheduledStart: null`, sentinel-guarded).
  ///
  /// 🔧 DEFECT (Wave G3a): [location]/[severity] patch a defect's place/severity
  /// (null keeps the current value). [TaskItem.kind] is INTENTIONALLY not
  /// editable — a task's kind is fixed at creation (no flipping task↔defect).
  /// Editing a regular task's location/severity is harmless (they default '').
  void editTask(int id,
      {String? name,
      String? detail,
      int? days,
      List<String>? steps,
      DateTime? scheduledStart,
      String? location,
      String? severity}) {
    _patch(
      id,
      (t) => TaskItem(
        id: t.id,
        name: name ?? t.name,
        detail: detail ?? t.detail,
        worker: t.worker,
        status: t.status,
        days: days ?? t.days,
        steps: steps ?? t.steps,
        photo: t.photo,
        note: t.note,
        startedAt: t.startedAt,
        completedAt: t.completedAt,
        doneSteps: steps == null ? t.doneSteps : carryDoneSteps(t, steps),
        orderId: t.orderId,
        employerId: t.employerId,
        assignedWorkerUid: t.assignedWorkerUid,
        createdBy: t.createdBy,
        scheduledStart: scheduledStart ?? t.scheduledStart,
        // 🔧 kind is seed-immutable at edit time (fixed at creation); only
        // location/severity are patchable.
        kind: t.kind,
        location: location ?? t.location,
        severity: severity ?? t.severity,
      ),
    );
  }

  /// CONTRACTOR (re)assign — point a task at a different worker. The int [worker]
  /// is the demo-fallback addressing (the worker board filters on it);
  /// [assignedWorkerUid] is the server-ready uid, stamped WRITE-WHEN-NON-EMPTY
  /// (empty/null leaves it unchanged). No-op on an unknown id. Both optional so a
  /// caller can move the demo index, stamp the uid, or both.
  void assignTask(int id, {int? worker, String? assignedWorkerUid}) {
    final uid = assignedWorkerUid?.trim();
    // The worker LOSING the task: if it was their current one they are now
    // idle, so their own queue must advance too (checked after the patch).
    final before = _byId(id);
    final vacated = before == null
        ? null
        : state
            .where((x) =>
                x.id != id &&
                x.status == 'pending' &&
                _sameWorker(before, x))
            .firstOrNull;
    _patch(
      id,
      (t) => TaskItem(
        id: t.id,
        name: t.name,
        detail: t.detail,
        worker: worker ?? t.worker,
        status: t.status,
        days: t.days,
        steps: t.steps,
        photo: t.photo,
        note: t.note,
        startedAt: t.startedAt,
        completedAt: t.completedAt,
        doneSteps: t.doneSteps,
        orderId: t.orderId,
        employerId: t.employerId,
        assignedWorkerUid:
            (uid != null && uid.isNotEmpty) ? uid : t.assignedWorkerUid,
        createdBy: t.createdBy,
        // 📅 GANTT (Wave G2a) — a (re)assign must not silently drop the planned
        // start: propagate it unchanged (this rebuild bypasses copyWith).
        scheduledStart: t.scheduledStart,
        // 🔧 DEFECT (Wave G3a) — likewise propagate kind/location/severity
        // unchanged (this rebuild bypasses copyWith): a (re)assigned defect
        // stays a defect.
        kind: t.kind,
        location: t.location,
        severity: t.severity,
      ),
    );
    // A queued task handed to an idle worker starts — see [_promoteIfIdle].
    _promoteIfIdle(id);
    if (vacated != null) _promoteIfIdle(vacated.id);
  }

  /// SERVER-SWAP seam (Wave T1): bind the engine to the live Firestore-backed
  /// tasks repository — mirrors `orders_engine.dart:bindRemote` (bind-once,
  /// store the repo, immediate refresh). Wave T3 fills `tasks_firebase.dart`
  /// with `FirebaseTasksRepository` and starts the real-time listener inside
  /// [_refreshFromRemote]; nothing calls this on the local/demo path, so the
  /// engine stays the byte-identical store until then. Typed `dynamic` so no
  /// Firebase symbol is imported here.
  void bindRemote(dynamic repo) {
    // Wave T3 — mirror `orders_engine.bindRemote`: bind-once per repo, RE-BIND on
    // a uid-driven repo rebuild (detach the old listener first), immediate refresh
    // so the engine re-aligns with the new cache from t0. `repo` is typed `dynamic`
    // (no Firebase symbol imported here); it exposes ChangeNotifier
    // addListener/removeListener + a synchronous `all()` (FirebaseTasksRepository).
    if (identical(_remote, repo)) return; // same repo — no-op
    _remote?.removeListener(_refreshFromRemote);
    _remote = repo;
    // Server mode owns the tasks: drop any full-record runtime copy a bound
    // session left on the device before the guard in [_persist] existed, so a
    // later unbound engine (sign-out / store / courier) can't restore it.
    if (persist) _dropRuntimeCopy();
    repo.addListener(_refreshFromRemote);
    _refreshFromRemote();
  }

  Future<void> _dropRuntimeCopy() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kTasksRuntimeKey);
    } on Object catch (_) {}
  }

  /// Wave T3 — rebuild engine state from the bound remote's SYNC snapshot
  /// (mirrors `orders_engine._refreshFromRemote`). No-op while unbound
  /// ([_remote] null, the local/demo path). The public `state` setter persists
  /// (write-behind) exactly as on the local path.
  void _refreshFromRemote() {
    final r = _remote;
    if (r == null) return;
    state = (r.all() as List<TaskItem>);
  }

  /// Wave T3 — commit ONE task (a create or a patched existing) to the store:
  /// bound → the repo's optimistic `upsert` (cache + background Firestore write +
  /// notifyListeners → [_refreshFromRemote] mirrors it back); unbound → the local
  /// list (replace-by-id, or append for a new id). Unifies [_patch] and the
  /// create/propose appends so BOTH honour the bound repo. Side-effects
  /// (rewards / worker bell / the W3 order-fold) stay in the callers — they fire
  /// regardless of the store, exactly as before.
  void _commit(TaskItem next) {
    final r = _remote;
    if (r != null) {
      r.upsert(next);
      return;
    }
    final idx = state.indexWhere((t) => t.id == next.id);
    state = idx < 0
        ? [...state, next]
        : [for (var i = 0; i < state.length; i++) i == idx ? next : state[i]];
  }

  @override
  void dispose() {
    _remote?.removeListener(_refreshFromRemote);
    super.dispose();
  }
}

final tasksProvider = StateNotifierProvider<TasksNotifier, List<TaskItem>>((ref) {
  final n = TasksNotifier(ref: ref);
  // Wave T3 — bind the engine to the role-scoped Firestore tasks repo when the
  // provider yields one (kTasksServer ON + a real party); RE-BIND on a uid-driven
  // rebuild (mirrors the orders provider's ref.listen). OFF (the default) the
  // repo is null → never bound → the local int-worker store, byte-identical.
  final repo = ref.watch(tasksRepositoryProvider);
  if (repo != null) n.bindRemote(repo);
  ref.listen<FirebaseTasksRepository?>(tasksRepositoryProvider, (_, next) {
    if (next != null) n.bindRemote(next);
  });
  return n;
});

/// Tasks awaiting the manager's approval (`review`), in id order — the manager
/// "📸 ממתין לאישור שלך" bucket, derived LIVE off [tasksProvider].
final tasksPendingReviewProvider = Provider<List<TaskItem>>((ref) {
  final tasks = ref.watch(tasksProvider);
  return tasks.where((t) => t.status == 'review').toList()
    ..sort((a, b) => a.id.compareTo(b.id));
});

/// 🔧 DEFECTS (Wave G3a) — every task whose [TaskItem.kind] is `'defect'` (a
/// ליקוי), derived LIVE off [tasksProvider]. A defect reuses the entire task
/// engine (authoring / proposal / approval / gantt) — this provider is just the
/// kind filter the G3b defects UI reads. Order INHERITS [tasksProvider]'s order
/// (deterministic; not re-sorted by any timestamp).
final defectsProvider = Provider<List<TaskItem>>((ref) =>
    [for (final t in ref.watch(tasksProvider)) if (t.kind == 'defect') t]);

/// ⏱️ Task-clock label (#85ו) — elapsed between [TaskItem.startedAt] and
/// [TaskItem.completedAt] (or NOW while the work is still open), as a natural
/// Hebrew duration. Null when the clock never started — callers hide the row
/// (no invented timing). A render-time snapshot, refreshed on rebuild.
String? taskClockLabel(TaskItem t) {
  final start = t.startedAt;
  if (start == null) return null;
  var d = (t.completedAt ?? DateTime.now()).difference(start);
  if (d.isNegative) d = Duration.zero;
  if (d.inMinutes < 1) return 'פחות מדקה';
  if (d.inMinutes < 60) return '${d.inMinutes} דק׳';
  if (d.inHours < 24) {
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} שע׳' : '${d.inHours} שע׳ $m דק׳';
  }
  final h = d.inHours % 24;
  return h == 0 ? '${d.inDays} ימים' : '${d.inDays} ימים $h שע׳';
}

// ─────────────────────────────────────────────────────────────────────────────
// WORK LOG — `openTaskLog` (proto :8158-8180). The live "היום" bucket is the
// approved (done) tasks; below it the read-only history from [kWorkLog].
// ─────────────────────────────────────────────────────────────────────────────

/// The "היום" work-log day, derived live from approved tasks (proto :8159-8161).
/// Empty → a single placeholder row "אין עדיין משימות שאושרו היום".
WorkLogDay todayWorkLog(List<TaskItem> tasks) {
  final done = tasks.where((t) => t.status == 'done').toList();
  if (done.isEmpty) {
    return const WorkLogDay(date: 'היום', items: [
      WorkLogItem(
        worker: '—',
        task: 'אין עדיין משימות שאושרו היום',
        status: 'none',
      ),
    ]);
  }
  return WorkLogDay(
    date: 'היום',
    items: [
      for (final t in done)
        WorkLogItem(
          worker: kWorkers[t.worker].replaceAll(' (עובד)', ''),
          task: t.name,
          status: 'done',
        ),
    ],
  );
}

/// The full work log — today (live) + [kWorkLog] history (proto :8161).
final workLogProvider = Provider<List<WorkLogDay>>((ref) {
  final tasks = ref.watch(tasksProvider);
  return [todayWorkLog(tasks), ...kWorkLog];
});
