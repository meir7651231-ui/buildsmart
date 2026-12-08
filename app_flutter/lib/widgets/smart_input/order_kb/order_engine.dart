// ORDER KEYBOARD — pure logic (no Flutter): catalog search with Hebrew
// final-letter folding, "which letters can come next" prediction, pallet maths
// and the quantity-entry rules the live prototype proved out
// (docs/design/order-keyboard/live/). Kept framework-free so it is unit-tested.
import 'package:meta/meta.dart';

/// Hebrew final letters fold to their base form for matching (ם≡מ …).
const Map<String, String> kHeFinals = {'ך': 'כ', 'ם': 'מ', 'ן': 'נ', 'ף': 'פ', 'ץ': 'צ'};

String normHe(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    if (c == '\u2066' || c == '\u2069') continue;
    b.write(kHeFinals[c] ?? c);
  }
  return b.toString().trim();
}

/// One orderable item as the keyboard sees it.
@immutable
class OrderItem {
  const OrderItem({
    required this.sku,
    required this.name,
    this.emoji = '📦',
    this.brand = '',
    this.price,
    this.pallet,
    this.pack,
    this.stock,
    this.usual,
  });

  final String sku;
  final String name;
  final String emoji;
  final String brand;

  /// Price per unit in ₪ (null = unknown → "מחיר בהזמנה").
  final int? price;

  /// Units per pallet (null = not sold by the pallet).
  final int? pallet;

  /// Units per package / box (null = unknown).
  final int? pack;

  /// Units in stock (null = unknown → no over-stock check).
  final int? stock;

  /// The site's usual order quantity (null = unknown).
  final int? usual;

  /// Pallets larger than this are warehouse logistics, not how a site orders
  /// (a fitting's pallet is thousands of pieces) — the package is the lot then.
  static const int maxSitePallet = 600;

  /// True when the trading lot is a pallet (else a package, or none).
  bool get lotIsPallet => pallet != null && pallet! > 0 && pallet! <= maxSitePallet;

  /// The unit people order in: a site-sized pallet, else the package.
  int? get lot => lotIsPallet ? pallet : ((pack ?? 0) > 1 ? pack : null);

  /// "משטח" / "אריזה" (singular) and plural.
  String get lotName => lotIsPallet ? 'משטח' : 'אריזה';
  String get lotPlural => lotIsPallet ? 'משטחים' : 'אריזות';

  /// The quantity the keyboard opens on: what you usually order, else one lot, else 1.
  int get defaultQty => usual ?? lot ?? 1;
}

class OrderCatalog {
  OrderCatalog(this.items);

  final List<OrderItem> items;

  /// Ranked matches: name-prefix first, then word-prefix; ties keep catalog order.
  List<OrderItem> search(String query, {int max = 3}) {
    final q = normHe(query);
    if (q.isEmpty) return const [];
    final a = <OrderItem>[], b = <OrderItem>[];
    for (final it in items) {
      final n = normHe(it.name);
      if (n.startsWith(q)) {
        a.add(it);
      } else if (n.split(RegExp(r'\s+')).any((w) => w.startsWith(q))) {
        b.add(it);
      }
      if (a.length >= max) break;
    }
    return [...a, ...b].take(max).toList();
  }

  /// Total matches (for "3 התאמות").
  int count(String query) {
    final q = normHe(query);
    if (q.isEmpty) return 0;
    var n = 0;
    for (final it in items) {
      final nn = normHe(it.name);
      if (nn.startsWith(q) || nn.split(RegExp(r'\s+')).any((w) => w.startsWith(q))) n++;
    }
    return n;
  }

