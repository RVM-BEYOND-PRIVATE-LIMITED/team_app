// Pack 04: my scorecard, the Admin Manager scorecards, the CEO scorecard and
// the read-only targets.
//
// These pin the pack's metric rows: label + target under it, the value and an
// on-target (yellow good mark) or below-target (crimson) pill, the dark
// summary block with how many numbers are on target, the branch blocks sorted
// best first, the CEO's ranked branches and late tasks, and the read-only
// target list.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/scorecards/scorecard_screens.dart';
import 'package:rvm_team_app/features/stage2/stage2_pack.dart';
import 'package:rvm_team_app/injection.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

ScoreNumber _number(String key,
        {num? value,
        String unit = 'count',
        num? target,
        String state = 'none'}) =>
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

Scorecard _card({bool targets = true}) => Scorecard(
      audience: 'hoo',
      periodKind: 'week',
      startsOn: '2026-11-24',
      endsOn: '2026-11-30',
      branches: [
        ScoreBranch(locationId: 1, name: 'Branch One', numbers: [
          _number('attendance_pct',
              value: 91.3,
              unit: 'percent',
              target: targets ? 90 : null,
              state: targets ? 'green' : 'none'),
          _number('dropouts',
              value: 1,
              target: targets ? 0 : null,
              state: targets ? 'red' : 'none'),
        ]),
      ],
      dropoutsAvailable: true,
      dropouts: [
        DropoutRow.tryParse({
          'admission_id': 'ADM123456789',
          'location_id': 1,
          'day': '2026-11-23',
          'reason_code': 'fees',
        })!,
      ],
      overdueTasksAvailable: true,
      overdueTasks: [
        OverdueTask.tryParse({
          'task_id': 't1',
          'title': 'Follow up',
          'status': 'open',
          'due_date': '2026-11-20',
          'days_overdue': 4,
          'assignee_name': 'Asha',
        })!,
      ],
    );

Scorecard _branchesCard() => Scorecard(
      audience: 'hoo',
      periodKind: 'week',
      startsOn: '2026-11-24',
      endsOn: '2026-11-30',
      branches: [
        ScoreBranch(locationId: 1, name: 'Branch One', numbers: [
          _number('attendance_pct',
              value: 84, unit: 'percent', target: 90, state: 'red'),
          _number('dropouts', value: 3, target: 4, state: 'green'),
        ]),
        ScoreBranch(locationId: 2, name: 'Branch Two', numbers: [
          _number('attendance_pct',
              value: 91, unit: 'percent', target: 90, state: 'green'),
          _number('dropouts', value: 1, target: 4, state: 'green'),
        ]),
      ],
    );

Scorecard _ceoCard() => Scorecard(
      audience: 'ceo',
      periodKind: 'week',
      startsOn: '2026-11-24',
      endsOn: '2026-11-30',
      branches: [
        ScoreBranch(locationId: 1, name: 'Pune', numbers: [
          _number('collections_pct',
              value: 97, unit: 'percent', target: 90, state: 'green'),
          _number('joining_rate',
              value: 94, unit: 'percent', target: 90, state: 'green'),
          _number('dropout_rate',
              value: 4.1, unit: 'percent', target: 5, state: 'green'),
          _number('overdue_over_60_paise',
              value: 230000, unit: 'paise', target: 0, state: 'red'),
        ]),
        ScoreBranch(locationId: 2, name: 'Faridabad', numbers: [
          _number('collections_pct',
              value: 85, unit: 'percent', target: 90, state: 'red'),
          _number('joining_rate',
              value: 89, unit: 'percent', target: 90, state: 'red'),
          _number('dropout_rate',
              value: 4.1, unit: 'percent', target: 5, state: 'green'),
          _number('overdue_over_60_paise',
              value: 100000, unit: 'paise', target: 0, state: 'red'),
        ]),
      ],
      overdueTasksAvailable: true,
      overdueTasks: [
        OverdueTask.tryParse({
          'task_id': 't1',
          'title': 'Lucknow joining under 70%',
          'status': 'open',
          'due_date': '2026-11-29',
          'days_overdue': 2,
          'assignee_name': 'Manoj',
        })!,
      ],
    );

