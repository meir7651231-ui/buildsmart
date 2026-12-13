import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/screens/company_catalog_import_sheet.dart'
    show showCompanyCatalogImportSheet;
import 'package:buildsmart/screens/keyboard_tool_tree.dart'
    show KbToolNode, kbSuppliersNodes;
import 'package:buildsmart/screens/lipskey_brand_screen.dart';
import 'package:buildsmart/state/app_profile.dart' show kProfileEmptyCatalog;
import 'package:buildsmart/state/keyboard_overlay.dart' show kKbGlobal;
import 'package:buildsmart/state/keyboard_screen_tools.dart' show KbScreen;
import 'package:buildsmart/widgets/studio/cfg_text.dart';
import 'package:flutter/material.dart';

class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SuppliersScreen());

  static final List<KbToolNode> _kbNodes = kbSuppliersNodes();

  @override
  Widget build(BuildContext context) {
    // Theme-aware ink (dark-mode waves): the hard-coded inkLight/black38 read
    // near-invisible on the dark surface once this screen became reachable.
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.6);
    final Widget body = Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: bsInk(context),
          elevation: 0,
          title: CfgText(
            'suppliers_screen.title',
            'ספקים ומותגים',
            style: TextStyle(
              color: bsInk(context),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: ListView(
          children: [
            // Clean shell: no catalog → no brand entry (the tile would open a
            // brand screen with nothing behind it) — an honest empty state
            // instead of a bare background.
            if (kProfileEmptyCatalog)
              Padding(
                padding: const EdgeInsets.only(top: 120),
                child: Column(
                  children: [
                    const Text('🏪', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 10),
                    Text(
                      'אין ספקים עדיין',
                      style: TextStyle(
                        color: bsInk(context),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ספקים ומותגים יופיעו כשקטלוג החברה ייטען',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    // Owner-approved import flow: opens the CSV template +
                    // upload sheet — the clean shell's way to load a catalog.
                    TextButton(
                      onPressed: () => showCompanyCatalogImportSheet(context),
                      child: const Text(
                        '📦 טעינת קטלוג החברה',
                        style: TextStyle(
                          color: BsTokens.brandDark,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              _SupplierTile(
                emoji: '🏭',
                title: 'ליפסקי ברקן',
                subtitle: 'אינסטלציה וסניטציה • $kLipskeyProductCount מוצרים',
                onTap: () =>
                    Navigator.push(context, LipskeyBrandScreen.route()),
              ),
          ],
        ),
      ),
    );
    return kKbGlobal ? KbScreen(tools: _kbNodes, child: body) : body;
  }
}

class _SupplierTile extends StatelessWidget {
  const _SupplierTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.6);
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: cs.outlineVariant,
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(emoji, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: bsInk(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left, color: muted, size: 22),
          ],
        ),
      ),
    );
  }
}
