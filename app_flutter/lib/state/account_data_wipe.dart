// ─────────────────────────────────────────────────────────────────────────────
// account_data_wipe — the sign-out wipe for EVERYTHING one account leaves on a
// shared device.
//
// THE BUG (nightly 2026-12-13, decision 4): after a sign-out, whoever signed in
// next on the same device saw the previous user's projects (and the cart saved
// inside each one), their saved cart lists, their recent searches and more.
// The S1.7 wipe in auth_state only reset the profile + the picked persona; the
// ~80 other `bs.*.v1` SharedPreferences keys are global to the device, and the
// Riverpod stores that had already loaded them kept the data in memory too.
//
// THE FIX, in two halves (both needed — either alone still leaks):
//   1. STORAGE: remove every account-data key from SharedPreferences
//      ([wipeAccountDataPrefs]) — including the per-identity variants some
//      stores already write (`base::uid`, `base.username`).
//   2. MEMORY: invalidate every provider that holds that data
//      ([invalidateAccountDataProviders]) so it is rebuilt from the now-empty
//      storage (a fresh device's seed/empty state) instead of keeping the
//      previous person's list on screen.
//
// WHAT SURVIVES: device preferences (theme, catalog/screen layout, feature
// flags, org/studio config, the access lock, first-run flags). Those describe
// the DEVICE, not the person, and the auth_state contract already keeps them
// ("Device preferences … are NOT account data and survive").
//
// THE RATCHET: every `bs.*` key in lib/ must be classified in exactly one of
// [kAccountDataPrefsKeys] / [kDevicePrefsKeys] — `account_data_wipe_test`
// scans the sources and fails on a new unclassified key, so a future store
// can't silently reopen this leak.
//
// When it runs (wired in auth_state): explicit sign-out of a real user,
// account deletion, an auth-stream switch AWAY from a real (non-anonymous)
// user, and — the case a live transition can't see — a real user landing on a
// device whose data belongs to a DIFFERENT real user ([kDataOwnerKey]: e.g. the
// previous session ended while the app was closed). An anonymous guest who
// signs in keeps what they built as a guest.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:buildsmart/screens/chats_screen.dart'
    show
        chatArchivedIdsProvider,
        chatHistoryClearedProvider,
        chatLastReadProvider,
        chatMutedIdsProvider,
        updatesChatOpenProvider,
        updatesChatSearchProvider;
import 'package:buildsmart/screens/courier_reports_tab.dart'
    show courierClockProvider, podPhotosProvider;
import 'package:buildsmart/screens/notifications_screen.dart'
    show
        notifDismissedIdsProvider,
        notifExpandedGroupsProvider,
        notifFollowedIdsProvider,
        notifReadIdsProvider,
        notifSearchQueryProvider;
import 'package:buildsmart/screens/store_dashboard_screen.dart'
    show supplierSettingsProvider;
import 'package:buildsmart/screens/store_screen.dart'
    show
        cartDeliveryProvider,
        cartPaymentProvider,
        cartProjectProvider,
        cartQtysProvider,
        storeFavoritesProvider,
        storeOrderOpenProvider,
        storeProjectsProvider,
        storeSearchQueryProvider;
import 'package:buildsmart/screens/worker_reports_tab.dart'
    show taskClockProvider, taskRejectNotesProvider, taskRejectionLogProvider;
import 'package:buildsmart/state/board_auth.dart' show boardAuthProvider;
import 'package:buildsmart/state/brand_history.dart' show brandHistoryProvider;
import 'package:buildsmart/state/card_acc_state.dart' show cardAccStateProvider;
import 'package:buildsmart/state/card_filter_state.dart'
    show cardFilterStateProvider;
