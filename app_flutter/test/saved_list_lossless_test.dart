// רגרסיה (לילה 2026-12-28): טעינת רשימה שמורה איבדה כמות.
//
// רשימה שמורה החזיקה רק סיכום-תצוגה ({emoji, name, qty, סך-השורה}). בטעינה
// נבנתה שורה מחדש מהסיכום, וכשסך השורה לא התחלק בכמות (3 × ₪10 + אביזר ₪5 =
// ₪35) השורה חזרה כיחידה אחת ב-₪35 — ההזמנה לספק יצאה עם יחידה אחת במקום 3,
// בלי המותג, בלי האביזר ובלי תמונת המוצר. עכשיו הרשימה שומרת גם את השורות
// עצמן; רשימה ישנה (בלי השדה) ממשיכה להיטען כמו קודם.
import 'dart:convert';

import 'package:buildsmart/screens/store_screen.dart';
import 'package:buildsmart/state/cart_lists_state.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _line = SmartCartLine(
  productKey: 'lip:70053930',
  productName: 'מצמד PP 50',
  productEmoji: '🔩',
  brandName: 'חוליות',
  brandPrice: 10,
  productQty: 3,
  accessories: [SmartCartAcc(name: 'אטם', emoji: '⭕', price: 5, qty: 1)],
  selection: {'angle': '45°'},
);

CartItem _summary(SmartCartLine l) => (
      emoji: l.productEmoji,
      name: l.productName,
      qty: l.productQty,
      price: '₪${l.total}',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('רשימה שנשמרה ונטענה מחזירה את אותה שורה — 3 יח׳, לא יחידה אחת',
      () async {
    SharedPreferences.setMockInitialValues({});
    final saver = CartListsNotifier();
    await saver.saveCart('שירותים קומה 2', [_summary(_line)], lines: [_line]);

    // הפעלה מחדש של האפליקציה: notifier חדש קורא מה-prefs.
    final reloaded = CartListsNotifier();
    await reloaded.saveCart('אחרת', const []); // ממתין לטעינה
    final list = reloaded.state.firstWhere((l) => l.name == 'שירותים קומה 2');

    final lines = savedListCartLines(list);
    expect(lines, hasLength(1));
    final l = lines.single;
    expect(l.productQty, 3, reason: 'הכמות נשמרת (לפני התיקון: 1)');
    expect(l.brandPrice, 10);
    expect(l.total, 35);
    expect(l.productKey, 'lip:70053930', reason: 'מפתח המוצר ⇒ התמונה האמיתית');
    expect(l.brandName, 'חוליות');
    expect(l.accessories.single.name, 'אטם');
    expect(l.selection, {'angle': '45°'});
  });

  test('רשימה ישנה (בלי lines) נטענת מהסיכום כמו קודם ונשמרת בלי שדה חדש',
      () {
    final legacy = <String, dynamic>{
      'id': 'old',
      'name': 'ישנה',
      'items': [
        {'emoji': '🔩', 'name': 'ברך 90', 'qty': 3, 'price': '₪360'},
        {'emoji': '🚿', 'name': 'מזלף', 'qty': 3, 'price': '₪1,340'},
      ],
      'createdAt': DateTime(2026, 6).toIso8601String(),
    };
    final list = CartList.fromJson(legacy);
    expect(list.lines, isNull);
    expect(jsonEncode(list.toJson()), jsonEncode(legacy));

    final lines = savedListCartLines(list);
    expect(lines.map((l) => l.productKey), ['saved:ברך 90', 'saved:מזלף']);
    expect(lines[0].productQty, 3);
    expect(lines[0].brandPrice, 120);
    // לא מתחלק: הסך נשמר (ההתנהגות המתועדת של savedLineReconstruct).
    expect(lines[1].total, 1340);
  });

  test('lines פגום לא מפיל את הרשימה — נופלים חזרה לסיכום', () {
    final list = CartList.fromJson({
      'id': 'x',
      'name': 'פגומה',
      'items': [
        {'emoji': '🔩', 'name': 'ברך 90', 'qty': 2, 'price': '₪40'},
      ],
      'createdAt': DateTime(2026, 6).toIso8601String(),
      'lines': [
        {'productKey': 'k'}, // חסרים שדות חובה
      ],
    });
    expect(list.lines, isNull);
    expect(savedListCartLines(list).single.productQty, 2);
  });
}
