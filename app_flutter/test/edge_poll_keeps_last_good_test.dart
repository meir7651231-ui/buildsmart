// ratchet — #rest-poll-keep-last: כשל-חולף ב-polling של Firestore-REST לא
// מרוקן את הצרכנים (הזמנות/צ׳אט/מילון) — שומרים את התמונה הטובה האחרונה.
// ריק נפלט רק לפני קריאה טובה ראשונה, או ב-401/403 (התנתקות/אובדן-הרשאה).
import 'dart:convert';

import 'package:buildsmart/data/edge/edge_collection_source.dart';
import 'package:buildsmart/data/edge/firestore_rest.dart';
import 'package:buildsmart/data/repositories/chat_firebase.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteDoc;
import 'package:buildsmart/data/repositories/orders_firebase.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Res = ({int status, String body});
typedef _Step = _Res Function();

const _poll = Duration(milliseconds: 1);

/// גוף runQuery עם מסמך יחיד (`collection/id` + שדות מקודדים).
String _docs(String collection, String id,
        [Map<String, Object?> fields = const {}]) =>
    jsonEncode([
      {
        'document': {
          'name': 'projects/p/databases/(default)/documents/$collection/$id',
          'fields': encodeFields(fields),
        },
      },
    ]);

_Step _ok(String body) => () => (status: 200, body: body);
_Step _http(int status) => () => (status: status, body: 'err');
_Step _boom() => () => throw Exception('network down');

/// תסריט-תגובות: כל קריאה צורכת צעד; כשנגמר — הצעד האחרון חוזר לנצח.
class _Script {
  _Script(this.steps);
  final List<_Step> steps;
  int calls = 0;
  _Res next() {
    final i = calls < steps.length ? calls : steps.length - 1;
    calls++;
    return steps[i]();
  }
}

FirestoreRest _rest(_Res Function(String? body) respond) => FirestoreRest(
      projectId: 'p',
      idToken: () async => 'TOK',
      request: (method, url, headers, body) async => respond(body),
    );

EdgeRestCollectionSource _orders(_Script s, {Duration poll = _poll}) =>
    EdgeRestCollectionSource(
      'orders',
      _rest((_) => s.next()),
      scopeField: 'contractorUid',
      scopeValue: 'U',
      pollInterval: poll,
    );

List<String> _ids(List<RemoteDoc> docs) => docs.map((d) => d.id).toList();