import 'package:buildsmart/state/card_projects.dart' show cardProjectsProvider;
import 'package:buildsmart/state/card_selection.dart' show cardSelectionProvider;
import 'package:buildsmart/state/card_versions.dart' show cardVersionsProvider;
import 'package:buildsmart/state/cart_lists_state.dart' show cartListsProvider;
import 'package:buildsmart/state/comparison_set.dart' show comparisonSetProvider;
import 'package:buildsmart/state/courier_hr.dart'
    show courierAttendanceProvider, courierCertsProvider, courierFormsProvider;
import 'package:buildsmart/state/courier_profile_store.dart'
    show courierProfileProvider;
import 'package:buildsmart/state/customers_store.dart'
    show savedCustomersProvider;
import 'package:buildsmart/state/draft_quote.dart' show draftQuoteProvider;
import 'package:buildsmart/state/finance_hub_state.dart'
    show approvalQueueProvider, auditTrailProvider, penaltyLedgerProvider;
import 'package:buildsmart/state/material_requests_engine.dart'
    show materialRequestsProvider;
import 'package:buildsmart/state/offline_cache.dart' show offlineCacheProvider;
import 'package:buildsmart/state/orders_engine.dart' show ordersEngineProvider;
import 'package:buildsmart/state/persona_fulfillment.dart'
    show fulfillmentProvider;
import 'package:buildsmart/state/product_favorites.dart'
    show productFavoritesProvider;
import 'package:buildsmart/state/projects_engine.dart' show projectsProvider;
import 'package:buildsmart/state/recent_searches.dart'
    show recentSearchesProvider;
import 'package:buildsmart/state/recently_viewed.dart'
    show recentlyViewedProvider;
import 'package:buildsmart/state/required_docs_policy.dart'
    show requiredDocsPolicyProvider;
import 'package:buildsmart/state/rewards_state.dart' show rewardsProvider;
import 'package:buildsmart/state/saved_configs.dart' show savedConfigsProvider;
import 'package:buildsmart/state/saved_projects.dart' show savedProjectsProvider;
import 'package:buildsmart/state/share_log.dart' show shareLogProvider;
import 'package:buildsmart/state/site_hub_state.dart'
    show
        siteAttendanceProvider,
        siteDiaryProvider,
        siteInspectionsProvider,
        siteSnagsProvider;
import 'package:buildsmart/state/smart_cart.dart' show smartCartProvider;
import 'package:buildsmart/state/smart_input_usage.dart'
    show smartInputUsageProvider;
import 'package:buildsmart/state/smart_project_engine.dart'
    show smartProjectProvider;
import 'package:buildsmart/state/stage_progress.dart' show stageProgressProvider;
import 'package:buildsmart/state/store_profile_store.dart'
    show storeCertsProvider, storeProfileProvider;
import 'package:buildsmart/state/store_settings.dart'
    show storeSettingsProvider;
import 'package:buildsmart/state/store_stock.dart'
    show storeOosProvider, storeProductsProvider;
import 'package:buildsmart/state/sys_chat.dart' show chatEngineProvider;
import 'package:buildsmart/state/tasks_engine.dart' show tasksProvider;
import 'package:buildsmart/state/vacation_requests.dart'
    show vacationRequestsProvider;
import 'package:buildsmart/state/worker_attendance.dart'
    show workerAttendanceProvider;
import 'package:buildsmart/state/worker_certs.dart' show workerCertsProvider;
import 'package:buildsmart/state/worker_forms.dart' show workerFormsProvider;
import 'package:buildsmart/state/worker_notifs.dart' show workerNotifsProvider;
import 'package:buildsmart/state/worker_profile_store.dart'
    show workerProfileProvider;
import 'package:buildsmart/state/worker_tasks_engine.dart'
    show workerTasksProvider;
import 'package:buildsmart/state/worker_trainings.dart'
    show workerTrainingsProvider;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences keys that hold ONE PERSON's data — removed on sign-out.
