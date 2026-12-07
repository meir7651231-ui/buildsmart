// Nightly 2026-11-29 — the first save of a session must not wipe what's stored.
//
// Dart runs an async body synchronously up to its first await, so on a cold
// provider the constructor's `_load()` is already parked on SharedPreferences
// when the first mutation lands. The mutation used to flip the `_loaded` latch,
// the load then dropped the stored list, and `_persist` wrote "just the new
// item" over everything saved: all install-studio projects / saved cart lists
// gone on the first 💾 of a cold start. RED without the `await _ready` guard.
import 'dart:convert';

import 'package:buildsmart/state/cart_lists_state.dart';
import 'package:buildsmart/state/saved_projects.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> _project(String id) => {
      'id': id,
      'name': 'פרויקט $id',
      'anchorSkus': ['A'],
      'branchSkus': <String>[],
      'tempC': 20,
      'accessories': <String>[],
      'savedAt': DateTime(2026, 1, 1).toIso8601String(),
    };

Map<String, Object> _list(String id) => {
      'id': id,
      'name': 'רשימה $id',
      'items': <Object>[],
      'createdAt': DateTime(2026, 1, 1).toIso8601String(),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saved projects: first save on a cold notifier keeps the stored ones',
      () async {
    SharedPreferences.setMockInitialValues({
      'bs.saved_projects.v1': jsonEncode([_project('p1'), _project('p2')]),
    });
    final n = SavedProjectsNotifier(); // cold — save is the FIRST access
    await n.save(
        name: 'חדש', anchorSkus: const ['B'], tempC: 60, accessories: const {});

    expect(n.state.map((p) => p.name),
        containsAll(['חדש', 'פרויקט p1', 'פרויקט p2']));
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString('bs.saved_projects.v1')!) as List;
    expect(stored, hasLength(3), reason: 'persisted list must keep p1 + p2');
  });

  test('saved projects: first rename on a cold notifier keeps the others',
      () async {
    SharedPreferences.setMockInitialValues({
      'bs.saved_projects.v1': jsonEncode([_project('p1'), _project('p2')]),
    });
    final n = SavedProjectsNotifier();
    await n.rename('p1', 'שם חדש');
    expect(n.state.map((p) => p.name), containsAll(['שם חדש', 'פרויקט p2']));
  });

  test('cart lists: first saveCart on a cold notifier keeps the stored lists',
      () async {
    SharedPreferences.setMockInitialValues({
      'bs.cart-lists.v1': jsonEncode([_list('l1'), _list('l2'), _list('l3')]),
    });
    final n = CartListsNotifier(); // cold — saveCart is the FIRST access
    await n.saveCart('חדשה', const []);

    expect(n.state, hasLength(4));
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString('bs.cart-lists.v1')!) as List;
    expect(stored, hasLength(4), reason: 'persisted lists must keep l1..l3');
  });

  test('cart lists: first deleteList on a cold notifier removes only that one',
      () async {
    SharedPreferences.setMockInitialValues({
      'bs.cart-lists.v1': jsonEncode([_list('l1'), _list('l2')]),
    });
    final n = CartListsNotifier();
    await n.deleteList('l1');
    expect(n.state.map((l) => l.id), ['l2']);
  });
}
