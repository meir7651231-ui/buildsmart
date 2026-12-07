// MONSTER KEYBOARD — colour palettes (light · dark · sun · sun-dark) and the
// WCAG contrast maths the tests use to prove every text/background pair passes.
import 'dart:math' as math;

import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';

/// One complete keyboard palette. Text pairs are chosen to clear WCAG AA
/// (4.5:1) — the sun palettes go further (pure black/white, ≥ 15:1).
@immutable
class MonsterPalette {
  const MonsterPalette({
    required this.name,
    required this.bg,
    required this.key,
    required this.keyFn,
    required this.ink,
    required this.sub,
    required this.act,
    required this.actInk,
    required this.strip,
    required this.chipOn,
    required this.chipOnInk,
    required this.accent,
    required this.line,
    required this.borderWidth,
  });

  final String name;

  /// Keyboard surface (the seams between keys).
  final Color bg;

  /// Character keys.
  final Color key;

  /// Function keys (layer, globe, delete, operators).
  final Color keyFn;

  /// Primary text/icon colour on keys.
  final Color ink;

  /// Secondary text (long-press hints, sub-labels, hints).
  final Color sub;

  /// Action key (send / confirm) fill and its text.
  final Color act, actInk;

  /// Suggestion chips + result bar fill.
  final Color strip;

  /// Selected mode/toggle chip fill and its text.
  final Color chipOn, chipOnInk;

  /// Result accent (the `= 394.80` part) — on [bg].
  final Color accent;

  /// Hairline / border colour.
  final Color line;

  /// Key border width (0 normally, 2 in sun mode for edge definition).
  final double borderWidth;

  static const light = MonsterPalette(
    name: 'light',
    bg: Color(0xFFE7DFD3),
    key: Color(0xFFFFFFFF),
    keyFn: Color(0xFFD8CFC3),
    ink: BsTokens.inkLight,
    sub: Color(0xFF4A433B),
    act: Color(0xFFC2410C), // white on it = 5.18:1 (brand #F26B1D would be 3.05)
    actInk: Color(0xFFFFFFFF),
    strip: BsTokens.inkDark,
    chipOn: BsTokens.inkLight,
    chipOnInk: Color(0xFFFFFFFF),
    accent: Color(0xFF9A3412),
    line: Color(0x1A000000),
    borderWidth: 0,
  );

  static const dark = MonsterPalette(
    name: 'dark',
    bg: BsTokens.bgDark,
    key: Color(0xFF3A3127),
    keyFn: Color(0xFF262019),
    ink: BsTokens.inkDark,
    sub: Color(0xFFC8BDAE),
    act: BsTokens.brand, // dark ink on brand orange = 6.23:1
    actInk: BsTokens.bgDark,
    strip: BsTokens.cardDark,
    chipOn: BsTokens.inkDark,
    chipOnInk: BsTokens.bgDark,
    accent: Color(0xFFF7843D),
    line: Color(0x14FFFFFF),
    borderWidth: 0,
  );

  static const sun = MonsterPalette(
    name: 'sun',
    bg: Color(0xFFFFFFFF),
    key: Color(0xFFFFFFFF),
    keyFn: Color(0xFFFFFFFF),
    ink: Color(0xFF000000),
    sub: Color(0xFF000000),
    act: Color(0xFF000000),
    actInk: Color(0xFFFFFFFF),
    strip: Color(0xFFFFFFFF),
    chipOn: Color(0xFF000000),
    chipOnInk: Color(0xFFFFFFFF),
    accent: Color(0xFF000000),
    line: Color(0xFF000000),
    borderWidth: 2,
  );

  static const sunDark = MonsterPalette(
    name: 'sunDark',
    bg: Color(0xFF000000),
    key: Color(0xFF000000),
    keyFn: Color(0xFF000000),
    ink: Color(0xFFFFFFFF),
    sub: Color(0xFFFFFFFF),
    act: Color(0xFFFFFFFF),
    actInk: Color(0xFF000000),
    strip: Color(0xFF000000),
    chipOn: Color(0xFFFFFFFF),
    chipOnInk: Color(0xFF000000),
    accent: Color(0xFFFFFFFF),
    line: Color(0xFFFFFFFF),
    borderWidth: 2,
  );

  static const all = [light, dark, sun, sunDark];

  /// Picks the palette for the ambient brightness and the sun toggle.
  static MonsterPalette of({required bool dark, required bool sun}) =>
      sun ? (dark ? sunDark : MonsterPalette.sun) : (dark ? MonsterPalette.dark : light);

  /// Every (label, foreground, background) pair the keyboard actually draws
  /// text with — the contract the WCAG test iterates.
  List<(String, Color, Color)> get textPairs => [
        ('ink/key', ink, key),
        ('ink/keyFn', ink, keyFn),
        ('sub/key', sub, key),
        ('sub/keyFn', sub, keyFn),
        ('actInk/act', actInk, act),
        ('ink/strip', ink, strip),
        ('sub/strip', sub, strip),
        ('chipOnInk/chipOn', chipOnInk, chipOn),
        ('ink/bg', ink, bg),
        ('sub/bg', sub, bg),
        ('accent/bg', accent, bg),
        ('accent/strip', accent, strip),
      ];
}

/// WCAG 2.x relative luminance of an opaque colour.
double relativeLuminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// WCAG contrast ratio between two opaque colours (1.0 … 21.0).
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a), lb = relativeLuminance(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}
