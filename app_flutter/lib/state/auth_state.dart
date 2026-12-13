// ─────────────────────────────────────────────────────────────────────────────
// auth_state — S1 Authentication (server-connect): identity-truth instead of
// role-picker-as-identity.
//
// WHAT LIVES HERE (SPEC-server-connect §S1, MICRO rows S1.4–S1.7/S1.9):
//   • [authStateProvider] — the current Firebase user (uid/phone/email/name)
//     with the repo's `_loaded`-guard discipline;
//   • [roleProvider] — the EFFECTIVE role: server custom-claims when they are
//     decisive (signed-in, exactly one role), today's client persona pick
//     otherwise (zero regression for signed-out / Firebase-free runs);
//   • [roleSwitchLockedProvider] — S1.6: persona = identity. ONE claim role →
//     the role picker is locked (the server decides who you are);
//   • the sign-in / sign-out / delete-account flow methods the login sheet and
//     profile screen call, plus the S1.9 `setRole` callable call-site.
//
// THE SEAM ([AuthGateway]): every FirebaseAuth touch goes through this
// injectable port, which speaks in a NEUTRAL [AuthUser] + plain claim maps —
// NOT in `firebase_auth.User`. That keeps the providers (and their tests)
// Firebase-free: the real adapter ([FirebaseAuthGateway]) resolves
// `FirebaseAuth.instance` LAZILY (never at construction — same rule as
// [FirestoreCollectionSource] in firestore_cached_repo.dart), and a hand-rolled
// fake gateway drives the unit tests with zero new packages.
//
// HARD RULES (violating any of them breaks the S1 contract):
//   1. NOTHING here may touch `FirebaseAuth.instance` when Firebase is not
//      initialised — the whole existing suite must stay Firebase-free. The
//      provider switch is the same `Firebase.apps.isNotEmpty` gate the S2/S3
//      repos use (see the bottom of orders_local.dart).
//   2. Signed-out / gateway-less behavior is EXACTLY today's app: null user,
//      role = the client-side persona pick. Auth is additive.
//   3. A late async result (claims fetch, auth event) must never clobber a
//      newer state — the `_gen` guard below is the `_loaded` discipline of
//      orders_engine.dart adapted to a stream + fetch pipeline.
//
// Comment density/voice intentionally mirrors firestore_cached_repo.dart —
// this file is the auth foundation S5 (Security Rules) builds on.
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';

import 'package:buildsmart/data/edge/edge_collection_source.dart';
import 'package:buildsmart/data/edge/edge_http.dart';
import 'package:buildsmart/data/edge/filtered_auth_gateway.dart';
import 'package:buildsmart/data/edge/filtered_mode.dart';
import 'package:buildsmart/data/edge/filtered_session.dart';
import 'package:buildsmart/data/edge/firestore_rest.dart';
import 'package:buildsmart/data/edge/rest_auth.dart';
import 'package:buildsmart/data/personas.dart';
import 'package:buildsmart/data/repositories/backend.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/state/account_data_wipe.dart'
    show claimDeviceData, wipeAccountData;
import 'package:buildsmart/state/dial_state.dart';
import 'package:buildsmart/state/user_profile.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart' show Firebase;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;

/// The Cloud Functions region the `setRole` callable (S1.9) is deployed to —
/// must match `functions/src/index.ts`. me-west1 (Tel Aviv) is the project's
/// Firestore region, so the callable lives next to the data.
const String kAuthFunctionsRegion = 'me-west1';

/// One signed-in user — the NEUTRAL shape the auth seam speaks in (instead of
/// `firebase_auth.User`). Keeping the seam in this shape is what lets the
/// providers + tests stay Firebase-free (a fake gateway emits these directly).
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    this.phone,
    this.email,
    this.displayName,
    this.isAnonymous = false,
  });

  /// The Firebase uid — the identity every Security Rule (S5) keys on.
  final String uid;

  /// E.164 phone (phone sign-in, the primary flow) — null for email users.
  final String? phone;

  /// Email (the S1.3 fallback flow) — null for phone-only users.
  final String? email;

  /// Display name, when the account carries one.
  final String? displayName;

  /// True for the GUEST session (`signInAnonymously`) the bootstrap creates so
  /// the server catalog is readable (`main.dart` → `ensureAnonAuthForServerCatalog`).
  ///
  /// ⚠️ LOAD-BEARING: since that bootstrap runs before the first frame, `user`
  /// is NEVER null on the live build — so "signed in" can no longer be tested as
  /// `user != null`. Anything that means "a REAL person is signed in" must ask
  /// [isRealUser]; treating a guest as authenticated is what stranded a
  /// freshly-verified user on the welcome screen (the login sheet's pop
  /// predicate and the OnboardingGate both assumed a null user meant guest).
  final bool isAnonymous;

  /// A genuinely signed-in person, as opposed to the anonymous catalog guest.
  bool get isRealUser => !isAnonymous;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.phone == phone &&
      other.email == email &&
      other.displayName == displayName &&
      other.isAnonymous == isAnonymous;

  @override
  int get hashCode =>
      Object.hash(uid, phone, email, displayName, isAnonymous);
}

/// The neutral auth failure: a stable [code] (mirrors FirebaseAuthException
/// codes, e.g. `invalid-verification-code`) + optional raw message. The login
/// sheet maps codes → Hebrew toasts; nothing above the seam imports
/// firebase_auth exception types.
@immutable
class AuthGatewayException implements Exception {
  const AuthGatewayException(this.code, [this.message]);

  /// Stable error code (FirebaseAuthException.code verbatim, or `unavailable`
  /// when no gateway exists — Firebase-free runs).
  final String code;

  /// Raw (English) provider message — for logs, never shown to the user.
  final String? message;

  @override
  String toString() => 'AuthGatewayException($code${message == null ? '' : ': $message'})';
}

