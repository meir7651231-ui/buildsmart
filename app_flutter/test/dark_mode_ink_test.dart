// Guards the dark-mode TEXT regression (#darkmode-ink): dark-mode waves 1–16 made
// the SURFACES theme-aware (bgLight→scaffoldBackgroundColor, cardLight→surface)
// but left the text on const `BsTokens.inkLight` (#1A1A1A) / `mutedLight`. In dark
// mode that is near-black ink on `cardDark` (#1F1A13) — ~1:1 contrast, the title
// literally disappears. Fixed screens read ink via `bsInk(context)` /
// `bsMuted(context)` (lib/theme/app_theme.dart) — light mode byte-identical.
//
// This pumps each fixed screen under the DARK theme and asserts no rendered text
// still carries the light-only ink, and that light mode still does (no drift).
import 'dart:io' show Directory;
import 'dart:math' as math;

import 'package:buildsmart/data/repositories/claude_functions.dart';
import 'package:buildsmart/features/catalog_config/catalog_config_screen.dart';
import 'package:buildsmart/features/word_finder/word_finder_engine.dart'
    show divePoolBySku;
import 'package:buildsmart/screens/adapter_explain_screen.dart';
import 'package:buildsmart/screens/ai_assistant_screen.dart';
import 'package:buildsmart/screens/ai_finder_screen.dart';
import 'package:buildsmart/screens/alt_explain_screen.dart';
import 'package:buildsmart/screens/audit_screen.dart';
import 'package:buildsmart/screens/business_summary_screen.dart';
import 'package:buildsmart/screens/catalog_screen.dart' show catalogSectionProvider;
import 'package:buildsmart/screens/catalog_settings_screen.dart';
import 'package:buildsmart/screens/chat_settings_screen.dart';
import 'package:buildsmart/screens/chats_screen.dart';
import 'package:buildsmart/screens/coming_soon_screen.dart';
import 'package:buildsmart/screens/consent_modal.dart';
import 'package:buildsmart/screens/contractor_hr_sheet.dart';
import 'package:buildsmart/screens/courier_attendance_screen.dart';
import 'package:buildsmart/screens/courier_certs_screen.dart';
import 'package:buildsmart/screens/courier_dashboard_screen.dart';
import 'package:buildsmart/screens/courier_forms_screen.dart';
import 'package:buildsmart/screens/courier_profile_screen.dart';
import 'package:buildsmart/screens/courier_reports_tab.dart';
import 'package:buildsmart/screens/credit_explain_screen.dart';
import 'package:buildsmart/screens/daily_report_screen.dart';
import 'package:buildsmart/screens/finance_hub_sheets.dart';
import 'package:buildsmart/screens/home_shell.dart';
import 'package:buildsmart/screens/legal_screen.dart';
import 'package:buildsmart/screens/lipskey_brand_screen.dart';
import 'package:buildsmart/screens/lipskey_product_sheet.dart';
import 'package:buildsmart/screens/lipskey_products_screen.dart';
import 'package:buildsmart/screens/login_sheet.dart';
import 'package:buildsmart/screens/manager_copilot_screen.dart';
import 'package:buildsmart/screens/manager_dashboard_screen.dart';
import 'package:buildsmart/screens/manager_profile_screen.dart';
import 'package:buildsmart/screens/manager_screens_sheet.dart';
import 'package:buildsmart/screens/notif_settings_screen.dart';
import 'package:buildsmart/screens/notifications_screen.dart';
import 'package:buildsmart/screens/onboarding_screen.dart';
import 'package:buildsmart/screens/org_setup_wizard_screen.dart';
import 'package:buildsmart/screens/paired_explain_screen.dart';
import 'package:buildsmart/screens/persona_picking_sheet.dart';
import 'package:buildsmart/screens/profession_screen.dart';
import 'package:buildsmart/screens/profile_screen.dart';
import 'package:buildsmart/screens/projects_screen.dart';
import 'package:buildsmart/screens/quote_polish_screen.dart';
import 'package:buildsmart/screens/regression_panel_screen.dart';
import 'package:buildsmart/screens/reject_reason_screen.dart';
import 'package:buildsmart/screens/rewards_hub_screen.dart';
import 'package:buildsmart/screens/role_picker_sheet.dart';
import 'package:buildsmart/screens/site_hub_screen.dart';
import 'package:buildsmart/screens/smart_project_screen.dart';
import 'package:buildsmart/screens/store_dashboard_screen.dart';
import 'package:buildsmart/screens/store_settings_screen.dart';
import 'package:buildsmart/screens/studio/studio_screen.dart';
import 'package:buildsmart/screens/suppliers_screen.dart';
import 'package:buildsmart/screens/tasks_screen.dart';
import 'package:buildsmart/screens/welcome_screen.dart';
import 'package:buildsmart/screens/worker_app_screen.dart';
import 'package:buildsmart/screens/worker_attendance_screen.dart';
import 'package:buildsmart/screens/worker_forms_screen.dart';
import 'package:buildsmart/screens/worker_profile_screen.dart';
import 'package:buildsmart/screens/worker_reports_tab.dart';
import 'package:buildsmart/screens/worker_safety_screen.dart';
import 'package:buildsmart/screens/worker_settings_screen.dart';
import 'package:buildsmart/screens/worker_task_detail_sheet.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:buildsmart/state/worker_attendance.dart';
import 'package:buildsmart/state/dial_state.dart' show mainTabProvider;
import 'package:buildsmart/state/docs_readiness.dart'
    show docsGateOverrideProvider;
import 'package:buildsmart/state/manager_dashboard_state.dart'
    show managerTabProvider;
import 'package:buildsmart/state/product_favorites.dart' show productFavoritesProvider;
import 'package:buildsmart/state/recent_searches.dart' show recentSearchesProvider;
import 'package:buildsmart/state/studio/config_store.dart'
    show configStoreProvider;
import 'package:buildsmart/state/studio/edit_mode.dart'
    show studioCanEditProvider;
import 'package:buildsmart/state/studio/studio_nav.dart'
    show studioSelectedIdProvider;
import 'package:buildsmart/state/worker_notifs.dart' show workerNotifsProvider;
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'
    show FontLoader, MethodChannel, TextInputAction, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:buildsmart/screens/courier_portal_tab.dart';
import 'package:buildsmart/screens/worker_report_drilldowns.dart';
import 'package:buildsmart/screens/worker_employer_stock_sheet.dart';
import 'package:buildsmart/screens/courier_settings_screen.dart';
import 'package:buildsmart/screens/worker_equipment_checklist_sheet.dart';
import 'package:buildsmart/screens/worker_task_board_screen.dart';
import 'package:buildsmart/screens/contractor_attendance_sheet.dart';
import 'package:buildsmart/screens/role_request_sheet.dart';
import 'package:buildsmart/screens/worker_notifs_sheet.dart';
import 'package:buildsmart/screens/worker_today_strip.dart';
import 'package:buildsmart/screens/worker_payslips_sheet.dart';
import 'package:buildsmart/screens/store_documents_sheet.dart';
import 'package:buildsmart/screens/role_requests_inbox_screen.dart';
import 'package:buildsmart/screens/contractor_material_requests_sheet.dart';
import 'package:buildsmart/screens/manager_role_assign_sheet.dart';
import 'package:buildsmart/screens/persona_pod_sheet.dart';
import 'package:buildsmart/state/tasks_engine.dart';
import 'package:buildsmart/state/trades_store.dart';
import 'dart:convert';
import 'package:buildsmart/domain/trade_schema.dart';
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/screens/trade_builder/product_authoring_screen.dart';
import 'package:buildsmart/screens/trade_builder/connection_rule_studio.dart';
import 'package:buildsmart/screens/trade_builder/attribute_schema_editor.dart';
import 'package:buildsmart/screens/trade_builder/accessory_rule_editor.dart';
import 'package:buildsmart/screens/trade_builder/category_tree_editor.dart';
import 'package:buildsmart/screens/trade_builder/trade_define_step.dart';
import 'package:buildsmart/screens/trade_builder/trade_builder_home.dart';
import 'package:buildsmart/screens/studio_component_builder.dart';
import 'package:buildsmart/screens/studio_rules_screen.dart';
import 'package:buildsmart/screens/studio_screen.dart' as legacy_studio;
import 'package:buildsmart/screens/spec_copilot_screen.dart';
import 'package:buildsmart/screens/home_content_reorder.dart';
import 'package:buildsmart/screens/describe_to_cart_screen.dart';
import 'package:buildsmart/screens/intel/intel_tab.dart';
import 'package:buildsmart/features/word_finder/word_finder_flag.dart';
import 'package:buildsmart/features/word_finder/word_finder_screen.dart';
import 'package:buildsmart/features/catalog_config/wheel_picker.dart';
import 'package:buildsmart/widgets/signature_pad.dart';
import 'package:buildsmart/screens/contractor_tools_sheets.dart';
import 'package:buildsmart/screens/stock_screen.dart';
import 'package:buildsmart/screens/budget_screen.dart';
import 'package:buildsmart/screens/defects_sheet.dart';
import 'package:buildsmart/screens/trade_builder/trade_publish_sheet.dart';
import 'package:buildsmart/screens/customer_import_sheet.dart';
import 'package:buildsmart/screens/company_catalog_import_sheet.dart';
import 'package:buildsmart/widgets/store_comparison_line.dart';
import 'package:buildsmart/services/nav_launch.dart';
import 'package:buildsmart/features/word_finder/quick_pad_screen.dart';
import 'package:buildsmart/screens/store_screen.dart';
import 'package:buildsmart/data/repositories/store_inventory.dart';
import 'package:buildsmart/data/repositories/store_repo.dart';

