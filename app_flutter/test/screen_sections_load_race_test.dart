// Nightly 2026-12-05 — a live layout (adoptRemote) or a local edit that lands
// before the notifier's async prefs load resolved must not be replaced on
// screen by the older cached map. Prefs are warmed first so the load resumes
// BEFORE the adopt's persist (the on-device order once any earlier provider
// already touched SharedPreferences). Fails on the latch-less `_load`.
import 'dart:convert';

import 'package:buildsmart/state/screen_sections.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  const key = 'bs.screen-sections.v1';
  final oldMap = jsonEncode({
    'home': {
      'hidden': ['a'],
    },
  });
  final newMap = jsonEncode({
    'home': {
      'hidden': ['c'],
    },
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({key: oldMap});
    await SharedPreferences.getInstance(); // warm — app-like ordering
  });

  test('a live snapshot before load wins on screen AND on disk', () async {
    final n = ScreenSectionsNotifier()..adoptRemote(newMap);
    await _settle();
    expect(n.isHidden('home', 'c'), isTrue);
    expect(n.isHidden('home', 'a'), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(key), newMap);
  });

  test('no early event → the cached layout loads as before', () async {
    final n = ScreenSectionsNotifier();
    await _settle();
    expect(n.isHidden('home', 'a'), isTrue);
  });
}
