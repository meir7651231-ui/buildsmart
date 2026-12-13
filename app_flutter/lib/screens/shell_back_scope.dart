// SYSTEM BACK inside the shell's in-tab drills.
//
// The catalog / smart-tree / department drills are NOT routes — they are plain
// StateProviders that swap the tab's body (the app bar and bottom nav stay
// fixed). So the root Navigator had nothing to pop, and an Android hardware /
// gesture BACK (or the browser's Back) from three levels deep in the catalog
// went straight to `SystemNavigator.pop` and CLOSED THE APP.
//
// [ShellBackScope] wraps the shell's tab stack in a [PopScope]: while the
// VISIBLE tab has a drill level open, BACK is consumed and steps up exactly one
// level; at the top level it lets the pop through (the app closes, as before).
//
// Two rules the scope must keep:
//   • TAB-AWARE — `catalogTreePathProvider` survives a switch to עדכונים / חנות
//     (the bottom nav only clears it for בית / מחלקות), so a tab-blind handler
//     would silently pop a drill the user cannot see. Only tabs 0 and 1 drill.
//   • KEYBOARD FIRST — the floating keyboard handles BACK itself (didPopRoute),
//     but the Navigator is asked BEFORE it. While the keyboard is open we do not
//     block, so "BACK closes the keyboard first" keeps working.

import 'package:buildsmart/config/org_config.dart' show moduleOn;
import 'package:buildsmart/features/global_search/global_search.dart'
    show kGlobalSearch;
import 'package:buildsmart/logic/category_division.dart' show isCatalogDept;
import 'package:buildsmart/logic/system_division.dart';
import 'package:buildsmart/screens/catalog_screen.dart';
import 'package:buildsmart/screens/departments_screen.dart';
import 'package:buildsmart/state/dial_state.dart';
import 'package:buildsmart/state/help_mode.dart';
import 'package:buildsmart/state/keyboard_overlay.dart';
import 'package:buildsmart/state/org_config_store.dart' show orgConfigProvider;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The catalog section whose category drill is the smart-tree product list.
const String _kSmartTreeSection = 'עץ חכם';

/// True while the VISIBLE shell tab has an in-tab drill level that a system
/// BACK should step out of (instead of closing the app).
///   • tab 0 (בית)    — a catalog-tree drill, or an open smart-tree category.
///   • tab 1 (מחלקות) — an open department (with or without a drill inside it).
///   • tabs 2/3       — never (they have no in-tab drill).
final shellHasBackLevelProvider = Provider<bool>((ref) {
  // The tab is COVERED → its drill is not what the user is looking at, so BACK
  // must not step it behind their back (behaviour there is unchanged):
  //   • "מצב היכרות" freezes the content under an overlay;
  //   • the global-search results panel replaces the tab while a query is live.
  if (ref.watch(helpModeProvider)) return false;
  if (kGlobalSearch &&
      moduleOn(ref.watch(orgConfigProvider), 'search') &&
      ref.watch(keyboardDiveQueryProvider).trim().length >= 2) {
    return false;
  }
  final tab = ref.watch(mainTabProvider);
  if (tab == 0) {
    if (ref.watch(catalogTreePathProvider).isNotEmpty) return true;
    return ref.watch(catalogSectionProvider) == _kSmartTreeSection &&
        ref.watch(smartTreeCatProvider) != null;
  }
  if (tab == 1) return ref.watch(homeDepartmentProvider) != null;
  return false;
});

/// Step the visible tab's drill up ONE level. Returns false when there was
/// nothing to step out of (the caller then lets the pop through).
bool shellBackStepUp(WidgetRef ref) {
  if (!ref.read(shellHasBackLevelProvider)) return false;
  final tab = ref.read(mainTabProvider);
  final path = ref.read(catalogTreePathProvider);

  if (tab == 0) {
    if (path.isNotEmpty) {
      _popDrillLevel(ref);
      return true;
    }
    if (ref.read(catalogSectionProvider) == _kSmartTreeSection &&
        ref.read(smartTreeCatProvider) != null) {
      // Same two writes as the smart-tree bar's own back arrow.
      ref.read(smartTreeQueryProvider.notifier).state = '';
      ref.read(smartTreeCatProvider.notifier).state = null;
      return true;
    }
    return false;
  }

  if (tab == 1) {
    final dept = ref.read(homeDepartmentProvider);
    if (dept == null) return false;
    // «כל המוצרים ברצף» is a view layered over the department → BACK leaves it
    // first, returning to the department's own navigation.
    if (ref.read(deptFlatProductsProvider)) {
      ref.read(deptFlatProductsProvider.notifier).state = false;
      return true;
    }
    final facets = ref.read(catalogFacetProvider);
    // A TOOL department's root IS its seeded one-node path — an empty path
    // there would show the unscoped home landing under the department's scope
    // bar. So from that root, BACK closes the department (back to the grid).
    final atToolDeptRoot =
        path.length == 1 && facets.isEmpty && !isCatalogDept(dept);
    if (path.isNotEmpty && !atToolDeptRoot) {
      _popDrillLevel(ref);
      return true;
    }
    _closeDepartment(ref);
    return true;
  }

  return false;
}

/// One level up inside a catalog-tree drill: the last selected facet first,
/// then the last tree node (with the level's scoped query reset — the same
/// cross-axis reset the keyboard's back chip does).
void _popDrillLevel(WidgetRef ref) {
  final facets = ref.read(catalogFacetProvider);
  if (facets.isNotEmpty) {
    ref.read(catalogFacetProvider.notifier).state =
        facets.sublist(0, facets.length - 1);
    return;
  }
  final path = ref.read(catalogTreePathProvider);
  if (path.isEmpty) return;
  ref.read(catalogTreeQueryProvider.notifier).state = '';
  ref.read(catalogTreePathProvider.notifier).state =
      path.sublist(0, path.length - 1);
}

/// Back to the departments grid — the same writes as the scope bar's close.
void _closeDepartment(WidgetRef ref) {
  ref.read(deptFlatProductsProvider.notifier).state = false;
  ref.read(homeDepartmentProvider.notifier).state = null;
  ref.read(catalogSystemFilterProvider.notifier).state = null;
  ref.read(catalogFacetProvider.notifier).state = const <String>[];
  ref.read(catalogTreeQueryProvider.notifier).state = '';
  ref.read(catalogTreePathProvider.notifier).state = const [];
}

/// Wraps the shell's tab stack so a system BACK steps out of the visible tab's
/// drill one level at a time instead of closing the app. Purely behavioural —
/// it adds no pixels.
class ShellBackScope extends ConsumerWidget {
  const ShellBackScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasLevel = ref.watch(shellHasBackLevelProvider);
    final keyboardOpen = ref.watch(keyboardOverlayOpenProvider);
    return PopScope(
      canPop: !hasLevel || keyboardOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shellBackStepUp(ref);
      },
      child: child,
    );
  }
}