  /// Letters that continue at least one catalog name (finals included, so the
  /// key a user actually sees lights up).
  Set<String> nextLetters(String query) {
    final q = normHe(query);
    final out = <String>{};
    if (q.isEmpty) return out;
    for (final it in items) {
      final n = normHe(it.name);
      for (final w in [n, ...n.split(RegExp(r'\s+'))]) {
        if (w.length > q.length && w.startsWith(q)) out.add(w[q.length]);
      }
    }
    final withFinals = {...out};
    kHeFinals.forEach((fin, base) {
      if (out.contains(base)) withFinals.add(fin);
    });
    return withFinals;
  }
}

/// The lot phrase for [it]: pallets ("= משטח מלא") or packages ("= 3 אריזות").
String lotPhrase(OrderItem it, int qty) {
  if (it.lotIsPallet) return palletPhrase(qty, it.pallet);
  final lot = it.lot;
  if (lot == null || qty <= 0) return '';
  final full = qty ~/ lot, rest = qty % lot;
  if (full == 0) return '';
  final head = full == 1 ? 'אריזה' : '$full אריזות';
  return rest == 0 ? '= $head' : '= $head + $rest';
}

/// "= משטח מלא", "= 2 משטחים + 40", "= חצי משטח" — or '' when it says nothing.
String palletPhrase(int qty, int? pallet) {
  if (pallet == null || pallet <= 0 || qty <= 0) return '';
  final full = qty ~/ pallet, rest = qty % pallet;
  if (rest == 0) return full == 1 ? '= משטח מלא' : '= $full משטחים';
  if (full == 0) return rest * 2 == pallet ? '= חצי משטח' : '';
  return '= ${full == 1 ? 'משטח' : '$full משטחים'} + $rest';
}

/// Fill fraction of each pallet slot (for the yellow stock bar).
List<double> palletSegments(int qty, int pallet) {
  if (pallet <= 0) return const [];
  final n = qty <= 0 ? 1 : (qty + pallet - 1) ~/ pallet;
  return [for (var i = 0; i < n; i++) ((qty - i * pallet) / pallet).clamp(0.0, 1.0)];
}

/// Why an add should be confirmed first (null = no reason).
enum QtyWarning { overStock, unusual }

QtyWarning? qtyWarning(OrderItem it, int qty) {
  if (it.stock != null && qty > it.stock!) return QtyWarning.overStock;
  if (it.usual != null && it.usual! > 0 && qty >= 3 * it.usual!) return QtyWarning.unusual;
  return null;
}

/// Largest quantity the keyboard accepts (keypad, tape and presets alike).
const int kOrderMaxQty = 99999;

/// Keypad / tape / preset entry for a whole-unit quantity, with the rule users
/// expect: the first digit after the field opens, after a drag or after a
/// preset REPLACES the value; ⌫ on a fresh value clears it.
class QtyEntry {
  QtyEntry(int initial, {this.pallet}) : _value = initial;

  final int? pallet;
  int _value;
  String _typed = '';
  bool fresh = true;

  /// When true, typed digits mean pallets (7 → 7 × pallet).
  bool palletMode = false;

  int get value => _value;

  void digit(int d) {
    if (!fresh && (_typed.length >= 5 || _value >= kOrderMaxQty)) return;
    _typed = (fresh ? '' : _typed) + '$d';
    fresh = false;
    final n = int.tryParse(_typed) ?? 0;
    _value = (palletMode && (pallet ?? 0) > 0 ? n * pallet! : n).clamp(0, kOrderMaxQty);
  }

  void backspace() {
    if (fresh) {
      _typed = '';
      _value = 0;
      fresh = false;
      return;
    }
    if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
    final n = int.tryParse(_typed) ?? 0;
    _value = (palletMode && (pallet ?? 0) > 0 ? n * pallet! : n).clamp(0, kOrderMaxQty);
  }

  /// A value set by the tape or a preset: the next digit starts over.
  void set(int v) {
    _value = v.clamp(0, kOrderMaxQty);
    _typed = '';
    fresh = true;
  }

  void togglePallets(bool on) {
    palletMode = on && (pallet ?? 0) > 0;
    _typed = '';
    fresh = true;
  }
}
