// Regression (nightly 2026-12-26): a REAL worker account (username == uid) fell
// through `workerIndexForSession` to seed index 0 and was greeted «שלום, רן»,
// saw «המשימות של רן» in the reports tab and signed the daily report sent to
// the contractor as «רן». The board now shows the account's own displayName;
// demo and seed logins keep the seed names.
import 'package:buildsmart/screens/worker_app_screen.dart';
import 'package:buildsmart/screens/worker_profile_screen.dart';
import 'package:buildsmart/screens/worker_reports_tab.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:buildsmart/state/docs_readiness.dart';
import 'package:buildsmart/state/sys_chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _realSession =
    '{"role":"worker","username":"uid-yossi","displayName":"יוסי כהן",'
    '"demo":false,"uid":"uid-yossi"}';

void main() {
  group('workerNameForSession', () {
    test('a real account shows its own displayName', () {
      const s = BoardSession(
          role: BoardRole.worker,
          username: 'uid-yossi',
          displayName: ' יוסי כהן ',
          uid: 'uid-yossi');
      expect(workerNameForSession(s), 'יוסי כהן');
    });

    test('the name the worker edited in their profile wins (real account)',
        () {
      const s = BoardSession(
          role: BoardRole.worker,
          username: 'uid-yossi',
          displayName: 'יוסי כהן',
          uid: 'uid-yossi');
      expect(workerNameForSession(s, profileName: ' יוסי '), 'יוסי');
      const ran = BoardSession(
          role: BoardRole.worker, username: 'ran', displayName: 'רן');
      expect(workerNameForSession(ran, profileName: 'אחר'), 'רן',
          reason: 'seed logins are unchanged');
    });

    test('seed logins keep the seed names (ran → רן · omer → עומר)', () {
      const ran = BoardSession(
          role: BoardRole.worker, username: 'ran', displayName: 'רן');
      const omer = BoardSession(
          role: BoardRole.worker, username: 'omer', displayName: 'עומר');
      expect(workerNameForSession(ran), 'רן');
      expect(workerNameForSession(omer), 'עומר');
    });

    test('a demo session stays the seed worker רן (even with a uid)', () {
      const demo = BoardSession(
          role: BoardRole.worker,
          username: 'demo',
          displayName: 'עובד',
          demo: true,
          uid: 'anon-1');
      expect(workerNameForSession(demo), 'רן');
    });

    test('a real account with a blank name falls back to the seed name', () {
      const s = BoardSession(
          role: BoardRole.worker, username: 'u1', displayName: ' ', uid: 'u1');
      expect(workerNameForSession(s), 'רן');
    });
  });

  testWidgets('tasks tab greets a real worker by their own name',
      (tester) async {
    SharedPreferences.setMockInitialValues({'bs.board-auth.v1': _realSession});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [docsGateOverrideProvider.overrideWith((ref) => true)],
        child: const MaterialApp(home: WorkerAppScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.scrollUntilVisible(find.textContaining('שלום, יוסי כהן'), 120);
    expect(find.textContaining('שלום, יוסי כהן'), findsOneWidget);
    expect(find.textContaining('שלום, רן'), findsNothing);
  });

  testWidgets('reports tab + daily report carry the real worker name',
      (tester) async {
    SharedPreferences.setMockInitialValues({'bs.board-auth.v1': _realSession});
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(boardAuthProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: const MaterialApp(
          home: Scaffold(body: WorkerReportsTab(worker: 0)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.read(boardAuthProvider)?.uid, 'uid-yossi');

    expect(find.textContaining('מהמשימות של יוסי כהן'), findsOneWidget);
    expect(find.textContaining('מהמשימות של רן'), findsNothing);

    final send = find.textContaining('שלח דוח יומי');
    await tester.scrollUntilVisible(send, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final sent = c
        .read(chatEngineProvider)
        .expand((th) => th.messages)
        .map((m) => m.text)
        .where((x) => x.startsWith('דוח יומי — '))
        .toList();
    expect(sent, hasLength(1));
    expect(sent.single, startsWith('דוח יומי — יוסי כהן '));
  });
}
