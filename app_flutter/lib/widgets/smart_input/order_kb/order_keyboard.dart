// ORDER KEYBOARD — "don't type what the catalog already knows". A keyboard that
// edits an ORDER LINE, not text: Hebrew keys with the letters that continue a
// catalog name ringed, the best matches stacked right above the keys (best one
// nearest the thumb, ↵ takes it), then a quantity sheet with the tape, pallet
// maths, a locked numeric pad and an over-stock / unusual-amount confirm.
// Ported from the approved live prototype (docs/design/order-keyboard/live/).
// Mounted by BsKeyboardHost behind the ORDER_KB dart-define (default OFF).
import 'dart:async';

import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'order_engine.dart';
import 'order_tape.dart';

class OrderKbColors {
  const OrderKbColors._(this.sheet, this.key, this.keyLip, this.fn, this.ink, this.mut, this.card, this.ok, this.warn);

  final Color sheet, key, keyLip, fn, ink, mut, card, ok, warn;
  static const Color commit = BsTokens.brand;
  static const Color commitInk = Color(0xFF1A0D04);

  static const light = OrderKbColors._(Color(0xFFE6E1D9), Colors.white, Color(0xFFC3BAAD), Color(0xFFD7D0C6),
      BsTokens.inkLight, Color(0xFF5A5249), Colors.white, Color(0xFF0B5D2A), Color(0xFF7A4300));
  static const dark = OrderKbColors._(Color(0xFF110E0B), Color(0xFF1F1B16), Colors.black, Color(0xFF16120E),
      Color(0xFFF4EEE4), Color(0xFFB3A797), Color(0xFF17130F), Color(0xFF8FD9A8), Color(0xFFF2A23A));
}

