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
    // geresh / gershayim and their look-alikes fold to ASCII ' and "
    if (c == '\u05F3' || c == '\u2019' || c == '\u2032') {
      b.write("'");
      continue;
    }
    if (c == '\u05F4' || c == '\u2033' || c == '\u201D') {
      b.write('"');
      continue;
    }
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

/// One query's answer: top matches, total count, letters that can come next.
@immutable
class OrderLookup {
  const OrderLookup(this.top, this.count, this.next);
  final List<OrderItem> top;
  final int count;
  final Set<String> next;
  static const empty = OrderLookup([], 0, {});
}

class OrderCatalog {
  OrderCatalog(this.items)
      : _norm = [for (final it in items) normHe(it.name)],
        _words = [for (final it in items) normHe(it.name).split(RegExp(r'\s+'))];

  final List<OrderItem> items;
  final List<String> _norm;
  final List<List<String>> _words;
  String? _lastQ;
  int _lastMax = 0;
  OrderLookup _last = OrderLookup.empty;

  /// Everything the keyboard needs for [query], in ONE pass over the catalog
  /// (names are normalised once, up front); the last answer is cached.
  OrderLookup lookup(String query, {int max = 3}) {
    final q = normHe(query);
    if (q.isEmpty) return OrderLookup.empty;
    if (q == _lastQ && max == _lastMax) return _last;
    final a = <OrderItem>[], b = <OrderItem>[];
    final next = <String>{};
    var count = 0;
    for (var i = 0; i < items.length; i++) {
      final n = _norm[i];
      final whole = n.startsWith(q);
      var word = false;
      if (whole && n.length > q.length) next.add(n[q.length]);
      for (final w in _words[i]) {
        if (w.startsWith(q)) {
          word = true;
          if (w.length > q.length) next.add(w[q.length]);
        }
      }
      if (whole) {
        count++;
        if (a.length < max) a.add(items[i]);
      } else if (word) {
        count++;
        if (b.length < max) b.add(items[i]);
      }
    }
    final withFinals = {...next};
    kHeFinals.forEach((fin, base) {
      if (next.contains(base)) withFinals.add(fin);
    });
    if (next.contains("'")) withFinals.add('׳');
    if (next.contains('"')) withFinals.add('״');
    _lastQ = q;
    _lastMax = max;
    return _last = OrderLookup([...a, ...b].take(max).toList(), count, withFinals);
  }

  /// Ranked matches: name-prefix first, then word-prefix; ties keep catalog order.
  List<OrderItem> search(String query, {int max = 3}) => lookup(query, max: max).top;

  /// Total matches (for "3 התאמות").
  int count(String query) => lookup(query).count;

  /// Letters that continue at least one catalog name (finals and ׳ ״ included,
  /// so the key a user actually sees lights up).
  Set<String> nextLetters(String query) => lookup(query).next;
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
