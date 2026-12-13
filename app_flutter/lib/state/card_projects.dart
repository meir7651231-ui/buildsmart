import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:buildsmart/config/app_brand.dart';
import 'package:buildsmart/data/related_info.dart';
import 'package:buildsmart/data/repositories/catalog_local.dart';
import 'package:buildsmart/data/smart_tree.dart';
import 'package:buildsmart/logic/money_format.dart';

/// A product assigned to a project location from the SmartProduct card.
/// Roadmap steps 71 (add to project), 72 (duplicate to many points),
/// 74 (cumulative project BOM).
class ProjectItem {
  const ProjectItem({
    required this.project,
    required this.location,
    required this.productKey,
    required this.brandName,
    required this.sku,
    this.qty = 1,
  });

  final String project; // e.g. "דירה 4"
  final String location; // e.g. "מטבח"
  final String productKey;
  final String brandName;
  final String sku;
  final int qty;

  String get id => '$project|$location|$productKey|$brandName';

  ProjectItem copyWith({int? qty}) => ProjectItem(
        project: project,
        location: location,
        productKey: productKey,
        brandName: brandName,
        sku: sku,
        qty: qty ?? this.qty,
      );

  Map<String, dynamic> toJson() => {
        'project': project,
        'location': location,
        'productKey': productKey,
        'brandName': brandName,
        'sku': sku,
        'qty': qty,
      };

  factory ProjectItem.fromJson(Map<String, dynamic> j) => ProjectItem(
        project: j['project'] as String,
        location: j['location'] as String,
        productKey: j['productKey'] as String,
        brandName: j['brandName'] as String,
        sku: j['sku'] as String? ?? '',
        qty: (j['qty'] as num?)?.toInt() ?? 1,
      );
}

/// Pure: merge [item] into [current], summing qty when the same id already
/// exists. Unit-testable without SharedPreferences.
List<ProjectItem> projectItemsAfterAdd(
    List<ProjectItem> current, ProjectItem item) {
  final out = <ProjectItem>[];
  var merged = false;
  for (final e in current) {
    if (e.id == item.id) {
      out.add(e.copyWith(qty: e.qty + item.qty));
      merged = true;
    } else {
      out.add(e);
    }
  }
  if (!merged) out.add(item);
  return out;
}

/// Step 75 — a plain-text customer quote for a whole project, aggregating each
/// assigned item at its estimated unit price. Pure (price via `priceFor`).
///
/// Unpriced rule: an item with no known price (SKU not in the catalog, or
/// `priceFor` returns null) is printed as "מחיר לפי ספק" — never ₪0 — and is
/// excluded from the total; the total line then states how many items it does
/// not include. ₪ amounts are thousands-grouped via [groupThousands].
String projectQuoteText(String project, List<ProjectItem> items) {
  final lines = <String>['הצעת מחיר — פרויקט "$project"'];
  var total = 0;
  var unpriced = 0;
  for (final it in items) {
    final prod = catalogProductForSku(it.sku);
    final unit = prod == null ? null : priceFor(prod);
    if (unit == null) {
      unpriced++;
      lines.add('• ${it.location}: ${it.brandName} ×${it.qty} — מחיר לפי ספק');
      continue;
    }
    final sub = unit * it.qty;
    total += sub;
    lines.add(
        '• ${it.location}: ${it.brandName} ×${it.qty} — ~₪${groupThousands(sub)}');
  }
  final excluded = unpriced == 0
      ? ''
      : unpriced == 1
          ? ' (לא כולל פריט אחד במחיר לפי ספק)'
          : ' (לא כולל $unpriced פריטים במחיר לפי ספק)';
  lines.add('סה"כ משוער: ~₪${groupThousands(total)}$excluded');
  lines.add('— נוצר ב-${AppBrand.name}');
  return lines.join('\n');
}

