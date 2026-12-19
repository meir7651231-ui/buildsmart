// Nightly 2026-12-19 — a contractor's decision on a worker's material request
// must reach the worker's 🔔.
//
// Before: «סמן הוזמן» / «סופק» / «דחה» in the contractor inbox only flipped the
// status. The worker who filed the request got no bell, and learned the outcome
// only by re-opening the stock sheet. Vacation and training decisions already
// notify (`contractor_hr_sheet.dart`); material requests did not.
import 'package:buildsmart/screens/contractor_material_requests_sheet.dart';
import 'package:buildsmart/state/board_auth.dart' show kDemoContractorId;
import 'package:buildsmart/state/material_requests_engine.dart';
import 'package:buildsmart/state/worker_notifs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer c;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    c = ProviderContainer();
  });
  tearDown(() => c.dispose());

  String submit({String username = 'ran'}) =>
      c.read(materialRequestsProvider.notifier).submit(
        employerId: kDemoContractorId,
        workerUid: '',
        username: username,
        workerName: 'רן',
        items: const ['מלט', 'חול'],
      );

  List<WorkerNotif> bell(String username) =>
      c.read(workerNotifsProvider)[username] ?? const [];

  Future<void> openInbox(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => showContractorMaterialRequestsSheet(ctx),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  group('engine · setStatus reports a real transition', () {
    test('requested → ordered → supplied are real; repeats and terminal are '
        'not', () {
      final id = submit();
      final n = c.read(materialRequestsProvider.notifier);
      expect(n.setStatus(id, kMatReqOrdered), isTrue);
      expect(n.setStatus(id, kMatReqOrdered), isFalse, reason: 'same status');
      expect(n.setStatus(id, kMatReqSupplied), isTrue);
      expect(n.setStatus(id, kMatReqDeclined), isFalse, reason: 'terminal');
      expect(n.setStatus(id, 'bogus'), isFalse);
      expect(n.setStatus('mat-nope', kMatReqOrdered), isFalse);
      expect(c.read(materialRequestsProvider).single.status, kMatReqSupplied);
    });
  });

  group('contractor inbox · decision rings the worker', () {
    testWidgets('«דחה» → ❌ on the requesting worker\'s bell, with the items', (
      t,
    ) async {
      submit();
      await openInbox(t);
      expect(bell('ran'), isEmpty);

      await t.tap(find.text('דחה'));
      await t.pumpAndSettle();

      expect(c.read(materialRequestsProvider).single.status, kMatReqDeclined);
      expect(bell('ran'), hasLength(1));
      expect(bell('ran').single.emoji, '❌');
      expect(bell('ran').single.title, 'בקשת החומרים נדחתה');
      expect(bell('ran').single.body, 'מלט · חול');
    });

    testWidgets('«סמן הוזמן» then «סופק» → one bell per step, newest first', (
      t,
    ) async {
      submit();
      await openInbox(t);

      await t.tap(find.text('סמן הוזמן'));
      await t.pumpAndSettle();
      expect(bell('ran').map((n) => n.title), ['בקשת החומרים הוזמנה']);

      await t.tap(find.text('סופק').last);
      await t.pumpAndSettle();
      expect(bell('ran').map((n) => n.title), [
        'בקשת החומרים סופקה',
        'בקשת החומרים הוזמנה',
      ]);
      expect(bell('ran').first.emoji, '✅');
    });

    testWidgets('only the requester is notified — another worker\'s bell '
        'stays empty', (t) async {
      submit(username: 'omer');
      await openInbox(t);
      await t.tap(find.text('דחה'));
      await t.pumpAndSettle();
      expect(bell('omer'), hasLength(1));
      expect(bell('ran'), isEmpty);
    });

    testWidgets('a request with no username flips status without a bell '
        '(no feed to land on, no crash)', (t) async {
      submit(username: '');
      await openInbox(t);
      await t.tap(find.text('דחה'));
      await t.pumpAndSettle();
      expect(c.read(materialRequestsProvider).single.status, kMatReqDeclined);
      expect(c.read(workerNotifsProvider).values.expand((l) => l), isEmpty);
      expect(t.takeException(), isNull);
    });
  });

  test('decision copy: only real decisions have a bell line', () {
    expect(materialRequestDecisionNotif(kMatReqRequested), isNull);
    expect(materialRequestDecisionNotif('bogus'), isNull);
    expect(materialRequestDecisionNotif(kMatReqOrdered)!.emoji, '🛒');
    expect(materialRequestDecisionNotif(kMatReqSupplied)!.emoji, '✅');
    expect(materialRequestDecisionNotif(kMatReqDeclined)!.emoji, '❌');
  });
}
