// Editing a saved customer must not erase its ח.פ (businessId).
//
// The CSV import validates and stores `businessId`, but the manager's
// "ערוך פרטי לקוח" editor only has phone / email / notes / tags fields and
// rebuilt the record from scratch — `businessId` defaulted to '' and
// `upsertCustomer` replaced the stored value with it. Any edit (even just a
// note) silently wiped the imported ח.פ, on-device and on the server path.
//
// The editor now goes through [editedSavedCustomer], which carries over every
// field the form does not expose.
import 'package:buildsmart/state/customers_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const imported = SavedCustomer(
    id: 'c1',
    name: 'אבי בנייה',
    phone: '050-1234567',
    email: 'avi@example.com',
    businessId: '514999997',
    notes: 'ישן',
    tags: ['VIP'],
  );

  group('editedSavedCustomer (pure)', () {
    test('an edit keeps the id and the ח.פ, applies the form fields', () {
      final out = editedSavedCustomer(
        existing: imported,
        newId: 'ignored',
        name: 'אבי בנייה',
        phone: '0501234567',
        email: '',
        notes: 'חדש',
        tags: const ['קבלן'],
      );
      expect(out.id, 'c1');
      expect(out.businessId, '514999997');
      expect(out.phone, '0501234567');
      expect(out.email, '', reason: 'a field the form DOES expose can be cleared');
      expect(out.notes, 'חדש');
      expect(out.tags, ['קבלן']);
    });

    test('a brand-new customer takes the new id and has no ח.פ', () {
      final out = editedSavedCustomer(
        existing: null,
        newId: 'n1',
        name: 'לוי',
        phone: '',
        email: '',
        notes: '',
        tags: const [],
      );
      expect(out.id, 'n1');
      expect(out.name, 'לוי');
      expect(out.businessId, '');
    });
  });

  test('through upsertCustomer the stored ח.פ survives the edit', () {
    final edited = editedSavedCustomer(
      existing: imported,
      newId: 'x',
      name: imported.name,
      phone: imported.phone,
      email: imported.email,
      notes: 'הערה חדשה',
      tags: imported.tags,
    );
    final out = upsertCustomer(const [imported], edited);
    expect(out, hasLength(1));
    expect(out.single.businessId, '514999997');
    expect(out.single.notes, 'הערה חדשה');
  });

  test('through the store: the ח.פ survives an edit AND a reload from prefs',
      () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final store = c.read(savedCustomersProvider.notifier);
    await Future<void>.delayed(Duration.zero);
    store.upsert(imported);
    store.upsert(editedSavedCustomer(
      existing: c.read(savedCustomersProvider).single,
      newId: 'x',
      name: imported.name,
      phone: imported.phone,
      email: imported.email,
      notes: 'אחרי עריכה',
      tags: imported.tags,
    ));
    expect(c.read(savedCustomersProvider).single.businessId, '514999997');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final c2 = ProviderContainer();
    addTearDown(c2.dispose);
    c2.read(savedCustomersProvider.notifier);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final reloaded = c2.read(savedCustomersProvider);
    expect(reloaded, hasLength(1));
    expect(reloaded.single.businessId, '514999997');
    expect(reloaded.single.notes, 'אחרי עריכה');
  });
}
