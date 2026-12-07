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

  // `u-` is a unary minus (same precedence as binary minus, kept distinct so a
  // following `%` is not read as "percent of the left subtotal").
  static const _ops = {'+': 1, '-': 1, '−': 1, 'u-': 1, '×': 2, '*': 2, '÷': 2, '/': 2};

  /// Evaluates a typed expression (`12×32.90`, `100+18%`, `-5+2`,
  /// `(2+3)×4`). Returns null when [expr] is not an expression (a plain
  /// number, text, or malformed input). Never throws, never uses eval.
  /// Calculator `%` semantics: after `+`/`−`, `b%` is b% of the LEFT
  /// SUBTOTAL (`100+18%` = 118, `100+10%+10%` = 121, `(100+50)+10%` = 165,
  /// `100+18%×2` = 236); after `×`/`÷` (or alone) it is b/100 (`50×10%` = 5).
  static double? calc(String expr) {
    var s = expr.replaceAll(RegExp(r'[₪\s,]'), '');
    s = s.replaceAllMapped(
        RegExp('[${kFractions.keys.join()}]'), (m) => '+${kFractions[m[0]]}');
    if (s.startsWith('+')) s = s.substring(1);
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
        // `%` must follow a number or a closing bracket.
        if (prev == null || !(prev == ')' || RegExp(r'^[\d.]').hasMatch(prev))) {
          return null;
        }
        // After a binary +/− the pending operator is the lowest-precedence one
        // at this bracket level, so everything left of it is already the left
        // subtotal on [out]: emit a ± a×b/100 in its place.
        if (op.isNotEmpty && (op.last == '+' || op.last == '-' || op.last == '−')) {
          out.add(op.removeLast() == '+' ? 'p+' : 'p-');
        } else {
          out.add('%');
        }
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
        final o = unary ? 'u-' : t;
        while (op.isNotEmpty &&
            op.last != '(' &&
            (_ops[op.last] ?? 0) >= (_ops[o] ?? 0)) {
          out.add(op.removeLast());
        }
        op.add(o);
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
      if (x == '%') {
        if (st.isEmpty) return null;
        st.add(st.removeLast() / 100);
        continue;
      }
      if (st.length < 2) return null;
      final b = st.removeLast(), a = st.removeLast();
      st.add(switch (x) {
        '+' => a + b,
        'p+' => a + a * b / 100,
        'p-' => a - a * b / 100,
        '-' || '−' || 'u-' => a - b,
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
    // The whole-number group may not end right before a digit or `/`, so
    // `15/16"` is 15/16 and never backtracks into `1` + `5/16`.
    final m = RegExp(r'^(\d+(?:\.\d+)?(?![\d/]))?\s*(?:(\d+)/(\d+)|([½¼¾⅛⅜⅝⅞]))?\s*(″|"|אינץ׳|מ״מ|ממ|ס״מ|מ׳|מ)?$')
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

  /// Israeli phone formatting while typing: mobiles 05X-XXX-XXXX and 07X
  /// numbers 07X-XXX-XXXX, landlines 0X-XXX-XXXX. A leading 972 / +972 is
  /// normalised to 0. Other numbers (1-800, 1-700…) pass through as digits.
  /// Non-digits are dropped; length is capped.
  static String formatPhone(String input) {
    var d = input.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('972')) {
      final rest = d.substring(3);
      d = rest.startsWith('0') ? rest : '0$rest';
    }
    if (RegExp(r'^0[57]').hasMatch(d)) {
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
  /// Rounds half-up in agorot (the epsilon absorbs binary halves such as
  /// 1.485 stored as 1.48499…). Huge / non-finite values fall back to a plain
  /// string instead of crashing on toStringAsFixed's exponent form.
  static String nis(double v) {
    final neg = v < 0;
    if (!v.isFinite || v.abs() >= 1e15) return '${neg ? '-' : ''}₪${v.abs()}';
    final cents = (v.abs() * 100 + 1e-6).round();
    final int = '${cents ~/ 100}'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return '${neg ? '-' : ''}₪$int.${'${cents % 100}'.padLeft(2, '0')}';
  }

  /// A number for display: no trailing zeros, up to 2 decimals, separators.
  static String number(double v) {
    if (!v.isFinite || v.abs() >= 1e15) return '$v';
    final s = v == v.roundToDouble()
        ? v.toStringAsFixed(0)
        : v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
    final p = s.split('.');
    final i = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return p.length > 1 ? '$i.${p[1]}' : i;
  }

  /// VAT rate used by the price layout's preview (Israel, 2026: 18%).
  static const double vat = 0.18;
}

/// Wraps every numeric run (digits, ₪, operators, inch marks, fractions) in a
/// Unicode LEFT-TO-RIGHT ISOLATE so mixed Hebrew/number lines keep `50.8 × 101.6`
/// in reading order inside an RTL paragraph. A leading sign (`-5`, `±1/8"`)
/// and a leading fraction glyph (`¾"`) stay inside the isolate.
String isolateNumbers(String s) => s.replaceAllMapped(
    RegExp(r'[-−±+×]?[0-9₪(½¼¾][0-9.,×\s"/½¼¾+\-−÷%()₪]*[0-9"½¼¾%)]|[-−±+×]?[0-9½¼¾]'),
    (m) => '\u2066${m[0]}\u2069');

/// True when [s] contains a Hebrew letter (drives per-label text direction).
bool hasHebrew(String s) => RegExp('[\u0590-\u05FF]').hasMatch(s);
