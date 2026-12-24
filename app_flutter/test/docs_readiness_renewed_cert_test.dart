// Regression — docs-readiness gate (worker + courier).
//
// The certificates wallet only ADDS and DELETES, so a renewal is a new cert
// under the same name. The gate blocked on ANY expired record, so after the
// user uploaded the renewed certificate the board stayed locked on
// «תעודה פגה: …» until they deleted the old record by hand.
import 'package:buildsmart/state/docs_readiness.dart';
import 'package:buildsmart/state/worker_certs.dart';
import 'package:buildsmart/state/worker_forms.dart';
import 'package:flutter_test/flutter_test.dart';

Form101 _signed101(String username, int year) => Form101(
      username: username,
      year: year,
      fullName: 'רן עובד',
      idNumber: '123456789',
      phone: '0500000000',
      specialty: 'אינסטלציה',
      maritalStatus: 'רווק/ה',
      savedTs: DateTime(year),
      signature: 'data:image/png;base64,AAAA',
      declared: true,
    );

WorkerCert _cert(String username, String name, DateTime expiry, String id) =>
    WorkerCert(
      id: id,
      username: username,
      name: name,
      issuer: 'משרד העבודה',
      expiry: expiry,
      addedTs: DateTime(2020),
    );

void main() {
  final now = DateTime(2026, 6, 14);
  final past = DateTime(2026, 6, 13);
  final future = DateTime(2027, 6, 13);
  final forms = WorkerFormsState(forms: [_signed101('ran', now.year)]);

  DocsReadiness worker(List<WorkerCert> certs, {List<String> req = const []}) =>
      workerDocsReadiness(
        username: 'ran',
        forms: forms,
        certs: certs,
        now: now,
        requiredCertNames: req,
      );

  group('worker', () {
    test('expired cert + renewed cert of the same name ⇒ ready', () {
      final r = worker([
        _cert('ran', 'היתר עבודה בגובה', past, 'old'),
        _cert('ran', 'היתר עבודה בגובה', future, 'new'),
      ]);
      expect(r.missing, isEmpty);
      expect(r.ready, isTrue);
    });

    test('the renewal is matched by normalized name (spacing / case)', () {
      final r = worker(
        [
          _cert('ran', 'היתר עבודה  בגובה ', past, 'old'),
          _cert('ran', 'היתר עבודה בגובה', future, 'new'),
        ],
        req: const ['היתר עבודה בגובה'],
      );
      expect(r.ready, isTrue);
    });

    test('an expired cert with no renewal still blocks', () {
      final r = worker([_cert('ran', 'היתר עבודה בגובה', past, 'old')]);
      expect(r.ready, isFalse);
      expect(r.missing, ['תעודה פגה: היתר עבודה בגובה']);
    });

    test('a valid cert of ANOTHER type does not excuse the expired one', () {
      final r = worker([
        _cert('ran', 'היתר עבודה בגובה', past, 'old'),
        _cert('ran', 'עזרה ראשונה', future, 'other'),
      ]);
      expect(r.missing, ['תעודה פגה: היתר עבודה בגובה']);
    });

    test("another user's valid cert does not excuse it", () {
      final r = worker([
        _cert('ran', 'היתר עבודה בגובה', past, 'old'),
        _cert('omer', 'היתר עבודה בגובה', future, 'omer'),
      ]);
      expect(r.missing, ['תעודה פגה: היתר עבודה בגובה']);
    });

    test('two expired copies and no valid one — both still block', () {
      final r = worker([
        _cert('ran', 'היתר עבודה בגובה', past, 'old1'),
        _cert('ran', 'היתר עבודה בגובה', DateTime(2025), 'old2'),
      ]);
      expect(r.missing, hasLength(2));
    });

    test('a renewal that only expires soon opens the gate with a warning', () {
      final r = worker([
        _cert('ran', 'היתר עבודה בגובה', past, 'old'),
        _cert('ran', 'היתר עבודה בגובה', DateTime(2026, 6, 20), 'new'),
      ]);
      expect(r.ready, isTrue);
      expect(r.expiring, ['תעודה תפוג בקרוב: היתר עבודה בגובה']);
    });
  });

  group('courier', () {
    List<WorkerCert> presets(String skip) => [
          for (final n in const ['רישיון נהיגה', 'ביטוח רכב', 'רישיון רכב'])
            if (n != skip) _cert('dan', n, future, 'ok-$n'),
        ];

    test('expired «רישיון רכב» + renewed one ⇒ ready', () {
      final r = courierDocsReadiness(
        username: 'dan',
        certs: [
          ...presets('רישיון רכב'),
          _cert('dan', 'רישיון רכב', past, 'old'),
          _cert('dan', 'רישיון רכב', future, 'new'),
        ],
        now: now,
      );
      expect(r.missing, isEmpty);
      expect(r.ready, isTrue);
    });

    test('expired «רישיון רכב» with no renewal still blocks', () {
      final r = courierDocsReadiness(
        username: 'dan',
        certs: [
          ...presets('רישיון רכב'),
          _cert('dan', 'רישיון רכב', past, 'old'),
        ],
        now: now,
      );
      expect(r.missing, ['תעודה פגה: רישיון רכב']);
    });
  });

  // The worker-profile row and the contractor HR banner count expired certs
  // through this same predicate, so they cannot contradict the gate.
  group('certRenewed (shared with the summaries)', () {
    final old = _cert('ran', 'היתר עבודה בגובה', past, 'old');
    final fresh = _cert('ran', 'היתר עבודה בגובה', future, 'new');

    test('true only with a non-expired cert of the same user and name', () {
      expect(certRenewed(old, [old, fresh], now), isTrue);
      expect(certRenewed(old, [old], now), isFalse);
      expect(
        certRenewed(
          old,
          [old, _cert('omer', 'היתר עבודה בגובה', future, 'o')],
          now,
        ),
        isFalse,
      );
    });

    test('an employer-wide list: each worker is judged on their own certs', () {
      final omerOld = _cert('omer', 'היתר עבודה בגובה', past, 'o-old');
      final all = [old, fresh, omerOld];
      final stillExpired = all.where(
        (c) =>
            c.statusAt(now) == CertExpiryStatus.expired &&
            !certRenewed(c, all, now),
      );
      expect(stillExpired.map((c) => c.id), ['o-old']);
    });
  });
}