/// Every text color actually painted (RenderParagraph spans, recursively).
Set<Color> _paintedTextColors(WidgetTester t) {
  final out = <Color>{};
  void visit(InlineSpan s) {
    final c = s.style?.color;
    if (c != null) out.add(c);
    if (s is TextSpan) s.children?.forEach(visit);
  }
  for (final e in find.byType(RichText).evaluate()) {
    final r = e.renderObject;
    if (r is RenderParagraph) visit(r.text);
  }
  return out;
}

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// Contrast of [fg] as actually SEEN over [bg] — a translucent fg (black54…)
/// is alpha-blended onto the backdrop first.
double _contrast(Color fg, Color bg) {
  final a = fg.a < 1 ? Color.alphaBlend(fg, bg) : fg;
  final b = bg;
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The nearest OPAQUE fill painted behind [e] (Container/DecoratedBox/ColoredBox/
/// Material — Scaffold & AppBar are Materials), else the theme scaffold color.
Color _backdrop(Element e) {
  Color? found;
  final translucent = <Color>[];
  var belowField = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    Color? c;
    if (w is ColoredBox) c = w.color;
    // A filled TextField paints its fill inside InputDecorator (a
    // CustomPainter, not a DecoratedBox) — read it from the decoration.
    // Helper / error / counter text paints BELOW the filled box (on the
    // surface behind it), inside InputDecorator's private _HelperError.
    if (w.runtimeType.toString() == '_HelperError') belowField = true;
    if (w is InputDecorator && (w.decoration.filled ?? false) && !belowField) {
      c = w.decoration.fillColor;
    }
    if (w is DecoratedBox && w.decoration is BoxDecoration) {
      final d = w.decoration as BoxDecoration;
      c = d.color;
      // A gradient fill (hero banners, brand cards): judge against the
      // average of its stops — not the surface that would show without it.
      final g = d.gradient;
      if (c == null && g != null && g.colors.isNotEmpty) {
        double r = 0, gg = 0, b = 0;
        for (final x in g.colors) {
          r += x.r;
          gg += x.g;
          b += x.b;
        }
        final n = g.colors.length;
        c = Color.from(alpha: 1, red: r / n, green: gg / n, blue: b / n);
      }
    }
    if (w is Material && w.type != MaterialType.transparency) {
      c = w.color ?? Theme.of(a).colorScheme.surface;
    }
    if (c != null && c.a == 1) {
      found = c;
      return false;
    }
    // A translucent fill (a black54 scrim pill, a 12% brand tint) tints what
    // is under it — remember it and composite once the opaque base is found.
    if (c != null && c.a > 0) translucent.add(c);
    return true;
  });
  var base = found ?? Theme.of(e).scaffoldBackgroundColor;
  for (final t in translucent.reversed) {
    base = Color.alphaBlend(t, base);
  }
  return base;
}

/// The colours a TextField paints typed text in (theme bodyLarge / onSurface,
/// both themes) — so typed input on a fixed fill is judged too.
final _themeInputInks = <Color>{
  for (final th in [AppTheme.light(), AppTheme.dark()]) ...[
    if (th.textTheme.bodyLarge?.color != null) th.textTheme.bodyLarge!.color!,
    th.colorScheme.onSurface,
  ],
};

/// Fixed light-theme greys that vanish on the dark surfaces (#666 ≈3.2:1,
/// #555/#595959 ≈2.6:1, #444 ≈1.9:1, black54/38 ≈1.5:1). Judged in DARK only:
/// in light they are the existing palette, not this regression.
final _darkFailGreys = <Color>{
  const Color(0xFF666666), const Color(0xFF595959), const Color(0xFF555555),
  const Color(0xFF444444), const Color(0xFF777777),
  BsTokens.chatText, // #111111 — fixed near-black chat text
  Colors.black,
  Colors.black87, Colors.black54, Colors.black45, Colors.black38,
};

/// Inside a control that is currently disabled (an InkWell / button with no
/// handler) — WCAG 1.4.3 exempts its text from the contrast minimum.
bool _inDisabledControl(Element e) {
  var disabled = false;
  var hops = -1; // >= 0 ⇒ inside the window above an InkWell that has a tap
  e.visitAncestorElements((a) {
    final w = a.widget;
    if (hops >= 0) {
      // The custom-button pattern: Semantics(button, enabled: false) wrapping a
      // Material + InkWell that keeps a tap (to explain why it is inactive).
      // WCAG 1.4.3 exempts a declared-inactive control. Only the NEAREST
      // Semantics above the InkWell counts — an unrelated outer wrapper never
      // exempts anything.
      if (w is Semantics) {
        disabled = w.properties.button == true && w.properties.enabled == false;
        return false;
      }
      return --hops > 0;
    }
    if (w is InkWell) {
      disabled = w.onTap == null && w.onLongPress == null;
      if (disabled) return false;
      hops = 16; // Material builds ~10 internal layers between InkWell and its wrapper
      return true;
    }
    if (w is ButtonStyleButton) {
      disabled = w.onPressed == null && w.onLongPress == null;
      return false;
    }
    return true;
  });
  return disabled;
}

final _hasLetters = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Every ink-family text (the class this regression is about) must clear WCAG AA.
List<String> _lowContrastInk(WidgetTester t) {
  final ink = <Color>{
    BsTokens.inkLight, BsTokens.mutedLight, BsTokens.inkDark, BsTokens.mutedDark,
    ..._themeInputInks,
    BsTokens.dangerDark, BsTokens.dangerOnDark,
  };
  final bad = <String>[];
  for (final e in find.byType(RichText).evaluate()) {
    final r = e.renderObject;
    if (r is! RenderParagraph) continue;
    // Pictograph-only text (an emoji avatar) paints in the glyph's own
    // colours — its TextStyle colour is not what the eye sees. Judge text only.
    if (!_hasLetters.hasMatch(r.text.toPlainText())) continue;
    // WCAG 1.4.3 exempts text of an INACTIVE control (a disabled button).
    if (_inDisabledControl(e)) continue;
    final bg = _backdrop(e);
    final judged =
        Theme.of(e).brightness == Brightness.dark ? {...ink, ..._darkFailGreys} : ink;
    // White text on a LIGHT fill is the mirror bug (a dark bar that a
    // conversion turned light) — judge white whenever the backdrop is light.
    final lightBg = _lum(bg) > 0.4;
    void v(InlineSpan s) {
      final c = s.style?.color;
      if (c != null && (judged.contains(c) || (lightBg && c == Colors.white))) {
        final k = _contrast(c, bg);
        if (k < 4.5) {
          bad.add('"${r.text.toPlainText()}" ${k.toStringAsFixed(2)}:1 on $bg <- ${e.debugGetCreatorChain(7)}');
        }
      }
      if (s is TextSpan) s.children?.forEach(v);
    }
    v(r.text);
  }
  // Typed input paints through EditableText (RenderEditable), not RichText —
  // judge its style colour against the field's fill too.
  for (final e in find.byType(EditableText).evaluate()) {
    final w = e.widget as EditableText;
    final c = w.style.color;
    final judgedTyped = Theme.of(e).brightness == Brightness.dark
        ? {...ink, ..._darkFailGreys}
        : ink;
    if (c == null || !judgedTyped.contains(c)) continue;
    if (!_hasLetters.hasMatch(w.controller.text)) continue;
    final k = _contrast(c, _backdrop(e));
    if (k < 4.5) {
      bad.add('typed "${w.controller.text}" ${k.toStringAsFixed(2)}:1');
    }
  }
  return bad;
}

