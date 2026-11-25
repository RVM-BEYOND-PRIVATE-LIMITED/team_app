// team_app #156, build plan step 19: the Punch screen (kit team.punch, a
// template pass: the kit's look and order, the real strings, data and
// handlers).
//
// What these pin:
// - the kit's order: the status card, the device notice, "Add remark" and
//   "Report GPS Issue" as rows (C08, C09), the month with "View full log"
//   as a row (C10) and its four tiles (C11 to C14), the days, today's
//   punches, the rules caption and "Refresh" last (C02, out of the app
//   bar); a pull refreshes too and waits for the answer;
// - the live clock in JetBrains Mono at the h2's size, ticking every
//   second; the status pill's meaning; the phone and geofence pills;
// - the punch button in the three looks Home's has (the orange fade with
//   the glow, the dark pill with the on-duty clock, the grey with the
//   cooldown countdown) and busy, each on a 320 x 568 phone at text x3 in
//   light and dark, inside the screen and its words inside the button;
//   the closed day (grey, disabled) and the phone that may not punch (the
//   outline pill whose press says why); a change of state pulses it;
// - the month tiles' meanings and their columns (four, two, one);
// - the day rows, the month log sheet, the device notice, the states;
// - the password form (the kit field, the fade, its check);
// - the remark dialog and the GPS sheet own their fields' controllers: what
//   was typed reaches the bloc trimmed, through their closing animations
//   (the 6dfeda0 pattern: no "used after being disposed");
// - the whole screen, the sheet and the password form at 320 x 568, text
//   x3, with the keyboard up, light and dark: nothing overflows (on duty,
//   the closed day and a phone that may not punch, scrolled to the end);
// - #156 review: the "Punch unavailable on this phone" dialog at 320 x 568
//   x3 scrolls its words and keeps "Report to HR" in view; the remark
//   dialog at x3 with the keyboard up keeps Save above it; the month log
//   sheet at x3 scrolls to its last day;
// - #156 review: the countdown is the server's wait (today.cooldown_seconds)
//   counted from when the day arrived, whatever the phone's clock says;
//   without it, never longer than three minutes from when the button
//   learned of the punch.

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/features/attendance/bloc/punch_bloc.dart';
import 'package:rvm_team_app/features/attendance/punch_button.dart';
import 'package:rvm_team_app/features/attendance/punch_screen.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockPunchBloc extends MockBloc<PunchEvent, PunchState>
    implements PunchBloc {}

/// The instant the screen's own clock reads (the live clock and the
/// month's name), so the words are the same in every run.
final _now = DateTime(2026, 11, 25, 10, 4, 5);

const _branch = AttendanceBranch(
  id: 'b1',
  name: 'Test Branch',
  latitude: 12.97,
  longitude: 77.59,
  radiusM: 200,
  configured: true,
);

const _shift = AttendanceShift(start: '09:30', end: '18:30');

const _ownPhone = AttendanceDevice(thisPhone: 'own', hasRegisteredPhone: true);

/// Five days of the month in local time (the same words in every zone).
final _days = [
  AttendanceMonthDay(
    day: '2026-11-20',
    status: 'present',
    firstIn: DateTime(2026, 11, 20, 9, 28),
    lastOut: DateTime(2026, 11, 20, 18, 34),
    workedMinutes: 546,
  ),
  AttendanceMonthDay(
    day: '2026-11-21',
    status: 'half_day',
    firstIn: DateTime(2026, 11, 21, 11, 2),
    lateMinutes: 92,
  ),
  const AttendanceMonthDay(day: '2026-11-22', status: 'week_off'),
  const AttendanceMonthDay(day: '2026-11-23', status: 'absent'),
  const AttendanceMonthDay(day: '2026-11-24', status: 'holiday'),
];

/// A loaded day. [punches] are today's; the last one sets the cooldown and
/// the latest punch-in the on-duty clock.
PunchState _day({
  bool onDuty = false,
  bool done = false,
  List<AttendancePunch> punches = const [],
  AttendanceDevice? device = _ownPhone,
  AttendanceBranch branch = _branch,
  List<AttendanceMonthDay>? days,
  bool punching = false,
  List<AttendanceRemark> remarks = const [],
  int? cooldownSeconds,
}) =>
    PunchState(
      status: LoadStatus.success,
      punching: punching,
      data: MyAttendance(
        linked: true,
        employeeName: 'Test Person',
        branch: branch,
        shift: _shift,
        device: device,
        myRemarks: remarks,
        today: PunchToday(
          day: '2026-11-25',
          punchedIn: onDuty,
          done: done,
          punches: punches,
          cooldownSeconds: cooldownSeconds,
        ),
        days: days ?? _days,
      ),
    );

/// Off duty: in five hours ago, out an hour ago (no cooldown left).
PunchState _offDuty({bool punching = false}) {
  final now = DateTime.now();
  return _day(punching: punching, punches: [
    AttendancePunch(kind: 'in', at: now.subtract(const Duration(hours: 5))),
    AttendancePunch(kind: 'out', at: now.subtract(const Duration(hours: 1))),
  ]);
}

/// On duty for 28 minutes (no cooldown left).
PunchState _onDuty() => _day(onDuty: true, punches: [
      AttendancePunch(
          kind: 'in', at: DateTime.now().subtract(const Duration(minutes: 28))),
    ]);

/// Punched in this moment: the three-minute cooldown.
PunchState _coolingDown() => _day(onDuty: true, punches: [
      AttendancePunch(kind: 'in', at: DateTime.now()),
    ]);

/// A phone registered to someone else, on duty.
PunchState _otherPhone() => _day(
      onDuty: true,
      device:
          const AttendanceDevice(thisPhone: 'other', hasRegisteredPhone: true),
      punches: [
        AttendancePunch(
            kind: 'in', at: DateTime.now().subtract(const Duration(hours: 2))),
      ],
    );

/// A phone HR has reset ('revoked'), off duty.
PunchState _revokedPhone() => _day(
      device: const AttendanceDevice(
          thisPhone: 'revoked', hasRegisteredPhone: true),
    );

