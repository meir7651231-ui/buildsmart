import 'dart:convert';

import 'package:buildsmart/data/repositories/carts_repository.dart';
import 'package:buildsmart/state/prefs_persisted.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

@immutable
class SmartCartAcc {
  const SmartCartAcc({
    required this.name,
    required this.emoji,
    required this.price,
    required this.qty,
  });
  final String name;
  final String emoji;
  final int price;
  final int qty;

  Map<String, dynamic> toJson() =>
      {'name': name, 'emoji': emoji, 'price': price, 'qty': qty};

  factory SmartCartAcc.fromJson(Map<String, dynamic> j) => SmartCartAcc(
        name: j['name'] as String,
        emoji: j['emoji'] as String,
        price: (j['price'] as num).toInt(),
        qty: (j['qty'] as num).toInt(),
      );
}

@immutable
class SmartCartLine {
  const SmartCartLine({
    required this.productKey,
    required this.productName,
    required this.productEmoji,
    required this.brandName,
    required this.brandPrice,
    required this.productQty,
    required this.accessories,
    this.selection = const {},
  });
  final String productKey;
  final String productName;
  final String productEmoji;
  final String brandName;
  final int brandPrice;
  final int productQty;
  final List<SmartCartAcc> accessories;

  /// The configurator selection this line carries (plan E.1 — "הקונפיג נשמר
  /// בשורה"), keyed by attribute (e.g. `{'angle': '45°'}`). EMPTY for every
  /// ordinary (non-configured) line — so its JSON stays byte-identical: the key
  /// is serialized only when non-empty and decoded tolerantly (old lines → {}).
  final Map<String, String> selection;

  int get total {
    var t = brandPrice * productQty;
    for (final a in accessories) {
      t += a.price * a.qty;
    }
    return t;
  }

  Map<String, dynamic> toJson() => {
        'productKey': productKey,
        'productName': productName,
        'productEmoji': productEmoji,
        'brandName': brandName,
        'brandPrice': brandPrice,
        'productQty': productQty,
        'accessories': accessories.map((a) => a.toJson()).toList(),
        // Emitted ONLY when non-empty ⇒ every legacy (unconfigured) line encodes
        // byte-for-byte as before (no new key in the payload).
        if (selection.isNotEmpty) 'selection': selection,
      };

  factory SmartCartLine.fromJson(Map<String, dynamic> j) => SmartCartLine(
        productKey: j['productKey'] as String,
        productName: j['productName'] as String,
        productEmoji: j['productEmoji'] as String,
        brandName: j['brandName'] as String,
        brandPrice: (j['brandPrice'] as num).toInt(),
        productQty: (j['productQty'] as num).toInt(),
        accessories: (j['accessories'] as List<dynamic>)
            .map((e) => SmartCartAcc.fromJson(e as Map<String, dynamic>))
            .toList(),
        // TOLERANT: an old line with no `selection` key → the empty map.
        selection: (j['selection'] as Map?)?.map(
              (k, v) => MapEntry('$k', '$v'),
            ) ??
            const {},
      );
}

