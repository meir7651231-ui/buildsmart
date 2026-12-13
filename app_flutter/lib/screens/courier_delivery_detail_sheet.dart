// #76 — גיליון פירוט משלוח (לוח השליח): "הקש לפרטים" הופך אמיתי.
//
// נפתח מהקשה על כרטיס משלוח בלוח השליח. מציג אך ורק שדות אמיתיים שכבר קיימים
// על ההזמנה ([sysOrdersProvider] → [SysOrder]): רשימת הפריטים מתוך `lines`,
// לקוח (`who`), כתובת (`site`), סכום (`sum`), והמיקום בזרימת השלבים לפי
// [kOrderFlow]. קיצורי דרך: POD (ה-[PersonaPodSheet] הקיים) וקידום המסירה דרך
// אותו hand-off משותף (`sysOrdersProvider.courierAdvance`) — בלי לעקוף את הזרם.
//
// אין המצאות: למנוע ההזמנות אין חותמות-זמן לשלבים בדמו — מוצג סדר השלבים בלבד
// עם שורת-אמת שחותמות הזמן יחוברו עם חיבור השרת.

import 'package:buildsmart/data/contractor_seeds.dart' show fMoney;
import 'package:buildsmart/data/repositories/courier_clock_repository.dart';
import 'package:buildsmart/data/supplier_data.dart';
import 'package:buildsmart/screens/courier_dashboard_screen.dart'
    show kCourierDeliveryCoins;
import 'package:buildsmart/screens/persona_pod_sheet.dart';
import 'package:buildsmart/state/board_auth.dart';
import 'package:buildsmart/state/courier_clock.dart';
import 'package:buildsmart/state/persona_fulfillment.dart';
import 'package:buildsmart/state/rewards_state.dart';
import 'package:buildsmart/state/sys_orders.dart';
import 'package:buildsmart/state/worker_notifs.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:buildsmart/widgets/confirm_dialog.dart';
import 'package:buildsmart/widgets/contact_actions.dart';
import 'package:buildsmart/widgets/order_ship_notes.dart';
import 'package:buildsmart/widgets/studio/cfg_text.dart';
import 'package:buildsmart/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the courier delivery-detail sheet for the order with [orderId].
void showCourierDeliveryDetailSheet(BuildContext context, String orderId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => Directionality(
      textDirection: TextDirection.rtl,
      child: CourierDeliveryDetailSheet(orderId: orderId),
    ),
  );
}

/// Stage pill colors — same palette as the courier job card pills.
({Color bg, Color fg}) _stageColors(OrderStage s) => switch (s) {
  OrderStage.ready => (
    bg: const Color(0xFFFFF4D6),
    fg: const Color(0xFF8A6D00),
  ),
  OrderStage.pickup => (
    bg: const Color(0xFFDCEBFF),
    fg: const Color(0xFF2B6CB0),
  ),
  // F-34: #1F8A4C on the light-green pill is 3.75:1 (< AA) — successDark.
  OrderStage.transit || OrderStage.delivered => (
    bg: const Color(0xFFD7F5DF),
    fg: BsTokens.successDark,
  ),
  _ => (bg: const Color(0xFFEFEFEF), fg: BsTokens.mutedLight),
};

class CourierDeliveryDetailSheet extends ConsumerStatefulWidget {
  const CourierDeliveryDetailSheet({required this.orderId, super.key});
  final String orderId;

  @override
  ConsumerState<CourierDeliveryDetailSheet> createState() =>
      _CourierDeliveryDetailSheetState();
}

