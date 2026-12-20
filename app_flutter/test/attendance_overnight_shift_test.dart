// A shift that crosses midnight must be closable.
//
// The attendance ledger is keyed by the calendar date of the CLOCK-IN, and
// both the notifier and the screens looked the open shift up by TODAY's key
// only. So a worker who clocked in at 22:00 and tapped the button at 06:00:
//   • attendance screen → "אין כניסה פתוחה להיום", nothing recorded;
//   • worker board      → a brand-new "כניסה" for the new day;
// and the real shift stayed "משמרת פתוחה" forever — 0 hours in the monthly
// total and in the report sent to the contractor, and the worker vanished
// from the contractor's "נוכחים עכשיו" at 00:00 while still on site.
//
// The fix: the clock button acts on `activeAttendanceDay` — today's record,
// or a shift opened on an earlier date that is still live
// (`kOvernightShiftWindow`). It is closed under its ORIGINAL date key. An open
// day older than the window is a forgotten clock-out and is left untouched —
// never turned into an invented 15–30 hour working day.
import 'dart:convert';
import 'dart:io';

import 'package:buildsmart/screens/worker_app_screen.dart';
import 'package:buildsmart/screens/worker_attendance_screen.dart';
import 'package:buildsmart/state/courier_hr.dart'
    show courierAttendanceProvider, kCourierAttendanceKey;
import 'package:buildsmart/state/docs_readiness.dart';
import 'package:buildsmart/state/worker_attendance.dart';
import 'package:buildsmart/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

AttendanceDay _day(
  String user,
  String date, {
  DateTime? inTs,
  DateTime? outTs,
}) =>
    AttendanceDay(username: user, date: date, inTs: inTs, outTs: outTs);

