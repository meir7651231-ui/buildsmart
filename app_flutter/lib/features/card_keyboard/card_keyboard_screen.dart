// CardKeyboardScreen — the flag-gated UNIFIED card-keyboard surface (#38, Phase 4).
//
// Wires the PURE unified engine (mergedKeys → CardVerdict) to the word-key
// keyboard. Unlike WordFinderScreen (which asks ONE axis per turn and has
// separate material/jobs/connections sub-views), the unified engine MERGES every
// axis into one key-set, so this screen is far leaner: one switch over the four
// CardVerdict cases → keys → tap. The dive shows the merged keys until it
// converges to a product, then opens the existing reach-product sheet (Phase 5).
//
// SELF-GATING: renders nothing (a zero-height SizedBox.shrink) unless
// kCardKeyboardFlag is enabled, read ONCE at mount (build-plan §1.6 — never
// per-keystroke, so a late prefs load can't swap the engine mid-dive). Lands dark
// until the owner-gated cut-over (Phase 6).

import 'dart:async' show Timer;

import 'package:buildsmart/data/lipskey_catalog.dart';
import 'package:buildsmart/features/card_keyboard/card_engine.dart';
import 'package:buildsmart/features/card_keyboard/card_keyboard_flag.dart';
import 'package:buildsmart/features/card_keyboard/card_picks.dart'
    show CardPick, cardPicksProvider;
import 'package:buildsmart/features/card_keyboard/card_seed.dart'
    show CardSeed, kCategoryMouth, kJobMouth, kMaterialMouth, kWordMouth;
import 'package:buildsmart/features/card_keyboard/card_signals.dart'
    show SignalSource, WordSignal, sourcesFor;
import 'package:buildsmart/features/card_keyboard/opening_surface.dart'
    show OpeningSurface;
import 'package:buildsmart/features/card_keyboard/pool_seed.dart'
    show seedFromText, seedStep;
import 'package:buildsmart/features/card_keyboard/seed_sources.dart'
    show categorySeeds, jobSeeds, materialSeeds, wordSeeds;
import 'package:buildsmart/features/word_finder/ai_interpret.dart'
    show AiInterpret, aiLiteralInterpret, defaultAiInterpret;
import 'package:buildsmart/features/word_finder/distinct_label.dart'
    show distinctSelectionLabels;
import 'package:buildsmart/features/word_finder/dive_pool.dart' show kDivePool;
import 'package:buildsmart/features/word_finder/quick_pad_engine.dart'
    show quickLabel;
import 'package:buildsmart/features/word_finder/word_finder_engine.dart'
    show NewbieStep, kPickProductQuestion;
import 'package:buildsmart/features/word_finder/word_keyboard.dart';
import 'package:buildsmart/features/word_finder/word_keys_model.dart';
import 'package:buildsmart/features/word_finder/word_lexicon.dart';
import 'package:buildsmart/screens/lipskey_product_sheet.dart'
    show showLipskeyProductSheet;
import 'package:buildsmart/services/voice.dart' show VoiceService;
import 'package:buildsmart/state/auth_state.dart' show currentUidProvider;
import 'package:buildsmart/state/feature_flags.dart';
import 'package:buildsmart/state/recently_viewed.dart'
    show recentlyViewedProvider;
