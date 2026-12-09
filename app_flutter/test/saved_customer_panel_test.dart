// The manager's saved-customer block + its editor sheet (gated
// `manager.customers`) — the behaviour the screen review asked for:
//   • the ח.פ is SHOWN, and survives an edit made through the real editor;
//   • text is readable in dark mode (was light-theme ink on a dark surface);
//   • the editor validates phone / email like the CSV import, refuses an empty
//     new record, and reports a failed save instead of closing silently;
//   • the editor scrolls instead of overflowing on a short phone at text ×1.3;
//   • while the CRM is loading / after a failed read the edit button is off, so
//     an edit can never be saved over data that was not read.
import 'dart:async';
import 'dart:math' as math;

import 'package:buildsmart/config/org_config.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/saved_customers_repository.dart';
import 'package:buildsmart/screens/manager_dashboard_screen.dart';
import 'package:buildsmart/state/customers_store.dart';
import 'package:buildsmart/state/manager_dashboard_state.dart';
import 'package:buildsmart/state/org_config_store.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _name = 'יוסי כהן'; // the first seed contractor on the customers tab
const _cfg = OrgConfig(features: {'manager.customers': true});

/// A `savedCustomers` seam whose read and write can each be made to fail.
class _FakeSource implements RemoteCollectionSource {
  _FakeSource({this.failRead = false, this.hold});
  final bool failRead;
  bool failWrite = false;
  final Completer<void>? hold; // when set, the read waits on it
  final Map<String, Map<String, dynamic>> docs = {};
  int writes = 0;

  @override
  Stream<List<RemoteDoc>> snapshots() async* {
    if (hold != null) await hold!.future;
    if (failRead) throw StateError('read failed (simulated)');
    yield [for (final e in docs.entries) RemoteDoc(e.key, e.value)];
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    if (failWrite) throw StateError('write failed (simulated)');
    writes++;
    docs[id] = {...?docs[id], ...data};
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);

  @override
  bool get isScoped => true;
}

Future<ProviderContainer> _pump(
  WidgetTester t, {
  ThemeData? theme,
  Size size = const Size(440, 1600),
  double textScale = 1,
  RemoteCollectionSource? source,
}) async {
  SharedPreferences.setMockInitialValues({
    'bs.board-auth.v1':
        '{"role":"manager","username":"admin","displayName":"מנהל המערכת","demo":false}',
  });
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(ProviderScope(
    overrides: [
      orgConfigProvider.overrideWith((ref) => _cfg),
      if (source != null)
        savedCustomersProvider.overrideWith((ref) => CustomersStore(
            SavedCustomersRepository(source, currentUid: 'u1'))),
    ],
    child: MaterialApp(
      locale: const Locale('he'),
      theme: theme,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const ManagerDashboardScreen(),
    ),
  ));
  await _settle(t, 6);
  return ProviderScope.containerOf(
      t.element(find.byType(ManagerDashboardScreen)));
}

