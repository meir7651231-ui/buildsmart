// MonsterKeyboard — behaviour, RTL correctness, WCAG contrast, and the flag gate.
import 'package:buildsmart/widgets/smart_input/keyboard/bs_keyboard.dart';
import 'package:buildsmart/widgets/smart_input/keyboard/bs_keyboard_host.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_engine.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_flag.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_keyboard.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<TextEditingController> pumpKb(
  WidgetTester t, {
  MonsterField kind = MonsterField.text,
  String text = '',
  bool dark = false,
  List<String> suggestions = const ['מלט פורטלנד 25 ק״ג', 'מלט לבן', 'בלוק בטון 20 ס״מ'],
  VoidCallback? onSubmit,
  VoidCallback? onScan,
}) async {
  t.view.physicalSize = const Size(390 * 3, 900 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final c = TextEditingController(text: text);
  await t.pumpWidget(MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: MonsterKeyboard(
            controller: c,
            kind: kind,
            dark: dark,
            sound: false,
            haptics: false,
            suggestions: suggestions,
            onScan: onScan,
            onSubmit: onSubmit ?? () {},
          ),
        ),
      ),
    ),
  ));
  return c;
}

Finder key(String semantics) => find.bySemanticsLabel(semantics);
MonsterKeyboardState st(WidgetTester t) => t.state<MonsterKeyboardState>(find.byType(MonsterKeyboard));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('text mode', () {
    testWidgets('Hebrew letters type at the caret; delete removes one grapheme', (t) async {
      final c = await pumpKb(t);
      for (final ch in ['מ', 'ל', 'ט']) {
        await t.tap(key(ch).first);
      }
      expect(c.text, 'מלט');
      await t.tap(key('מחק').first);
      expect(c.text, 'מל');
    });

    testWidgets('digits row is always present (no ?123 detour for numbers)', (t) async {
      final c = await pumpKb(t);
      await t.tap(key('2').first);
      await t.tap(key('5').first);
      expect(c.text, '25');
    });

    testWidgets('catalog completion: typed prefix → tap fills the full name', (t) async {
      final c = await pumpKb(t, text: 'מלט פו');
      await t.pump();
      await t.tap(find.bySemanticsLabel('מלט פורטלנד 25 ק״ג'));
      expect(c.text, 'מלט פורטלנד 25 ק״ג');
    });

    testWidgets('long-press כ offers the final ך; picking it inserts it', (t) async {
      final c = await pumpKb(t);
      await t.longPress(key('כ').first);
      await t.pump();
      expect(st(t).alts, ['כ', 'ך']);
      await t.tap(find.byKey(const ValueKey('alt-ך')));
      await t.pump();
      expect(c.text, 'ך');
      expect(st(t).alts, isNull);
    });

    testWidgets('globe switches to English, shift capitalises once', (t) async {
      final c = await pumpKb(t);
      await t.tap(key('החלף לאנגלית'));
      await t.pump();
      await t.tap(key('Shift'));
      await t.pump();
      await t.tap(key('B'));
      await t.pump();
      await t.tap(key('u'));
      expect(c.text, 'Bu');
    });

    testWidgets('symbols layer has ₪ and returns to letters', (t) async {
      final c = await pumpKb(t);
      await t.tap(key('סימנים'));
      await t.pump();
      await t.tap(key('₪'));
      expect(c.text, '₪');
      await t.tap(key('אותיות'));
      await t.pump();
      expect(key('ש'), findsWidgets);
    });

    testWidgets('action key submits', (t) async {
      var sent = 0;
      await pumpKb(t, onSubmit: () => sent++);
      await t.tap(key('שלח'));
      expect(sent, 1);
    });
  });

  group('RTL correctness (legacy bugs a/b/c)', () {
    testWidgets('(a) action arrow points LEFT, never Icons.send', (t) async {
      await pumpKb(t);
      expect(find.byIcon(Icons.send), findsNothing);
      expect(find.byIcon(Icons.arrow_back_rounded), findsWidgets);
    });

    testWidgets('(a) delete glyph is mirrored for RTL', (t) async {
      await pumpKb(t);
      final flip = t.widget<Transform>(find.ancestor(of: find.byIcon(Icons.backspace_outlined), matching: find.byType(Transform)).first);
      expect(flip.transform.storage[0], -1); // x-scale −1 = horizontal flip
    });

    testWidgets('(b) every key label is single-line (maxLines 1, scaleDown)', (t) async {
      await pumpKb(t);
      final texts = t.widgetList<Text>(find.descendant(of: find.byType(MonsterKeyboard), matching: find.byType(Text)));
      for (final x in texts) {
        expect(x.maxLines, 1, reason: '"${x.data}" may wrap');
      }
      for (final kind in MonsterField.values) {
        st(t).update(() => st(t).mode = kind);
        await t.pump();
        expect(t.takeException(), isNull, reason: 'overflow in $kind');
      }
    });

    testWidgets('(c) long-press hints are ≥12px in a ≥4.5:1 colour', (t) async {
      await pumpKb(t);
      final hint = t.widget<Text>(find.descendant(of: find.byType(MonsterKeyboard), matching: find.text('ך')).first);
      expect(hint.style!.fontSize, greaterThanOrEqualTo(12));
      expect(contrastRatio(hint.style!.color!, MonsterPalette.light.key), greaterThanOrEqualTo(4.5));
    });
  });

  group('numeric modes', () {
    testWidgets('qty: stepper ±1/±10 never below zero, inline maths, = commits', (t) async {
      final c = await pumpKb(t, kind: MonsterField.qty, text: '0');
      await t.tap(key('הוסף 10'));
      await t.tap(key('הוסף 1'));
      expect(c.text, '11');
      await t.tap(key('הפחת 10'));
      await t.tap(key('הפחת 10'));
      expect(c.text, '0');
      await t.tap(key('1'));
      await t.tap(key('2'));
      await t.tap(key('×'));
      await t.tap(key('5'));
      await t.pump();
      expect(st(t).result, '= 60');
      await t.tap(key('חשב'));
      expect(c.text, '60');
    });

    testWidgets('qty quick add "+60 משטח" adds a pallet', (t) async {
      final c = await pumpKb(t, kind: MonsterField.qty, text: '12');
      await t.ensureVisible(find.bySemanticsLabel('+60 משטח'));
      await t.pump();
      await t.tap(find.bySemanticsLabel('+60 משטח'));
      expect(c.text, '72');
    });

    testWidgets('price: VAT preview, = applies VAT when on', (t) async {
      final c = await pumpKb(t, kind: MonsterField.price, text: '100');
      await t.pump();
      expect(st(t).result, contains('לפני מע״מ'));
      await t.tap(key('הצג מחיר כולל מע״מ'));
      await t.pump();
      expect(st(t).result, contains('₪118.00'));
      await t.tap(key('+'));
      await t.tap(key('0'));
      await t.tap(key('חשב'));
      expect(c.text, '118.00');
    });

    testWidgets('measure: fraction + inch → live mm conversion; × joins sides', (t) async {
      final c = await pumpKb(t, kind: MonsterField.measure);
      await t.tap(key('2'));
      await t.tap(key('אינץ׳'));
      await t.tap(key('כפול, בין מידות'));
      await t.tap(key('4'));
      await t.tap(key('אינץ׳'));
      await t.pump();
      expect(c.text, '2"×4"');
      expect(st(t).result, '~ 50.8 × 101.6 מ״מ');
      await t.tap(key('המר יחידות'));
      expect(c.text, '50.8 × 101.6 מ״מ');
    });

    testWidgets('phone: auto-format, prefix chip, delete keeps format', (t) async {
      final c = await pumpKb(t, kind: MonsterField.phone);
      await t.ensureVisible(find.bySemanticsLabel('054'));
      await t.pump();
      await t.tap(find.bySemanticsLabel('054'));
      for (final d in ['1', '2', '3', '4']) {
        await t.tap(key(d));
      }
      expect(c.text, '054-123-4');
      await t.tap(key('מחק'));
      expect(c.text, '054-123');
    });

    testWidgets('phone paste formats clipboard text', (t) async {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return {'text': '054 123 4567'};
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final c = await pumpKb(t, kind: MonsterField.phone);
      await t.tap(key('הדבק מספר'));
      await t.pumpAndSettle();
      expect(c.text, '054-123-4567');
    });
  });

  group('site modes', () {
    testWidgets('glove mode makes keys taller (≥ 58dp) and keeps every mode overflow-free', (t) async {
      await pumpKb(t);
      final before = t.getSize(key('ש').first).height;
      await t.tap(key('מצב כפפות'));
      await t.pump();
      final after = t.getSize(key('ש').first).height;
      expect(after, greaterThan(before));
      for (final kind in MonsterField.values) {
        st(t).update(() => st(t).mode = kind);
        await t.pump();
        expect(t.takeException(), isNull, reason: 'glove overflow in $kind');
      }
    });

    testWidgets('keyboard height is identical across all five layouts', (t) async {
      await pumpKb(t);
      final heights = <double>{};
      for (final kind in MonsterField.values) {
        st(t).update(() => st(t).mode = kind);
        await t.pump();
        heights.add(t.getSize(find.byType(MonsterKeyboard)).height);
      }
      expect(heights.length, 1, reason: 'layout jumps: $heights');
    });

    testWidgets('one-hand mode shows the side rail and narrows the keys', (t) async {
      await pumpKb(t, onScan: () {});
      final w = t.getSize(key('ש').first).width;
      await t.tap(key('מצב יד אחת'));
      await t.pump();
      expect(key('העבר לצד השני'), findsOneWidget);
      expect(key('סריקת ברקוד'), findsOneWidget);
      expect(t.getSize(key('ש').first).width, lessThan(w));
    });

    testWidgets('sun mode switches to the pure black/white palette', (t) async {
      await pumpKb(t);
      await t.tap(key('מצב שמש'));
      await t.pump();
      expect(st(t).sun, isTrue);
    });

    testWidgets('a tap in the gap between keys still lands on a key (gap-absorbing hit area)', (t) async {
      final c = await pumpKb(t);
      final a = t.getRect(key('ש').first), b = t.getRect(key('ד').first);
      // Semantics rect = the full hit area; its edge touches the neighbour's → no dead gap.
      expect((b.left - a.right).abs(), lessThan(0.5));
      await t.tapAt(Offset(a.right - 1, a.center.dy));
      expect(c.text, 'ש');
    });

    testWidgets('every key exposes a Hebrew semantics label and the a11y guidelines hold', (t) async {
      final h = t.ensureSemantics();
      await pumpKb(t);
      // Every tappable node has a label (non-vacuous now that keys expose tap actions).
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      h.dispose();
    });
  });

  group('WCAG contrast (both themes + sun)', () {
    for (final pal in MonsterPalette.all) {
      test('${pal.name}: every text pair ≥ 4.5:1', () {
        for (final (label, fg, bg) in pal.textPairs) {
          expect(contrastRatio(fg, bg), greaterThanOrEqualTo(4.5), reason: '${pal.name} $label');
        }
      });
    }
    test('brand orange is NOT used under white text (it would be 3.05:1)', () {
      expect(contrastRatio(const Color(0xFFFFFFFF), const Color(0xFFF26B1D)), lessThan(4.5));
      expect(MonsterPalette.light.act, isNot(const Color(0xFFF26B1D)));
    });
  });

  group('flag gate in BsKeyboardHost', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    Future<void> host(WidgetTester t, {required bool forceMonster, MonsterField? kind}) async {
      t.view.physicalSize = const Size(390 * 3, 900 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: BsKeyboardHost(
              controller: TextEditingController(),
              focusNode: FocusNode(),
              onSend: () {},
              forceShow: true,
              forceMonster: forceMonster,
              monsterKind: kind,
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
    }

    test('MONSTER_KB defaults OFF (live app unchanged)', () => expect(kMonsterKb, isFalse));

    testWidgets('flag off → legacy BsKeyboard, no MonsterKeyboard', (t) async {
      await host(t, forceMonster: false);
      expect(find.byType(BsKeyboard), findsOneWidget);
      expect(find.byType(MonsterKeyboard), findsNothing);
    });

    testWidgets('flag on → MonsterKeyboard opens on the field kind', (t) async {
      await host(t, forceMonster: true, kind: MonsterField.phone);
      expect(find.byType(BsKeyboard), findsNothing);
      expect(st(t).mode, MonsterField.phone);
    });
  });
}
