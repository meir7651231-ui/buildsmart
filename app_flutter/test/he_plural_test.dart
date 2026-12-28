// רגרסיה: «1 ימים» הוצג בכמה מסכים (רצף פעילות של עובד ושליח, משך משימה,
// התראות העובד). יחיד בעברית הוא «יום אחד».
import 'package:buildsmart/logic/he_plural.dart';
import 'package:buildsmart/screens/worker_notifs_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
