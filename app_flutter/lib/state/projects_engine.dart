// PROJECTS ENGINE (T3.F · proto §2 [L6447-7620]) — the live "active project"
// + the per-project cart snapshot. This is the Flutter/Riverpod lift of the
// prototype's `PROJECTS`/`activeProjectId` globals and `switchProject` /
// `saveSiteEdit` / `saveProject` mutators (index.html:6447-7620) from mutable
// JS globals into a single live StateNotifier both the projects list and the
// app-bar site label read & write — exactly the orders-engine pattern.
//
// The verbatim seed (3 sites + active = PRJ-1) comes from `data/projects.dart`
// (`kProjects` / `kActiveProjectId`) — NOT re-declared here (R6/R8 reuse).
//
// CART-PER-PROJECT (proto `switchProject` :7584-7607 + `switchProjectSilent`
// :7491-7500): switching projects stashes the OUTGOING project's cart and loads
// the INCOMING one. The live shopping cart is the shared `smartCartProvider`;
// to stay anti-collision this engine keeps the per-project snapshots and exposes
// the swap as a callback the shell wires to `smartCartProvider` (see WIRE notes
// in the build report). The snapshots themselves are LIVE here and survive a
// switch, so "cart-per-project" is provable without touching the shared cart.

import 'dart:convert';

import 'package:buildsmart/data/projects.dart';
import 'package:buildsmart/data/repositories/site_local.dart';
import 'package:buildsmart/state/prefs_persisted.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A live project row — mirrors the prototype `PROJECTS[i]`
/// `{id, name, addr, manager, cart, treeProgress}`. Starts from the verbatim
/// [Project] seed; `name`/`addr`/`manager` become editable (T3.F inline edit),
/// and `cart` holds this project's stashed cart snapshot (cart-per-project).
class LiveProject {
  const LiveProject({
    required this.id,
    required this.name,
    required this.addr,
    required this.manager,
    this.cart = const [],
    this.treeCount = 0,
  });

  final String id;
  final String name;
  final String addr;
  final String manager;

  /// This project's stashed cart snapshot (loaded into / saved from the live
  /// shared cart on switch). `(p.cart||[]).length` in the prototype.
  final List<SmartCartLine> cart;

  /// `Object.keys(p.treeProgress).length` in the prototype — the count of
  /// product-trees worked on this site. Demo-seeded 0 until trees attach.
  final int treeCount;

  /// Seed an in-memory project from the verbatim [Project] const.
  factory LiveProject.fromSeed(Project p) => LiveProject(
        id: p.id,
        name: p.name,
        addr: p.addr,
        manager: p.manager,
      );

  LiveProject copyWith({
    String? name,
    String? addr,
    String? manager,
    List<SmartCartLine>? cart,
    int? treeCount,
  }) =>
      LiveProject(
        id: id,
        name: name ?? this.name,
        addr: addr ?? this.addr,
        manager: manager ?? this.manager,
        cart: cart ?? this.cart,
        treeCount: treeCount ?? this.treeCount,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'addr': addr,
        'manager': manager,
        'cart': [for (final l in cart) l.toJson()],
        'treeCount': treeCount,
      };

  factory LiveProject.fromJson(Map<String, dynamic> j) => LiveProject(
        id: j['id'] as String,
        name: j['name'] as String,
        addr: j['addr'] as String? ?? '',
        manager: j['manager'] as String? ?? '',
        cart: [
          for (final c in (j['cart'] as List? ?? const []))
            SmartCartLine.fromJson(c as Map<String, dynamic>),
        ],
        treeCount: (j['treeCount'] as num?)?.toInt() ?? 0,
      );
}

/// The whole projects state — the live list + which one is active. Mirrors the
/// prototype's `PROJECTS` + `activeProjectId` + `projSeq` globals as one value.
class ProjectsState {
  const ProjectsState({
    required this.projects,
    required this.activeId,
    required this.seq,
  });

  final List<LiveProject> projects;
  final String activeId;

  /// Next project sequence number — `projSeq` (starts at 4; PRJ-1..3 seeded).
  final int seq;