final _targets = TargetsView.fromJson({
  'period': 'week',
  'can_set': 'ceo',
  'keys': [
    {'metric_key': 'attendance_pct', 'label': 'Attendance'}
  ],
  'targets': [
    {
      'metric_key': 'attendance_pct',
      'location_id': 1,
      'period': 'week',
      'starts_on': '2026-11-24',
      'value': 90,
      'better': 'higher',
    },
    {
      'metric_key': 'dropouts',
      'location_id': 2,
      'period': 'week',
      'starts_on': '2026-11-24',
      'value': null,
      'better': 'lower',
    },
  ],
});

void main() {
  late _MockStage2 repo;
  late _MockTeamAuthBloc auth;

  setUp(() {
    repo = _MockStage2();
    auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(
          userId: 'u1',
          role: AppRole.ceo,
          username: 'Ritika',
          locationName: 'Faridabad'),
    ));
    when(() => repo.myScorecard(period: any(named: 'period')))
        .thenAnswer((_) async => _card());
    when(() => repo.branchScorecards(period: any(named: 'period')))
        .thenAnswer((_) async => _branchesCard());
    when(() => repo.ceoScorecard(period: any(named: 'period')))
        .thenAnswer((_) async => _ceoCard());
    when(() => repo.targets(period: any(named: 'period')))
        .thenAnswer((_) async => _targets);
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Widget withAuth(Widget app) =>
      BlocProvider<TeamAuthBloc>.value(value: auth, child: app);

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding.zero;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(withAuth(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    )));
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  group('My scorecard', () {
    testWidgets('the dark summary, the metric rows and their state pills',
        (tester) async {
      await pump(tester, const ScorecardScreen());
      expect(tester.takeException(), isNull);
      expect(find.byType(PackHero), findsOneWidget);
      expect(find.text('Ritika'), findsOneWidget);
      expect(find.text('On target'), findsWidgets);
      expect(find.text('Below'), findsOneWidget);
      expect(find.text('Target 90%'), findsOneWidget);
      expect(find.text('Target 0'), findsOneWidget);
      expect(find.text('Admin Manager scorecards'), findsOneWidget);
      expect(find.byTooltip('Targets'), findsOneWidget);
    });

    testWidgets('no targets shows the pack notice and no colour',
        (tester) async {
      when(() => repo.myScorecard(period: any(named: 'period')))
          .thenAnswer((_) async => _card(targets: false));
      await pump(tester, const ScorecardScreen());
      expect(find.text('No targets'), findsWidgets);
      expect(find.textContaining('The numbers show without colour'),
          findsOneWidget);
      expect(find.text('Below'), findsNothing);
    });
  });

  testWidgets('Branch scorecards sort the best block first', (tester) async {
    await pump(tester, const BranchScorecardsScreen());
    expect(find.text('Branch Two'), findsOneWidget);
    expect(find.text('Branch One'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Branch Two')).dy,
        lessThan(tester.getTopLeft(find.text('Branch One')).dy));
    expect(find.text('2/2'), findsWidgets);
    expect(find.text('1/2'), findsWidgets);
  });

  testWidgets('CEO scorecard: the summary, ranked branches and late tasks',
      (tester) async {
    await pump(tester, const CeoScorecardScreen());
    expect(find.byType(PackHero), findsOneWidget);
    expect(find.text('Collected'), findsOneWidget);
    expect(find.text('Joining'), findsOneWidget);
    expect(find.text('Dropouts'), findsOneWidget);
    expect(find.text('Branches ranked'), findsOneWidget);
    expect(find.text('Pune'), findsOneWidget);
    expect(find.text('Faridabad'), findsOneWidget);
    expect(find.text('Lucknow joining under 70%'), findsOneWidget);
    expect(find.text('Manoj · due 2026-11-29'), findsOneWidget);
    expect(find.textContaining('60 days'), findsOneWidget);
  });

  testWidgets('targets are read only on the phone', (tester) async {
    await pump(tester, const TargetsScreen());
    expect(
        find.textContaining('Editing targets and saving them'), findsOneWidget);
    expect(find.text('Attendance · branch 1'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);
    expect(find.text('dropouts · branch 2'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  group('320 x 568 at text x3, dark', () {
    final screens = <String, Widget Function()>{
      'scorecard': () => const ScorecardScreen(),
      'branch_scorecards': () => const BranchScorecardsScreen(),
      'ceo_scorecard': () => const CeoScorecardScreen(),
      'targets': () => const TargetsScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets(name, (tester) async {
        await pump(tester, screen(),
            dark: true, size: const Size(320, 568), text: 3);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester);
      });
    }
  });
}