///
/// A key here also covers its per-identity variants: `base::uid`
/// (scoped_prefs_key.dart) and `base.<suffix>` (per-username buckets such as
/// rewards, and sub-keys such as smart-input-usage's `.recent`).
const Set<String> kAccountDataPrefsKeys = {
  // ── identity ─────────────────────────────────────────────────────────────
  'bs.profile.v1', // also reset by the S1.7 identity hook
  'bs.board-auth.v1', // who is logged into which role board
  // ── projects (the reported leak) ─────────────────────────────────────────
  'bs.projects.v1', // incl. the cart saved inside each project
  'bs.card-projects.v1',
  'bs.saved_projects.v1',
  'bs.store-projects.v1',
  'bs.smart-project.v1',
  'bs.stage-progress.v1',
  // ── cart, quotes, orders ─────────────────────────────────────────────────
  'bs.smart-cart.v1',
  'bs.cart-lists.v1', // «רשימות שמורות»
  'bs.draft-quotes.v1',
  'bs.orders.v1',
  'bs.offline-orders.v1', // must never replay under the NEXT user's identity
  'bs.store-settings.v1', // default address, business name/id, credit limit
  // ── search + browsing history ────────────────────────────────────────────
  'bs.recent-searches.v1',
  'bs.recently-viewed.v1',
  'bs.brand-history.v1',
  'bs.comparison-set.v1',
  'bs.product-favorites.v1',
  'bs.store-favorites.v1',
  'bs.saved-configs.v1',
  'bs.card-versions.v1',
  'bs.card-brand-selection.v1',
  'bs.card-acc-state.v1',
  'bs.card-filter-state.v1',
  'bs.smart-input-usage.v1', // + .recent / .frequencies
  'bs.offline-cache.v1',
  // ── customers, team, documents ───────────────────────────────────────────
  'bs.saved-customers.v1',
  'bs.material-requests.v1',
  'bs.vacation-requests.v1',
  'bs.required-docs.v1',
  // ── chat + notifications ─────────────────────────────────────────────────
  'bs.sys-chat.v1',
  'bs.chat-archived.v1',
  'bs.chat-history-cleared.v1',
  'bs.chat-lastread.v1',
  'bs.chat-muted.v1',
  'bs.notif-dismissed.v1',
  'bs.notif-followed.v1',
  'bs.notif-read.v1',
  'bs.worker-notifs.v1',
  // ── rewards + sharing ────────────────────────────────────────────────────
  'bs.rewards.v1', // + .<username>
  'bs.share-log.v1',
  // ── worker / courier / store personas ────────────────────────────────────
  'bs.tasks-runtime.v1',
  'bs.tasks-screen.v1',
  'bs.task-clock.v1',
  'bs.task-reject-note.v1',
  'bs.task-rejections.v1',
  'bs.worker-tasks.v1',
  'bs.worker-attendance.v1',
  'bs.worker-certs.v1',
  'bs.worker-forms.v1',
  'bs.worker-profile.v1',
  'bs.worker-trainings.v1',
  'bs.courier-attendance.v1',
  'bs.courier-certs.v1',
  'bs.courier-clock.v1',
  'bs.courier-forms.v1',
  'bs.courier-handoff-seen.v1',
  'bs.courier-profile.v1',
  'bs.fulfillment.v1',
  'bs.pod-photos.v1',
  'bs.store-profile.v1',
  'bs.store-certs.v1',
  'bs.store-products.v1',
  'bs.store-oos.v1',
  'bs.supplier-settings.v1',
  kDataOwnerKey,
};

/// The uid of the real user whose data is on this device right now. Written
/// when a real user lands; wiped with the rest. A real user landing on a
/// device owned by a DIFFERENT uid triggers the wipe first ([claimDeviceData]).
const String kDataOwnerKey = 'bs.data-owner.v1';

