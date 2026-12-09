// ─────────────────────────────────────────────────────────────────────────────
// BuildSmart · GIANT Phase-2 · store-הלקוחות-השמורים (CRM) — StateNotifier+persist.
//
// הפער האסטרטגי (מפת-מאור #3): היום "לקוח" הוא אגרגט-נגזר מהזמנות לפי שם
// (`mgrCustomerList`) — אין ישות-לקוח שמורה. כאן נוחתת ישות שמורה: id·שם·טלפון·
// מייל·הערות·תגיות, עם **dedup-על-קלט** (מפתח = normName(שם)+normalizePhone(טלפון)
// מ-ליבת-ה-CRM המשותפת). מתחבר להזמנות **לפי-שם** (אפס-מיגרציה — אותו מפתח
// שהטאב כבר משתמש בו), לא ב-id חדש.
//
// AUGMENT ולא replace: `managerCustomersProvider` הנגזר לא-נגוע; הטאב הקיים
// מרנדר בדיוק כמו היום כשהפיצ'ר כבוי. משמעת-persist: שיבוט orders_engine
// (guard-first · tolerant-per-entry · write-behind). מפתח `bs.saved-customers.v1`.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async' show Completer;
import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:buildsmart/data/repositories/saved_customers_repository.dart';
import 'package:buildsmart/logic/input_validators.dart' show normalizePhone;
import 'package:buildsmart/logic/text_normalize.dart' show normName;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kSavedCustomersKey = 'bs.saved-customers.v1';

/// A saved CRM customer entity — immutable. Orders join by NAME (normName),
/// so [name] is the link key; [phone] sharpens dedup and drives contact.
class SavedCustomer {
  const SavedCustomer({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.businessId = '',
    this.notes = '',
    this.tags = const [],
  });

  final String id;
  final String name;
  final String phone;
  final String email;
  final String businessId; // ח"פ / עוסק מורשה — optional
  final String notes;
  final List<String> tags;

  /// True when the record carries anything to SHOW beyond its name.
  bool get hasDetails =>
      phone.isNotEmpty ||
      email.isNotEmpty ||
      businessId.isNotEmpty ||
      notes.isNotEmpty ||
      tags.isNotEmpty;

  /// The dedup identity: normalized name + normalized phone. Two inputs that
  /// fold to the same key are the SAME customer (a re-entry updates, never
  /// duplicates).
  String get dedupKey => '${normName(name)}|${normalizePhone(phone)}';

  SavedCustomer copyWith({
    String? name,
    String? phone,
    String? email,
    String? businessId,
    String? notes,
    List<String>? tags,
  }) =>
      SavedCustomer(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        businessId: businessId ?? this.businessId,
        notes: notes ?? this.notes,
        tags: tags ?? this.tags,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (phone.isNotEmpty) 'phone': phone,
        if (email.isNotEmpty) 'email': email,
        if (businessId.isNotEmpty) 'businessId': businessId,
        if (notes.isNotEmpty) 'notes': notes,
        if (tags.isNotEmpty) 'tags': tags,
      };

  static SavedCustomer? tryFromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final name = j['name'];
    if (id is! String || id.isEmpty || name is! String || name.isEmpty) {
      return null; // structural — a customer needs an id and a name
    }
    return SavedCustomer(
      id: id,
      name: name,
      phone: j['phone'] is String ? j['phone'] as String : '',
      email: j['email'] is String ? j['email'] as String : '',
      businessId:
          j['businessId'] is String ? j['businessId'] as String : '',
      notes: j['notes'] is String ? j['notes'] as String : '',
      tags: j['tags'] is List
          ? [for (final t in j['tags'] as List) if (t is String) t]
          : const [],
    );
  }
}

/// PURE dedup-on-input: fold [incoming] into [list]. If an entry shares the
/// dedup key (or the same id), it is REPLACED IN PLACE keeping its id and list
/// position (an edit, not a move); otherwise [incoming] is appended. This is
/// the whole CRM dedup contract — unit-tested without any prefs/widget.
List<SavedCustomer> upsertCustomer(
    List<SavedCustomer> list, SavedCustomer incoming) {
  final key = incoming.dedupKey;
  final idx = list.indexWhere((c) => c.id == incoming.id || c.dedupKey == key);
  if (idx < 0) return [...list, incoming];
  final kept = list[idx];
  // Keep the EXISTING id (a dedup hit on name+phone edits the found record).
  final merged = SavedCustomer(
    id: kept.id,
    name: incoming.name,
    phone: incoming.phone,
    email: incoming.email,
    businessId: incoming.businessId,
    notes: incoming.notes,
    tags: incoming.tags,
  );
  return [...list.sublist(0, idx), merged, ...list.sublist(idx + 1)];
}

/// The saved-customer for a display name (the order→customer join, by
/// normalized name). null when no saved entity matches. PURE.
SavedCustomer? customerForName(List<SavedCustomer> list, String displayName) {
  final key = normName(displayName);
  for (final c in list) {
    if (normName(c.name) == key) return c;
  }
  return null;
}

/// The record the manager's editor saves. The form exposes only
/// phone / email / notes / tags, so every OTHER field of [existing] (today:
/// the ח.פ [SavedCustomer.businessId], set by the CSV import) is carried over
/// instead of being reset — an edit must never erase what it cannot show.
/// [newId] is used only when there is no [existing] record. PURE.
SavedCustomer editedSavedCustomer({
  required SavedCustomer? existing,
  required String newId,
  required String name,
  required String phone,
  required String email,
  required String notes,
  required List<String> tags,
}) =>
    SavedCustomer(
      id: existing?.id ?? newId,
      name: name,
      phone: phone,
      email: email,
      businessId: existing?.businessId ?? '',
      notes: notes,
      tags: tags,
    );