// ─── תבניות פרויקט (Roadmap step 80) ────────────────────────────────────────
// A template = a named set of roles; each role is matched to ONE real
// SmartProduct by a distinctive name token (first match), so a template never
// over-pulls. Grounded in real catalog products (no invented items).
const _kProjectTemplates = <({String name, List<String> keywords})>[
  (
    name: 'אמבטיה סטנדרטית',
    keywords: [
      'ברז אמבטיה',
      'ראש מקלחת',
      'אסלה',
      'מחסום רצפה',
      'סיפון לכיור',
    ],
  ),
  (
    name: 'מטבח סטנדרטי',
    keywords: ['ברז למטבח', 'סיפון כפול למטבח', 'מחסום 2" כפול למטבח'],
  ),
];

/// The ready project templates, each resolved to its real SmartProducts
/// (one per role, deduped). Roadmap step 80.
List<({String name, List<SmartProduct> products})> projectTemplates() {
  final out = <({String name, List<SmartProduct> products})>[];
  for (final t in _kProjectTemplates) {
    final products = <SmartProduct>[];
    final seen = <String>{};
    for (final kw in t.keywords) {
      // T6.3: route through the catalog repository (same const `kSmartProducts`).
      for (final sp in catalogRepo().allSmartProducts()) {
        if (sp.name.contains(kw) && seen.add(sp.key)) {
          products.add(sp);
          break;
        }
      }
    }
    out.add((name: t.name, products: products));
  }
  return out;
}

class CardProjectsNotifier extends StateNotifier<List<ProjectItem>> {
  CardProjectsNotifier() : super(const []) {
    _load();
  }

  static const _key = 'bs.card-projects.v1';

  /// True once any mutation has been applied (or _load completes).
  /// Guards against _load clobbering a mutation that arrived before prefs.
  bool _loaded = false;

  // Setter does NOT persist — the mutators (add/addToLocations/applyTemplate/
  // removeProject) persist explicitly (the cart_lists shape), so we only flag
  // the load-guard here.
  @override
  set state(List<ProjectItem> value) {
    _loaded = true; // mutation happened — block any pending _load
    super.state = value;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final list = (jsonDecode(raw) as List)
            .map((e) => ProjectItem.fromJson(e as Map<String, dynamic>))
            .toList();
        if (!_loaded) {
          super.state = list; // bypass setter so we don't re-persist on load
          _loaded = true;
        }
      } catch (_) {
        // corrupt/legacy payload — keep default state
        _loaded = true;
      }
    } else {
      _loaded = true;
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(state.map((e) => e.toJson()).toList()));
  }

  /// Step 71 — add one product to a project location (merges qty).
  void add(ProjectItem item) {
    state = projectItemsAfterAdd(state, item);
    _persist();
  }

  /// Step 72 — duplicate the same product to several locations at once.
  void addToLocations(ProjectItem template, List<String> locations) {
    var next = state;
    for (final loc in locations) {
      next = projectItemsAfterAdd(
          next, ProjectItem(
              project: template.project,
              location: loc,
              productKey: template.productKey,
              brandName: template.brandName,
              sku: template.sku,
              qty: template.qty));
    }
    state = next;
    _persist();
  }

  /// Step 80 — add all of a template's products (at their recommended brand)
  /// to [project] under [location].
  void applyTemplate(
      String project, String location, List<SmartProduct> products) {
    var next = state;
    for (final sp in products) {
      final b = sp.recBrand;
      next = projectItemsAfterAdd(
          next,
          ProjectItem(
              project: project,
              location: location,
              productKey: sp.key,
              brandName: b.name,
              sku: b.sku ?? ''));
    }
    state = next;
    _persist();
  }

  void removeProject(String project) {
    state = state.where((e) => e.project != project).toList();
    _persist();
  }

  List<ProjectItem> forProject(String project) =>
      state.where((e) => e.project == project).toList();

  int get totalUnits => state.fold(0, (s, e) => s + e.qty);

  Set<String> get projects => {for (final e in state) e.project};
}

final cardProjectsProvider =
    StateNotifierProvider<CardProjectsNotifier, List<ProjectItem>>(
  (_) => CardProjectsNotifier(),
);
