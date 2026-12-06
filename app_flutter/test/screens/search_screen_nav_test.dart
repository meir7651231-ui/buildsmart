// SEARCH → SCREEN NAVIGATION (STATUS v6.88 deferred "dead-code search-nav").
// A SearchType.screen hit used to only narrow the dive query to its own title;
// SuppliersScreen (and LipskeyBrandScreen behind it) had no entry point at all.
// Now a screen hit with a same-label verified KbDestination navigates, and
// 'ספקים ומותגים' is such a destination.

import 'package:buildsmart/data/search_index.dart';
import 'package:buildsmart/screens/catalog_screen.dart'
    show keyboardDiveQueryProvider, openSearchEntry;
import 'package:buildsmart/screens/keyboard_destinations.dart'
    show kbDestinationByLabel;
import 'package:buildsmart/screens/lipskey_brand_screen.dart';
import 'package:buildsmart/screens/suppliers_screen.dart';
import 'package:buildsmart/state/app_profile.dart' show kProfileEmptyCatalog;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _suppliers = 'ספקים ומותגים';

SearchEntry _entry(String title) =>
    kSearchIndex.firstWhere((e) => e.title == title);

Future<ProviderContainer> _pumpTapper(
  WidgetTester tester,
  SearchEntry entry,
) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => openSearchEntry(ref, context, entry),
                child: const Text('tap'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the suppliers search entry is a SCREEN with a matching destination', () {
    expect(_entry(_suppliers).type, SearchType.screen);
    if (kProfileEmptyCatalog) {
      expect(kbDestinationByLabel(_suppliers), isNull,
          reason: 'clean shell has no catalog ⇒ no suppliers destination');
    } else {
      expect(kbDestinationByLabel(_suppliers), isNotNull);
    }
  });

  testWidgets('tapping the suppliers SCREEN hit opens SuppliersScreen and '
      'clears the dive query', (tester) async {
    if (kProfileEmptyCatalog) return;
    final c = await _pumpTapper(tester, _entry(_suppliers));
    c.read(keyboardDiveQueryProvider.notifier).state = 'ספקים';

    await tester.tap(find.text('tap'));
    await tester.pumpAndSettle();

    expect(find.byType(SuppliersScreen), findsOneWidget);
    expect(c.read(keyboardDiveQueryProvider), '');

    // LipskeyBrandScreen is reachable from there (no longer orphaned).
    await tester.tap(find.text('ליפסקי ברקן').first);
    await tester.pumpAndSettle();
    expect(find.byType(LipskeyBrandScreen), findsOneWidget);
  });

  testWidgets('a screen hit WITHOUT a same-label destination still narrows',
      (tester) async {
    final unrouted = kSearchIndex.firstWhere(
      (e) => e.type == SearchType.screen && kbDestinationByLabel(e.title) == null,
    );
    final c = await _pumpTapper(tester, unrouted);

    await tester.tap(find.text('tap'));
    await tester.pumpAndSettle();

    expect(c.read(keyboardDiveQueryProvider), unrouted.title);
    expect(find.text('tap'), findsOneWidget, reason: 'no navigation happened');
  });

  testWidgets('a non-screen hit (category) narrows the dive, never navigates',
      (tester) async {
    final cat = kSearchIndex.firstWhere((e) => e.type != SearchType.screen);
    final c = await _pumpTapper(tester, cat);

    await tester.tap(find.text('tap'));
    await tester.pumpAndSettle();

    expect(c.read(keyboardDiveQueryProvider), cat.title);
  });
}
