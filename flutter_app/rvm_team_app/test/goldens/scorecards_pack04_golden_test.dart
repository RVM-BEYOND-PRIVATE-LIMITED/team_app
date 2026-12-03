// Pack 04 goldens for the scorecard family: my scorecard, the branch blocks,
// the CEO card and the read-only targets. 320 wide, light and dark.

import 'package:bloc_test/bloc_test.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/scorecards/scorecard_screens.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

ScoreNumber _n(String key, num value, String unit, num target, String state) =>
    ScoreNumber.tryParse({
      'key': key,
      'value': value,
      'unit': unit,
      'target': target,
      'better': 'higher',
      'state': state,
      'available': true,
      'detail': <String, dynamic>{},
    })!;

Scorecard _card() => Scorecard(
      audience: 'hoo',
      periodKind: 'week',
      startsOn: '2026-11-24',
      endsOn: '2026-11-30',
      branches: [
        ScoreBranch(locationId: 1, name: '[Branch]', numbers: [
          _n('overdue_cleared', 19, 'count', 25, 'red'),
          _n('attendance_pct', 87, 'percent', 85, 'green'),
        ]),
      ],
      overdueTasksAvailable: true,
      overdueTasks: [
        OverdueTask.tryParse({
          'task_id': 't1',
          'title': '[Late task]',
          'status': 'open',
          'due_date': '2026-11-29',
          'days_overdue': 2,
          'assignee_name': '[HoO]',
        })!,
      ],
    );

void main() {
  setUp(() {
    final repo = _MockStage2();
    when(() => repo.myScorecard(period: any(named: 'period')))
        .thenAnswer((_) async => _card());
    when(() => repo.branchScorecards(period: any(named: 'period')))
        .thenAnswer((_) async => _card());
    when(() => repo.ceoScorecard(period: any(named: 'period')))
        .thenAnswer((_) async => _card());
    when(() => repo.targets(period: any(named: 'period')))
        .thenAnswer((_) async => TargetsView.fromJson({
              'period': 'week',
              'can_set': 'ceo',
              'keys': const [],
              'targets': [
                {
                  'metric_key': 'attendance_pct',
                  'location_id': 1,
                  'period': 'week',
                  'starts_on': '2026-11-24',
                  'value': 90,
                  'better': 'higher',
                },
              ],
            }));
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });
  tearDown(() => getIt.reset());

  Widget wrap(Widget app) {
    final auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity:
          StaffIdentity(userId: 'u1', role: AppRole.ceo, username: '[Name]'),
    ));
    return BlocProvider<TeamAuthBloc>.value(value: auth, child: app);
  }

  final screens = <String, Widget Function()>{
    'pack04_scorecard': () => const ScorecardScreen(),
    'pack04_branch_scorecards': () => const BranchScorecardsScreen(),
    'pack04_ceo_scorecard': () => const CeoScorecardScreen(),
    'pack04_targets': () => const TargetsScreen(),
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final dark in [false, true]) {
      testWidgets('$name ${dark ? 'dark' : 'light'}', (tester) async {
        await expectScreenGolden(tester, name,
            size: const Size(320, 900),
            screen: screen(),
            dark: dark,
            wrap: wrap);
      });
    }
  }
}