class SmartCartNotifier extends StateNotifier<List<SmartCartLine>>
    with PersistOnWrite<List<SmartCartLine>> {
  SmartCartNotifier([this._carts]) : super(const []) {
    _load();
  }

  /// The server store for the active cart (`carts/{uid}`) when USER_DATA_SERVER
  /// is on for a real signed-in user; null (the default) ⇒ the SharedPreferences
  /// path below, byte-identical to before. Injected by [smartCartProvider].
  final CartsRepository? _carts;

  static const _prefsKey = 'bs.smart-cart.v1';

  // The set-state auto-persist invariant + the `_loaded` load-clobber latch are
  // provided by PersistOnWrite; this engine keeps its own persistState + _load.

  Future<void> _load() async {
    final carts = _carts;
    if (carts != null) {
      // Server path (USER_DATA_SERVER): the active cart lives at `carts/{uid}`.
      try {
        seedIfUnloaded(await carts.load(carts.currentUid));
      } catch (_) {
        // Absent/unreadable — start empty (the corrupt-payload latch below).
        markLoaded();
      }
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) {
        markLoaded();
        return;
      }
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => SmartCartLine.fromJson(e as Map<String, dynamic>))
          .toList();
      seedIfUnloaded(list);
    } catch (_) {
      // Corrupt/old payload — ignore and start empty.
      markLoaded();
    }
  }

  @override
  Future<void> persistState() async {
    final carts = _carts;
    if (carts != null) {
      // Server path (USER_DATA_SERVER): mirror the whole cart to `carts/{uid}`.
      try {
        await carts.save(carts.currentUid, state);
      } catch (_) {}
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(state.map((l) => l.toJson()).toList()),
      );
    } catch (_) {}
  }

  void add(SmartCartLine line) {
    state = [...state, line];
  }

  void remove(int index) {
    state = [
      for (var i = 0; i < state.length; i++)
        if (i != index) state[i],
    ];
  }

  /// Set the quantity of the line at [index]; removes it when [qty] <= 0.
  void setLineQty(int index, int qty) {
    if (index < 0 || index >= state.length) return;
    if (qty <= 0) {
      remove(index);
      return;
    }
    final l = state[index];
    state = [
      for (var i = 0; i < state.length; i++)
        if (i == index)
          SmartCartLine(
            productKey: l.productKey,
            productName: l.productName,
            productEmoji: l.productEmoji,
            brandName: l.brandName,
            brandPrice: l.brandPrice,
            productQty: qty,
            accessories: l.accessories,
            selection: l.selection, // a qty change must not drop the config
          )
        else
          state[i],
    ];
  }

  /// Total quantity across all lines sharing [productKey].
  int qtyForKey(String productKey) => state
      .where((l) => l.productKey == productKey)
      .fold(0, (sum, l) => sum + l.productQty);

  /// Quick-add stepper: collapse all lines for [line.productKey] into the
  /// single [line]. A line with productQty <= 0 removes the product entirely.
  ///
  /// The grid/list steppers build [line] with NO accessories/config, so the
  /// priced accessories (and the selection) the product sheet already put on
  /// that key are CARRIED OVER into the collapsed line — merged by
  /// name+emoji+price with their quantities summed. Before, tapping "+" on the
  /// grid card silently deleted e.g. a ₪4 teflon tape + ₪8 gasket from the
  /// cart and dropped the subtotal.
  void setQtyForKey(SmartCartLine line) {
    final others = <SmartCartLine>[];
    final existing = <SmartCartLine>[];
    for (final l in state) {
      (l.productKey == line.productKey ? existing : others).add(l);
    }
    if (line.productQty <= 0) {
      state = others;
      return;
    }
    final merged = <String, SmartCartAcc>{};
    for (final a in [
      for (final l in existing) ...l.accessories,
      ...line.accessories,
    ]) {
      final k = '${a.name}\u0000${a.emoji}\u0000${a.price}';
      final prev = merged[k];
      merged[k] = prev == null
          ? a
          : SmartCartAcc(
              name: a.name,
              emoji: a.emoji,
              price: a.price,
              qty: prev.qty + a.qty,
            );
    }
    var selection = line.selection;
    if (selection.isEmpty) {
      for (final l in existing) {
        if (l.selection.isNotEmpty) {
          selection = l.selection;
          break;
        }
      }
    }
    // The steppers also build [line] with `brandPrice: 0` ("price unknown
    // here"), while the internal card / AI hub / plan scan put the SAME key in
    // the cart with a real unit price. Carry that price over too — otherwise
    // one "+" on the grid re-priced a ₪18 ×2 line to ₪0 ×3 and the order total
    // silently dropped. An incoming real price (> 0) still wins.
    var brandPrice = line.brandPrice;
    if (brandPrice <= 0) {
      for (final l in existing) {
        if (l.brandPrice > 0) {
          brandPrice = l.brandPrice;
          break;
        }
      }
    }
    state = [
      ...others,
      SmartCartLine(
        productKey: line.productKey,
        productName: line.productName,
        productEmoji: line.productEmoji,
        brandName: line.brandName,
        brandPrice: brandPrice,
        productQty: line.productQty,
        accessories: merged.values.toList(),
        selection: selection,
      ),
    ];
  }

  void clear() => state = const [];

  /// Session end (sign-out / account deletion): drop the DEVICE cart so the
  /// next account on this device starts empty. A no-op on the server path
  /// (USER_DATA_SERVER): that cart is already scoped to `carts/{uid}` and
  /// clearing here would erase the signed-out user's saved server cart.
  void forgetDeviceCart() {
    if (_carts != null) return;
    clear();
  }

  /// Replace every cart line with [lines] (a project's stashed snapshot). Used
  /// by the cart-per-project switch: the incoming project's snapshot becomes the
  /// live cart. Reassigns `state` (new list) so it rebuilds + persists via the
  /// setter — `SmartCartLine` is immutable so sharing the line objects is safe.
  void loadSnapshot(List<SmartCartLine> lines) => state = [...lines];
}

final smartCartProvider =
    StateNotifierProvider<SmartCartNotifier, List<SmartCartLine>>(
  // Injects the server store (`carts/{uid}`) when USER_DATA_SERVER is on for a
  // real signed-in user; null (the default) ⇒ the SharedPreferences path,
  // byte-identical to before (the provider value stays null → no rebuild).
  (ref) => SmartCartNotifier(ref.watch(cartsRepositoryProvider)),
);
