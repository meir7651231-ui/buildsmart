// רגרסיה: מפתח-האום של SmartLock (חוליות) נבחר רק לפי dims['DN']. אביזרי
// מעבר (ברך/מסעף מצרים, מאסף) נושאים DN1/DN2/DN3, ולכן נפלו ל-0 וקיבלו תמיד
// את המפתח 32-40 — גם אביזר 63/63, שהמפתח הקטן לא סוגר עליו.
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/data/polyroll_catalog.dart';
import 'package:buildsmart/logic/install_kit.dart';
import 'package:flutter_test/flutter_test.dart';

const _small = 'מפתח לאום SmartLock 32-40 (מק"ט 61040360)';
const _large = 'מפתח לאום SmartLock 50-63 (מק"ט 61060560)';

List<String> _wrenches(LipskeyCatalogProduct p) => recommendedKitForProduct(p)
    .map((k) => k.label)
    .where((l) => l.contains('מפתח לאום'))
    .toList();

LipskeyCatalogProduct _huliot(Map<String, String> dims) =>
    kCatalogProducts.firstWhere(
      (p) =>
          p.brand == 'חוליות' &&
          dims.entries.every((e) => p.dims?[e.key]?.toString() == e.value),
    );

void main() {
  test('אביזר 63/63 (DN1/DN2) מקבל את המפתח 50-63 ולא 32-40', () {
    expect(_wrenches(_huliot({'DN1': '63', 'DN2': '63'})), [_large]);
  });

  test('אביזר 60/50 (DN1/DN2) מקבל את המפתח 50-63 בלבד', () {
    expect(_wrenches(_huliot({'DN1': '60', 'DN2': '50'})), [_large]);
  });

  test('אביזר מעבר 32/50 צריך את שני המפתחות — אום בכל צד', () {
    expect(_wrenches(_huliot({'DN1': '32', 'DN2': '50'})), [_small, _large]);
  });

  test('אביזר 32/40 (שתי המידות עד 40) מקבל את המפתח 32-40 בלבד', () {
    expect(_wrenches(_huliot({'DN1': '32', 'DN2': '40'})), [_small]);
  });

  test('טווח כתוב «40-50» ב-DN נקרא כשתי מידות', () {
    expect(_wrenches(_huliot({'DN': '40-50'})), [_small, _large]);
  });

  test('DN בודד לא השתנה: 32/40 → קטן, 50/63 → גדול', () {
    expect(_wrenches(_huliot({'DN': '32'})), [_small]);
    expect(_wrenches(_huliot({'DN': '40'})), [_small]);
    expect(_wrenches(_huliot({'DN': '50'})), [_large]);
    expect(_wrenches(_huliot({'DN': '63'})), [_large]);
  });

  test('מידה לא מספרית (½") נשארת עם המפתח הקטן, כמו קודם', () {
    expect(_wrenches(_huliot({'DN': '½"'})), [_small]);
  });

  test('כל מוצר חוליות מקבל לפחות מפתח אחד, ואף אחד לא מקבל כפילות', () {
    for (final p in kCatalogProducts.where((p) => p.brand == 'חוליות')) {
      final w = _wrenches(p);
      expect(w, isNotEmpty, reason: p.sku);
      expect(w.toSet().length, w.length, reason: p.sku);
    }
  });
}
