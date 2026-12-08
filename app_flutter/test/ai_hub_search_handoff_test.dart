// 🎙️/📷 AI-hub → live search hand-off.
// The voice tile and the unknown-barcode fallback used to write the removed
// search-bar's `searchQueryProvider`, which NOTHING reads — the transcript was
// dropped and the user landed on the plain home tab. They now drive the live
// query (`keyboardDiveQueryProvider`) that the catalog body actually renders.
import 'package:buildsmart/screens/ai_hub_screen.dart' show pushHubSearchQuery;
import 'package:buildsmart/screens/catalog_screen.dart'
    show diveResultsProvider, keyboardDiveQueryProvider;
import 'package:buildsmart/state/dial_state.dart' show mainTabProvider;
import 'package:buildsmart/state/keyboard_overlay.dart'
    show keyboardOverlayOpenProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Runs [pushHubSearchQuery] with a real [WidgetRef] and returns the container.
  Future<ProviderContainer> push(WidgetTester t, String query,
      {int startTab = 2,}) async {
    late WidgetRef captured;
    await t.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            captured = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(Consumer)));
    c.read(mainTabProvider.notifier).state = startTab;
    pushHubSearchQuery(captured, query);
    return c;
  }

  testWidgets('a spoken transcript becomes the LIVE search and surfaces products',
      (t) async {
    final c = await push(t, 'ברז');

    expect(c.read(keyboardDiveQueryProvider), 'ברז');
    expect(c.read(diveResultsProvider), isNotEmpty,
        reason: 'the catalog body renders diveResultsProvider',);
    expect(c.read(mainTabProvider), 0, reason: 'results render on the home tab');
  });

  testWidgets('the keyboard opens with the results (its close handle is the one '
      'place that clears the live query)', (t) async {
    final c = await push(t, 'ברז');
    expect(c.read(keyboardOverlayOpenProvider), isTrue);
  });

  testWidgets('the query is trimmed (a recognizer hands back padded text)',
      (t) async {
    final c = await push(t, '  צינור 32 ');
    expect(c.read(keyboardDiveQueryProvider), 'צינור 32');
  });

  testWidgets('an empty / whitespace transcript changes nothing', (t) async {
    final c = await push(t, '   ');
    expect(c.read(keyboardDiveQueryProvider), '');
    expect(c.read(keyboardOverlayOpenProvider), isFalse);
    expect(c.read(mainTabProvider), 2);
  });
}
