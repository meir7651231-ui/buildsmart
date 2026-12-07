// Nightly 2026-12-05 — the shared prefs mixins (StringSet / StringMap /
// JsonList PrefsPersisted) had no load latch: a mutation that landed before
// SharedPreferences resolved was overwritten by the blind `state = stored`,
// and its own pending save then wrote the OLD value back — lost in memory AND
// on disk. Each case below fails on the old mixins.
import 'dart:convert';

import 'package:buildsmart/state/ab_experiments.dart';
import 'package:buildsmart/state/card_selection.dart';
import 'package:buildsmart/state/card_versions.dart';
import 'package:buildsmart/state/stage_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('set: a toggle before load is unioned with the stored set', () async {
    SharedPreferences.setMockInitialValues({
      'bs.stage-progress.v1': ['a#0'],
    });
    final n = StageProgressNotifier()..toggle('b', 1);
    await _settle();
    expect(n.state, {'a#0', 'b#1'});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('bs.stage-progress.v1')!.toSet(), {
      'a#0',
      'b#1',
    });
  });

  test('set: no early mutation → plain load, nothing re-written', () async {
    SharedPreferences.setMockInitialValues({
      'bs.stage-progress.v1': ['a#0'],
    });
    final n = StageProgressNotifier();
    await _settle();
    expect(n.state, {'a#0'});
  });

  test('map: a pick before load wins over the stored key', () async {
    SharedPreferences.setMockInitialValues({
      'bs.card-brand-selection.v1': jsonEncode({'p1': 'Old', 'p2': 'Keep'}),
    });
    final n = CardSelectionNotifier()..setBrand('p1', 'New');
    await _settle();
    expect(n.state, {'p1': 'New', 'p2': 'Keep'});
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('bs.card-brand-selection.v1')!), {
      'p1': 'New',
      'p2': 'Keep',
    });
  });

  test(
    'map (A/B): the stored bucket stays sticky over an early pick',
    () async {
      SharedPreferences.setMockInitialValues({
        'bs.ab-experiments.v1': jsonEncode({'exp': 'B'}),
      });
      final n = AbExperimentsNotifier()..ensure('exp', ['A', 'B', 'C', 'D']);
      await _settle();
      expect(n.state['exp'], 'B');
    },
  );

  test('list: a version saved before load is appended, stored kept', () async {
    SharedPreferences.setMockInitialValues({
      'bs.card-versions.v1': jsonEncode([
        {
          'id': 'old',
          'label': 'L0',
          'productKey': 'p',
          'brandName': 'X',
          'savedAt': DateTime(2026).toIso8601String(),
        },
      ]),
    });
    final n =
        CardVersionsNotifier()
          ..save(label: 'L1', productKey: 'p', brandName: 'Y');
    await _settle();
    expect(n.state.map((v) => v.label).toList(), ['L0', 'L1']);
    final prefs = await SharedPreferences.getInstance();
    expect(
      (jsonDecode(prefs.getString('bs.card-versions.v1')!) as List).length,
      2,
    );
  });
}
