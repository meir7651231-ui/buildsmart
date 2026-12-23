// Nightly 2026-12-22 — the "save refused, profile not read yet" toast.
import 'package:buildsmart/widgets/profile_save_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _pump(WidgetTester tester, ThemeMode mode) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      themeMode: mode,
      darkTheme: ThemeData.dark(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  return ctx;
}

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('refused save: the honest message, fits 320px, stays 5s '
        '($mode)', (tester) async {
      final ctx = await _pump(tester, mode);
      showProfileSaveFailedToast(
        ctx,
        refusedUnread: true,
        otherwise: 'התמונה גדולה מדי — לא נשמרה',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(kProfileUnreadSaveMsg), findsOneWidget);
      expect(find.text('התמונה גדולה מדי — לא נשמרה'), findsNothing);
      expect(tester.takeException(), isNull, reason: 'no overflow at 320px');
      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.duration, kProfileUnreadToastDuration);
      // White text on the dark pill in both themes — readable either way.
      final text = tester.widget<Text>(find.text(kProfileUnreadSaveMsg));
      expect(text.style!.color, Colors.white);
      expect(bar.backgroundColor!.computeLuminance(), lessThan(0.1));
    });
  }

  testWidgets('any other failure keeps its own message and the default '
      'duration', (tester) async {
    final ctx = await _pump(tester, ThemeMode.light);
    showProfileSaveFailedToast(
      ctx,
      refusedUnread: false,
      otherwise: 'התמונה גדולה מדי — לא נשמרה',
    );
    await tester.pump();
    expect(find.text('התמונה גדולה מדי — לא נשמרה'), findsOneWidget);
    expect(find.text(kProfileUnreadSaveMsg), findsNothing);
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.duration, lessThan(kProfileUnreadToastDuration));
  });
}
