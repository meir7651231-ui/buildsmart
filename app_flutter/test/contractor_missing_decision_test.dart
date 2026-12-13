// #contractor-missing-decision — the contractor side of the #81 two-sided
// shortage loop finally has an entry point.
//
// The supplier's picking sheet flags a line 'חסר' (`missLine` → the line goes
// `pendingDecision`, the order `heldForMissing`) and tells the supplier the
// contractor was notified — but `showContractorMissingDecisionSheet` had no
// caller, so the contractor could never decide and the order stayed held.
//
// These tests pin the three entry points in the contractor's orders world
// (store_screen.dart → הזמנות tab):
//   1. the order row — a 'פריט חסר' status pill; the tap still opens the
//      ordinary order sheet (a held order keeps its details);
//   2. the order sheet — header pill + amber banner + 'טיפול בפריט החסר'
//      button → the decision sheet (the PRIMARY entry point);
//   3. the purchase-history privacy gate — a held order stays reachable
//      through a notice that opens the decision sheet directly.
// It also pins the decision sheet's dark-theme legibility (it was dark ink on
// a dark surface).
//
// Harness shape: store_purchase_history_settings_test.dart (StoreScreen on an
// RTL surface, storeSectionProvider = orders), with the engine + fulfillment
// notifiers kept off SharedPreferences.

import 'package:buildsmart/screens/store_screen.dart'
    show
        StoreScreen,
        StoreSection,
        storeSearchQueryProvider,
        storeSectionProvider;