/// The injectable FirebaseAuth seam. Providers and flows touch auth ONLY
/// through this port, so a hand-rolled fake can drive every unit test and the
/// real impl ([FirebaseAuthGateway]) stays the only thing that resolves a live
/// `FirebaseAuth.instance`.
abstract class AuthGateway {
  /// The live user stream — one event per sign-in/sign-out. CONTRACT (the
  /// FirebaseAuth semantics fakes must honor): the CURRENT state is emitted
  /// to every new listener on subscribe, then changes follow. The notifier
  /// maps each event into an [AuthSnapshot] (claims fetched per signed-in
  /// event; duplicate events are idempotent under the generation guard).
  Stream<AuthUser?> authStateChanges();

  /// The user right now (null = signed out).
  AuthUser? get currentUser;

  /// S1.1 — begin phone sign-in: send the OTP SMS for [phone] (E.164).
  /// Completes with the verificationId once the code is SENT; throws
  /// [AuthGatewayException] on failure. On Android, instant/auto verification
  /// may sign the user in without a typed code — that lands on
  /// [authStateChanges] (the login sheet closes on it).
  Future<String> sendOtp(String phone);

  /// S1.2 — complete phone sign-in with the typed [smsCode] for
  /// [verificationId]. Success lands on [authStateChanges].
  Future<void> signInWithSmsCode(String verificationId, String smsCode);

  /// S1.3 — the email+password fallback flow.
  Future<void> signInWithEmailPassword(String email, String password);

  /// S1.3-create (server-gate-auth) — CREATE a real Firebase account from
  /// [email]+[password]. The honest "צור חשבון" path: a NEW user actually
  /// minting an account (vs the local-only `user_profile.register`). Success
  /// lands on [authStateChanges] just like sign-in. Throws
  /// [AuthGatewayException] with the FirebaseAuth code verbatim
  /// (`email-already-in-use` / `weak-password` / `invalid-email`) — the caller
  /// maps it to honest Hebrew.
  Future<void> createUserWithEmailPassword(String email, String password);

  /// Manager (OWNER) sign-in via Google. Returns the signed-in [AuthUser] on
  /// success, or null when the user cancels the Google chooser. Throws
  /// [AuthGatewayException] on a FirebaseAuth failure. The owner-email gate
  /// lives in the CALLER (the welcome manager gate), not here — this only
  /// performs the Google → Firebase credential exchange.
  Future<AuthUser?> signInWithGoogle();

  /// S1.5 — the current user's custom claims (via `getIdTokenResult`).
  /// `{}` when signed out. [forceRefresh] pulls a fresh token (claims changed
  /// server-side, e.g. right after `setRole`).
  Future<Map<String, dynamic>> idTokenClaims({bool forceRefresh = false});

  /// S1 — send a password-reset email (the "forgot password" recovery path).
  /// Recent Firebase SDKs are a no-throw for an unknown email; older ones throw
  /// `user-not-found` — the caller treats both as success (no account
  /// enumeration).
  Future<void> resetPassword(String email);

  /// S1.7 — sign out.
  Future<void> signOut();

  /// S1.8 — delete the signed-in account (`user.delete()`; Apple requirement).
  /// Throws `requires-recent-login` when the session is too old — the caller
  /// surfaces that in Hebrew and must NOT wipe local data.
  Future<void> deleteAccount();

  /// S1.9 — the in-app call-site of the `setRole` callable (admin assigns
  /// `{uid, role}` → custom claim; the Function verifies the CALLER's admin
  /// claim server-side — see functions/src/index.ts).
  Future<void> setRole({required String uid, required String role});
}

