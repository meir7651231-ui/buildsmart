// UsersLookup.uidByPhone must match a phone regardless of how it was TYPED.
//
// The welcome flow mirrors `profile.contact` into `users/{uid}.phone` verbatim,
// and `validIsraeliMobile` accepts spaces and dashes — so `050-123 4567` is
// stored exactly like that. The lookup compared raw strings, so a manager
// typing `0501234567` in the role-assign sheet got «לא נמצא משתמש», and the
// customer-chat button fell back to "no chat account". Both sides now go
// through `normalizePhone` (digits only, local `0…` form).
import 'package:buildsmart/data/repositories/firestore_cached_repo.dart';
import 'package:buildsmart/data/repositories/users_lookup.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUsersSource implements RemoteCollectionSource {
  _FakeUsersSource(this._docs);
  final List<RemoteDoc> _docs;

  @override
  Stream<List<RemoteDoc>> snapshots() => Stream<List<RemoteDoc>>.value(_docs);

  @override
  Future<void> set(String id, Map<String, dynamic> data) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  bool get isScoped => false;
}

RemoteDoc _user(String uid, {Object? phone, String? role}) => RemoteDoc(uid, {
      if (phone != null) kUsersPhoneField: phone,
      if (role != null) kUsersRoleField: role,
    });

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  UsersLookup lookup() => UsersLookup(_FakeUsersSource([
        _user('uid-dashed', phone: '050-123 4567', role: 'store'),
        _user('uid-plain', phone: '0527654321'),
        _user('uid-intl', phone: '+972-54-1112223'),
        _user('uid-no-phone'),
        _user('uid-empty-phone', phone: ''),
        _user('uid-bad-type', phone: 501234567),
      ]));

  group('uidByPhone — separator / prefix shape does not matter', () {
    test('stored with dash+space, queried as plain digits', () async {
      expect(await lookup().uidByPhone('0501234567'), 'uid-dashed');
    });

    test('stored plain, queried with dashes and spaces', () async {
      expect(await lookup().uidByPhone('052-765 4321'), 'uid-plain');
    });

    test('stored +972, queried local — and the reverse', () async {
      expect(await lookup().uidByPhone('0541112223'), 'uid-intl');
      expect(await lookup().uidByPhone('+972501234567'), 'uid-dashed');
      expect(await lookup().uidByPhone('00972 52 765 4321'), 'uid-plain');
    });

    test('the verbatim shape still matches (no regression)', () async {
      expect(await lookup().uidByPhone('050-123 4567'), 'uid-dashed');
    });

    test('the role filter still narrows a normalized match', () async {
      expect(await lookup().uidByPhone('0501234567', role: 'store'),
          'uid-dashed');
      expect(await lookup().uidByPhone('0501234567', role: 'courier'), isNull);
    });
  });

  group('uidByPhone — never a false match', () {
    test('a different number is a miss', () async {
      expect(await lookup().uidByPhone('0501234568'), isNull);
    });

    test('a query with no digits never matches a phoneless / empty-phone user',
        () async {
      expect(await lookup().uidByPhone('---'), isNull);
      expect(await lookup().uidByPhone('   '), isNull);
      expect(await lookup().uidByPhone(''), isNull);
    });

    test('a non-string stored phone is ignored, not thrown on', () async {
      expect(await lookup().uidByPhone('0501234567'), 'uid-dashed');
      expect(await lookup().uidByPhone('501234567'), isNull);
    });
  });
}