/// SharedPreferences keys that describe the DEVICE, not the person — kept on
/// sign-out. Listed explicitly so the ratchet test can tell "kept on purpose"
/// from "nobody decided".
const Set<String> kDevicePrefsKeys = {
  'bs.settings.v1', // theme / units / privacy toggles
  'bs.catalog-settings.v1',
  'bs.hidden-catalog-sections.v1',
  'bs.screen-sections.v1',
  'bs.card-detail-mode.v1',
  'bs.profession-mode.v1',
  'bs.project-mode.v1',
  'bs.chat-settings.v1',
  'bs.notif-settings.v1',
  'bs.feature-flags.v1',
  'bs.ab-experiments.v1',
  'bs.org-config.v1',
  'bs.studio-config.v1',
  'bs.company-catalog.v1',
  'bs.trades.v1',
  'bs.access-unlocked.v1',
  'bs.access-cached-hash.v1',
  'bs.welcome-seen.v1', // re-armed by the idle-expiry flow itself
  'bs.guest-browsing.v1', // idem
  'bs.onboarding-progress.v1', // which hints this device already showed
  'bs.shipto-prompted.v1',
  'bs.intel.actor-key.v1', // per-install pseudonymous id (has its own erase)
};

/// True when [key] is one person's data: an exact [kAccountDataPrefsKeys]
/// entry or one of its per-identity / sub-key variants.
bool isAccountDataPrefsKey(String key) {
  for (final base in kAccountDataPrefsKeys) {
    if (key == base || key.startsWith('$base::') || key.startsWith('$base.')) {
      return true;
    }
  }
  return false;
}

/// Half 1 — remove every account-data key from [prefs]. Returns the removed
/// keys (for tests + the debug log). Device preferences are untouched.
Future<List<String>> wipeAccountDataPrefs(SharedPreferences prefs) async {
  final doomed = prefs.getKeys().where(isAccountDataPrefsKey).toList()..sort();
  for (final key in doomed) {
    await prefs.remove(key);
  }
  return doomed;
}

