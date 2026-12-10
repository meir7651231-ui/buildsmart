// Roadmap steps 71/72/74 — per-product project assignment model.
import 'package:buildsmart/data/related_info.dart'
    show catalogProductForSku, priceFor;
import 'package:buildsmart/logic/money_format.dart' show groupThousands;
import 'package:buildsmart/state/card_projects.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buildsmart/data/smart_tree.dart';

ProjectItem _item(String project, String loc, {int qty = 1}) => ProjectItem(
      project: project,
      location: loc,
      productKey: 'faucet',
      brandName: 'AQUATEC',
      sku: 'SKU1',
      qty: qty,
    );

void main() {
  group('projectItemsAfterAdd (pure)', () {
    test('adds a new item', () {
      final r = projectItemsAfterAdd(const [], _item('A', 'מטבח'));
      expect(r.length, 1);
      expect(r.first.qty, 1);
    });

    test('merges qty for the same id', () {
      final r1 = projectItemsAfterAdd(const [], _item('A', 'מטבח', qty: 2));
      final r2 = projectItemsAfterAdd(r1, _item('A', 'מטבח', qty: 3));
      expect(r2.length, 1);
      expect(r2.first.qty, 5);
    });

    test('different location → separate entry', () {
      final r1 = projectItemsAfterAdd(const [], _item('A', 'מטבח'));
      final r2 = projectItemsAfterAdd(r1, _item('A', 'אמבטיה'));
      expect(r2.length, 2);
    });
  });

  group('CardProjectsNotifier', () {
    test('add persists + totalUnits/forProject/projects', () async {
      SharedPreferences.setMockInitialValues({});
      final n1 = CardProjectsNotifier();
      n1.add(_item('דירה 4', 'מטבח', qty: 2));
      n1.add(_item('דירה 4', 'אמבטיה'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(n1.totalUnits, 3);
      expect(n1.forProject('דירה 4').length, 2);
      expect(n1.projects, {'דירה 4'});

      final n2 = CardProjectsNotifier();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(n2.totalUnits, 3);
    });

    test('addToLocations (step 72) creates one entry per location', () {
      SharedPreferences.setMockInitialValues({});
      final n = CardProjectsNotifier();
      n.addToLocations(_item('P', 'x'), ['חדר 1', 'חדר 2', 'חדר 3']);
      expect(n.forProject('P').length, 3);
      expect(n.totalUnits, 3);
    });

    test('removeProject clears only that project', () {
      SharedPreferences.setMockInitialValues({});
      final n = CardProjectsNotifier();
      n.add(_item('A', 'm'));
      n.add(_item('B', 'm'));
      n.removeProject('A');
      expect(n.projects, {'B'});
    });
  });

  group('projectTemplates (step 80)', () {
    test('every template resolves to real, distinct SmartProducts', () {
      final templates = projectTemplates();
      expect(templates, isNotEmpty);
      final allKeys = {for (final sp in kSmartProducts) sp.key};
      for (final t in templates) {
        expect(t.products, isNotEmpty, reason: t.name);
        // distinct keys, all real
        final keys = t.products.map((p) => p.key).toList();
        expect(keys.toSet().length, keys.length, reason: '${t.name} dup');
        for (final k in keys) {
          expect(allKeys, contains(k));
        }
      }
    });

    test('the bathroom template covers several roles', () {
      final bath = projectTemplates().firstWhere((t) => t.name.contains('אמבטיה'));
      expect(bath.products.length, greaterThanOrEqualTo(3));
    });

    test('applyTemplate adds all template products to the project', () {
      SharedPreferences.setMockInitialValues({});
      final n = CardProjectsNotifier();
      final bath = projectTemplates().firstWhere((t) => t.name.contains('אמבטיה'));
      n.applyTemplate('דירה 1', bath.name, bath.products);
      expect(n.forProject('דירה 1').length, bath.products.length);
    });
  });

  group('projectQuoteText (step 75)', () {
    test('lists each item with its location/brand/qty + a total + footer', () {
      final items = [
        _item('דירה 4', 'מטבח', qty: 2),
        _item('דירה 4', 'אמבטיה'),
      ];
      final q = projectQuoteText('דירה 4', items);
      expect(q, contains('פרויקט "דירה 4"'));
      expect(q, contains('מטבח'));
      expect(q, contains('אמבטיה'));
      expect(q, contains('×2'));
      expect(q, contains('סה"כ משוער'));
      expect(q, contains('BuildSmart'));
    });

    test('empty project → just header + zero total', () {
      final q = projectQuoteText('ריק', const []);
      expect(q, contains('סה"כ משוער: ~₪0'));
    });

    // An item with NO known price is "מחיר לפי ספק" — never ₪0 — and the total
    // says how many items it leaves out (the text is a customer quote).
    ProjectItem sku(String sku, String loc, {int qty = 1}) => ProjectItem(
          project: 'P',
          location: loc,
          productKey: 'k-$sku-$loc',
          brandName: 'מותג',
          sku: sku,
          qty: qty,
        );
    const pricedSku = '217861'; // מחסומים גלויים — in the price table
    const unpricedSku = '61230060'; // SmartLock siphon — category not priced

    test('fixtures: one SKU is priced, one is in the catalog but unpriced', () {
      expect(priceFor(catalogProductForSku(pricedSku)!), isNotNull);
      final p = catalogProductForSku(unpricedSku);
      expect(p, isNotNull);
      expect(priceFor(p!), isNull);
    });

    test('unpriced items print "מחיר לפי ספק", never ~₪0, and are counted', () {
      final unit = priceFor(catalogProductForSku(pricedSku)!)!;
      final q = projectQuoteText('P', [
        sku(pricedSku, 'מטבח', qty: 2),
        sku(unpricedSku, 'אמבטיה'), // real product, unpriced category
        sku('', 'שירותים'), // template brand without a SKU
      ]);
      final lines = q.split('\n');
      expect(lines[1], contains('×2 — ~₪${groupThousands(unit * 2)}'));
      expect(lines[2], endsWith('— מחיר לפי ספק'));
      expect(lines[3], endsWith('— מחיר לפי ספק'));
      expect(q, isNot(contains('— ~₪0')));
      expect(
          lines[4],
          'סה"כ משוער: ~₪${groupThousands(unit * 2)} '
          '(לא כולל 2 פריטים במחיר לפי ספק)');
    });

    test('a single unpriced item uses the singular wording', () {
      final q = projectQuoteText('P', [sku('', 'מטבח')]);
      expect(q, contains('סה"כ משוער: ~₪0 (לא כולל פריט אחד במחיר לפי ספק)'));
    });

    test('a fully priced quote has no "לא כולל" note and groups thousands', () {
      final unit = priceFor(catalogProductForSku(pricedSku)!)!;
      final qty = (1000 ~/ unit) + 1; // pushes the line past ₪1,000
      final q = projectQuoteText('P', [sku(pricedSku, 'מטבח', qty: qty)]);
      expect(q, isNot(contains('לא כולל')));
      expect(q, isNot(contains('מחיר לפי ספק')));
      expect(q, contains('סה"כ משוער: ~₪${groupThousands(unit * qty)}'));
      expect(groupThousands(unit * qty), contains(','));
    });
  });
}