/// The REAL FirebaseAuth adapter. Resolves `FirebaseAuth.instance` (and the
/// Functions instance) LAZILY — never in the constructor — so merely
/// constructing the gateway (e.g. when a provider is read) does NOT require
/// Firebase to be initialised; the instance is only touched on the first call.
class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway({fb.FirebaseAuth? auth, FirebaseFunctions? functions})
      : _injectedAuth = auth,
        _injectedFunctions = functions;

  /// Optional pre-resolved instances (tests / DI). When null they are resolved
  /// lazily from the singletons on first use.
  final fb.FirebaseAuth? _injectedAuth;
  final FirebaseFunctions? _injectedFunctions;

  /// Lazily-resolved auth handle — `FirebaseAuth.instance` is read ONLY here,
  /// on demand, never at construction (so a Firebase-free app/test can
  /// construct the gateway without initialising Firebase).
  fb.FirebaseAuth get _auth => _injectedAuth ?? fb.FirebaseAuth.instance;

  FirebaseFunctions get _functions =>
      _injectedFunctions ??
      FirebaseFunctions.instanceFor(region: kAuthFunctionsRegion);

  /// Pending WEB phone confirmations keyed by verificationId — on web the SDK
  /// has no `verifyPhoneNumber` (no SMS retriever); `signInWithPhoneNumber`
  /// returns a [fb.ConfirmationResult] that must complete the same flow.
  final Map<String, fb.ConfirmationResult> _webConfirmations = {};

  static AuthUser? _toAuthUser(fb.User? u) => u == null
      ? null
      : AuthUser(
          uid: u.uid,
          phone: u.phoneNumber,
          email: u.email,
          displayName: u.displayName,
          // Carry the guest marker through — dropping it here is what made an
          // anonymous catalog guest indistinguishable from a signed-in person
          // everywhere downstream (see [AuthUser.isAnonymous]).
          isAnonymous: u.isAnonymous,
        );

  /// Run one auth/functions call, translating provider exceptions into the
  /// neutral [AuthGatewayException] — the single choke-point that keeps
  /// firebase_auth types below the seam.
  Future<T> _guard<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on fb.FirebaseAuthException catch (e) {
      throw AuthGatewayException(e.code, e.message);
    } on FirebaseFunctionsException catch (e) {
      throw AuthGatewayException(e.code, e.message);
    }
  }

  @override
  Stream<AuthUser?> authStateChanges() =>
      _auth.authStateChanges().map(_toAuthUser);

  @override
  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  @override
  Future<String> sendOtp(String phone) async {
    if (kIsWeb) {
      // Web flow: reCAPTCHA + ConfirmationResult (verifyPhoneNumber is
      // mobile-only). The pending confirmation is completed in
      // [signInWithSmsCode] under the same verificationId.
      final confirmation = await _guard(() => _auth.signInWithPhoneNumber(phone));
      _webConfirmations[confirmation.verificationId] = confirmation;
      return confirmation.verificationId;
    }
    final completer = Completer<String>();
    await _guard(
      () => _auth.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (credential) async {
          // Android instant/auto verification — sign in silently; the user
          // then lands on authStateChanges and the login sheet closes on it.
          try {
            await _auth.signInWithCredential(credential);
          } on Object catch (e) {
            debugPrint('FirebaseAuthGateway: auto sign-in failed: $e');
          }
        },
        verificationFailed: (e) {
          if (!completer.isCompleted) {
            completer.completeError(AuthGatewayException(e.code, e.message));
          }
        },
        codeSent: (verificationId, _) {
          if (!completer.isCompleted) completer.complete(verificationId);
        },
        codeAutoRetrievalTimeout: (verificationId) {
          // Auto-retrieval gave up — manual code entry continues with the
          // same verificationId (only relevant if codeSent never fired).
          if (!completer.isCompleted) completer.complete(verificationId);
        },
      ),
    );
    // Backstop: if NONE of the callbacks ever fire (a rare SDK edge), don't hang
    // the caller forever — surface `unavailable` after a window well past the
    // SDK's own auto-retrieval timeout.
    return completer.future.timeout(
      const Duration(seconds: 120),
      onTimeout: () => throw const AuthGatewayException('unavailable'),
    );
  }

  @override
  Future<void> signInWithSmsCode(String verificationId, String smsCode) =>
      _guard(() async {
        // PEEK (not remove): a wrong code makes `confirm` throw, and the user
        // retries with the SAME verificationId — so keep the ConfirmationResult
        // in the map until a confirm SUCCEEDS, else the retry would fall through
        // to the mobile-only credential path and fail on web.
        final pending = _webConfirmations[verificationId];
        if (pending != null) {
          await pending.confirm(smsCode);
          _webConfirmations.remove(verificationId); // consumed on success only
          return;
        }
        await _linkOrSignIn(
          fb.PhoneAuthProvider.credential(
            verificationId: verificationId,
            smsCode: smsCode,
          ),
        );
      });

  @override
  Future<void> signInWithEmailPassword(String email, String password) =>
      _guard(
        () => _auth.signInWithEmailAndPassword(email: email, password: password),
      );

  @override
  Future<void> resetPassword(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<void> createUserWithEmailPassword(String email, String password) =>
      _guard(() async {
        // #6 — link email onto the current session when one exists (unify with a
        // phone/Google/guest account) instead of always minting a new one.
        final user = await _linkOrCreateEmail(email, password);
        // P4 — fire a verification email right after sign-up so the address is
        // confirmable. Best-effort: a send failure must NOT fail account
        // creation (the user already exists + is signed in). The phone/SMS
        // verification path is separate and untouched.
        try {
          await user?.sendEmailVerification();
        } on Object catch (e) {
          debugPrint('sendEmailVerification failed (non-fatal): $e');
        }
      });

  @override
  Future<AuthUser?> signInWithGoogle() => _guard(() async {
        if (kIsWeb) {
          // Web: FirebaseAuth opens the Google popup directly (the google_sign_in
          // chooser is mobile-only) and returns the credential in one step.
          //
          // `prompt: select_account` is what makes it ASK. Without it Google
          // sees a browser already signed in, silently picks that account and
          // completes — no chooser, no confirmation, nothing. That is not just
          // abrupt: it makes a second account unreachable. Someone with a
          // personal and a work Google is pinned to whichever one the browser
          // happens to hold, and the owner cannot sign in as an ordinary user
          // to check anything, because they are always let straight back in as
          // themselves.
          final provider = fb.GoogleAuthProvider()
            ..setCustomParameters(<String, String>{'prompt': 'select_account'});
          return _toAuthUser(await _linkOrSignInWithPopup(provider));
        }
        // Mobile: the google_sign_in chooser yields OAuth tokens, exchanged for
        // a Firebase credential. A null account = the user cancelled the chooser.
        //
        // Same problem, different cause: the plugin caches the last account and
        // `signIn()` returns it silently. Clearing the cached session first is
        // what brings the chooser back. It only forgets the app's own reference
        // to the account — the Google account on the device is untouched.
        final google = gsi.GoogleSignIn();
        await google.signOut();
        final account = await google.signIn();
        if (account == null) return null;
        final googleAuth = await account.authentication;
        return _toAuthUser(
          await _linkOrSignIn(
            fb.GoogleAuthProvider.credential(
              idToken: googleAuth.idToken,
              accessToken: googleAuth.accessToken,
            ),
          ),
        );
      });

  // #6 — LINK a new credential onto the CURRENT session when one exists (an
  // anonymous guest OR a remembered real user) so phone / email / Google resolve
  // to ONE account (same UID → no duplicate, no identity-cache wipe). If linking
  // isn't possible — no current user, or the credential already belongs to
  // ANOTHER account — fall back to a normal sign-in with that credential. Net:
  // this can only UNIFY accounts; it never removes the ability to sign in.
  Future<fb.User?> _linkOrSignIn(fb.AuthCredential cred) async {
    final current = _auth.currentUser;
    if (current != null) {
      try {
        return (await current.linkWithCredential(cred)).user;
      } on fb.FirebaseAuthException catch (e) {
        debugPrint('link failed (${e.code}) -> sign-in fallback');
      }
    }
    return (await _auth.signInWithCredential(cred)).user;
  }

  // Popup twin of [_linkOrSignIn] for the web Google flow.
  Future<fb.User?> _linkOrSignInWithPopup(fb.AuthProvider provider) async {
    final current = _auth.currentUser;
    if (current != null) {
      try {
        return (await current.linkWithPopup(provider)).user;
      } on fb.FirebaseAuthException catch (e) {
        debugPrint('linkWithPopup failed (${e.code}) -> popup sign-in fallback');
      }
    }
    return (await _auth.signInWithPopup(provider)).user;
  }

  // Email twin: link email+password onto the current session, else create a new
  // account. A collision (the email belongs to another account) is SURFACED —
  // never silently duplicated — so the sheet shows "already registered".
  Future<fb.User?> _linkOrCreateEmail(String email, String password) async {
    final cred =
        fb.EmailAuthProvider.credential(email: email, password: password);
    final current = _auth.currentUser;
    if (current != null) {
      try {
        return (await current.linkWithCredential(cred)).user;
      } on fb.FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use' ||
            e.code == 'credential-already-in-use' ||
            e.code == 'provider-already-linked') {
          rethrow;
        }
        debugPrint('email link failed (${e.code}) -> create fallback');
      }
    }
    return (await _auth.createUserWithEmailAndPassword(
            email: email, password: password))
        .user;
  }

  @override
  Future<Map<String, dynamic>> idTokenClaims({bool forceRefresh = false}) =>
      _guard(() async {
        final user = _auth.currentUser;
        if (user == null) return const <String, dynamic>{};
        final result = await user.getIdTokenResult(forceRefresh);
        return result.claims ?? const <String, dynamic>{};
      });

  @override
  Future<void> signOut() => _guard(() => _auth.signOut());

  @override
  Future<void> deleteAccount() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) {
          throw const AuthGatewayException('no-current-user');
        }
        // S1.8 — server-side erasure: the `deleteAccount` callable purges the
        // caller's Firestore docs (users/{uid} + diag/{uid}) AND deletes the
        // Auth record itself via the Admin SDK (no recent-login required, unlike
        // a client `user.delete()` which also left Firestore orphaned). We then
        // clear the local session so the app re-gates to the login flow.
        await _functions.httpsCallable('deleteAccount').call<dynamic>();
        await _auth.signOut();
      });

  @override
  Future<void> setRole({required String uid, required String role}) =>
      _guard(() async {
        await _functions
            .httpsCallable('setRole')
            .call<dynamic>(<String, String>{'uid': uid, 'role': role});
      });
}