/// Icons are graphics: WCAG 1.4.11 asks 3:1 against their backdrop. Judges
/// icons painted in an ink-family / black-alpha colour (the light-only greys).
List<String> _lowContrastIcons(WidgetTester t) {
  final judged = <Color>{
    BsTokens.inkLight, BsTokens.mutedLight, BsTokens.inkDark, BsTokens.mutedDark,
    Colors.black, Colors.black87, Colors.black54, Colors.black45, Colors.black38,
  };
  final bad = <String>[];
  for (final e in find.byType(Icon).evaluate()) {
    final w = e.widget as Icon;
    final c = w.color;
    if (c == null || !judged.contains(c) || w.icon == null) continue;
    final k = _contrast(c, _backdrop(e));
    if (k < 3) {
      bad.add('icon 0x${w.icon!.codePoint.toRadixString(16)} ${k.toStringAsFixed(2)}:1 <- ${e.debugGetCreatorChain(9)} on ${_backdrop(e)}');
    }
  }
  return bad;
}

Future<void> _pump(WidgetTester t, Widget home,
    {required bool dark,
    List<Override> overrides = const [],
    Size size = const Size(780, 1600)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: home,
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

class _SheetHost extends StatelessWidget {
  const _SheetHost();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => showManagerScreensSheet(context),
            child: const Text('open'),
          ),
        ),
      );
}

Future<void> _openSheetIfNeeded(WidgetTester t, String name) async {
  if (name != 'manager_screens_sheet') return;
  await t.tap(find.text('open'));
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(find.text('מעבר בין מסכים'), findsOneWidget,
      reason: 'the sheet must actually be open before asserting on it');
}

final _screens = <String, Widget>{
  'coming_soon': const ComingSoonScreen(profession: 'חשמלאי'),
  'alt_explain': const AltExplainScreen(
      product: 'ברז', recName: 'א', recPrice: 100, altName: 'ב', altPrice: 80),
  'quote_polish':
      const QuotePolishScreen(rawQuote: 'הצעה', productName: 'צינור'),
  'adapter_explain':
      const AdapterExplainScreen(productName: 'מתאם', sku: '9101601610'),
  'paired_explain':
      const PairedExplainScreen(product: 'ברז', types: ['אטם']),
  'daily_report':
      const DailyReportScreen(title: 'דוח', reportLines: ['שורה']),
  'credit_explain': const CreditExplainScreen(
      name: 'יוסי', creditLimit: 1000, used: 500, balance: 500, pct: 50),
  'manager_screens_sheet': const _SheetHost(),
  'reject_reason': const RejectReasonScreen(role: 'קבלן', name: 'יוסי'),
  'business_summary':
      const BusinessSummaryScreen(insightLines: ['הכנסות']),
};

/// Fake gateway: [fail] throws (→ AiFailedState); else returns a reply (→ the
/// per-screen result text). Without an override the gateway is null in tests and
/// only the "AI off" rung renders — so these modes reach the other rungs.
class _FakeGateway implements ClaudeGateway {
  _FakeGateway({required this.fail});
  final bool fail;
  @override
  Future<ClaudeResult> ask({
    required String prompt,
    String? system,
    String? model,
    int? maxTokens,
  }) async {
    if (fail) throw const ClaudeException('internal', 'boom');
    return const ClaudeResult(text: 'תשובת-בדיקה של המודל', model: 'fake');
  }
}

const _aiScreens = {
  'alt_explain', 'quote_polish', 'adapter_explain', 'paired_explain',
  'daily_report', 'credit_explain', 'reject_reason', 'business_summary',
};

/// Opens a sheet/dialog entry point from a button (needs a [WidgetRef] for some).
class _Opener extends ConsumerWidget {
  const _Opener(this.open);
  final void Function(BuildContext, WidgetRef) open;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => open(context, ref),
            child: const Text('open'),
          ),
        ),
      );
}

/// Wave 2 (#darkmode-ink-w2). Judged by the WCAG check only: these screens also
/// host widgets from files not in this wave, so a blanket "no inkLight" ban
/// would flag legit dark-on-light-chip text. `tap` reaches the converted text.
final _wave2 = <String, (Widget, String?)>{
  'manager_copilot': (const ManagerCopilotScreen(), 'מה בוער עכשיו?'),
  // Studio is the owner's desktop editor — pumped at a desktop width below.
  'studio': (const StudioScreen(), null),
  'audit': (const AuditScreen(), null),
  'regression_panel': (const RegressionPanelScreen(), null),
  'catalog_config': (const CatalogConfigScreen(), null),
  'lipskey_products_empty':
      (const LipskeyProductsScreen(category: 'ריק', products: []), null),
  'role_picker': (_Opener((c, _) => showRolePicker(c)), 'open'),
  'consent_modal': (_Opener(showConsentModal), 'open'),
  // Copilot WITHOUT a tap: the welcome rung (headline · sub · chips) — tapping a
  // chip swaps it out for the bubbles, so it needs its own case.
  'manager_copilot_welcome': (const ManagerCopilotScreen(), null),
  // Studio panes beyond the default tree — reached by their pane tab.
  'studio_inspector': (const StudioScreen(), 'מפקח'),
  'studio_find': (const StudioScreen(), 'מצא והחלף'),
  'studio_history': (const StudioScreen(), 'גרסאות'),
  // Draft-dependent studio surfaces (a seeded draft text, see _seedDraft).
  'studio_publish_sheet': (const StudioScreen(), 'פרסם לכולם'),
  'studio_discard_sheet': (const StudioScreen(), 'בטל טיוטה'),
};

/// Cases that need a live studio DRAFT (find hits · publish/discard sheets).
const _needsDraft = {'studio_find', 'studio_publish_sheet', 'studio_discard_sheet'};

/// Seeds a draft text override on cart.cta through the real store API.
void _seedDraft(WidgetTester t) {
  ProviderScope.containerOf(t.element(find.byType(StudioScreen)))
      .read(configStoreProvider.notifier)
      .editDraft('cart.cta', (n) => n.copyWith(text: 'הזמנה מהירה'));
}

/// Proof each case really reached its target (not a vacuous pass).
const _mustSee = <String, String>{
  'role_picker': 'מי אתה?',
  'consent_modal': 'שיפור השירות — נתוני שימוש',
  'manager_copilot': 'תשובת-בדיקה של המודל',
  'studio_inspector': 'cart.cta',
  'studio_history': 'עדיין לא פורסמו גרסאות',
  'studio_publish_sheet': 'ישפיע על כל המשתמשים',
  'studio_discard_sheet': 'הטיוטה תימחק',
};

