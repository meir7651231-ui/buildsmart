// MONSTER KEYBOARD — pure engine (no Flutter widgets): field kinds, the safe
// calculator, length parsing / inch↔mm conversion, phone formatting, ₪ format.
// Everything here is deterministic and unit-tested (test/smart_input/monster/).
import 'package:flutter/services.dart' show TextInputType;

/// What the focused field expects. Drives which layout the keyboard opens on.
enum MonsterField {
  /// Free text (Hebrew first, English + symbols one tap away).
  text,

  /// Lengths / dimensions: fractions, inch/mm/cm/m units, `×` between sides.
  measure,

  /// Quantities: big stepper, quick adds, inline maths.
  qty,

  /// Money: ₪, VAT preview, `%`, inline maths.
  price,

  /// Israeli phone numbers, auto-formatted 05X-XXX-XXXX.
  phone;

  /// Best guess from the platform [TextInputType] a field declares.
  /// `number` with decimals → [price], plain `number` → [qty], `phone` →
  /// [phone]; everything else is [text]. A mount can always override.
  static MonsterField fromInputType(TextInputType? t) {
    if (t == null) return MonsterField.text;
    if (t.index == TextInputType.phone.index) return MonsterField.phone;
    if (t.index == TextInputType.number.index) {
      return (t.decimal ?? false) ? MonsterField.price : MonsterField.qty;
    }
    return MonsterField.text;
  }

  /// Hebrew label for the mode bar / semantics.
  String get label => switch (this) {
        MonsterField.text => 'אותיות',
        MonsterField.measure => 'מידה',
        MonsterField.qty => 'כמות',
        MonsterField.price => 'מחיר',
        MonsterField.phone => 'טלפון',
      };
}

/// Unicode vulgar fractions the measure layout types directly.
const Map<String, double> kFractions = {
  '½': .5, '¼': .25, '¾': .75, '⅛': .125, '⅜': .375, '⅝': .625, '⅞': .875,
};

/// Calculator, lengths, phone and money helpers.
class MonsterMath {
  MonsterMath._();

  static const _ops = {'+': 1, '-': 1, '−': 1, '×': 2, '*': 2, '÷': 2, '/': 2};

  /// Evaluates a typed expression (`12×32.90`, `100+18%`, `-5+2`,
  /// `(2+3)×4`). Returns null when [expr] is not an expression (a plain
  /// number, text, or malformed input). Never throws, never uses eval.
  /// `a+b%` means a × (1 + b/100) — calculator semantics, not a + b/100.
  static double? calc(String expr) {
    var s = expr.replaceAll(RegExp(r'[₪\s,]'), '');
    s = s.replaceAllMapped(
        RegExp('[${kFractions.keys.join()}]'), (m) => '+${kFractions[m[0]]}');
    if (s.startsWith('+')) s = s.substring(1);
    s = s.replaceAllMapped(
        RegExp(r'(\d+(?:\.\d+)?)([+\-−])(\d+(?:\.\d+)?)%'),
        (m) => '${m[1]}×(1${m[2] == '+' ? '+' : '-'}${m[3]}÷100)');
    final body = s.startsWith('-') ? s.substring(1) : s;
    if (!RegExp(r'[+\-−×÷*/]').hasMatch(body)) return null;
    final tokens = RegExp(r'(\d+\.?\d*|\.\d+|[+\-−×÷*/%()])')
        .allMatches(s)
        .map((m) => m[0]!)
        .toList();
    if (tokens.join() != s) return null;
    final out = <Object>[];
    final op = <String>[];
    String? prev;
    for (final t in tokens) {
      final isNum = RegExp(r'^[\d.]').hasMatch(t);
      if (isNum) {
        final v = double.tryParse(t);
        if (v == null) return null;
        out.add(v);
      } else if (t == '%') {
        if (out.isEmpty || out.last is! double) return null;
        out.add((out.removeLast() as double) / 100);
      } else if (t == '(') {
        op.add(t);
      } else if (t == ')') {
        while (op.isNotEmpty && op.last != '(') {
          out.add(op.removeLast());
        }
        if (op.isEmpty) return null;
        op.removeLast();
      } else {
        final unary = (prev == null || RegExp(r'^[+\-−×÷*/(]$').hasMatch(prev)) &&
            (t == '-' || t == '−');
        if (unary) out.add(0.0);
        while (op.isNotEmpty &&
            op.last != '(' &&
            (_ops[op.last] ?? 0) >= (_ops[t] ?? 0)) {
          out.add(op.removeLast());
        }
        op.add(t);
      }
      prev = t;
    }
    while (op.isNotEmpty) {
      final o = op.removeLast();
      if (o == '(') return null;
      out.add(o);
    }
    final st = <double>[];
    for (final x in out) {
      if (x is double) {
        st.add(x);
        continue;
      }
      if (st.length < 2) return null;
      final b = st.removeLast(), a = st.removeLast();
      st.add(switch (x) {
        '+' => a + b,
        '-' || '−' => a - b,
        '×' || '*' => a * b,
        _ => a / b,
      });
    }
    if (st.length != 1 || !st.single.isFinite) return null;
    return (st.single * 1e6).roundToDouble() / 1e6;
  }

