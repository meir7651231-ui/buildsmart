import 'package:buildsmart/screens/chats_screen.dart';
import 'package:buildsmart/state/chat_settings.dart';
import 'package:buildsmart/state/under_construction.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:buildsmart/widgets/studio/cfg_text.dart';
import 'package:buildsmart/widgets/studio/cfg_visible.dart';
import 'package:buildsmart/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Full-screen Chat settings — 9 categories, ~40 leaves.
/// Active leaves persisted via [chatSettingsProvider];
/// the rest show "בבנייה" toast on tap.
class ChatSettingsScreen extends ConsumerWidget {
  const ChatSettingsScreen({super.key});

  static Route<void> route() =>
      MaterialPageRoute<void>(builder: (_) => const ChatSettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        title: CfgText(
          'chat_settings_screen.t01',
          'הגדרות שיחות',
          style: TextStyle(
            color: bsInk(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        iconTheme: IconThemeData(color: bsPick(context, Colors.black54, BsTokens.mutedDark)),
        actions: [
          IconButton(
            tooltip: 'איפוס לברירת מחדל',
            icon: Icon(Icons.restart_alt, color: bsPick(context, Colors.black54, BsTokens.mutedDark)),
            onPressed: () => _confirmReset(context, ref),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: const [
          _QuickReplyBanner(),
          _PresenceSection(),
          _ChatNotifSection(),
          _MediaSection(),
          _ChatPrivacySection(),
          _BackupSection(),
          _LangSection(),
          _BusinessSection(),
          _BotSection(),
          _ArchiveSection(),
          SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: Theme.of(ctx).colorScheme.surface,
            title: CfgText(
              'chat_settings_screen.t02',
              'איפוס הגדרות?',
              style: TextStyle(color: bsInk(context)),
            ),
            content: CfgText(
              'chat_settings_screen.t03',
              'כל הגדרות השיחות יוחזרו לברירת המחדל.',
              style: TextStyle(color: bsPick(context, Colors.black54, BsTokens.mutedDark)),
            ),
            actions: [
              // composite hide: whole cancel button vanishes, not just its label.
              CfgVisible(
                'chat_settings_screen.t04',
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: CfgText('chat_settings_screen.t04', 'ביטול'),
                ),
              ),
              // composite hide: whole reset button vanishes, not just its label.
              CfgVisible(
                'chat_settings_screen.t05',
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                  ),
                  child: CfgText('chat_settings_screen.t05', 'אפס'),
                ),
              ),
            ],
          ),
    );
    if ((ok ?? false) && context.mounted) {
      await ref.read(chatSettingsProvider.notifier).reset();
      if (context.mounted) showToast(context, 'הגדרות אופסו');
    }
  }
}

// ─── quick-reply banner (top) ─────────────────────────────────────────────────

class _QuickReplyBanner extends StatelessWidget {
  const _QuickReplyBanner();

  static const _templates = [
    'בדרך אליך 🚗',
    'אאשר בקרוב ✅',
    'קיבלתי, תודה 🙏',
    'נחזור אליך 📞',
  ];

