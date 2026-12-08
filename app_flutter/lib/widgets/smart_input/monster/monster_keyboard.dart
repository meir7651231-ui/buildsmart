// MONSTER KEYBOARD — the construction-site keyboard (behind `MONSTER_KB`).
//
// One widget, five layouts chosen by the field kind (text · measure · qty ·
// price · phone), a live result bar (inline maths, inch↔mm, VAT), catalog
// completions, and three site modes: gloves (taller keys, gap-absorbing hit
// targets), one-hand (narrow + side rail), sun (pure black/white, 2px edges).
//
// RTL rules baked in (the three bugs of the legacy keyboard):
//  • the action arrow points LEFT (Hebrew "forward"), the delete glyph is
//    mirrored to erase toward the right edge;
//  • every label is single-line + scaled-down, never wrapped or clipped;
//  • long-press hints are 12px in a ≥ 4.5:1 colour, not 45%-alpha 10px.
// Row geometry stays LTR (digits 1→0, QWERTY-like positions) like every
// Hebrew keyboard; text inside chips/result bar is bidi-isolated.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'monster_engine.dart';
import 'monster_palette.dart';

/// Hebrew rows (SI-1452 positions, phone-style: no `/`, the geresh first).
const List<List<String>> kMonsterHebrewRows = [
  ['׳', 'ק', 'ר', 'א', 'ט', 'ו', 'ן', 'ם', 'פ'],
  ['ש', 'ד', 'ג', 'כ', 'ע', 'י', 'ח', 'ל', 'ך', 'ף'],
  ['ז', 'ס', 'ב', 'ה', 'נ', 'מ', 'צ', 'ת', 'ץ'],
];
const List<List<String>> kMonsterEnglishRows = [
  ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
  ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
  ['z', 'x', 'c', 'v', 'b', 'n', 'm'],
];
const List<List<String>> kMonsterSymbolRows = [
  ['-', '/', ':', ';', '(', ')', '₪', '&', '@', '"'],
  ['.', ',', '?', '!', '׳', '״', '%', '×', '+', '='],
];

/// Long-press alternates (final letters, geresh/gershayim, dashes, quotes).
const Map<String, List<String>> kMonsterAlts = {
  'כ': ['ך'], 'מ': ['ם'], 'נ': ['ן'], 'פ': ['ף'], 'צ': ['ץ'],
  '׳': ['״', '"', "'"], '-': ['–', '—', '־'], '.': ['…', '·'],
  '"': ['״', "'"], '0': ['°'], '/': ['⁄'],
};

/// Sizes for the current site mode.
@immutable
class MonsterMetrics {
  const MonsterMetrics({required this.keyH, required this.gap, required this.font, required this.chipH});
  final double keyH, gap, font, chipH;
  static const normal = MonsterMetrics(keyH: 44, gap: 6, font: 21, chipH: 36);
  static const glove = MonsterMetrics(keyH: 58, gap: 7, font: 25, chipH: 44);

  /// The fixed height of the key area — identical in every layout, so the
  /// keyboard never jumps when the mode changes.
  double get keysHeight => 5 * keyH + 4 * gap;
}

/// The construction-site keyboard. Edits [controller] at the caret.
class MonsterKeyboard extends StatefulWidget {
  const MonsterKeyboard({
    super.key,
    required this.controller,
    required this.onSubmit,
    this.kind = MonsterField.text,
    this.suggestions = const <String>[],
    this.onMic,
    this.onScan,
    this.dark,
    this.initialGlove = false,
    this.initialOneHand = false,
    this.initialSun = false,
    this.sound = true,
    this.haptics = true,
  });

  final TextEditingController controller;

  /// The action key (send / confirm / next).
  final VoidCallback onSubmit;

  /// Layout the keyboard opens on (the user can switch from the mode bar).
  final MonsterField kind;

  /// Catalog names offered as completions in text mode (filtered by word
  /// prefix as you type). Numeric modes have their own presets.
  final List<String> suggestions;

  /// Optional voice / barcode hooks — their keys only exist when provided.
  final VoidCallback? onMic, onScan;

  /// Force a brightness (tests/goldens); null follows the ambient theme.
  final bool? dark;
  final bool initialGlove, initialOneHand, initialSun, sound, haptics;

  @override
  State<MonsterKeyboard> createState() => MonsterKeyboardState();
}

/// Public so tests can read/drive the mode without hunting widgets.
class MonsterKeyboardState extends State<MonsterKeyboard> {
  late MonsterField _mode = widget.kind;

  /// The current layout. Switching it stops a running delete-repeat.
  MonsterField get mode => _mode;
  set mode(MonsterField k) {
    if (k != _mode) _stopRepeat();
    _mode = k;
  }

  String layer = 'he'; // he · en · sym
  bool shift = false;
  late bool glove = widget.initialGlove;
  late bool oneHand = widget.initialOneHand;
  late bool sun = widget.initialSun;
  bool railLeft = true;

  /// VAT preview toggle (price layout). Preview only — `=`/submit applies it.
  bool vat = false;