/// Parse server roles out of a custom-claims map (S1.5). A `roles` LIST claim
/// (multi-role user) wins; otherwise a single `role` string claim; otherwise
/// empty. Values are filtered to the known persona ids ([kPersonas]) so an
/// exotic/unknown claim (e.g. `admin`) can never lock or break the role UI —
/// the zero-regression-biased choice. Pure → unit-testable.
List<String> rolesFromClaims(Map<String, dynamic>? claims) {
  if (claims == null || claims.isEmpty) return const [];
  final known = {for (final p in kPersonas) p.id};
  final multi = claims['roles'];
  if (multi is List) {
    final out = <String>[];
    for (final r in multi) {
      if (r is String && known.contains(r) && !out.contains(r)) out.add(r);
    }
    if (out.isNotEmpty) return List.unmodifiable(out);
  }
  final single = claims['role'];
  if (single is String && known.contains(single)) {
    return List.unmodifiable([single]);
  }
  return const [];
}

/// The bootstrap `admin: true` boolean claim (functions/README — first admin;
/// firestore.rules `isAdmin()`). It is NOT a persona, so [rolesFromClaims]
/// filters it out of [AuthSnapshot.roles]; surfaces that must mirror the
/// server's admin gate (e.g. the role-request inbox) read this instead. Only a
/// literal `true` counts — the rules compare `== true`. Pure → unit-testable.
bool isAdminFromClaims(Map<String, dynamic>? claims) =>
    claims != null && claims['admin'] == true;

