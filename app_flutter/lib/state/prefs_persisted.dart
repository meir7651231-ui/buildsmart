import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Opt-in persistence for an enum-valued [StateNotifier], persisted by name in
/// SharedPreferences. It factors out the load / persist / set boilerplate that
/// was copy-pasted across the enum-mode notifiers (`card_detail_mode`,
/// `project_mode`, `profession_mode`) — see `knowledge/logic/DUPLICATION.md`.
///
/// Behaviour is byte-identical to the hand-written versions it replaces:
///   • [readPersistedEnum] = `getString(key)` → the value whose `.name` matches
///     (null when absent or unknown), so the caller keeps its current default.
///   • [persistEnum]       = `setString(key, state.name)`.
///   • [setPersisted]      = no-op when unchanged, else `state = v` then persist.
///
/// A notifier with a bespoke load (e.g. `profession_mode`, which derives an
/// initial value from onboarding) keeps its own `_load` and adopts only
/// [persistEnum] / [setPersisted]. Never force a genuine variant through the
/// mixin — that is the safety rule.
mixin EnumPrefsPersisted<T extends Enum> on StateNotifier<T> {
  /// The SharedPreferences key (was the module's `static const _key`).
  String get persistKey;

  /// The enum's `values` — used to resolve a stored name back to a constant.
  List<T> get persistValues;

  /// The stored constant (matched by `.name`), or null if absent/unknown.
  Future<T?> readPersistedEnum() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(persistKey);
    if (s == null) return null;
    for (final v in persistValues) {
      if (v.name == s) return v;
    }
    return null;
  }

  /// Persist the current [state] by its `.name`.
  Future<void> persistEnum() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(persistKey, state.name);
  }

  /// Idempotent set: a no-op when [mode] equals the current [state] (no churn,
  /// no write), otherwise updates the state and persists — identical to the
  /// hand-written `set` each notifier carried.
  void setPersisted(T mode) {
    if (state == mode) return;
    state = mode;
    persistEnum();
  }
}

/// Opt-in persistence for a `Set<String>`-valued [StateNotifier], stored as a
/// string list in SharedPreferences. Factors out the byte-identical
/// getStringList→toSet load and setStringList(toList) persist shared by the
/// UI-state set notifiers (`comparison_set`, `stage_progress`,
/// `hidden_catalog_sections`, `onboarding_progress`) — see
/// `knowledge/logic/DUPLICATION.md`. Behaviour is identical to the hand-written
/// versions: a missing list keeps the current default.
mixin StringSetPrefsPersisted on StateNotifier<Set<String>> {
  /// The SharedPreferences key (was the module's `_key`).
  String get persistKey;

  /// Latch: a mutation landed before the async [loadFromPrefs] resolved.
  bool _touchedBeforeLoad = false;
  Future<void>? _loading;

  @override
  set state(Set<String> value) {
    _touchedBeforeLoad = true;
    super.state = value;
  }

  /// Load the stored list into the set; a missing value keeps the default.
  ///
  /// LOAD-RACE SAFE (nightly 2026-12-05). Before: a tap that landed before
  /// SharedPreferences resolved was (a) persisted FIRST — overwriting the
  /// stored set on disk with just the tap — and then (b) the load read that
  /// already-clobbered value. Now [persistToPrefs] waits for the load, and the
  /// load UNIONS the stored set with whatever was mutated meanwhile.
  Future<void> loadFromPrefs() => _loading ??= _load();

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(persistKey);
    if (list == null) return;
    if (!_touchedBeforeLoad) {
      super.state = list.toSet();
      return;
    }
    super.state = {...list, ...state};
    await prefs.setStringList(persistKey, state.toList());
  }

  /// Persist the set as a string list (after any pending load has merged).
  Future<void> persistToPrefs() async {
    final loading = _loading;
    if (loading != null) await loading;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(persistKey, state.toList());
  }
}

