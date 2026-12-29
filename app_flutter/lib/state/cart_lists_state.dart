import 'package:buildsmart/state/smart_cart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

typedef CartItem = ({String emoji, String name, int qty, String price});

class CartList {
  final String id;
  final String name;
  final List<CartItem> items;
  final DateTime createdAt;

  /// The cart lines exactly as they were when the list was saved — brand,
  /// product key (⇒ the real photo), unit price, quantity and accessories.
  /// [items] is only a display summary ({emoji, name, qty, total}); rebuilding
  /// the cart from it lost all of that, and a line whose total was not a
  /// multiple of its quantity (3 × ₪10 + a ₪5 accessory) came back as ONE unit.
  /// Null for a list saved before this field existed ⇒ the legacy rebuild.
  final List<SmartCartLine>? lines;

  CartList({
    required this.id,
    required this.name,
    required this.items,
    required this.createdAt,
    this.lines,
  });

  CartList copyWith({
    String? id,
    String? name,
    List<CartItem>? items,
    DateTime? createdAt,
    List<SmartCartLine>? lines,
  }) {
    return CartList(
      id: id ?? this.id,
      name: name ?? this.name,
      items: items ?? this.items,
      createdAt: createdAt ?? this.createdAt,
      lines: lines ?? this.lines,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'items': items
          .map((item) => {
                'emoji': item.emoji,
                'name': item.name,
                'qty': item.qty,
                'price': item.price,
              })
          .toList(),
      'createdAt': createdAt.toIso8601String(),
      // Emitted only when present ⇒ a legacy list re-encodes byte-for-byte.
      if (lines != null) 'lines': lines!.map((l) => l.toJson()).toList(),
    };
  }

  factory CartList.fromJson(Map<String, dynamic> json) {
    return CartList(
      id: json['id'] as String,
      name: json['name'] as String,
      items: (json['items'] as List<dynamic>)
          .map((item) => (
                emoji: item['emoji'] as String,
                name: item['name'] as String,
                qty: (item['qty'] as num).toInt(),
                price: item['price'] as String,
              ))
          .toList(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      lines: _decodeLines(json['lines']),
    );
  }

  /// Tolerant: a missing or malformed `lines` falls back to the legacy
  /// rebuild from [items] rather than failing the whole list (a throw here
  /// would reset EVERY saved list — see `_load`).
  static List<SmartCartLine>? _decodeLines(Object? raw) {
    if (raw is! List) return null;
    try {
      return [
        for (final e in raw)
          SmartCartLine.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
    } on Object catch (e) {
      debugPrint('cart-lists: unreadable lines, using the summary: $e');
      return null;
    }
  }
}

class CartListsNotifier extends StateNotifier<List<CartList>> {
  CartListsNotifier() : super([]) {
    _ready = _load();
  }

  /// The constructor's load. Every mutator awaits it FIRST: Dart runs an async
  /// body synchronously up to its first await, so on a cold provider the
  /// constructor's `_load()` is already parked on prefs / the server read when
  /// the first `save` lands. Without this wait the mutation flipped the
  /// `_loaded` latch, the load then dropped the stored list, and `_persist`
  /// wrote "just the new item" over everything saved (nightly 2026-11-29).
  late final Future<void> _ready;

  /// True once any mutation has been applied (or _load completes).
  /// Guards against _load clobbering a mutation that arrived before prefs.
  bool _loaded = false;

  /// Monotonic id suffix — web DateTime is ~1ms-precise, so two saves in the
  /// same millisecond would collide on a timestamp-only id, and `deleteList(id)`
  /// would then remove BOTH. Mirrors worker_notifs / worker_trainings.
  int _seq = 0;

  @override
  set state(List<CartList> value) {
    _loaded = true; // mutation happened — block any pending _load
    super.state = value;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString('bs.cart-lists.v1');
      if (json == null) {
        _loaded = true;
        return;
      }
      final decoded = jsonDecode(json) as List<dynamic>;
      final list = decoded
          .map((item) => CartList.fromJson(item as Map<String, dynamic>))
          .toList();
      if (!_loaded) {
        super.state = list; // bypass setter so we don't re-persist on load
        _loaded = true;
      }
    } catch (e) {
      // Corrupt persisted payload — reset to empty, but LOG it: a silent reset
      // would make a decode regression invisible in the field.
      debugPrint('cart-lists: corrupt payload, resetting to empty: $e');
      _loaded = true;
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = jsonEncode(state.map((list) => list.toJson()).toList());
      await prefs.setString('bs.cart-lists.v1', json);
    } catch (e) {
      // Silently fail
    }
  }

  Future<void> saveCart(
    String name,
    List<CartItem> items, {
    List<SmartCartLine>? lines,
  }) async {
    await _ready; // never mutate before the stored list is in
    final newList = CartList(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      name: name,
      items: items,
      createdAt: DateTime.now(),
      lines: lines == null ? null : List.unmodifiable(lines),
    );
    state = [...state, newList];
    await _persist();
  }

  Future<void> deleteList(String id) async {
    await _ready; // never mutate before the stored list is in
    state = state.where((list) => list.id != id).toList();
    await _persist();
  }

  Future<void> clearAllLists() async {
    await _ready; // never mutate before the stored list is in
    state = [];
    await _persist();
  }
}

final cartListsProvider =
    StateNotifierProvider<CartListsNotifier, List<CartList>>(
  (_) => CartListsNotifier(),
);
