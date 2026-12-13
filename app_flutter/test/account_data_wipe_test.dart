// account_data_wipe — the shared-device leak (nightly 2026-12-13, decision 4):
// after a sign-out, the next person on the same device saw the previous user's
// projects, saved cart lists and recent searches.
//
// Pins:
//   • RATCHET: every `bs.*` SharedPreferences key in lib/ is classified as
//     account data or device preference — a new unclassified key fails here;
//   • the storage wipe removes account keys (incl. `::uid` / `.username`
//     variants) and keeps device preferences;
//   • sign-out / account deletion / a stream switch away from a REAL user wipe
//     storage AND the already-loaded in-memory stores;
//   • a real user landing on a device whose data belongs to ANOTHER real user
//     (session ended while the app was closed) wipes first;
//   • a guest signing in, a restored session on launch, the same uid again and
//     a FAILED deletion wipe nothing.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:buildsmart/state/account_data_wipe.dart';
import 'package:buildsmart/state/auth_state.dart';
import 'package:buildsmart/state/cart_lists_state.dart';
import 'package:buildsmart/state/projects_engine.dart';
import 'package:buildsmart/state/recent_searches.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal hand-rolled auth seam (the auth_state_test pattern — no Firebase).
class _FakeGateway implements AuthGateway {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? current;
  bool failDelete = false;
  int signOutCalls = 0;

  void emit(AuthUser? user) {
    current = user;
    _controller.add(user);
  }

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield current;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => current;

  @override
  Future<Map<String, dynamic>> idTokenClaims({bool forceRefresh = false}) async =>
      const {};

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }

  @override
  Future<void> deleteAccount() async {
    if (failDelete) throw const AuthGatewayException('requires-recent-login');
    emit(null);
  }

  @override
  Future<String> sendOtp(String phone) async => 'vid';
  @override
  Future<void> signInWithSmsCode(String verificationId, String smsCode) async {}
  @override
  Future<void> signInWithEmailPassword(String email, String password) async {}
  @override
  Future<void> createUserWithEmailPassword(String email, String password) async {}
  @override
  Future<AuthUser?> signInWithGoogle() async => null;
  @override
  Future<void> resetPassword(String email) async {}
  @override
  Future<void> setRole({required String uid, required String role}) async {}

  Future<void> close() => _controller.close();
}

const _alice = AuthUser(uid: 'uid-alice', phone: '+972500000001');
const _bob = AuthUser(uid: 'uid-bob', phone: '+972500000002');
const _guest = AuthUser(uid: 'uid-guest', isAnonymous: true);

const _aliceProject = 'הבית של אליס';
const _aliceList = 'רשימה של אליס';
const _aliceSearch = 'צינור 110 של אליס';

