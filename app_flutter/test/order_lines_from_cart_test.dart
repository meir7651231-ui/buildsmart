// Regression (nightly 2026-12-17): checkout collapsed a cart line into ONE
// order line — the product — whose `price` silently carried the accessories'
// money. `Order.lines` is all the store's picking sheet, the delivery note and
// the invoice read, so paid accessories were never picked or delivered.
import 'package:buildsmart/logic/delivery_note.dart';
import 'package:buildsmart/logic/invoice.dart';
import 'package:buildsmart/logic/order_lines_from_cart.dart';
import 'package:buildsmart/state/orders_engine.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter_test/flutter_test.dart';

SmartCartLine _line({
  String name = 'ברז לכיור',
  int brandPrice = 280,
  int qty = 2,
  List<SmartCartAcc> accessories = const [],
}) =>
    SmartCartLine(
      productKey: 'k:$name',
      productName: name,
      productEmoji: '🚰',
      brandName: 'מותג',
      brandPrice: brandPrice,
      productQty: qty,
      accessories: accessories,
    );

const _teflon = SmartCartAcc(name: 'סרט טפלון', emoji: '🧻', price: 12, qty: 3);
const _hose =
    SmartCartAcc(name: 'צינור גמיש', emoji: '🪢', price: 35, qty: 2);

void main() {
  test('every accessory becomes its own order line', () {
    final lines = orderLinesFromCart([
      _line(accessories: const [_teflon, _hose]),
    ]);
    expect(lines.map((l) => l.name), ['ברז לכיור', 'סרט טפלון', 'צינור גמיש']);
    expect(lines.map((l) => l.qty), [2, 3, 2]);
    expect(lines.map((l) => l.price), [560, 36, 70]);
    expect(lines.map((l) => l.unitPrice), [280, 12, 35]);
  });

  test('money is unchanged: Σ line.price == Σ SmartCartLine.total', () {
    final cart = [
      _line(accessories: const [_teflon, _hose]),
      _line(name: 'מחסום', brandPrice: 95, qty: 7),
      _line(name: 'אסלה', brandPrice: 0, qty: 1, accessories: const [_teflon]),
    ];
    final lines = orderLinesFromCart(cart);
    expect(
      lines.fold<int>(0, (s, l) => s + l.price),
      cart.fold<int>(0, (s, l) => s + l.total),
    );
  });

  test('a line without accessories is one line, exactly as before', () {
    final l = orderLinesFromCart([_line()]).single;
    expect(l.toJson(), {
      'name': 'ברז לכיור',
      'emoji': '🚰',
      'qty': 2,
      'price': 560,
      'unitPrice': 280,
    });
  });

  test('a zero-quantity accessory is not an order line', () {
    final lines = orderLinesFromCart([
      _line(accessories: const [
        SmartCartAcc(name: 'אטם', emoji: '⭕', price: 4, qty: 0),
      ]),
    ]);
    expect(lines, hasLength(1));
  });

  test('the delivery note and the invoice now list the accessories', () {
    final order = Order(
      id: 'BS-1',
      who: 'אבי',
      site: '',
      items: 2,
      sum: 666,
      stage: 'new',
      lines: orderLinesFromCart([
        _line(accessories: const [_teflon, _hose]),
      ]),
    );
    final note = buildDeliveryNoteRows(order).map((r) => r.label).join('|');
    expect(note, contains('סרט טפלון'));
    expect(note, contains('צינור גמיש'));
    final invoice = buildInvoiceRows(order).map((r) => r.label).join('|');
    expect(invoice, contains('סרט טפלון × 3'));
    expect(invoice, contains('צינור גמיש × 2'));
  });
}
