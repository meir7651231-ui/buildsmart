// S1 AUTHENTICATION — unit coverage for auth_state: the AuthGateway seam, the
// providers (authState / role / roleSwitchLocked), role-from-claims parsing,
// the `_loaded`/generation guard, and the S1.7/S1.8 wipes.
//
// NO Firebase here: the auth seam ([AuthGateway]) is driven by a HAND-ROLLED
// fake ([_FakeAuthGateway]) — no firebase_auth_mocks, no new packages (the
// firestore_cached_repo_test.dart pattern). The fake records every call and
// lets a test emit auth-stream events + control claim resolution timing, so
// the whole pipeline (event → claims fetch → snapshot → role) is asserted
// deterministically.
//
// Pins (the S1 contract):
//   • without a gateway (Firebase-free) the app behaves EXACTLY as today:
//     signed-out, born `loaded`, role = the client persona pick;
//   • `_loaded` flips only once the first auth event FULLY resolves;
//   • a SLOW claims fetch can never resurrect a signed-out user (gen guard);
//   • single claim role → persona = identity (client pick ignored, picker
//     locked); multi-role / no-claims → today's picker behavior;
//   • logout/deletion clear the local identity (profile + persona + prefs);
//   • a FAILED deletion (requires-recent-login) wipes NOTHING.

import 'dart:async';

import 'package:buildsmart/screens/store_screen.dart' show cartQtysProvider;
import 'package:buildsmart/state/auth_state.dart';
import 'package:buildsmart/state/dial_state.dart';
import 'package:buildsmart/state/smart_cart.dart';
import 'package:buildsmart/state/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A hand-rolled fake [AuthGateway]: a manually-driven auth stream + an
/// in-memory record of every flow call, with failure/timing knobs.
class _FakeAuthGateway implements AuthGateway {
  final _controller = StreamController<AuthUser?>.broadcast();

  AuthUser? current;

  /// The claims [idTokenClaims] resolves with for the signed-in user.
  Map<String, dynamic> claims = const {};

  /// When non-null, [idTokenClaims] waits on it — the stale-guard tests.
  Completer<void>? claimsHold;

  /// When non-null, the next [sendOtp] throws this code.
  String? failSendCode;

  /// When true, [deleteAccount] throws `requires-recent-login`.
  bool failDelete = false;

  String nextVerificationId = 'vid-1';

  /// When non-null, the next [createUserWithEmailPassword] throws this code —
  /// the honest-error tests (`email-already-in-use` / `weak-password` /
  /// `invalid-email`).
  String? failCreateCode;

  final List<String> otpPhones = [];
  final List<String> smsConfirms = [];
  final List<String> emailLogins = [];
  final List<String> emailCreations = [];
  final List<({String uid, String role})> setRoleCalls = [];
  int signOutCalls = 0;
  int deleteCalls = 0;

  /// Emit one auth-stream event (and keep [currentUser] consistent).
  void emit(AuthUser? user) {
    current = user;
    _controller.add(user);
  }

  /// Sign a user in "from outside" (restored session / auto-verification).
  void signInAs(AuthUser user, {Map<String, dynamic> withClaims = const {}}) {
    claims = withClaims;
    emit(user);
  }