/// What Alice leaves on the device: a project, a saved cart list, a recent
/// search, scoped + per-username variants — plus one DEVICE preference.
Map<String, Object> _aliceDevice() => <String, Object>{
      'bs.projects.v1': jsonEncode({
        'projects': [
          {'id': 'p-alice', 'name': _aliceProject, 'cart': <Object>[]},
        ],
        'activeId': 'p-alice',
        'seq': 9,
      }),
      'bs.cart-lists.v1': jsonEncode([
        {
          'id': 'l-1',
          'name': _aliceList,
          'items': [
            {'emoji': '🧱', 'name': 'בלוק', 'qty': 3, 'price': '₪12'},
          ],
          'createdAt': '2026-12-01T10:00:00.000',
        },
      ]),
      'bs.recent-searches.v1': <String>[_aliceSearch],
      'bs.product-favorites.v1::uid-alice': <String>['sku-1'],
      'bs.rewards.v1.alice': '{"coins":340}',
      'bs.smart-input-usage.v1.recent': <String>['טיח'],
      'bs.settings.v1': '{"theme":"dark"}', // device — must survive
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ratchet — every bs.* key is classified', () {
    // Literal keys in the sources: 'bs.<something>' in single or double quotes.
    final keyLiteral = RegExp(r'''['"](bs\.[A-Za-z0-9_.:-]+)['"]''');

    Set<String> keysInLib() {
      final found = <String>{};
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.endsWith('account_data_wipe.dart')) continue; // the lists
        for (final m in keyLiteral.allMatches(f.readAsStringSync())) {
          found.add(m.group(1)!);
        }
      }
      return found;
    }

    test('no key is left unclassified (a new store must pick a side)', () {
      final unclassified = keysInLib()
          .where((k) =>
              !kAccountDataPrefsKeys.contains(k) && !kDevicePrefsKeys.contains(k))
          .toList()
        ..sort();
      expect(unclassified, isEmpty,
          reason: 'add each key to kAccountDataPrefsKeys (wiped on sign-out) '
              'or kDevicePrefsKeys (kept) in account_data_wipe.dart');
    });

    test('the two lists are disjoint and contain no stale keys', () {
      expect(kAccountDataPrefsKeys.intersection(kDevicePrefsKeys), isEmpty);
      final inLib = keysInLib();
      final stale = {...kAccountDataPrefsKeys, ...kDevicePrefsKeys}
          .where((k) => k != kDataOwnerKey) // defined in the wipe module itself
          .where((k) => !inLib.contains(k))
          .toList();
      expect(stale, isEmpty, reason: 'listed keys that no code uses anymore');
    });

    test('a device key is never swallowed by an account-key prefix', () {
      for (final k in kDevicePrefsKeys) {
        expect(isAccountDataPrefsKey(k), isFalse, reason: k);
      }
    });
  });

  group('wipeAccountDataPrefs — storage half', () {
    test('removes account keys + their variants, keeps device keys', () async {
      SharedPreferences.setMockInitialValues({
        ..._aliceDevice(),
        'installStudioSeen': true, // not a bs.* key — untouched
      });
      final prefs = await SharedPreferences.getInstance();

      final removed = await wipeAccountDataPrefs(prefs);

      expect(
          removed,
          containsAll(<String>[
            'bs.projects.v1',
            'bs.cart-lists.v1',
            'bs.recent-searches.v1',
            'bs.product-favorites.v1::uid-alice',
            'bs.rewards.v1.alice',
            'bs.smart-input-usage.v1.recent',
          ]));
      expect(prefs.getKeys(), {'bs.settings.v1', 'installStudioSeen'});
    });
  });

  group('auth wiring — storage AND in-memory stores', () {
    late _FakeGateway gw;
    late ProviderContainer c;

    /// Alice's device, with Alice already signed in and the three reported
    /// stores LOADED into memory (as they are after she used the app).
    Future<void> aliceUsedTheApp({
      AuthUser who = _alice,
      Map<String, Object> extra = const {},
    }) async {
      SharedPreferences.setMockInitialValues({..._aliceDevice(), ...extra});
      gw = _FakeGateway()..current = who;
      c = ProviderContainer(
        overrides: [authGatewayProvider.overrideWithValue(gw)],
      );
      addTearDown(c.dispose);
      addTearDown(gw.close);
      c
        ..read(authStateProvider)
        ..listen(projectsProvider, (_, __) {})
        ..listen(cartListsProvider, (_, __) {})
        ..listen(recentSearchesProvider, (_, __) {});
      await pumpEventQueue();
      // Sanity: the leak's precondition — Alice's data is live in memory.
      expect(c.read(projectsProvider).projects.map((p) => p.name),
          contains(_aliceProject));
      expect(c.read(cartListsProvider).map((l) => l.name), [_aliceList]);
      expect(c.read(recentSearchesProvider), [_aliceSearch]);
    }

    void expectAliceGone(SharedPreferences prefs) {
      expect(c.read(projectsProvider).projects.map((p) => p.name),
          isNot(contains(_aliceProject)),
          reason: 'the next user must not see her projects');
      expect(c.read(cartListsProvider), isEmpty,
          reason: 'nor her saved cart lists');
      expect(c.read(recentSearchesProvider), isEmpty,
          reason: 'nor her recent searches');
      expect(
          prefs
              .getKeys()
              .where((k) => k != kDataOwnerKey)
              .where(isAccountDataPrefsKey),
          isEmpty,
          reason: 'and nothing of hers is left on disk for a restart');
      expect(prefs.getString(kDataOwnerKey), isNot('uid-alice'));
      expect(prefs.getString('bs.settings.v1'), '{"theme":"dark"}',
          reason: 'device preferences survive');
    }

    test('THE BUG: sign-out, then Bob signs in on the same device', () async {
      await aliceUsedTheApp();

      await c.read(authStateProvider.notifier).signOut();
      await pumpEventQueue();
      gw.emit(_bob);
      await pumpEventQueue();

      expect(gw.signOutCalls, 1);
      expect(c.read(authStateProvider).user?.uid, 'uid-bob');
      expectAliceGone(await SharedPreferences.getInstance());
    });

    test('a stream switch straight from Alice to Bob wipes too', () async {
      await aliceUsedTheApp();

      gw.emit(_bob);
      await pumpEventQueue();

      expect(c.read(authStateProvider).user?.uid, 'uid-bob');
      expectAliceGone(await SharedPreferences.getInstance());
    });

    test('account deletion wipes', () async {
      await aliceUsedTheApp();

      await c.read(authStateProvider.notifier).deleteAccount();
      await pumpEventQueue();

      expectAliceGone(await SharedPreferences.getInstance());
    });

    test('a FAILED deletion wipes nothing', () async {
      await aliceUsedTheApp();
      gw.failDelete = true;

      await expectLater(c.read(authStateProvider.notifier).deleteAccount(),
          throwsA(isA<AuthGatewayException>()));
      await pumpEventQueue();

      expect(c.read(recentSearchesProvider), [_aliceSearch]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bs.cart-lists.v1'), isNotNull);
    });

    test('a GUEST who signs in keeps what they built as a guest', () async {
      await aliceUsedTheApp(who: _guest);

      gw.emit(_alice);
      await pumpEventQueue();

      expect(c.read(recentSearchesProvider), [_aliceSearch]);
      expect(c.read(cartListsProvider).map((l) => l.name), [_aliceList]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bs.projects.v1'), isNotNull);
    });

    test('Alice\'s session ended while the app was closed: Bob still starts clean',
        () async {
      // App relaunches as the anonymous catalog guest; Alice's data is still
      // on disk and her uid is the recorded owner. No live transition from
      // Alice is ever seen — the owner check is what catches it.
      await aliceUsedTheApp(
        who: _guest,
        extra: const {kDataOwnerKey: 'uid-alice'},
      );

      gw.emit(_bob);
      await pumpEventQueue();

      expect(c.read(authStateProvider).user?.uid, 'uid-bob');
      final prefs = await SharedPreferences.getInstance();
      expect(c.read(recentSearchesProvider), isEmpty);
      expect(c.read(cartListsProvider), isEmpty);
      expect(prefs.getString('bs.projects.v1'), isNull);
      expect(prefs.getString(kDataOwnerKey), 'uid-bob',
          reason: 'Bob is now the recorded owner');
    });

    test('Alice coming back to her own device keeps her data', () async {
      await aliceUsedTheApp(
        who: _guest,
        extra: const {kDataOwnerKey: 'uid-alice'},
      );

      gw.emit(_alice);
      await pumpEventQueue();

      expect(c.read(recentSearchesProvider), [_aliceSearch]);
      expect(c.read(cartListsProvider).map((l) => l.name), [_aliceList]);
    });

    test('a restored session and the same uid again wipe nothing', () async {
      await aliceUsedTheApp(); // restored on "launch" — first event is Alice

      gw.emit(_alice); // claims refresh / same account again
      await pumpEventQueue();

      expect(c.read(recentSearchesProvider), [_aliceSearch]);
      expect(c.read(projectsProvider).projects.map((p) => p.name),
          contains(_aliceProject));
    });
  });
}