import 'package:buildsmart/theme/app_theme.dart';
import 'package:buildsmart/theme/tokens.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The unified engine's lexicon, built ONCE over the union dive-pool (top-level,
/// like `wordFinderLexicon`, so the build runs a single time per isolate). The
/// engine's `resolveWord` / the opening `CardAskWords` read it.
final WordLexicon cardKeyboardLexicon = buildWordLexicon(kDivePool);

/// Header prompt shown when the merged engine is asking for a merged narrowing.
/// OWNER-REVIEW.
const String kCardMergedQuestion = 'מה מתאים?';

/// Typed tap payload (swarm R6): each [WordKey] carries a [_Tap] so the handler
/// dispatches by TYPE. This replaces the earlier `'chip|axisId|displayLabel|value'`
/// magic-string payload, which (a) was not pipe-safe — a `|` in the middle
/// displayLabel field corrupted the decode — and (b) shared the String slot with
/// the product sku, so a sku reading 'word' or starting 'chip|' could mis-route.
/// A typed payload makes mis-routing impossible by construction.
sealed class _Tap {
  const _Tap();
}

/// A click-mouth seed (word/material/job/category) → seed the pool with its CardSeed.
class _SeedTap extends _Tap {
  const _SeedTap(this.seed);
  final CardSeed seed;
}

/// A merged chip → narrow by (axisId, value); the crumb shows displayLabel.
class _ChipTap extends _Tap {
  const _ChipTap({
    required this.axisId,
    required this.value,
    required this.displayLabel,
  });
  final String axisId;
  final String value;
  final String displayLabel;
}

/// A product key → resolve by sku and open the reach-product sheet.
class _ProductTap extends _Tap {
  const _ProductTap(this.sku);
  final String sku;
}

/// The voice seam (P4.57): the screen calls this to start a listening session.
/// [onFinal] receives the transcript, [onError] an honest failure reason; a
/// false return means the platform has no speech support at all. Production uses
/// `VoiceService.instance.listen` ([_realVoiceListen]); a test injects a fake.
typedef VoiceListen = Future<bool> Function({
  required void Function(String text) onFinal,
  void Function(String reason)? onError,
});

Future<bool> _realVoiceListen({
  required void Function(String text) onFinal,
  void Function(String reason)? onError,
}) =>
    VoiceService.instance.listen(onFinal: onFinal, onError: onError);

/// P4.57 honest voice messages (top-level so a test can assert on them).
const String kVoiceUnavailableMsg = 'הקלדה קולית אינה זמינה במכשיר הזה';
const String kVoiceErrorMsg = 'לא הצלחתי לשמוע — נסה שוב';

/// The flag-gated unified card-keyboard screen. Holds the answered-step [stack];
/// everything else (what to show, what a tap means) is the pure engine's job.
class CardKeyboardScreen extends ConsumerStatefulWidget {
  const CardKeyboardScreen({
    super.key,
    this.subtype,
    this.forceLiveForTest = false,
    this.debounceMs = 250,
    this.voiceListen,
    this.aiInterpret,
  });

  /// Optional curated sub-type, passed straight through to [mergedKeys]. Usually
  /// null (the generic dive).
  final String? subtype;

  /// @visibleForTesting — force the self-gate ON regardless of the flag. The flag
  /// is NOT unit-seedable (read as a `late final` at mount, BEFORE the notifier's
  /// async prefs `_load` completes — the wall feature_flags.dart documents for the
  /// word-finder demo), so a behavioral test constructs the screen with this true
  /// to exercise the ON path. Default false → production is purely flag-driven.
  @visibleForTesting
  final bool forceLiveForTest;

  /// @visibleForTesting — the opening text-query debounce in milliseconds (250 in
  /// production); a test injects 0 so a typed query resolves on the next pump.
  @visibleForTesting
  final int debounceMs;

  /// @visibleForTesting — the voice seam; null in production (routes to
  /// `VoiceService.instance.listen`). A test injects a fake transcript source.
  @visibleForTesting
  final VoiceListen? voiceListen;

  /// @visibleForTesting — the AI seam (the submit / "find me" path); null in
  /// production (routes to [defaultAiInterpret], the offline interpreter). A test
  /// or an online gateway injects a different interpreter.
  @visibleForTesting
  final AiInterpret? aiInterpret;

  @override
  ConsumerState<CardKeyboardScreen> createState() => _CardKeyboardScreenState();
}

class _CardKeyboardScreenState extends ConsumerState<CardKeyboardScreen> {
  /// The answered conversation steps — the breadcrumb AND the pool filter. Each
  /// step carries a pure predicate; the live pool keeps only products for which
  /// EVERY step's predicate holds.
  final List<NewbieStep> stack = <NewbieStep>[];

  /// Re-entrancy debounce (swarm R9): blocks a double-tap glitch from pushing a
  /// step twice or stacking two product sheets. Set on a tap, cleared next frame.
  bool _busy = false;

  /// P6.57: the active click-mouth at the opening — which seed source the grid
  /// shows (word/material/job/category). Switching it (a mouth tab) only swaps the
  /// seeds, never pushes a step; a seed then leaves the opening.
  String _activeMouth = kWordMouth;

  /// The EQUAL click-mouth tabs (NOT a tool chooser — same finder, different seed
  /// view). Order is stable.
  static const List<({String id, String label})> _kMouthTabs = [
    (id: kWordMouth, label: 'מילים'),
    (id: kMaterialMouth, label: 'חומר'),
    (id: kJobMouth, label: 'עבודה'),
    (id: kCategoryMouth, label: 'קטגוריה'),
  ];

  /// P6.59: whether the WORD mouth's grid shows the full long tail ('עוד…') vs the
  /// top-kFirstWordCount. Toggling it only re-renders the grid; it never seeds.
  bool _wordsExpanded = false;

  /// The opening text-query debounce timer (P4.56), cancelled on each keystroke
  /// and in [dispose] so a settled query never fires after the screen is gone.
  Timer? _debounce;

  /// The flag, read ONCE at mount (build-plan §1.6's flag-race guard): a late
  /// `featureFlagsProvider` load must never swap the engine mid-dive.
  late final bool _live =
      ref.read(featureFlagsProvider).contains(kCardKeyboardFlag) ||
          ref.read(featureFlagsProvider).contains(kUnifiedFinderFlag);

  /// @visibleForTesting — when false, reaching a [CardResolve] does NOT auto-open
  /// the product sheet (so a behavioral test need not supply the sheet's heavy
  /// Riverpod deps). Production keeps it true (the flow ends by opening the sheet).
  @visibleForTesting
  bool openSheetOnResolve = true;

  /// Monotonic dive version — bumped on EVERY stack mutation (push/pop/restart),
  /// so it changes in lockstep with the dive and (unlike stack.length) stays
  /// unique even across a pop-then-different-push. The memo key.
  int _diveVersion = 0;
  int _memoVersion = -1;
  late CardVerdict _memoVerdict;

  /// Compute the pool + verdict ONCE per dive version (swarm R2 / build-plan §1.6:
  /// the O(pool × chips × distinctCardCount) merge is the module's most expensive
  /// op and must run once per keystroke, not the 2-3× a naive getter caused).
  /// Both [verdict] and [build] read the memo, so a tap recomputes exactly once.
  void _ensureMemo() {
    if (_memoVersion == _diveVersion) return;
    var pool = kDivePool;
    for (final step in stack) {
      pool = pool.where(step.predicate).toList();
    }
    // P9.88: feed the identity-scoped recently-viewed history to the soft layer. The
    // provider namespaces by uid when the flag is on (no cross-employee leak); empty
    // history tilts nothing, so the row is unchanged.
    _memoVerdict = mergedKeys(pool, stack, cardKeyboardLexicon, widget.subtype,
        historySkus: ref.read(recentlyViewedProvider).toSet());
    _memoVersion = _diveVersion;
  }

  /// @visibleForTesting — the engine's verdict for the CURRENT state (the same
  /// value [build] switches on, so a test asserts on it directly). MEMOIZED per
  /// dive version, so repeated reads within one frame are O(1).
  @visibleForTesting
  CardVerdict get verdict {
    _ensureMemo();
    return _memoVerdict;
  }

  @override
  void didUpdateWidget(CardKeyboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The memo is keyed on _diveVersion (bumped by stack mutations); widget.subtype
    // ALSO feeds mergedKeys, so a parent that rebuilds the screen with a DIFFERENT
    // subtype must invalidate the memo too — else the next verdict read is stale
    // (swarm R6). Bump the version on a subtype change.
    if (widget.subtype != oldWidget.subtype) _diveVersion++;
  }

  /// @visibleForTesting — the answered breadcrumb words, in order.
  @visibleForTesting
  List<String> get crumbs => [for (final s in stack) s.crumbWord];

  /// @visibleForTesting — the answered AXIS labels, in order (swarm R7: lets a
  /// test assert the opening word does NOT answer the word axis, so the word axis
  /// stays available for deeper in-merge refinement).
  @visibleForTesting
  List<String> get answeredAxes => [for (final s in stack) s.axisLabel];

  /// Reconstruct a merged chip's narrowing predicate from its `(axisId, value)`
  /// DATA (build-plan §2 #19 — the step is rebuilt from data, not a captured
  /// closure over a SignalChip, so it is replay-stable). Looks up the
  /// [SignalSource] by [axisId] and applies its [SignalSource.matches] for a chip
  /// of [value]. Falls back to the word source defensively (an unknown axisId
  /// can't happen for an engine-emitted chip).
  bool Function(LipskeyCatalogProduct) _predicateFor(
    String axisId,
    String value,
  ) {
    final SignalSource src = sourcesFor(widget.subtype).firstWhere(
      (s) => s.axisId == axisId,
      orElse: () => const WordSignal(),
    );
    final chip =
        SignalChip(axisId: axisId, value: value, displayLabel: value);
    return (p) => src.matches(p, chip);
  }

  /// Single re-entrancy claim shared by EVERY action surface — word/chip/product
  /// taps today, and the future text/voice/AI seeds, all route through [_pushStep]
  /// or the product-sheet open. Returns false if a tap this frame already claimed,
  /// so a double-tap or a same-frame multi-surface race can't push twice / stack
  /// two sheets (round-2 blocker-1: the guard used to wrap ONLY _onWordTap). Resets
  /// next frame — by then the new keys / the sheet's modal barrier absorb taps.
  bool _claim() {
    if (_busy) return false;
    _busy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _busy = false);
    return true;
  }

  /// Push an answered step, recompute, and — if the engine now RESOLVEs — open
  /// the reach-product sheet (the flow's terminus, Phase 5).
  void _pushStep(NewbieStep step) {
    if (!_claim()) return;
    setState(() {
      stack.add(step);
      _diveVersion++;
    });
    final v = verdict;
    if (v is CardResolve) {
      // Dual-write (P2.47): record the reached product in recently-viewed,
      // independent of whether the sheet opens. Idempotent. The screen is
      // flag-gated, so flag-OFF never reaches here (catalog stays sole writer).
      ref.read(recentlyViewedProvider.notifier).touch(v.product.sku);
      // P10.96: record the converged product as a line pick (the terminus IS the choice).
      ref.read(cardPicksProvider.notifier).addPick(
            CardPick(sku: v.product.sku, label: v.product.nameHe),
          );
      if (openSheetOnResolve) {
        showLipskeyProductSheet(context, v.product, v.siblings);
      }
    }
  }

  /// P4.56 + P7.68: a typed/spoken opening query → (debounced) seedFromText → the
  /// unified seedStep (kOpeningSeedAxis), the SAME funnel every mouth uses. Empty
  /// text — or an all-unknown query (seedFromText returns null) — keeps the surface
  /// (no false dead-end); a fast burst cancels the prior timer so only the last
  /// query seeds.
  void _onOpeningQuery(String text) {
    _debounce?.cancel();
    final q = text.trim();
    if (q.isEmpty) return;
    _debounce = Timer(Duration(milliseconds: widget.debounceMs), () {
      if (!mounted) return;
      final seed = seedFromText(q, cardKeyboardLexicon);
      if (seed != null) _pushStep(seedStep(seed));
    });
  }

  /// P4.57: the mic → a voice session → the transcript routed through the SAME
  /// funnel as typing ([_onOpeningQuery] → resolveQuery, so spoken 'נחושת' lands
  /// on copper too). An unsupported platform (listen returns false) or an engine
  /// error surfaces an honest message instead of a dead mic.
  Future<void> _onMic() async {
    // Capture the messenger BEFORE the await so no context crosses the async gap.
    final messenger = ScaffoldMessenger.maybeOf(context);
    final listen = widget.voiceListen ?? _realVoiceListen;
    final supported = await listen(
      onFinal: (text) {
        if (mounted) _onOpeningQuery(text);
      },
      onError: (_) {
        if (mounted) {
          messenger?.showSnackBar(
            const SnackBar(content: Text(kVoiceErrorMsg)),
          );
        }
      },
    );
    if (!supported && mounted) {
      messenger?.showSnackBar(
        const SnackBar(content: Text(kVoiceUnavailableMsg)),
      );
    }
  }

  /// P5.60: submitted free text ("find me") → the AI interpreter → the SAME funnel
  /// as typing. Offline this is literal keyword extraction (defaultAiInterpret); an
  /// injected gateway upgrades it to semantic. Either way the result seeds the dive
  /// through [_onOpeningQuery] → resolveQuery.
  Future<void> _onAiQuery(String text) async {
    final interpret = widget.aiInterpret ?? defaultAiInterpret;
    String q;
    try {
      q = await interpret(text);
    } on Object catch (_) {
      // A gateway failure (ClaudeException, no network…) must NEVER dead-end or
      // fabricate: the gateway re-throws rather than inventing, and the mouth
      // absorbs it here by degrading to the offline literal floor (P5.47).
      q = aiLiteralInterpret(text);
    }
    if (mounted) _onOpeningQuery(q);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Pop the last answered step (the back affordance). A no-op on an empty stack.
  void _popStep() {
    if (stack.isEmpty) return;
    setState(() {
      stack.removeLast();
      _diveVersion++;
    });
  }

  /// Clear the whole dive back to the opening — the empty-state's restart (swarm
  /// R1: an over-narrowed pool must not dead-end with a bare header).
  void _restart() => setState(() {
        stack.clear();
        _diveVersion++;
      });

  /// @visibleForTesting — drive [_popStep] directly (the back control is hidden
  /// at an empty stack, so a "pop at empty is a safe no-op" test needs this).
  @visibleForTesting
  void popStepForTest() => _popStep();

  /// Per-axis glyph for a merged chip (swarm R8 / §5 #22) — the axis is then
  /// distinguishable WITHOUT colour (WCAG 1.4.1), the icon idiom #41 set for the
  /// prediction chip.
  static IconData _glyphForAxis(String axisId) => switch (axisId) {
        'size' => Icons.straighten,
        'angle' => Icons.architecture,
        'color' => Icons.palette_outlined,
        'word' => Icons.label_outline,
        'material' => Icons.category_outlined,
        'facet' => Icons.tune, // curated 'אפשרות' axis (swarm R7)
        _ => Icons.tag,
      };

  /// Map a [CardVerdict] to the word-key list the keyboard renders.
  ///  • [CardAskWords]    → one 'word' key per opening word.
  ///  • [MergedKeys]      → one key per merged chip; payload carries the chip's
  ///    axisId+value (the narrowing data) so the tap rebuilds the step from data.
  ///  • [CardShowProducts]→ one product key per distinct card (payload = its sku).
  ///  • [CardResolve]     → no keys (the sheet is opened on resolve).
  /// The CardSeeds the opening grid shows for [mouth] (P6.58) — each click mouth's
  /// source over the union pool; word uses the lexicon's top-kFirstWordCount.
  List<CardSeed> _seedsForMouth(String mouth) => switch (mouth) {
        kMaterialMouth => materialSeeds(kDivePool),
        kJobMouth => jobSeeds(),
        kCategoryMouth => categorySeeds(kDivePool),
        _ => wordSeeds(cardKeyboardLexicon, expanded: _wordsExpanded),
      };

  List<WordKey> _keysFor(CardVerdict v) => switch (v) {
        CardAskWords() => [
            for (final seed in _seedsForMouth(_activeMouth))
              WordKey(seed.displayLabel, payload: _SeedTap(seed)),
          ],
        MergedKeys(:final chips) => [
            for (final c in chips)
              // The crumb shows displayLabel (swarm R2), the predicate keys on
              // value — both carried as typed fields (swarm R6: no '|'-packing).
              // a11y (swarm R8 / §5): the chip announces '${axisName}: ${label}'
              // (WCAG 2.5.3) + a per-axis glyph so the axis survives grayscale
              // (WCAG 1.4.1).
              WordKey(
                c.displayLabel,
                payload: _ChipTap(
                  axisId: c.axisId,
                  value: c.value,
                  displayLabel: c.displayLabel,
                ),
                semanticLabel: c.axisName == null
                    ? c.displayLabel
                    : '${c.axisName}: ${c.displayLabel}',
                axisGlyph: _glyphForAxis(c.axisId),
                // P9.87: forward the engine's #41 destination accent to the key seam —
                // additive, no new buttons. False on a wide pool (no near-convergence
                // anchor), so the live row stays byte-identical.
                isDestination: c.isDestination,
              ),
          ],
        CardShowProducts(:final products) => _productKeys(products),
        CardResolve() => const <WordKey>[],
      };

  /// Product keys for a ShowProducts list, labelled by [distinctSelectionLabels]
  /// (swarm R9) — the smallest plain-language distinction between same-named cards
  /// (mirrors WordFinderScreen, tasks #11/#12), with its sku fallback so a blank
  /// nameHe is never a blank key. quickLabel is the last-ditch fallback if a sku
  /// is somehow absent from the map.
  List<WordKey> _productKeys(List<LipskeyCatalogProduct> products) {
    final labels = distinctSelectionLabels(products);
    return [
      for (final p in products)
        WordKey(labels[p.sku] ?? quickLabel(p), payload: _ProductTap(p.sku)),
    ];
  }

  /// Header prompt for the current verdict (empty for resolve).
  String _headerFor(CardVerdict v) => switch (v) {
        CardAskWords() => 'מה אתה מחפש?',
        MergedKeys() => kCardMergedQuestion,
        CardShowProducts() => kPickProductQuestion,
        CardResolve() => '',
      };

  /// P6.57: switch the active click-mouth — swap the opening grid's seed source,
  /// never push a step (a mouth change is not a dive answer). No-op if unchanged.
  void _onMouthTap(String mouth) {
    if (mouth == _activeMouth) return;
    setState(() => _activeMouth = mouth);
  }

  /// P6.59: expand/collapse the word mouth's grid ('עוד…'/'פחות'). Never seeds.
  void _onToggleWords() => setState(() => _wordsExpanded = !_wordsExpanded);

  /// Handle a tapped word key, dispatched by its typed [WordKey.payload]:
  ///  • [_SeedTap]    — seed the pool with a click-mouth CardSeed's predicate;
  ///  • [_ChipTap]    — narrow by the tapped merged chip (predicate rebuilt from
  ///    its axisId+value DATA; the crumb shows displayLabel);
  ///  • [_ProductTap] — resolve by sku and open the reach-product sheet.
  void _onWordTap(WordKey key) {
    // The re-entrancy claim now lives on _pushStep + the product-sheet open (the
    // action choke points), so word/chip/product taps AND the future text/voice/AI
    // seeds share ONE guard (round-2 blocker-1). The pre-push resolve below is
    // cheap + idempotent, so it needs no guard of its own.
    final payload = key.payload;

    if (payload is _SeedTap) {
      // Every click-mouth seed (word/material/job/category) routes through ONE
      // funnel: seedStep stamps kOpeningSeedAxis (a non-signal sentinel), so the
      // merge can still offer DEEPER distinguishing words/size/material — the opening
      // must not burn the word axis (§1.3; swarm R5/R7). A later merge chip answers
      // the real axis + closes it. (P7.68: was a per-mouth NewbieStep.)
      _pushStep(seedStep(payload.seed));
      return;
    }

    if (payload is _ChipTap) {
      final src = sourcesFor(widget.subtype).firstWhere(
        (s) => s.axisId == payload.axisId,
        orElse: () => const WordSignal(),
      );
      _pushStep(NewbieStep(
        axisLabel: src.axisName,
        // The crumb + step label are the VISIBLE displayLabel (swarm R2), never
        // the predicate `value` (which diverges once size folding lands).
        chipLabel: payload.displayLabel,
        crumbWord: payload.displayLabel,
        predicate: _predicateFor(payload.axisId, payload.value),
      ));
      return;
    }

    if (payload is! _ProductTap) return; // null / unknown payload — ignore.

    // A product key → resolve within the current ShowProducts list and open the
    // existing sheet (same sku-keyed add-path, no new route).
    final v = verdict;
    if (v is! CardShowProducts) return; // defensive — state moved under us
    LipskeyCatalogProduct? picked;
    for (final p in v.products) {
      if (p.sku == payload.sku) {
        picked = p;
        break;
      }
    }
    if (picked != null) {
      // Dual-write (P2.47): the resolved sku enters recently-viewed regardless
      // of the sheet/debounce. Idempotent; flag-gated by the screen mount.
      ref.read(recentlyViewedProvider.notifier).touch(picked.sku);
      // P10.96: record the picked product as a line pick.
      ref.read(cardPicksProvider.notifier).addPick(
            CardPick(sku: picked.sku, label: picked.nameHe),
          );
      if (openSheetOnResolve && _claim()) {
        showLipskeyProductSheet(context, picked, v.products);
      }
    }
  }

  /// Neutral empty-state for an over-narrowed (empty) pool — a message + a
  /// restart, mirroring WordFinderScreen._buildEmptyState (swarm R1: the
  /// CardShowProducts([]) floor must not render a bare header with no forward
  /// path). Rarely reached via taps (chips are pool-derived), but defensive.
  Widget _buildEmptyState() => Padding(
        padding: const EdgeInsets.all(BsTokens.space3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'לא נמצא מוצר מתאים — נסה שוב',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: bsInk(context),
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: BsTokens.space2),
            TextButton(onPressed: _restart, child: const Text('התחל מחדש')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    // SELF-GATE: dark unless the flag is on (read once at mount). A behavioral
    // test forces the ON path via [widget.forceLiveForTest] (the flag isn't
    // unit-seedable).
    if (!_live && !widget.forceLiveForTest) return const SizedBox.shrink();

    // Identity isolation (round-2 blocker-2): the dive `stack` is widget-State, not
    // a uid-keyed provider, so a mid-dive employer/identity switch would leave A's
    // pool rendering under B. Wipe the dive whenever the active uid changes — the
    // live auth A->B path that auth_state's signOut-only cache-clear misses.
    // Registered only on the ON path, so flag-OFF stays byte-identical.
    ref.listen<String?>(currentUidProvider, (prev, next) {
      if (prev != next && stack.isNotEmpty) _restart();
    });

    final v = verdict;
    final keys = _keysFor(v);
    final header = _headerFor(v);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              BsTokens.space2, 0, BsTokens.space2, 0),
          child: Row(
            children: [
              if (stack.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  tooltip: 'חזרה',
                  onPressed: _popStep,
                )
              else
                const SizedBox(width: 48),
              Expanded(
                child: Semantics(
                  header: true,
                  // Announce the new question/key-group on every verdict change
                  // (swarm R8 / §5 #23 'live-region בשינוי-קבוצה') so an AT user
                  // is told the merged keys swapped, not left on a stale node.
                  liveRegion: true,
                  child: Text(
                    header,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: bsInk(context),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        if (v is CardShowProducts && v.products.isEmpty)
          _buildEmptyState()
        else if (v is CardAskWords)
          // P3.53: the opening IS the single surface — text + word grid + mic in
          // ONE flow, no mode buttons. onQuery/onMic are wired in P4 (#56/#57).
          OpeningSurface(
            wordKeys: keys,
            onWordTap: _onWordTap,
            onQuery: _onOpeningQuery,
            onSubmit: _onAiQuery,
            showMic: !kIsWeb,
            onMic: _onMic,
            mouthTabs: _kMouthTabs,
            activeMouth: _activeMouth,
            onMouthTap: _onMouthTap,
            onToggleMore: _activeMouth == kWordMouth ? _onToggleWords : null,
            moreExpanded: _wordsExpanded,
          )
        else if (keys.isNotEmpty)
          WordKeyboard(
            words: keys,
            onWordTap: _onWordTap,
            // The unified flow navigates by back/restart only — no skip/type
            // affordance — so hide WordKeyboard's default הכל/הקלדה utility row,
            // which would otherwise render two dead no-op keys (swarm R10).
            showUtilityRow: false,
          ),
      ],
    );
  }
}