/// What the punch button paints and whether it can be pressed: the fade's
/// opacity, its flat fill, its glow, its edge.
({
  double fade,
  Color flat,
  List<BoxShadow> glow,
  bool enabled,
  BorderSide? edge
}) _look(WidgetTester tester) {
  final under = find.byType(PunchButton);
  final decorations = tester
      .widgetList<AnimatedContainer>(
          find.descendant(of: under, matching: find.byType(AnimatedContainer)))
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .toList();
  final button = tester.widget<FilledButton>(
      find.descendant(of: under, matching: find.byType(FilledButton)));
  return (
    fade: tester
        .widget<AnimatedOpacity>(
            find.descendant(of: under, matching: find.byType(AnimatedOpacity)))
        .opacity,
    flat: decorations.map((d) => d.color).whereType<Color>().single,
    glow:
        decorations.map((d) => d.boxShadow).whereType<List<BoxShadow>>().single,
    enabled: button.onPressed != null,
    // The outline's edge, drawn over the fill as a stadium's side.
    edge: tester
        .widgetList<DecoratedBox>(
            find.descendant(of: under, matching: find.byType(DecoratedBox)))
        .map((b) => b.decoration)
        .whereType<ShapeDecoration>()
        .map((d) => (d.shape as StadiumBorder).side)
        .firstOrNull,
  );
}

