// SYSTEM BACK inside the shell's in-tab drills — verified WITHOUT a device.
//
// The catalog / smart-tree / department drills are providers, not routes, so an
// Android hardware/gesture BACK from inside a drill used to fall through the
// root Navigator to `SystemNavigator.pop` and CLOSE THE APP. [ShellBackScope]
// consumes BACK while the visible tab has a drill level open and steps up one
// level. BACK is delivered the way the engine delivers it (`popRoute` on
// `flutter/navigation`), and `SystemNavigator.pop` is recorded on the platform
// channel — so "the app closed" is asserted, not assumed.

import 'package:buildsmart/data/catalog_tree.dart';
import 'package:buildsmart/screens/catalog_screen.dart';
import 'package:buildsmart/screens/departments_screen.dart';
import 'package:buildsmart/screens/shell_back_scope.dart';
import 'package:buildsmart/state/dial_state.dart';
import 'package:buildsmart/state/help_mode.dart';
import 'package:buildsmart/state/keyboard_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = CatalogNode(id: 'a', title: 'אינסטלציה', emoji: '🚰');
const _b = CatalogNode(id: 'b', title: 'ברכיים', emoji: '🔧');
const _tool = CatalogNode(
    id: 'dept-cat.x', title: 'כלי ריתוך PPR', emoji: '🧰', lipskeyCategory: 'x');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int appExits;

  setUp(() {
    appExits = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') appExits++;
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<ProviderContainer> pump(WidgetTester tester,
      {bool withScope = true}) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const body = Center(child: Text('tabs'));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: ShellBackScope(child: body)),
        ),
      ),
    );
    return container;
  }

  Future<void> pressSystemBack(WidgetTester tester) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  testWidgets('no drill open → BACK closes the app (unchanged)', (tester) async {
    await pump(tester);
    await pressSystemBack(tester);
    expect(appExits, 1);
  });

  testWidgets('בית: BACK steps the catalog drill up ONE level at a time',
      (tester) async {
    final c = await pump(tester);
    c.read(catalogTreePathProvider.notifier).state = const [_a, _b];
    c.read(catalogTreeQueryProvider.notifier).state = 'ברך';
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), const [_a]);
    expect(c.read(catalogTreeQueryProvider), '',
        reason: 'the level-scoped query does not leak into the parent level');
    expect(appExits, 0, reason: 'BACK inside a drill must not close the app');

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), isEmpty);
    expect(appExits, 0);

    await pressSystemBack(tester);
    expect(appExits, 1, reason: 'at the top level BACK leaves the app');
  });

  testWidgets('בית: BACK drops the last facet before leaving the leaf',
      (tester) async {
    final c = await pump(tester);
    c.read(catalogTreePathProvider.notifier).state = const [_a, _b];
    c.read(catalogFacetProvider.notifier).state = const ['50', '90°'];
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(catalogFacetProvider), const ['50']);
    expect(c.read(catalogTreePathProvider), const [_a, _b]);

    await pressSystemBack(tester);
    expect(c.read(catalogFacetProvider), isEmpty);
    expect(c.read(catalogTreePathProvider), const [_a, _b]);

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), const [_a]);
    expect(appExits, 0);
  });

  testWidgets('בית: BACK leaves an open smart-tree category', (tester) async {
    final c = await pump(tester);
    c.read(catalogSectionProvider.notifier).state = 'עץ חכם';
    c.read(smartTreeCatProvider.notifier).state = 'כיורים';
    c.read(smartTreeQueryProvider.notifier).state = 'כיור';
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(smartTreeCatProvider), isNull);
    expect(c.read(smartTreeQueryProvider), '');
    expect(appExits, 0);

    await pressSystemBack(tester);
    expect(appExits, 1);
  });

  testWidgets('מחלקות: drill → department headings → grid → exit',
      (tester) async {
    final c = await pump(tester);
    c.read(mainTabProvider.notifier).state = 1;
    c.read(homeDepartmentProvider.notifier).state = 'אינסטלציה';
    c.read(catalogTreePathProvider.notifier).state = const [_a];
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), isEmpty);
    expect(c.read(homeDepartmentProvider), 'אינסטלציה',
        reason: 'first BACK returns to the department, not the grid');

    await pressSystemBack(tester);
    expect(c.read(homeDepartmentProvider), isNull);
    expect(appExits, 0);

    await pressSystemBack(tester);
    expect(appExits, 1);
  });

  testWidgets('מחלקות: a TOOL department root closes the department',
      (tester) async {
    // A tool department's root IS its seeded one-node path; emptying the path
    // would show the unscoped home landing under the department's scope bar.
    final c = await pump(tester);
    c.read(mainTabProvider.notifier).state = 1;
    c.read(homeDepartmentProvider.notifier).state = 'כלי עבודה חשמלי';
    c.read(catalogTreePathProvider.notifier).state = const [_tool];
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(homeDepartmentProvider), isNull);
    expect(c.read(catalogTreePathProvider), isEmpty);
    expect(appExits, 0);
  });

  testWidgets('מחלקות: BACK leaves «כל המוצרים ברצף» before the department',
      (tester) async {
    final c = await pump(tester);
    c.read(mainTabProvider.notifier).state = 1;
    c.read(homeDepartmentProvider.notifier).state = 'אינסטלציה';
    c.read(deptFlatProductsProvider.notifier).state = true;
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(deptFlatProductsProvider), isFalse);
    expect(c.read(homeDepartmentProvider), 'אינסטלציה');
    expect(appExits, 0);
  });

  testWidgets('a drill left behind on a HIDDEN tab is not popped',
      (tester) async {
    // The bottom nav keeps catalogTreePathProvider when switching to
    // עדכונים / חנות — BACK there must not silently pop the unseen drill.
    final c = await pump(tester);
    c.read(catalogTreePathProvider.notifier).state = const [_a, _b];
    c.read(mainTabProvider.notifier).state = 3;
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), const [_a, _b]);
    expect(appExits, 1);
  });

  testWidgets('keyboard open → the scope does not block (keyboard owns BACK)',
      (tester) async {
    // The Navigator is asked BEFORE the keyboard's own didPopRoute. A blocking
    // scope here would swallow the BACK that should close the keyboard.
    final c = await pump(tester);
    c.read(catalogTreePathProvider.notifier).state = const [_a, _b];
    c.read(keyboardOverlayOpenProvider.notifier).state = true;
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), const [_a, _b],
        reason: 'the drill is untouched while the keyboard handles BACK');
  });

  testWidgets('"מצב היכרות" (content frozen) → the drill is not stepped',
      (tester) async {
    final c = await pump(tester);
    c.read(catalogTreePathProvider.notifier).state = const [_a, _b];
    c.read(helpModeProvider.notifier).state = true;
    await tester.pumpAndSettle();

    await pressSystemBack(tester);
    expect(c.read(catalogTreePathProvider), const [_a, _b]);
  });

  testWidgets('a pushed route is popped first; the drill stays', (tester) async {
    final c = await pump(tester);
    c.read(catalogTreePathProvider.notifier).state = const [_a, _b];
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('pushed'))));
    await tester.pumpAndSettle();
    expect(find.text('pushed'), findsOneWidget);

    await pressSystemBack(tester);
    expect(find.text('pushed'), findsNothing);
    expect(c.read(catalogTreePathProvider), const [_a, _b]);
    expect(appExits, 0);
  });
}
