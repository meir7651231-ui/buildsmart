// רגרסיה (לילה 2026-12-28): «1 הזמנות» / «1 אתרים» — היחיד בעברית הוא
// «הזמנה אחת» / «אתר אחד». משתמש חדש עם הזמנה ראשונה ראה את זה תמיד.
import 'package:buildsmart/config/org_config.dart';
import 'package:buildsmart/logic/ai_hub_logic.dart';
import 'package:buildsmart/logic/attention_engine.dart';
import 'package:buildsmart/logic/he_count.dart';
import 'package:buildsmart/logic/studio/rules_model.dart';
import 'package:buildsmart/state/orders_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('heOrders / heOpenOrders / heSites: יחיד מנוסח, כל השאר «N …»', () {
    expect(heOrders(1), 'הזמנה אחת');
    expect(heOrders(0), '0 הזמנות');
    expect(heOrders(2), '2 הזמנות');
    expect(heOrders(11), '11 הזמנות');
    expect(heOpenOrders(1), 'הזמנה פתוחה אחת');
    expect(heOpenOrders(0), '0 הזמנות פתוחות');
    expect(heOpenOrders(21), '21 הזמנות פתוחות');
    expect(heSites(1), 'אתר אחד');
    expect(heSites(3), '3 אתרים');
  });

  test('AI Hub Analytics: הזמנה ראשונה ⇒ «הזמנה אחת», לא «1 הזמנות»', () {
    final seed = OrdersEngineNotifier(persist: false).state;
    final ins = computeAnalyticsInsights([seed.first]);
    final volume = ins.firstWhere((i) => i.ic == '📦').title;
    final flow = ins.firstWhere((i) => i.ic == '🚚').title;
    expect(volume, startsWith('הזמנה אחת · '));
    expect(flow, startsWith('הזמנה פתוחה אחת · '));
    expect('$volume $flow', isNot(contains('1 הזמנות')));
  });

  test('«דורש טיפול»: 4 הזמנות מתיישנות ⇒ «+ הזמנה אחת נוספת ממתינה»', () {
    List<AgingOrder> aging(int n) =>
        [for (var i = 0; i < n; i++) AgingOrder('BS-$i', 4 + i)];
    String more(int n) => attentionItems(
          AttentionInput(agingOrders: aging(n)),
          cfg: const OrgConfig(),
        ).firstWhere((i) => i.key == 'order:more').title;
    expect(more(4), '+ הזמנה אחת נוספת ממתינה');
    expect(more(5), '+2 הזמנות נוספות ממתינות');
  });

  test('סטודיו חוקים: התאמה אחת ⇒ «הזמנה אחת תואמת»', () {
    expect(advisoryHe(1), 'כרגע הזמנה אחת תואמת');
    expect(advisoryHe(0), 'כרגע 0 הזמנות תואמות');
    expect(advisoryHe(7), 'כרגע 7 הזמנות תואמות');
  });
}