  /// Honest info: the quick-reply set is fixed in this build. Tapping a chip
  /// copies it; custom templates aren't editable yet.
  void _showEditInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: CfgText('chat_settings_screen.t06', 'תשובות מהירות'),
        content: const Text(
          'התבניות קבועות בגרסה זו. הקש על תבנית כדי להעתיק אותה — '
          'עריכת תבניות מותאמות אישית תתווסף בהמשך.',
          textAlign: TextAlign.right,
        ),
        actions: [
          // composite hide: whole "הבנתי" button vanishes, not just its label.
          CfgVisible(
            'chat_settings_screen.t07',
            child: TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: CfgText('chat_settings_screen.t07', 'הבנתי'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('⚡', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Flexible(
                child: CfgText(
                  'chat_settings_screen.t08',
                  'תשובות מהירות',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: bsInk(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              const Spacer(),
              // composite hide: whole "ערוך" tap-link vanishes, not just its label.
              CfgVisible(
                'chat_settings_screen.t09',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showEditInfo(context),
                  // ≥48dp tap target around the small link (a11y), without
                  // enlarging the visible text.
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: CfgText(
                        'chat_settings_screen.t09',
                        'ערוך',
                        style: TextStyle(color: BsTokens.brand, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final t in _templates)
                GestureDetector(
                  // Real action: copy the template to the clipboard for pasting
                  // into any chat (no chat is open from the settings screen).
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: t));
                    if (context.mounted) {
                      showToast(context, 'התבנית הועתקה');
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: bsFill(context, const Color(0xFFF2F3F5)),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: bsHairline(context, const Color(0xFFE0E0E0))),
                    ),
                    child: Text(
                      t,
                      style: TextStyle(
                        color: bsInk(context),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── 1. presence & read receipts ─────────────────────────────────────────────

class _PresenceSection extends ConsumerWidget {
  const _PresenceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '💬',
      title: 'שיחות וחיווי',
      children: [
        _SwitchRow(
          label: 'אישורי קריאה',
          value: settings.readReceipts,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(readReceipts: v)),
        ),
        _SwitchRow(
          label: 'חיווי הקלדה',
          value: settings.typingIndicator,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(typingIndicator: v)),
        ),
        _SwitchRow(
          label: 'תצוגה מקדימה בנעילה',
          value: settings.lockScreenPreview,
          underConstruction: true,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(lockScreenPreview: v)),
        ),
        _SwitchRow(
          label: 'פתיחת שיחה (מענה ראשוני)',
          value: settings.initialResponseEnabled,
          underConstruction: true,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(initialResponseEnabled: v)),
        ),
        _RadioGroupRow<ChatLastSeen>(
          label: 'זמן מקוון אחרון',
          value: settings.lastSeenPrivacy,
          options: const [
            (value: ChatLastSeen.everyone, label: 'כולם'),
            (value: ChatLastSeen.contacts, label: 'אנשי קשר'),
            (value: ChatLastSeen.nobody, label: 'אף אחד'),
          ],
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(lastSeenPrivacy: v)),
        ),
      ],
    );
  }
}

// ─── 2. chat notifications ───────────────────────────────────────────────────

class _ChatNotifSection extends ConsumerWidget {
  const _ChatNotifSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '🔔',
      title: 'התראות שיחה',
      children: [
        _SwitchRow(
          label: 'צלצול שיחה נכנסת',
          value: settings.callRingEnabled,
          underConstruction: true,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(callRingEnabled: v)),
        ),
        _SwitchRow(
          label: 'התראת הודעה חדשה',
          value: settings.messageAlertEnabled,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(messageAlertEnabled: v)),
        ),
        _SwitchRow(
          label: 'רטט',
          value: settings.chatVibration,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(chatVibration: v)),
        ),
        const _PlaceholderRow(label: 'צלצול לפי איש קשר'),
        const _PlaceholderRow(label: 'השתקת שיחה ספציפית'),
      ],
    );
  }
}

// ─── 3. media & audio ────────────────────────────────────────────────────────

class _MediaSection extends ConsumerWidget {
  const _MediaSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '🎙️',
      title: 'מדיה ושמע',
      underConstruction: true,
      children: [
        _RadioGroupRow<ChatMediaDownload>(
          label: 'הורדה אוטומטית',
          value: settings.mediaDownload,
          options: const [
            (value: ChatMediaDownload.wifiOnly, label: 'WiFi בלבד'),
            (value: ChatMediaDownload.cellular, label: 'WiFi + סלולרי'),
            (value: ChatMediaDownload.both, label: 'תמיד'),
            (value: ChatMediaDownload.never, label: 'אף פעם'),
          ],
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(mediaDownload: v)),
        ),
        _RadioGroupRow<ChatImageQuality>(
          label: 'איכות תמונות נשלחות',
          value: settings.imageQuality,
          options: const [
            (value: ChatImageQuality.original, label: 'מקורית'),
            (value: ChatImageQuality.high, label: 'גבוהה'),
            (value: ChatImageQuality.medium, label: 'בינונית'),
          ],
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(imageQuality: v)),
        ),
        _SwitchRow(
          label: 'דחיסת וידאו',
          value: settings.compressVideo,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(compressVideo: v)),
        ),
        const _PlaceholderRow(label: 'ניהול אחסון'),
      ],
    );
  }
}

// ─── 4. privacy ──────────────────────────────────────────────────────────────

