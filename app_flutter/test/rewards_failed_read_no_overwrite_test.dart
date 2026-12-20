// A FAILED server read of `rewards/{uid}` is "unknown", not "no balance".
//
// `RewardsRepository.load` used to `catch → null`, and the notifier treated
// null as "absent doc — keep the seed" and latched the load as done. So on a
// fresh / cache-cleared device with a weak signal (or any permission / proxy
// error on the read) the first `awardCoins` of the session — a courier's
// delivery, a manager approving a task — wrote `seed + delta` to the server
// over the user's real balance, and `claimedChallengeIds: []` made every
// claimed challenge claimable (and payable) again.
//
// The fix: the read THROWS on failure (via `readConfirmed`, which also
// withholds the cache-empty snapshot), the notifier does not write until one
// read succeeded, retries it on the next persist, and rebases every delta that
// ran meanwhile onto the balance it finally reads.
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show ConfirmedSnapshotSource, RemoteCollectionSource, RemoteDoc;
import 'package:buildsmart/data/repositories/rewards_repository.dart';
import 'package:buildsmart/state/rewards_state.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

/// The server holds [docs]; while [failReads] > 0 each read errors (offline /
/// permission-denied / proxy failure) and counts down.
class _FlakySource implements RemoteCollectionSource {
  _FlakySource(this.docs, {this.failReads = 0});
  final Map<String, Map<String, dynamic>> docs;
  int failReads;
  int writes = 0;

  @override
  Stream<List<RemoteDoc>> snapshots() {
    if (failReads > 0) {
      failReads--;
      return Stream.error(StateError('read failed'));
    }
    return Stream.value(
        [for (final e in docs.entries) RemoteDoc(e.key, e.value)]);
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {
    writes++;
    docs[id] = {...?docs[id], ...data};
  }

  @override
  Future<void> delete(String id) async => docs.remove(id);
  @override
  bool get isScoped => true;
}

/// A Firestore-like source: `snapshots()` serves the device cache (EMPTY on a
/// fresh device) while `confirmedSnapshots()` is the server truth.
class _CacheEmptySource extends _FlakySource
    implements ConfirmedSnapshotSource {
  _CacheEmptySource(super.docs);

  @override
  Stream<List<RemoteDoc>> snapshots() => Stream.value(const <RemoteDoc>[]);

  @override
  Stream<List<RemoteDoc>> confirmedSnapshots() => Stream.value(
      [for (final e in docs.entries) RemoteDoc(e.key, e.value)]);
}

Map<String, Map<String, dynamic>> _server() => {
      'u': {
        'coins': 1200,
        'claimedChallengeIds': ['ch3'],
      },
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('repo.load THROWS on a failed read (unknown ≠ absent)', () async {
    final repo =
        RewardsRepository(_FlakySource(_server(), failReads: 1), currentUid: 'u');
    await expectLater(repo.load('u'), throwsStateError);
    // …and the next read is the truth.
    expect((await repo.load('u'))!['coins'], 1200);
  });

  test('repo.load reads the SERVER, not a cache-empty snapshot', () async {
    final repo = RewardsRepository(_CacheEmptySource(_server()), currentUid: 'u');
    expect((await repo.load('u'))!['coins'], 1200);
  });

  test('a failed read never lets an award overwrite the server balance',
      () async {
    final src = _FlakySource(_server(), failReads: 1000);
    final n = RewardsNotifier(repo: RewardsRepository(src, currentUid: 'u'));
    addTearDown(n.dispose);
    await _settle();

    n.awardCoins(20);
    await _settle();

    expect(n.state.coins, kBuildCoinsSeed + 20,
        reason: 'the award stays live in memory');
    expect(src.writes, 0, reason: 'nothing is written on top of an unread doc');
    expect(src.docs['u']!['coins'], 1200);
    expect(src.docs['u']!['claimedChallengeIds'], ['ch3']);
  });

  test('the read is retried on the next persist and the deltas are rebased',
      () async {
    // The constructor read and the first award's retry both fail; the second
    // award's retry reaches the server.
    final src = _FlakySource(_server(), failReads: 2);
    final n = RewardsNotifier(repo: RewardsRepository(src, currentUid: 'u'));
    addTearDown(n.dispose);
    await _settle();

    n.awardCoins(20);
    await _settle();
    expect(src.writes, 0);

    n.awardCoins(5);
    await _settle();

    expect(n.state.coins, 1225, reason: '1200 stored + 20 + 5 awarded');
    expect(src.docs['u']!['coins'], 1225);
    expect(src.docs['u']!['claimedChallengeIds'], ['ch3'],
        reason: 'the claimed challenge stays claimed');
    expect(n.state.challenges.any((c) => c.id == 'ch3'), isFalse);
  });

  test('a genuinely absent doc still starts from the seed and saves', () async {
    final src = _FlakySource({});
    final n = RewardsNotifier(repo: RewardsRepository(src, currentUid: 'u'));
    addTearDown(n.dispose);
    await _settle();

    n.awardCoins(20);
    await _settle();

    expect(src.docs['u']!['coins'], kBuildCoinsSeed + 20);
  });

  test('an award made during a failed read reaches the server on its own — '
      'no second mutation needed', () {
    fakeAsync((async) {
      // Constructor read + the award's own retry fail; the 5s timer succeeds.
      final src = _FlakySource(_server(), failReads: 2);
      final n = RewardsNotifier(repo: RewardsRepository(src, currentUid: 'u'));
      async.elapse(const Duration(seconds: 1));

      n.awardCoins(20);
      async.elapse(const Duration(seconds: 1));
      expect(src.writes, 0);

      async.elapse(const Duration(seconds: 10));
      expect(n.state.coins, 1220);
      expect(src.docs['u']!['coins'], 1220);
      expect(src.docs['u']!['claimedChallengeIds'], ['ch3']);
      n.dispose();
    });
  });

  test('a wrong-typed doc is corrupt, not unknown: the seed is kept and '
      'later awards are still saved (no endless retry)', () async {
    final src = _FlakySource({
      'u': {'coins': '1200'},
    });
    final n = RewardsNotifier(repo: RewardsRepository(src, currentUid: 'u'));
    addTearDown(n.dispose);
    await _settle();

    n.awardCoins(20);
    await _settle();

    expect(src.docs['u']!['coins'], kBuildCoinsSeed + 20);
  });
}
