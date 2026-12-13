// AI-hub grid — readable + non-overflowing where the old fixed-aspect tiles broke:
// a 320px phone, large text, and the dark theme (light ink on a dark card ≈ 1:1).
import 'package:buildsmart/screens/ai_hub_screen.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester t, {
  required Size size,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ThemeData(
          brightness: brightness,
          fontFamily: 'Heebo',
          colorScheme: ColorScheme.fromSeed(
            seedColor: BsTokens.brand,
            brightness: brightness,
            surface: brightness == Brightness.dark
                ? BsTokens.cardDark
                : Colors.white,
          ),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: const AIHubScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('320px wide — no tile overflows', (t) async {
    await _pump(t, size: const Size(320, 640));
    expect(t.takeException(), isNull);
    expect(find.byType(AiFinTile), findsWidgets);
  });

  testWidgets('320px wide at text scale 1.3 — no tile overflows', (t) async {
    await _pump(t, size: const Size(320, 640), textScale: 1.3);
    expect(t.takeException(), isNull);
  });

  testWidgets('390px wide at text scale 1.5 — no tile overflows', (t) async {
    await _pump(t, size: const Size(390, 844), textScale: 1.5);
    expect(t.takeException(), isNull);
  });

  testWidgets('dark theme — tile title/sub use the dark ink pair, not light ink',
      (t) async {
    await _pump(t, size: const Size(390, 844), brightness: Brightness.dark);
    final tile = find.byType(AiFinTile).first;
    final texts = t
        .widgetList<Text>(find.descendant(of: tile, matching: find.byType(Text)))
        .toList();
    // [emoji, title, sub]
    expect(texts[1].style!.color, BsTokens.inkDark);
    expect(texts[2].style!.color, BsTokens.mutedDark);
  });

  testWidgets('light theme — ink unchanged (byte-identical tokens)', (t) async {
    await _pump(t, size: const Size(390, 844));
    final tile = find.byType(AiFinTile).first;
    final texts = t
        .widgetList<Text>(find.descendant(of: tile, matching: find.byType(Text)))
        .toList();
    expect(texts[1].style!.color, BsTokens.inkLight);
    expect(texts[2].style!.color, BsTokens.mutedLight);
  });

  testWidgets('every tile is announced as a button', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t, size: const Size(390, 844));
    expect(
      t.getSemantics(find.byType(AiFinTile).first),
      containsSemantics(isButton: true),
    );
    handle.dispose();
  });
}
