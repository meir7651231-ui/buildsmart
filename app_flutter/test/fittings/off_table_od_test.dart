// 🔑 OD מחוץ-לטבלת-העומק (kDepth) — לעולם לא קורס (M1).
// `base()` מחזיר F=NaN ל-OD שאינו בטבלה ו-`r1(NaN)` זורק RangeError. לפני התיקון
// כל שכבות-ה-"null ⇒ fallback" קראו ל-`generate` בלי לבדוק, ולכן עמוד-התלת-ממד
// בגלריית-הכרטיס קרס ל-170 מוצרי-קטלוג (למשל 92317062 · odOf=29).
import 'package:buildsmart/data/polyroll_catalog.dart' show kCatalogProducts;
import 'package:buildsmart/features/fittings/engine/fitting_dims.dart';
import 'package:buildsmart/features/fittings/engine/models.dart';
import 'package:buildsmart/features/fittings/geometry/element_meshes.dart';
import 'package:buildsmart/features/fittings/geometry/route_assembly.dart';
import 'package:buildsmart/features/fittings/intel/line_planner.dart';
import 'package:buildsmart/features/fittings/layout/turtle.dart';
import 'package:buildsmart/features/fittings/plan/buildable_spec.dart';
import 'package:buildsmart/features/fittings/plan/cut_list.dart';
import 'package:buildsmart/features/fittings/plan/envelope.dart';
import 'package:buildsmart/features/fittings/render/product_line_3d.dart';
import 'package:buildsmart/features/fittings/ui/sudoku_grid.dart'
    show runElementFor;
import 'package:buildsmart/features/internal_card/full_internal_card.dart'
    show galleryThreeDRouteFor;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _families = [
  'מצמד', 'ברך 90°', 'ברך 45°', 'מסעף (טי)', 'מתאם תבריג',
  'ברז כדורי', 'פקק', 'רוכב', 'צווארון', 'מצרה',
];

void main() {
  group('hasEngineDims', () {
    test('OD בטבלה → true · מחוץ-לטבלה → false', () {
      expect(hasEngineDims('מצמד', 20), isTrue);
      expect(hasEngineDims('מצמד', 125), isTrue);
      expect(hasEngineDims('מצמד', 16), isFalse);
      expect(hasEngineDims('ברך 90°', 29), isFalse);
    });
    test('מצרה דורשת את שני הקטרים', () {
      expect(hasEngineDims('מצרה', 40, od2: 20), isTrue);
      expect(hasEngineDims('מצרה', 40, od2: 21), isFalse);
      expect(hasEngineDims('מצרה', 41, od2: 20), isFalse);
      expect(hasEngineDims('מצרה', 40), isTrue); // od2 חסר ⇒ od
    });
    test('ברך-מחותכת (טווח-גדול) אינה תלויה בטבלה', () {
      expect(hasEngineDims('ברך מחותכת', 200), isTrue);
    });
  });

  group('שכבות-ה-fallback מחזירות null במקום לזרוק', () {
    for (final fam in _families) {
      test('$fam · OD 29 (מחוץ-לטבלה)', () {
        expect(elementMeshesFor(fam, 29), isNull);
        expect(layoutDeltaFor(fam, 29), isNull);
        expect(buildableSpecFor(fam, 29), isNull);
        expect(envelopeFor(fam, 29), isNull);
        expect(cutDeductionFor(fam, 29), isNull);
      });
    }
    test('מצרה עם קוטר-שני מחוץ-לטבלה', () {
      expect(elementMeshesFor('מצרה', 40, od2: 21), isNull);
      expect(layoutDeltaFor('מצרה', 40, od2: 21), isNull);
      expect(envelopeFor('מצרה', 40, od2: 21), isNull);
    });
    test('OD בטבלה ממשיך לרנדר (אין רגרסיה)', () {
      for (final fam in _families.where((f) => f != 'צווארון')) {
        expect(elementMeshesFor(fam, 50, od2: fam == 'מצרה' ? 32 : null),
            isNotNull, reason: fam,);
      }
    });
  });

  test('assembleRoute מדלג על אביזר מחוץ-לטבלה ומרנדר את השאר', () {
    expect(assembleRoute(const [RunElement(Family.elbow90, 29)]), isEmpty);
    final mixed = assembleRoute(const [
      RunElement(Family.coupler, 50),
      RunElement(Family.elbow90, 29),
      RunElement(Family.tee, 50),
    ]);
    expect(mixed, isNotEmpty);
  });

  testWidgets('ProductLine3D עם OD מחוץ-לטבלה — בלי חריגה', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ProductLine3D(route: [
          RunElement(Family.elbow90, 29),
          RunElement(Family.tee, 41),
          RunElement(Family.coupler, 16),
        ],),
      ),
    ),);
    expect(tester.takeException(), isNull);
  });

  group('כל הקטלוג החי', () {
    test('עמוד-התלת-ממד בגלריה: רצף ריק (emoji) או רצף שהמנוע מרנדר', () {
      var drawn = 0;
      var offTable = 0;
      for (final p in kCatalogProducts) {
        final seed = runElementFor(p);
        final route = galleryThreeDRouteFor(p);
        if (seed != null &&
            !hasEngineDims(seed.family.label, seed.od, od2: seed.od2)) {
          offTable++;
          expect(route, isEmpty, reason: '${p.sku} ⇒ emoji fallback');
        }
        for (final el in route) {
          expect(hasEngineDims(el.family.label, el.od, od2: el.od2), isTrue,
              reason: '${p.sku} → ${el.family.label} ${el.od}',);
        }
        expect(() => assembleRoute(route), returnsNormally, reason: p.sku);
        if (route.isNotEmpty) drawn++;
      }
      expect(offTable, greaterThan(100), reason: 'הבאג היה אמיתי ורחב');
      expect(drawn, greaterThan(100), reason: 'רוב אביזרי-המנוע עדיין ב-3D');
    });

    test('runElementFor (זריעת-הרשת) לא הוצר — assembleRoute פשוט מדלג', () {
      for (final p in kCatalogProducts) {
        final el = runElementFor(p);
        if (el == null) continue;
        expect(() => assembleRoute([el]), returnsNormally, reason: p.sku);
      }
    });

    test('routeFromProducts לעולם לא מפיק רצף שזורק ב-assembleRoute', () {
      for (final p in kCatalogProducts) {
        final route = routeFromProducts([p]);
        expect(() => assembleRoute(route), returnsNormally, reason: p.sku);
      }
    });

    test('92317062 (odOf=29) — emoji במקום קריסה', () {
      final p = kCatalogProducts.firstWhere((p) => p.sku == '92317062');
      expect(galleryThreeDRouteFor(p), isEmpty);
      expect(routeFromProducts([p]), isEmpty);
    });
  });
}