/// Extra provider seeding per case (the inspector needs a selected element).
final _extra = <String, List<Override>>{
  'studio_inspector': [studioSelectedIdProvider.overrideWith((_) => 'cart.cta')],
  // Draft surfaces are owner-gated (#84) — the owner is the one who sees them.
  for (final n in _needsDraft) n: [studioCanEditProvider.overrideWith((_) => true)],
};

Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Wave 3 (#darkmode-ink-w3): high-traffic screens. Each case = (screen,
/// optional interaction reaching the converted UI, text proving it got there).
final _wave3 = <String, (Widget, Future<void> Function(WidgetTester)?, String?)>{
  'notifications': (const Scaffold(body: NotificationsScreen()), null, 'התראות'),
  // long-press → the row action menu (was #1E1E1E + const dark ink: ~1:1 in
  // BOTH themes — a live light-mode bug).
  'notifications_menu': (
    const Scaffold(body: NotificationsScreen()),
    (t) async {
      await t.longPress(find
          .byWidgetPredicate((w) => w.runtimeType.toString() == '_NotifRow')
          .first);
      await _settle(t);
    },
    'סמן כנקרא',
  ),
  // tab bodies — the app always mounts them under the shell's Scaffold.
  'chats': (const Scaffold(body: ChatsScreen()), null, null),
  'chats_archive': (const ChatsArchiveScreen(), null, 'אין שיחות בארכיון'),
  'profile': (const ProfileScreen(), null, null),
  'ai_assistant': (
    const AiAssistantScreen(),
    (t) async {
      await t.enterText(find.byType(TextField).first, 'מה המצב?');
      await t.testTextInput.receiveAction(TextInputAction.send);
      await _settle(t);
    },
    'תשובת-בדיקה של המודל',
  ),
  'ai_finder': (const AiFinderScreen(), null, null),
  'suppliers': (const SuppliersScreen(), null, null),
  'lipskey_brand': (const LipskeyBrandScreen(), null, null),
  'legal': (const LegalScreen(), null, null),
  // Deeper surfaces (independent-review follow-up): each proves it got there.
  'chats_page': (
    const Scaffold(body: ChatsScreen()),
    (t) async {
      await t.tap(find.text('ספק חומרי בנייה').first);
      await _settle(t);
    },
    'הודעה', // the conversation composer hint — only on the _ChatPage
  ),
  'ai_finder_results':
      (const AiFinderScreen(initialQuery: 'ברז'), null, '🔎 "ברז"'),
  'legal_privacy':
      (const LegalScreen(initialTab: LegalTab.privacy), null, null),
};

/// Wave 4 (#darkmode-ink-w4): the ENTRY flow — the first screens every user
/// sees (welcome/register → profession → onboarding slides · login sheet).
final _wave4 = <String, (Widget, Future<void> Function(WidgetTester)?, String?)>{
  'welcome': (const WelcomeScreen(), null, 'רישום ראשוני'),
  'welcome_typed': (
    const WelcomeScreen(),
    (t) async {
      await t.enterText(find.byType(TextField).first, 'משה כהן');
      await _settle(t, 3);
    },
    'משה כהן',
  ),
  // Role-gate mode (a board's login gate) — its own converted title/subtitle.
  'welcome_manager': (
    const WelcomeScreen(boardRole: BoardRole.manager),
    null,
    'כניסת מנהל המערכת',
  ),
  'profession': (const ProfessionScreen(), null, null),
  'onboarding': (const OnboardingScreen(), null, null),
  'login_sheet': (
    _Opener((c, _) => showLoginSheet(c)),
    (t) async {
      await t.tap(find.text('open'));
      await _settle(t);
    },
    null,
  ),
  'login_sheet_typed': (
    _Opener((c, _) => showLoginSheet(c)),
    (t) async {
      await t.tap(find.text('open'));
      await _settle(t);
      await t.enterText(find.byType(TextField).first, '0501234567');
      await _settle(t, 3);
    },
    '0501234567',
  ),
};

/// Wave 5 (#darkmode-ink-w5): the main shell + its 4 tabs (בית · מחלקות ·
/// עדכונים · חנות) + the per-tab ⋮ menu.
/// Reaches a shell tab the way a user does — a tap on its bottom-nav label.
Future<void> Function(WidgetTester) _tab(String label, {bool menu = false}) =>
    (t) async {
      const tabs = ['בית', 'מחלקות', 'עדכונים', 'חנות'];
      if (label != 'בית') {
        await t.tap(find.text(label).last);
        await _settle(t);
      }
      // proof the tap really switched tabs (a missed tap only warns).
      expect(
          ProviderScope.containerOf(t.element(find.byType(HomeShell)))
              .read(mainTabProvider),
          tabs.indexOf(label),
          reason: 'tab "$label" must actually be active');
      if (menu) {
        await t.tap(find.byIcon(Icons.more_vert).first);
        await _settle(t);
        expect(find.byWidgetPredicate((w) => w is PopupMenuItem), findsWidgets,
            reason: 'the ⋮ menu must actually be open');
      }
    };

final _wave5 = <String, (Widget, Future<void> Function(WidgetTester)?, String?)>{
  'shell_home': (const HomeShell(), _tab('בית'), null),
  'shell_departments': (const HomeShell(), _tab('מחלקות'), null),
  'shell_updates': (const HomeShell(), _tab('עדכונים'), 'התראות'),
  'shell_store': (const HomeShell(), _tab('חנות'), null),
  'shell_store_menu': (const HomeShell(), _tab('חנות', menu: true), null),
  'shell_home_menu': (const HomeShell(), _tab('בית', menu: true), null),
  // Store → the cart pill: project / delivery selectors + checkout summary.
  'shell_store_cart': (
    const HomeShell(),
    (t) async {
      // a real item first (the cart body only renders with lines) — the home
      // tab's product card "הוסף לסל", exactly as a user adds one.
      await t.tap(find.text('הוסף לסל').first);
      await _settle(t);
      await _tab('חנות')(t);
      await t.tap(find.textContaining('הסל').first);
      await _settle(t);
    },
    'איסוף עצמי',
  ),
};

/// Wave 6 (#darkmode-ink-w6): catalog_screen — the home tab's catalog drill
/// (department → sub-category → product list), as a user taps through it.
Future<void> Function(WidgetTester) _drill(List<String> path) => (t) async {
      for (final label in path) {
        await t.tap(find.text(label).first);
        await _settle(t);
      }
    };

final _wave6 = <String, (Widget, Future<void> Function(WidgetTester)?, String?)>{
  'catalog_department':
      (const HomeShell(), _drill(['אינסטלציה']), 'צנרת PPR (פולירול)'),
  'catalog_products':
      (const HomeShell(), _drill(['אינסטלציה', 'ברזי ניל']), 'מוצרים'),
  'catalog_all':
      (const HomeShell(), _drill(['אינסטלציה', 'כל המוצרים']), 'סדר לפי:'),
  // the sort ⇅ popup over a product list (was a fixed-white menu).
  'catalog_sort_menu': (
    const HomeShell(),
    (t) async {
      await _drill(['אינסטלציה', 'ברזי ניל'])(t);
      await t.tap(find.byTooltip('מיון לפי').first);
      await _settle(t);
      expect(find.byWidgetPredicate((w) => w is PopupMenuItem), findsWidgets,
          reason: 'the sort menu must actually be open');
    },
    null,
  ),
  // favourites / recent-searches views — seeded through the real notifiers,
  // then the section switched exactly as its pill does.
  'catalog_favorites': (
    const HomeShell(),
    _section('מועדפים',
        (c) => c.read(productFavoritesProvider.notifier).toggle('217861')),
    'מועדפים',
  ),
  'catalog_recents': (
    const HomeShell(),
    _section('חיפושים אחרונים',
        (c) => c.read(recentSearchesProvider.notifier).add('ברז ניל')),
    'חיפושים אחרונים',
  ),
};

Future<void> Function(WidgetTester) _section(
        String section, void Function(ProviderContainer) seed) =>
    (t) async {
      final c = ProviderScope.containerOf(t.element(find.byType(HomeShell)));
      seed(c);
      c.read(catalogSectionProvider.notifier).state = section;
      await _settle(t);
    };

/// Wave 7 (#darkmode-ink-w7): the product card (lipskey_product_sheet) — the
/// sheet itself + each expandable strip panel, opened as a user taps them.
Widget _sheetHost({String? brand}) {
  final pool = divePoolBySku.values.toList();
  final p = brand == null
      ? pool.firstWhere((q) => q.sku == '217861', orElse: () => pool.first)
      : pool.firstWhere((q) => q.brand == brand);
  final cat = pool.where((q) => q.categoryHe == p.categoryHe).toList();
  return _Opener((c, _) => showLipskeyProductSheet(c, p, cat));
}

Future<void> Function(WidgetTester) _openSheet([String? strip]) => (t) async {
      await t.tap(find.text('open'));
      await _settle(t, 10);
      if (strip != null) {
        // proof the PANEL opened (the sheet's own text is counted first).
        final sheetOnly = find.byType(Text).evaluate().length;
        await t.ensureVisible(find.text(strip).first);
        await t.pump();
        await t.tap(find.text(strip).first);
        await _settle(t, 8);
        expect(find.byType(Text).evaluate().length, greaterThan(sheetOnly),
            reason: 'strip "$strip" must actually open its panel');
      }
    };

final _wave7 = <String, (Widget, Future<void> Function(WidgetTester)?, String?)>{
  'sheet': (_sheetHost(), _openSheet(), 'מחסום (סיפון) אמריקאי'),
  'sheet_compat': (_sheetHost(), _openSheet('מוצרים תואמים:'), null),
  'sheet_kit': (_sheetHost(), _openSheet('ערכת התקנה:'), null),
  'sheet_compliance': (_sheetHost(), _openSheet('תקינות:'), null),
  'sheet_spec': (_sheetHost(), _openSheet('מפרט הנדסי:'), null),
  'sheet_price': (_sheetHost(), _openSheet('מחיר משוער:'), null),
  // a פולירול product: its own info + hygiene panels (most _infoBullet text).
  'sheet_polyroll_info':
      (_sheetHost(brand: 'פולירול'), _openSheet('מידע כללי:'), null),
  'sheet_polyroll_hygiene':
      (_sheetHost(brand: 'פולירול'), _openSheet('חיטוי וניקוי:'), null),
};

/// Wave 8 (#darkmode-ink-w8): the persona dashboards — each pumped with its
/// role's board session (top-level override), then every tab reached by a tap.
class _SeededBoard extends BoardAuthNotifier {
  _SeededBoard(super.ref, BoardSession s) {
    state = s;
  }
}

List<Override> _as(BoardRole role) => [
      boardAuthProvider.overrideWith((ref) => _SeededBoard(
            ref,
            BoardSession(
              role: role,
              username: 'demo',
              displayName: 'דמו',
              demo: true,
            ),
          )),
    ];

Future<void> Function(WidgetTester) _tapTab(String label) => (t) async {
      final before = find.byType(Text).evaluate().length;
      await t.tap(find.textContaining(label).last);
      await _settle(t);
      expect(find.byType(Text).evaluate().length, isNot(before),
          reason: 'tab "$label" must actually switch the body');
    };

/// The manager's top toggle (emoji + label are separate Texts and the emoji
/// recurs in the body) — switched through its own provider, with proof.
Set<String> _visibleTexts() => find
    .byType(Text)
    .evaluate()
    .map((e) => (e.widget as Text).data)
    .whereType<String>()
    .toSet();

Future<void> Function(WidgetTester) _mgrTab(int i) => (t) async {
      final before = _visibleTexts();
      ProviderScope.containerOf(t.element(find.byType(ManagerDashboardScreen)))
          .read(managerTabProvider.notifier)
          .state = i;
      await _settle(t);
      expect(_visibleTexts(), isNot(equals(before)),
          reason: 'manager tab $i must actually switch the body');
    };

final _wave8 = <String,
    (Widget, BoardRole, Future<void> Function(WidgetTester)?, String?)>{
  'manager_dash': (const ManagerDashboardScreen(), BoardRole.manager, null, 'מרכז השליטה'),
  'manager_orders':
      (const ManagerDashboardScreen(), BoardRole.manager, _mgrTab(1), null),
  'manager_customers':
      (const ManagerDashboardScreen(), BoardRole.manager, _mgrTab(2), null),
  'manager_manage':
      (const ManagerDashboardScreen(), BoardRole.manager, _mgrTab(3), null),
  'store_home': (const StoreDashboardScreen(), BoardRole.store, null, 'לאישור'),
  'store_stock':
      (const StoreDashboardScreen(), BoardRole.store, _tapTab('מלאי'), null),
  'store_portal':
      (const StoreDashboardScreen(), BoardRole.store, _tapTab('פורטל'), null),
  'store_personal':
      (const StoreDashboardScreen(), BoardRole.store, _tapTab('אזור אישי'), null),
  // courier / worker open on the missing-documents gate — what they see first.
  'courier_docs_gate':
      (const CourierDashboardScreen(), BoardRole.courier, null, 'מסמכים חסרים'),
  'worker_docs_gate':
      (const WorkerAppScreen(), BoardRole.worker, null, 'מסמכים חסרים'),
  // past the gate (docsGateOverrideProvider = the boards' own test seam):
  // the courier's vehicle pick → the board, and the worker's home board.
  'courier_vehicle_pick':
      (const CourierDashboardScreen(), BoardRole.courier, null, 'הרכב שלי היום'),
  'courier_board': (
    const CourierDashboardScreen(),
    BoardRole.courier,
    (t) async {
      await t.tap(find.text('משלוח קטן').first);
      await _settle(t);
    },
    'משלוחים',
  ),
  'worker_board':
      (const WorkerAppScreen(), BoardRole.worker, null, 'יש לך משימה פעילה'),
  // ── previously-untested surfaces (#darkmode-ink-w8b) ───────────────────
  // notification sheets with an UNREAD row (seeded via the real notifier).
  'store_notifs': (
    const StoreDashboardScreen(),
    BoardRole.store,
    _notifs(StoreDashboardScreen),
    'הזמנה חדשה ממתינה',
  ),
  'courier_notifs': (
    const CourierDashboardScreen(),
    BoardRole.courier,
    (t) async {
      await t.tap(find.text('משלוח קטן').first);
      await _settle(t);
      await _notifs(CourierDashboardScreen)(t);
    },
    'הזמנה חדשה ממתינה',
  ),
  // manager detail sheets.
  'manager_order_detail': (
    const ManagerDashboardScreen(),
    BoardRole.manager,
    (t) async {
      await _mgrTab(1)(t);
      await t.tap(find.text('📦 BS-1042').first);
      await _settle(t);
      expect(find.byType(BottomSheet), findsOneWidget,
          reason: 'the order-detail sheet must be open');
    },
    'קדם ל"בהכנה"',
  ),
  'manager_customer_detail': (
    const ManagerDashboardScreen(),
    BoardRole.manager,
    (t) async {
      await _mgrTab(2)(t);
      await t.tap(find.text('יוסי כהן').first);
      await _settle(t);
      expect(find.byType(BottomSheet), findsOneWidget,
          reason: 'the customer-detail sheet must be open');
    },
    'ההזמנות של יוסי כהן',
  ),
  // every collapsed 🛠️ ניהול section, opened.
  for (final sec in const [
    'אישורי עובדים', 'בקשות חופשה', 'קטגוריות', 'הגדרות אפליקציה',
    'עץ המוצרים', 'מותגים ומחירים', 'בדיקות רגרסיה',
    // ('הקמת המערכת' is kOrgConfigFlag-gated — compile-time OFF here.)
  ])
    'manager_manage_$sec': (
      const ManagerDashboardScreen(),
      BoardRole.manager,
      (t) async {
        await _mgrTab(3)(t);
        final before = _visibleTexts();
        final f = find.text(sec).first;
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await _settle(t);
        expect(_visibleTexts(), isNot(equals(before)),
            reason: 'section "$sec" must actually expand');
      },
      null,
    ),
};

/// Seeds one UNREAD notification for the session user, then opens the bell.
Future<void> Function(WidgetTester) _notifs(Type board) => (t) async {
      final c = ProviderScope.containerOf(t.element(find.byType(board)));
      c.read(workerNotifsProvider.notifier).addNotification(
            username: 'demo',
            emoji: '📦',
            title: 'הזמנה חדשה ממתינה',
            body: 'BS-1042 · 7 פריטים',
          );
      await _settle(t, 3);
      await t.tap(find.byIcon(Icons.notifications_outlined).first);
      await _settle(t);
      expect(find.byType(BottomSheet), findsOneWidget,
          reason: 'the notifications sheet must actually be open');
    };

/// Cases that run past the missing-documents gate.
const _pastGate = {
  'courier_vehicle_pick', 'courier_board', 'worker_board', 'courier_notifs',
};

/// Wave 9 (#darkmode-ink-w9): tasks · courier/worker profile · safety ·
/// reports · org-setup wizard · HR sheet · picking + missing-decision sheets.
Future<void> Function(WidgetTester) _openIt() => (t) async {
      await t.tap(find.text('open'));
      await _settle(t);
      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'the sheet must actually be open');
    };

