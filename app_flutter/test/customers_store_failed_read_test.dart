// Regression guard — a FAILED server read of the saved-customers CRM must never
// be treated as "the CRM is empty".
//
// Before: SavedCustomersRepository.load swallowed the error and returned `[]`,
// CustomersStore settled on it, and the next add / CSV import whole-list-wrote
// `{customers: [that one customer]}` to `savedCustomers/{uid}` — replacing the
// array, i.e. deleting every customer the user had saved on the server.
import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/saved_customers_repository.dart';
import 'package:buildsmart/state/customers_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server doc holding [stored]; reads throw while [failReads] is true.
class _FlakySource implements RemoteCollectionSource {
  _FlakySource(List<SavedCustomer> stored) {
    docs['u1'] = {
      'customers': [for (final c in stored) c.toJson()],
    };
  }

  final Map<String, Map<String, dynamic>> docs = {};
  bool failReads = true;
  int writes = 0;

  @override
  Stream<List<RemoteDoc>> snapshots() => failReads
      ? Stream<List<RemoteDoc>>.error(StateError('unavailable'))
      : Stream<List<RemoteDoc>>.value(
          [for (final e in docs.entries) RemoteDoc(e.key, e.value)],
        );

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    writes++;
    docs[id] = {...?docs[id], ...data}; // merge:true REPLACES the array
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);

  @override
  bool get isScoped => true;

  List<String> get serverNames => [
        for (final e in docs['u1']!['customers'] as List)
          (e as Map)['name'] as String,
      ];
}

Future<void> _pump() => Future<void>.delayed(Duration.zero);

void main() {
  const saved = [
    SavedCustomer(id: 'c-1', name: 'דוד לוי', phone: '050-1234567'),
    SavedCustomer(id: 'c-2', name: 'שרה כהן'),
    SavedCustomer(id: 'c-3', name: 'יוסי מזרחי'),
  ];
  const added = SavedCustomer(id: 'c-9', name: 'לקוח חדש');

  test('repository: a failed read THROWS instead of answering "empty"',
      () async {
    final repo = SavedCustomersRepository(_FlakySource(saved), currentUid: 'u1');
    await expectLater(repo.load('u1'), throwsStateError);
  });

  test('add after a failed read does NOT overwrite the server CRM', () async {
    final src = _FlakySource(saved);
    final store = CustomersStore(SavedCustomersRepository(src, currentUid: 'u1'));
    addTearDown(store.dispose);
    await _pump();

    store.upsert(added);
    await _pump();

    expect(src.writes, 0, reason: 'nothing may be written on an unknown read');
    expect(src.serverNames, ['דוד לוי', 'שרה כהן', 'יוסי מזרחי']);
    expect(store.state.map((c) => c.name), ['לקוח חדש'],
        reason: 'the edit stays visible while it waits');
  });

  test('CSV import after a failed read does NOT overwrite the server CRM',
      () async {
    final src = _FlakySource(saved);
    final store = CustomersStore(SavedCustomersRepository(src, currentUid: 'u1'));
    addTearDown(store.dispose);
    await _pump();

    store.importAll(const [added]);
    await _pump();

    expect(src.writes, 0);
    expect(src.serverNames, hasLength(3));
  });

  test('once the read succeeds, the waiting edits are merged onto the CRM',
      () async {
    final src = _FlakySource(saved);
    final store = CustomersStore(SavedCustomersRepository(src, currentUid: 'u1'));
    addTearDown(store.dispose);
    await _pump();

    store.upsert(added); // read still failing — queued
    await _pump();
    src.failReads = false;
    store.remove('c-2'); // the next edit retries the read
    await _pump();
    await _pump();

    expect(store.state.map((c) => c.name),
        ['דוד לוי', 'יוסי מזרחי', 'לקוח חדש']);
    expect(src.serverNames, ['דוד לוי', 'יוסי מזרחי', 'לקוח חדש']);
    expect(src.writes, 1, reason: 'one merged write, not one per edit');
  });

  test('a successful read of a user with no doc still starts empty and saves',
      () async {
    final src = _FlakySource(saved)
      ..docs.clear()
      ..failReads = false;
    final store = CustomersStore(SavedCustomersRepository(src, currentUid: 'u1'));
    addTearDown(store.dispose);
    await _pump();

    store.upsert(added);
    await _pump();

    expect(src.serverNames, ['לקוח חדש']);
  });
}
