// MonsterKeyboard goldens — every layout × theme × site mode, rendered with the
// REAL Heebo + Material Icons fonts. Like kb_golden_test, these are host-
// dependent (font rasterisation differs per OS), so they are SKIPPED in the
// normal suite and run deliberately with:
//   RUN_GOLDENS=1 flutter test --update-goldens test/smart_input/monster/monster_golden_test.dart
import 'dart:io';

import 'package:buildsmart/widgets/smart_input/monster/monster_engine.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_keyboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final bool _skip = Platform.environment['RUN_GOLDENS'] != '1';

Future<void> _fonts() async {
  final heebo = FontLoader('Heebo');
  for (final f in ['Heebo-Regular', 'Heebo-SemiBold', 'Heebo-Bold', 'Heebo-ExtraBold']) {
    heebo.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
  }
  await heebo.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await l.load();
    }
  }
}

class _Case {
  const _Case(this.name, this.kind, this.text,
      {this.dark = false, this.glove = false, this.oneHand = false, this.sun = false, this.setup});
  final String name, text;
  final MonsterField kind;
  final bool dark, glove, oneHand, sun;
  final void Function(MonsterKeyboardState s)? setup;
}

const _catalog = ['מלט פורטלנד 25 ק״ג', 'מלט לבן 25 ק״ג', 'בלוק בטון 20 ס״מ', 'צינור PEX 16 מ״מ', 'דבק קרמיקה C2TE'];

final _cases = <_Case>[
  const _Case('01_text_he', MonsterField.text, ''),
  const _Case('02_text_typing', MonsterField.text, 'מלט'),
  _Case('03_text_en', MonsterField.text, 'PEX', setup: (s) => s.layer = 'en'),
  _Case('04_symbols', MonsterField.text, '', setup: (s) => s.layer = 'sym'),
  _Case('05_longpress_alts', MonsterField.text, 'מל', setup: (s) => s.alts = ['כ', 'ך']),
  const _Case('06_measure', MonsterField.measure, '2"×4"'),
  const _Case('07_qty_calc', MonsterField.qty, '12×5'),
  _Case('08_price_vat', MonsterField.price, '32.90', setup: (s) => s.vat = true),
  const _Case('09_phone', MonsterField.phone, '054-123-4'),
  const _Case('10_dark_text', MonsterField.text, 'בלוק', dark: true),
  const _Case('11_dark_qty', MonsterField.qty, '40', dark: true),
  const _Case('12_glove_text', MonsterField.text, '', glove: true),
  const _Case('13_glove_qty', MonsterField.qty, '60', glove: true),
  const _Case('14_one_hand', MonsterField.text, 'מלט', oneHand: true),
  const _Case('15_sun', MonsterField.text, 'מלט', sun: true),
  const _Case('16_sun_dark_measure', MonsterField.measure, '¾"', sun: true, dark: true),
];

void main() {
  setUpAll(_fonts);
  for (final c in _cases) {
    testWidgets('monster golden ${c.name}', (t) async {
      t.view.physicalSize = const Size(390 * 2, 640 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      final ctl = TextEditingController(text: c.text);
      final bg = c.sun ? (c.dark ? Colors.black : Colors.white) : (c.dark ? const Color(0xFF0D0A06) : const Color(0xFFFAFAFA));
      final ink = c.dark ? const Color(0xFFF4EEE4) : const Color(0xFF1A1A1A);
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Heebo', useMaterial3: true, brightness: c.dark ? Brightness.dark : Brightness.light),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: bg,
            body: Column(children: [
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: c.dark ? const Color(0xFF1F1A13) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF1D4ED8), width: 2),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(c.kind.label, style: TextStyle(fontSize: 12, color: ink.withValues(alpha: .7))),
                    ValueListenableBuilder(
                      valueListenable: ctl,
                      builder: (_, v, __) => Text('\u2068${v.text}\u2069|',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink)),
                    ),
                  ]),
                ),
              ),
              const Spacer(),
              MonsterKeyboard(
                controller: ctl,
                kind: c.kind,
                dark: c.dark,
                initialGlove: c.glove,
                initialOneHand: c.oneHand,
                initialSun: c.sun,
                sound: false,
                haptics: false,
                suggestions: _catalog,
                onMic: () {},
                onScan: () {},
                onSubmit: () {},
              ),
            ]),
          ),
        ),
      ));
      final s = t.state<MonsterKeyboardState>(find.byType(MonsterKeyboard));
      if (c.setup != null) {
        s.update(() => c.setup!(s));
        await t.pump();
      }
      expect(t.takeException(), isNull);
      await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/${c.name}.png'));
    }, skip: _skip);
  }
}
