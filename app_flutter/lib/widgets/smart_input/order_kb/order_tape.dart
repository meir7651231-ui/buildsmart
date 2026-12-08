// ORDER KEYBOARD — the signature control: a tape-measure blade you drag to a
// quantity. Ticks + numerals on a yellow blade, a fixed needle, detent flags
// (half pallet / pallet / 2 pallets) that snap and buzz, inertia on release, and
// a housing that doubles as the unit switch (⇄ units ↔ pallets).
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/services.dart';

@immutable
class TapeDetent {
  const TapeDetent(this.value, this.label);
  final double value;
  final String label;
}

class OrderTape extends StatefulWidget {
  const OrderTape({
    super.key,
    required this.value,
    required this.onChanged,
    this.onSettled,
    this.min = 0,
    this.max = 9999,
    this.pixelsPerUnit = 6,
    this.major = 10,
    this.minor = 1,
    this.detents = const [],
    this.unitLabel = 'יח׳',
    this.onUnitTap,
    this.reading,
    this.dark = false,
    this.haptics = true,
  });

  final double value;
  final ValueChanged<double> onChanged;

  /// Called once the blade comes to rest (after snapping).
  final ValueChanged<double>? onSettled;
  final double min, max, pixelsPerUnit, major, minor;
  final List<TapeDetent> detents;
  final String unitLabel;
  final VoidCallback? onUnitTap;

  /// Context bubble above the needle ("משטח מלא").
  final String? reading;
  final bool dark;
  final bool haptics;

  static const Color blade = Color(0xFFFFD21F);
  static const Color bladeNight = Color(0xFFF0B800);
  static const Color tapeInk = Color(0xFF16130F);

  @override
  State<OrderTape> createState() => OrderTapeState();
}