/// Half 2 — drop every in-memory store that holds account data, so the next
/// read rebuilds it from the (already wiped) storage. Invalidating a provider
/// nobody has read yet is a no-op, so this is cheap on a cold device.
void invalidateAccountDataProviders(Ref ref) {
  // projects + cart
  ref
    ..invalidate(projectsProvider)
    ..invalidate(cardProjectsProvider)
    ..invalidate(savedProjectsProvider)
    ..invalidate(storeProjectsProvider)
    ..invalidate(smartProjectProvider)
    ..invalidate(stageProgressProvider)
    ..invalidate(smartCartProvider)
    ..invalidate(cartQtysProvider)
    ..invalidate(cartDeliveryProvider)
    ..invalidate(cartPaymentProvider)
    ..invalidate(storeOrderOpenProvider)
    ..invalidate(storeSettingsProvider)
    ..invalidate(cartProjectProvider)
    // cartNotesProvider + shipToProvider are NOT invalidated here: they watch
    // currentUidProvider (→ authStateProvider), so they already reset on any
    // account change, and invalidating them from authStateProvider's own ref
    // throws CircularDependencyError and aborts this whole reset.
    ..invalidate(cartListsProvider)
    ..invalidate(draftQuoteProvider)
    ..invalidate(ordersEngineProvider)
    // search + browsing
    ..invalidate(recentSearchesProvider)
    ..invalidate(storeSearchQueryProvider)
    ..invalidate(recentlyViewedProvider)
    ..invalidate(brandHistoryProvider)
    ..invalidate(comparisonSetProvider)
    ..invalidate(productFavoritesProvider)
    ..invalidate(storeFavoritesProvider)
    ..invalidate(savedConfigsProvider)
    ..invalidate(cardVersionsProvider)
    ..invalidate(cardSelectionProvider)
    ..invalidate(cardAccStateProvider)
    ..invalidate(cardFilterStateProvider)
    ..invalidate(smartInputUsageProvider)
    ..invalidate(offlineCacheProvider)
    // identity boards, customers, team
    ..invalidate(boardAuthProvider)
    ..invalidate(savedCustomersProvider)
    ..invalidate(materialRequestsProvider)
    ..invalidate(vacationRequestsProvider)
    ..invalidate(requiredDocsPolicyProvider)
    // site + finance hubs (typed entries, in memory only)
    ..invalidate(siteDiaryProvider)
    ..invalidate(siteSnagsProvider)
    ..invalidate(siteInspectionsProvider)
    ..invalidate(siteAttendanceProvider)
    ..invalidate(approvalQueueProvider)
    ..invalidate(auditTrailProvider)
    ..invalidate(penaltyLedgerProvider)
    // chat + notifications
    ..invalidate(chatEngineProvider)
    ..invalidate(chatArchivedIdsProvider)
    ..invalidate(chatHistoryClearedProvider)
    ..invalidate(chatLastReadProvider)
    ..invalidate(chatMutedIdsProvider)
    ..invalidate(updatesChatSearchProvider)
    ..invalidate(updatesChatOpenProvider)
    ..invalidate(notifDismissedIdsProvider)
    ..invalidate(notifFollowedIdsProvider)
    ..invalidate(notifReadIdsProvider)
    ..invalidate(notifSearchQueryProvider)
    ..invalidate(notifExpandedGroupsProvider)
    ..invalidate(workerNotifsProvider)
    // rewards + sharing
    ..invalidate(rewardsProvider)
    ..invalidate(shareLogProvider)
    // worker / courier / store personas
    ..invalidate(tasksProvider)
    ..invalidate(taskClockProvider)
    ..invalidate(taskRejectNotesProvider)
    ..invalidate(taskRejectionLogProvider)
    ..invalidate(workerTasksProvider)
    ..invalidate(workerAttendanceProvider)
    ..invalidate(workerCertsProvider)
    ..invalidate(workerFormsProvider)
    ..invalidate(workerProfileProvider)
    ..invalidate(workerTrainingsProvider)
    ..invalidate(courierAttendanceProvider)
    ..invalidate(courierCertsProvider)
    ..invalidate(courierClockProvider)
    ..invalidate(courierFormsProvider)
    ..invalidate(courierProfileProvider)
    ..invalidate(fulfillmentProvider)
    ..invalidate(podPhotosProvider)
    ..invalidate(storeProfileProvider)
    ..invalidate(storeCertsProvider)
    ..invalidate(storeProductsProvider)
    ..invalidate(storeOosProvider)
    ..invalidate(supplierSettingsProvider);
}

/// Both halves, in the only safe order: storage FIRST, then memory — a store
/// rebuilt before its key is gone would just reload the previous person's data.
/// Never throws (a sign-out must always complete); failures are logged.
Future<void> wipeAccountData(Ref ref) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final removed = await wipeAccountDataPrefs(prefs);
    debugPrint('account wipe: removed ${removed.length} keys');
  } on Object catch (e) {
    debugPrint('account wipe: storage step failed (continuing): $e');
  }
  try {
    invalidateAccountDataProviders(ref);
  } on Object catch (e) {
    debugPrint('account wipe: provider reset failed: $e');
  }
}

/// A real user [uid] has landed. If the device's data belongs to a DIFFERENT
/// real user (the previous session ended where no transition was seen — app
/// closed, token revoked, account deleted elsewhere), wipe it first; then
/// record [uid] as the owner. No owner on record (fresh device / after a wipe /
/// first run of this build) ⇒ nothing to wipe. Never throws.
Future<void> claimDeviceData(Ref ref, String uid) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final owner = prefs.getString(kDataOwnerKey);
    if (owner != null && owner.isNotEmpty && owner != uid) {
      await wipeAccountData(ref);
    }
    await prefs.setString(kDataOwnerKey, uid);
  } on Object catch (e) {
    debugPrint('account wipe: owner check failed: $e');
  }
}