/// Parse the org membership out of a custom-claims map (stage-3.3 St2): the
/// `orgId` string claim, trimmed — null when absent/blank. Inert until an
/// admin runs setOrg (no consumer flips behavior; ORG_SCOPED_QUERIES lands
/// later). Pure → unit-testable.
String? orgIdFromClaims(Map<String, dynamic>? claims) {
  if (claims == null || claims.isEmpty) return null;
  final value = claims['orgId'];
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Parse the `employerId` custom claim (the worker→employer link minted by the
/// `setEmployer` callable) out of a claims map — the contractor uid that
/// employs this worker. Null when signed out, claim-less, or Firebase-free.
/// Mirrors [orgIdFromClaims] verbatim; carried on [AuthSnapshot.employerId] so
/// `boardSessionFromAuthSnapshot` can populate a worker session's employer link.
String? employerIdFromClaims(Map<String, dynamic>? claims) {
  if (claims == null || claims.isEmpty) return null;
  final value = claims['employerId'];
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// The auth state every surface reads: user + server roles + the
/// `_loaded`-guard flag.
@immutable
class AuthSnapshot {
  const AuthSnapshot({
    this.user,
    this.roles = const [],
    this.orgId,
    this.employerId,
    this.isAdmin = false,
    this.loaded = false,
  });

  /// The signed-in user (null = signed out — today's behavior).
  final AuthUser? user;

  /// Server roles from custom claims ([rolesFromClaims]); empty when signed
  /// out, claims-less, or Firebase-free.
  final List<String> roles;

  /// Org membership from the `orgId` custom claim ([orgIdFromClaims]); null
  /// when signed out, claim-less, or Firebase-free. Stage-3.3 St2 — inert
  /// until an admin runs setOrg (no consumer flips behavior;
  /// ORG_SCOPED_QUERIES lands later).
  final String? orgId;

  /// The worker→employer link from the `employerId` custom claim
  /// ([employerIdFromClaims]) — the contractor uid minted by the setEmployer
  /// callable; null when signed out, claim-less, or Firebase-free.
  /// `boardSessionFromAuthSnapshot` reads it into a worker session's employerId
  /// so worker-HR reads can prove "the reader is this worker's employer".
  final String? employerId;

  /// The bootstrap `admin: true` claim ([isAdminFromClaims]). Kept apart from
  /// [roles] (admin is not a persona), false when signed out / Firebase-free.
  final bool isAdmin;

  /// The `_loaded` guard (§S1 DoD): true once the FIRST auth event has fully
  /// resolved (user + claims) — or immediately when there is no gateway
  /// (Firebase-free run: there is nothing to wait for). Until then the UI
  /// must not treat "no user yet" as a decided "signed out".
  final bool loaded;

  bool get signedIn => user != null;

  /// S1.6 — persona = identity: exactly ONE server role. The role picker is
  /// locked; [roleProvider] serves that role unconditionally.
  bool get singleRole => signedIn && roles.length == 1;
}

/// The auth notifier — listens to the gateway's user stream, fetches claims
/// per signed-in event, and exposes the flow methods (login sheet / profile
/// screen / manager role-assign). Constructed WITHOUT a gateway (tests, the
/// Firebase-free sandbox) it is born `loaded` and signed-out, and every flow
/// method throws `unavailable` — the UI shows a Hebrew toast, nothing breaks.
class AuthStateNotifier extends StateNotifier<AuthSnapshot> {
  AuthStateNotifier(
    AuthGateway? gateway, {
    void Function()? onIdentityCleared,
    Future<void> Function()? onAccountDataCleared,
    Future<void> Function(String uid)? onRealUserLanded,
  })  : _gateway = gateway,
        _onIdentityCleared = onIdentityCleared,
        _onAccountDataCleared = onAccountDataCleared,
        _onRealUserLanded = onRealUserLanded,
        super(
          gateway == null
              ? const AuthSnapshot(loaded: true)
              // Born seeded from the RESTORED session (FirebaseAuth restores
              // `currentUser` synchronously after init) so a cold-path sync
              // read — e.g. the role-picker gate on the very first tap —
              // already sees the user. Claims (and `loaded`) resolve async.
              : AuthSnapshot(user: gateway.currentUser),
        ) {
    final g = _gateway;
    if (g != null) {
      _sub = g.authStateChanges().listen(
        _onAuthEvent,
        onError: (Object e, StackTrace st) {
          // A stream error must never surface in the UI — settle signed-out.
          debugPrint('AuthStateNotifier: auth stream error: $e');
          if (mounted) state = const AuthSnapshot(loaded: true);
        },
      );
      // Kick the claims fetch for a restored session even if the stream's
      // on-subscribe emission is late/lost — idempotent under the gen guard.
      final restored = state.user;
      if (restored != null) unawaited(_onAuthEvent(restored));
    }
  }

  final AuthGateway? _gateway;

  /// Local wipe hook (S1.7/S1.8) — wired by [authStateProvider] to reset the
  /// on-device user profile + active persona. Injected so the notifier stays
  /// directly unit-testable with a recording callback.
  final void Function()? _onIdentityCleared;

  /// Account-data wipe hook — wired by [authStateProvider] to
  /// `wipeAccountData` (account_data_wipe.dart): every per-person key on the
  /// device (projects, saved cart lists, recent searches, …) + the in-memory
  /// stores holding them. Runs when a REAL user leaves: explicit sign-out,
  /// account deletion, or the auth stream moving away from a real user.
  final Future<void> Function()? _onAccountDataCleared;

  /// Device-owner check — wired to `claimDeviceData`: a real user landing on a
  /// device whose data belongs to ANOTHER real uid wipes it first (covers a
  /// session that ended while the app was closed, which no transition shows).
  final Future<void> Function(String uid)? _onRealUserLanded;

  StreamSubscription<AuthUser?>? _sub;

  /// The `_loaded` discipline of orders_engine.dart adapted to a stream+fetch
  /// pipeline: every auth event (and every local sign-out/delete) bumps the
  /// generation; an awaited claims result only lands if its generation is
  /// still current — a SLOW `getIdTokenResult` can never clobber a newer
  /// event or resurrect a signed-out user.
  int _gen = 0;

  Future<void> _onAuthEvent(AuthUser? user) async {
    final gen = ++_gen;
    // AN ACCOUNT SWITCH LEAVES THE PREVIOUS PERSON'S DATA ON THE DEVICE unless
    // it is wiped here.
    //
    // `_clearIdentityCache` was only ever reached from `signOut()` and
    // `deleteAccount()` — the two paths a person takes DELIBERATELY. The auth
    // STREAM can change identity without either: signing in with a different
    // Google account, a revoked token resolving to somebody else, a session
    // restored as a different uid. In all of those the on-device profile
    // (name/contact under bs.profile.v1) and the picked persona still belonged
    // to whoever was here before, and the next person inherited them — reading
    // as their own, and mirrored back to `users/{uid}` on the next write.
    //
    // Clearing on ANY uid change, including a change to null, closes the
    // two-step version as well: A's session ends, B signs in, and without the
    // null case B would arrive to a "first event" and inherit A's cache anyway.
    //
    // A restored session on launch is NOT a switch — the previous uid is null
    // there, so a relaunch keeps the profile, as it should. Re-signing in as the
    // same uid is not a switch either. The callback is idempotent (a profile
    // reset and a persona null), so overlapping with an explicit sign-out costs
    // nothing.
    final previous = state.user;
    if (previous != null && previous.uid != user?.uid) {
      _clearIdentityCache();
      // A REAL person left this device (to another account or to nobody):
      // their projects / saved lists / searches must not reach whoever is
      // next. Awaited BEFORE the next user lands, so the stores they read are
      // rebuilt from wiped storage. An anonymous GUEST becoming a real user is
      // not a departure — the guest keeps what they built (same person).
      if (previous.isRealUser) {
        // Show "signed out" while the wipe runs, so nothing (e.g. a
        // reloadRole tap) can re-land the departed user in the meantime.
        state = const AuthSnapshot(loaded: true);
        await _clearAccountData();
        if (!mounted || gen != _gen) return; // a newer event took over
      }
    }
    if (user != null && user.isRealUser) {
      try {
        await _onRealUserLanded?.call(user.uid);
      } on Object catch (e) {
        debugPrint('AuthStateNotifier: device-owner check failed: $e');
      }
      if (!mounted || gen != _gen) return;
    }
    if (user == null) {
      state = const AuthSnapshot(loaded: true);
      return;
    }
    // The user lands immediately; `loaded` stays false until the claims fetch
    // settles, so the UI never acts on a half-resolved identity.
    state = AuthSnapshot(user: user);
    var roles = const <String>[];
    String? orgId; // stage-3.3 St2 — carried alongside roles, inert downstream
    String? employerId; // worker→employer link (setEmployer claim)
    var isAdmin = false; // bootstrap `admin: true` claim (not a persona)
    try {
      final claims = await _gateway!.idTokenClaims();
      roles = rolesFromClaims(claims);
      orgId = orgIdFromClaims(claims);
      employerId = employerIdFromClaims(claims);
      isAdmin = isAdminFromClaims(claims);
    } on Object catch (e) {
      // Claims failure (offline token refresh, etc.) — roles stay empty
      // (signed-out role behavior), never thrown into the UI.
      debugPrint('AuthStateNotifier: claims fetch failed (roles empty): $e');
    }
    if (!mounted || gen != _gen) return; // stale — a newer event won
    state = AuthSnapshot(
      user: user,
      roles: roles,
      orgId: orgId,
      employerId: employerId,
      isAdmin: isAdmin,
      loaded: true,
    );
  }

  AuthGateway _required() {
    final g = _gateway;
    if (g == null) {
      throw const AuthGatewayException(
        'unavailable',
        'auth gateway not available (Firebase not initialised)',
      );
    }
    return g;
  }

  /// S1.1 — send the OTP SMS; resolves to the verificationId for
  /// [signInWithSmsCode]. Throws [AuthGatewayException] (Hebrew-toasted by the
  /// login sheet).
  Future<String> sendOtp(String phone) async => _required().sendOtp(phone);

  /// S1.2 — complete phone sign-in. Success arrives via the auth stream.
  Future<void> signInWithSmsCode(String verificationId, String smsCode) async =>
      _required().signInWithSmsCode(verificationId, smsCode);

  /// S1.3 — email+password fallback. Success arrives via the auth stream.
  Future<void> signInWithEmailPassword(String email, String password) async =>
      _required().signInWithEmailPassword(email, password);

  /// S1.3-create (server-gate-auth) — CREATE a real Firebase account. Success
  /// arrives via the auth stream (same path as sign-in). Throws the neutral
  /// [AuthGatewayException] (Hebrew-toasted by the caller).
  Future<void> createUserWithEmailPassword(String email, String password) async =>
      _required().createUserWithEmailPassword(email, password);

  /// Manager (OWNER) Google sign-in. Returns the signed-in [AuthUser] (or null
  /// on cancel); the caller checks the owner-email allowlist before granting the
  /// manager board. Success also lands on the auth stream (claims resolve via
  /// the normal pipeline).
  Future<AuthUser?> signInWithGoogle() async => _required().signInWithGoogle();

  /// S1 — forgot-password recovery: send a reset email (delegates to the
  /// gateway; throws [AuthGatewayException] the login sheet maps to Hebrew).
  Future<void> resetPassword(String email) async =>
      _required().resetPassword(email);

  /// S1.7 — sign out + local cache clear. The LOCAL sign-out is optimistic and
  /// unconditional (clean exit even when the network call fails — same
  /// guarded-write spirit as the S2 cache base); the remote failure is logged,
  /// never thrown.
  Future<void> signOut() async {
    _gen++; // kill any in-flight claims apply
    final leaving = state.user;
    state = const AuthSnapshot(loaded: true);
    _clearIdentityCache();
    // An anonymous guest signing out keeps what they built (same rule as a
    // guest signing in); anyone else's data leaves the device with them.
    if (!(leaving?.isAnonymous ?? false)) await _clearAccountData();
    try {
      await _gateway?.signOut();
    } on Object catch (e) {
      debugPrint('AuthStateNotifier: remote sign-out failed (ignored): $e');
    }
  }

  /// S1.8 — in-app account deletion (Apple requirement): the gateway calls the
  /// server `deleteAccount` callable (purges the user's Firestore docs + deletes
  /// the Auth record, Admin SDK — see functions/deleteAccount.ts) then clears
  /// the local session. Unlike [signOut] this THROWS on failure and the local
  /// wipe does NOT run — if the remote erasure didn't happen, the local
  /// identity-coupled state stays put.
  Future<void> deleteAccount() async {
    await _required().deleteAccount();
    _gen++;
    if (mounted) state = const AuthSnapshot(loaded: true);
    _clearIdentityCache();
    await _clearAccountData();
  }

  /// S1.9 — the in-app call-site of the `setRole` callable: an ADMIN assigns
  /// [role] to the user [uid] (the Function verifies the caller's admin claim
  /// server-side). A manager surface (מנהל המערכת → ניהול) is where this gets
  /// wired into UI; until then it is reachable programmatically. The TARGET
  /// user sees the new role on their next token refresh / sign-in.
  Future<void> assignRole({required String uid, required String role}) async =>
      _required().setRole(uid: uid, role: role);

  /// U1.4.3 (user-system) — force a FRESH claims read (`forceRefresh`) and
  /// re-apply the role, so a user whose role was just (re)assigned server-side
  /// sees it WITHOUT a re-login. A no-op when signed-out / gateway-less. Same
  /// generation guard as [_onAuthEvent]: a slow refresh can never clobber a
  /// newer auth event or resurrect a signed-out user. Called on every tap of
  /// the role chip (home_shell), so the snapshot it builds must carry every
  /// claim-derived field `_onAuthEvent` does (roles, orgId, employerId).
  Future<void> reloadRole() async {
    final g = _gateway;
    final user = state.user;
    if (g == null || user == null) return;
    final gen = ++_gen;
    List<String> roles;
    String? orgId; // stage-3.3 St2 — re-read with roles so a refresh keeps it
    String? employerId; // re-read too — a refresh must not drop the link
    bool isAdmin;
    try {
      final claims = await g.idTokenClaims(forceRefresh: true);
      roles = rolesFromClaims(claims);
      orgId = orgIdFromClaims(claims);
      employerId = employerIdFromClaims(claims);
      isAdmin = isAdminFromClaims(claims);
    } on Object catch (e) {
      debugPrint('AuthStateNotifier: reloadRole claims failed (kept): $e');
      return;
    }
    if (!mounted || gen != _gen) return;
    state = AuthSnapshot(
      user: user,
      roles: roles,
      orgId: orgId,
      employerId: employerId,
      isAdmin: isAdmin,
      loaded: true,
    );
  }

  /// The S1.7/S1.8 local wipe: identity-coupled state only (user profile +
  /// active persona, via the injected hook). Device preferences (theme,
  /// catalog settings, welcome-seen) are NOT account data and survive.
  void _clearIdentityCache() => _onIdentityCleared?.call();

  /// The account-data wipe. Never throws — a sign-out must always complete.
  Future<void> _clearAccountData() async {
    try {
      await _onAccountDataCleared?.call();
    } on Object catch (e) {
      debugPrint('AuthStateNotifier: account-data wipe failed: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    super.dispose();
  }
}

/// The auth gateway — null when Firebase is not initialised (the entire
/// Firebase-free test suite + this sandbox), so nothing can ever touch
/// `FirebaseAuth.instance` there. The same `Firebase.apps.isNotEmpty` switch
/// the S2/S3 repository providers use (bottom of orders_local.dart). Tests
/// override this with a hand-rolled fake.
final authGatewayProvider = Provider<AuthGateway?>((ref) {
  // 🌉 מצב-מסונן (opt-in, פר-מכשיר): לקוח על קו-מסונן (נטפרי/רימון) לא יכול
  // לגעת ב-identitytoolkit/securetoken של גוגל. כשהדגל דלוק — גשר-Auth ב-REST
  // דרך המתווך (`idt.`/`token.buildsmart-il.com`) במקום firebase_auth. הדגל
  // ברירת-מחדל כבוי ⇒ native/VM/כל-לקוח-רגיל = הנתיב הישן, ביט-זהה.
  if (ref.watch(filteredModeProvider)) {
    // ה-apiKey הוא ה-web-key הציבורי — כבר ב-bundle (Firebase.initializeApp
    // מקומי, בלי רשת), אין סוד חדש. אין נגיעה ב-FirebaseAuth.instance.
    final apiKey = Firebase.apps.isNotEmpty ? Firebase.app().options.apiKey : '';
    final auth = EdgeRestAuth(apiKey: apiKey, send: makeEdgeHttpSend());
    return FilteredAuthGateway(
      auth: auth,
      session: FilteredSession(
        auth: auth,
        store: ref.watch(edgeKvStoreProvider),
        now: DateTime.now,
      ),
    );
  }
  // Auth availability is DECOUPLED from the data-backend flag: the gateway is
  // live whenever Firebase is initialised (main() calls initializeApp on web +
  // mobile), so the manager's "Sign in with Google" works on the demo build
  // even while orders/customers stay on the local/demo repositories (those are
  // gated separately by `useFirebaseBackend`). Firebase-free runs (the whole
  // test suite + the no-config sandbox) keep `Firebase.apps` empty → null →
  // byte-identical signed-out behavior (HARD RULE #1/#2: nothing touches
  // FirebaseAuth.instance when Firebase is not initialised).
  if (Firebase.apps.isNotEmpty) return FirebaseAuthGateway();
  return null;
});

/// 🌉 מצב-מסונן · שלב D — לקוח Firestore-REST משותף לשכבת-הנתונים. non-null רק
/// כשמצב-מסונן דלוק ו-Firebase אותחל (בשביל apiKey/projectId — ה-web-key
/// הציבורי, אין נגיעה ב-FirebaseAuth.instance). ה-idToken נמשך מהסשן המתמיד
/// (אותו localStorage שהגשר כותב) — `restore` לפני כל שליפה מבטיח שטוקן שנקלט
/// אחרי-כניסה נראה כאן. null ⇒ שכבת-הנתונים נשארת על ה-SDK (ביט-זהה להיום).
final filteredFirestoreProvider = Provider<FirestoreRest?>((ref) {
  if (!ref.watch(filteredModeProvider)) return null;
  if (Firebase.apps.isEmpty) return null;
  final opts = Firebase.app().options;
  final store = ref.watch(edgeKvStoreProvider);
  final auth = EdgeRestAuth(apiKey: opts.apiKey, send: makeEdgeHttpSend());
  final session = FilteredSession(auth: auth, store: store, now: DateTime.now);
  return FirestoreRest(
    projectId: opts.projectId,
    request: makeEdgeHttpRequest(),
    idToken: () async {
      session.restore(); // קליטת טוקן טרי מ-localStorage (כניסה אחרי-בנייה)
      return session.validIdToken();
    },
  );
});

/// S1.4 — the current user + server roles + `_loaded` guard. Without Firebase
/// (tests / sandbox): born loaded + signed-out → zero regression.
final StateNotifierProvider<AuthStateNotifier, AuthSnapshot> authStateProvider =
    StateNotifierProvider<AuthStateNotifier, AuthSnapshot>((ref) {
  return AuthStateNotifier(
    ref.watch(authGatewayProvider),
    onIdentityCleared: () {
      // S1.7/S1.8 — the identity-coupled local state: on-device profile
      // (name/contact, persisted under bs.profile.v1) + the picked persona.
      ref.read(userProfileProvider.notifier).reset();
      ref.read(activePersonaProvider.notifier).state = null;
    },
    // Everything else one person leaves on a shared device (projects, saved
    // cart lists, recent searches, …) — storage + in-memory stores.
    onAccountDataCleared: () => wipeAccountData(ref),
    onRealUserLanded: (uid) => claimDeviceData(ref, uid),
  );
});

/// A2 (launch uid-migration) — the current Firebase `auth.uid`, or null when
/// signed-out / Firebase-free (tests + sandbox). The single seam the data layer
/// (A3–A6) reads to scope reads/writes to the logged-in identity. Derived from
/// [authStateProvider] so it tracks login/logout live; null ⇒ today's behavior
/// (zero regression — no consumer has flipped to scoped queries yet).
final currentUidProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider).user?.uid;
});

/// Stage-3.3 St2 — the current user's `orgId` custom claim, or null when
/// signed-out / claim-less / Firebase-free. Derived from [authStateProvider]
/// (the [currentUidProvider] seam, org-shaped); inert until an admin runs
/// setOrg — no consumer flips behavior on it (ORG_SCOPED_QUERIES lands later).
final currentOrgIdProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider).orgId;
});