class CustomersStore extends StateNotifier<List<SavedCustomer>> {
  CustomersStore([this._repo]) : super(const []) {
    _load();
  }

  /// The server store for the CRM (`savedCustomers/{uid}`) when USER_DATA_SERVER
  /// is on for a real signed-in user; null (the default) ⇒ the SharedPreferences
  /// path below, byte-identical to before. Injected by [savedCustomersProvider].
  final SavedCustomersRepository? _repo;

  bool _loaded = false;

  /// Completes when the initial [_load] has finished: `true` when the stored
  /// CRM was read (or there was nothing to read), `false` when the read FAILED.
  /// After a failed read the in-memory list is NOT the stored one, so the UI
  /// must not offer an edit that would persist it over the real data.
  final Completer<bool> _ready = Completer<bool>();

  /// See [_ready]. Never throws.
  Future<bool> whenLoaded() => _ready.future;

  @override
  set state(List<SavedCustomer> v) {
    _loaded = true;
    super.state = v;
    _persist();
  }

  Future<void> _load() async {
    final ok = await _loadInner();
    if (!_ready.isCompleted) _ready.complete(ok);
  }

  /// Returns false only when the stored CRM could not be READ.
  Future<bool> _loadInner() async {
    final repo = _repo;
    if (repo != null) {
      // Server path (USER_DATA_SERVER): the CRM lives at `savedCustomers/{uid}`.
      try {
        final list = await repo.loadOrNull(repo.currentUid);
        if (_loaded) return true; // a write raced us — never clobber it
        if (list == null) return false; // read failed — NOT "no customers"
        super.state = list; // bypass setter so load never re-persists
      } on Object catch (e) {
        debugPrint('CustomersStore: server load failed (ignored): $e');
        return false;
      }
      return true;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_loaded) return true; // a write raced us — never clobber it
      final raw = prefs.getString(kSavedCustomersKey);
      if (raw == null || raw.isEmpty) return true;
      final Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException {
        return true; // corrupt payload — start empty (as before), stay editable
      }
      if (decoded is! List) return true;
      final out = <SavedCustomer>[];
      for (final e in decoded) {
        final c = SavedCustomer.tryFromJson(e);
        if (c != null) out.add(c); // per-entry tolerant — a bad row is skipped
      }
      if (_loaded) return true;
      super.state = out;
      return true;
    } on Object catch (e) {
      debugPrint('CustomersStore: load failed (ignored): $e');
      return false;
    }
  }

  /// Returns whether the write reached the store (server doc / prefs).
  Future<bool> _persist() async {
    final repo = _repo;
    if (repo != null) {
      // Server path: mirror the whole CRM to `savedCustomers/{uid}`.
      try {
        await repo.save(repo.currentUid, state);
        return true;
      } on Object catch (e) {
        debugPrint('CustomersStore: server persist failed (ignored): $e');
        return false;
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
          kSavedCustomersKey, jsonEncode([for (final c in state) c.toJson()]));
    } on Object catch (e) {
      debugPrint('CustomersStore: persist failed (quota?): $e');
      return false;
    }
  }

  /// Add or edit — dedups on name+phone (see [upsertCustomer]).
  void upsert(SavedCustomer c) => state = upsertCustomer(state, c);

  /// [upsert] for a caller that must tell the user whether the edit was really
  /// SAVED: same dedup, but the returned future reports the persist result
  /// (false = quota / offline server write failed; the edit is then only in
  /// memory, and a retry writes it again).
  ///
  /// Refuses (false, nothing changed) when the initial read failed — the list
  /// in memory is then not the stored CRM. On a failed write the in-memory
  /// edit is rolled back, so the UI never shows an unsaved edit as saved.
  Future<bool> upsertAndPersist(SavedCustomer c) async {
    if (!await whenLoaded()) return false;
    final before = state;
    _loaded = true;
    super.state = upsertCustomer(state, c);
    final ok = await _persist();
    if (!ok && mounted) super.state = before;
    return ok;
  }

  /// Bulk import — fold every [incoming] row through the SAME dedup as
  /// [upsert], then assign ONCE so prefs is written a single time (a per-row
  /// upsert would persist N times and interleave). Empty input is a no-op.
  void importAll(List<SavedCustomer> incoming) {
    if (incoming.isEmpty) return;
    var next = state;
    for (final c in incoming) {
      next = upsertCustomer(next, c);
    }
    state = next;
  }

  /// Forget a saved customer by id.
  void remove(String id) => state = [for (final c in state) if (c.id != id) c];
}

final savedCustomersProvider =
    StateNotifierProvider<CustomersStore, List<SavedCustomer>>(
        (ref) => CustomersStore(ref.watch(savedCustomersRepositoryProvider)));

/// Whether the CRM finished its initial read — loading / `true` (read) /
/// `false` (the read failed). The detail sheet gates its add/edit button on it
/// so an edit can never be built on a list that is not the stored one.
final savedCustomersReadyProvider = FutureProvider<bool>(
    (ref) => ref.watch(savedCustomersProvider.notifier).whenLoaded());

/// The saved entity matching a display name (the by-name order join), or null.
final savedCustomerForProvider = Provider.family<SavedCustomer?, String>(
    (ref, name) => customerForName(ref.watch(savedCustomersProvider), name));