import 'package:buildsmart/state/orders_engine.dart';
import 'package:buildsmart/state/persona_fulfillment.dart';
import 'package:buildsmart/state/store_settings.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pill = 'פריט חסר';
const _title = 'פריט חסר — נדרשת החלטה';
const _action = 'טיפול בפריט החסר';
const _hidden = 'היסטוריית הרכישות מוסתרת';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// Mounts StoreScreen on the orders tab. [orders] = how many contractor
  /// orders (two lines each) to place BEFORE the first frame; their ids are
  /// returned alongside the container.
  Future<(ProviderContainer, List<String>)> pumpOrders(
    WidgetTester t, {
    int orders = 1,
    Size size = const Size(440, 950),
    double textScale = 1.0,
    bool dark = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await t.binding.setSurfaceSize(size);
    addTearDown(() => t.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        ordersEngineProvider.overrideWith(
          (ref) => OrdersEngineNotifier(persist: false),
        ),
        fulfillmentProvider.overrideWith(
          (_) => FulfillmentNotifier(persist: false),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(storeSectionProvider.notifier).state = StoreSection.orders;
    final ids = <String>[
      for (var i = 0; i < orders; i++)
        container
            .read(ordersEngineProvider.notifier)
            .placeOrder(
              who: 'קבלן בדיקה',
              site: 'אתר בדיקה',
              items: 2,
              sum: 500,
              lines: const [
                OrderLineItem(name: 'ברז לכיור', emoji: '🚰', qty: 2, price: 200),
                OrderLineItem(name: 'צינור PEX', emoji: '🧵', qty: 5, price: 300),
              ],
            )
            .id,
    ];
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('he'),
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: StoreScreen()),
          ),
        ),
      ),
    );
    await settle(t);
    return (container, ids);
  }

  FulfillmentNotifier fn(ProviderContainer c) =>
      c.read(fulfillmentProvider.notifier);
  Fulfillment f(ProviderContainer c, String id) =>
      c.read(fulfillmentProvider)[id] ?? const Fulfillment();

  Future<void> hideHistory(WidgetTester t, ProviderContainer c) async {
    c
        .read(storeSettingsProvider.notifier)
        .update((s) => s.copyWith(purchaseHistory: false));
    await settle(t, 4);
  }

  /// Row → order sheet → banner button → decision sheet.
  Future<void> openDecision(WidgetTester t, String id) async {
    await t.tap(find.text(id));
    await settle(t);
    await t.tap(find.text(_action));
    await settle(t);
  }

  /// WCAG contrast ratio of two opaque colours.
  double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  Color textColor(WidgetTester t, Finder f) =>
      t.widget<Text>(f).style!.color!;

  group('order row (history visible)', () {
    testWidgets('non-held order → no pill, no banner (regression guard)', (
      t,
    ) async {
      final (_, ids) = await pumpOrders(t);
      expect(find.text(ids.single), findsOneWidget);
      expect(find.text(_pill), findsNothing);
      expect(find.text(_title), findsNothing);
      expect(find.text(_action), findsNothing);
      await t.tap(find.text(ids.single));
      await settle(t);
      expect(find.text('הזמנה ${ids.single}'), findsOneWidget);
      expect(find.text(_pill), findsNothing);
      expect(find.text(_title), findsNothing);
      expect(find.text(_action), findsNothing);
    });

    testWidgets('missLine → pill appears live; the row STILL opens the order '
        'sheet (header pill + banner), whose button opens the decision sheet', (
      t,
    ) async {
      final (c, ids) = await pumpOrders(t);
      final id = ids.single;
      expect(fn(c).missLine(id, 0), isTrue);
      await settle(t, 2);
      expect(f(c, id).heldForMissing, isTrue);
      expect(find.text(_pill), findsOneWidget);

      await t.tap(find.text(_pill)); // the pill is part of the row tap target
      await settle(t);
      // The ordinary order sheet — details intact — led by the banner.
      expect(find.text('הזמנה $id'), findsOneWidget);
      expect(find.text('ברז לכיור'), findsOneWidget);
      expect(find.text(_title), findsOneWidget);
      expect(find.text(_action), findsOneWidget);
      expect(find.text('הסר מההזמנה'), findsNothing);
      // Header pill agrees with the banner: row pill + header pill, and the
      // stage label is gone from both.
      expect(find.text(_pill), findsNWidgets(2));
      expect(find.text('התקבלה'), findsOneWidget); // timeline step only

      await t.tap(find.text(_action));
      await settle(t);
      expect(find.text(_title), findsNWidgets(2)); // banner + decision sheet
      expect(find.text('🔁 החלף מוצר'), findsOneWidget);
      expect(find.text('הסר מההזמנה'), findsOneWidget);
    });

    testWidgets('"הסר מההזמנה" → line cancelled, hold released; the decision '
        'sheet closes itself and the order sheet drops banner + pill in place', (
      t,
    ) async {
      final (c, ids) = await pumpOrders(t);
      final id = ids.single;
      fn(c).missLine(id, 0);
      await settle(t, 2);
      await openDecision(t, id);
      await t.tap(find.text('הסר מההזמנה'));
      await settle(t);

      expect(f(c, id).heldForMissing, isFalse);
      expect(f(c, id).missingResolved, isTrue);
      expect(f(c, id).lineStatus[0], LineStatus.cancelled);
      // Decision sheet popped; the order sheet underneath is still open and
      // already clean — no reopen needed.
      expect(find.text('הסר מההזמנה'), findsNothing);
      expect(find.text('הזמנה $id'), findsOneWidget);
      expect(find.text(_title), findsNothing);
      expect(find.text(_action), findsNothing);
      expect(find.text(_pill), findsNothing);
      await t.pump(const Duration(seconds: 6)); // let the toast expire
    });

    testWidgets('"🔁 החלף מוצר" → line replaced, hold released', (t) async {
      final (c, ids) = await pumpOrders(t);
      final id = ids.single;
      fn(c).missLine(id, 1);
      await settle(t, 2);
      await openDecision(t, id);
      await t.tap(find.text('🔁 החלף מוצר'));
      await settle(t);

      expect(f(c, id).lineStatus[1], LineStatus.replaced);
      expect(f(c, id).heldForMissing, isFalse);
      expect(f(c, id).missingResolved, isTrue);
      expect(find.text(_pill), findsNothing);
      expect(find.text(_action), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('two pending lines → the hold (and the decision sheet) stay '
        'until both are decided', (t) async {
      final (c, ids) = await pumpOrders(t);
      final id = ids.single;
      fn(c)
        ..missLine(id, 0)
        ..missLine(id, 1);
      await settle(t, 2);
      await openDecision(t, id);
      expect(find.text('הסר מההזמנה'), findsNWidgets(2));

      await t.tap(find.text('הסר מההזמנה').first);
      await settle(t);
      expect(f(c, id).heldForMissing, isTrue, reason: 'one line still pends');
      expect(find.text('הסר מההזמנה'), findsOneWidget); // sheet still open
      expect(find.text(_action), findsOneWidget); // banner still there
      expect(find.text(_pill), findsNWidgets(2));

      await t.tap(find.text('🔁 החלף מוצר'));
      await settle(t);
      expect(f(c, id).heldForMissing, isFalse);
      expect(f(c, id).lineStatus[0], LineStatus.cancelled);
      expect(f(c, id).lineStatus[1], LineStatus.replaced);
      expect(find.text('🔁 החלף מוצר'), findsNothing); // popped
      expect(find.text(_pill), findsNothing);
      expect(find.text(_action), findsNothing);
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('only the held order gets the pill / banner', (t) async {
      final (c, ids) = await pumpOrders(t, orders: 2);
      fn(c).missLine(ids.first, 0);
      await settle(t, 2);
      expect(find.text(_pill), findsOneWidget);
      await t.tap(find.text(ids.last));
      await settle(t);
      expect(find.text('הזמנה ${ids.last}'), findsOneWidget);
      expect(find.text(_title), findsNothing);
      expect(find.text(_pill), findsOneWidget); // still only the other row
    });

    testWidgets('search "פריט חסר" finds exactly the held order', (t) async {
      final (c, ids) = await pumpOrders(t, orders: 2);
      c.read(storeSearchQueryProvider.notifier).state = _pill;
      await settle(t, 2);
      expect(find.text(ids.first), findsNothing, reason: 'nothing held yet');
      expect(find.text(ids.last), findsNothing);

      fn(c).missLine(ids.first, 0);
      await settle(t, 2);
      expect(find.text(ids.first), findsOneWidget);
      expect(find.text(ids.last), findsNothing);

      fn(c).proceedWithout(ids.first, 0);
      await settle(t, 2);
      expect(find.text(ids.first), findsNothing, reason: 'released');
    });

    testWidgets('held row is ONE button node: says a decision is needed, '
        'without a duplicate pill label', (t) async {
      final handle = t.ensureSemantics();
      final (c, ids) = await pumpOrders(t);
      fn(c).missLine(ids.single, 0);
      await settle(t, 2);
      final node = t.getSemantics(find.text(ids.single));
      final data = node.getSemanticsData();
      expect(node, containsSemantics(isButton: true));
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.label, contains(_title));
      expect(data.label, contains(ids.single));
      expect(
        _pill.allMatches(data.label).length,
        1,
        reason: 'only inside the title — the pill is excluded: ${data.label}',
      );
      expect(node.rect.height, greaterThanOrEqualTo(48));
      handle.dispose();
    });
  });

  group('order sheet banner', () {
    testWidgets('hold landing while the sheet is open → header pill + banner '
        'appear live', (t) async {
      final (c, ids) = await pumpOrders(t);
      final id = ids.single;
      await t.tap(find.text(id));
      await settle(t);
      expect(find.text(_title), findsNothing);
      fn(c).missLine(id, 0);
      await settle(t, 2);
      expect(find.text(_title), findsOneWidget);
      expect(find.text(_action), findsOneWidget);
      expect(find.text(_pill), findsNWidgets(2));
    });

    testWidgets('banner action is a ≥48dp button with a Hebrew label; the '
        'banner (only) is a live region', (t) async {
      final handle = t.ensureSemantics();
      final (c, ids) = await pumpOrders(t);
      final id = ids.single;
      fn(c).missLine(id, 0);
      await settle(t, 2);
      await t.tap(find.text(id));
      await settle(t);
      final node = t.getSemantics(find.text(_action));
      final data = node.getSemanticsData();
      expect(node, containsSemantics(isButton: true));
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.label, 'טיפול בפריט החסר · הזמנה $id');
      expect(
        t.getSize(find.widgetWithText(FilledButton, _action)).height,
        greaterThanOrEqualTo(48),
      );
      final live = t.widgetList<Semantics>(
        find.ancestor(of: find.text(_title), matching: find.byType(Semantics)),
      ).where((s) => s.properties.liveRegion ?? false);
      expect(live, hasLength(1));
      handle.dispose();
    });
  });

  group('purchase-history privacy gate', () {
    testWidgets('OFF + no held order → nothing new is shown', (t) async {
      final (c, _) = await pumpOrders(t);
      await hideHistory(t, c);
      expect(find.text(_hidden), findsOneWidget);
      expect(find.text('הצג היסטוריה'), findsOneWidget);
      expect(find.text(_title), findsNothing);
      expect(find.text(_action), findsNothing);
      expect(find.text(_pill), findsNothing);
    });

    testWidgets('OFF + held order → notice above the gate opens the decision '
        'sheet DIRECTLY, and leaves once decided', (t) async {
      final (c, ids) = await pumpOrders(t, orders: 2);
      final id = ids.first;
      await hideHistory(t, c);
      fn(c).missLine(id, 0);
      await settle(t, 2);

      expect(find.text(_hidden), findsOneWidget);
      expect(find.text(_title), findsOneWidget);
      expect(find.text('הזמנה $id'), findsOneWidget);
      expect(find.text('הזמנה ${ids.last}'), findsNothing);
      expect(
        t.getTopLeft(find.text(_title)).dy,
        lessThan(t.getTopLeft(find.text(_hidden)).dy),
        reason: 'notice sits above the privacy message',
      );
      // The notice cards are not live regions (a list of them would spam).
      final live = t.widgetList<Semantics>(
        find.ancestor(of: find.text(_title), matching: find.byType(Semantics)),
      ).where((s) => s.properties.liveRegion ?? false);
      expect(live, isEmpty);

      await t.tap(find.text(_action));
      await settle(t);
      expect(find.text('הסר מההזמנה'), findsOneWidget);
      await t.tap(find.text('הסר מההזמנה'));
      await settle(t);
      expect(f(c, id).heldForMissing, isFalse);
      expect(f(c, id).lineStatus[0], LineStatus.cancelled);
      expect(find.text('הסר מההזמנה'), findsNothing); // sheet closed itself
      expect(find.text(_action), findsNothing); // notice gone
      expect(find.text(_hidden), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
    });
  });

  group('decision sheet legibility', () {
    for (final dark in [true, false]) {
      testWidgets('${dark ? 'dark' : 'light'} theme: title / line / amber hint '
          '/ remove label / close icon are ≥4.5:1 on the sheet surface', (
        t,
      ) async {
        final (c, ids) = await pumpOrders(t, dark: dark);
        final id = ids.single;
        fn(c).missLine(id, 0);
        await settle(t, 2);
        await openDecision(t, id);
        final surface =
            Theme.of(t.element(find.text('הסר מההזמנה'))).colorScheme.surface;
        expect(
          surface,
          dark ? BsTokens.cardDark : Colors.white,
          reason: 'the sheet/card background the ratios are computed against',
        );
        final fg = <String, Color>{
          'title': textColor(t, find.text(_title).last),
          'line name': textColor(
            t,
            find.descendant(
              of: find.byType(BottomSheet).last,
              matching: find.text('ברז לכיור'),
            ),
          ),
          'amber hint': textColor(t, find.textContaining('הספק ממתין להחלטתך')),
          'remove label': textColor(t, find.text('הסר מההזמנה')),
          'close icon': t.widget<Icon>(find.byIcon(Icons.close).last).color!,
        };
        for (final e in fg.entries) {
          if (dark) {
            expect(e.value, isNot(BsTokens.inkLight), reason: e.key);
          }
          expect(
            contrast(e.value, surface),
            greaterThanOrEqualTo(4.5),
            reason: '${e.key} ${e.value} on $surface',
          );
        }
        // The grey info panel: ink on its own panel colour.
        final info = find.textContaining('הזמנה: $id');
        final panel =
            (t
                        .widget<Container>(
                          find
                              .ancestor(
                                of: info,
                                matching: find.byType(Container),
                              )
                              .first,
                        )
                        .decoration!
                    as BoxDecoration)
                .color!;
        expect(contrast(textColor(t, info), panel), greaterThanOrEqualTo(4.5));
        if (!dark) {
          // Light theme unchanged for the colours that already passed.
          expect(fg['title'], BsTokens.inkLight);
          expect(fg['remove label'], BsTokens.inkLight);
          expect(fg['amber hint'], const Color(0xFF8A6D00));
          expect(fg['close icon'], BsTokens.mutedLight);
          expect(panel, BsTokens.bgLight);
        }
      });

      testWidgets('${dark ? 'dark' : 'light'} theme: resolved banner is '
          '≥4.5:1 (default in-sheet confirmation, popWhenResolved off)', (
        t,
      ) async {
        final (c, ids) = await pumpOrders(t, dark: dark);
        final id = ids.single;
        fn(c).missLine(id, 0);
        await settle(t, 2);
        await openDecision(t, id);
        // Resolve from the supplier-visible state, not via the sheet buttons,
        // so the sheet stays open and shows its resolved banner.
        fn(c).proceedWithout(id, 0);
        await settle(t, 2);
        final ok = find.textContaining('ההחלטה התקבלה');
        expect(ok, findsOneWidget);
        final bg =
            (t
                        .widget<Container>(
                          find
                              .ancestor(of: ok, matching: find.byType(Container))
                              .first,
                        )
                        .decoration!
                    as BoxDecoration)
                .color!;
        expect(contrast(textColor(t, ok), bg), greaterThanOrEqualTo(4.5));
      });
    }
  });

  group('responsive · 320px · dark', () {
    testWidgets('held row at textScale 2.0: no layout exception, ink is not '
        'dark-on-dark', (t) async {
      final (c, ids) = await pumpOrders(
        t,
        size: const Size(320, 640),
        textScale: 2,
        dark: true,
      );
      fn(c).missLine(ids.single, 0);
      await settle(t, 2);
      expect(t.takeException(), isNull);
      expect(find.text(_pill), findsOneWidget);
      final idInk = textColor(t, find.text(ids.single));
      expect(idInk, isNot(BsTokens.inkLight));
      expect(contrast(idInk, BsTokens.bgDark), greaterThanOrEqualTo(4.5));
    });

    // The order sheet has overflows of its own at 320px × 2.0 that predate
    // this change (status timeline, totals rows), so header pill + banner are
    // pinned at 320px × 1.3: they must add no exception to the un-held sheet.
    testWidgets('order sheet header pill + banner add no layout exception '
        '(textScale 1.3), and the decision sheet opens cleanly', (t) async {
      final (c, ids) = await pumpOrders(
        t,
        size: const Size(320, 640),
        textScale: 1.3,
        dark: true,
      );
      await t.tap(find.text(ids.single));
      await settle(t);
      final before = t.takeException();
      fn(c).missLine(ids.single, 0);
      await settle(t, 2);
      final after = t.takeException();
      expect(find.text(_action), findsOneWidget);
      expect(after, isNull, reason: 'banner introduced: $after (sheet: $before)');
      await t.tap(find.text(_action));
      await settle(t);
      expect(t.takeException(), isNull);
      expect(find.text('הסר מההזמנה'), findsOneWidget);
    });

    testWidgets('privacy-gate notices (two held orders) at textScale 2.0: no '
        'layout exception, incl. the decision sheet', (t) async {
      final (c, ids) = await pumpOrders(
        t,
        orders: 2,
        size: const Size(320, 640),
        textScale: 2,
        dark: true,
      );
      await hideHistory(t, c);
      fn(c)
        ..missLine(ids.first, 0)
        ..missLine(ids.last, 0);
      await settle(t, 2);
      expect(t.takeException(), isNull);
      expect(find.text(_title), findsWidgets);
      await t.tap(find.text(_action).first);
      await settle(t);
      expect(t.takeException(), isNull);
      expect(find.text('הסר מההזמנה'), findsOneWidget);
      await t.tap(find.byTooltip('סגור').last); // the sheet's ≥48dp close
      await settle(t);
      // Notices + privacy message share one scrollable: drag to the end.
      await t.scrollUntilVisible(
        find.text('הצג היסטוריה'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await settle(t, 2);
      expect(t.takeException(), isNull);
      expect(find.text(_hidden), findsOneWidget);
    });

    testWidgets('pill: dark amber pair in dark, AA amber in light', (t) async {
      final (c, ids) = await pumpOrders(t, dark: true);
      fn(c).missLine(ids.single, 0);
      await settle(t, 2);
      expect(textColor(t, find.text(_pill)), const Color(0xFFFFE08A));
    });

    testWidgets('pill: light theme ink is #6B5400 (6.62:1 on #FFF4D6)', (
      t,
    ) async {
      final (c, ids) = await pumpOrders(t);
      fn(c).missLine(ids.single, 0);
      await settle(t, 2);
      final ink = textColor(t, find.text(_pill));
      expect(ink, const Color(0xFF6B5400));
      expect(
        contrast(ink, const Color(0xFFFFF4D6)),
        greaterThanOrEqualTo(4.5),
      );
    });
  });
}