class OrderTapeState extends State<OrderTape> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  FrictionSimulation? _sim;
  Duration _simStart = Duration.zero;
  double _v = 0;
  bool _dragging = false;
  int _emitted = 0;
  int _lastTickMs = 0;

  double get value => _v;

  @override
  void initState() {
    super.initState();
    _v = widget.value;
    _emitted = _v.round();
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(OrderTape old) {
    super.didUpdateWidget(old);
    // keep the fractional position while the finger (or inertia) moves the blade;
    // only adopt an outside value that really differs (typing, presets)
    // a value that did not come from this tape (typed digits, a preset) wins,
    // even mid-fling: stop the blade and adopt it
    if (!_dragging && widget.value.round() != _emitted && (widget.value - _v.round()).abs() >= 1) {
      _ticker.stop();
      _sim = null;
      _v = widget.value;
      _emitted = _v.round();
    }
  }

  /// Stop any fling right now (the keypad / a preset just took over).
  void halt() {
    _ticker.stop();
    _sim = null;
    _dragging = false;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _set(double v) {
    final old = _v;
    _v = v.clamp(widget.min, widget.max).toDouble();
    if (_v == old) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (widget.haptics) {
      for (final d in widget.detents) {
        if ((old < d.value && _v >= d.value) || (old > d.value && _v <= d.value)) {
          HapticFeedback.mediumImpact();
        }
      }
      if ((old / widget.minor).floor() != (_v / widget.minor).floor() && now - _lastTickMs > 40) {
        _lastTickMs = now;
        HapticFeedback.selectionClick();
      }
    }
    _emitted = _v.round();
    widget.onChanged(_v);
    setState(() {});
  }

  void _onTick(Duration t) {
    final sim = _sim;
    if (sim == null) return;
    final s = (t - _simStart).inMicroseconds / 1e6;
    _set(sim.x(s));
    if (sim.isDone(s)) {
      _ticker.stop();
      _sim = null;
      _settle();
    }
  }

  /// Snap to the nearest detent within half a major step, else the nearest minor.
  @visibleForTesting
  double snapTarget(double v) {
    var target = (v / widget.minor).roundToDouble() * widget.minor;
    // nearest detent within reach wins (not the last one scanned)
    var best = widget.major * 0.55;
    for (final d in widget.detents) {
      final dist = (d.value - v).abs();
      if (dist < best) {
        best = dist;
        target = d.value;
      }
    }
    // a value already on a detent-free grid point stays where it is
    if (best >= widget.major * 0.55 && (v - target).abs() < 1e-9) target = v;
    return target.clamp(widget.min, widget.max).toDouble();
  }

  void _settle() {
    _set(snapTarget(_v));
    widget.onSettled?.call(_v);
  }

  void _onStart(DragStartDetails _) {
    _dragging = true;
    _ticker.stop();
    _sim = null;
  }

  void _onUpdate(DragUpdateDetails d) => _set(_v - d.delta.dx / widget.pixelsPerUnit);

  void _onEnd(DragEndDetails d) {
    _dragging = false;
    final vel = -(d.primaryVelocity ?? 0) / widget.pixelsPerUnit; // units per second
    if (vel.abs() < 8) {
      _settle();
      return;
    }
    _sim = FrictionSimulation(0.08, _v, vel);
    _simStart = Duration.zero;
    _ticker
      ..stop()
      ..start();
  }

  @override
  Widget build(BuildContext context) {
    final bladeColor = widget.dark ? OrderTape.bladeNight : OrderTape.blade;
    return SizedBox(
        height: 112,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0,
            right: 70,
            top: 20,
            height: 72,
            child: Semantics(
              container: true,
              slider: true,
              label: 'סרט מדידה, כמות',
              value: '${_v.round()} יח׳',
              increasedValue: '${(_v + widget.minor).round()} יח׳',
              decreasedValue: '${(_v - widget.minor).round()} יח׳',
              onIncrease: () => _set(_v + widget.minor),
              onDecrease: () => _set(_v - widget.minor),
              child: GestureDetector(
              key: const ValueKey('order-tape-blade'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _onStart,
              onHorizontalDragUpdate: _onUpdate,
              onHorizontalDragEnd: _onEnd,
              child: CustomPaint(
                painter: _TapePainter(
                  value: _v,
                  ppu: widget.pixelsPerUnit,
                  major: widget.major,
                  minor: widget.minor,
                  min: widget.min,
                  detents: widget.detents,
                  blade: bladeColor,
                ),
              ),
            ),
            ),
          ),
          if (widget.reading != null && widget.reading!.isNotEmpty)
            Positioned(
              top: 0,
              left: 0,
              right: 70,
              child: Center(
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: widget.dark ? Colors.black : OrderTape.tapeInk,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(widget.reading!,
                      style: TextStyle(
                          color: widget.dark ? bladeColor : Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900)),
                ),
              ),
            ),
          Positioned(
            right: 0,
            top: 10,
            width: 70,
            height: 92,
            child: Semantics(
              container: true,
              button: true,
              excludeSemantics: true,
              label: 'החלפת יחידה, עכשיו: ${widget.unitLabel}',
              onTap: widget.onUnitTap,
              child: GestureDetector(
                key: const ValueKey('order-tape-case'),
                onTap: widget.onUnitTap,
                child: CustomPaint(
                  painter: _CasePainter(),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 18),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(widget.unitLabel,
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                      const Text('⇄', style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ]),
    );
  }
}

class _TapePainter extends CustomPainter {
  _TapePainter({
    required this.value,
    required this.ppu,
    required this.major,
    required this.minor,
    required this.min,
    required this.detents,
    required this.blade,
  });

  final double value, ppu, major, minor, min;
  final List<TapeDetent> detents;
  final Color blade;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, c0 = w / 2;
    final rr = RRect.fromRectAndCorners(Offset.zero & size,
        topLeft: const Radius.circular(6), bottomLeft: const Radius.circular(6),
        topRight: const Radius.circular(4), bottomRight: const Radius.circular(4));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(Offset.zero & size, Paint()..color = blade);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x73FFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x1F000000)],
            stops: [0, .22, .75, 1],
          ).createShader(Offset.zero & size));
    final ink = Paint()..color = OrderTape.tapeInk;
    final from = ((value - c0 / ppu) / minor).floor() * minor;
    final to = value + c0 / ppu;
    final stride = major * math.max(1, (46 / (major * ppu)).ceil());
    bool near(double a, double b) => ((a / b) - (a / b).round()).abs() < 1e-6;
    for (var v = from; v <= to + 1e-9; v += minor) {
      if (v < min - 1e-9) continue;
      final x = c0 + (v - value) * ppu;
      final isMaj = near(v, major), isMid = near(v, major / 2);
      ink.strokeWidth = isMaj ? 2.4 : isMid ? 1.8 : 1.2;
      canvas.drawLine(Offset(x, isMaj ? h * .42 : isMid ? h * .6 : h * .74), Offset(x, h), ink);
      if (isMaj && near(v, stride)) {
        final at = (x - c0).abs() < 3;
        if (at || (x - c0).abs() > 40) {
          final tp = TextPainter(
            text: TextSpan(
                text: v.round().toString(),
                style: TextStyle(color: OrderTape.tapeInk, fontSize: at ? 21 : 16, fontWeight: FontWeight.w900)),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(x - tp.width / 2, h * .34 - tp.height + 4));
        }
      }
    }
    final det = Paint()..color = OrderTape.tapeInk;
    for (final d in detents) {
      final x = c0 + (d.value - value) * ppu;
      if (x < 0 || x > w) continue;
      canvas.drawPath(
          Path()
            ..moveTo(x - 6, h)
            ..lineTo(x, h - 10)
            ..lineTo(x + 6, h)
            ..close(),
          det);
    }
    // the needle
    canvas.drawLine(Offset(c0, h * .44), Offset(c0, h), Paint()..color = OrderTape.tapeInk..strokeWidth = 3);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapePainter o) => o.value != value || o.blade != blade || o.ppu != ppu;
}

class _CasePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndCorners(Offset.zero & size,
        topLeft: const Radius.circular(18), bottomLeft: const Radius.circular(18),
        topRight: const Radius.circular(26), bottomRight: const Radius.circular(26));
    canvas.drawRRect(r.shift(const Offset(0, 4)), Paint()..color = Colors.black);
    canvas.drawRRect(
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.4, -.6),
            radius: 1.2,
            colors: [Color(0xFF4A443D), Color(0xFF24201C), Color(0xFF0E0C0A)],
            stops: [0, .45, 1],
          ).createShader(Offset.zero & size));
    // the brand stripe
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(size.width - 15, 16, 5, size.height - 32), const Radius.circular(3)),
        Paint()..color = BsTokens.brand);
  }

  @override
  bool shouldRepaint(_CasePainter o) => false;
}
