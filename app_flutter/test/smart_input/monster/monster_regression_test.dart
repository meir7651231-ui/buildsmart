// Regression tests for the 9×9 swarm audit of the monster keyboard
// (26 validated findings: A* accessibility/RTL · M* money/numeric · S* state/async · N1).
// Each test names the finding id it locks.
import 'dart:async';

import 'package:buildsmart/widgets/smart_input/monster/monster_engine.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_keyboard.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show SemanticsFlag;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<TextEditingController> pumpKb(
  WidgetTester t, {
  MonsterField kind = MonsterField.text,
  String text = '',
  double textScale = 1,
  bool glove = false,
  VoidCallback? onSubmit,
}) async {
  t.view.physicalSize = const Size(390 * 3, 900 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final c = TextEditingController(text: text);
  await t.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: const Size(390, 900), textScaler: TextScaler.linear(textScale)),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MonsterKeyboard(
              controller: c,
              kind: kind,
              sound: false,
              haptics: false,
              initialGlove: glove,
              suggestions: const ['מלט פורטלנד 25 ק״ג'],
              onSubmit: onSubmit ?? () {},
            ),
          ),
        ),
      ),
    ),
  ));
  return c;
}

Finder key(String s) => find.bySemanticsLabel(s);
MonsterKeyboardState st(WidgetTester t) => t.state<MonsterKeyboardState>(find.byType(MonsterKeyboard));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('money / numeric', () {
    test('M4 percent applies to the left subtotal, chained', () {
      expect(MonsterMath.calc('100+18%'), 118);
      expect(MonsterMath.calc('200−10%'), 180);
      expect(MonsterMath.calc('100+10%+10%'), 121);
      expect(MonsterMath.calc('(100+50)+10%'), 165);
      expect(MonsterMath.calc('50×10%'), 5);
    });
    test('M5 two-digit numerators are proper fractions', () {
      expect(MonsterMath.parseLength('15/16"')!.inch, closeTo(.9375, 1e-9));
      expect(MonsterMath.parseLength('11/16"')!.inch, closeTo(.6875, 1e-9));
      expect(MonsterMath.parseLength('1 1/2"')!.inch, 1.5);
      expect(MonsterMath.parseLength('3/4"')!.inch, .75);
    });
    test('M6 Israeli 07X and +972 numbers', () {
      expect(MonsterMath.formatPhone('0771234567'), '077-123-4567');
      expect(MonsterMath.formatPhone('+972501234567'), '050-123-4567');
      expect(MonsterMath.formatPhone('972-50-1234567'), '050-123-4567');
      expect(MonsterMath.formatPhone('0541234567'), '054-123-4567');
      expect(MonsterMath.formatPhone('031234567'), '03-123-4567');
    });
    test('M7 huge values never crash formatting', () {
      expect(() => MonsterMath.nis(1e21), returnsNormally);
      expect(() => MonsterMath.nis(double.infinity), returnsNormally);
      expect(() => MonsterMath.number(1e22), returnsNormally);
    });
    test('M8 money rounds half-up in agorot', () {
      expect(MonsterMath.nis(8.25 * .18), '₪1.49');
      expect(MonsterMath.nis(1.005), '₪1.01');
      expect(MonsterMath.nis(2.675), '₪2.68');
    });
    test('M9 number() strips all trailing zeros', () {
      expect(MonsterMath.number(1.001), '1');
      expect(MonsterMath.number(2.5), '2.5');
    });
    test('A2/A3 isolateNumbers keeps a leading sign and fractions inside the isolate', () {
      expect(isolateNumbers('= -5'), '= \u2066-5\u2069');
      expect(isolateNumbers('±1/8"'), '\u2066±1/8"\u2069');
      expect(isolateNumbers('¾"'), '\u2066¾"\u2069');
    });
  });

  group('VAT rule (M1 · M2 · M3 · S5)', () {
    testWidgets('M2 plain number + VAT on: submit saves exactly what the bar promised', (t) async {
      final c = await pumpKb(t, kind: MonsterField.price, text: '100');
      st(t).update(() => st(t).vat = true);
      await t.pump();
      expect(st(t).result, contains('₪118.00'));
      await t.tap(key('אישור מחיר'));
      await t.pump();
      expect(c.text, '118.00');
    });
    testWidgets('M1 VAT is applied once — a second "=" never stacks it', (t) async {
      final c = await pumpKb(t, kind: MonsterField.price, text: '100×2');
      st(t).update(() => st(t).vat = true);
      await t.pump();
      await t.tap(key('חשב'));
      await t.pump();
      expect(c.text, '236.00');
      expect(st(t).vat, isFalse);
      expect(st(t).vatApplied, isTrue);
      await t.tap(key('חשב'));
      await t.pump();
      expect(c.text, '236.00');
    });
    testWidgets('M3 expression preview shows the VAT breakdown when the toggle is on', (t) async {
      await pumpKb(t, kind: MonsterField.price, text: '100×2');
      st(t).update(() => st(t).vat = true);
      await t.pump();
      expect(st(t).result, contains('₪236.00'));
    });
    testWidgets('S5 switching field kind resets VAT, alternates and shift', (t) async {
      final c = TextEditingController(text: '10');
      Widget kb(MonsterField k) => MaterialApp(
          home: Scaffold(body: MonsterKeyboard(controller: c, kind: k, sound: false, haptics: false, onSubmit: () {})));
      t.view.physicalSize = const Size(390 * 3, 900 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(kb(MonsterField.price));
      st(t).update(() {
        st(t).vat = true;
        st(t).alts = ['כ', 'ך'];
      });
      await t.pumpWidget(kb(MonsterField.qty));
      expect(st(t).vat, isFalse);
      expect(st(t).alts, isNull);
    });
  });

  testWidgets('N1 measure submit keeps the dimension (no arithmetic)', (t) async {
    final c = await pumpKb(t, kind: MonsterField.measure, text: '20×110');
    await t.tap(key('אישור מידה'));
    await t.pump();
    expect(c.text, '20×110');
  });

  group('accessibility', () {
    testWidgets('A1 keys and chips are operable through semantics (screen reader / switch access)', (t) async {
      final h = t.ensureSemantics();
      final c = await pumpKb(t);
      final node = t.getSemantics(key('ש').first);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      t.binding.pipelineOwner.semanticsOwner!.performAction(node.id, SemanticsAction.tap);
      await t.pump();
      expect(c.text, 'ש');
      final chip = t.getSemantics(key('מצב שמש'));
      expect(chip.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      h.dispose();
    });
    testWidgets('A5 controls ≥48dp (≥56 gloves); letter keys ≥44 tall with gap-absorbing width', (t) async {
      // A 10-column QWERTY row on a 390dp phone is ~38dp per key (true for Gboard/iOS too), so
      // the Android 48×48 rule cannot hold for LETTER keys; every other control must meet it.
      final h = t.ensureSemantics();
      await pumpKb(t);
      for (final l in ['מצב שמש', 'מצב כפפות', 'מצב יד אחת', 'מקלדת כמות', 'מקלדת אותיות', 'מלט פורטלנד 25 ק״ג']) {
        final s = t.getSize(key(l).first);
        expect(s.height, greaterThanOrEqualTo(48), reason: l);
        expect(s.width, greaterThanOrEqualTo(44), reason: l);
      }
      expect(t.getSize(key('ש').first).height, greaterThanOrEqualTo(44));
      final a = t.getRect(key('ש').first), b = t.getRect(key('ד').first);
      expect((b.left - a.right).abs(), lessThan(.5), reason: 'no dead gap between keys');
      await t.pumpWidget(const SizedBox()); // fresh State so initialGlove is read
      await pumpKb(t, glove: true);
      for (final l in ['מצב שמש', 'מקלדת כמות', 'ש']) {
        expect(t.getSize(key(l).first).height, greaterThanOrEqualTo(56), reason: 'glove $l');
      }
      h.dispose();
    });
    testWidgets('A4 alternates picker never overflows, even at text scale 2.0', (t) async {
      await pumpKb(t, textScale: 2);
      st(t).update(() => st(t).alts = ['׳', '״', '"', "'"]);
      await t.pump();
      expect(t.takeException(), isNull);
    });
    testWidgets('A6/A7 toggles announce on/off (toggled), mode tabs selected, shift toggled', (t) async {
      final h = t.ensureSemantics();
      await pumpKb(t);
      final sun = t.getSemantics(key('מצב שמש')).getSemanticsData();
      expect(sun.hasFlag(SemanticsFlag.hasToggledState), isTrue);
      expect(sun.hasFlag(SemanticsFlag.hasSelectedState), isFalse);
      final tab = t.getSemantics(key('מקלדת אותיות')).getSemanticsData();
      expect(tab.hasFlag(SemanticsFlag.isSelected), isTrue);
      await t.tap(key('החלף לאנגלית'));
      await t.pump();
      final shift = t.getSemantics(key('Shift')).getSemanticsData();
      expect(shift.hasFlag(SemanticsFlag.hasToggledState), isTrue);
      h.dispose();
    });
  });

  group('state / async', () {
    testWidgets('S1 a cancelled long-press stops the backspace repeat', (t) async {
      final c = await pumpKb(t, text: 'א' * 200);
      final g = await t.startGesture(t.getCenter(key('מחק').first));
      await t.pump(const Duration(milliseconds: 600)); // long-press fires, repeat starts
      await g.cancel();
      final after = c.text.length;
      await t.pump(const Duration(seconds: 2));
      expect(c.text.length, after, reason: 'repeat kept deleting after cancel');
    });
    testWidgets('S1 switching mode mid-press stops the repeat', (t) async {
      final c = await pumpKb(t, text: 'א' * 200);
      final g = await t.startGesture(t.getCenter(key('מחק').first));
      await t.pump(const Duration(milliseconds: 600));
      st(t).update(() => st(t).mode = MonsterField.qty);
      await t.pump();
      final after = c.text.length;
      await t.pump(const Duration(seconds: 2));
      await g.up();
      expect(c.text.length, after);
    });
    testWidgets('S3 a late clipboard answer after unmount writes nothing', (t) async {
      final gate = Completer<Object?>();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          await gate.future;
          return {'text': '0501234567'};
        }
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final c = await pumpKb(t, kind: MonsterField.phone);
      await t.tap(key('הדבק מספר'));
      await t.pumpWidget(const SizedBox());
      gate.complete(null);
      await t.pumpAndSettle();
      expect(c.text, '');
    });
    testWidgets('S4 phone mode does not wipe non-phone text', (t) async {
      final c = await pumpKb(t, kind: MonsterField.phone, text: 'דני');
      await t.tap(key('5'));
      await t.pump();
      expect(c.text, startsWith('דני'));
    });
    testWidgets('S6 a selection past the end never throws', (t) async {
      final c = await pumpKb(t, text: 'ab');
      c.value = const TextEditingValue(text: 'ab', selection: TextSelection.collapsed(offset: 5));
      await t.tap(key('מחק').first);
      await t.tap(key('ש').first);
      expect(t.takeException(), isNull);
    });
    testWidgets('S7 an absurd number never writes Infinity', (t) async {
      final c = await pumpKb(t, kind: MonsterField.qty, text: '9' * 400);
      await t.tap(key('הוסף 1'));
      await t.pump();
      expect(c.text, isNot(contains('Infinity')));
    });
    testWidgets('S2 controller changed during another widget\'s build does not throw', (t) async {
      final c = TextEditingController(text: 'a');
      t.view.physicalSize = const Size(390 * 3, 900 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      var gen = 0;
      late StateSetter rebuild;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            StatefulBuilder(builder: (ctx, set) {
              rebuild = set;
              if (gen > 0) c.text = 'gen$gen'; // writes the shared controller DURING build of a sibling
              return const SizedBox(height: 10);
            }),
            Expanded(child: MonsterKeyboard(controller: c, sound: false, haptics: false, onSubmit: () {})),
          ]),
        ),
      ));
      rebuild(() => gen = 1);
      await t.pump();
      await t.pump();
      expect(t.takeException(), isNull);
      expect(c.text, 'gen1');
    });
  });
}