  LiveProject get active => projects.isEmpty
      // Empty board (the server's honest-empty contract) — return a const
      // sentinel so consumers that read `.name` (app-bar label, cart default,
      // smart-project title) get '' instead of crashing on `projects.first`.
      ? const LiveProject(id: '', name: '', addr: '', manager: '')
      : projects.firstWhere((p) => p.id == activeId, orElse: () => projects.first);

  ProjectsState copyWith({
    List<LiveProject>? projects,
    String? activeId,
    int? seq,
  }) =>
      ProjectsState(
        projects: projects ?? this.projects,
        activeId: activeId ?? this.activeId,
        seq: seq ?? this.seq,
      );
}

const String kProjectsKey = 'bs.projects.v1';

class ProjectsNotifier extends StateNotifier<ProjectsState>
    with PersistOnWrite<ProjectsState> {
  /// [seed] is the genesis project list the engine starts from (and
  /// `resetToSeed` restores); [activeId] is the project active at seed time.
  /// Both default to the verbatim consts ([kProjects] / [kActiveProjectId]) so
  /// direct construction stays byte-identical; the `projectsProvider` injects
  /// them THROUGH the site repository (T6.3) — same 3 sites + PRJ-1 active, just
  /// sourced via the seam (the orders-engine idiom).
  ProjectsNotifier({
    this.persist = true,
    List<Project>? seed,
    String? activeId,
  })  : _seed = seed ?? kProjects,
        _seedActiveId = activeId ?? kActiveProjectId,
        super(ProjectsState(
          projects: [
            for (final p in (seed ?? kProjects)) LiveProject.fromSeed(p),
          ],
          activeId: activeId ?? kActiveProjectId,
          seq: 4, // proto `projSeq=4`
        )) {
    if (persist) _load();
  }

  final bool persist;

  /// The seed list + active id this engine resets to — the same values it was
  /// constructed with. Held so `resetToSeed` is source-consistent with
  /// construction whether the seed came from the const or the repository.
  final List<Project> _seed;
  final String _seedActiveId;

  // The `_loaded` load-clobber latch + the auto-persist `set state` invariant
  // come from PersistOnWrite; this engine keeps its own persistState + _load.

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kProjectsKey);
      if (raw == null || raw.isEmpty) {
        markLoaded();
        return;
      }
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final list = [
        for (final p in (m['projects'] as List? ?? const []))
          LiveProject.fromJson(p as Map<String, dynamic>),
      ];
      if (list.isNotEmpty) {
        seedIfUnloaded(ProjectsState(
          projects: list,
          activeId: m['activeId'] as String? ?? list.first.id,
          seq: (m['seq'] as num?)?.toInt() ?? list.length + 1,
        ));
      } else {
        markLoaded();
      }
    } on Object catch (_) {
      markLoaded(); // corrupt payload — keep the seed
    }
  }

  @override
  Future<void> persistState() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        kProjectsKey,
        jsonEncode({
          'projects': [for (final p in state.projects) p.toJson()],
          'activeId': state.activeId,
          'seq': state.seq,
        }),
      );
    } on Object catch (_) {}
  }

  /// switchProject (proto :7584) — make [id] active. Before switching, the
  /// OUTGOING project keeps [outgoingCart] (the current live cart); the INCOMING
  /// project's stashed cart is returned so the caller can load it into the live
  /// shared cart. A no-op (returns null) if [id] is already active or unknown.
  List<SmartCartLine>? switchProject(
    String id, {
    List<SmartCartLine> outgoingCart = const [],
  }) {
    if (id == state.activeId) return null;
    if (!state.projects.any((p) => p.id == id)) return null;
    // No project owns the live cart (the server board starts with no active
    // id, or the active id points at nothing): there is nowhere to stash
    // [outgoingCart], and returning the incoming project's empty snapshot made
    // the caller WIPE the live cart. The incoming project adopts it instead.
    if (!_hasActiveProject) {
      state = state.copyWith(
        projects: [
          for (final p in state.projects)
            if (p.id == id) p.copyWith(cart: outgoingCart) else p,
        ],
        activeId: id,
      );
      return outgoingCart;
    }
    final updated = [
      for (final p in state.projects)
        if (p.id == state.activeId) p.copyWith(cart: outgoingCart) else p,
    ];
    state = state.copyWith(projects: updated, activeId: id);
    return state.active.cart;
  }

  /// saveSiteEdit (proto :7569) — inline edit of name/addr/manager. Name is
  /// required (the prototype toasts "יש להזין שם אתר" on empty); callers should
  /// validate before calling. A no-op on an unknown id or an empty name.
  void editProject(
    String id, {
    required String name,
    required String addr,
    required String manager,
  }) {
    final n = name.trim();
    if (n.isEmpty) return;
    state = state.copyWith(projects: [
      for (final p in state.projects)
        if (p.id == id)
          p.copyWith(name: n, addr: addr.trim(), manager: manager.trim())
        else
          p,
    ]);
  }

  /// True when [ProjectsState.activeId] names a project that is on the board.
  bool get _hasActiveProject =>
      state.projects.any((p) => p.id == state.activeId);

  /// saveProject (proto :7613) — add a new site. `PRJ-<seq>` id; addr/manager
  /// default to "—" exactly like the prototype. Returns the new id (or null on
  /// an empty name).
  String? addProject({
    required String name,
    String addr = '',
    String manager = '',
  }) {
    final n = name.trim();
    if (n.isEmpty) return null;
    final id = 'PRJ-${state.seq}';
    // The first project on a board with no active project becomes the active
    // one — the cart the user is already building belongs to it (otherwise no
    // card is «פעיל עכשיו» and the first switch has no project to stash onto).
    final adopt = !_hasActiveProject;
    state = state.copyWith(
      activeId: adopt ? id : null,
      projects: [
        ...state.projects,
        LiveProject(
          id: id,
          name: n,
          addr: addr.trim().isEmpty ? '—' : addr.trim(),
          manager: manager.trim().isEmpty ? '—' : manager.trim(),
        ),
      ],
      seq: state.seq + 1,
    );
    return id;
  }

  /// Stash [cart] onto the currently-active project WITHOUT switching — keeps a
  /// project's cart snapshot current as the live cart changes (so a later switch
  /// restores the right snapshot). The "save the current cart back to the
  /// outgoing project" half of the prototype switch, callable independently.
  void stashActiveCart(List<SmartCartLine> cart) {
    state = state.copyWith(projects: [
      for (final p in state.projects)
        if (p.id == state.activeId) p.copyWith(cart: cart) else p,
    ]);
  }

  void resetToSeed() => state = ProjectsState(
        projects: [for (final p in _seed) LiveProject.fromSeed(p)],
        activeId: _seedActiveId,
        seq: 4,
      );
}

