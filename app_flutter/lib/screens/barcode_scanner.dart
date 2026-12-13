import 'package:buildsmart/theme/tokens.dart';
import 'package:buildsmart/widgets/camera_error_view.dart';
import 'package:buildsmart/widgets/studio/cfg_text.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Native barcode scanner — opens a camera view, on first detected
/// code closes itself with the value. Allowed under R2 because it's
/// a primary device modal (like a file picker), not a feature view.
class BarcodeScanner extends StatefulWidget {
  const BarcodeScanner({super.key});

  @override
  State<BarcodeScanner> createState() => _BarcodeScannerState();
}

class _BarcodeScannerState extends State<BarcodeScanner> {
  final MobileScannerController _ctl = MobileScannerController();
  final TextEditingController _manualCtl = TextEditingController();
  bool _done = false;

  @override
  void dispose() {
    _ctl.dispose();
    _manualCtl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    if (_done) return;
    final code = cap.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;
    _done = true;
    Navigator.of(context).pop(code);
  }

  /// #1 — manual fallback: a typed מק"ט pops through the SAME path as a
  /// scanned barcode ([Navigator.pop] with the code String), so every caller
  /// of [openBarcodeScanner] is unchanged. Critical on desktop web / denied
  /// camera permission, where the camera feed never starts.
  void _submitManual() {
    if (_done) return;
    final code = _manualCtl.text.trim();
    if (code.isEmpty) return;
    _done = true;
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        // The bar is FIXED black (camera chrome), so its title and ✕ must be
        // fixed white: without this they inherit the theme's onSurface — dark
        // ink on black in the light theme, i.e. an invisible close button.
        foregroundColor: Colors.white,
        title: CfgText('barcode_scanner.scan_title', 'סריקת ברקוד'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'סגור',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: MobileScanner(
        controller: _ctl,
        onDetect: _onDetect,
        // Camera still starting → say so, instead of a bare black screen.
        // (Static text, not a spinner: an endless animation would hang every
        // `pumpAndSettle` that opens the scanner where no camera ever starts.)
        placeholderBuilder:
            (context, child) => const ColoredBox(
              color: Colors.black,
              child: Center(
                // The camera may never start (a pending permission prompt, no
                // plugin) — so point at the manual field here too.
                child: Text(
                  'מפעיל מצלמה…\nאפשר גם להקליד את המק"ט בשדה שלמטה',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13.5),
                ),
              ),
            ),
        // Camera unavailable → the message, plus a pointer to the manual field
        // (the way forward on desktop web / denied permission).
        errorBuilder:
            (context, error, child) => Column(
              children: [
                Expanded(child: cameraPermissionErrorView(context)),
                const Padding(
                  padding: EdgeInsets.all(BsTokens.space4),
                  child: Text(
                    'אפשר גם להקליד את המק"ט בשדה שלמטה',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 13.5),
                  ),
                ),
              ],
            ),
        // Centered reticle — an OVERLAY of the live feed only, so it is never
        // drawn across the loading or the error message. Scales down
        // on a narrow screen.
        overlayBuilder: (context, constraints) {
          // 3:2 frame, ≤240 wide, and never taller than 80% of a short body
          // (landscape / keyboard open).
          final w = [
            240.0,
            constraints.maxWidth * 0.75,
            constraints.maxHeight * 0.8 * 1.5,
          ].reduce((a, b) => a < b ? a : b);
          return Center(
            child: Container(
              width: w,
              height: w * 2 / 3,
              decoration: BoxDecoration(
                border: Border.all(color: BsTokens.brand, width: 3),
                borderRadius: BorderRadius.circular(BsTokens.radiusCard),
              ),
            ),
          );
        },
      ),
      // #1 — ALWAYS-visible manual fallback bar (it lives outside the
      // MobileScanner subtree, so it stays reachable when `errorBuilder`
      // shows `cameraPermissionErrorView` — denied permission / no camera /
      // desktop web). Typing a מק"ט pops through the same path as a scan.
      // A Scaffold does NOT lift its bottomNavigationBar above the keyboard
      // (only the body resizes) — pad by the keyboard inset, or the field is
      // typed into blind.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: Container(
            color: Colors.black,
            padding: const EdgeInsets.fromLTRB(
              BsTokens.space3,
              BsTokens.space2,
              BsTokens.space3,
              BsTokens.space3,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualCtl,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _submitManual(),
                    decoration: InputDecoration(
                      hintText: 'הקלד מק"ט ידנית',
                      hintStyle: const TextStyle(
                        color: Colors.white60,
                        fontSize: 13.5,
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white10,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: BsTokens.space3,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          BsTokens.radiusPill,
                        ),
                        borderSide: BorderSide.none,
                      ),
                      // Visible keyboard-focus indicator on the black bar.
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          BsTokens.radiusPill,
                        ),
                        borderSide: const BorderSide(
                          color: Colors.white,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: BsTokens.space2),
                // ≥48dp confirm — same pop as a scanned code.
                // One button node, with a tooltip (= its screen-reader label).
                IconButton.filled(
                  onPressed: _submitManual,
                  tooltip: 'חפש לפי מק"ט',
                  icon: const Icon(Icons.search),
                  style: IconButton.styleFrom(
                    backgroundColor: BsTokens.brand,
                    foregroundColor: Colors.white,
                    fixedSize: const Size(48, 48),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Convenience launcher — opens the scanner and RETURNS the scanned code (or
/// null if cancelled), so callers can route it into the live search query.
Future<String?> openBarcodeScanner(BuildContext context) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => const BarcodeScanner(),
      fullscreenDialog: true,
    ),
  );
}