/// 12600 → "12,600".
String _money(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class OrderKeyboard extends StatefulWidget {
  const OrderKeyboard({
    super.key,
    required this.catalog,
    required this.onAdd,
    this.controller,
    this.onSubmit,
    this.dark = false,
    this.haptics = true,
  });

  final OrderCatalog catalog;

  /// Adds an order line (host: smartCartProvider). Returns a short label for
  /// the "נוסף" flash, or null to use the default.
  final void Function(OrderItem item, int qty) onAdd;

  /// Mirrors the query so the host field (and its screen filter) follow typing.
  final TextEditingController? controller;

  /// ↵ with no catalog match: hand the free text to the host (send / search).
  final VoidCallback? onSubmit;
  final bool dark;
  final bool haptics;

  @override
  State<OrderKeyboard> createState() => OrderKeyboardState();
}

enum OrderKbMode { text, qty, confirm }

class OrderKeyboardState extends State<OrderKeyboard> {
  static const r1 = ['׳', 'ק', 'ר', 'א', 'ט', 'ו', 'ן', 'ם', 'פ'];
  static const r2 = ['ש', 'ד', 'ג', 'כ', 'ע', 'י', 'ח', 'ל', 'ך', 'ף'];
  static const r3 = ['ז', 'ס', 'ב', 'ה', 'נ', 'מ', 'צ', 'ת', 'ץ'];

  String query = '';
  int sel = 0;
  OrderKbMode mode = OrderKbMode.text;
  OrderItem? current;
  QtyEntry? entry;
  String? flash;
  Timer? _flashTimer;
  GlobalKey<OrderTapeState> _tapeKey = GlobalKey<OrderTapeState>();

  OrderKbColors get c => widget.dark ? OrderKbColors.dark : OrderKbColors.light;

  @override
  void initState() {
    super.initState();
    query = widget.controller?.text ?? '';
    widget.controller?.addListener(_onControllerText);
  }

  @override
  void didUpdateWidget(OrderKeyboard old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?.removeListener(_onControllerText);
      widget.controller?.addListener(_onControllerText);
      query = widget.controller?.text ?? '';
      sel = 0;
    }
  }

  /// The field is the source of truth: a send that clears it, a paste, a
  /// hardware key or a focus change re-seeds the query (never the reverse).
  void _onControllerText() {
    final t = widget.controller?.text ?? '';
    if (t == query || !mounted) return;
    void apply() {
      if (mounted) setState(() {
        query = t;
        sel = 0;
      });
    }
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onControllerText);
    _flashTimer?.cancel();
    super.dispose();
  }

  void _tick([bool heavy = false]) {
    if (!widget.haptics) return;
    heavy ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
  }

  void _setQuery(String q) {
    setState(() {
      query = q;
      sel = 0;
    });
    final ctl = widget.controller;
    if (ctl != null) {
      ctl.value = TextEditingValue(text: q, selection: TextSelection.collapsed(offset: q.length));
    }
  }

  // ── text mode actions ──
  void type(String ch) {
    _tick();
    _setQuery((query + ch).replaceFirst(RegExp(r'^ '), ''));
  }

  void backspace() {
    _tick();
    if (query.isEmpty) return;
    _setQuery(query.substring(0, query.length - 1));
  }

  void enter() {
    _tick(true);
    final res = widget.catalog.search(query);
    if (res.isEmpty) {
      widget.onSubmit?.call();
      return;
    }
    pick(res[sel.clamp(0, res.length - 1)]);
  }

  void pick(OrderItem it) {
    _tick(true);
    setState(() {
      current = it;
      _tapeKey = GlobalKey<OrderTapeState>();
      entry = QtyEntry(it.defaultQty, pallet: it.lot);
      mode = OrderKbMode.qty;
    });
  }

  // ── qty mode actions ──
  void digit(int d) {
    _tapeKey.currentState?.halt();
    _tick();
    setState(() => entry!.digit(d));
  }

  void qtyBackspace() {
    _tapeKey.currentState?.halt();
    _tick();
    setState(() => entry!.backspace());
  }

  void setPallets(bool on) {
    _tapeKey.currentState?.halt();
    _tapeKey = GlobalKey<OrderTapeState>();
    _tick();
    setState(() => entry!.togglePallets(on));
  }

  void backToText() => setState(() {
        mode = OrderKbMode.text;
        current = null;
        entry = null;
      });

  void add({int? override}) {
    if (current == null || entry == null) return; // a second finger after the sheet closed
    final it = current!, e = entry!;
    final q = override ?? e.value;
    if (q <= 0) return;
    if (override == null && mode == OrderKbMode.qty && qtyWarning(it, q) != null) {
      _tick(true);
      setState(() => mode = OrderKbMode.confirm);
      return;
    }
    _tick(true);
    widget.onAdd(it, q);
    _flashTimer?.cancel();
    setState(() {
      flash = 'נוסף: ${it.name} · $q';
      mode = OrderKbMode.text;
      current = null;
      entry = null;
    });
    _setQuery('');
    _flashTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => flash = null);
    });
  }

  // ── building blocks ──
  Widget _key(String label,
      {required VoidCallback? onTap, Key? key, bool fn = false, bool commit = false, bool ring = false, double h = 48, int flex = 10, double fs = 21, Widget? child, String? semantics}) {
    final bg = commit ? OrderKbColors.commit : fn ? c.fn : c.key;
    final fg = commit ? OrderKbColors.commitInk : c.ink;
    // The gap around a key belongs to it: the detector wraps the padding, so a
    // slightly-off tap (gloves, sun, one hand) still lands.
    return Expanded(
      flex: flex,
      child: Semantics(
        button: onTap != null,
        enabled: onTap != null,
        selected: ring,
        excludeSemantics: true,
        label: semantics ?? label,
        onTap: onTap,
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2.5, 7, 2.5, 0),
            child: Container(
              height: h,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: ring ? Border.all(color: c.ink, width: 2.5) : null,
                boxShadow: [BoxShadow(color: commit ? BsTokens.brandDark : (fn ? c.keyLip : c.keyLip), offset: const Offset(0, 2))],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: child ??
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label,
                        maxLines: 1,
                        style: TextStyle(color: fg, fontSize: fs, fontWeight: commit ? FontWeight.w800 : FontWeight.w700)),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(List<Widget> keys) =>
      Directionality(textDirection: TextDirection.ltr, child: Row(children: keys));

  Widget _resultCard(OrderItem it, bool selected) {
    final n = it.name;
    final ql = normHe(query).length;
    final prefix = normHe(n).startsWith(normHe(query)) ? ql.clamp(0, n.length) : 0;
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: [
        it.name,
        if (it.brand.isNotEmpty) it.brand,
        if (it.lot != null) '${it.lotName} ${it.lot}',
        it.price != null ? '${it.price} שקלים ליחידה' : 'מחיר בהזמנה',
        if (selected) 'ייבחר באנטר',
      ].join(', '),
      onTap: () => pick(it),
      child: GestureDetector(
        key: ValueKey('order-res-${it.sku}'),
        onTap: () => pick(it),
        child: Container(
          margin: EdgeInsets.only(top: selected ? 12 : 6),
          height: 62,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? OrderKbColors.commit : c.keyLip.withValues(alpha: .4), width: selected ? 3 : 1),
          ),
          child: Stack(clipBehavior: Clip.none, children: [
            Row(children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.sheet, borderRadius: BorderRadius.circular(12)),
                child: Text(it.emoji, style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: n.substring(0, prefix), style: const TextStyle(fontWeight: FontWeight.w900)),
                      TextSpan(text: n.substring(prefix)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.ink, fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                  Text(
                    [it.brand, if (it.lot != null) '${it.lotName} ${it.lot}'].where((s) => s.isNotEmpty).join(' · '),
                    maxLines: 1,
                    style: TextStyle(color: c.mut, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ]),
              ),
              Text(it.price != null ? '\u2066${_money(it.price!)}\u2069 ₪' : 'מחיר בהזמנה',
                  style: TextStyle(color: c.ink, fontSize: it.price != null ? 17 : 12, fontWeight: FontWeight.w800)),
            ]),
            if (selected)
              Positioned(
                top: -11,
                left: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: OrderKbColors.commit, borderRadius: BorderRadius.circular(99)),
                  child: const Text('↵ ייבחר', style: TextStyle(color: OrderKbColors.commitInk, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _textMode() {
    final look = widget.catalog.lookup(query);
    final res = look.top;
    final sug = look.next;
    final total = look.count;
    Widget letter(String ch) => _key(ch,
        key: ValueKey('order-key-$ch'), onTap: () => type(ch), ring: sug.contains(ch), semantics: ch);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (flash != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
          child: Text(flash!, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.ok, fontWeight: FontWeight.w800, fontSize: 14)),
        ),
      if (query.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
          child: Row(children: [
            Expanded(
              child: Text(total == 0 ? 'אין התאמה בקטלוג · ↵ שולח כבקשה חופשית' : total == 1 ? 'התאמה אחת' : '$total התאמות',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.mut, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      // best match LAST = nearest the keys / the thumb
      for (final it in res.reversed) _resultCard(it, it == res[sel.clamp(0, res.isEmpty ? 0 : res.length - 1)]),
      const SizedBox(height: 2),
      _row([...r1.map(letter), _key('', key: const ValueKey('order-key-bksp'), onTap: backspace, fn: true, flex: 12, semantics: 'מחיקה',
          child: Icon(Icons.backspace_outlined, color: c.ink, size: 22))]),
      _row(r2.map(letter).toList()),
      _row([...r3.map(letter), letter('.')]),
      _row([
        _key('״', onTap: () => type('״'), fn: true, flex: 13),
        _key('רווח', key: const ValueKey('order-key-space'), onTap: () => type(' '), flex: 40, fs: 15),
        _key('בחר ↵', key: const ValueKey('order-key-enter'), onTap: enter, commit: true, flex: 19, fs: 17, semantics: 'בחר'),
      ]),
    ]);
  }

  Widget _ticket() {
    final it = current!, q = entry!.value;
    final phrase = lotPhrase(it, q);
    final price = it.price;
    Widget tok(String t, {bool on = false, Color? color}) => Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: on ? c.card : c.sheet,
            borderRadius: BorderRadius.circular(12),
          ),
          foregroundDecoration: on
              ? BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: OrderKbColors.commit, width: 3))
              : null,
          child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color ?? c.ink, fontWeight: FontWeight.w800, fontSize: 15)),
        );
    final segs = it.lotIsPallet ? palletSegments(q, it.pallet!) : const <double>[];
    return Container(
      margin: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Text('כמות', style: TextStyle(color: c.mut, fontSize: 12, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(price != null ? '\u2066${_money(price * q)}\u2069 ₪' : 'מחיר בהזמנה',
              key: const ValueKey('order-line-price'),
              style: TextStyle(color: c.mut, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: tok('${it.emoji} ${it.name}')),
          tok('$q יח׳', on: true),
          if (phrase.isNotEmpty) tok(phrase, color: c.ok),
        ]),
        if (segs.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 20,
            child: Row(children: [
              for (final f in segs)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                        color: c.sheet, borderRadius: BorderRadius.circular(4), border: Border.all(color: c.mut, width: 1)),
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: f,
                      heightFactor: 1,
                      child: Container(
                        decoration: BoxDecoration(color: OrderTape.blade, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  String _reading() {
    final it = current!, q = entry!.value, p = it.lot;
    if (q == 0) return 'גררו או הקלידו';
    if (p != null && q % p == 0) {
      if (it.lotIsPallet) return q == p ? 'משטח מלא' : '${q ~/ p} משטחים';
      return q == p ? 'אריזה אחת' : '${q ~/ p} אריזות';
    }
    if (it.lotIsPallet && q * 2 == p) return 'חצי משטח';
    return '$q יח׳';
  }

  Widget _qtyMode() {
    final it = current!, e = entry!;
    final p = it.lot;
    Widget numKey(int d) => _key('$d', key: ValueKey('order-num-$d'), onTap: () => digit(d), fs: 24);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _ticket(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: OrderTape(
          key: _tapeKey,
          value: e.value.toDouble(),
          onChanged: (v) => setState(() => e.set(v.round())),
          max: kOrderMaxQty.toDouble(),
          pixelsPerUnit: p != null ? (300 / p).clamp(2.4, 12).toDouble() : 8,
          major: p != null && p >= 40 ? 10 : 5,
          detents: p == null
              ? const []
              : it.lotIsPallet
                  ? [TapeDetent(p / 2, 'חצי'), TapeDetent(p.toDouble(), 'משטח'), TapeDetent(p * 2.0, '2 משטחים')]
                  : [for (var i = 1; i <= 4; i++) TapeDetent(p * i.toDouble(), '$i')],
          unitLabel: e.palletMode ? it.lotName : 'יח׳',
          onUnitTap: p != null ? () => setPallets(!e.palletMode) : null,
          reading: _reading(),
          dark: widget.dark,
          haptics: widget.haptics,
        ),
      ),
      _row([numKey(1), numKey(2), numKey(3), _key('', key: const ValueKey('order-num-bksp'), onTap: qtyBackspace, fn: true, semantics: 'מחיקה',
          child: Icon(Icons.backspace_outlined, color: c.ink, size: 22))]),
      _row([numKey(4), numKey(5), numKey(6), _key('יח׳', key: const ValueKey('order-unit-units'), onTap: () => setPallets(false), fn: true, fs: 16, ring: !e.palletMode)]),
      _row([numKey(7), numKey(8), numKey(9), _key(p != null ? it.lotPlural : '—', key: const ValueKey('order-unit-pallets'), onTap: p != null ? () => setPallets(true) : null, fn: true, fs: 15, ring: e.palletMode)]),
      _row([
        _key('אבג', key: const ValueKey('order-abc'), onTap: backToText, fn: true, fs: 16),
        _key('0', key: const ValueKey('order-num-0'), onTap: () => digit(0), flex: 21, fs: 24),
        _key('הוסף ↵', key: const ValueKey('order-add'), onTap: add, commit: true, fs: 17, semantics: 'הוסף להזמנה'),
      ]),
    ]);
  }

  Widget _confirm() {
    final it = current!, q = entry!.value;
    final w = qtyWarning(it, q)!;
    final p = it.lot;
    final up = p != null ? ((q + p - 1) ~/ p) * p : q;
    Widget opt(String title, String sub, VoidCallback onTap, {bool rec = false, Key? key}) => Semantics(
          button: true,
          excludeSemantics: true,
          label: '$title, $sub',
          onTap: onTap,
          child: GestureDetector(
            key: key,
            onTap: onTap,
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: rec ? OrderKbColors.commit : c.keyLip.withValues(alpha: .5), width: rec ? 3 : 1),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(color: c.ink, fontSize: 16, fontWeight: FontWeight.w800)),
                Text(sub, style: TextStyle(color: c.mut, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(w == QtyWarning.overStock ? 'אין מספיק במלאי' : 'כמות חריגה — בדקו',
            style: TextStyle(color: c.ink, fontSize: 19, fontWeight: FontWeight.w800)),
        Text(
            w == QtyWarning.overStock
                ? '${it.name} · $q יח׳ · במלאי ${it.stock}'
                : 'פי ${(q / it.usual!).toStringAsFixed(1)} מההזמנה הרגילה שלכם',
            style: TextStyle(color: c.warn, fontSize: 13.5, fontWeight: FontWeight.w700)),
        if (w == QtyWarning.overStock && (it.stock ?? 0) > 0)
          opt('רק מה שיש: ${it.stock}', 'חסרים ${q - it.stock!}', () => add(override: it.stock), rec: true, key: const ValueKey('order-opt-stock'))
        else if (w == QtyWarning.unusual)
          opt('כן, $q זה נכון', 'מוסיפים כמו שהקלדתם', () => add(override: q), rec: true, key: const ValueKey('order-opt-ok')),
        if (p != null && up != q && (w == QtyWarning.unusual || (it.stock != null && up <= it.stock!))) opt('עגלו ל־${up ~/ p == 1 ? '${it.lotName} ${it.lotIsPallet ? 'אחד' : 'אחת'}' : '${up ~/ p} ${it.lotPlural}'} ($up)', 'בלי שאריות', () => add(override: up), key: const ValueKey('order-opt-round')),
        _row([_key('תיקון הכמות', key: const ValueKey('order-opt-fix'), onTap: () => setState(() {
              mode = OrderKbMode.qty;
              entry?.fresh = true;
            }), fn: true, h: 54, fs: 16)]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (mode) {
      OrderKbMode.text => _textMode(),
      OrderKbMode.qty => _qtyMode(),
      OrderKbMode.confirm => _confirm(),
    };
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        key: const ValueKey('order-keyboard'),
        decoration: BoxDecoration(color: c.sheet, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
        child: AnimatedSize(duration: const Duration(milliseconds: 180), curve: Curves.easeOutCubic, child: body),
      ),
    );
  }
}