/// The shared projects provider — the single live list the projects screen, the
/// app-bar site label and the smart-project title all read. The seed (the 3
/// sites + PRJ-1 active) is obtained THROUGH the site repository (T6.3) instead
/// of referencing the const directly, so every current name/id is preserved
/// until the list is edited. The repository's `seed()`/`seedActiveId()` are
/// const-backed and never read this provider, so the wiring is acyclic; a future
/// field-ops impl supplies the seed via the same seam (the orders-engine idiom).
final projectsProvider =
    StateNotifierProvider<ProjectsNotifier, ProjectsState>(
  (ref) {
    final repo = ref.read(siteRepositoryProvider);
    // Source the seed through the repository's LIVE contract (not the
    // local-only `seed()`), so a SERVER impl's honest-empty board flows through
    // instead of the engine falling back to the const demo seed. The local
    // impl returns `kProjects`/`kActiveProjectId` → byte-identical to before.
    // Persistence follows the impl: the local demo is prefs-backed (persist on);
    // a server impl is backend-driven and must NOT replay stale local demo
    // projects from prefs, so persist is off on the connected path.
    final isLocal = repo is LocalSiteRepository;
    return ProjectsNotifier(
      seed: repo.projects(),
      activeId: repo.activeProjectId(),
      persist: isLocal,
    );
  },
);

/// The active project, derived live off [projectsProvider] — the app-bar site
/// label (`activeProject()` in the prototype).
final activeProjectProvider = Provider<LiveProject>(
  (ref) => ref.watch(projectsProvider).active,
);