Future<void> Function(WidgetTester) _typeIn(String section, String text) =>
    (t) async {
      await t.tap(find.text(section).first);
      await _settle(t);
      // a field gated behind its feature switch (e.g. greeting text): turn the
      // section's switches on until the inline field appears.
      for (var i = 0;
          find.byType(TextField).evaluate().isEmpty &&
              i < find.byType(Switch).evaluate().length;
          i++) {
        await t.tap(find.byType(Switch).at(i));
        await _settle(t, 3);
      }
      final field = find.byType(TextField).first;
      await t.ensureVisible(field);
      await t.pump();
      await t.enterText(field, text);
      await _settle(t, 3);
    };

final _wave9 = <String,
    (Widget, BoardRole?, Future<void> Function(WidgetTester)?, String?)>{
  'tasks': (const TasksScreen(), null, null, null),
  'courier_profile':
      (const Scaffold(body: CourierProfileBody()), BoardRole.courier, null, null),
  'worker_profile': (const WorkerProfileScreen(), BoardRole.worker, null, null),
  'worker_safety': (const WorkerSafetyScreen(), BoardRole.worker, null, null),
  'worker_reports':
      (const Scaffold(body: WorkerReportsTab(worker: 0)), BoardRole.worker, null, null),
  'courier_reports':
      (const Scaffold(body: CourierReportsTab()), BoardRole.courier, null, null),
  'org_setup': (const OrgSetupWizardScreen(), BoardRole.manager, null, null),
  'contractor_hr':
      (_Opener((c, _) => showContractorHrSheet(c)), null, _openIt(), null),
  'picking_sheet': (
    _Opener((c, _) => showPickingSheet(c, 'BS-1042')),
    BoardRole.store,
    _openIt(),
    'BS-1042',
  ),
  // settings: open a collapsed section, then TYPE into its inline field
  // (typed text on the field fill is the welcome-screen bug class).
  'store_settings_typed': (
    const StoreSettingsScreen(),
    null,
    _typeIn('משלוחים וכתובות', 'רחוב הרצל 5'),
    'רחוב הרצל 5',
  ),
  'chat_settings_typed': (
    const ChatSettingsScreen(),
    null,
    _typeIn('בוט ואוטומציה', 'שלום לכולם'),
    'שלום לכולם',
  ),
  'projects': (const ProjectsScreen(), null, null, null),
  // the conversation composer — typed text in the surface pill.
  'chat_composer_typed': (
    const Scaffold(body: ChatsScreen()),
    null,
    (t) async {
      await t.tap(find.text('ספק חומרי בנייה').first);
      await _settle(t);
      await t.enterText(find.byType(TextField).last, 'מתי מגיע המשלוח');
      await _settle(t, 3);
    },
    'מתי מגיע המשלוח',
  ),
  'missing_decision_sheet': (
    _Opener((c, _) => showContractorMissingDecisionSheet(c, 'BS-1042')),
    null,
    _openIt(),
    'BS-1042',
  ),
};