  @override
  Stream<AuthUser?> authStateChanges() async* {
    // The seam CONTRACT (FirebaseAuth semantics): current state on subscribe.
    yield current;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => current;

  @override
  Future<AuthUser?> signInWithGoogle() async => null;

  @override
  Future<String> sendOtp(String phone) async {
    final code = failSendCode;
    if (code != null) {
      failSendCode = null;
      throw AuthGatewayException(code);
    }
    otpPhones.add(phone);
    return nextVerificationId;
  }

  @override
  Future<void> signInWithSmsCode(String verificationId, String smsCode) async {
    if (smsCode != '123456') {
      throw const AuthGatewayException('invalid-verification-code');
    }
    smsConfirms.add('$verificationId:$smsCode');
    emit(const AuthUser(uid: 'u-phone', phone: '+972501234567'));
  }

  @override
  Future<void> signInWithEmailPassword(String email, String password) async {
    if (password != 'secret') {
      throw const AuthGatewayException('wrong-password');
    }
    emailLogins.add(email);
    emit(AuthUser(uid: 'u-mail', email: email));
  }

  @override
  Future<void> createUserWithEmailPassword(String email, String password) async {
    final code = failCreateCode;
    if (code != null) {
      failCreateCode = null;
      throw AuthGatewayException(code);
    }
    emailCreations.add(email);
    // A real createUser signs the NEW user in (same as FirebaseAuth) — lands
    // on the stream so the welcome flow / login sheet enters the app.
    emit(AuthUser(uid: 'u-new', email: email));
  }

  @override
  Future<Map<String, dynamic>> idTokenClaims({bool forceRefresh = false}) async {
    final hold = claimsHold;
    if (hold != null) await hold.future;
    return claims;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }

  @override
  Future<void> deleteAccount() async {
    if (failDelete) throw const AuthGatewayException('requires-recent-login');
    deleteCalls++;
    emit(null);
  }

  @override
  Future<void> setRole({required String uid, required String role}) async {
    setRoleCalls.add((uid: uid, role: role));
  }

  @override
  Future<void> resetPassword(String email) async {}

  Future<void> close() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// A container whose auth gateway is [gateway] (null = Firebase-free run).
  /// The real authStateProvider wiring (incl. the identity-wipe hook into
  /// userProfileProvider / activePersonaProvider) is exercised as-is. The auth
  /// provider is created EAGERLY (like the app, where the profile screen
  /// watches it) so its stream subscription is live before tests emit.
  ProviderContainer makeContainer(_FakeAuthGateway? gateway) {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final c = ProviderContainer(
      overrides: [authGatewayProvider.overrideWithValue(gateway)],
    );
    addTearDown(c.dispose);
    if (gateway != null) addTearDown(gateway.close);
    c.read(authStateProvider);
    return c;
  }

  group('rolesFromClaims — S1.5 claim parsing', () {
    test('null / empty / role-less claims → no roles', () {
      expect(rolesFromClaims(null), isEmpty);
      expect(rolesFromClaims(const {}), isEmpty);
      expect(rolesFromClaims(const {'iss': 'firebase'}), isEmpty);
    });

    test('a single `role` string claim → that role', () {
      expect(rolesFromClaims(const {'role': 'store'}), ['store']);
    });

    test('an unknown `role` value is filtered (never locks the UI)', () {
      expect(rolesFromClaims(const {'role': 'admin'}), isEmpty);
    });

    test('a `roles` LIST claim wins over a single `role`', () {
      expect(
        rolesFromClaims(const {
          'roles': ['store', 'courier'],
          'role': 'manager',
        }),
        ['store', 'courier'],
      );
    });

    test('`roles` filters unknown/non-string entries and de-dups', () {
      expect(
        rolesFromClaims(const {
          'roles': ['store', 'admin', 7, 'store', 'worker'],
        }),
        ['store', 'worker'],
      );
    });

    test('an all-unknown `roles` list falls back to the single `role`', () {
      expect(
        rolesFromClaims(const {
          'roles': ['admin'],
          'role': 'manager',
        }),
        ['manager'],
      );
    });
  });

  group('without Firebase (gateway = null) — zero regression', () {
    test('born loaded + signed-out (nothing to wait for)', () {
      final c = makeContainer(null);
      final snap = c.read(authStateProvider);
      expect(snap.loaded, isTrue);
      expect(snap.user, isNull);
      expect(snap.roles, isEmpty);
      expect(c.read(roleSwitchLockedProvider), isFalse);
    });

    test('roleProvider mirrors the client persona pick byte-for-byte', () {
      final c = makeContainer(null);
      expect(c.read(roleProvider), isNull); // null = contractor, as today
      c.read(activePersonaProvider.notifier).state = 'store';
      expect(c.read(roleProvider), 'store');
      c.read(activePersonaProvider.notifier).state = null;
      expect(c.read(roleProvider), isNull);
    });

    test('flow methods throw the neutral `unavailable` (Hebrew-toasted)', () {
      final c = makeContainer(null);
      final notifier = c.read(authStateProvider.notifier);
      expect(
        () => notifier.sendOtp('+972501234567'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'unavailable'),
        ),
      );
      expect(
        () => notifier.assignRole(uid: 'u1', role: 'store'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'unavailable'),
        ),
      );
    });
  });

  group('_loaded guard — S1.4', () {
    test('with a gateway: not loaded until the first auth event', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      expect(c.read(authStateProvider).loaded, isFalse);

      gw.emit(null); // signed-out is a fully-resolved first event
      await pumpEventQueue();
      final snap = c.read(authStateProvider);
      expect(snap.loaded, isTrue);
      expect(snap.user, isNull);
    });

    test('signed-in event: user lands immediately, loaded only after claims',
        () async {
      final gw = _FakeAuthGateway()
        ..claims = const {'role': 'store'}
        ..claimsHold = Completer<void>();
      final c = makeContainer(gw);

      gw.emit(const AuthUser(uid: 'u1', phone: '+972501234567'));
      await pumpEventQueue();
      var snap = c.read(authStateProvider);
      expect(snap.user?.uid, 'u1', reason: 'the user must not wait on claims');
      expect(snap.loaded, isFalse, reason: 'claims still in flight');
      expect(snap.roles, isEmpty);

      gw.claimsHold!.complete();
      await pumpEventQueue();
      snap = c.read(authStateProvider);
      expect(snap.loaded, isTrue);
      expect(snap.roles, ['store']);
    });

    test('a SLOW claims fetch cannot resurrect a signed-out user (gen guard)',
        () async {
      final gw = _FakeAuthGateway()
        ..claims = const {'role': 'store'}
        ..claimsHold = Completer<void>();
      final c = makeContainer(gw);

      gw.emit(const AuthUser(uid: 'u1'));
      await pumpEventQueue();
      // Sign out BEFORE the claims for u1 resolve.
      await c.read(authStateProvider.notifier).signOut();
      await pumpEventQueue();
      // Now the stale claims arrive — they must be dropped.
      gw.claimsHold!.complete();
      await pumpEventQueue();

      final snap = c.read(authStateProvider);
      expect(snap.user, isNull, reason: 'stale claims must not resurrect');
      expect(snap.roles, isEmpty);
      expect(snap.loaded, isTrue);
    });
  });

  group('login flows — S1.1/S1.2/S1.3', () {
    test('sendOtp resolves with the verificationId (S1.1)', () async {
      final gw = _FakeAuthGateway()..nextVerificationId = 'vid-42';
      final c = makeContainer(gw);
      final vid =
          await c.read(authStateProvider.notifier).sendOtp('+972501234567');
      expect(vid, 'vid-42');
      expect(gw.otpPhones, ['+972501234567']);
    });

    test('signInWithSmsCode signs in via the auth stream (S1.2)', () async {
      final gw = _FakeAuthGateway()..claims = const {'role': 'store'};
      final c = makeContainer(gw);
      await c
          .read(authStateProvider.notifier)
          .signInWithSmsCode('vid-1', '123456');
      await pumpEventQueue();

      final snap = c.read(authStateProvider);
      expect(gw.smsConfirms, ['vid-1:123456']);
      expect(snap.user?.uid, 'u-phone');
      expect(snap.user?.phone, '+972501234567');
      expect(snap.roles, ['store']);
      expect(snap.loaded, isTrue);
    });

    test('a wrong code throws the neutral code and signs nobody in', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await expectLater(
        c.read(authStateProvider.notifier).signInWithSmsCode('vid-1', '000000'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'invalid-verification-code'),
        ),
      );
      await pumpEventQueue();
      expect(c.read(authStateProvider).user, isNull);
    });

    test('email+password fallback signs in (S1.3)', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await c
          .read(authStateProvider.notifier)
          .signInWithEmailPassword('a@b.co', 'secret');
      await pumpEventQueue();
      expect(gw.emailLogins, ['a@b.co']);
      expect(c.read(authStateProvider).user?.email, 'a@b.co');
    });
  });

  group('createUser — server-gate-auth (REAL account, not local-register)', () {
    test('createUserWithEmailPassword mints + signs in a NEW user', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await c
          .read(authStateProvider.notifier)
          .createUserWithEmailPassword('new@b.co', 'hunter2');
      await pumpEventQueue();
      expect(gw.emailCreations, ['new@b.co'],
          reason: 'a real createUser call reached the gateway');
      final snap = c.read(authStateProvider);
      expect(snap.user?.uid, 'u-new', reason: 'the new account is signed in');
      expect(snap.user?.email, 'new@b.co');
      expect(snap.signedIn, isTrue);
    });

    // The three honest error mappings: the neutral codes the seam surfaces,
    // which login_sheet's hebrewAuthError turns into honest Hebrew.
    test('email-already-in-use surfaces verbatim (→ "כבר רשום" Hebrew)',
        () async {
      final gw = _FakeAuthGateway()..failCreateCode = 'email-already-in-use';
      final c = makeContainer(gw);
      await expectLater(
        c
            .read(authStateProvider.notifier)
            .createUserWithEmailPassword('dup@b.co', 'hunter2'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'email-already-in-use'),
        ),
      );
      await pumpEventQueue();
      expect(c.read(authStateProvider).user, isNull,
          reason: 'a failed create signs nobody in');
      expect(gw.emailCreations, isEmpty);
    });

    test('weak-password surfaces verbatim (→ "סיסמה חלשה" Hebrew)', () async {
      final gw = _FakeAuthGateway()..failCreateCode = 'weak-password';
      final c = makeContainer(gw);
      await expectLater(
        c
            .read(authStateProvider.notifier)
            .createUserWithEmailPassword('w@b.co', '123'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'weak-password'),
        ),
      );
    });

    test('invalid-email surfaces verbatim', () async {
      final gw = _FakeAuthGateway()..failCreateCode = 'invalid-email';
      final c = makeContainer(gw);
      await expectLater(
        c
            .read(authStateProvider.notifier)
            .createUserWithEmailPassword('not-an-email', 'hunter2'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'invalid-email'),
        ),
      );
    });

    test('without a gateway (Firebase-free): throws the neutral `unavailable`',
        () {
      final c = makeContainer(null);
      expect(
        () => c
            .read(authStateProvider.notifier)
            .createUserWithEmailPassword('a@b.co', 'hunter2'),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'unavailable'),
        ),
      );
    });
  });

  group('role from claims — S1.5/S1.6 (persona = identity)', () {
    test('ONE claim role beats the client pick and locks the switcher',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      // The user "picked" courier client-side — the server says store-only.
      c.read(activePersonaProvider.notifier).state = 'courier';
      gw.signInAs(
        const AuthUser(uid: 'u-store'),
        withClaims: const {'role': 'store'},
      );
      await pumpEventQueue();

      expect(c.read(roleProvider), 'store', reason: 'server identity wins');
      expect(c.read(roleSwitchLockedProvider), isTrue);
    });

    test('a single contractor role speaks the persona dialect (null)',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(
        const AuthUser(uid: 'u-con'),
        withClaims: const {'role': 'contractor'},
      );
      await pumpEventQueue();
      expect(c.read(roleProvider), isNull); // null = contractor / main app
      expect(c.read(roleSwitchLockedProvider), isTrue);
    });

    test('multi-role keeps today’s picker behavior', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(
        const AuthUser(uid: 'u-multi'),
        withClaims: const {
          'roles': ['store', 'courier'],
        },
      );
      await pumpEventQueue();

      expect(c.read(authStateProvider).roles, ['store', 'courier']);
      expect(c.read(roleSwitchLockedProvider), isFalse);
      expect(c.read(roleProvider), isNull); // falls back to the client pick
      c.read(activePersonaProvider.notifier).state = 'courier';
      expect(c.read(roleProvider), 'courier');
    });

    test('a signed-in user WITHOUT role claims keeps the picker too',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'u-none'));
      await pumpEventQueue();
      expect(c.read(roleSwitchLockedProvider), isFalse);
      expect(c.read(roleProvider), isNull);
    });

    // THE ANONYMOUS VISITOR. The test directly above is the one this pair had
    // to be told apart from: a REAL signed-in account with no role claims is a
    // person mid-onboarding and still gets the picker. A stranger who has never
    // registered is not.
    //
    // The two were indistinguishable until now, and that is the whole bug. The
    // lock read `singleRole || (signedIn && !loaded)`, written when `signedIn`
    // meant "a person logged in". Since the catalog cutover `main()` signs every
    // visitor in anonymously before the first frame, so an anonymous stranger is
    // `signedIn` with `roles == []` — not single-role, therefore treated as
    // multi-role, therefore handed the persona picker including מנהל המערכת.
    test('an ANONYMOUS visitor is locked out of the picker', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'anon-1', isAnonymous: true));
      await pumpEventQueue();

      expect(c.read(authStateProvider).signedIn, isTrue,
          reason: 'the bug lives here: an anonymous guest IS signedIn');
      expect(c.read(authStateProvider).roles, isEmpty);
      expect(c.read(authStateProvider).singleRole, isFalse,
          reason: 'zero roles is not one role — the old branch fell through');
      expect(c.read(roleSwitchLockedProvider), isTrue,
          reason: 'and yet the picker must not open for a stranger');
    });

    test('anonymous stays locked across the whole claims round-trip', () async {
      // Two different reasons must both hold, or the picker flickers open for a
      // frame: mid-flight the existing `signedIn && !loaded` clause locks it,
      // and once the claims land EMPTY only the anonymity check still does.
      final gw = _FakeAuthGateway()..claimsHold = Completer<void>();
      final c = makeContainer(gw);

      gw.emit(const AuthUser(uid: 'anon-2', isAnonymous: true));
      await pumpEventQueue();
      expect(c.read(authStateProvider).loaded, isFalse);
      expect(c.read(roleSwitchLockedProvider), isTrue, reason: 'in flight');

      gw.claimsHold!.complete();
      await pumpEventQueue();
      expect(c.read(authStateProvider).loaded, isTrue);
      expect(c.read(authStateProvider).roles, isEmpty);
      expect(c.read(roleSwitchLockedProvider), isTrue,
          reason: 'settled with no roles — the frame the old lock let through');
    });

    test('signing OUT of an anonymous session restores the demo picker',
        () async {
      // Off-backend there is no anonymous user at all, so the demo/test build
      // must behave exactly as before — the picker is how a demo walks personas.
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'anon-3', isAnonymous: true));
      await pumpEventQueue();
      expect(c.read(roleSwitchLockedProvider), isTrue);

      gw.emit(null);
      await pumpEventQueue();
      expect(c.read(authStateProvider).signedIn, isFalse);
      expect(c.read(roleSwitchLockedProvider), isFalse,
          reason: 'a genuinely signed-out build keeps the picker');
    });
  });

  group('currentUidProvider — A2 (launch uid seam)', () {
    test('Firebase-free / signed-out → null (zero regression)', () {
      final c = makeContainer(null);
      expect(c.read(currentUidProvider), isNull);
    });

    test('signed-in → the auth uid, and tracks sign-out back to null',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      expect(c.read(currentUidProvider), isNull, reason: 'starts signed-out');
      gw.signInAs(const AuthUser(uid: 'u-42'));
      await pumpEventQueue();
      expect(c.read(currentUidProvider), 'u-42');
      await c.read(authStateProvider.notifier).signOut();
      await pumpEventQueue();
      expect(c.read(currentUidProvider), isNull,
          reason: 'sign-out clears the seam');
    });
  });

  group('account switch — the cache belongs to a uid, not to a device', () {
    // `_clearIdentityCache` was only reached from signOut() and deleteAccount()
    // — the two paths a person takes DELIBERATELY. The auth stream can change
    // identity without either: a different Google account, a revoked token
    // resolving elsewhere, a session restored as another uid. In all of those
    // the on-device profile and the picked persona still belonged to whoever
    // was here before, and the next person inherited them as their own — and
    // mirrored them back to `users/{uid}` on the next write.
    Future<void> signedInWithProfile(
      ProviderContainer c,
      _FakeAuthGateway gw,
      String uid,
    ) async {
      c
          .read(userProfileProvider.notifier)
          .register(name: 'מאיר', contact: '050-1234567');
      c.read(activePersonaProvider.notifier).state = 'store';
      gw.signInAs(AuthUser(uid: uid));
      await pumpEventQueue();
    }

    test('THE BUG: a DIFFERENT uid on the stream wipes the previous profile',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await signedInWithProfile(c, gw, 'uid-alice');
      expect(c.read(userProfileProvider).name, 'מאיר');

      gw.signInAs(const AuthUser(uid: 'uid-bob'));
      await pumpEventQueue();

      expect(c.read(userProfileProvider).name, isEmpty,
          reason: "bob must not inherit alice's name");
      expect(c.read(activePersonaProvider), isNull,
          reason: "nor her persona");
      expect(c.read(authStateProvider).user?.uid, 'uid-bob');
    });

    test('the TWO-STEP version is covered too: A ends, then B signs in',
        () async {
      // Without clearing on the change to null, B would arrive to a "first
      // event" — previous uid null — and inherit A's cache anyway.
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await signedInWithProfile(c, gw, 'uid-alice');

      gw.emit(null);
      await pumpEventQueue();
      expect(c.read(userProfileProvider).name, isEmpty);

      gw.signInAs(const AuthUser(uid: 'uid-bob'));
      await pumpEventQueue();
      expect(c.read(userProfileProvider).name, isEmpty);
    });

    test('the SAME uid signing in again keeps the profile', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await signedInWithProfile(c, gw, 'uid-alice');

      gw.signInAs(const AuthUser(uid: 'uid-alice'), withClaims: const {
        'role': 'store',
      });
      await pumpEventQueue();

      expect(c.read(userProfileProvider).name, 'מאיר',
          reason: 'a claims refresh is not an account switch');
    });

    test('a RESTORED session on launch is not a switch — nothing is wiped',
        () async {
      // Previous uid is null on the first event, so a relaunch keeps what the
      // person typed. Clearing here would wipe the profile on every cold start.
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      c
          .read(userProfileProvider.notifier)
          .register(name: 'מאיר', contact: '050-1234567');

      gw.signInAs(const AuthUser(uid: 'uid-alice'));
      await pumpEventQueue();

      expect(c.read(userProfileProvider).name, 'מאיר');
    });
  });

  group('logout — S1.7 (sign-out + cache clear)', () {
    test('signs out remotely AND wipes the local identity', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      // A registered local profile + a picked persona + a signed-in user.
      c
          .read(userProfileProvider.notifier)
          .register(name: 'מאיר', contact: '050-1234567');
      c.read(activePersonaProvider.notifier).state = 'store';
      gw.signInAs(
        const AuthUser(uid: 'u1'),
        withClaims: const {'role': 'store'},
      );
      await pumpEventQueue();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kUserProfileKey), isNotNull);

      await c.read(authStateProvider.notifier).signOut();
      await pumpEventQueue();

      expect(gw.signOutCalls, 1);
      final snap = c.read(authStateProvider);
      expect(snap.user, isNull);
      expect(snap.roles, isEmpty);
      expect(snap.loaded, isTrue);
      // The identity-coupled local state is gone (S1.7 ניקוי-cache).
      expect(c.read(userProfileProvider).registered, isFalse);
      expect(c.read(userProfileProvider).name, isEmpty);
      expect(c.read(activePersonaProvider), isNull);
      expect(prefs.getString(kUserProfileKey), isNull);
    });
  });

  group('account deletion — S1.8 (Apple requirement)', () {
    test('delete calls the gateway and wipes the local user data', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      c
          .read(userProfileProvider.notifier)
          .register(name: 'מאיר', contact: '050-1234567');
      gw.signInAs(const AuthUser(uid: 'u1'));
      await pumpEventQueue();

      await c.read(authStateProvider.notifier).deleteAccount();
      await pumpEventQueue();

      expect(gw.deleteCalls, 1);
      expect(c.read(authStateProvider).user, isNull);
      expect(c.read(userProfileProvider).name, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kUserProfileKey), isNull);
    });

    test('a FAILED delete (requires-recent-login) wipes NOTHING', () async {
      final gw = _FakeAuthGateway()..failDelete = true;
      final c = makeContainer(gw);
      c
          .read(userProfileProvider.notifier)
          .register(name: 'מאיר', contact: '050-1234567');
      gw.signInAs(const AuthUser(uid: 'u1'));
      await pumpEventQueue();

      await expectLater(
        c.read(authStateProvider.notifier).deleteAccount(),
        throwsA(
          isA<AuthGatewayException>()
              .having((e) => e.code, 'code', 'requires-recent-login'),
        ),
      );
      await pumpEventQueue();

      // Account still exists → the user and their local data must too.
      expect(c.read(authStateProvider).user?.uid, 'u1');
      expect(c.read(userProfileProvider).name, 'מאיר');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kUserProfileKey), isNotNull);
    });
  });

  group('setRole call-site — S1.9', () {
    test('assignRole forwards {uid, role} to the callable seam', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await c
          .read(authStateProvider.notifier)
          .assignRole(uid: 'u-target', role: 'courier');
      expect(gw.setRoleCalls, [(uid: 'u-target', role: 'courier')]);
    });
  });

  group('admin claim — the owner reviews every role request', () {
    test('isAdminFromClaims: only a literal `true` counts (rules `== true`)',
        () {
      expect(isAdminFromClaims(null), isFalse);
      expect(isAdminFromClaims(const {}), isFalse);
      expect(isAdminFromClaims(const {'admin': true}), isTrue);
      expect(isAdminFromClaims(const {'admin': 'true'}), isFalse);
      expect(isAdminFromClaims(const {'admin': 1}), isFalse);
      expect(isAdminFromClaims(const {'admin': false}), isFalse);
    });

    test('admin stays OUT of roles but lands on AuthSnapshot.isAdmin',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(
        const AuthUser(uid: 'u-owner'),
        withClaims: const {'role': 'manager', 'admin': true},
      );
      await pumpEventQueue();

      final snap = c.read(authStateProvider);
      expect(snap.roles, ['manager'], reason: 'admin is not a persona');
      expect(snap.isAdmin, isTrue);
    });

    test('a plain manager is not admin', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(
        const AuthUser(uid: 'u-mgr'),
        withClaims: const {'role': 'manager'},
      );
      await pumpEventQueue();
      expect(c.read(authStateProvider).isAdmin, isFalse);
    });

    test('reloadRole keeps isAdmin AND employerId (it used to drop them)',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(
        const AuthUser(uid: 'u-w'),
        withClaims: const {
          'role': 'worker',
          'employerId': 'c-1',
          'admin': true,
        },
      );
      await pumpEventQueue();
      expect(c.read(authStateProvider).employerId, 'c-1');

      await c.read(authStateProvider.notifier).reloadRole();
      final snap = c.read(authStateProvider);
      expect(snap.employerId, 'c-1');
      expect(snap.isAdmin, isTrue);
      expect(snap.roles, ['worker']);
    });

    test('sign-out clears isAdmin', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(
        const AuthUser(uid: 'u-owner'),
        withClaims: const {'role': 'manager', 'admin': true},
      );
      await pumpEventQueue();
      gw.emit(null);
      await pumpEventQueue();
      expect(c.read(authStateProvider).isAdmin, isFalse);
    });
  });

  group('session end — the device cart leaves with the user', () {
    // The local cart (bs.smart-cart.v1) is device-wide unless USER_DATA_SERVER
    // is on. Before this, nothing but the two "clear cart" buttons ever wiped
    // it: user A signed out, user B signed in and found A's ₪4,200 cart,
    // ready to order.
    const line = SmartCartLine(
      productKey: 'p1',
      productName: 'צינור',
      productEmoji: '🔧',
      brandName: 'ספק',
      brandPrice: 4200,
      productQty: 1,
      accessories: [],
    );

    Future<void> fillCart(ProviderContainer c) async {
      // Let the notifier finish its prefs load so the add isn't clobbered.
      c.read(smartCartProvider);
      await pumpEventQueue();
      c.read(smartCartProvider.notifier).add(line);
      c.read(cartQtysProvider.notifier).state = const {'q1': 3};
      expect(c.read(smartCartProvider), hasLength(1));
    }

    test('signOut() empties the cart + quick-qty map, and persists it',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'u-A', email: 'a@x.co'));
      await pumpEventQueue();
      await fillCart(c);

      await c.read(authStateProvider.notifier).signOut();
      await pumpEventQueue();

      expect(c.read(smartCartProvider), isEmpty);
      expect(c.read(cartQtysProvider), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      // The account wipe (#163) removes the key; an empty list is fine too.
      expect(prefs.getString('bs.smart-cart.v1'), anyOf(isNull, '[]'),
          reason: 'a relaunch must not resurrect the previous cart');
    });

    test('deleteAccount() empties the cart', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'u-A', email: 'a@x.co'));
      await pumpEventQueue();
      await fillCart(c);

      await c.read(authStateProvider.notifier).deleteAccount();
      await pumpEventQueue();
      expect(c.read(smartCartProvider), isEmpty);
    });

    test('the stream switching A → B (no explicit sign-out) empties it',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'u-A', email: 'a@x.co'));
      await pumpEventQueue();
      await fillCart(c);

      gw.emit(const AuthUser(uid: 'u-B', email: 'b@x.co'));
      await pumpEventQueue();
      expect(c.read(smartCartProvider), isEmpty);
    });

    test('an anonymous GUEST signing in keeps the cart they built', () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      gw.signInAs(const AuthUser(uid: 'anon-1', isAnonymous: true));
      await pumpEventQueue();
      await fillCart(c);

      gw.emit(const AuthUser(uid: 'u-A', email: 'a@x.co'));
      await pumpEventQueue();
      expect(c.read(smartCartProvider), hasLength(1),
          reason: 'guest → login is the same person — the cart survives');
      expect(c.read(cartQtysProvider), const {'q1': 3});
    });

    test('a restored session on launch keeps the cart (not a switch)',
        () async {
      final gw = _FakeAuthGateway();
      final c = makeContainer(gw);
      await fillCart(c);
      gw.signInAs(const AuthUser(uid: 'u-A', email: 'a@x.co'));
      await pumpEventQueue();
      expect(c.read(smartCartProvider), hasLength(1));
    });
  });
}
