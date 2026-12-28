// רגרסיה: «1 ימים» הוצג בכמה מסכים (רצף פעילות של עובד ושליח, משך משימה,
// התראות העובד). יחיד בעברית הוא «יום אחד».
import 'dart:convert';

import 'package:buildsmart/logic/he_plural.dart';
import 'package:buildsmart/screens/worker_notifs_sheet.dart';
import 'package:buildsmart/screens/worker_reports_tab.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('heDays: יחיד «יום אחד», כל השאר «N ימים»', () {
    expect(heDays(1), 'יום אחד');
    expect(heDays(0), '0 ימים');
    expect(heDays(2), '2 ימים');
    expect(heDays(11), '11 ימים');
    expect(heDays(21), '21 ימים');
  });

  test('workerNotifAgo: התראה מלפני יממה מוצגת «אתמול», לא «לפני 1 ימים»', () {
    final now = DateTime.now();
    expect(
      workerNotifAgo(now.subtract(const Duration(hours: 30))),
      'אתמול',
    );
    expect(
      workerNotifAgo(now.subtract(const Duration(days: 3, hours: 1))),
      'לפני 3 ימים',
    );
    expect(
      workerNotifAgo(now.subtract(const Duration(hours: 5, minutes: 1))),
      'לפני 5 שע׳',
    );
  });

  testWidgets(
      'טאב הדוחות של העובד: רצף של יום אחד מוצג «יום אחד», לא «1 ימים»',
      (tester) async {
    // משימה 1 של העובד 0 הושלמה היום ⇒ רצף פעילות = 1.
    final stamp = DateTime.now().toIso8601String();
    SharedPreferences.setMockInitialValues({
      kTasksScreenKey: jsonEncode({
        '1': {
          'status': 'done',
          'photo': 'demo',
          'note': 'בוצע ונבדק',
          'startedAt': stamp,
          'completedAt': stamp,
          'doneSteps': <int>[],
        },
      }),
    });
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('he'),
          home: Scaffold(body: WorkerReportsTab(worker: 0)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('יום אחד'), findsOneWidget);
    expect(find.textContaining('1 ימים'), findsNothing);
  });
}