/// A shift that started on the PREVIOUS date key and is [open] old now.
AttendanceDay _openSince(String user, Duration open) {
  final now = DateTime.now();
  return _day(
    user,
    attendanceDateKey(now.subtract(const Duration(days: 1))),
    inTs: now.subtract(open),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('activeAttendanceDay (pure, fixed clock)', () {
    final in2200 = DateTime(2026, 12, 20, 22);
    final night = _day('ran', '2026-12-20', inTs: in2200);

    test('before midnight the open shift is simply today', () {
      final now = DateTime(2026, 12, 20, 23, 30);
      expect(activeAttendanceDay([night], 'ran', now), same(night));
    });

    test('after midnight the shift opened yesterday is still the active one',
        () {
      final now = DateTime(2026, 12, 21, 6);
      expect(activeAttendanceDay([night], 'ran', now), same(night));
    });

    test('exactly at the window edge it still counts; a minute later it does '
        'not', () {
      final edge = in2200.add(kOvernightShiftWindow);
      expect(activeAttendanceDay([night], 'ran', edge), same(night));
      expect(
        activeAttendanceDay(
            [night], 'ran', edge.add(const Duration(minutes: 1))),
        isNull,
      );
    });

    test('a forgotten clock-out (16:00 → next morning 07:00) is NOT revived',
        () {
      final forgot =
          _day('ran', '2026-12-20', inTs: DateTime(2026, 12, 20, 16));
      expect(
        activeAttendanceDay([forgot], 'ran', DateTime(2026, 12, 21, 7)),
        isNull,
        reason: 'no invented 15-hour day — the morning tap is a new clock-in',
      );
    });

    test('a CLOSED yesterday is never the active day', () {
      final closed = _day('ran', '2026-12-20',
          inTs: in2200, outTs: DateTime(2026, 12, 20, 23, 50));
      expect(
        activeAttendanceDay([closed], 'ran', DateTime(2026, 12, 21, 6)),
        isNull,
      );
    });

    test("today's record wins over an open yesterday", () {
      final today =
          _day('ran', '2026-12-21', inTs: DateTime(2026, 12, 21, 5));
      expect(
        activeAttendanceDay([night, today], 'ran', DateTime(2026, 12, 21, 6)),
        same(today),
      );
    });

    test("another user's night shift is not mine", () {
      expect(
        activeAttendanceDay([night], 'omer', DateTime(2026, 12, 21, 6)),
        isNull,
      );
    });
  });

  group('clockedInNow — the contractor still sees the night shift', () {
    final night =
        _day('ran', '2026-12-20', inTs: DateTime(2026, 12, 20, 22));

    test('with `now`, a live shift from yesterday is on site', () {
      final now = DateTime(2026, 12, 21, 2);
      expect(clockedInNow([night], attendanceDateKey(now), now: now), [night]);
    });

    test('a stale open day (forgotten clock-out) is not "on site"', () {
      final now = DateTime(2026, 12, 21, 14);
      expect(clockedInNow([night], attendanceDateKey(now), now: now), isEmpty);
    });

    test('without `now` the definition is unchanged (today only)', () {
      expect(clockedInNow([night], '2026-12-21'), isEmpty);
      expect(clockedInNow([night], '2026-12-20'), [night]);
    });
  });

  group('notifier', () {
    Future<WorkerAttendanceNotifier> seeded(
      ProviderContainer c,
      List<AttendanceDay> days,
    ) async {
      SharedPreferences.setMockInitialValues({
        kWorkerAttendanceKey: jsonEncode([for (final d in days) d.toJson()]),
      });
      final n = c.read(workerAttendanceProvider.notifier);
      await _settle();
      return n;
    }

    test('clockOut after midnight closes the shift opened yesterday — under '
        'its own date, with the real hours', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final open = _openSince('ran', const Duration(hours: 8));
      final n = await seeded(c, [open]);

      expect(n.todayFor('ran'), isNull, reason: 'nothing under today yet');
      expect(n.clockOut('ran'), isTrue,
          reason: 'the night shift must be closable');

      final days = c.read(workerAttendanceProvider);
      expect(days.length, 1, reason: 'no second record was born');
      expect(days.single.date, open.date,
          reason: 'the hours land on the day the shift began');
      expect(days.single.worked!.inMinutes, inInclusiveRange(479, 481));
      expect(attendanceTotal(days).inMinutes, inInclusiveRange(479, 481),
          reason: 'the 8 hours reach the monthly total');
    });

    test('clockIn while the night shift is still open is a no-op (the next '
        'tap must close it, not start a second shift)', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = await seeded(
          c, [_openSince('ran', const Duration(hours: 8))]);

      expect(n.clockIn('ran'), isFalse);
      expect(c.read(workerAttendanceProvider).length, 1);
    });

    test('after closing the night shift the worker can clock in for the new '
        'day', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = await seeded(
          c, [_openSince('ran', const Duration(hours: 8))]);

      expect(n.clockOut('ran'), isTrue);
      expect(n.clockIn('ran'), isTrue);
      expect(c.read(workerAttendanceProvider).length, 2);
      expect(n.todayFor('ran')!.outTs, isNull);
    });

    test('a forgotten clock-out from yesterday is left alone: clockOut is a '
        'no-op and the morning tap is a fresh clock-in', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final stale = _openSince('ran', const Duration(hours: 15));
      final n = await seeded(c, [stale]);

      expect(n.clockOut('ran'), isFalse);
      expect(n.clockIn('ran'), isTrue);
      final old = n.dayFor('ran', stale.date)!;
      expect(old.outTs, isNull,
          reason: 'no invented 15-hour day — it stays an honest open shift');
    });

    test('the courier ledger (same notifier, own storage key) closes a night '
        'shift too', () async {
      final open = _openSince('dan', const Duration(hours: 8));
      SharedPreferences.setMockInitialValues({
        kCourierAttendanceKey: jsonEncode([open.toJson()]),
      });
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(courierAttendanceProvider.notifier);
      await _settle();

      expect(n.clockOut('dan'), isTrue);
      final days = c.read(courierAttendanceProvider);
      expect(days.single.date, open.date);
      expect(days.single.worked!.inMinutes, inInclusiveRange(479, 481));
    });

    test('PINNED product choice: an open shift up to 12h old IS the live '
        'shift (20:00 → 07:00 closes as 11h); only older ones are left open',
        () {
      final in2000 = DateTime(2026, 12, 20, 20);
      final d = _day('ran', '2026-12-20', inTs: in2000);
      expect(
        activeAttendanceDay([d], 'ran', DateTime(2026, 12, 21, 7)),
        same(d),
        reason: 'a real 20:00–07:00 night shift must be closable; the cost is '
            'that a forgotten clock-out inside the window closes the same way',
      );
    });
  });

  const workerAuth =
      '{"role":"worker","username":"ran","displayName":"רן","demo":false}';
  const geoChannel = MethodChannel('flutter.baseflow.com/geolocator');

  /// Location service "off" → `currentGeoFix` answers null at once (the
  /// honest no-coordinate path), so the clock write is reached under test.
  void noGps(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(geoChannel,
        (call) async => call.method == 'isLocationServiceEnabled' ? false : null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(geoChannel, null));
  }

  Future<ProviderContainer> pumpBoard(WidgetTester tester, Widget home) async {
    final container = ProviderContainer(
        overrides: [docsGateOverrideProvider.overrideWith((ref) => true)]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(home: home),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  testWidgets(
      'attendance screen after midnight: the card offers "יציאה" for the '
      'night shift and the tap closes it', (tester) async {
    final open = _openSince('ran', const Duration(hours: 8));
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1': workerAuth,
      kWorkerAttendanceKey: jsonEncode([open.toJson()]),
    });
    noGps(tester);
    final container = await pumpBoard(tester, const WorkerAttendanceScreen());

    expect(find.text('🔴 יציאה'), findsOneWidget,
        reason: 'the open night shift is the active one — not a new "כניסה"');
    expect(find.text('🟢 כניסה'), findsNothing);

    await tester.tap(find.text('🔴 יציאה'));
    await tester.pump(const Duration(milliseconds: 100));

    final days = container.read(workerAttendanceProvider);
    expect(days.length, 1);
    expect(days.single.date, open.date);
    expect(days.single.outTs, isNotNull, reason: 'the night shift was closed');
    expect(find.text('אין כניסה פתוחה להיום'), findsNothing);
    expect(find.textContaining('נרשמה יציאה · סה"כ היום'), findsOneWidget,
        reason: 'the toast reports the hours of the shift that was closed');
    // The shift is done; the new day is free for its own clock-in.
    expect(find.text('🟢 כניסה'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // let the toast expire
  });

  testWidgets(
      'worker board after midnight: the button is "יציאה עם מיקום" and the '
      'tap closes the night shift instead of opening a new day',
      (tester) async {
    final open = _openSince('ran', const Duration(hours: 8));
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1': workerAuth,
      kWorkerAttendanceKey: jsonEncode([open.toJson()]),
    });
    noGps(tester);
    final container = await pumpBoard(tester, const WorkerAppScreen());

    final btn = find.text('🔴 יציאה עם מיקום');
    await tester.scrollUntilVisible(btn, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(btn, findsOneWidget);
    expect(find.text('🟢 כניסה עם מיקום'), findsNothing);

    await tester.tap(btn);
    await tester.pump(const Duration(milliseconds: 100));

    final days = container.read(workerAttendanceProvider);
    expect(days.length, 1, reason: 'no new clock-in was born for today');
    expect(days.single.date, open.date);
    expect(days.single.outTs, isNotNull);
    await tester.pump(const Duration(seconds: 5)); // let the toast expire
  });

  testWidgets(
      'attendance screen at 320px (real Heebo font): a calendar day WITH a '
      'record does not overflow its cell', (tester) async {
    // The default test font (Ahem) is far wider/taller than the app font, so
    // the real font is loaded to measure what a 320px phone actually lays out.
    await tester.runAsync(() async {
      final loader = FontLoader('Heebo');
      for (final f in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
        loader.addFont(File('assets/fonts/Heebo-$f.ttf')
            .readAsBytes()
            .then((b) => ByteData.view(b.buffer)));
      }
      await loader.load();
    });
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'bs.board-auth.v1': workerAuth,
      kWorkerAttendanceKey: jsonEncode([
        AttendanceDay(
          username: 'ran',
          date: attendanceDateKey(now),
          inTs: now.subtract(const Duration(hours: 9, minutes: 59)),
          inLat: 32.08,
          inLng: 34.78,
        ).toJson(),
      ]),
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (c, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const WorkerAttendanceScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('•••'), findsOneWidget,
        reason: 'the open day is drawn in the calendar');
    expect(tester.takeException(), isNull,
        reason: 'no RenderFlex overflow in the filled calendar cell');
  });
}
