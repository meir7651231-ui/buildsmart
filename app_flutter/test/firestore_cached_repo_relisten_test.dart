// FirestoreCachedRepo — a listener refused for the previous user (an
// anonymous guest the rules refuse) starts again when the signed-in user
// changes (anon-read fix, 29.11). Without the hook (tests, the local path)
// a repo listens once, exactly as before.

import 'dart:async';

import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each `snapshots()` call is a NEW listen (as Firestore does); `refuse` says
/// what the next listen gets: an error (refused) or documents.
class _Source implements RemoteCollectionSource {
  int listens = 0;
  bool refuse = true;
  final docs = <RemoteDoc>[const RemoteDoc('live-1', {'n': 1})];

  @override
  Stream<List<RemoteDoc>> snapshots() {
    listens++;
    final c = StreamController<List<RemoteDoc>>();
    scheduleMicrotask(() {
      if (refuse) {
        c.addError(Exception('permission-denied'));
      } else {
        c.add(docs);
      }
    });
    return c.stream;
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  bool get isScoped => false;
}

class _Repo extends FirestoreCachedRepo<String> {
  _Repo(super.source);
  @override
  String fromDoc(RemoteDoc doc) => doc.id;
  @override
  Map<String, dynamic> toDoc(String value) => {};
  @override
  String idOf(String value) => value;
  @override
  List<String> get seed => const ['seed-1'];
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  tearDown(() => FirestoreCachedRepo.userChanges = null);

  test('a guest refused, then signed in ⇒ the repo listens again and serves live data', () async {
    final users = StreamController<Object?>.broadcast();
    FirestoreCachedRepo.userChanges = () => users.stream;
    final src = _Source();
    final repo = _Repo(src)..attach();
    users.add('guest-uid'); // the current user (already listened for)
    await _settle();
    expect(src.listens, 1);
    expect(repo.cached(), ['seed-1'], reason: 'refused as a guest ⇒ the seed');

    src.refuse = false; // the real account may read
    users.add('real-uid');
    await _settle();
    await _settle();
    expect(src.listens, 2, reason: 'listened again after the sign-in');
    expect(repo.cached(), ['live-1'], reason: 'live data, no reload');
    repo.dispose();
    await users.close();
  });

  test('no hook (tests, the local path) ⇒ one listen, as before', () async {
    final src = _Source();
    final repo = _Repo(src)..attach();
    await _settle();
    src.refuse = false;
    await _settle();
    expect(src.listens, 1);
    expect(repo.cached(), ['seed-1']);
    repo.dispose();
  });

  test('dispose stops following the user', () async {
    final users = StreamController<Object?>.broadcast();
    FirestoreCachedRepo.userChanges = () => users.stream;
    final src = _Source();
    final repo = _Repo(src)..attach();
    users.add('a');
    await _settle();
    repo.dispose();
    users.add('b');
    await _settle();
    expect(src.listens, 1, reason: 'a disposed repo never listens again');
    await users.close();
  });
}
