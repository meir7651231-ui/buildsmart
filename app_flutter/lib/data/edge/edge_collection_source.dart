// 🌉 מצב-מסונן · שלב D — מקור-אוסף (RemoteCollectionSource) מעל Firestore-REST.
//
// מחליף את `FirestoreCollectionSource` כשמצב-מסונן דלוק: כתיבות (set/delete)
// וקריאות (snapshots) עוברות דרך `fs.buildsmart-il.com` עם ה-idToken, במקום
// ה-SDK חסר-הטוקן בקו-מסונן.
//
// קריאה-חיה = **polling**: ל-REST אין long-poll כמו ל-SDK, אז מרעננים כל
// `pollInterval` (runQuery ממוקד-שדה כשיש scope — הצורה שה-Rules מתירים ללקוח;
// אחרת listDocs לאוסף-שלם). כתיבה-בלבד (roleRequests/users) עוברת בלי scope
// ו-snapshots לא-נצרך שם.

import 'dart:async';

import 'package:buildsmart/data/edge/firestore_rest.dart';
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart'
    show RemoteCollectionSource, RemoteDoc;

class EdgeRestCollectionSource implements RemoteCollectionSource {
  EdgeRestCollectionSource(
    this.collectionPath,
    this._rest, {
    this.scopeField,
    this.scopeValue,
    this.scopeOp = 'EQUAL',
    this.pollInterval = const Duration(seconds: 6),
  });

  final String collectionPath;
  final FirestoreRest _rest;

  /// שאילתה ממוקדת: `scopeField <scopeOp> scopeValue` (‏EQUAL — `contractorUid
  /// == uid`; ARRAY_CONTAINS — `participantUids` מכיל uid). null ⇒ קריאת-אוסף-
  /// מלאה (listDocs) — רק לאוספים שה-Rules מתירים.
  final String? scopeField;
  final String? scopeValue;
  final String scopeOp;
  final Duration pollInterval;

  String _path(String id) => '$collectionPath/$id';

  Future<List<RemoteDoc>> _read() async {
    final field = scopeField;
    final value = scopeValue;
    final docs = (field != null && value != null)
        ? await _rest.runQuery(collectionPath,
            field: field, value: value, op: scopeOp)
        : await _rest.listDocs(collectionPath);
    return docs
        .map((d) => RemoteDoc(d.id, d.fields))
        .toList(growable: false);
  }

  @override
  Stream<List<RemoteDoc>> snapshots() {
    // קריאה מיידית ואז polling. כשל-חולף (רשת/5xx/גוף-פגום) אחרי קריאה טובה ⇒
    // לא פולטים כלום (הצרכן שומר את התמונה האחרונה — לא מרוקנים הזמנות/צ׳אט).
    // ריק נפלט רק: (א) לפני קריאה טובה ראשונה (‏first לא נתקע · users חסום ⇒
    // ריק) · (ב) 401/403 (התנתקות/אובדן-הרשאה). בקר מפורש ולא async*: ביטול
    // נבדק שם רק ב-yield, ומסלול בלי-yield היה ממשיך לדגום אחרי ביטול.
    late final StreamController<List<RemoteDoc>> out;
    var cancelled = false;
    Future<void> poll() async {
      var hasGood = false;
      while (!cancelled) {
        // מושהה ⇒ לא דוגמים (כמו ה-backpressure של הגנרטור), רק ממתינים.
        if (!out.isPaused) {
          try {
            final docs = await _read();
            if (cancelled) return;
            hasGood = true;
            out.add(docs);
          } on Object catch (e) {
            if (cancelled) return;
            final denied = e is FirestoreRestException &&
                (e.status == 401 || e.status == 403);
            if (denied) hasGood = false;
            if (!hasGood) out.add(const <RemoteDoc>[]);
          }
        }
        // תמיד ממתינים בין דגימות — גם בכשל (אין לולאה-חמה).
        await Future<void>.delayed(pollInterval);
      }
    }

    out = StreamController<List<RemoteDoc>>(
      onListen: poll,
      onCancel: () => cancelled = true,
    );
    return out.stream;
  }

  @override
  Future<void> set(String id, Map<String, dynamic> data) =>
      _rest.setDoc(_path(id), data);

  @override
  Future<void> delete(String id) => _rest.deleteDoc(_path(id));

  // scoped ⇒ isScoped=true (ריק-סקופ = "אין דוקים אמיתי" ⇒ empty כנה, לא seed).
  @override
  bool get isScoped => scopeField != null;
}
