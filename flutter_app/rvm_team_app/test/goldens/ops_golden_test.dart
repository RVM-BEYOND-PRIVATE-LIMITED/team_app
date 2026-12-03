// team_app #156, build plan step 28 (second group): operations as template
// passes.
//
// - ops_home: "Pending" with the counts as rows (one not available yet),
//   "Branch health" with a branch's figures as label and value rows, the
//   Head of Operations' money card, "Refresh";
// - fees_list: the Today / Overdue / Upcoming tabs, two students as rows
//   (one overdue in crimson), "Give a colleague access" and "Refresh";
// - fee_detail: "Call the student" (the one fade) beside "Save an
//   outcome", the history as rows;
// - fee_outcome_sheet: the fee detail's outcome sheet open (needs design).
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:bloc_test/bloc_test.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/ops/ops_screens.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

DateTime _fixedNow() => DateTime(2026, 11, 30, 10, 30);

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

void main() {
  setUp(() {
    final repo = _MockStage2();
    when(() => repo.pendingCounts()).thenAnswer((_) async => const [
          PendingCount(
              key: 'fee_followups_due',
              count: 7,
              available: true,
              list: 'fees_followups'),
          PendingCount(
              key: 'placement_flagged', count: 5, available: false, list: ''),
        ]);
    when(() => repo.branchHealth())
        .thenAnswer((_) async => BranchHealth.fromJson({
              'branches': [
                {
                  'location_id': 1,
                  'name': '[Branch]',
                  'admissions': 12,
                  'joining': {'allotted': 8, 'joined': 6},
                  'attendance': {'pct': 91.25},
                  'dropouts': {'count': 1},
                  'overdue_students': {
                    '1_30': 3,
                    '31_60': 1,
                    'over_60': 0,
                    'total': 4
                  },
                },
              ],
            }));
    when(() => repo.branchHealthMoney())
        .thenAnswer((_) async => BranchHealthMoney.fromJson({
              'branches': [
                {
                  'location_id': 1,
                  'name': '[Branch]',
                  'billed_paise': 100000,
                  'collected_paise': 60000,
                  'outstanding_paise': 40000,
                },
              ],
              'total': {'collected_paise': 60000},
            }));
    when(() => repo.fees(tab: any(named: 'tab')))
        .thenAnswer((_) async => FeeList.fromJson({
              'rows': [
                {
                  'admission_id': 'a1',
                  'student_name': '[Student name]',
                  'admission_number': '[Admission number]',
                  'courses': '[Course]',
                  'phone_masked': '98XXXXXX01',
                  'days_overdue': 4,
                  'last_remark': '[Last remark]',
                },
                {
                  'admission_id': 'a2',
                  'student_name': '[Student name]',
                  'admission_number': '[Admission number]',
                  'courses': '[Course]',
                  'days_overdue': 0,
                },
              ],
            }));
    when(() => repo.feeHistory(any())).thenAnswer((_) async => [
          FeeHistoryRow.tryParse({
            'id': 1,
            'type': '[Type]',
            'outcome': '[Outcome]',
            'remark': '[Remark]',
            'at': '2026-11-24T04:30:00Z',
            'by': '[By]',
            'next_follow_up_date': '2026-11-30',
          })!,
        ]);
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });
  tearDown(() => getIt.reset());

  Widget wrap(Widget app) {
    final auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.hoo),
    ));
    return BlocProvider<TeamAuthBloc>.value(value: auth, child: app);
  }

  final screens = <String, Widget Function()>{
    'ops_home': () => OpsHomeScreen(clock: _fixedNow),
    'fees_list': () => const FeesListScreen(),
    'fee_detail': () => const FeeDetailScreen(admissionId: 'a1'),
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final dark in [false, true]) {
      testWidgets('$name ${dark ? 'dark' : 'light'}', (tester) async {
        await expectScreenGolden(tester, name,
            size: Size(320, name == 'ops_home' ? 900 : 700),
            screen: screen(),
            dark: dark,
            wrap: wrap);
      });
    }
  }

  for (final dark in [false, true]) {
    testWidgets('fee_outcome_sheet ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'fee_outcome_sheet',
          size: const Size(320, 700),
          screen: const FeeDetailScreen(admissionId: 'a1'),
          dark: dark,
          wrap: wrap, before: (tester) async {
        await tester.tap(find.text('Save an outcome'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      });
    });
  }
}
