import 'package:buildsmart/state/orders_engine.dart' show OrderLineItem;
import 'package:buildsmart/state/smart_cart.dart' show SmartCartLine;

/// The order lines captured at checkout from the smart cart.
///
/// Every cart line becomes its product line **plus one line per accessory**.
/// The order's `lines` are the ONLY thing the store's picking sheet, the
/// delivery note, the courier sheet and the invoice read — a cart line used to
/// collapse into a single product row whose `price` silently carried the
/// accessories' money, so the contractor paid for accessories nobody was ever
/// told to pick or deliver.
///
/// Money is unchanged: the sum of the returned `price`s equals the sum of
/// [SmartCartLine.total] (the server folds credit from exactly that sum —
/// `functions/src/creditCore.ts` `orderSum`).
List<OrderLineItem> orderLinesFromCart(Iterable<SmartCartLine> cart) {
  final out = <OrderLineItem>[];
  for (final l in cart) {
    out.add(
      OrderLineItem(
        name: l.productName,
        emoji: l.productEmoji,
        qty: l.productQty,
        price: l.brandPrice * l.productQty,
        // #86 — the real unit price (accessories excluded).
        unitPrice: l.brandPrice,
      ),
    );
    for (final a in l.accessories) {
      if (a.qty <= 0) continue;
      out.add(
        OrderLineItem(
          name: a.name,
          emoji: a.emoji,
          qty: a.qty,
          price: a.price * a.qty,
          unitPrice: a.price,
        ),
      );
    }
  }
  return out;
}
