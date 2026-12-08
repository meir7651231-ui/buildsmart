import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bs_d2c/product_card.dart';

Future<void> _fonts() async {
  final l = FontLoader('Heebo');
  for (final f in ['Heebo-Regular', 'Heebo-Bold', 'Heebo-ExtraBold']) {
    l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
  }
  await l.load();
  final root = Platform.environment['FLUTTER_ROOT']!;
  final mi = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(
      File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await mi.load();
}

Widget _host(Brightness b) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Heebo', brightness: b, useMaterial3: true),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: b == Brightness.dark ? const Color(0xFF141009) : const Color(0xFFFAFAFA),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              ProductCard(name: 'מלט פורטלנד 25 ק״ג', brand: 'נשר', price: '₪32.90', stockLabel: 'במלאי · 340 יח׳', stock: StockLevel.inStock, swatch: const Color(0xFFC9C2B6), onAdd: () {}),
              const SizedBox(height: 10),
              ProductCard(name: 'צינור PEX 16 מ״מ · 100 מ׳', brand: 'פולירול', price: '₪289.00', stockLabel: 'נשארו 6', stock: StockLevel.low, swatch: const Color(0xFFFB923C), onAdd: () {}),
              const SizedBox(height: 10),
              ProductCard(name: 'ברז פרח למטבח', brand: 'חמת', price: '₪189.00', stockLabel: 'אזל · חוזר ב-12.12', stock: StockLevel.out, swatch: const Color(0xFFB8B8B8), onAdd: () {}),
            ]),
          ),
        ),
      ),
    );

void main() {
  setUpAll(_fonts);
  for (final b in Brightness.values) {
    testWidgets('product card golden ${b.name}', (t) async {
      t.view.physicalSize = const Size(390 * 2, 400 * 2);
      t.view.devicePixelRatio = 2;
      final h = t.ensureSemantics();
      await t.pumpWidget(_host(b));
      await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/product_card_${b.name}.png'));
      final sem = t.getSemantics(find.byType(ProductCard).first);
      expect(sem.label, contains("₪32.90"));
      h.dispose();
    });
  }
}