Future<bool> _waitFor(bool Function() cond) async {
  final sw = Stopwatch()..start();
  while (!cond()) {
    if (sw.elapsed > const Duration(seconds: 3)) return false;
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  return true;
}

void main() {
  final o1 = _docs('orders', 'o1');
  final o2 = _docs('orders', 'o2');

  group('snapshots — כשל-חולף אחרי קריאה טובה לא נפלט כריק', () {
    test('טוב → חריגת-רשת → טוב: שני אירועים, שניהם לא-ריקים', () async {
      final s = _Script([_ok(o1), _boom(), _ok(o2)]);
      final events = await _orders(s).snapshots().take(2).toList();
      expect(events.map(_ids).toList(), [
        ['o1'],
        ['o2'],
      ]);
      expect(s.calls, greaterThanOrEqualTo(3)); // הכשל באמת נדגם באמצע
    });

    test('טוב → 500 → טוב: ה-500 מדולג', () async {
      final s = _Script([_ok(o1), _http(500), _ok(o2)]);
      final events = await _orders(s).snapshots().take(2).toList();
      expect(events.map(_ids).toList(), [
        ['o1'],
        ['o2'],
      ]);
    });

    test('טוב → גוף-פגום (<html>) → טוב: הגוף-הפגום מדולג', () async {
      final s = _Script([_ok(o1), _ok('<html>'), _ok(o2)]);
      final events = await _orders(s).snapshots().take(2).toList();
      expect(events.map(_ids).toList(), [
        ['o1'],
        ['o2'],
      ]);
    });

    test('ריק-אמיתי (200 בלי מסמכים) אחרי טוב ⇒ עדיין נפלט כריק', () async {
      final s = _Script([_ok(o1), _ok('[]')]);
      final events = await _orders(s).snapshots().take(2).toList();
      expect(events.map(_ids).toList(), [
        ['o1'],
        <String>[],
      ]);
    });
  });

  group('snapshots — 401/403 עדיין מנקים', () {
    for (final status in [401, 403]) {
      test('טוב → $status ⇒ האירוע השני ריק', () async {
        final s = _Script([_ok(o1), _http(status)]);
        final events = await _orders(s).snapshots().take(2).toList();
        expect(events.map(_ids).toList(), [
          ['o1'],
          <String>[],
        ]);
      });
    }

    test('אחרי 403 חוזרים לסמנטיקת קריאה-ראשונה: כשל-חולף ⇒ ריק, עד טוב',
        () async {
      final s = _Script([_ok(o1), _http(403), _boom(), _ok(o1)]);
      final events = await _orders(s).snapshots().take(4).toList();
      expect(events.map(_ids).toList(), [
        ['o1'],
        <String>[], // 403
        <String>[], // כשל-חולף בלי תמונה-טובה ⇒ ריק
        ['o1'],
      ]);
    });

    test('403 → טוב → כשל-חולף → טוב: אחרי התאוששות שוב שומרים אחרון',
        () async {
      final s = _Script([_ok(o1), _http(403), _ok(o1), _boom(), _ok(o2)]);
      final events = await _orders(s).snapshots().take(4).toList();
      expect(events.map(_ids).toList(), [
        ['o1'],
        <String>[],
        ['o1'],
        ['o2'],
      ]);
    });
  });

  group('snapshots — קריאה ראשונה שנכשלת ⇒ ריק (first לא נתקע)', () {
    final cases = <String, _Step>{
      'חריגת-רשת': _boom(),
      '500': _http(500),
      '403 (users חסום ב-Rules)': _http(403),
    };
    for (final c in cases.entries) {
      test(c.key, () async {
        final s = _Script([c.value]);
        final first = await _orders(s)
            .snapshots()
            .first
            .timeout(const Duration(seconds: 2));
        expect(first, isEmpty);
      });
    }
  });

  group('snapshots — לולאה: המתנה בכל מסלול + ביטול נקי', () {
    test('כשל מתמשך אחרי טוב ⇒ אין לולאה-חמה (ממתין pollInterval)', () async {
      final s = _Script([_ok(o1), _boom()]);
      final sub = _orders(s, poll: const Duration(milliseconds: 40))
          .snapshots()
          .listen((_) {});
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await sub.cancel();
      expect(s.calls, greaterThanOrEqualTo(2));
      expect(s.calls, lessThanOrEqualTo(8)); // ~6 צפוי; לולאה-חמה = אלפים
    });

    test('ביטול בזמן כשל מתמשך ⇒ הדגימה נעצרת (לא ממשיך ברקע)', () async {
      final s = _Script([_ok(o1), _boom()]);
      final events = <List<RemoteDoc>>[];
      final sub = _orders(s).snapshots().listen(events.add);
      expect(await _waitFor(() => s.calls >= 5), isTrue);
      await sub.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final after = s.calls;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(s.calls, after);
      expect(events.map(_ids).toList(), [
        ['o1'],
      ]);
    });
  });

  group('צרכנים — כשל-חולף לא מרוקן את המטמון', () {
    test('FirebaseOrdersRepository: טוב ואז כשלים ⇒ all() נשאר מלא', () async {
      final order = _docs('orders', 'o1', {
        'contractorId': 'קבלן',
        'siteAddress': 'אתר',
        'items': 2,
        'sum': 100,
        'stage': 'new',
        'contractorUid': 'U',
      });
      final s = _Script([_ok(order), _boom(), _http(500), _ok('<html>')]);
      final repo = FirebaseOrdersRepository(source: _orders(s))..attach();
      addTearDown(repo.dispose);

      // התמונה הטובה הראשונה מחליפה את ה-seed במסמך-השרת.
      expect(
        await _waitFor(() => repo.all().map((o) => o.id).join() == 'o1'),
        isTrue,
      );
      // שלושה סוגי-כשל (ועוד כמה גופים-פגומים) נדגמו אחריה.
      expect(await _waitFor(() => s.calls >= 6), isTrue);
      expect(repo.all().map((o) => o.id).toList(), ['o1']);
    });

    test(
        'FirebaseChatRepository: כשל בדגימת-השרשורים ⇒ השרשור וההודעות שלו '
        'נשארים', () async {
      final threads = _Script([
        _ok(_docs('chatThreads', 't1', {
          'participants': <String>[],
          'participantUids': ['U', 'V'],
          'names': 'דנה',
        })),
        _boom(),
        _http(500),
        _ok('<html>'),
      ]);
      final message = _docs('chatMessages', 'm1', {
        'threadId': 't1',
        'text': 'שלום',
        'ts': '2026-12-12T10:00:00.000Z',
        'fromRole': 'contractor',
      });
      var messageCalls = 0;
      final rest = _rest((body) {
        final q = (jsonDecode(body!) as Map)['structuredQuery'] as Map;
        final col = ((q['from'] as List).single as Map)['collectionId'];
        if (col == 'chatThreads') return threads.next();
        messageCalls++;
        return (status: 200, body: message);
      });
      final repo = FirebaseChatRepository(
        threadsSource: EdgeRestCollectionSource(
          'chatThreads',
          rest,
          scopeField: 'participantUids',
          scopeValue: 'U',
          scopeOp: 'ARRAY_CONTAINS',
          pollInterval: _poll,
        ),
        messagesSourceFor: (threadId) => EdgeRestCollectionSource(
          'chatMessages',
          rest,
          scopeField: 'threadId',
          scopeValue: threadId,
          pollInterval: _poll,
        ),
        messagesWriter: EdgeRestCollectionSource('chatMessages', rest),
      )..attach();
      addTearDown(repo.dispose);

      List<String> view() => [
            for (final t in repo.threads())
              '${t.id}:${t.messages.map((m) => m.id).join(',')}',
          ];

      // שרשור-השרת + ההודעה שלו נטענו.
      expect(await _waitFor(() => view().join('|') == 't1:m1'), isTrue);
      // דגימות-השרשורים נכשלות שוב ושוב; דגימת-ההודעות ממשיכה לרוץ.
      final seenMessages = messageCalls;
      expect(
        await _waitFor(
          () => threads.calls >= 6 && messageCalls >= seenMessages + 3,
        ),
        isTrue,
      );
      expect(view(), ['t1:m1']);
    });
  });
}
