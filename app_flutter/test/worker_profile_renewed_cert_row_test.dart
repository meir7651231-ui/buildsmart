// Regression — the worker profile's «תיק בטיחות» row must agree with the docs
// gate: an expired cert that was renewed (a valid cert of the same name) is
// not reported as «פג תוקף».
import 'dart:convert';

import 'package:buildsmart/screens/worker_profile_screen.dart';
import 'package:buildsmart/state/worker_certs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

WorkerCert _cert(String id, DateTime expiry) => WorkerCert(
      id: id,
      username: 'ran',
      name: 'היתר עבודה בגובה',
      issuer: 'משרד העבודה',
      expiry: expiry,
      addedTs: DateTime(2020),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.now();
  final past = now.subtract(const Duration(days: 10));
  final future = now.add(const Duration(days: 300));

  Future<void> pump(WidgetTester t, List<WorkerCert> certs) async {
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1':
          '{"role":"worker","username":"ran","displayName":"רן","demo":false}',
      kWorkerCertsKey: jsonEncode([for (final c in certs) c.toJson()]),
    });
    await t.binding.setSurfaceSize(const Size(390, 2400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      const ProviderScope(child: MaterialApp(home: WorkerProfileScreen())),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
  }

  testWidgets('expired cert with no renewal ⇒ «1 פג תוקף»', (t) async {
    await pump(t, [_cert('old', past)]);
    expect(find.text('1 פג תוקף'), findsOneWidget);
  });

  testWidgets('expired cert + its renewal ⇒ «בתוקף ✓», not «פג תוקף»', (
    t,
  ) async {
    await pump(t, [_cert('old', past), _cert('new', future)]);
    expect(find.textContaining('פג תוקף'), findsNothing);
    expect(find.text('בתוקף ✓'), findsOneWidget);
  });
}