  /// True right after `=`/submit wrote a VAT-inclusive price into the field
  /// (the bar then reads "… כולל מע״מ"). Any edit clears it.
  bool vatApplied = false;

  /// Test/golden hook: mutate public state and rebuild.
  @visibleForTesting
  void update(VoidCallback fn) => setState(fn);

  /// Alternates offered after a long-press (shown in the result bar).
  List<String>? alts;
  Timer? _repeat;
  late String _lastText = widget.controller.text;

  void _stopRepeat() {
    _repeat?.cancel();
    _repeat = null;
  }

  /// Minimum hit-area side for chips / toggles / tabs (≥ 48dp, 56 with gloves).
  double get _hit => glove ? 56.0 : 48.0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(MonsterKeyboard old) {
    super.didUpdateWidget(old);
    final controllerChanged = old.controller != widget.controller;
    if (controllerChanged) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
      _lastText = widget.controller.text;
    }
    if (controllerChanged || old.kind != widget.kind) {
      // Focus moved to another field: open on its kind and drop every
      // per-field leftover (picker, shift, layer, VAT, a running repeat).
      _stopRepeat();
      mode = widget.kind;
      alts = null;
      shift = false;
      layer = 'he';
      vat = false;
      vatApplied = false;
    }
  }

  @override
  void dispose() {
    _stopRepeat();
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    if (!mounted) return;
    final t = widget.controller.text;
    if (t != _lastText) {
      _lastText = t;
      vatApplied = false; // any edit clears the "כולל מע״מ" state
    }
    // The controller may be changed while another widget is building (e.g. a
    // parent setting `controller.text` in didUpdateWidget) — defer then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  String get text => widget.controller.text;

  /// The caret/selection clamped into the current text (a stale selection
  /// past the end must never throw).
  static TextSelection _sel(TextEditingValue v) {
    final len = v.text.length;
    if (!v.selection.isValid) return TextSelection.collapsed(offset: len);
    final a = v.selection.start.clamp(0, len), b = v.selection.end.clamp(0, len);
    return a == b ? TextSelection.collapsed(offset: a) : TextSelection(baseOffset: a, extentOffset: b);
  }

  /// Phone formatting only applies while the field holds a phone-like value;
  /// any other text is edited at the caret like a normal field.
  bool get _phoneLike => RegExp(r'^[\d\- +]*$').hasMatch(text);

  // ───────────────────────── editing ─────────────────────────
  void _feedback({bool strong = false}) {
    if (widget.haptics) {
      strong ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
    }
    if (widget.sound) SystemSound.play(SystemSoundType.click);
  }

  /// Inserts [s] at the caret (replacing a selection).
  void insert(String s) {
    if (mode == MonsterField.phone && _phoneLike) {
      setText(MonsterMath.formatPhone(text + s));
      return;
    }
    if (mode == MonsterField.qty && text == '0' && RegExp(r'^\d$').hasMatch(s)) {
      setText(s);
      return;
    }
    final v = widget.controller.value;
    final sel = _sel(v);
    final t = v.text.replaceRange(sel.start, sel.end, s);
    widget.controller.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: sel.start + s.length),
    );
    if (shift) setState(() => shift = false);
  }

  /// Deletes one grapheme before the caret (or the selection).
  void backspace() {
    if (mode == MonsterField.phone && _phoneLike) {
      final d = text.replaceAll(RegExp(r'\D'), '');
      setText(MonsterMath.formatPhone(d.isEmpty ? '' : d.substring(0, d.length - 1)));
      return;
    }
    final v = widget.controller.value;
    final sel = _sel(v);
    if (!sel.isCollapsed) {
      widget.controller.value = TextEditingValue(
          text: v.text.replaceRange(sel.start, sel.end, ''),
          selection: TextSelection.collapsed(offset: sel.start));
      return;
    }
    if (sel.start == 0) return;
    final before = v.text.substring(0, sel.start).characters.skipLast(1).toString();
    widget.controller.value = TextEditingValue(
      text: before + v.text.substring(sel.start),
      selection: TextSelection.collapsed(offset: before.length),
    );
  }

  /// Replaces the whole value (results, presets, steps, completions).
  void setText(String s) => widget.controller.value =
      TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));

  /// The value a price/qty field stands for: the calculation, else the plain
  /// number; null when neither (or not finite).
  double? get _base {
    final t = text.trim();
    final b = MonsterMath.calc(t) ?? double.tryParse(t);
    return b != null && b.isFinite ? b : null;
  }

  /// `=`: commit the calculation in place. In price mode with the VAT toggle
  /// on, commits base × (1 + VAT) once and turns the toggle off.
  void equals() {
    if (mode == MonsterField.price) {
      final b = _base;
      if (b == null) return;
      if (vat) {
        setText((b * (1 + MonsterMath.vat)).toStringAsFixed(2));
        setState(() {
          vat = false;
          vatApplied = true;
        });
        return;
      }
      if (MonsterMath.calc(text.trim()) == null) return; // plain number: keep it as typed
      setText(b.toStringAsFixed(2));
      return;
    }
    final c = MonsterMath.calc(text);
    if (c == null || !c.isFinite) return;
    setText(_plain(c));
  }

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  void step(double by) {
    final cur = MonsterMath.calc(text) ?? double.tryParse(text) ?? 0;
    final n = cur + by;
    if (!n.isFinite) return; // e.g. a 400-digit number — never write "Infinity"
    setText(_plain(n < 0 ? 0 : (n * 100).roundToDouble() / 100));
  }

  void submit() {
    // Only qty and price commit their maths — a measure like `20×110` is two
    // sides, not a product.
    if (mode == MonsterField.qty || mode == MonsterField.price) equals();
    _feedback(strong: true);
    widget.onSubmit();
  }

  // ───────────────────────── derived ─────────────────────────
  /// The result bar line, or null for the per-mode hint.
  String? get result {
    final t = text.trim();
    if (t.isEmpty) return null;
    if (mode == MonsterField.price) {
      final b = _base;
      if (b == null) return null;
      if (vat) {
        return '${MonsterMath.nis(b)} + מע״מ ${MonsterMath.nis(b * MonsterMath.vat)} = ${MonsterMath.nis(b * (1 + MonsterMath.vat))}';
      }
      if (vatApplied) return '${MonsterMath.nis(b)} כולל מע״מ';
      return MonsterMath.calc(t) != null ? '= ${MonsterMath.nis(b)}' : '${MonsterMath.nis(b)} לפני מע״מ';
    }
    if (mode == MonsterField.qty) {
      final c = MonsterMath.calc(t);
      if (c != null) return '= ${MonsterMath.number(c)}';
    }
    if (mode == MonsterField.measure) {
      final m = MonsterMath.measureInfo(t);
      return m == null ? null : '~ $m';
    }
    return null;
  }

  /// Whether the result line repeats the typed input (maths / conversions),
  /// vs. a price breakdown that already contains it.
  bool get _showsInput =>
      mode == MonsterField.measure ||
      (MonsterMath.calc(text.trim()) != null && !(mode == MonsterField.price && vat));

  String get hint => switch (mode) {
        MonsterField.text => 'הקלד או בחר מהקטלוג',
        MonsterField.measure => 'מידה: 2"×4" · ¾" · 16 מ״מ',
        MonsterField.qty => 'כמות · אפשר לחשב: 12×5',
        MonsterField.price => 'מחיר · אפשר לחשב: 32.90×12',
        MonsterField.phone => 'טלפון: 05X-XXX-XXXX',
      };

  /// Completions for the strip: (label, value-to-insert).
  List<(String, String)> get completions {
    switch (mode) {
      case MonsterField.text:
        final q = text.trim().toLowerCase();
        if (q.isEmpty) return widget.suggestions.take(4).map((s) => (s, s)).toList();
        final words = q.split(RegExp(r'\s+'));
        final scored = <(int, String)>[];
        for (final s in widget.suggestions) {
          final n = s.toLowerCase();
          final ws = n.split(RegExp(r'\s+'));
          var sc = 0;
          for (final w in words) {
            if (ws.any((x) => x.startsWith(w))) {
              sc += 2;
            } else if (n.contains(w)) {
              sc += 1;
            }
          }
          if (sc > 0) scored.add((sc, s));
        }
        scored.sort((a, b) => b.$1.compareTo(a.$1));
        return scored.take(6).map((e) => (e.$2, e.$2)).toList();
      case MonsterField.measure:
        return const ['½"', '¾"', '1"', '2"×4"', '16 מ״מ', '20 מ״מ', '110 מ״מ'].map((s) => (s, s)).toList();
      case MonsterField.qty:
        return const [('+5', '+5'), ('+12', '+12'), ('+25', '+25'), ('+60 משטח', '+60'), ('×2', '×2')];
      case MonsterField.price:
        return const [];
      case MonsterField.phone:
        return const ['050', '052', '053', '054', '055', '058', '02', '03', '04', '08', '09']
            .map((p) => (p, p))
            .toList();
    }
  }

  void _pickCompletion(String v) {
    _feedback();
    switch (mode) {
      case MonsterField.qty:
        final base = MonsterMath.calc(text) ?? double.tryParse(text) ?? 0;
        final n = v.startsWith('×') ? base * double.parse(v.substring(1)) : base + double.parse(v.substring(1));
        if (!n.isFinite) return; // never write "Infinity" into the field
        setText(_plain(n));
      case MonsterField.phone:
        setText(MonsterMath.formatPhone(v));
      default:
        setText(v);
    }
  }

  // ───────────────────────── build ─────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark = widget.dark ?? Theme.of(context).brightness == Brightness.dark;
    final p = MonsterPalette.of(dark: isDark, sun: sun);
    final m = glove ? MonsterMetrics.glove : MonsterMetrics.normal;
    final keys = SizedBox(
      height: m.keysHeight,
      child: switch (mode) {
        MonsterField.text => layer == 'sym' ? _symbols(p, m) : _letters(p, m),
        MonsterField.measure => _measure(p, m),
        MonsterField.qty => _qty(p, m),
        MonsterField.price => _price(p, m),
        MonsterField.phone => _phone(p, m),
      },
    );
    return Semantics(
      container: true,
      label: 'מקלדת BuildSmart · ${mode.label}',
      child: Directionality(
        // Key geometry is LTR like every Hebrew keyboard; labels inside are
        // single glyphs or bidi-isolated strings.
        textDirection: TextDirection.ltr,
        child: Container(
          color: p.bg,
          padding: EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _resultBar(p),
              _strip(p, m),
              _modeBar(p, m),
              SizedBox(height: m.gap),
              if (!oneHand)
                keys
              else
                Row(
                  textDirection: railLeft ? TextDirection.ltr : TextDirection.rtl,
                  children: [
                    SizedBox(width: 52, height: m.keysHeight, child: _rail(p, m)),
                    SizedBox(width: m.gap),
                    Expanded(child: keys),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultBar(MonsterPalette p) {
    final a = alts;
    if (a != null) {
      return SizedBox(
        height: _hit,
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 64),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('בחר:',
                    maxLines: 1,
                    style: TextStyle(color: p.sub, fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(width: 8),
            // Scrolls instead of overflowing at large text scales.
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true, // RTL: the first alternate sits next to "בחר:"
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.rtl,
                  children: [
                    for (final x in a)
                      _Chip(
                          key: ValueKey('alt-$x'),
                          label: x,
                          p: p,
                          on: true,
                          height: 36,
                          fontSize: 22,
                          hit: _hit,
                          margin: const EdgeInsets.only(left: 6),
                          onTap: () {
                            insert(x);
                            setState(() => alts = null);
                          }),
                  ],
                ),
              ),
            ),
            _Chip(label: 'ביטול', p: p, height: 36, hit: _hit, onTap: () => setState(() => alts = null)),
          ],
        ),
      );
    }
    final r = result;
    return SizedBox(
      height: 30,
      child: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            r == null ? isolateNumbers(hint) : isolateNumbers(_showsInput ? '${text.trim()}  $r' : r),
            key: const ValueKey('monster-result'),
            textDirection: TextDirection.rtl,
            maxLines: 1,
            style: TextStyle(
              color: r == null ? p.sub : p.accent,
              fontSize: r == null ? 14 : 17,
              fontWeight: r == null ? FontWeight.w500 : FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _strip(MonsterPalette p, MonsterMetrics m) => SizedBox(
        height: _hit,
        child: Row(children: [_toggles(p), const SizedBox(width: 2), Expanded(child: _completionsRow(p))]),
      );

  Widget _completionsRow(MonsterPalette p) {
    final c = completions;
    // Gaps between chips are margins INSIDE each chip's hit area (no dead zones).
    const gap = EdgeInsets.symmetric(horizontal: 3);
    return SizedBox(
      height: _hit,
      child: c.isEmpty && mode == MonsterField.price
          ? Row(textDirection: TextDirection.rtl, children: [
              Flexible(
                child: _Chip(
                    label: '+ מע״מ 18%',
                    p: p,
                    on: vat,
                    toggled: vat,
                    height: 38,
                    hit: _hit,
                    margin: gap,
                    semantics: 'הצג מחיר כולל מע״מ',
                    onTap: () => setState(() => vat = !vat)),
              ),
              Flexible(child: _Chip(label: 'הנחה %', p: p, height: 38, hit: _hit, margin: gap, onTap: () => insert('−'))),
              Flexible(child: _Chip(label: '× כמות', p: p, height: 38, hit: _hit, margin: gap, onTap: () => insert('×'))),
            ])
          : ListView.builder(
              key: const ValueKey('monster-strip'),
              scrollDirection: Axis.horizontal,
              reverse: true, // RTL: first completion at the right edge
              itemCount: c.length,
              itemBuilder: (_, i) => Center(
                child: _Chip(
                  label: c[i].$1,
                  p: p,
                  height: 38,
                  hit: _hit,
                  margin: gap,
                  // Hebrew chips ("16 מ״מ", "+60 משטח") stay RTL with isolated numbers.
                  ltr: mode != MonsterField.text && !hasHebrew(c[i].$1),
                  strong: i == 0 && text.isNotEmpty && mode == MonsterField.text,
                  onTap: () => _pickCompletion(c[i].$2),
                ),
              ),
            ),
    );
  }

  Widget _modeBar(MonsterPalette p, MonsterMetrics m) {
    return Row(
      textDirection: TextDirection.rtl,
      children: [
        for (final k in MonsterField.values)
          Expanded(
            child: _Chip(
              label: k.label,
              p: p,
              on: mode == k,
              selected: mode == k,
              height: m.chipH,
              hit: _hit,
              margin: const EdgeInsets.only(left: 4),
              semantics: 'מקלדת ${k.label}',
              onTap: () => setState(() {
                mode = k;
                alts = null;
              }),
            ),
          ),
      ],
    );
  }

  /// The three site toggles, pinned at the LEFT end of the strip row (the
  /// completions scroll beside them) so the mode bar keeps full-size labels.
  Widget _toggles(MonsterPalette p) {
    Widget tog(IconData ic, String label, bool on, VoidCallback f) => _Chip(
        icon: ic,
        p: p,
        on: on,
        toggled: on,
        height: 40,
        width: 44,
        hit: _hit,
        margin: const EdgeInsets.only(right: 4),
        semantics: label,
        onTap: f);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      tog(Icons.back_hand_outlined, 'מצב כפפות', glove, () => setState(() => glove = !glove)),
      tog(Icons.smartphone_outlined, 'מצב יד אחת', oneHand, () => setState(() => oneHand = !oneHand)),
      tog(Icons.wb_sunny_outlined, 'מצב שמש', sun, () => setState(() => sun = !sun)),
    ]);
  }

  // ───────────────────────── keys ─────────────────────────
  Widget _row(MonsterMetrics m, List<Widget> keys) => Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: keys),
      );

  Widget _k(MonsterPalette p, MonsterMetrics m, String label,
      {double flex = 1,
      bool fn = false,
      bool act = false,
      bool big = false,
      String? semantics,
      String? hint,
      VoidCallback? onTap,
      Widget? icon,
      bool? toggled,
      VoidCallback? onLongPress,
      VoidCallback? onLongEnd}) {
    final alt = kMonsterAlts[label];
    return Expanded(
      flex: (flex * 10).round(),
      child: _Key(
        p: p,
        m: m,
        label: label,
        icon: icon,
        fn: fn,
        act: act,
        big: big,
        toggled: toggled,
        hint: hint ?? (alt != null && mode == MonsterField.text ? alt.first : null),
        semantics: semantics ?? label,
        onTap: () {
          _feedback(strong: act);
          if (alts != null) setState(() => alts = null); // any key closes the picker
          (onTap ?? () => insert(label))();
        },
        onLongPress: onLongPress ??
            (alt == null
                ? null
                : () {
                    HapticFeedback.heavyImpact();
                    setState(() => alts = [label, ...alt]);
                  }),
        onLongEnd: onLongEnd,
      ),
    );
  }

  Widget _del(MonsterPalette p, MonsterMetrics m, {double flex = 1.5}) => _k(p, m, '',
      flex: flex,
      fn: true,
      semantics: 'מחק',
      // Mirrored: in Hebrew the delete glyph points at the RIGHT edge it erases toward.
      icon: Transform.flip(flipX: true, child: Icon(Icons.backspace_outlined, size: m.font, color: p.ink)),
      onTap: backspace,
      onLongPress: () {
        _stopRepeat();
        _repeat = Timer.periodic(const Duration(milliseconds: 70), (_) {
          if (!mounted || text.isEmpty) {
            _stopRepeat(); // nothing left to delete
            return;
          }
          backspace();
        });
      },
      onLongEnd: _stopRepeat);

  Widget _act(MonsterPalette p, MonsterMetrics m, {double flex = 1.5, String semantics = 'שלח'}) => _k(p, m, '',
      flex: flex,
      act: true,
      semantics: semantics,
      // RTL "forward" = LEFT. Never Icons.send (points right).
      icon: Icon(Icons.arrow_back_rounded, size: m.font + 2, color: p.actInk),
      onTap: submit);

  Widget _digits(MonsterPalette p, MonsterMetrics m) =>
      _row(m, [for (final d in '1234567890'.split('')) _k(p, m, d)]);

  Widget _letters(MonsterPalette p, MonsterMetrics m) {
    final en = layer == 'en';
    final rows = en ? kMonsterEnglishRows : kMonsterHebrewRows;
    String cap(String c) => en && shift ? c.toUpperCase() : c;
    return Column(children: [
      _digits(p, m),
      _row(m, [for (final c in rows[0]) _k(p, m, cap(c))]),
      _row(m, [for (final c in rows[1]) _k(p, m, cap(c))]),
      _row(m, [
        if (en)
          _k(p, m, '',
              flex: 1.5,
              fn: true,
              semantics: 'Shift',
              toggled: shift,
              icon: Icon(shift ? Icons.keyboard_capslock_rounded : Icons.arrow_upward_rounded, size: m.font, color: p.ink),
              onTap: () => setState(() => shift = !shift)),
        for (final c in rows[2]) _k(p, m, cap(c)),
        _del(p, m),
      ]),
      _row(m, [
        _k(p, m, '?#+', flex: 1.5, fn: true, semantics: 'סימנים', onTap: () => setState(() => layer = 'sym')),
        _k(p, m, '',
            fn: true,
            semantics: en ? 'החלף לעברית' : 'החלף לאנגלית',
            icon: Icon(Icons.language_rounded, size: m.font, color: p.ink),
            onTap: () => setState(() => layer = en ? 'he' : 'en')),
        if (widget.onMic != null)
          _k(p, m, '',
              fn: true,
              semantics: 'הקלדה קולית',
              icon: Icon(Icons.mic_none_rounded, size: m.font, color: p.ink),
              onTap: widget.onMic),
        _k(p, m, en ? 'English' : 'עברית', flex: 4, semantics: 'רווח', onTap: () => insert(' ')),
        _k(p, m, '.'),
        _act(p, m),
      ]),
    ]);
  }

  Widget _symbols(MonsterPalette p, MonsterMetrics m) => Column(children: [
        _digits(p, m),
        _row(m, [for (final c in kMonsterSymbolRows[0]) _k(p, m, c)]),
        _row(m, [for (final c in kMonsterSymbolRows[1]) _k(p, m, c)]),
        _row(m, [for (final c in ['½', '¾', "'", '°', '±', '_', '#', '*']) _k(p, m, c), _del(p, m)]),
        _row(m, [
          _k(p, m, 'אבג', flex: 1.5, fn: true, semantics: 'אותיות', onTap: () => setState(() => layer = 'he')),
          _k(p, m, 'רווח', flex: 4, semantics: 'רווח', onTap: () => insert(' ')),
          _act(p, m),
        ]),
      ]);

  Widget _measure(MonsterPalette p, MonsterMetrics m) => Column(children: [
        _row(m, [
          for (final c in ['½', '¼', '¾', '1/8', '3/8', '5/8', '/', '±']) _k(p, m, c, fn: true),
          _k(p, m, '×', fn: true, big: true, semantics: 'כפול, בין מידות', onTap: () => setText('${text.trim()}×')),
        ]),
        _row(m, [
          _k(p, m, '"', fn: true, semantics: 'אינץ׳'),
          _k(p, m, 'מ״מ', fn: true, onTap: () => insert(' מ״מ')),
          _k(p, m, 'ס״מ', fn: true, onTap: () => insert(' ס״מ')),
          _k(p, m, 'מ׳', fn: true, semantics: 'מטר', onTap: () => insert(' מ׳')),
          _k(p, m, '',
              fn: true,
              semantics: 'המר יחידות',
              icon: Icon(Icons.swap_horiz_rounded, size: m.font, color: p.ink),
              onTap: () {
                final r = MonsterMath.measureInfo(text);
                if (r != null) setText(r);
              }),
        ]),
        _row(m, [for (final d in ['7', '8', '9']) _k(p, m, d, big: true), _del(p, m, flex: 1)]),
        _row(m, [for (final d in ['4', '5', '6']) _k(p, m, d, big: true), _k(p, m, '.', fn: true, big: true)]),
        _row(m, [for (final d in ['1', '2', '3', '0']) _k(p, m, d, big: true), _act(p, m, flex: 1, semantics: 'אישור מידה')]),
      ]);

  Widget _qty(MonsterPalette p, MonsterMetrics m) {
    final shown = text.isEmpty ? '0' : text;
    return Column(children: [
      _row(m, [
        _k(p, m, '−10', fn: true, semantics: 'הפחת 10', onTap: () => step(-10)),
        _k(p, m, '−1', fn: true, big: true, semantics: 'הפחת 1', onTap: () => step(-1)),
        Expanded(
          flex: 20,
          child: Padding(
            padding: EdgeInsets.all(m.gap / 2),
            child: Container(
              decoration: BoxDecoration(
                color: p.strip,
                borderRadius: BorderRadius.circular(10),
                border: p.borderWidth > 0 ? Border.all(color: p.line, width: p.borderWidth) : null,
              ),
              alignment: Alignment.center,
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(shown,
                      key: const ValueKey('monster-qty-value'),
                      maxLines: 1,
                      style: TextStyle(
                          color: p.ink,
                          fontSize: m.font + 9,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ),
            ),
          ),
        ),
        _k(p, m, '+1', act: true, big: true, semantics: 'הוסף 1', onTap: () => step(1)),
        _k(p, m, '+10', fn: true, semantics: 'הוסף 10', onTap: () => step(10)),
      ]),
      _row(m, [for (final d in ['7', '8', '9']) _k(p, m, d, big: true), _k(p, m, '×', fn: true, big: true), _del(p, m, flex: 1)]),
      _row(m, [
        for (final d in ['4', '5', '6']) _k(p, m, d, big: true),
        _k(p, m, '+', fn: true, big: true),
        _k(p, m, 'C', fn: true, semantics: 'נקה', onTap: () => setText('0')),
      ]),
      _row(m, [for (final d in ['1', '2', '3', '0']) _k(p, m, d, big: true), _act(p, m, flex: 1, semantics: 'אישור כמות')]),
      _row(m, [
        _k(p, m, '−', fn: true, big: true),
        _k(p, m, '÷', fn: true, big: true),
        _k(p, m, '.', fn: true, big: true),
        _k(p, m, '=', fn: true, big: true, semantics: 'חשב', onTap: equals),
      ]),
    ]);
  }

  Widget _price(MonsterPalette p, MonsterMetrics m) => Column(children: [
        _row(m, [for (final d in ['7', '8', '9']) _k(p, m, d, big: true), _k(p, m, '÷', fn: true, big: true), _del(p, m, flex: 1)]),
        _row(m, [for (final d in ['4', '5', '6']) _k(p, m, d, big: true), _k(p, m, '×', fn: true, big: true), _k(p, m, '%', fn: true, big: true)]),
        _row(m, [for (final d in ['1', '2', '3']) _k(p, m, d, big: true), _k(p, m, '−', fn: true, big: true), _k(p, m, '+', fn: true, big: true)]),
        _row(m, [
          _k(p, m, '.', big: true, semantics: 'נקודה עשרונית'),
          _k(p, m, '0', big: true),
          _k(p, m, '.00', big: true, semantics: 'אגורות'),
          _k(p, m, '(', fn: true, big: true),
          _k(p, m, ')', fn: true, big: true),
        ]),
        _row(m, [
          _k(p, m, 'C', fn: true, semantics: 'נקה', onTap: () => setText('')),
          _k(p, m, '=', fn: true, big: true, semantics: 'חשב', onTap: equals),
          _act(p, m, flex: 2, semantics: 'אישור מחיר'),
        ]),
      ]);

  Widget _phone(MonsterPalette p, MonsterMetrics m) {
    const sub = {'2': 'אבג', '3': 'דהו', '4': 'זחט', '5': 'יכל', '6': 'מנס', '7': 'עפצ', '8': 'קרש', '9': 'ת'};
    Widget d(String x) => _k(p, m, x, big: true, hint: sub[x]);
    return Column(children: [
      _row(m, [d('1'), d('2'), d('3')]),
      _row(m, [d('4'), d('5'), d('6')]),
      _row(m, [d('7'), d('8'), d('9')]),
      _row(m, [
        _k(p, m, 'הדבק', fn: true, semantics: 'הדבק מספר', onTap: () async {
          final ctl = widget.controller;
          final c = await Clipboard.getData(Clipboard.kTextPlain);
          // The field / layout may have changed while the clipboard was read.
          if (!mounted || mode != MonsterField.phone || widget.controller != ctl) return;
          if (c?.text != null) setText(MonsterMath.formatPhone(c!.text!));
        }),
        d('0'),
        _del(p, m, flex: 1),
      ]),
      _row(m, [
        if (widget.onScan != null)
          _k(p, m, '', fn: true, semantics: 'סריקה', icon: Icon(Icons.qr_code_scanner_rounded, size: m.font, color: p.ink), onTap: widget.onScan),
        _act(p, m, flex: 2, semantics: 'אישור טלפון'),
      ]),
    ]);
  }

  Widget _rail(MonsterPalette p, MonsterMetrics m) => Column(children: [
        _row(m, [
          _k(p, m, '',
              fn: true,
              semantics: 'העבר לצד השני',
              icon: Icon(railLeft ? Icons.chevron_right_rounded : Icons.chevron_left_rounded, size: m.font, color: p.ink),
              onTap: () => setState(() => railLeft = !railLeft)),
        ]),
        if (widget.onScan != null)
          _row(m, [
            _k(p, m, '', fn: true, semantics: 'סריקת ברקוד', icon: Icon(Icons.qr_code_scanner_rounded, size: m.font, color: p.ink), onTap: widget.onScan),
          ]),
        _row(m, [
          _k(p, m, '',
              fn: true,
              semantics: 'מחשבון',
              icon: Icon(Icons.calculate_outlined, size: m.font, color: p.ink),
              onTap: () => setState(() => mode = MonsterField.price)),
        ]),
        _row(m, [_del(p, m, flex: 1)]),
        _row(m, [_act(p, m, flex: 1)]),
      ]);
}

