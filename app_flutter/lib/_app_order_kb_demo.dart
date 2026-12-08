// TEMP demo entry (NOT shipped, not the app's main): the ORDER_KB order
// keyboard over the real app catalog, with a live cart strip above it.
//
// Run:   flutter run -d web-server -t lib/_app_order_kb_demo.dart
// Build: flutter build web --release -t lib/_app_order_kb_demo.dart --no-web-resources-cdn
import 'package:buildsmart/state/smart_cart.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:buildsmart/widgets/smart_input/keyboard/bs_keyboard_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() => runApp(const ProviderScope(child: OrderKbDemoApp()));

class OrderKbDemoApp extends StatelessWidget {
  const OrderKbDemoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'BuildSmart · מקלדת הזמנה',
        theme: ThemeData(fontFamily: 'Heebo', useMaterial3: true),
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const _Demo(),
      );
}

class _Demo extends ConsumerStatefulWidget {
  const _Demo();
  @override
  ConsumerState<_Demo> createState() => _DemoState();
}

class _DemoState extends ConsumerState<_Demo> {
  final _ctl = TextEditingController();
  final _focus = FocusNode();

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(smartCartProvider);
    final total = cart.fold<int>(0, (s, l) => s + l.total);
    return Scaffold(
      backgroundColor: const Color(0xFFF3F0EB),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(children: [
              const Expanded(
                child: Text('מה צריך לאתר?', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: BsTokens.inkLight)),
              ),
              Text('${cart.length} שורות · ₪$total', style: const TextStyle(fontWeight: FontWeight.w800, color: BsTokens.inkLight)),
            ]),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Icon(Icons.search, color: BsTokens.brand),
              const SizedBox(width: 8),
              Expanded(
                child: ValueListenableBuilder(
                  valueListenable: _ctl,
                  builder: (_, v, __) => Text(v.text.isEmpty ? 'הקלידו שם מוצר…' : v.text,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: v.text.isEmpty ? Colors.black38 : BsTokens.inkLight)),
                ),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              for (final l in cart.reversed)
                ListTile(
                  dense: true,
                  leading: Text(l.productEmoji, style: const TextStyle(fontSize: 20)),
                  title: Text(l.productName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text('${l.productQty} · ₪${l.total}', style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
            ]),
          ),
          BsKeyboardHost(controller: _ctl, focusNode: _focus, forceShow: true, forceOrder: true, onSend: () {}),
        ]),
      ),
    );
  }
}