/// S1.5/S1.6 — the EFFECTIVE role, in the [activePersonaProvider] dialect
/// (null = contractor / main app) so existing consumers can adopt it drop-in:
///   • signed-in with exactly ONE server role → that role, unconditionally
///     (persona = identity; the client pick is ignored);
///   • multi-role / signed-out / Firebase-free → today's client persona pick,
///     byte-for-byte (zero regression).
final roleProvider = Provider<String?>((ref) {
  final auth = ref.watch(authStateProvider);
  if (auth.singleRole) {
    final role = auth.roles.first;
    return role == 'contractor' ? null : role;
  }
  return ref.watch(activePersonaProvider);
});

/// S1.6 — true when the role picker must NOT be offered: the signed-in user's
/// claims carry exactly one role, so the persona IS the identity. Multi-role
/// and signed-out users keep today's picker. A signed-in user whose claims
/// are STILL RESOLVING (`!loaded`, ms-scale) might turn out single-role, so
/// the switcher holds until the snapshot is decided — the `_loaded` guard at
/// work; signed-out states are always decided, so today's behavior is intact.
final roleSwitchLockedProvider = Provider<bool>((ref) {
  final auth = ref.watch(authStateProvider);
  // THE ANONYMOUS VISITOR IS NOT A PERSONA CHOOSER. Nobody unlocked the picker
  // for strangers; the condition below simply predates the anonymous guest.
  // It was written when `user == null` meant "not signed in", and a signed-out
  // visitor was a demo user who SHOULD get the picker to walk the personas.
  //
  // Since the catalog cutover, `main()` signs every visitor in anonymously
  // before the first frame, so `signedIn` is true for a total stranger — and a
  // stranger carries no role claims, so `roles.length == 1` is false. Not
  // single-role, therefore "multi-role", therefore hand them the picker: the
  // browser tab of a person who has never registered offers to switch into
  // מנהל המערכת. The boards behind it hold their own gates, so this was not an
  // open door — but it is a door that should not be visible, and the owner
  // asked for it locked.
  //
  // This is the FIFTH place the same assumption broke (see the pending-status
  // write order, `AuthUser.isAnonymous`, the window-close predicate and the
  // welcome cancel-guard). The rule is one line long: on this build,
  // `signedIn` answers "is there a session", never "is there a person".
  if (auth.user?.isAnonymous ?? false) return true;
  return auth.singleRole || (auth.signedIn && !auth.loaded);
});

/// Writer for the `users/{uid}` profile mirror — the S2 seam pointed at
/// `users`, null without the live backend (the same `useFirebaseBackend` gate
/// every other provider uses). After login the welcome flow mirrors the
/// identity fields (`displayName`/`phone`/`email`/`profession`/`address`/
/// `businessId` — see `_mirrorToServer` in user_profile.dart) through it. S5
/// rules gate this as a DENY-LIST: a signed-in user may self-write any
/// `users/{uid}` field EXCEPT the privilege set (`role`/`roles`/`storeUid`/
/// `orgId`/`status` — server/callable/admin-only), and the write is a merge so
/// it never clobbers `fcmToken`/role.
final usersProfileWriterProvider = Provider<RemoteCollectionSource?>((ref) {
  // 🌉 מצב-מסונן (שלב D): מירור-הפרופיל ל-users/{uid} עובר דרך Firestore-REST
  // (fs. עם ה-idToken) — כך הלקוח-המסונן מופיע אצל המנהל. כבוי ⇒ הנתיב הישן.
  final rest = ref.watch(filteredFirestoreProvider);
  if (rest != null) return EdgeRestCollectionSource('users', rest);
  if (useFirebaseBackend) return FirestoreCollectionSource('users');
  return null;
});