/// Wave 10 (#darkmode-ink-w10): finance / site / rewards hubs (each leaf),
/// attendance · forms · certs · settings screens · smart project · task detail.
/// Opener cases PROVE something opened (the visible text set changed).
Future<void> Function(WidgetTester) _openChanged() => (t) async {
      final before = _visibleTexts();
      await t.tap(find.text('open'));
      await _settle(t, 10);
      expect(_visibleTexts(), isNot(equals(before)),
          reason: 'the opener must actually open its surface');
    };

final _wave10 = <String,
    (Widget, BoardRole?, Future<void> Function(WidgetTester)?, String?)>{
  for (final id in const [
    'fin-hub', 'fin-index', 'fin-payterms', 'fin-subs', 'fin-approvals',
    'fin-thresh', 'fin-roi', 'fin-invsplit', 'fin-penalty', 'fin-reports',
    'fin-fx',
  ])
    'finance_$id': (
      _Opener((c, _) => id == 'fin-hub' ? openFinanceHub(c) : openFinanceLeaf(c, id)),
      BoardRole.manager,
      _openChanged(),
      null,
    ),
  'site_hub': (_Opener((c, _) => openSiteHub(c)), null, _openChanged(), null),
  'site_locations':
      (_Opener((c, _) => openSiteLocations(c)), null, _openChanged(), null),
  'site_diary': (_Opener((c, _) => openSiteDiary(c)), null, _openChanged(), null),
  'site_safety':
      (_Opener((c, _) => openSiteSafety(c)), null, _openChanged(), null),
  'site_deps': (_Opener((c, _) => openSiteDeps(c)), null, _openChanged(), null),
  'site_photos':
      (_Opener((c, _) => openSitePhotos(c)), null, _openChanged(), null),
  'site_inspect':
      (_Opener((c, _) => openSiteInspect(c)), null, _openChanged(), null),
  'rewards_hub': (const RewardsHubScreen(), null, null, null),
  'task_detail': (
    _Opener((c, _) => showWorkerTaskDetailSheet(c, taskId: 1)),
    BoardRole.worker,
    _openChanged(),
    null,
  ),
  'smart_project': (const SmartProjectScreen(), null, null, null),
  'worker_attendance':
      (const WorkerAttendanceScreen(), BoardRole.worker, null, null),
  'worker_forms': (const WorkerFormsScreen(), BoardRole.worker, null, null),
  'worker_settings':
      (const WorkerSettingsScreen(), BoardRole.worker, null, null),
  'courier_certs': (const CourierCertsScreen(), BoardRole.courier, null, null),
  'courier_attendance':
      (const CourierAttendanceScreen(), BoardRole.courier, null, null),
  'courier_forms': (const CourierFormsScreen(), BoardRole.courier, null, null),
  'catalog_settings': (const CatalogSettingsScreen(), null, null, null),
  'notif_settings': (const NotifSettingsScreen(), null, null, null),
  'manager_profile':
      (const ManagerProfileScreen(), BoardRole.manager, null, null),
  // States the plain pump never reaches (found by review): a day marked done
  // (tinted card) and a completed attendance day (tinted day cell).
  'smart_project_done': (
    const SmartProjectScreen(),
    null,
    (t) async {
      await t.tap(find.text('✓ סמן יום כבוצע').first);
      await _settle(t, 4);
    },
    '↩ בטל סימון',
  ),
  'worker_attendance_done': (
    const WorkerAttendanceScreen(),
    BoardRole.worker,
    (t) async {
      // The screen's handlers await a GPS fix (never resolves in tests) —
      // stamp the day straight through the same notifier they call.
      final c = ProviderScope.containerOf(
          t.element(find.byType(WorkerAttendanceScreen)));
      final u = c.read(boardAuthProvider)!.username;
      c.read(workerAttendanceProvider.notifier)
        ..clockIn(u)
        ..clockOut(u);
      await _settle(t, 4);
    },
    '✓ נרשמה נוכחות להיום',
  ),
  'courier_attendance_done': (
    const CourierAttendanceScreen(),
    BoardRole.courier,
    (t) async {
      await t.tap(find.text('🟢 כניסה'));
      await _settle(t, 4);
      await t.tap(find.text('🔴 יציאה'));
      await _settle(t, 4);
    },
    '✓ נרשמה נוכחות להיום',
  ),
};

TaskItem _t0(WidgetRef r) => r.read(tasksProvider).first;

final _wave11 = <String,
    (Widget, BoardRole?, Future<void> Function(WidgetTester)?, String?)>{
  'courier_portal': (const Scaffold(body: CourierPortalTab()), BoardRole.courier, null, null),
  'courier_settings': (const CourierSettingsScreen(), BoardRole.courier, null, null),
  'worker_task_board': (const WorkerTaskBoardScreen(), BoardRole.worker, null, null),
  'worker_today_strip': (const Scaffold(body: WorkerTodayStrip(worker: 0)), BoardRole.worker, null, null),
  'role_requests_inbox': (const RoleRequestsInboxScreen(), BoardRole.manager, null, null),
  'drill_firstpass': (_Opener((c, r) => showFirstPassDrilldown(c, r, worker: 0)), BoardRole.worker, _openChanged(), null),
  'drill_streak': (_Opener((c, r) => showStreakDrilldown(c, r, worker: 0)), BoardRole.worker, _openChanged(), null),
  'drill_weekday': (_Opener((c, r) => showWeekDayDrilldown(c, r, worker: 0, day: DateTime.now())), BoardRole.worker, _openChanged(), null),
  'drill_tasktime': (_Opener((c, r) => showTaskTimeDrilldown(c, r, task: _t0(r))), BoardRole.worker, _openChanged(), null),
  // An area that really holds a PENDING task of worker 0 → the drill-down
  // renders task lines with the grey "pending" mini pill (found by review).
  'drill_area': (
    _Opener((c, r) {
      final uid = r.read(boardAuthProvider)?.uid ?? '';
      final t = r.read(tasksProvider).firstWhere(
          (t) => workerOwnsTask(t, 0, uid) && t.status == 'pending');
      showAreaDrilldown(c, r, worker: 0, area: taskWorkArea(t.name));
    }),
    BoardRole.worker,
    _openChanged(),
    null,
  ),
  'drill_submission': (_Opener((c, r) => showSubmissionDrilldown(c, task: _t0(r))), BoardRole.worker, _openChanged(), null),
  'drill_rejection': (_Opener((c, r) => showRejectionDrilldown(c, r, task: _t0(r))), BoardRole.worker, _openChanged(), null),
  'drill_coins': (_Opener(showCoinsDrilldown), BoardRole.worker, _openChanged(), null),
  'employer_stock': (_Opener((c, _) => showEmployerStockSheet(c)), BoardRole.worker, _openChanged(), null),
  'equipment_checklist': (_Opener((c, r) => showEquipmentChecklistSheet(c, r, tasks: r.read(tasksProvider))), BoardRole.worker, _openChanged(), null),
  'contractor_attendance': (_Opener((c, _) => showContractorAttendanceSheet(c)), BoardRole.manager, _openChanged(), null),
  'role_request': (_Opener((c, _) => showRoleRequestSheet(c)), null, _openChanged(), null),
  'worker_notifs': (
    _Opener((c, r) {
      // one UNREAD row for the session user (tinted #FFF8F2 in light).
      r.read(workerNotifsProvider.notifier).addNotification(
            username: r.read(boardAuthProvider)!.username,
            emoji: '🛠️',
            title: 'משימה חדשה שובצה לך',
            body: 'קומה 3 · דירה 7',
          );
      showWorkerNotifsSheet(c);
    }),
    BoardRole.worker,
    _openChanged(),
    'משימה חדשה שובצה לך',
  ),
  'worker_payslips': (_Opener((c, _) => showWorkerPayslipsSheet(c)), BoardRole.worker, _openChanged(), null),
  'store_documents': (_Opener((c, _) => showStoreDocumentsSheet(c)), BoardRole.store, _openChanged(), null),
  'material_requests': (_Opener((c, _) => showContractorMaterialRequestsSheet(c)), BoardRole.manager, _openChanged(), null),
  'role_assign': (_Opener((c, _) => showManagerRoleAssignSheet(c)), BoardRole.manager, _openChanged(), null),
  'pod_sheet': (_Opener((c, _) => showPodSheet(c, 'ORD-1')), BoardRole.courier, _openChanged(), null),
};

