// Regression: the Blasius friction factor must use an exact Re^0.25.
//
// The old `_pow025` ran a 5-iteration Newton sqrt seeded at x/2, which had not
// converged for turbulent Re (≈1e4–1e5) and overstated Re^0.25 by 34–59% —
// so every pipe-friction pressure drop was understated by the same factor.
//
// An empty chain has ΣK = 0 and falls back to a 20mm bore, so the result is
// the pure Darcy–Weisbach pipe term, which we recompute here analytically.
import 'dart:math' as math;

import 'package:buildsmart/logic/pressure_drop.dart';
import 'package:flutter_test/flutter_test.dart';

double _expectedDropBar({required double lps, required double lengthM}) {
  const d = 0.020; // fallback bore
  const rho = 1000.0;
  const mu = 0.001;
  const area = 3.14159265 * d * d / 4.0;
  final v = (lps / 1000.0) / area;
  final re = rho * v * d / mu;
  final f = 0.316 / math.pow(re, 0.25);
  return f * lengthM / d * (rho * v * v / 2.0) / 1e5;
}

void main() {
  group('pressure drop — Blasius friction factor is exact', () {
    // (L/s, Re at 20mm): 0.3 → ~19k · 0.8 → ~51k · 1.5 → ~95k
    for (final lps in [0.3, 0.8, 1.5]) {
      test('empty chain, $lps L/s, 5 m = analytic Darcy–Weisbach', () {
        final r = estimatePressureDrop(const [], flowRateLPS: lps);
        final expected = _expectedDropBar(lps: lps, lengthM: 5);
        expect(r.dropBar, closeTo(expected, expected * 1e-9));
      });
    }

    test('default house flow (0.3 L/s · 5 m) ≈ 0.0306 bar, not 0.020', () {
      final r = estimatePressureDrop(const []);
      // The unconverged Newton loop produced ≈0.0201 bar here.
      expect(r.dropBar, closeTo(0.0306, 0.0005));
    });
  });
}