class _CourierDeliveryDetailSheetState
    extends ConsumerState<CourierDeliveryDetailSheet> {
  /// True while an advance is awaiting (clock stamp / confirm dialog). The
  /// action button is disabled + shows a spinner, so a fast second tap can't
  /// re-enter with a stale snapshot.
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final orderId = widget.orderId;
    final orders = ref.watch(sysOrdersProvider);
    final idx = orders.indexWhere((o) => o.id == orderId);
    final order = idx >= 0 ? orders[idx] : null;
    final cs = Theme.of(context).colorScheme;
    final ink = cs.onSurface;
    final muted = cs.onSurfaceVariant;
    if (order == null) {
      // אותו מצב-ריק כן כמו ב-PersonaPodSheet — ההזמנה כבר לא קיימת.
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BsTokens.space4,
          vertical: BsTokens.space5,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📦', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            CfgText(
              'courier_delivery_detail_sheet.t01',
              'ההזמנה לא נמצאה',
              style: TextStyle(
                color: ink,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            CfgText(
              'courier_delivery_detail_sheet.t02',
              'ייתכן שההזמנה הוסרה או שהמשלוח כבר נסגר — חזרו לרשימת המשלוחים',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    final haul = haulInfo(order.haul);
    final pill = _stageColors(order.stage);
    final curIdx = kOrderFlow.indexOf(order.stage);
    // POD זמין רק כשההזמנה בידי השליח (pickup/transit) — כמו בכרטיס.
    final canPod =
        order.stage == OrderStage.pickup || order.stage == OrderStage.transit;
    // אותה לוגיקת hand-off דו-שלבית של הכרטיס: ready שייך לחנות (צפייה בלבד).
    final actionLabel = switch (order.stage) {
      OrderStage.ready => '⏳ ממתין למסירה מהחנות',
      OrderStage.pickup => '📦 אספתי מהחנות',
      OrderStage.transit => '✅ נמסר ללקוח',
      _ => null, // new/preparing — עוד אצל החנות; delivered — נסגר.
    };
    final canAct =
        order.stage == OrderStage.pickup || order.stage == OrderStage.transit;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        BsTokens.space4,
        BsTokens.space3,
        BsTokens.space4,
        BsTokens.space5,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: BsTokens.space3),

            // Header — order id + live stage pill.
            Row(
              children: [
                Expanded(
                  child: Text(
                    '📦 ${order.id}',
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 19,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: pill.bg,
                    borderRadius: BorderRadius.circular(BsTokens.radiusPill),
                  ),
                  child: Text(
                    kOrderStageLabel[order.stage] ?? '',
                    style: TextStyle(
                      color: pill.fg,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: BsTokens.space3),

            // Real order fields only (R8): customer · address · haul · sum.
            _infoRow('👤 ${order.who}'),
            // 📞/💬 — call / WhatsApp the contractor (hidden when no phone).
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ContactActions(phone: order.customerPhone),
            ),
            _infoRow('📍 ${order.site}'),
            // 🏠/📝 — the delivery address + the buyer's notes, in full.
            OrderShipNotes(
              shipTo: order.shipTo,
              notes: order.notes,
              bottomGap: BsTokens.space1,
            ),
            _infoRow('${haul.ic} דורש ${haul.name}'),
            _infoRow('${order.items} פריטים · סה״כ ${fMoney(order.sum)}'),
            const SizedBox(height: BsTokens.space3),

            // Items — the order's real lines.
            CfgText(
              'courier_delivery_detail_sheet.t03',
              'פריטי המשלוח',
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: BsTokens.space2),
            if (order.lines.isEmpty)
              // ביושר: להזמנה הזו אין שורות פריטים שמורות במנוע.
              _infoRow('אין פירוט פריטים שמור להזמנה זו')
            else
              for (final l in order.lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: BsTokens.space1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BsTokens.space4,
                      vertical: BsTokens.space2,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(BsTokens.radiusCard),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.name,
                            style: TextStyle(
                              color: ink,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Text(
                          '×${l.qty}',
                          style: TextStyle(
                            color: muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: BsTokens.space3),

            // Stage flow — the order's position in kOrderFlow. No timestamps in
            // the demo engine, so none are shown (honest).
            CfgText(
              'courier_delivery_detail_sheet.t04',
              'מסלול ההזמנה',
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: BsTokens.space2),
            for (var i = 0; i < kOrderFlow.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: BsTokens.space1),
                child: Row(
                  children: [
                    Text(
                      i < curIdx
                          ? '✓'
                          : i == curIdx
                          ? '●'
                          : '○',
                      style: TextStyle(
                        // F-34: green TEXT on the white card → successDark (AA).
                        color: i < curIdx
                            ? BsTokens.successDark
                            : i == curIdx
                            ? BsTokens.brand
                            : cs.outline,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: BsTokens.space2),
                    Text(
                      kOrderStageLabel[kOrderFlow[i]] ?? '',
                      style: TextStyle(
                        color: i == curIdx
                            ? ink : muted,
                        fontWeight: i == curIdx
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 2),
            CfgText(
              'courier_delivery_detail_sheet.t05',
              'חותמות זמן לשלבים יחוברו עם חיבור השרת',
              style: TextStyle(
                color: muted,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: BsTokens.space4),

            // Shortcut: advance through the SAME shared two-step hand-off.
            if (actionLabel != null)
              Semantics(
                liveRegion: true,
                child: FilledButton(
                  onPressed: canAct && !_busy ? () => _advance(order) : null,
                  style: FilledButton.styleFrom(
                    // F-34/F-28: white-on-#1F8A4C is 4.38:1 (< AA) → successDark.
                    // Transit used brand #F26B1D (white ≈3:1, < AA; brandDark is
                    // still 3.9:1) — successDark (5.0:1) for both steps, matching
                    // the "נמסר" confirm. Foreground via bsOnAccent (high-contrast).
                    backgroundColor: BsTokens.successDark,
                    foregroundColor: bsOnAccent(context),
                    disabledBackgroundColor: cs.surfaceContainerHighest,
                    disabledForegroundColor: muted,
                    minimumSize: const Size.fromHeight(48),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(BsTokens.radiusPill),
                    ),
                  ),
                  child: _busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(
                          actionLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                ),
              )
            else if (order.stage == OrderStage.delivered)
              _infoRow('✅ המשלוח נמסר ללקוח — סגור')
            else
              _infoRow('⏳ ההזמנה עדיין בהכנה אצל החנות'),
            const SizedBox(height: BsTokens.space2),

            // Shortcut: POD — opens the existing PersonaPodSheet.
            OutlinedButton(
              onPressed: canPod ? () => showPodSheet(context, order.id) : null,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 11),
                side: BorderSide(color: cs.outlineVariant),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BsTokens.radiusPill),
                ),
              ),
              child: CfgText(
                'courier_delivery_detail_sheet.t06',
                '📸 אישור מסירה (POD)',
                style: TextStyle(
                  color: canPod ? ink : muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            if (!canPod) ...[
              const SizedBox(height: 2),
              CfgText(
                'courier_delivery_detail_sheet.t07',
                'POD זמין משלב האיסוף (כשההזמנה בידי השליח)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: 11.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// אותו advance משותף של הכרטיס; המעבר הסופי (transit→delivered) עובר דרך
  /// confirmDestructive כמו ב-PersonaPodSheet — פעולה סופית.
  Future<void> _advance(SysOrder order) async {
    // Staleness guard (same as the dashboard card, F-12): a fast double-tap
    // lands on a button whose closure still holds the OLD snapshot. Act only
    // while the live engine still agrees with the stage this button was built
    // on, and never re-enter while a previous tap is mid-flight.
    if (_busy || !_isLive(order)) return;
    setState(() => _busy = true);
    try {
      await _advanceOnce(order);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isLive(SysOrder order) => ref
      .read(sysOrdersProvider)
      .any((x) => x.id == order.id && x.stage == order.stage);

  Future<void> _advanceOnce(SysOrder order) async {
    final wasPickup = order.stage == OrderStage.pickup;
    final wasTransit = order.stage == OrderStage.transit;
    if (wasTransit) {
      final ok = await confirmDestructive(
        context,
        title: 'אישור מסירה?',
        message: 'ההזמנה ${order.id} תסומן כנמסרה ללקוח — פעולה סופית.',
        confirmLabel: 'נמסר',
        confirmColor: BsTokens.successDark,
      );
      if (!ok || !mounted) return;
      // The dialog opened a second staleness window — re-verify.
      if (!_isLive(order)) return;
    }
    // #103: capture the long-lived container BEFORE the clock await — the
    // advance/reward are business facts and must land even if the sheet is
    // dismissed mid-write (a disposed WidgetRef can't be read). Only the
    // toast at the end stays gated on `mounted`.
    final c = ProviderScope.containerOf(context, listen: false);
    // #86.6 (F-1): ברגע המסירה — ייחוס per-שליח על רשומת ה-fulfillment.
    // נחתם רק כשסשן שליח מחובר; אחרת courierUser נשאר null בכנות.
    if (wasTransit) {
      final s = c.read(boardAuthProvider);
      if (s != null && s.role == BoardRole.courier) {
        c
            .read(fulfillmentProvider.notifier)
            .stampCourier(order.id, s.username);
      }
    }
    // F-10: חותמת שעון-המשלוחים לפני ה-advance — מוטציית ההזמנה היא הטריגר
    // ל-re-read של courierClockProvider, כך שהחותמת כבר על הדיסק כשקוראים.
    await stampCourierClock(
      order.id,
      pickedUp: wasPickup,
      delivered: wasTransit,
      repo: c.read(courierClockRepositoryProvider),
    );
    // Merged #73 + #104: no `mounted` bail here — the advance is a business
    // fact and must land even if the sheet was dismissed (#104), but it is
    // compare-and-set on the stage we saw (#73).
    c
        .read(sysOrdersProvider.notifier)
        .courierAdvance(order.id, from: order.stage);

    // Re-read: did the engine REALLY move it? (compare-and-set may no-op if
    // another screen advanced it meanwhile.) Only a real move toasts / pays.
    final after = c.read(sysOrdersProvider);
    final moved = !after.any(
      (x) => x.id == order.id && x.stage == order.stage,
    );
    if (!moved) return;

    // 🪙+🔔 COURIER v2 ב — reward on delivered, same seam as the courier
    // dashboard card. delivered is terminal + courierAdvance no-ops on it, so
    // the 🪙+🔔 pair can't double-fire for one order. The bell fires only for a
    // logged-in courier board session.
    final delivered =
        wasTransit &&
        after.any((x) => x.id == order.id && x.stage == OrderStage.delivered);
    if (delivered) {
      c.read(rewardsProvider.notifier).awardCoins(kCourierDeliveryCoins);
      final s = c.read(boardAuthProvider);
      if (s != null && s.role == BoardRole.courier) {
        c
            .read(workerNotifsProvider.notifier)
            .addNotification(
              username: s.username,
              emoji: '✅',
              title: 'המשלוח נמסר — +$kCourierDeliveryCoins מטבעות',
              body: '${order.id} · ${order.who}',
            );
      }
    }
    // State.context throws once unmounted, so check the State's own flag.
    if (!mounted) return;
    showToast(context, 'המשלוח ${order.id} עודכן — מסונכרן עם החנות והמנהל ✓');
  }

  Widget _infoRow(String text) => Padding(
    padding: const EdgeInsets.only(bottom: BsTokens.space1),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 13.5,
      ),
    ),
  );
}