class _ChatPrivacySection extends ConsumerWidget {
  const _ChatPrivacySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '👥',
      title: 'פרטיות',
      children: [
        _RadioGroupRow<ChatPrivacy>(
          label: 'מי יכול לפתוח שיחה',
          value: settings.chatPrivacy,
          underConstruction: true,
          options: const [
            (value: ChatPrivacy.everyone, label: 'כולם'),
            (value: ChatPrivacy.contacts, label: 'אנשי קשר בלבד'),
            (value: ChatPrivacy.saved, label: 'שמורים בלבד'),
          ],
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(chatPrivacy: v)),
        ),
        const _PlaceholderRow(label: 'חסימת משתמשים'),
        const _PlaceholderRow(label: 'פרטי הפרופיל (תמונה / ביוגרפיה)'),
        _ActionRow(
          label: 'מחיקת היסטוריה',
          buttonLabel: 'מחק',
          destructive: true,
          onTap: () => _confirmClearHistory(context, ref),
        ),
      ],
    );
  }

  Future<void> _confirmClearHistory(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: Theme.of(ctx).colorScheme.surface,
            title: CfgText(
              'chat_settings_screen.t10',
              'מחיקת היסטוריית שיחות',
              style: TextStyle(color: bsInk(context)),
            ),
            content: CfgText(
              'chat_settings_screen.t11',
              'היסטוריית השיחות תימחק והשיחות ייפתחו ריקות.',
              style: TextStyle(color: bsPick(context, Colors.black54, BsTokens.mutedDark)),
            ),
            actions: [
              // composite hide: whole cancel button vanishes, not just its label.
              CfgVisible(
                'chat_settings_screen.t12',
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: CfgText('chat_settings_screen.t12', 'ביטול'),
                ),
              ),
              // composite hide: whole delete button vanishes, not just its label.
              CfgVisible(
                'chat_settings_screen.t13',
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                  ),
                  child: CfgText('chat_settings_screen.t13', 'מחק'),
                ),
              ),
            ],
          ),
    );
    if ((ok ?? false) && context.mounted) {
      ref.read(chatHistoryClearedProvider.notifier).clearAll();
      if (context.mounted) showToast(context, 'ההיסטוריה נמחקה');
    }
  }
}

// ─── 5. backup & export ──────────────────────────────────────────────────────

class _BackupSection extends ConsumerWidget {
  const _BackupSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '💾',
      title: 'גיבוי וייצוא',
      underConstruction: true,
      children: [
        _SwitchRow(
          label: 'גיבוי לענן',
          value: settings.backupEnabled,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(backupEnabled: v)),
        ),
        if (settings.backupEnabled)
          _RadioGroupRow<ChatBackupFreq>(
            label: 'תדירות גיבוי',
            value: settings.backupFreq,
            options: const [
              (value: ChatBackupFreq.daily, label: 'יומי'),
              (value: ChatBackupFreq.weekly, label: 'שבועי'),
              (value: ChatBackupFreq.monthly, label: 'חודשי'),
            ],
            onChanged:
                (v) => ref
                    .read(chatSettingsProvider.notifier)
                    .update((s) => s.copyWith(backupFreq: v)),
          ),
        const _PlaceholderRow(label: 'ייצוא היסטוריה (CSV)'),
        const _PlaceholderRow(label: 'מחיקת גיבוי ענן'),
      ],
    );
  }
}

// ─── 6. language & translation ───────────────────────────────────────────────

class _LangSection extends ConsumerWidget {
  const _LangSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '🌐',
      title: 'שפה ותרגום',
      underConstruction: true,
      children: [
        _RadioGroupRow<ChatLang>(
          label: 'שפת ממשק',
          value: settings.lang,
          options: const [
            (value: ChatLang.he, label: 'עברית'),
            (value: ChatLang.ar, label: 'ערבית'),
            (value: ChatLang.en, label: 'אנגלית'),
          ],
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(lang: v)),
        ),
        _SwitchRow(
          label: 'תרגום אוטומטי',
          value: settings.autoTranslate,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(autoTranslate: v)),
        ),
        const _PlaceholderRow(label: 'שפת מקלדת'),
      ],
    );
  }
}

// ─── 7. business hours ───────────────────────────────────────────────────────

class _BusinessSection extends ConsumerWidget {
  const _BusinessSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '🏪',
      title: 'שיחות עסקיות',
      underConstruction: true,
      children: [
        _SwitchRow(
          label: 'שעות פעילות עסקית',
          value: settings.businessHoursEnabled,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(businessHoursEnabled: v)),
        ),
        if (settings.businessHoursEnabled) ...[
          _TimeRow(
            label: 'פתיחה',
            time: settings.businessStart,
            onChanged: (t) {
              ref
                  .read(chatSettingsProvider.notifier)
                  .update(
                    (s) => s.copyWith(
                      businessStartHour: t.hour,
                      businessStartMin: t.minute,
                    ),
                  );
            },
          ),
          _TimeRow(
            label: 'סגירה',
            time: settings.businessEnd,
            onChanged: (t) {
              ref
                  .read(chatSettingsProvider.notifier)
                  .update(
                    (s) => s.copyWith(
                      businessEndHour: t.hour,
                      businessEndMin: t.minute,
                    ),
                  );
            },
          ),
          _InlineTextRow(
            label: 'הודעת מחוץ לשעות',
            hint: 'אנחנו סגורים, נחזור אליך בשעות הפעילות...',
            value: settings.autoReplyMessage,
            onChanged:
                (v) => ref
                    .read(chatSettingsProvider.notifier)
                    .update((s) => s.copyWith(autoReplyMessage: v)),
          ),
        ],
        _SwitchRow(
          label: 'קטלוג מוצרים בשיחה',
          value: settings.catalogInChat,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(catalogInChat: v)),
        ),
        _SwitchRow(
          label: 'תשלום מתוך שיחה',
          value: settings.paymentInChat,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(paymentInChat: v)),
        ),
      ],
    );
  }
}

