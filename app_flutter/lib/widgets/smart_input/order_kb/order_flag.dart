// ORDER_KB — the catalog-aware order keyboard (widgets/smart_input/order_kb/).
// Default OFF: BsKeyboardHost renders the legacy keyboard byte-identically.
// Enable with --dart-define=ORDER_KB=true.
const bool kOrderKb = bool.fromEnvironment('ORDER_KB');
