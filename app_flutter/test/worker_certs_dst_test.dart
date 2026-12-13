// Nightly 2026-12-05 — cert-expiry window counted in CALENDAR days.
// `exp.difference(today).inDays` between two local midnights loses an hour
// across spring-forward (Israel: Fri 2026-03-27), floors 32 days to 31 and
// paints a cert amber a day early. With TZ=Asia/Jerusalem the old code fails
// the 32-day case below; `daysBetweenDst` passes in every timezone.
import 'package:buildsmart/state/worker_certs.dart';
import 'package:flutter_test/flutter_test.dart';

WorkerCert _cert(DateTime expiry) => WorkerCert(
  id: 'c1',
  username: 'ran',
  name: 'היתר עבודה בגובה',
  issuer: 'משרד העבודה',
  expiry: expiry,
  addedTs: DateTime(2026, 1, 1),
);

void main() {
  final today = DateTime(2026, 3, 1, 10, 30);

  test('32 calendar days across spring-forward → valid', () {
    expect(_cert(DateTime(2026, 4, 2)).statusAt(today), CertExpiryStatus.valid);
  });

  test('31 calendar days across spring-forward → expiringSoon', () {
    expect(
      _cert(DateTime(2026, 4, 1)).statusAt(today),
      CertExpiryStatus.expiringSoon,
    );
  });

  test('yesterday → expired · today → expiringSoon', () {
    expect(
      _cert(DateTime(2026, 2, 28)).statusAt(today),
      CertExpiryStatus.expired,
    );
    expect(
      _cert(DateTime(2026, 3, 1)).statusAt(today),
      CertExpiryStatus.expiringSoon,
    );
  });
}