// ─── 8. bot & automation ─────────────────────────────────────────────────────

class _BotSection extends ConsumerWidget {
  const _BotSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '🤖',
      title: 'בוט ואוטומציה',
      children: [
        _SwitchRow(
          label: 'בוט שאלות נפוצות',
          value: settings.botEnabled,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(botEnabled: v)),
        ),
        const _PlaceholderRow(label: 'ניתוב שיחות'),
        _SwitchRow(
          label: 'ברכת פתיחה',
          value: settings.greetingEnabled,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(greetingEnabled: v)),
        ),
        if (settings.greetingEnabled)
          _InlineTextRow(
            label: 'טקסט הברכה',
            hint: 'שלום! איך אפשר לעזור?',
            value: settings.greetingMessage,
            onChanged:
                (v) => ref
                    .read(chatSettingsProvider.notifier)
                    .update((s) => s.copyWith(greetingMessage: v)),
          ),
        const _PlaceholderRow(label: 'תגובה מחוץ לשעות פעילות'),
      ],
    );
  }
}

// ─── 9. archive & cleanup ────────────────────────────────────────────────────

class _ArchiveSection extends ConsumerWidget {
  const _ArchiveSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatSettingsProvider);
    return _SectionTile(
      emoji: '🗂️',
      title: 'ארכיון וניקיון',
      underConstruction: true,
      children: [
        _SwitchRow(
          label: 'ארכוב אוטומטי',
          value: settings.autoArchive,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(autoArchive: v)),
        ),
        _RadioGroupRow<ChatAutoDelete>(
          label: 'מחיקה אוטומטית',
          value: settings.autoDeletePolicy,
          options: const [
            (value: ChatAutoDelete.disabled, label: 'כבוי'),
            (value: ChatAutoDelete.days30, label: '30 יום'),
            (value: ChatAutoDelete.days90, label: '90 יום'),
            (value: ChatAutoDelete.days180, label: '180 יום'),
          ],
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(autoDeletePolicy: v)),
        ),
        _SwitchRow(
          label: 'סינון ספאם',
          value: settings.spamFilter,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(spamFilter: v)),
        ),
        _SwitchRow(
          label: 'גיבוי לפני מחיקה',
          value: settings.backupBeforeDelete,
          onChanged:
              (v) => ref
                  .read(chatSettingsProvider.notifier)
                  .update((s) => s.copyWith(backupBeforeDelete: v)),
        ),
      ],
    );
  }
}

// ─── shared widgets ──────────────────────────────────────────────────────────

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.emoji,
    required this.title,
    required this.children,
    this.underConstruction = false,
  });

  final String emoji;
  final String title;
  final List<Widget> children;

  // When true: this section's persisted toggles have no engine yet — show an
  // honest "בבנייה" subtitle and suppress the active-count badge (Wave 8 / D2).
  final bool underConstruction;

  // A row is a backend-blocked "under construction" placeholder when it is a
  // _PlaceholderRow or an _Inert row flagged underConstruction. Single source of
  // truth for both the active-count badge and the Apple-readiness hide-filter.
  static bool _isUnderConstruction(Widget w) =>
      w is _PlaceholderRow ||
      (w is _Inert && (w as _Inert).underConstruction);

  // Count only functional rows — exclude "בבנייה" placeholders.
  int get _activeCount => children.where((w) => !_isUnderConstruction(w)).length;

  // For Apple review (kHideUnderConstruction) we render only the functional
  // rows; the placeholder rows stay defined in code (reversible) but are hidden.
  List<Widget> get _visibleChildren => kHideUnderConstruction
      ? children.where((w) => !_isUnderConstruction(w)).toList()
      : children;

  @override
  Widget build(BuildContext context) {
    // A whole section that is itself "under construction" — or one whose every
    // row is a hidden placeholder — disappears entirely for Apple review.
    if (kHideUnderConstruction &&
        (underConstruction || _visibleChildren.isEmpty)) {
      return const SizedBox.shrink();
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: Theme.of(context).colorScheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.only(bottom: 8),
          iconColor: bsPick(context, Colors.black54, BsTokens.mutedDark),
          collapsedIconColor: bsPick(context, Colors.black54, BsTokens.mutedDark),
          leading: Text(emoji, style: const TextStyle(fontSize: 22)),
          // Count badge replaces the default expand chevron.
          trailing:
              (underConstruction || _activeCount == 0)
                  ? null
                  : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: BsTokens.brand,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text(
                      '$_activeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          title: Text(
            title,
            style: TextStyle(
              color: bsInk(context),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: underConstruction
              ? Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: CfgText(
                    'chat_settings_screen.t14',
                    'בבנייה — ההגדרות נשמרות אך עדיין אינן משפיעות',
                    style: TextStyle(color: bsMuted(context), fontSize: 12),
                  ),
                )
              : null,
          children: _visibleChildren,
        ),
      ),
    );
  }
}

