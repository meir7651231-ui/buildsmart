// The scanner's AppBar is fixed black. Its title and ✕ (the only way out of the
// screen) inherited the theme's onSurface — dark ink on black in the LIGHT
// theme (the default). Pins a readable foreground in both themes.
import 'package:buildsmart/screens/barcode_scanner.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    testWidgets(
      'scanner title + ✕ are readable on the black bar ($name theme)',
      (t) async {
        await t.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: theme, home: const BarcodeScanner()),
          ),
        );
        await t.pump();

        final bar = t.widget<AppBar>(find.byType(AppBar));
        final bg = bar.backgroundColor!;
        expect(bg, Colors.black);

        final close = find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.close),
        );
        expect(close, findsOneWidget);
        final iconColor = IconTheme.of(t.element(close)).color!;
        expect(
          _contrast(iconColor, bg),
          greaterThanOrEqualTo(4.5),
          reason: '✕ $iconColor on $bg',
        );

        final title = find.descendant(
          of: find.byType(AppBar),
          matching: find.text('סריקת ברקוד'),
        );
        expect(title, findsOneWidget);
        final titleColor = DefaultTextStyle.of(t.element(title)).style.color!;
        expect(
          _contrast(titleColor, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'title $titleColor on $bg',
        );
      },
    );
  }

  testWidgets('✕ and the manual-search button are named for screen readers', (
    t,
  ) async {
    await t.pumpWidget(
      const ProviderScope(child: MaterialApp(home: BarcodeScanner())),
    );
    await t.pumpAndSettle();
    expect(find.byTooltip('סגור'), findsOneWidget);
    expect(find.byTooltip('חפש לפי מק"ט'), findsOneWidget);
    // ≥48dp tap target on the confirm button.
    final size = t.getSize(find.byTooltip('חפש לפי מק"ט'));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets(
    'camera still starting → says so instead of a bare black screen',
    (t) async {
      await t.pumpWidget(
        const ProviderScope(child: MaterialApp(home: BarcodeScanner())),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('מפעיל מצלמה…'), findsOneWidget);
      expect(find.textContaining('אפשר גם להקליד'), findsOneWidget);
    },
  );

  testWidgets('the manual field stays ABOVE the on-screen keyboard', (t) async {
    const keyboard = 300.0;
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(360, 720),
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: BarcodeScanner(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final field = t.getRect(find.byType(TextField));
    expect(
      field.bottom,
      lessThanOrEqualTo(720 - keyboard),
      reason: 'field bottom ${field.bottom} is under the keyboard',
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('a typed מק"ט pops with the code via the search button', (
    t,
  ) async {
    String? result;
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () async => result = await openBarcodeScanner(context),
                  child: const Text('open'),
                ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), ' 12345 ');
    await t.tap(find.byTooltip('חפש לפי מק"ט'));
    await t.pumpAndSettle();
    expect(result, '12345');
  });
}