/// Opt-in persistence for a `Map<String, String>`-valued [StateNotifier], stored
/// as a JSON object. Factors out the byte-identical tolerant load + jsonEncode
/// persist shared by `ab_experiments` and `card_selection` — see
/// `knowledge/logic/DUPLICATION.md`.
mixin StringMapPrefsPersisted on StateNotifier<Map<String, String>> {
  String get persistKey;

  bool _touchedBeforeLoad = false;
  Future<void>? _loading;

  @override
  set state(Map<String, String> value) {
    _touchedBeforeLoad = true;
    super.state = value;
  }

  /// How a stored map combines with entries written before the load resolved.
  /// Default: the newer (pending) entry wins per key. A notifier whose stored
  /// value must stay sticky (e.g. an A/B bucket) overrides this.
  Map<String, String> mergeLoaded(
    Map<String, String> stored,
    Map<String, String> pending,
  ) => {...stored, ...pending};

  /// LOAD-RACE SAFE — see [StringSetPrefsPersisted.loadFromPrefs].
  Future<void> loadFromPrefs() => _loading ??= _load();

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(persistKey);
    if (raw == null) return;
    final Map<String, String> stored;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      stored = m.map((k, v) => MapEntry(k, v as String));
    } on Object catch (_) {
      return; // corrupt/legacy payload — keep current state
    }
    if (!_touchedBeforeLoad) {
      super.state = stored;
      return;
    }
    super.state = mergeLoaded(stored, state);
    await prefs.setString(persistKey, jsonEncode(state));
  }

  Future<void> persistToPrefs() async {
    final loading = _loading;
    if (loading != null) await loading;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(persistKey, jsonEncode(state));
  }
}

/// Opt-in persistence for a `List<E>`-valued [StateNotifier] of json-encodable
/// records, stored as a JSON array. Factors out the tolerant list load +
/// `jsonEncode(state.map(toJson))` persist shared by `card_versions` and
/// `draft_quote` — see `knowledge/logic/DUPLICATION.md`. The per-element codec
/// is injected (each module keeps its own `fromJson`/`toJson`).
mixin JsonListPrefsPersisted<E> on StateNotifier<List<E>> {
  String get persistKey;
  E decodeElement(Map<String, dynamic> json);
  Map<String, dynamic> encodeElement(E element);

  bool _touchedBeforeLoad = false;
  Future<void>? _loading;

  @override
  set state(List<E> value) {
    _touchedBeforeLoad = true;
    super.state = value;
  }

  /// LOAD-RACE SAFE — see [StringSetPrefsPersisted.loadFromPrefs]. Records
  /// written before the load resolved are APPENDED after the stored ones
  /// (oldest-first order is kept).
  Future<void> loadFromPrefs() => _loading ??= _load();

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(persistKey);
    if (raw == null) return;
    final List<E> stored;
    try {
      stored =
          (jsonDecode(raw) as List)
              .map((e) => decodeElement(e as Map<String, dynamic>))
              .toList();
    } on Object catch (_) {
      return; // corrupt/legacy payload — keep current state
    }
    if (!_touchedBeforeLoad) {
      super.state = stored;
      return;
    }
    super.state = [...stored, ...state];
    await prefs.setString(
      persistKey,
      jsonEncode(state.map(encodeElement).toList()),
    );
  }

  Future<void> persistToPrefs() async {
    final loading = _loading;
    if (loading != null) await loading;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      persistKey,
      jsonEncode(state.map(encodeElement).toList()),
    );
  }
}

/// Opt-in for a persisting [StateNotifier] whose `set state` override
/// auto-persists AND must guard against an async `_load` clobbering a mutation
/// that arrived before SharedPreferences resolved (the `bool _loaded` latch —
/// see `test/state_loaded_guard_test.dart` and hard-case #6 in DUPLICATION.md).
///
/// The setter (`_loaded=true; super.state; persistState()`) and the latch live
/// here once; each engine keeps its own [persistState] and calls [seedIfUnloaded]
/// / [markLoaded] from its bespoke `_load`. Behaviour is identical to the
/// hand-written invariant it replaces.
mixin PersistOnWrite<T> on StateNotifier<T> {
  bool _loaded = false;

  /// The engine's own persist (was its `_persist`).
  Future<void> persistState();

  @override
  set state(T value) {
    _loaded = true; // a mutation happened — block any pending _load
    super.state = value;
    persistState();
  }

  /// Apply a persisted [value] only if no mutation has arrived yet, then latch.
  /// (Bypasses the setter so loading does not re-persist.) Identical to the
  /// hand-written `if (!_loaded) { super.state = value; } _loaded = true;`.
  void seedIfUnloaded(T value) {
    if (!_loaded) super.state = value;
    _loaded = true;
  }

  /// Apply a load that landed AFTER a mutation: [merged] is the stored value
  /// with the in-memory edits already folded on top (the caller builds it).
  /// Bypasses the setter (no re-persist from here) and latches.
  void seedMerged(T merged) {
    super.state = merged;
    _loaded = true;
  }

  /// True once a mutation or a load has landed.
  bool get isLoadedOrTouched => _loaded;

  /// Latch as loaded without seeding (the empty / corrupt `_load` paths).
  void markLoaded() => _loaded = true;
}