/// Marker for settings rows that persist a value no engine consumes yet
/// (honesty pass). Excluded from the section active-count badge.
abstract interface class _Inert {
  bool get underConstruction;
}

class _SwitchRow extends StatelessWidget implements _Inert {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.underConstruction = false,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  final bool underConstruction;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(label, style: TextStyle(color: bsInk(context))),
      subtitle: underConstruction
          ? CfgText(
              'chat_settings_screen.t15',
              'בבנייה — עדיין לא משפיע',
              style: TextStyle(color: bsMuted(context), fontSize: 12),
            )
          : null,
      value: value,
      activeColor: BsTokens.brand,
      onChanged: onChanged,
    );
  }
}

class _RadioGroupRow<T> extends StatelessWidget implements _Inert {
  const _RadioGroupRow({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.underConstruction = false,
  });

  final String label;
  final T value;
  final List<({T value, String label})> options;
  final ValueChanged<T> onChanged;
  @override
  final bool underConstruction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: bsPick(context, Colors.black54, BsTokens.mutedDark), fontSize: 13),
              ),
              if (underConstruction)
                Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: CfgText(
                    'chat_settings_screen.t16',
                    'בבנייה — עדיין לא משפיע',
                    style: TextStyle(color: bsMuted(context), fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        ...options.map(
          (o) => RadioListTile<T>(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: Text(
              o.label,
              style: TextStyle(color: bsInk(context)),
            ),
            value: o.value,
            groupValue: value,
            activeColor: BsTokens.brand,
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.time,
    required this.onChanged,
  });

  final String label;
  final TimeOfDay time;
  final ValueChanged<TimeOfDay> onChanged;

  String get _formatted =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(label, style: TextStyle(color: bsInk(context))),
      trailing: Text(
        _formatted,
        style: const TextStyle(
          color: BsTokens.brand,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: time,
          builder:
              (ctx, child) => Theme(
                data: ThemeData.light().copyWith(
                  colorScheme: const ColorScheme.light(
                    primary: BsTokens.brand,
                    surface: Color(0xFFFFFFFF),
                  ),
                ),
                child: child!,
              ),
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}

class _InlineTextRow extends StatefulWidget {
  const _InlineTextRow({
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_InlineTextRow> createState() => _InlineTextRowState();
}

class _InlineTextRowState extends State<_InlineTextRow> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(covariant _InlineTextRow old) {
    super.didUpdateWidget(old);
    if (widget.value != _ctrl.text) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.label,
            style: TextStyle(color: bsPick(context, Colors.black54, BsTokens.mutedDark), fontSize: 13),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _ctrl,
            style: TextStyle(color: bsInk(context)),
            cursorColor: BsTokens.brand,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: const TextStyle(color: Color(0xFF999999)),
              filled: true,
              fillColor: bsFill(context, const Color(0xFFF2F3F5)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            onChanged: widget.onChanged,
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    required this.buttonLabel,
    required this.onTap,
    this.destructive = false,
  });

  final String label;
  final String buttonLabel;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(label, style: TextStyle(color: bsInk(context))),
      trailing: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: destructive ? Colors.redAccent : BsTokens.brand,
        ),
        child: Text(buttonLabel),
      ),
    );
  }
}

class _PlaceholderRow extends StatelessWidget {
  const _PlaceholderRow({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(label, style: TextStyle(color: bsInk(context))),
      trailing: CfgText(
        'chat_settings_screen.t17',
        'בבנייה',
        style: TextStyle(color: bsMuted(context), fontSize: 12),
      ),
      onTap: () => showToast(context, '$label — בבנייה'),
    );
  }
}