/// A seeded draft trade for the trade-builder editors (they key off tradeId).
const _w12Trade = Trade(
  id: 't.ceramics',
  nameHe: 'קרמיקה',
  emoji: '🧱',
  color: 0xFF334455,
  personaId: 'p.cer',
);

final _wave12 = <String,
    (Widget, BoardRole?, Future<void> Function(WidgetTester)?, String?)>{
  'trade_home': (const TradeBuilderHomeScreen(), BoardRole.manager, null, null),
  'trade_define': (const TradeDefineStepScreen(), BoardRole.manager, null, null),
  'trade_product': (const ProductAuthoringScreen(tradeId: 't.ceramics'), BoardRole.manager, null, null),
  'trade_connection': (const ConnectionRuleStudioScreen(tradeId: 't.ceramics'), BoardRole.manager, null, null),
  'trade_attribute': (const AttributeSchemaEditorScreen(tradeId: 't.ceramics'), BoardRole.manager, null, null),
  'trade_accessory': (const AccessoryRuleEditorScreen(tradeId: 't.ceramics'), BoardRole.manager, null, null),
  'trade_category': (const CategoryTreeEditorScreen(tradeId: 't.ceramics'), BoardRole.manager, null, null),
  'studio': (const legacy_studio.StudioScreen(), BoardRole.manager, null, null),
  'studio_components': (const Scaffold(body: StudioComponentBuilder()), BoardRole.manager, null, null),
  'studio_rules': (const Scaffold(body: StudioRulesScreen()), BoardRole.manager, null, null),
  'spec_copilot': (SpecCopilotScreen(product: kLipskeyCatalog.first), null, null, null),
  'home_reorder': (const HomeContentReorder(showAppBar: true), null, null, null),
  'describe_to_cart': (const DescribeToCartScreen(), null, null, null),
  'intel': (const Scaffold(body: IntelTab()), BoardRole.manager, null, null),
  'word_finder': (const WordFinderScreen(), null, null, null),
  // Its only host is ConfigCard, a fixed-white card (config_card.dart _cCard)
  // — so the wheel keeps fixed light-surface ink; mirror that host here.
  'wheel_picker': (
    Scaffold(
      body: Container(
        color: Colors.white,
        alignment: Alignment.center,
        child: WheelPicker(
          labelHe: 'קוטר',
          values: const ['16', '20', '25'],
          selectedIndex: 1,
          onSelected: (_) {},
          kind: AttributeKind.dimension,
        ),
      ),
    ),
    null,
    null,
    'קוטר',
  ),
  'signature_pod': (_Opener((c, _) => openSignaturePad(c)), null, _openChanged(), null),
  'signature_form': (_Opener((c, _) => showSignatureSheet(c, title: 'חתימת עובד')), null, _openChanged(), 'חתימת עובד'),
};

/// Deterministic C1 inventory for the store-comparison line (118220 has offers).
class _W13Inventory implements StoreInventorySource {
  @override
  Future<List<Store>> allStores() async => kC1Stores;
  @override
  Future<List<InventoryItem>> inventoryForSku(String sku) async =>
      <InventoryItem>[for (final it in c1Inventory()) if (it.sku == sku) it];
}

