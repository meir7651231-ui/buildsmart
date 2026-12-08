// TEMP demo entry (NOT shipped, not the app's main). A focused showcase of the
// MONSTER_KB construction-site keyboard: a site-order form whose five fields
// (search · qty · measure · price · phone) each open the keyboard in its own
// layout. The live app is untouched — MonsterKeyboard only replaces the legacy
// keyboard when built with --dart-define=MONSTER_KB=true.
//
// Run:  flutter run -d web-server -t lib/_app_monster_demo.dart
// Build: flutter build web --release -t lib/_app_monster_demo.dart --no-web-resources-cdn
import 'package:buildsmart/widgets/smart_input/monster/monster_engine.dart';
import 'package:buildsmart/widgets/smart_input/monster/monster_keyboard.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';

void main() => runApp(const MonsterDemoApp());

class MonsterDemoApp extends StatefulWidget {
  const MonsterDemoApp({super.key});
  @override
  State<MonsterDemoApp> createState() => _MonsterDemoAppState();
}

class _MonsterDemoAppState extends State<MonsterDemoApp> {
  bool dark = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'BuildSmart · מקלדת שטח',
        theme: ThemeData(fontFamily: 'Heebo', useMaterial3: true, brightness: dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: _DemoForm(dark: dark, onTheme: () => setState(() => dark = !dark)),
      );
}

class _DemoForm extends StatefulWidget {
  const _DemoForm({required this.dark, required this.onTheme});
  final bool dark;
  final VoidCallback onTheme;
  @override
  State<_DemoForm> createState() => _DemoFormState();
}

class _DemoFormState extends State<_DemoForm> {
  static const _fields = [
    ('חיפוש מוצר / מק״ט', MonsterField.text, Icons.search),
    ('כמות', MonsterField.qty, Icons.add_box_outlined),
    ('מידה', MonsterField.measure, Icons.straighten),
    ('מחיר ליחידה', MonsterField.price, Icons.payments_outlined),
    ('טלפון מנהל עבודה', MonsterField.phone, Icons.phone_outlined),
  ];
  final _ctl = List.generate(_fields.length, (_) => TextEditingController());
  int _focus = 0;

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final ink = dark ? BsTokens.inkDark : BsTokens.inkLight;
    final card = dark ? BsTokens.cardDark : Colors.white;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0D0A06) : const Color(0xFFFAFAFA),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(children: [
              Expanded(child: Text('הזמנה לאתר · רמת גן 12', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink))),
              IconButton(
                tooltip: dark ? 'מצב בהיר' : 'מצב כהה',
                onPressed: widget.onTheme,
                icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, color: ink),
              ),
            ]),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _fields.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final (label, _, icon) = _fields[i];
                final on = i == _focus;
                return Semantics(
                  button: true,
                  label: 'שדה $label',
                  child: GestureDetector(
                    onTap: () => setState(() => _focus = i),
                    child: Container(
                      height: 58,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: on ? const Color(0xFF1D4ED8) : (dark ? const Color(0xFF2E271D) : const Color(0xFFE9E2D9)), width: on ? 2 : 1),
                      ),
                      child: Row(children: [
                        Icon(icon, color: const Color(0xFFC2410C), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text(label, style: TextStyle(fontSize: 12, color: ink.withValues(alpha: .7))),
                            ValueListenableBuilder(
                              valueListenable: _ctl[i],
                              builder: (_, v, __) => Text(isolateNumbers(v.text) + (on ? '|' : ''),
                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
          MonsterKeyboard(
            key: ValueKey(_focus),
            controller: _ctl[_focus],
            kind: _fields[_focus].$2,
            suggestions: const ['מלט פורטלנד 25 ק״ג', 'מלט לבן 25 ק״ג', 'בלוק בטון 20 ס״מ', 'בלוק איטונג 10 ס״מ',
              'צינור PEX 16 מ״מ 100 מ׳', 'ברז כדורי ½"', 'דבק קרמיקה C2TE 25 ק״ג', 'קורת עץ 2"×4" 4 מ׳'],
            onScan: () => _ctl[0].text = 'מלט פורטלנד 25 ק״ג',
            onMic: () {},
            onSubmit: () => setState(() => _focus = (_focus + 1) % _fields.length),
          ),
        ]),
      ),
    );
  }
}