/// One key. The gesture area INCLUDES its half of the surrounding gaps, so a
/// gloved tap that lands between keys still hits the nearest key.
class _Key extends StatefulWidget {
  const _Key({
    required this.p,
    required this.m,
    required this.label,
    required this.semantics,
    required this.onTap,
    this.icon,
    this.fn = false,
    this.act = false,
    this.big = false,
    this.hint,
    this.toggled,
    this.onLongPress,
    this.onLongEnd,
  });
  final MonsterPalette p;
  final MonsterMetrics m;
  final String label, semantics;
  final String? hint;
  final Widget? icon;
  final bool fn, act, big;

  /// Semantics toggle state (Shift); null = not a toggle.
  final bool? toggled;
  final VoidCallback onTap;
  final VoidCallback? onLongPress, onLongEnd;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;

  /// A long-press is in progress (its end must always reach [_Key.onLongEnd]).
  bool _long = false;

  void _endLong() {
    if (!_long) return;
    _long = false;
    widget.onLongEnd?.call();
  }

  @override
  void dispose() {
    _endLong(); // key rebuilt away mid-press → stop any repeat it started
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p, m = widget.m;
    final fill = widget.act ? p.act : (widget.fn ? p.keyFn : p.key);
    final ink = widget.act ? p.actInk : p.ink;
    final multi = widget.label.characters.length > 1;
    // Screen readers get the same actions as touch. A hold-to-repeat
    // long-press (it has an end callback) has no one-shot equivalent, so it
    // is not exposed; the alternates picker is.
    final semLong = widget.onLongEnd == null ? widget.onLongPress : null;
    return Semantics(
      button: true,
      toggled: widget.toggled,
      label: widget.semantics,
      onTap: widget.onTap,
      onLongPress: semLong,
      excludeSemantics: true,
      // A pointer that lifts or is cancelled (e.g. the gesture arena drops it)
      // always ends the long-press, even if onLongPressEnd never fires.
      child: Listener(
        onPointerUp: (_) => _endLong(),
        onPointerCancel: (_) => _endLong(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          onLongPressStart: widget.onLongPress == null
              ? null
              : (_) {
                  _long = true;
                  widget.onLongPress!();
                },
          onLongPressEnd: (_) {
            _endLong();
            if (_down) setState(() => _down = false);
          },
          child: Padding(
            padding: EdgeInsets.all(m.gap / 2),
            child: AnimatedScale(
              scale: _down ? 0.93 : 1,
              duration: const Duration(milliseconds: 60),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _down ? Color.lerp(fill, p.ink, .12) : fill,
                  borderRadius: BorderRadius.circular(10),
                  border: p.borderWidth > 0 ? Border.all(color: p.line, width: p.borderWidth) : null,
                  boxShadow: p.borderWidth > 0 ? null : [BoxShadow(color: p.line, offset: const Offset(0, 1))],
                ),
                child: Stack(children: [
                  if (widget.hint != null && !widget.big)
                    Positioned(
                      top: 2,
                      left: 4,
                      right: 4,
                      child: Text(widget.hint!,
                          maxLines: 1,
                          textAlign: TextAlign.left,
                          textDirection: TextDirection.rtl,
                          overflow: TextOverflow.clip,
                          style: TextStyle(color: widget.act ? ink : p.sub, fontSize: 12, fontWeight: FontWeight.w700, height: 1)),
                    ),
                  if (widget.hint != null && widget.big)
                    Positioned(
                      bottom: 3,
                      left: 2,
                      right: 2,
                      child: Text(widget.hint!,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(color: p.sub, fontSize: 12, fontWeight: FontWeight.w700, height: 1)),
                    ),
                  Center(
                    child: widget.icon ??
                        Padding(
                          padding: EdgeInsets.fromLTRB(3, 0, 3, widget.big && widget.hint != null ? 14 : 0),
                          child: FittedBox(
                            // Never wrap, never clip: shrink a long label to fit.
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              softWrap: false,
                              // "−1", ".00", "?#+", "(" must not be bidi-mirrored.
                              textDirection: hasHebrew(widget.label) ? TextDirection.rtl : TextDirection.ltr,
                              style: TextStyle(
                                color: ink,
                                fontSize: widget.big ? m.font + 5 : (multi && widget.fn ? m.font - 5 : m.font),
                                fontWeight: widget.act || widget.fn ? FontWeight.w700 : FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill chip used by the strip, mode bar and toggles.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.p,
    required this.onTap,
    this.label,
    this.icon,
    this.on = false,
    this.strong = false,
    this.ltr = false,
    this.height = 36,
    this.width,
    this.fontSize = 14,
    this.semantics,
    this.hit = 48,
    this.margin = EdgeInsets.zero,
    this.selected,
    this.toggled,
  });
  final MonsterPalette p;
  final VoidCallback onTap;
  final String? label, semantics;
  final IconData? icon;
  final bool on, strong, ltr;
  final double height, fontSize;
  final double? width;

  /// Minimum side of the tappable area (≥ 48dp; 56 in glove mode). The pill
  /// ([height]/[width]) is centred inside it, and [margin] (the visual gap to
  /// the neighbour) sits INSIDE the gesture area — no dead zones.
  final double hit;
  final EdgeInsets margin;

  /// Semantics state: mode tabs are `selected`, site toggles / VAT are
  /// `toggled`; plain chips expose neither (null).
  final bool? selected, toggled;

  @override
  Widget build(BuildContext context) {
    final fg = on ? p.chipOnInk : p.ink;
    void tap() {
      HapticFeedback.selectionClick();
      onTap();
    }

    final l = label;
    final he = l != null && hasHebrew(l);
    return Semantics(
      button: true,
      selected: selected,
      toggled: toggled,
      label: semantics ?? label,
      onTap: tap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: hit, minHeight: hit),
          child: Padding(
            padding: margin,
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                height: height,
                width: width,
                constraints: const BoxConstraints(minWidth: 44),
                padding: EdgeInsets.symmetric(horizontal: icon == null ? 10 : 0),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? p.chipOn : p.strip,
                  borderRadius: BorderRadius.circular(10),
                  border: strong
                      ? Border.all(color: p.accent, width: 2)
                      : (p.borderWidth > 0 ? Border.all(color: p.line, width: p.borderWidth) : null),
                ),
                child: icon != null
                    ? Icon(icon, size: 20, color: fg)
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        // Hebrew labels stay RTL with their numbers bidi-isolated
                        // ("16 מ״מ", "+60 משטח").
                        child: Text(he ? isolateNumbers(label ?? '') : (label ?? ''),
                            maxLines: 1,
                            textDirection: ltr || !he ? TextDirection.ltr : TextDirection.rtl,
                            style: TextStyle(color: fg, fontSize: fontSize, fontWeight: FontWeight.w700)),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
