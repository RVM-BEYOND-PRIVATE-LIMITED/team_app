// team_app #156, build plan step 19: the Punch screen (kit team.punch, a
// template pass: the kit's look and order, the real strings, data and
// handlers).
//
// - punch: the whole page at 320 wide, light and dark: the status card (the
//   live clock in JetBrains Mono, the status pill, the day's headline, the
//   shift, the punch-in fade with its glow, the phone and geofence pills),
//   the device notice, "Add remark" and "Report GPS Issue" as rows, the
//   month with "View full log", its four tiles and its days, today's
//   punches, the rules and "Refresh";
// - punch_unavailable: a phone registered to someone else: the outline
//   "Punch unavailable", the reason with "Report this phone to HR", the
//   crimson pill and notice;
// - punch_password: the first password: the h2, the greeting, the kit
//   field, "Set password" as the fade and the outline "Refresh";
// - punch_gps_sheet: "Report GPS or Device Issue" over the page (no kit
//   drawing: built from the kit's parts, "needs design").
//
// Fixed data in local time, punches long past (no cooldown, no clock
// running in the button) and a fixed instant for the screen's own clock, so
// the images are the same in every run.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/features/attendance/bloc/punch_bloc.dart';
import 'package:rvm_team_app/features/attendance/punch_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockPunchBloc extends MockBloc<PunchEvent, PunchState>
    implements PunchBloc {}

final _now = DateTime(2026, 11, 25, 10, 4, 5);

PunchState _day({
  bool onDuty = false,
  AttendanceDevice device =
      const AttendanceDevice(thisPhone: 'own', hasRegisteredPhone: true),
}) =>
    PunchState(
      status: LoadStatus.success,
      data: MyAttendance(
        linked: true,
        employeeName: '[Employee name]',
        branch: const AttendanceBranch(
          id: 'b1',
          name: '[Centre]',
          latitude: 12.97,
          longitude: 77.59,
          radiusM: 200,
          configured: true,
        ),
        shift: const AttendanceShift(start: '09:30', end: '18:30'),
        device: device,
        today: PunchToday(
          day: '2026-11-20',
          punchedIn: onDuty,
          done: false,
          punches: [
            AttendancePunch(kind: 'in', at: DateTime(2026, 11, 20, 9, 31)),
            if (!onDuty)
              AttendancePunch(kind: 'out', at: DateTime(2026, 11, 20, 13, 2)),
          ],
        ),
        days: [
          AttendanceMonthDay(
            day: '2026-11-17',
            status: 'present',
            firstIn: DateTime(2026, 11, 17, 9, 28),
            lastOut: DateTime(2026, 11, 17, 18, 34),
            workedMinutes: 546,
          ),
          AttendanceMonthDay(
            day: '2026-11-18',
            status: 'half_day',
            firstIn: DateTime(2026, 11, 18, 11, 2),
            lateMinutes: 92,
          ),
          const AttendanceMonthDay(day: '2026-11-19', status: 'absent'),
          AttendanceMonthDay(
            day: '2026-11-20',
            status: 'present',
            firstIn: DateTime(2026, 11, 20, 9, 31),
            lastOut: DateTime(2026, 11, 20, 13, 2),
            workedMinutes: 211,
          ),
        ],
      ),
    );

void main() {
  late _MockPunchBloc bloc;

  setUp(() async {
    await getIt.reset();
    bloc = _MockPunchBloc();
    getIt.registerFactory<PunchBloc>(() => bloc);
  });

  tearDown(() => getIt.reset());

  final screens = {
    // name: (state, height, before)
    'punch': (_day(), 2200.0, null),
    'punch_unavailable': (
      _day(
          onDuty: true,
          device: const AttendanceDevice(
              thisPhone: 'other', hasRegisteredPhone: true)),
      900.0,
      null,
    ),
    'punch_password': (
      const PunchState(
        status: LoadStatus.success,
        data: MyAttendance(
            linked: true,
            mustSetPassword: true,
            employeeName: '[Employee name]'),
      ),
      568.0,
      null,
    ),
    'punch_gps_sheet': (
      _day(),
      900.0,
      (WidgetTester tester) async {
        await tester.tap(find.text('Report GPS Issue'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      },
    ),
  };

  for (final MapEntry(key: name, value: (state, height, before))
      in screens.entries) {
    for (final dark in [false, true]) {
      testWidgets('$name, ${dark ? 'dark' : 'light'}', (tester) async {
        when(() => bloc.state).thenReturn(state);
        await expectScreenGolden(
          tester,
          name,
          dark: dark,
          size: Size(320, height),
          screen: PunchScreen(clock: () => _now),
          before: before,
        );
      });
    }
  }
}
