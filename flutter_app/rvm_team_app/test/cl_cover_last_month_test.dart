// HRMS payroll plan, release 1 (review, 3 Dec 2026): the Scheduler covers cut
// days with CL only when a month closes, so the current month's CL row never
// carries covers. The Requests bloc therefore also reads last month's leave
// overview, and the quota card explains last month's covers by name.
//
// What these pin:
// - previousMonth across a year end, and nothing for a bad month;
// - a load asks the Scheduler for this month and for the month before it,
//   and keeps last month's CL row (with its covers) under that month;
// - a failed or mismatched last-month answer only leaves the line out;
// - the screen leaves loading without waiting for last month, whose line
//   follows, and a slow answer for an older load never lands on a newer one;
// - the line, landing late, keeps a send in progress as it is, and a refresh
//   that cannot read last month takes the line from the last load away.

import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/data/repositories/leave_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/requests/bloc/requests_bloc.dart';

class _MockEssRepository extends Mock implements EssRepository {}

class _MockLeaveRepository extends Mock implements LeaveRepository {}

/// What LeaveRepository.overviewSafe answers.
typedef _Answer = ({LeaveOverview? data, Failure? failure});

LeaveOverview _overview(String month, {num covered = 0}) =>
    LeaveOverview.fromJson({
      'month': month,
      'balances': [
        {
          'type': 'leave_cl',
          'offered': true,
          'allowed': 1,
          'used': covered,
          'pending': 0,
          'remaining': 1 - covered,
          'covered': covered,
          'cover_days': [
            if (covered > 0)
              {'day': '$month-03', 'units': covered, 'kind': 'late_half_day'},
          ],
        },
      ],
    });