  /// Parses one length: `2″`, `3/4″`, `1 1/2″`, `¾″`, `16 מ״מ`, `1.2 מ׳`.
  /// Returns millimetres (+ inches when the input was in inches); null when
  /// it is not a length. A bare number is read as millimetres.
  static ({double mm, double? inch})? parseLength(String s) {
    final m = RegExp(r'^(\d+(?:\.\d+)?)?\s*(?:(\d+)/(\d+)|([½¼¾⅛⅜⅝⅞]))?\s*(″|"|אינץ׳|מ״מ|ממ|ס״מ|מ׳|מ)?$')
        .firstMatch(s.trim());
    if (m == null || (m[1] == null && m[2] == null && m[4] == null)) return null;
    if (m[3] != null && int.parse(m[3]!) == 0) return null;
    final v = (double.tryParse(m[1] ?? '') ?? 0) +
        (m[2] != null ? int.parse(m[2]!) / int.parse(m[3]!) : 0) +
        (m[4] != null ? kFractions[m[4]]! : 0);
    final u = m[5] ?? '';
    if (u == '″' || u == '"' || u == 'אינץ׳') return (mm: v * 25.4, inch: v);
    if (u == 'ס״מ') return (mm: v * 10, inch: null);
    if (u == 'מ׳' || u == 'מ') return (mm: v * 1000, inch: null);
    return (mm: v, inch: null);
  }

  /// Formats inches to the nearest 1/16: `1 ½"`, `5/8"` (ASCII inch mark —
  /// the app font has no ″ / ⅛ glyphs).
  static String formatInch(double inch) {
    var w = (inch + 1e-9).floor();
    var e = ((inch - w) * 16).round();
    if (e == 16) {
      w += 1;
      e = 0;
    }
    if (e == 0) return '$w"';
    var n = e, d = 16;
    while (n.isEven) {
      n ~/= 2;
      d ~/= 2;
    }
    // Only ½ ¼ ¾ have glyphs in the app font (Heebo); eighths stay ASCII.
    const g = {'1/2': '½', '1/4': '¼', '3/4': '¾'};
    final f = g['$n/$d'] ?? '$n/$d';
    return w == 0 ? '$f"' : '$w $f"';
  }

  /// The live conversion shown above the keys for a measure field: inches →
  /// millimetres, metric → nearest inch fraction. `2"×4"` → `50.8 × 101.6 מ״מ`.
  static String? measureInfo(String v) {
    if (v.trim().isEmpty) return null;
    final parts = v.split('×').map(parseLength).toList();
    if (parts.any((p) => p == null)) return null;
    final anyInch = parts.any((p) => p!.inch != null);
    String r(double n) {
      final x = (n * 10 + 1e-9).roundToDouble() / 10;
      return x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(1);
    }

    return anyInch
        ? '${parts.map((p) => r(p!.mm)).join(' × ')} מ״מ'
        : parts.map((p) => formatInch(p!.mm / 25.4)).join(' × ');
  }

  /// Israeli phone formatting while typing: mobiles 05X-XXX-XXXX, landlines
  /// 0X-XXX-XXXX. Non-digits are dropped; length is capped.
  static String formatPhone(String input) {
    final d = input.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('05')) {
      final b = StringBuffer(d.substring(0, d.length.clamp(0, 3)));
      if (d.length > 3) b.write('-${d.substring(3, d.length.clamp(3, 6))}');
      if (d.length > 6) b.write('-${d.substring(6, d.length.clamp(6, 10))}');
      return b.toString();
    }
    if (RegExp(r'^0[2-9]').hasMatch(d)) {
      final b = StringBuffer(d.substring(0, 2));
      if (d.length > 2) b.write('-${d.substring(2, d.length.clamp(2, 5))}');
      if (d.length > 5) b.write('-${d.substring(5, d.length.clamp(5, 9))}');
      return b.toString();
    }
    return d.length > 10 ? d.substring(0, 10) : d;
  }

  /// `₪1,234.50` — two decimals, thousands separators.
  static String nis(double v) {
    final neg = v < 0;
    final parts = v.abs().toStringAsFixed(2).split('.');
    final int = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return '${neg ? '-' : ''}₪$int.${parts[1]}';
  }

  /// A number for display: no trailing `.0`, up to 2 decimals, separators.
  static String number(double v) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');
    final p = s.split('.');
    final i = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return p.length > 1 ? '$i.${p[1]}' : i;
  }

  /// VAT rate used by the price layout's preview (Israel, 2026: 18%).
  static const double vat = 0.18;
}

/// Wraps every numeric run (digits, ₪, operators, inch marks, fractions) in a
/// Unicode LEFT-TO-RIGHT ISOLATE so mixed Hebrew/number lines keep `50.8 × 101.6`
/// in reading order inside an RTL paragraph.
String isolateNumbers(String s) => s.replaceAllMapped(
    RegExp(r'[0-9₪(][0-9.,×\s"/½¼¾+\-−÷%()₪]*[0-9"½¼¾%)]|[0-9]'),
    (m) => '\u2066${m[0]}\u2069');

/// True when [s] contains a Hebrew letter (drives per-label text direction).
bool hasHebrew(String s) => RegExp('[\u0590-\u05FF]').hasMatch(s);