/// The colour [label]'s words are drawn in.
Color _wordsColour(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style!.color!;

TeamPillTone _pillTone(WidgetTester tester, String label) => tester
    .widget<TeamPill>(
        find.ancestor(of: find.text(label), matching: find.byType(TeamPill)))
    .tone;

void main() {
  late _MockPunchBloc bloc;

  setUpAll(() => registerFallbackValue(const PunchRefreshed()));

  setUp(() async {
    await getIt.reset();
    bloc = _MockPunchBloc();
    when(() => bloc.state).thenReturn(_offDuty());
    getIt.registerFactory<PunchBloc>(() => bloc);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    PunchState state, {
    bool dark = false,
    Size size = const Size(390, 3000),
    double text = 1,
    double keyboard = 0,
    bool reduced = false,
    DateTime Function()? clock,
  }) async {
    // A fresh screen: BlocBuilder keeps the state it last saw from the
    // bloc's stream, so a new state is shown on a new tree.
    await tester.pumpWidget(const SizedBox());
    when(() => bloc.state).thenReturn(state);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: child!,
      ),
      home: PunchScreen(clock: clock ?? () => _now),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Scrolls the page to its end, checking for an exception (an overflow)
  /// at every step, and that the end was reached.
  Future<void> scrollThrough(WidgetTester tester) async {
    final page = find.byType(Scrollable).first;
    ScrollPosition position() => tester.state<ScrollableState>(page).position;
    for (var i = 0; i < 200 && position().extentAfter > 0; i++) {
      await tester.drag(page, const Offset(0, -150), warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(position().extentAfter, 0, reason: 'the end of the page');
  }

  /// The remark the screen sent, if exactly one.
  Matcher remark(String text) =>
      isA<PunchRemarkRequested>().having((e) => e.remarks, 'remarks', text);

  // ── the page ────────────────────────────────────────────────────────────

  group('the page', () {
    testWidgets('the kit order; Refresh left the app bar for the end',
        (tester) async {
      await pump(tester, _offDuty());
      expect(tester.takeException(), isNull);
      expect(find.text('Attendance & Punch'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      // C02 is no longer an icon on the app bar: the back arrow is its only
      // button.
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(Icons.refresh_rounded)),
          findsNothing);
      expect(find.byTooltip('Refresh'), findsNothing);

      final order = [
        find.text('10:04:05'),
        find.text('Not punched in'),
        find.text('Punch In Now'),
        find.text('Verified Phone'),
        find.text('Device Security Status'),
        find.text('Add remark'),
        find.text('Report GPS Issue'),
        find.text('November 2026'),
        find.text('Monthly Attendance Overview'),
        find.text('View full log'),
        find.text('PRESENT'),
        find.text('Tue, 24 Nov'),
        find.text('Today\'s punches'),
        find.textContaining('Attendance is verified'),
        find.text('Refresh'),
      ];
      for (var i = 0; i < order.length; i++) {
        expect(order[i], findsOneWidget, reason: '${order[i]}');
        if (i > 0) {
          expect(tester.getRect(order[i]).top,
              greaterThan(tester.getRect(order[i - 1]).top),
              reason: '${order[i]} after ${order[i - 1]}');
        }
      }
      // C08 and C09 are rows of one card; C10 is a row.
      expect(
          find.ancestor(
              of: find.text('Add remark'), matching: find.byType(TeamListCard)),
          findsOneWidget);
      expect(
          find.ancestor(
              of: find.text('Report GPS Issue'),
              matching: find.byType(TeamListCard)),
          findsOneWidget);
      expect(
          find.ancestor(
              of: find.text('View full log'),
              matching: find.byType(TeamListRow)),
          findsOneWidget);
      // C02: the outline pill.
      expect(
          find.ancestor(
              of: find.text('Refresh'),
              matching: find.byType(TeamOutlineButton)),
          findsOneWidget);
    });

    testWidgets('Refresh at the end reloads the day', (tester) async {
      await pump(tester, _offDuty(), size: const Size(390, 844));
      await tester.scrollUntilVisible(find.text('Refresh'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Refresh'));
      await tester.pump();
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      verify(() => bloc.add(any(that: isA<PunchRefreshed>()))).called(1);
    });

    testWidgets('a pull reloads the day and waits for its answer',
        (tester) async {
      final states = StreamController<PunchState>();
      addTearDown(states.close);
      final day = _offDuty();
      whenListen(bloc, states.stream, initialState: day);
      await pump(tester, day, size: const Size(390, 844));

      await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      verify(() => bloc.add(any(that: isA<PunchRefreshed>()))).called(1);
      // Still waiting: the day is on its way (the bloc keeps the day it
      // has while it loads, so the page stays).
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      states.add(day.copyWith(status: LoadStatus.loading));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      states.add(day);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the states: blocks while loading, the error, the empty ones',
        (tester) async {
      await pump(tester, const PunchState());
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await pump(
          tester,
          const PunchState(
              status: LoadStatus.failure,
              failure: UnknownFailure('Could not reach the server.')));
      expect(find.text('Could not reach the server.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      verify(() => bloc.add(any(that: isA<PunchRefreshed>()))).called(1);

      await pump(tester, const PunchState(status: LoadStatus.success));
      expect(find.text('Nothing to show.'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);

      await pump(
          tester,
          const PunchState(
              status: LoadStatus.success, data: MyAttendance(linked: false)));
      expect(find.text('Your login is not linked to an employee record yet.'),
          findsOneWidget);
      await tester.tap(find.text('Refresh'));
      verify(() => bloc.add(any(that: isA<PunchRefreshed>()))).called(1);
      expect(tester.takeException(), isNull);
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      final name = dark ? 'dark' : 'light';
      for (final (what, state, words) in [
        ('on duty', _onDuty, 'Punch Out Now'),
        ('the closed day', () => _day(done: true), 'Punched out for today'),
        ('a phone that may not punch', _otherPhone, 'Punch unavailable'),
      ]) {
        testWidgets(
            '$name, $what: 320 x 568 at text x3 with the keyboard up: '
            'nothing overflows to the end', (tester) async {
          await pump(tester, state(),
              dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
          expect(tester.takeException(), isNull);
          expect(find.text(words), findsOneWidget);
          // The app bar's words on the shell.
          expectReads(tester, find.text('Attendance & Punch'),
              roles: [p.onShell], background: p.shell, min: 4.5);
          await scrollThrough(tester);
          // The end of the page, on the screen.
          expect(find.text('Refresh'), findsOneWidget);
          final refresh = tester.getRect(find.text('Refresh'));
          expect(refresh.left, greaterThanOrEqualTo(0));
          expect(refresh.right, lessThanOrEqualTo(320));
          expect(refresh.top, greaterThanOrEqualTo(0));
          expect(refresh.bottom, lessThanOrEqualTo(568));
        });
      }
    }
  });

  // ── the status card ─────────────────────────────────────────────────────

  group('the status card', () {
    testWidgets('the live clock: JetBrains Mono at the h2 size, every second',
        (tester) async {
      var now = _now;
      await pump(tester, _offDuty(), clock: () => now);
      final clock = tester.widget<Text>(find.text('10:04:05')).style!;
      expect(clock.fontFamily, RvmType.monoFamily);
      expect(clock.fontSize, RvmType.h2.fontSize);
      expect(clock.fontWeight, FontWeight.w700);
      expect(find.text('IST · SERVER SYNCED'), findsOneWidget);

      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('10:04:06'), findsOneWidget);
      expect(find.text('10:04:05'), findsNothing);
    });

    testWidgets('the status pill means what it says', (tester) async {
      await pump(tester, _day());
      expect(_pillTone(tester, 'Awaiting Clock-In'), TeamPillTone.warning);
      expect(find.text('Not punched in'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Not punched in')).style!.fontSize,
          RvmType.h2.fontSize);

      await pump(tester, _onDuty());
      expect(_pillTone(tester, 'Clocked In'), TeamPillTone.success);
      expect(find.text('Punched in'), findsWidgets);

      await pump(tester, _day(done: true));
      expect(_pillTone(tester, 'Clocked Out'), TeamPillTone.neutral);
      expect(find.text('Done for today'), findsOneWidget);
      expect(find.text('Shift: 09:30 – 18:30 · Test Branch'), findsOneWidget);
    });

    testWidgets('the phone and geofence statuses are kit pills',
        (tester) async {
      await pump(tester, _offDuty());
      expect(_pillTone(tester, 'Verified Phone'), TeamPillTone.neutral);
      expect(_pillTone(tester, 'Office geofence active'), TeamPillTone.neutral);

      await pump(
          tester,
          _day(
            device: const AttendanceDevice(
                thisPhone: 'unknown', hasRegisteredPhone: false),
            branch: const AttendanceBranch(id: 'b1', name: 'Test Branch'),
          ));
      expect(
          _pillTone(tester, 'Phone will be registered'), TeamPillTone.neutral);
      expect(_pillTone(tester, 'Geofence not set up'), TeamPillTone.warning);

      await pump(tester, _otherPhone());
      expect(_pillTone(tester, 'Phone not verified'), TeamPillTone.danger);
    });

    testWidgets('the device notice: grey information, crimson when not yours',
        (tester) async {
      await pump(tester, _offDuty());
      TeamNotice notice() => tester.widget<TeamNotice>(find.ancestor(
          of: find.text('Device Security Status'),
          matching: find.byType(TeamNotice)));
      expect(notice().tone, TeamPillTone.info);

      await pump(tester, _otherPhone());
      expect(notice().tone, TeamPillTone.danger);
      expect(
          find.text(
              'This phone is not the one registered to you. Ask HR to reset it before you punch.'),
          findsOneWidget);
    });
  });

  // ── the punch button ────────────────────────────────────────────────────

  group('the punch button', () {
    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      final name = dark ? 'dark' : 'light';

      /// The button on a 320 x 568 phone at text x3: inside the screen, at
      /// least 48 high, its words inside it.
      Future<void> pumpSmall(WidgetTester tester, PunchState state,
          {required String words}) async {
        await pump(tester, state,
            dark: dark, size: const Size(320, 568), text: 3);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byType(PunchButton));
        await tester.pump();
        final button = tester.getRect(find.byType(PunchButton));
        expect(button.left, greaterThanOrEqualTo(0));
        expect(button.right, lessThanOrEqualTo(320));
        expect(button.height, greaterThanOrEqualTo(48));
        expect(button.top, greaterThanOrEqualTo(0));
        expect(button.bottom, lessThanOrEqualTo(568));
        final label = tester.getRect(find.textContaining(words));
        expect(label.left, greaterThanOrEqualTo(button.left), reason: words);
        expect(label.right, lessThanOrEqualTo(button.right), reason: words);
      }

      testWidgets(
          '$name, 320 px, text x3: punch in is the orange fade '
          'with the glow', (tester) async {
        await pumpSmall(tester, _offDuty(), words: 'Punch In Now');
        final look = _look(tester);
        expect(look.fade, 1);
        expect(look.flat, p.primaryFrom);
        expect(look.glow, RvmShadow.glowPrimary);
        expect(look.enabled, isTrue);
        expect(look.edge, isNull);
        expect(_wordsColour(tester, 'Punch In Now'), p.onPrimary);

        await tester.tap(find.text('Punch In Now'));
        await tester.pump();
        verify(() => bloc.add(any(
            that: isA<PunchRequested>()
                .having((e) => e.kind, 'kind', 'in')))).called(1);
      });

      testWidgets(
          '$name, 320 px, text x3: on duty is the dark pill with '
          'the live clock', (tester) async {
        await pumpSmall(tester, _onDuty(), words: 'Punch Out Now');
        final look = _look(tester);
        expect(look.fade, 0);
        expect(look.flat, p.inverse);
        expect(look.glow, isEmpty);
        expect(look.enabled, isTrue);
        expect(_wordsColour(tester, 'Punch Out Now'), p.onInverse);
        // The on-duty clock is its own text beside the words.
        expect(find.text('28:00'), findsOneWidget);

        await tester.tap(find.text('Punch Out Now'));
        await tester.pump();
        verify(() => bloc.add(any(
            that: isA<PunchRequested>()
                .having((e) => e.kind, 'kind', 'out')))).called(1);
      });

      testWidgets(
          '$name, 320 px, text x3: the cooldown is the grey with '
          'its countdown', (tester) async {
        await pumpSmall(tester, _coolingDown(), words: 'Punch Out in');
        final look = _look(tester);
        expect(look.fade, 0);
        expect(look.flat, p.surface2);
        expect(look.glow, isEmpty);
        expect(look.enabled, isFalse);
        expect(find.textContaining('Punch Out in 2:5'), findsOneWidget);
        expect(
            tester
                .widget<Text>(find.textContaining('Punch Out in'))
                .style!
                .color,
            p.textMuted);
      });

      testWidgets('$name: busy is the spinner and cannot be pressed',
          (tester) async {
        await pump(tester, _offDuty(punching: true), dark: dark);
        expect(_look(tester).enabled, isFalse);
        expect(
            find.descendant(
                of: find.byType(PunchButton),
                matching: find.byType(CircularProgressIndicator)),
            findsOneWidget);
        expect(find.text('Punch In Now'), findsNothing);
      });

      testWidgets('$name: a closed day is the grey disabled pill',
          (tester) async {
        await pump(tester, _day(done: true), dark: dark);
        expect(find.text('Punched out for today'), findsOneWidget);
        final look = _look(tester);
        expect(look.flat, p.surface2);
        expect(look.fade, 0);
        expect(look.glow, isEmpty);
        expect(look.enabled, isFalse);
        expect(_wordsColour(tester, 'Punched out for today'), p.textMuted);
      });

      testWidgets(
          '$name: a phone that may not punch is the outline pill; '
          'a press says why and leads to HR', (tester) async {
        await pump(tester, _otherPhone(), dark: dark);
        expect(find.text('Punch unavailable'), findsOneWidget);
        final look = _look(tester);
        expect(look.flat, p.surface);
        expect(look.edge?.color, p.border);
        expect(look.fade, 0);
        expect(look.glow, isEmpty);
        expect(look.enabled, isTrue);
        expect(_wordsColour(tester, 'Punch unavailable'), p.text);
        // No on-duty clock while it cannot punch.
        expect(find.text('·'), findsNothing);
        // The reason and C07 under it.
        expect(
            find.text(
                'This phone is registered to another employee. Each person punches from their own phone.'),
            findsOneWidget);
        expect(
            find.ancestor(
                of: find.text('Report this phone to HR'),
                matching: find.byType(TeamTextButton)),
            findsOneWidget);

        await tester.tap(find.text('Punch unavailable'));
        await tester.pumpAndSettle();
        verifyNever(() => bloc.add(any(that: isA<PunchRequested>())));
        expect(find.text('Punch unavailable on this phone'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Punch unavailable on this phone'), findsNothing);

        await tester.tap(find.text('Punch unavailable'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Report to HR'));
        await tester.pumpAndSettle();
        expect(find.text('Punch unavailable on this phone'), findsNothing);
        expect(find.text('Report GPS or Device Issue'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Report this phone to HR'));
        await tester.pumpAndSettle();
        expect(find.text('Report GPS or Device Issue'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      for (final (what, state, reason) in [
        (
          'another employee\'s phone',
          _otherPhone,
          'This phone is registered to another employee. Each person punches from their own phone.',
        ),
        (
          'a phone HR has reset',
          _revokedPhone,
          'HR has reset this phone. Punch from your new phone, or ask HR to reset it again.',
        ),
      ]) {
        testWidgets(
            '$name, $what, 320 x 568 at text x3: "Punch unavailable on '
            'this phone" scrolls its words and keeps Report to HR in view',
            (tester) async {
          await pump(tester, state(),
              dark: dark, size: const Size(320, 568), text: 3);
          await tester.ensureVisible(find.text('Punch unavailable'));
          await tester.pump();
          await tester.tap(find.text('Punch unavailable'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          verifyNever(() => bloc.add(any(that: isA<PunchRequested>())));

          final dialog = find.byType(AlertDialog);
          expect(dialog, findsOneWidget);
          final box = tester.getRect(dialog);
          expect(box.top, greaterThanOrEqualTo(0));
          expect(box.bottom, lessThanOrEqualTo(568));
          expect(box.right, lessThanOrEqualTo(320));
          // The title and the reason scroll into view, one after the other.
          for (final words in ['Punch unavailable on this phone', reason]) {
            final found =
                find.descendant(of: dialog, matching: find.text(words));
            await tester.ensureVisible(found);
            await tester.pump();
            expect(tester.takeException(), isNull);
            final at = tester.getRect(found);
            expect(at.top, greaterThanOrEqualTo(box.top), reason: words);
            expect(at.top, lessThan(box.bottom), reason: words);
          }
          // Report to HR stays inside the screen, 48 high, and answers.
          final report =
              find.descendant(of: dialog, matching: find.text('Report to HR'));
          final button = tester.getRect(
              find.ancestor(of: report, matching: find.byType(TeamDarkButton)));
          expect(button.top, greaterThanOrEqualTo(0));
          expect(button.bottom, lessThanOrEqualTo(568));
          expect(button.right, lessThanOrEqualTo(320));
          expect(button.height, greaterThanOrEqualTo(48));
          await tester.tap(report);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Punch unavailable on this phone'), findsNothing);
          expect(find.text('Report GPS or Device Issue'), findsOneWidget);
        });
      }
    }

    testWidgets('the countdown and the on-duty clock follow the real clock',
        (tester) async {
      // Both read the wall clock (the punch times are the server's), so a
      // real second is waited for here.
      await pump(tester, _coolingDown());
      String label() =>
          tester.widget<Text>(find.textContaining('Punch Out in')).data!;
      final before = label();
      expect(before, startsWith('Punch Out in 2:5'));
      final clockBefore = tester
          .widgetList<Text>(find.descendant(
              of: find.byType(PunchButton), matching: find.byType(Text)))
          .last
          .data;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1100)));
      await tester.pump(const Duration(seconds: 1));
      expect(label(), isNot(before));
      expect(label(), startsWith('Punch Out in 2:5'));
      final clockAfter = tester
          .widgetList<Text>(find.descendant(
              of: find.byType(PunchButton), matching: find.byType(Text)))
          .last
          .data;
      expect(clockAfter, isNot(clockBefore));
    });

    testWidgets('a change of state pulses it; reduce motion does not',
        (tester) async {
      double pulse() => tester
          .widget<ScaleTransition>(find
              .descendant(
                  of: find.byType(PunchButton),
                  matching: find.byType(ScaleTransition))
              .first)
          .scale
          .value;

      for (final reduced in [false, true]) {
        final states = StreamController<PunchState>();
        addTearDown(states.close);
        whenListen(bloc, states.stream, initialState: _offDuty());
        await pump(tester, _offDuty(), reduced: reduced);
        expect(pulse(), 1);
        final punched = _coolingDown();
        when(() => bloc.state).thenReturn(punched);
        states.add(punched);
        // The stream's answer lands on one frame and is built on the next.
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        if (reduced) {
          expect(pulse(), 1);
          expect(_look(tester).fade, 0);
        } else {
          expect(pulse(), greaterThan(1));
        }
        await tester.pump(const Duration(seconds: 1));
        expect(pulse(), 1);
        expect(find.textContaining('Punch Out in'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  // ── the cooldown ────────────────────────────────────────────────────────

  group('the cooldown is the server\'s wait (#156 review)', () {
    /// On duty from a punch-in the server stamped [inAt], with the wait it
    /// reported ([cooldownSeconds], or none).
    PunchState inAt(DateTime inAt, {int? cooldownSeconds}) => _day(
          onDuty: true,
          cooldownSeconds: cooldownSeconds,
          punches: [AttendancePunch(kind: 'in', at: inAt)],
        );

    String label(WidgetTester tester) => tester
        .widget<Text>(find.textContaining(RegExp(r'^Punch Out in ')))
        .data!;

    testWidgets(
        'a phone ten minutes behind the server: ready when the server '
        'says so, and its wait only', (tester) async {
      // The server stamped the punch-in ten minutes "ahead" of this phone.
      final ahead = DateTime.now().add(const Duration(minutes: 10));
      await pump(tester, inAt(ahead, cooldownSeconds: 0));
      expect(find.text('Punch Out Now'), findsOneWidget);
      expect(_look(tester).enabled, isTrue);
      await tester.tap(find.text('Punch Out Now'));
      await tester.pump();
      verify(() => bloc.add(any(
          that: isA<PunchRequested>()
              .having((e) => e.kind, 'kind', 'out')))).called(1);

      // Ninety seconds to go by the server: ninety, not thirteen minutes.
      await pump(tester, inAt(ahead, cooldownSeconds: 90));
      expect(label(tester), matches(r'^Punch Out in 1:(29|30)$'));
      expect(_look(tester).enabled, isFalse);
    });

    testWidgets('a phone ahead of the server: still the server\'s whole wait',
        (tester) async {
      // By this phone's clock the punch is ten minutes old.
      await pump(
          tester,
          inAt(DateTime.now().subtract(const Duration(minutes: 10)),
              cooldownSeconds: 120));
      expect(label(tester), matches(r'^Punch Out in (1:59|2:00)$'));
      expect(_look(tester).enabled, isFalse);
    });

    testWidgets(
        'the server\'s wait counts down on the real clock and ends ready',
        (tester) async {
      await pump(tester, inAt(DateTime.now(), cooldownSeconds: 2));
      expect(label(tester), matches(r'^Punch Out in 0:0[12]$'));
      expect(_look(tester).enabled, isFalse);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2100)));
      await tester.pump(const Duration(seconds: 1));
      // Ready, though by this phone's clock the punch is two seconds old.
      expect(find.text('Punch Out Now'), findsOneWidget);
      expect(_look(tester).enabled, isTrue);
    });

    testWidgets('a new wait from the server restarts the countdown',
        (tester) async {
      final states = StreamController<PunchState>();
      addTearDown(states.close);
      final at = DateTime.now().subtract(const Duration(minutes: 10));
      final first = inAt(at, cooldownSeconds: 0);
      whenListen(bloc, states.stream, initialState: first);
      await pump(tester, first);
      expect(find.text('Punch Out Now'), findsOneWidget);
      // A second passes before the next answer arrives.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1100)));
      final next = inAt(at, cooldownSeconds: 150);
      when(() => bloc.state).thenReturn(next);
      states.add(next);
      await tester.pump();
      await tester.pump();
      // Counted from this answer, not from the first one.
      expect(label(tester), matches(r'^Punch Out in 2:(29|30)$'));
      expect(_look(tester).enabled, isFalse);
    });

    testWidgets(
        'no wait from the server: never more than three minutes, '
        'whatever the phone\'s clock says', (tester) async {
      // A phone ten minutes behind: by its clock 13 minutes to go.
      await pump(tester, inAt(DateTime.now().add(const Duration(minutes: 10))));
      expect(label(tester), 'Punch Out in 2:59');
      expect(_look(tester).enabled, isFalse);
    });

    testWidgets('Home\'s button takes the server\'s wait too', (tester) async {
      final ahead = DateTime.now().add(const Duration(minutes: 10));
      Future<void> host(Duration? left) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(MaterialApp(
          theme: RvmTheme.light(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: HomePunchButton(
                  onDuty: true,
                  busy: false,
                  lastPunchAt: ahead,
                  onDutySince: ahead,
                  cooldownLeft: left,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ));
        await tester.pump();
      }

      await host(Duration.zero);
      expect(find.text('Punch Out'), findsOneWidget);
      await host(const Duration(seconds: 90));
      expect(label(tester), matches(r'^Punch Out in 1:(29|30)$'));
      await host(null);
      expect(label(tester), 'Punch Out in 2:59');
      expect(tester.takeException(), isNull);
    });
  });

  // ── the month ───────────────────────────────────────────────────────────

  group('the month', () {
    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the four tiles and their meanings', (tester) async {
        await pump(tester, _offDuty(), dark: dark);
        // label: (count, fill, number, edge)
        final tiles = {
          'PRESENT': ('1', p.accentTint, p.text, null),
          'HALF-DAY': ('1', p.bg, p.text, p.accent),
          'ABSENT': ('1', p.dangerTint, p.danger, null),
          'OFF-DAYS': ('2', p.surface, p.text, null),
        };
        for (final MapEntry(key: label, value: (count, fill, number, edge))
            in tiles.entries) {
          final tile = find.ancestor(
              of: find.text(label), matching: find.byType(TeamMetricTile));
          expect(tile, findsOneWidget, reason: label);
          final material = tester.widget<Material>(
              find.descendant(of: tile, matching: find.byType(Material)).first);
          expect(material.color, fill, reason: label);
          final side = (material.shape! as RoundedRectangleBorder).side;
          expect(side.style == BorderStyle.none ? null : side.color, edge,
              reason: label);
          final value = tester
              .widget<Text>(
                  find.descendant(of: tile, matching: find.byType(Text)).first)
              .textSpan!;
          expect(value.toPlainText(), count, reason: label);
          expect(value.style!.color, number, reason: label);
          expect(value.style!.fontFamily, RvmType.displayFamily);
          expect(contrast(number, fill), greaterThanOrEqualTo(4.5),
              reason: label);
          expect(contrast(_wordsColour(tester, label), fill),
              greaterThanOrEqualTo(4.5),
              reason: label);
        }
      });
    }

    testWidgets('the tiles: four across when they fit, two by two, then one',
        (tester) async {
      List<double> tops() => [
            for (final label in ['PRESENT', 'HALF-DAY', 'ABSENT', 'OFF-DAYS'])
              tester
                  .getRect(find.ancestor(
                      of: find.text(label),
                      matching: find.byType(TeamMetricTile)))
                  .top,
          ];

      await pump(tester, _offDuty(), size: const Size(1280, 3000));
      expect(tops().toSet(), hasLength(1));

      await pump(tester, _offDuty(), size: const Size(390, 3000));
      final two = tops();
      expect(two[0], two[1]);
      expect(two[2], two[3]);
      expect(two[2], greaterThan(two[0]));

      await pump(tester, _offDuty(), size: const Size(320, 6000), text: 3);
      expect(tester.takeException(), isNull);
      final one = tops();
      for (var i = 1; i < one.length; i++) {
        expect(one[i], greaterThan(one[i - 1]));
      }
    });

    testWidgets('the days as kit rows: the times in mono, the pills',
        (tester) async {
      await pump(tester, _offDuty());
      // The latest day first.
      expect(tester.getRect(find.text('Tue, 24 Nov')).top,
          lessThan(tester.getRect(find.text('Fri, 20 Nov')).top));
      final times = find.text('9:28 AM  –  6:34 PM');
      expect(times, findsOneWidget);
      expect(tester.widget<Text>(times).style!.fontFamily, RvmType.monoFamily);
      expect(find.text('9h 06m'), findsOneWidget);
      expect(find.text('On Time'), findsOneWidget);
      expect(find.text('Late 92m'), findsOneWidget);
      expect(find.text('Regular shift'), findsOneWidget);
      expect(_pillTone(tester, 'Present'), TeamPillTone.success);
      expect(_pillTone(tester, 'Half Day'), TeamPillTone.warning);
      expect(_pillTone(tester, 'Unplanned Absent'), TeamPillTone.danger);
      expect(_pillTone(tester, 'Holiday'), TeamPillTone.info);
      expect(_pillTone(tester, 'Weekly Off'), TeamPillTone.neutral);

      await pump(tester, _day(days: const []));
      expect(
          find.text('No attendance recorded this month yet.'), findsOneWidget);
    });

    testWidgets('today\'s punches as rows, their times in mono',
        (tester) async {
      await pump(
          tester,
          _day(punches: [
            AttendancePunch(kind: 'in', at: DateTime(2026, 11, 25, 9, 31)),
            AttendancePunch(kind: 'out', at: DateTime(2026, 11, 25, 13, 2)),
          ]));
      expect(find.text('Today\'s punches'), findsOneWidget);
      for (final (words, time) in [
        ('Punched in', '9:31 AM'),
        ('Punched out', '1:02 PM'),
      ]) {
        final row = find.ancestor(
            of: find.text(words), matching: find.byType(TeamListRow));
        expect(row, findsOneWidget, reason: words);
        final at = find.descendant(of: row, matching: find.text(time));
        expect(at, findsOneWidget, reason: words);
        expect(tester.widget<Text>(at).style!.fontFamily, RvmType.monoFamily);
      }
    });

    testWidgets('View full log opens the month in a sheet that closes',
        (tester) async {
      await pump(tester, _offDuty(), size: const Size(390, 844));
      await tester.tap(find.text('View full log'));
      await tester.pumpAndSettle();
      expect(find.text('Monthly log'), findsOneWidget);
      // Every day, in the sheet.
      for (final day in [
        'Fri, 20 Nov',
        'Sat, 21 Nov',
        'Sun, 22 Nov',
        'Mon, 23 Nov',
        'Tue, 24 Nov',
      ]) {
        expect(
            find.descendant(
                of: find.byType(DraggableScrollableSheet),
                matching: find.text(day)),
            findsOneWidget,
            reason: day);
      }
      await tester.tap(find.byTooltip(
          MaterialLocalizations.of(tester.element(find.text('Monthly log')))
              .closeButtonTooltip));
      await tester.pumpAndSettle();
      expect(find.text('Monthly log'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: the month log at 320 x 568, text x3, '
          'scrolls to its last day and closes by its button', (tester) async {
        await pump(tester, _offDuty(),
            dark: dark, size: const Size(320, 568), text: 3);
        await tester.scrollUntilVisible(find.text('View full log'), 200,
            scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.text('View full log'));
        await tester.pump();
        await tester.tap(find.text('View full log'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final sheet = find.byType(DraggableScrollableSheet);
        expect(find.descendant(of: sheet, matching: find.text('Monthly log')),
            findsOneWidget);
        final list =
            find.descendant(of: sheet, matching: find.byType(Scrollable)).first;
        for (var i = 0; i < 40; i++) {
          await tester.drag(list, const Offset(0, -150), warnIfMissed: false);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        await tester.pumpAndSettle();
        final last =
            find.descendant(of: sheet, matching: find.text('Tue, 24 Nov'));
        expect(last, findsOneWidget);
        final at = tester.getRect(last);
        expect(at.top, greaterThanOrEqualTo(0));
        expect(at.bottom, lessThanOrEqualTo(568));
        expect(at.right, lessThanOrEqualTo(320));

        // Back to the header; the sheet closes by its button.
        await tester.scrollUntilVisible(
            find.descendant(of: sheet, matching: find.text('Monthly log')),
            -150,
            scrollable: list);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip(
            MaterialLocalizations.of(tester.element(find.text('Monthly log')))
                .closeButtonTooltip));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(
            MaterialLocalizations.of(tester.element(find.text('Monthly log')))
                .closeButtonTooltip));
        await tester.pumpAndSettle();
        expect(find.text('Monthly log'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  // ── the password ────────────────────────────────────────────────────────

  group('the password form', () {
    final mustSet = PunchState(
      status: LoadStatus.success,
      data: const MyAttendance(
          linked: true, mustSetPassword: true, employeeName: 'Test Person'),
    );

    testWidgets('the kit field, the fade, its check, the request',
        (tester) async {
      await pump(tester, mustSet);
      expect(find.text('Choose your attendance password'), findsOneWidget);
      expect(
          find.text(
              'Hi Test Person. Set your own attendance password before you can punch.'),
          findsOneWidget);
      // The label above the box (TeamField), the helper under it.
      final field = find.byType(TextFormField);
      expect(find.ancestor(of: field, matching: find.byType(TeamField)),
          findsOneWidget);
      expect(tester.getRect(find.text('New attendance password')).bottom,
          lessThanOrEqualTo(tester.getRect(field).top));
      expect(find.text('At least 8 characters.'), findsOneWidget);
      // The state's one main action is the fade; Refresh (C02) stays
      // reachable as the outline under it.
      expect(
          find.ancestor(
              of: find.text('Set password'),
              matching: find.byType(TeamPrimaryButton)),
          findsOneWidget);
      expect(
          find.ancestor(
              of: find.text('Refresh'),
              matching: find.byType(TeamOutlineButton)),
          findsOneWidget);

      await tester.enterText(field, 'short');
      await tester.tap(find.text('Set password'));
      await tester.pump();
      expect(find.text('At least 8 characters'), findsOneWidget);
      verifyNever(() => bloc.add(any(that: isA<PunchSetPasswordRequested>())));

      await tester.enterText(field, 'long enough');
      await tester.tap(find.text('Set password'));
      await tester.pump();
      verify(() => bloc.add(any(
          that: isA<PunchSetPasswordRequested>().having(
              (e) => e.password, 'password', 'long enough')))).called(1);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the '
          'keyboard up', (tester) async {
        await pump(tester, mustSet,
            dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byType(TextFormField));
        await tester.pump();
        final box = tester.getRect(find.byType(TextFormField));
        expect(box.right, lessThanOrEqualTo(320));
        expect(box.top, lessThan(568 - 300));
        await scrollThrough(tester);
      });
    }
  });

  // ── the remark dialog and the GPS sheet ─────────────────────────────────

  group('the remark dialog', () {
    testWidgets(
        'today\'s remark in it; Save sends the words, trimmed, '
        'through the closing fade', (tester) async {
      await pump(
          tester,
          _day(remarks: const [
            AttendanceRemark(day: '2026-11-25', remarks: 'Bus was late')
          ]),
          size: const Size(390, 844));
      await tester.tap(find.text('Add remark'));
      await tester.pumpAndSettle();
      expect(find.text('Remark for today'), findsOneWidget);
      expect(find.text('Bus was late'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '  Train was late  ');
      await tester.tap(find.text('Save'));
      // Through every frame of the closing fade: the field is still drawn
      // while its controller is alive.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Remark for today'), findsNothing);
      verify(() => bloc.add(any(that: remark('Train was late')))).called(1);
    });

    testWidgets('Cancel sends nothing; an emptied remark removes it',
        (tester) async {
      await pump(tester, _offDuty(), size: const Size(390, 844));
      await tester.tap(find.text('Add remark'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Not sent');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verifyNever(() => bloc.add(any(that: isA<PunchRemarkRequested>())));

      await tester.tap(find.text('Add remark'));
      await tester.pumpAndSettle();
      // A fresh dialog: what was typed and cancelled is gone.
      expect(find.text('Not sent'), findsNothing);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      verify(() => bloc.add(any(that: remark('')))).called(1);
    });

    testWidgets('its limit shows only near it', (tester) async {
      await pump(tester, _offDuty(), size: const Size(390, 844));
      await tester.tap(find.text('Add remark'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'a' * 449);
      await tester.pump();
      expect(find.textContaining('/500'), findsNothing);
      await tester.enterText(find.byType(TextField), 'a' * 450);
      await tester.pump();
      expect(find.text('450/500'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the '
          'keyboard up: Save stays above it and answers', (tester) async {
        await pump(tester, _offDuty(),
            dark: dark, size: const Size(320, 568), text: 3);
        await tester.scrollUntilVisible(find.text('Add remark'), 200,
            scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.text('Add remark'));
        await tester.pump();
        await tester.tap(find.text('Add remark'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final dialog = find.byType(AlertDialog);
        final field =
            find.descendant(of: dialog, matching: find.byType(TextField));
        await tester.ensureVisible(field);
        await tester.pump();
        await tester.enterText(field, '  Train was late  ');
        await tester.pump();
        expect(tester.takeException(), isNull);
        // The title scrolls into view above the field.
        await tester.ensureVisible(find.text('Remark for today'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final save = tester.getRect(find.ancestor(
            of: find.text('Save'), matching: find.byType(TeamDarkButton)));
        expect(save.top, greaterThanOrEqualTo(0));
        expect(save.bottom, lessThanOrEqualTo(568 - 300));
        expect(save.right, lessThanOrEqualTo(320));
        expect(save.height, greaterThanOrEqualTo(48));
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Remark for today'), findsNothing);
        verify(() => bloc.add(any(that: remark('Train was late')))).called(1);
      });
    }
  });

  group('the GPS sheet', () {
    testWidgets('what it detected, the reasons, the remark sent trimmed',
        (tester) async {
      await pump(tester, _offDuty(), size: const Size(390, 844));
      await tester.tap(find.text('Report GPS Issue'));
      await tester.pumpAndSettle();
      expect(find.text('Report GPS or Device Issue'), findsOneWidget);
      expect(find.text('DETECTED LOCATION'), findsOneWidget);
      expect(find.text('Test Branch'), findsOneWidget);
      expect(find.text('HARDWARE PROFILE'), findsOneWidget);
      expect(find.text('Registered primary phone'), findsOneWidget);
      expect(find.text('Common'), findsOneWidget);
      // The reasons are the kit's check rows: one chosen at a time.
      RadioGroup<int> group() =>
          tester.widget<RadioGroup<int>>(find.byType(RadioGroup<int>));
      expect(group().groupValue, 0);
      await tester.ensureVisible(find.text('Network timeout during punch'));
      await tester.pump();
      await tester.tap(find.text('Network timeout during punch'));
      await tester.pump();
      expect(group().groupValue, 2);
      await tester.ensureVisible(find.text('Register this phone with HR'));
      await tester.pump();
      await tester.tap(find.text('Register this phone with HR'));
      await tester.pump();
      expect(
          tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
          isTrue);
      expect(
          find.ancestor(
              of: find.text('Submit Report to HR'),
              matching: find.byType(TeamDarkButton)),
          findsOneWidget);

      await tester.enterText(find.byType(TextField), '  Basement B2  ');
      await tester.ensureVisible(find.text('Submit Report to HR'));
      await tester.pump();
      await tester.tap(find.text('Submit Report to HR'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Report GPS or Device Issue'), findsNothing);
      verify(() => bloc.add(any(that: remark('GPS issue: Basement B2'))))
          .called(1);
    });

    testWidgets('an empty remark sends the plain report; Cancel sends nothing',
        (tester) async {
      await pump(tester, _offDuty(), size: const Size(390, 844));
      await tester.tap(find.text('Report GPS Issue'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Not sent');
      await tester.ensureVisible(find.text('Cancel'));
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verifyNever(() => bloc.add(any(that: isA<PunchRemarkRequested>())));

      await tester.tap(find.text('Report GPS Issue'));
      await tester.pumpAndSettle();
      expect(find.text('Not sent'), findsNothing);
      await tester.ensureVisible(find.text('Submit Report to HR'));
      await tester.pump();
      await tester.tap(find.text('Submit Report to HR'));
      await tester.pumpAndSettle();
      verify(() =>
              bloc.add(any(that: remark('GPS issue reported from the app.'))))
          .called(1);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the '
          'keyboard up: it scrolls and Submit answers', (tester) async {
        await pump(tester, _offDuty(),
            dark: dark, size: const Size(320, 568), text: 3);
        await tester.scrollUntilVisible(find.text('Report GPS Issue'), 200,
            scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.text('Report GPS Issue'));
        await tester.pump();
        await tester.tap(find.text('Report GPS Issue'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField), 'B2');
        final sheet = find.ancestor(
            of: find.text('Report GPS or Device Issue'),
            matching: find.byType(SingleChildScrollView));
        for (var i = 0; i < 40; i++) {
          await tester.drag(sheet, const Offset(0, -150), warnIfMissed: false);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        await tester.ensureVisible(find.text('Submit Report to HR'));
        await tester.pump();
        final submit = tester.getRect(find.text('Submit Report to HR'));
        expect(submit.bottom, lessThanOrEqualTo(568 - 300));
        await tester.tap(find.text('Submit Report to HR'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        verify(() => bloc.add(any(that: remark('GPS issue: B2')))).called(1);
      });
    }
  });
}
