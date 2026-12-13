// The buyer's delivery address + notes-for-the-courier, as shown to the OTHER
// side of the order (store / courier).
//
// Checkout captures both onto the engine `Order` (`shipTo` / `notes`) and they
// sync to the server, but the store/courier projection (`SysOrder`) dropped
// them — so the courier saw only the project name and never the address or the
// "ring twice / leave at the gate" note. This is the single read-only renderer
// every store/courier surface uses for them.
//
// GUARD: an order with neither (every seed / legacy order) renders NOTHING —
// `SizedBox.shrink()`, zero height — so those cards are unchanged.

import 'package:flutter/material.dart';

class OrderShipNotes extends StatelessWidget {
  const OrderShipNotes({
    required this.shipTo,
    required this.notes,
    super.key,
    this.compact = false,
    this.bottomGap = 0,
  });

  /// "Where to ship" as the buyer typed it at checkout ('' when not set).
  final String shipTo;

  /// The buyer's notes for the courier ('' when not set).
  final String notes;

  /// Dense list cards clamp each field to 2 lines; a detail sheet shows it all.
  final bool compact;

  /// Space below the block — applied ONLY when something renders, so an order
  /// with neither field leaves no phantom gap in its host.
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    final address = shipTo.trim();
    final note = notes.trim();
    if (address.isEmpty && note.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (address.isNotEmpty) _row(context, '🏠', 'כתובת למסירה', address),
          if (note.isNotEmpty) _row(context, '📝', 'הערות לשליח', note),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String emoji, String label, String value) {
    // Theme-aware ink: these cards sit on `colorScheme.surface`.
    final ink = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Semantics(
        label: '$label: $value',
        child: ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$emoji $label: ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                // FSI…PDI: the buyer's free text is its own bidi run, so a
                // Latin/digit-led value ("Herzl 12, Apt. 3.") keeps its
                // punctuation in place inside the Hebrew line.
                TextSpan(text: '\u2068$value\u2069'),
              ],
            ),
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: TextStyle(color: ink, fontSize: 13, height: 1.35),
          ),
        ),
      ),
    );
  }
}