final _wave13 = <String,
    (Widget, BoardRole?, Future<void> Function(WidgetTester)?, String?)>{
  'scan_plan': (_Opener((c, _) => openScanPlanSheet(c)), BoardRole.manager, _openChanged(), null),
  'cheaper_alts': (_Opener((c, _) => openCheaperAlternativesSheet(c)), BoardRole.manager, _openChanged(), null),
  'price_compare': (_Opener((c, _) => openPriceCompareSheet(c)), BoardRole.manager, _openChanged(), null),
  'ship_to': (_Opener(openShipToSheet), null, _openChanged(), null),
  'stock': (const StockScreen(), null, null, null),
  'budget': (const BudgetScreen(), null, null, null),
  'defects': (_Opener((c, _) => showDefectsSheet(c)), BoardRole.manager, _openChanged(), null),
  'trade_publish': (const TradePublishSheet(tradeId: 't.ceramics'), BoardRole.manager, null, null),
  'customer_import': (_Opener((c, _) => showCustomerImportSheet(c)), BoardRole.store, _openChanged(), null),
  'company_import': (_Opener((c, _) => showCompanyCatalogImportSheet(c)), BoardRole.manager, _openChanged(), null),
  'notif_action': (_Opener((c, _) => showNotifActionSheet(c, NotifSection.budget, 'תקציב חשמל עבר 80%')), null, _openChanged(), null),
  // departments (non-live tiles are filtered out) and card_keyboard (renders
  // no text until a card flow runs) were converted 1:1 to bsInk/bsMuted but
  // their ink states aren't reachable in this harness — not listed, so no
  // vacuous pass.
  'regression_panel': (const RegressionPanelScreen(), null, null, null),
  'nav_sheet': (_Opener((c, _) => openNavSheet(c, label: 'אתר הבנייה')), null, _openChanged(), null),
  'store_compare_line': (const Scaffold(body: Center(child: StoreComparisonLine(sku: '118220'))), null, null, null),
  'quick_pad': (const QuickPadScreen(), null, null, null),
  'catalog_config': (const Scaffold(body: CatalogConfigScreen()), null, null, null),
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  // Real Heebo metrics — the default Ahem squares are ~2× wider and raise
  // phantom RenderFlex overflows that production never hits.
  setUpAll(() async {
    // cached_network_image (via the shell) asks path_provider for a cache dir.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    final loader = FontLoader('Heebo');
    for (final p in const [
      'assets/fonts/Heebo-Regular.ttf',
      'assets/fonts/Heebo-SemiBold.ttf',
      'assets/fonts/Heebo-Bold.ttf',
      'assets/fonts/Heebo-ExtraBold.ttf',
    ]) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  });

  final lightOnly = <Color>{BsTokens.inkLight, BsTokens.mutedLight};

  for (final MapEntry(key: name, value: home) in _screens.entries) {
    testWidgets('$name — dark mode paints no light-only ink', (t) async {
      await _pump(t, home, dark: true);
      await _openSheetIfNeeded(t, name);
      final painted = _paintedTextColors(t);
      final offenders = <String>[];
      for (final e in find.byType(RichText).evaluate()) {
        final r = e.renderObject;
        if (r is! RenderParagraph) continue;
        void v(InlineSpan s) {
          if (lightOnly.contains(s.style?.color)) {
            offenders.add('"${r.text.toPlainText()}" <- ${e.debugGetCreatorChain(6)}');
          }
          if (s is TextSpan) s.children?.forEach(v);
        }
        v(r.text);
      }
      expect(painted.intersection(lightOnly), isEmpty,
          reason: '$name offenders:\n${offenders.join('\n')}\n'
              '$name still paints #1A1A1A/#6E655B text in dark mode');
      expect(painted, contains(BsTokens.inkDark),
          reason: '$name should paint the dark-theme ink');
      expect(_lowContrastInk(t), isEmpty,
          reason: '$name: ink text below WCAG AA 4.5:1 in dark mode');
    });

    testWidgets('$name — light mode keeps the ink + clears AA', (t) async {
      await _pump(t, home, dark: false);
      await _openSheetIfNeeded(t, name);
      expect(_paintedTextColors(t), contains(BsTokens.inkLight));
      expect(_lowContrastInk(t), isEmpty,
          reason: '$name: ink text below WCAG AA 4.5:1 in light mode');
    });
  }

  // The non-"off" rungs: a real reply (result text) and a failure (AiFailedState).
  for (final name in _aiScreens) {
    for (final fail in [false, true]) {
      for (final dark in [true, false]) {
        final mode = fail ? 'failed' : 'result';
        testWidgets('$name [$mode] ${dark ? 'dark' : 'light'} — ink clears AA',
            (t) async {
          await _pump(t, _screens[name]!,
              dark: dark,
              overrides: [
                claudeGatewayProvider.overrideWith((ref) => _FakeGateway(fail: fail)),
              ]);
          expect(
              find.text(fail ? 'משהו השתבש — נסה שוב.' : 'תשובת-בדיקה של המודל',
                  findRichText: true),
              findsWidgets,
              reason: '$name must actually reach the $mode rung');
          if (dark) {
            final painted = _paintedTextColors(t);
            expect(
                // dangerDark is NOT banned outright: the adapter "ends" chips pair
                // it with their own #FEE2E2 fill (legit). The WCAG check below
                // judges every danger text against its real backdrop instead.
                painted.intersection({BsTokens.inkLight, BsTokens.mutedLight}),
                isEmpty,
                reason: '$name [$mode] paints light-only ink in dark mode');
          }
          expect(_lowContrastInk(t), isEmpty,
              reason: '$name [$mode]: ink text below WCAG AA 4.5:1');
        });
      }
    }
  }

  for (final MapEntry(key: name, value: (home, tap)) in _wave2.entries) {
    for (final dark in [true, false]) {
      testWidgets('w2 $name ${dark ? 'dark' : 'light'} — ink clears AA',
          (t) async {
        await _pump(t, home,
            dark: dark,
            size: name.startsWith('studio')
                ? const Size(2800, 1800)
                : const Size(780, 1600),
            overrides: [
              claudeGatewayProvider
                  .overrideWith((ref) => _FakeGateway(fail: false)),
              ...?_extra[name],
            ]);
        if (_needsDraft.contains(name)) {
          _seedDraft(t);
          await t.pump();
        }
        if (tap != null) {
          await t.tap(find.textContaining(tap).first);
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
        }
        if (name == 'studio_find') {
          await t.enterText(find.widgetWithText(TextField, 'מצא טקסט'), 'הזמנה');
          for (var i = 0; i < 5; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          // hit rows are the only Checkbox-bearing rows in the find pane.
          expect(find.byType(Checkbox), findsWidgets,
              reason: 'studio_find must render hit rows for the query');
        }
        final must = _mustSee[name];
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        final painted = _paintedTextColors(t);
        expect(
            painted.intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text at all — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, act, must)) in _wave3.entries) {
    for (final dark in [true, false]) {
      testWidgets('w3 $name ${dark ? 'dark' : 'light'} — ink clears AA',
          (t) async {
        await _pump(t, home, dark: dark, overrides: [
          claudeGatewayProvider
              .overrideWith((ref) => _FakeGateway(fail: false)),
        ]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(
            _paintedTextColors(t).intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, act, must)) in _wave4.entries) {
    for (final dark in [true, false]) {
      testWidgets('w4 $name ${dark ? 'dark' : 'light'} — ink clears AA',
          (t) async {
        await _pump(t, home, dark: dark, size: const Size(780, 1800));
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(
            _paintedTextColors(t).intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, act, must)) in _wave5.entries) {
    for (final dark in [true, false]) {
      testWidgets('w5 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home, dark: dark, size: const Size(780, 1690));
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, act, must)) in _wave6.entries) {
    for (final dark in [true, false]) {
      testWidgets('w6 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home, dark: dark, size: const Size(780, 1690));
        await _settle(t, 3);
        final before = find.byType(Text).evaluate().length;
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(find.byType(Text).evaluate().length, isNot(before),
            reason: '$name: the drill must actually change the screen');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, act, must)) in _wave7.entries) {
    for (final dark in [true, false]) {
      testWidgets('w7 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home, dark: dark, size: const Size(780, 1690));
        await _settle(t, 3);
        final before = find.byType(Text).evaluate().length;
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(find.byType(Text).evaluate().length, greaterThan(before),
            reason: '$name: the sheet / panel must actually open');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, role, act, must))
      in _wave8.entries) {
    for (final dark in [true, false]) {
      testWidgets('w8 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home,
            dark: dark,
            size: const Size(780, 1690),
            overrides: [
              ..._as(role),
              if (_pastGate.contains(name))
                docsGateOverrideProvider.overrideWith((_) => true),
            ]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, role, act, must))
      in _wave9.entries) {
    for (final dark in [true, false]) {
      testWidgets('w9 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home,
            dark: dark,
            size: const Size(780, 1690),
            overrides: [if (role != null) ..._as(role)]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(
            _paintedTextColors(t).intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, role, act, must))
      in _wave10.entries) {
    for (final dark in [true, false]) {
      testWidgets('w10 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home,
            dark: dark,
            size: const Size(780, 1690),
            overrides: [if (role != null) ..._as(role)]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(
            _paintedTextColors(t).intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, role, act, must))
      in _wave11.entries) {
    for (final dark in [true, false]) {
      testWidgets('w11 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        await _pump(t, home,
            dark: dark,
            size: const Size(780, 1690),
            overrides: [if (role != null) ..._as(role)]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(
            _paintedTextColors(t).intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  for (final MapEntry(key: name, value: (home, role, act, must))
      in _wave12.entries) {
    for (final dark in [true, false]) {
      testWidgets('w12 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        if (name == 'word_finder') {
          SharedPreferences.setMockInitialValues({
            'bs.feature-flags.v1': [kWordFinderFlag],
          });
        }
        if (name.startsWith('trade_')) {
          SharedPreferences.setMockInitialValues({
            'bs.trades.v1':
                jsonEncode(const TradesDoc(trades: [_w12Trade]).toJson()),
          });
        }
        await _pump(t, home,
            dark: dark,
            size: const Size(780, 1690),
            overrides: [if (role != null) ..._as(role)]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        expect(
            _paintedTextColors(t).intersection({
              BsTokens.inkLight, BsTokens.mutedLight,
              BsTokens.inkDark, BsTokens.mutedDark,
            }),
            isNotEmpty,
            reason: '$name rendered no ink text — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }

  // w13 review: status / disabled pairs the generic guard doesn't judge
  // (not ink-family) — prove the dark values chosen for them clear AA.
  testWidgets('w13 dark status pairs clear AA on their real surfaces',
      (t) async {
    final dark = AppTheme.dark().colorScheme;
    final sheet = dark.surface; // import sheets
    final banner = Color.alphaBlend(const Color(0x33E03131), dark.surface);
    final pairs = <String, (Color, Color, double)>{
      'import success': (const Color(0xFF4ADE80), sheet, 4.5),
      'import warn': (const Color(0xFFFBBF24), sheet, 4.5),
      'import outlined btn': (BsTokens.brand, sheet, 4.5),
      'budget over-banner': (BsTokens.dangerOnDark, banner, 4.5),
      'timeline pending icon': (BsTokens.mutedDark,
          dark.surfaceContainerHighest, 3),
      'disabled pill label': (BsTokens.mutedDark,
          dark.surfaceContainerHighest, 3),
    };
    for (final MapEntry(key: n, value: (fg, bg, min)) in pairs.entries) {
      expect(_contrast(fg, bg), greaterThanOrEqualTo(min),
          reason: '$n: ${_contrast(fg, bg).toStringAsFixed(2)}:1');
    }
  });
  for (final MapEntry(key: name, value: (home, role, act, must))
      in _wave13.entries) {
    for (final dark in [true, false]) {
      testWidgets('w13 $name ${dark ? 'dark' : 'light'} — ink + icons clear AA',
          (t) async {
        final flag = switch (name) {
          'quick_pad' => kWordFinderFlag,
          _ => null,
        };
        if (flag != null) {
          SharedPreferences.setMockInitialValues({
            'bs.feature-flags.v1': [flag],
          });
        }
        if (name == 'trade_publish') {
          SharedPreferences.setMockInitialValues({
            'bs.trades.v1':
                jsonEncode(const TradesDoc(trades: [_w12Trade]).toJson()),
          });
        }
        await _pump(t, home,
            dark: dark,
            size: const Size(780, 1690),
            overrides: [
              if (role != null) ..._as(role),
              if (name == 'store_compare_line')
                storeInventoryRepositoryProvider.overrideWithValue(
                    StoreInventoryRepository(_W13Inventory())),
            ]);
        await _settle(t, 3);
        if (act != null) await act(t);
        if (must != null) {
          expect(find.textContaining(must, findRichText: true), findsWidgets,
              reason: '$name must actually reach its target ("$must")');
        }
        // Non-vacuous: ink-family TEXT or ink-family ICONS were painted (some
        // surfaces' converted sites are icons/secondary text only; in light a
        // converted grey keeps its original non-ink value).
        final inkSet = {
          BsTokens.inkLight, BsTokens.mutedLight,
          BsTokens.inkDark, BsTokens.mutedDark,
        };
        final inkIcons = find.byType(Icon).evaluate().where(
            (e) => inkSet.contains((e.widget as Icon).color));
        expect(
            _paintedTextColors(t).intersection(inkSet).isNotEmpty ||
                inkIcons.isNotEmpty ||
                !dark,
            isTrue,
            reason: '$name rendered no ink — the check would be vacuous');
        expect(_lowContrastInk(t), isEmpty,
            reason: '$name: ink text below WCAG AA 4.5:1');
        expect(_lowContrastIcons(t), isEmpty,
            reason: '$name: icon below WCAG 1.4.11 3:1');
      });
    }
  }
}