void main() {
  group('previousMonth', () {
    test('steps back a month, across a year end', () {
      expect(previousMonth('2026-12'), '2026-11');
      expect(previousMonth('2027-01'), '2026-12');
      expect(previousMonth('2026-10'), '2026-09');
    });
    test('nothing for a missing or bad month', () {
      expect(previousMonth(null), isNull);
      expect(previousMonth(''), isNull);
      expect(previousMonth('2026-13'), isNull);
      expect(previousMonth('2026-1'), isNull);
      expect(previousMonth('Dec 2026'), isNull);
    });
  });

  group("requests bloc, last month's covers", () {
    late _MockEssRepository ess;
    late _MockLeaveRepository leave;

    setUp(() {
      ess = _MockEssRepository();
      leave = _MockLeaveRepository();
      when(() => ess.leaveBalances(month: any(named: 'month'))).thenAnswer(
          (_) async => LeaveBalances.fromJson({
                'month': '2026-12',
                'types': [
                  {'type': 'fix_a_day', 'offered': true, 'allowed': 3, 'used': 0, 'pending': 0},
                ],
              }));
      when(() => ess.myAttendanceRequests()).thenAnswer((_) async => const []);
      when(() => ess.myLeaveRequests()).thenAnswer((_) async => const []);
      when(() => leave.overviewSafe()).thenAnswer(
          (_) async => (data: _overview('2026-12'), failure: null));
    });

    Future<RequestsState> load() async {
      final bloc = RequestsBloc(ess, leave)..add(const RequestsLoadRequested());
      await expectLater(
          bloc.stream,
          emitsThrough(isA<RequestsState>().having(
              (s) => s.status, 'status', isNot(LoadStatus.loading))));
      // Last month's line follows the screen's first state: let it land.
      await pumpEventQueue();
      final s = bloc.state;
      await bloc.close();
      return s;
    }

    test('the screen does not wait for last month: its line follows', () async {
      final lastMonth = Completer<_Answer>();
      when(() => leave.overviewSafe(month: '2026-11'))
          .thenAnswer((_) => lastMonth.future);
      final bloc = RequestsBloc(ess, leave)..add(const RequestsLoadRequested());
      await expectLater(
          bloc.stream,
          emitsThrough(isA<RequestsState>().having(
              (s) => s.status, 'status', isNot(LoadStatus.loading))));
      // This month's quota is on screen while last month is still asked.
      expect(bloc.state.balances, isNotNull);
      expect(bloc.state.lastMonthCl, isNull);

      final next = expectLater(
          bloc.stream,
          emits(isA<RequestsState>()
              .having((s) => s.lastMonthCl?.month, 'last month', '2026-11')
              .having((s) => s.lastMonthCl?.cl.covered, 'covered', 0.5)
              .having((s) => s.status, 'status', LoadStatus.empty)));
      lastMonth.complete((data: _overview('2026-11', covered: 0.5), failure: null));
      await next;
      await bloc.close();
    });

    test('a slow answer for an older load never lands on a newer one', () async {
      final first = Completer<_Answer>();
      var calls = 0;
      when(() => leave.overviewSafe(month: '2026-11')).thenAnswer((_) {
        calls++;
        return calls == 1
            ? first.future
            : Future<_Answer>.value(
                (data: _overview('2026-11', covered: 0.5), failure: null));
      });
      final bloc = RequestsBloc(ess, leave)..add(const RequestsLoadRequested());
      await untilCalled(() => leave.overviewSafe(month: '2026-11'));
      bloc.add(const RequestsRefreshed());
      await expectLater(
          bloc.stream,
          emitsThrough(isA<RequestsState>()
              .having((s) => s.lastMonthCl?.cl.covered, 'covered', 0.5)));

      first.complete((data: _overview('2026-11', covered: 1), failure: null));
      await pumpEventQueue();
      expect(bloc.state.lastMonthCl!.cl.covered, 0.5);
      await bloc.close();
    });

    test('the late line keeps a send in progress as it is', () {
      final row = _overview('2026-11', covered: 0.5)
          .balances
          .firstWhere((b) => b.type == 'leave_cl');
      const busy = ServerFailure('busy');
      final s = const RequestsState(
        status: LoadStatus.success,
        submitting: true,
        submitFailure: busy,
        createdNonce: 3,
      ).withLastMonthCl((month: '2026-11', cl: row));
      expect(s.status, LoadStatus.success);
      expect(s.submitting, isTrue);
      expect(s.submitFailure, busy);
      expect(s.createdNonce, 3);
      expect(s.lastMonthCl!.cl.covered, 0.5);
      final cleared = s.withLastMonthCl(null);
      expect(cleared.lastMonthCl, isNull);
      expect(cleared.submitting, isTrue);
      expect(cleared.createdNonce, 3);
    });

    test('a refresh that cannot read last month takes the kept line away',
        () async {
      var calls = 0;
      when(() => leave.overviewSafe(month: '2026-11')).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return (data: _overview('2026-11', covered: 0.5), failure: null);
        }
        return (data: null, failure: const ServerFailure('down'));
      });
      final bloc = RequestsBloc(ess, leave)..add(const RequestsLoadRequested());
      await expectLater(
          bloc.stream,
          emitsThrough(isA<RequestsState>()
              .having((s) => s.lastMonthCl?.cl.covered, 'covered', 0.5)));

      bloc.add(const RequestsRefreshed());
      await expectLater(
          bloc.stream,
          emitsThrough(isA<RequestsState>()
              .having((s) => s.status, 'status', isNot(LoadStatus.loading))
              .having((s) => s.lastMonthCl, 'last month', isNull)));
      expect(calls, 2);
      await bloc.close();
    });

    test('reads November in December, and keeps its covered CL', () async {
      when(() => leave.overviewSafe(month: '2026-11')).thenAnswer(
          (_) async => (data: _overview('2026-11', covered: 0.5), failure: null));
      final s = await load();
      verify(() => leave.overviewSafe()).called(1);
      verify(() => leave.overviewSafe(month: '2026-11')).called(1);
      expect(s.lastMonthCl, isNotNull);
      expect(s.lastMonthCl!.month, '2026-11');
      expect(s.lastMonthCl!.cl.covered, 0.5);
      expect(s.lastMonthCl!.cl.coverDays.single,
          const LeaveCoverDay(day: '2026-11-03', units: 0.5, kind: 'late_half_day'));
      // This month's own row is untouched: no covers in an open month.
      final cl = s.balances!.types.firstWhere((t) => t.type == 'leave_cl');
      expect(cl.covered, 0);
    });

    test('a failed last month leaves the line out, nothing else', () async {
      when(() => leave.overviewSafe(month: '2026-11')).thenAnswer(
          (_) async => (data: null, failure: const ServerFailure('down')));
      final s = await load();
      expect(s.status, LoadStatus.empty);
      expect(s.lastMonthCl, isNull);
      expect(s.leaveFailure, isNull);
      expect(s.balances, isNotNull);
    });

    test('an answer for another month is never shown as last month', () async {
      when(() => leave.overviewSafe(month: '2026-11')).thenAnswer(
          (_) async => (data: _overview('2026-12', covered: 0.5), failure: null));
      final s = await load();
      expect(s.lastMonthCl, isNull);
    });

    test('no Scheduler month, no second call', () async {
      when(() => leave.overviewSafe()).thenAnswer(
          (_) async => (data: null, failure: const ServerFailure('off')));
      final s = await load();
      verifyNever(() => leave.overviewSafe(month: any(named: 'month', that: isNotNull)));
      expect(s.lastMonthCl, isNull);
    });
  });
}
