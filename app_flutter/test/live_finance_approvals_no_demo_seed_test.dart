// #live-finance-tasks-seed — on a LIVE server build
// (`useFirebaseBackend && !kSeedFreshBackend`) the `financeApprovals` cache
// must be born EMPTY: the two demo purchase requests (`kApprovalQueue`,
// AP-201 / AP-202) must never be shown to a real signed-in user in
// «אישורי רכש», and a manager's אשר/דחה must never write a demo row into the
// real collection.
//
// NO Firebase here: a hand-rolled fake source (unscoped — the whole-collection
// listen where the base KEEPS the seed on a first-empty snapshot, which is
// exactly the path that leaked the demo rows).

import 'dart:async';

import 'package:buildsmart/data/phaseb_seeds.dart' show kApprovalQueue;
import 'package:buildsmart/data/repositories/finance_firebase.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSource implements RemoteCollectionSource {
  final _controller = StreamController<List<RemoteDoc>>.broadcast();

  /// Ids of every remote `set`, in arrival order.
  final List<String> setIds = [];

  void emit(List<RemoteDoc> docs) => _controller.add(docs);

  void fail(Object error) => _controller.addError(error);

  @override
  Stream<List<RemoteDoc>> snapshots() => _controller.stream;

  @override
  Future<void> set(String id, Map<String, dynamic> data) async =>
      setIds.add(id);

  @override
  Future<void> delete(String id) async {}

  @override
  bool get isScoped => false;

  Future<void> close() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSource approvals;

  FirebaseFinanceRepository make({bool? live, bool? seedFresh}) {
    final others = [_FakeSource(), _FakeSource(), _FakeSource()];
    final r = FirebaseFinanceRepository(
      null,
      approvalsSource: approvals,
      penaltiesSource: others[0],
      paymentTermSource: others[1],
      budgetSource: others[2],
      live: live,
      seedFresh: seedFresh,
    );
    addTearDown(() async {
      r.dispose();
      for (final s in others) {
        await s.close();
      }
    });
    return r;
  }

  setUp(() {
    approvals = _FakeSource();
    addTearDown(approvals.close);
  });

  final demoId = kApprovalQueue.first.id;

  test('premise: the demo queue really carries pending requests', () {
    expect(kApprovalQueue, isNotEmpty);
    expect(demoId, 'AP-201');
  });

  group('LIVE server — no demo purchase approvals', () {
    test('the queue is born EMPTY', () {
      final r = make(live: true, seedFresh: false);
      expect(r.approvals(), isEmpty);
    });

    test('an EMPTY first snapshot stays empty and pushes NOTHING', () async {
      final r = make(live: true, seedFresh: false)..attach();
      approvals.emit(const []);
      await Future<void>.delayed(Duration.zero);

      expect(r.approvals(), isEmpty);
      expect(approvals.setIds, isEmpty);
    });

    test('a DENIED listen (non-manager) leaves the queue empty', () async {
      final r = make(live: true, seedFresh: false)..attach();
      approvals.fail(StateError('permission-denied'));
      await Future<void>.delayed(Duration.zero);

      expect(r.approvals(), isEmpty);
    });

    test('decide(demo id) is a no-op — no demo doc reaches the server',
        () async {
      final r = make(live: true, seedFresh: false)..attach();
      approvals.emit(const []);
      await Future<void>.delayed(Duration.zero);

      r.decide(demoId, true);
      await Future<void>.delayed(Duration.zero);

      expect(r.approvals(), isEmpty);
      expect(approvals.setIds, isEmpty);
    });

    test('a REAL request from the server is shown and can be decided',
        () async {
      final r = make(live: true, seedFresh: false)..attach();
      approvals.emit([
        const RemoteDoc('AP-900', {
          'what': 'בלוקים 20',
          'amount': 1200,
          'by': 'רכש',
          'status': 'ממתין',
        }),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(r.approvals().map((a) => a.id), ['AP-900']);
      r.decide('AP-900', true);
      await Future<void>.delayed(Duration.zero);

      expect(r.approvals().single.status, 'אושר');
      expect(approvals.setIds, ['AP-900']);
    });
  });

  group('demo / dev-seed — unchanged', () {
    test('default flags (tests / demo): born with the demo queue', () {
      final r = make();
      expect(r.approvals().map((a) => a.id), kApprovalQueue.map((a) => a.id));
    });

    test('live:false keeps the demo queue', () {
      final r = make(live: false, seedFresh: false);
      expect(r.approvals().length, kApprovalQueue.length);
    });

    test('SEED_FRESH_BACKEND on a live server keeps the demo queue', () {
      final r = make(live: true, seedFresh: true);
      expect(r.approvals().length, kApprovalQueue.length);
    });
  });
}
