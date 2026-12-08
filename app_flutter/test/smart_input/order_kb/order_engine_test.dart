import 'package:buildsmart/widgets/smart_input/order_kb/order_catalog_source.dart';
import 'package:buildsmart/widgets/smart_input/order_kb/order_engine.dart';
import 'package:buildsmart/widgets/smart_input/order_kb/order_flag.dart';
import 'package:flutter_test/flutter_test.dart';

final _cat = OrderCatalog(const [
  OrderItem(sku: 'b20', name: 'בלוק בטון 20 ס״מ', price: 4, pallet: 60, stock: 340, usual: 60),
  OrderItem(sku: 'b10', name: 'בלוק בטון 10 ס״מ', price: 3, pallet: 120),
  OrderItem(sku: 'blt', name: 'בלטות גרניט', price: 89),
  OrderItem(sku: 'blm', name: 'בלם מים פליז', price: 38),
  OrderItem(sku: 'mp', name: 'מלט פורטלנד', price: 33, pallet: 40),
]);

void main() {
  test('ORDER_KB defaults OFF (live app unchanged)', () => expect(kOrderKb, isFalse));

  group('normHe', () {
    test('folds final letters and strips isolates', () {
      expect(normHe('בלם'), 'בלמ');
      expect(normHe('\u2066ץ\u2069'), 'צ');
    });
  });

  group('search', () {
    test('name prefix ranks before word prefix and caps at max', () {
      final r = _cat.search('בל');
      expect(r.map((e) => e.sku), ['b20', 'b10', 'blt']);
      expect(_cat.count('בל'), 4);
    });
    test('word prefix matches inside the name', () {
      expect(_cat.search('פורט').single.sku, 'mp');
    });
    test('a final letter typed mid-word still matches', () {
      expect(_cat.search('בלם').single.sku, 'blm');
    });
    test('empty query → nothing', () => expect(_cat.search(''), isEmpty));
    test('geresh typed as ׳ finds names written with ASCII apostrophe', () {
      final c = OrderCatalog(const [OrderItem(sku: 'g', name: "ברז ג'נבה")]);
      expect(c.search('ג\u05F3').single.sku, 'g');
      expect(c.nextLetters('ג'), contains('\u05F3'));
    });
  });

  group('nextLetters', () {
    test('only letters that continue a catalog name, finals included', () {
      final n = _cat.nextLetters('בל');
      expect(n, containsAll(['ו', 'ט', 'מ', 'ם']));
      expect(n, isNot(contains('ש')));
    });
  });

  group('pallet maths', () {
    test('phrases', () {
      expect(palletPhrase(60, 60), '= משטח מלא');
      expect(palletPhrase(120, 60), '= 2 משטחים');
      expect(palletPhrase(30, 60), '= חצי משטח');
      expect(palletPhrase(100, 60), '= משטח + 40');
      expect(palletPhrase(400, 60), '= 6 משטחים + 40');
      expect(palletPhrase(7, 60), '');
      expect(palletPhrase(10, null), '');
    });
    test('segments fill per pallet', () {
      expect(palletSegments(90, 60), [1.0, 0.5]);
      expect(palletSegments(0, 60), [0.0]);
    });
  });

  group('lots', () {
    test('a warehouse-sized pallet falls back to the package', () {
      const it = OrderItem(sku: 'f', name: 'מחבר', pallet: 8100, pack: 25);
      expect(it.lotIsPallet, isFalse);
      expect(it.lot, 25);
      expect(it.defaultQty, 25);
      expect(lotPhrase(it, 75), '= 3 אריזות');
      expect(lotPhrase(it, 30), '= אריזה + 5');
      expect(lotPhrase(it, 10), '');
    });
    test('a site pallet stays the lot', () {
      const it = OrderItem(sku: 'b', name: 'בלוק', pallet: 60, pack: 1);
      expect(it.lot, 60);
      expect(lotPhrase(it, 120), '= 2 משטחים');
    });
    test('no lot → opens on 1', () => expect(const OrderItem(sku: 'x', name: 'x').defaultQty, 1));
  });

  group('warnings', () {
    const it = OrderItem(sku: 'b', name: 'בלוק', stock: 340, usual: 60);
    test('over stock wins', () => expect(qtyWarning(it, 400), QtyWarning.overStock));
    test('3× the usual amount', () => expect(qtyWarning(it, 180), QtyWarning.unusual));
    test('normal amount passes', () => expect(qtyWarning(it, 120), isNull));
    test('unknown stock / usual never warns', () =>
        expect(qtyWarning(const OrderItem(sku: 'x', name: 'x'), 99999), isNull));
  });

  group('QtyEntry', () {
    test('first digit replaces the opening value', () {
      final e = QtyEntry(60)..digit(4);
      expect(e.value, 4);
      e.digit(5);
      expect(e.value, 45);
    });
    test('a tape/preset value is replaced by the next digit', () {
      final e = QtyEntry(60)
        ..digit(1)
        ..set(98)
        ..digit(4);
      expect(e.value, 4);
    });
    test('⌫ on a fresh value clears it', () {
      final e = QtyEntry(60)..backspace();
      expect(e.value, 0);
    });
    test('pallet mode multiplies', () {
      final e = QtyEntry(60, pallet: 60)
        ..togglePallets(true)
        ..digit(7);
      expect(e.value, 420);
    });
    test('backspace stays within the limit', () {
      final e = QtyEntry(0, pallet: 500)..togglePallets(true);
      for (var i = 0; i < 4; i++) {
        e.digit(9);
      }
      expect(e.value, kOrderMaxQty);
      e.backspace();
      expect(e.value, lessThanOrEqualTo(kOrderMaxQty));
    });
    test('endless digits never overflow to 0', () {
      final e = QtyEntry(0);
      for (var i = 0; i < 25; i++) {
        e.digit(9);
      }
      expect(e.value, 99999);
    });
    test('pallet mode is ignored without a pallet size', () {
      final e = QtyEntry(1)
        ..togglePallets(true)
        ..digit(7);
      expect(e.value, 7);
    });
  });

  test('the real app catalog adapts and is searchable', () {
    final c = appOrderCatalog();
    expect(c.items, isNotEmpty);
    final any = c.items.first;
    expect(c.search(any.name.split(' ').first), isNotEmpty);
  });
}