Future<void> _settle(WidgetTester t, [int n = 5]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _openCustomer(WidgetTester t, ProviderContainer c) async {
  c.read(managerTabProvider.notifier).state = 2; // 👥 לקוחות
  await _settle(t, 4);
  await t.tap(find.text(_name).first);
  await _settle(t);
}

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Color _colorOf(WidgetTester t, String text) =>
    t.widget<Text>(find.text(text)).style!.color!;

const _imported = SavedCustomer(
  id: 'imp:1',
  name: _name,
  phone: '0501234567',
  email: 'yossi@example.com',
  businessId: '514999997',
  notes: 'לקוח ותיק',
  tags: ['VIP'],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the ח.פ is shown, and survives an edit through the editor',
      (t) async {
    final c = await _pump(t);
    c.read(savedCustomersProvider.notifier).upsert(_imported);
    await _openCustomer(t, c);
    expect(find.text('ח.פ'), findsOneWidget);
    expect(find.text('514999997'), findsOneWidget);

    await t.tap(find.text('ערוך פרטי לקוח'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'הערות'), 'הערה חדשה');
    await t.tap(find.text('שמור'));
    await _settle(t);

    final saved = c.read(savedCustomersProvider).single;
    expect(saved.notes, 'הערה חדשה');
    expect(saved.businessId, '514999997', reason: 'the edit must not wipe it');
    expect(saved.id, 'imp:1');
    expect(find.text('שמור'), findsNothing, reason: 'editor closed on success');
    expect(find.text('514999997'), findsOneWidget);
    expect(find.text('פרטי הלקוח נשמרו'), findsOneWidget);
  });

  for (final dark in [true, false]) {
    testWidgets(
        'text is readable on the sheet surface — ${dark ? 'dark' : 'light'}',
        (t) async {
      final theme = dark ? AppTheme.dark() : AppTheme.light();
      final c = await _pump(t, theme: theme);
      c.read(savedCustomersProvider.notifier).upsert(_imported);
      await _openCustomer(t, c);
      final surface = theme.colorScheme.surface;
      for (final s in ['514999997', '0501234567', 'לקוח ותיק', 'ח.פ', 'טלפון']) {
        expect(_contrast(_colorOf(t, s), surface), greaterThanOrEqualTo(4.5),
            reason: '"$s" on the sheet surface');
      }
    });
  }

  testWidgets('an invalid phone / email is refused with a field error',
      (t) async {
    final c = await _pump(t);
    c.read(savedCustomersProvider.notifier).upsert(_imported);
    await _openCustomer(t, c);
    await t.tap(find.text('ערוך פרטי לקוח'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'טלפון'), '12345');
    await t.enterText(find.widgetWithText(TextField, 'מייל'), 'not-an-email');
    await t.tap(find.text('שמור'));
    await _settle(t, 2);
    expect(find.text('טלפון לא תקין'), findsOneWidget);
    expect(find.text('אימייל לא תקין'), findsOneWidget);
    expect(find.text('שמור'), findsOneWidget, reason: 'editor stays open');
    expect(c.read(savedCustomersProvider).single.phone, '0501234567');
  });

  testWidgets('an untouched legacy phone does not block editing the notes',
      (t) async {
    final c = await _pump(t);
    c.read(savedCustomersProvider.notifier).upsert(const SavedCustomer(
        id: '1', name: _name, phone: '03-5551234', notes: 'ישן'));
    await _openCustomer(t, c);
    await t.tap(find.text('ערוך פרטי לקוח'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'הערות'), 'חדש');
    await t.tap(find.text('שמור'));
    await _settle(t);
    expect(c.read(savedCustomersProvider).single.notes, 'חדש');
    expect(c.read(savedCustomersProvider).single.phone, '03-5551234');
  });

  testWidgets('a new record with nothing typed is not created', (t) async {
    final c = await _pump(t);
    await _openCustomer(t, c);
    await t.tap(find.text('הוסף פרטי לקוח'));
    await _settle(t);
    await t.tap(find.text('שמור'));
    await _settle(t, 2);
    expect(find.text('אין פרטים לשמירה'), findsOneWidget);
    expect(c.read(savedCustomersProvider), isEmpty);
  });

  testWidgets('a record with no details shows the empty prompt, not a blank',
      (t) async {
    final c = await _pump(t);
    c.read(savedCustomersProvider.notifier)
        .upsert(const SavedCustomer(id: '1', name: _name));
    await _openCustomer(t, c);
    expect(find.text('אין פרטי לקוח שמורים עדיין'), findsOneWidget);
    expect(find.text('ערוך פרטי לקוח'), findsOneWidget);
  });

  testWidgets('the editor scrolls: «שמור» is reachable on a short phone at '
      'text ×1.3 with the keyboard open', (t) async {
    // Opened at a roomy size (the dashboard BEHIND the sheet has its own,
    // unrelated narrow-width overflows), then squeezed to a 320×568 phone.
    final c = await _pump(t, textScale: 1.3);
    c.read(savedCustomersProvider.notifier).upsert(_imported);
    await _openCustomer(t, c);
    await t.tap(find.text('ערוך פרטי לקוח'));
    await _settle(t);
    await t.binding.setSurfaceSize(const Size(320, 568));
    t.view.viewInsets = const FakeViewPadding(bottom: 260); // the keyboard
    addTearDown(t.view.resetViewInsets);
    await _settle(t, 2);
    while (t.takeException() != null) {} // the dashboard behind — not ours
    await t.ensureVisible(find.text('שמור'));
    await _settle(t, 2);
    expect(t.takeException(), isNull,
        reason: 'the editor itself must lay out without overflow');
    expect(find.text('שמור').hitTestable(), findsOneWidget);
    await t.tap(find.text('שמור'));
    await _settle(t);
    expect(find.text('שמור'), findsNothing, reason: 'saved and closed');
  });

  testWidgets('a failed save keeps the editor open and says so', (t) async {
    final src = _FakeSource()
      ..docs['u1'] = {
        'customers': [_imported.toJson()],
      };
    final c = await _pump(t, source: src);
    await _openCustomer(t, c);
    expect(find.text('514999997'), findsOneWidget, reason: 'server CRM read');
    await t.tap(find.text('ערוך פרטי לקוח'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'הערות'), 'x');
    src.failWrite = true;
    await t.tap(find.text('שמור'));
    await _settle(t, 3);
    expect(find.text('השמירה נכשלה — נסה שוב'), findsOneWidget);
    expect(find.text('שמור'), findsOneWidget, reason: 'editor stays open');
    expect(c.read(savedCustomersProvider).single.notes, 'לקוח ותיק',
        reason: 'an unsaved edit is rolled back, never shown as saved');
    // A retry once the backend is back writes the edit.
    src.failWrite = false;
    await t.tap(find.text('שמור'));
    await _settle(t);
    expect(src.writes, 1);
    expect(find.text('שמור'), findsNothing);
    expect(c.read(savedCustomersProvider).single.notes, 'x');
    expect(c.read(savedCustomersProvider).single.businessId, '514999997');
  });

  testWidgets('a NEW customer: failed save, corrected phone, retry → one record',
      (t) async {
    final src = _FakeSource();
    final c = await _pump(t, source: src);
    await _openCustomer(t, c);
    await t.tap(find.text('הוסף פרטי לקוח'));
    await _settle(t);
    await t.enterText(find.widgetWithText(TextField, 'טלפון'), '0501111111');
    src.failWrite = true;
    await t.tap(find.text('שמור'));
    await _settle(t, 3);
    expect(c.read(savedCustomersProvider), isEmpty, reason: 'rolled back');
    src.failWrite = false;
    await t.enterText(find.widgetWithText(TextField, 'טלפון'), '0502222222');
    await t.tap(find.text('שמור'));
    await _settle(t);
    expect(c.read(savedCustomersProvider), hasLength(1));
    expect(c.read(savedCustomersProvider).single.phone, '0502222222');
  });

  testWidgets('a failed read disables editing — nothing can be saved over it',
      (t) async {
    final src = _FakeSource(failRead: true);
    final c = await _pump(t, source: src);
    await _openCustomer(t, c);
    expect(find.text('לא ניתן לטעון את פרטי הלקוח — נסה שוב מאוחר יותר'),
        findsOneWidget);
    final btn = t.widget<OutlinedButton>(
        find.ancestor(
            of: find.text('הוסף פרטי לקוח'),
            matching: find.bySubtype<OutlinedButton>()));
    expect(btn.onPressed, isNull);
    expect(src.writes, 0);
  });

  testWidgets('while the CRM is loading the button is off and a spinner shows',
      (t) async {
    final hold = Completer<void>();
    final src = _FakeSource(hold: hold)
      ..docs['u1'] = {
        'customers': [_imported.toJson()],
      };
    final c = await _pump(t, source: src);
    await _openCustomer(t, c);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(find.text('אין פרטי לקוח שמורים עדיין'), findsNothing,
        reason: 'loading must not look like "no details"');
    hold.complete();
    await _settle(t);
    expect(find.text('514999997'), findsOneWidget);
    expect(find.text('ערוך פרטי לקוח'), findsOneWidget);
  });
}
