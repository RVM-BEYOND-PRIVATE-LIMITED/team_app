// team_app #156, build plan step 30 (third group): the scorecards and the
// targets as template passes (kits team.scorecard, team.branch_scorecards,
// team.ceo_scorecard, team.targets).
//
// What these pin, with the real data and handlers:
// - Scorecard: the shell app bar "Scorecard" with the Branch and CEO
//   shortcuts it already had (Targets left it for the body), the kit's
//   "This week / This month" sliding tabs (the same two periods the
//   SegmentedButton offered, and a tab asks the server for its period),
//   "Targets" as the kit's outline pill, then the real numbers in their
//   rows: label, the value, the trend icon and its target, in the order the
//   server sends them. No count-up, ring or bar from #157 and no fade.
// - Branch scorecards: the same fact table it already had ("Number", one
//   column per branch), the empty and error states.
// - CEO scorecard: the same body as the own card, the empty and error
//   states.
// - Targets: "Period: [period]" in the muted line, each target as a kit
//   row of one card with its real value or "no target" at the end.
// - The own card and the targets at 320 x 568 at text x3, dark, keyboard
//   up: nothing overflows while scrolled through.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_network/core_network.dart';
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
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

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

Scorecard _card({
  String periodKind = 'week',
  String startsOn = '2026-11-18',
  String endsOn = '2026-11-24',
}) =>
    Scorecard(
      audience: 'hoo',
      periodKind: periodKind,
      startsOn: startsOn,
      endsOn: endsOn,
      branches: [
        ScoreBranch(locationId: 1, name: 'Branch One', numbers: [
          _number('attendance_pct',
              value: 91.3, unit: 'percent', target: 90, state: 'green'),
          _number('dropouts', value: 1, target: 0, state: 'red'),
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
      startsOn: '2026-11-18',
      endsOn: '2026-11-24',
      branches: [
        ScoreBranch(locationId: 1, name: 'Branch One', numbers: [
          _number('attendance_pct', value: 91.3, unit: 'percent', target: 90),
          _number('dropouts', value: 1, target: 0),
        ]),
        ScoreBranch(locationId: 2, name: 'Branch Two', numbers: [
          _number('attendance_pct', value: 84, unit: 'percent', target: 90),
        ]),
      ],
    );

final _targets = TargetsView.fromJson({
  'period': 'week',
  'can_set': 'ceo',
  'keys': const [],
  'targets': [
    {
      'metric_key': 'attendance_pct',
      'location_id': 1,
      'period': 'week',
      'starts_on': '2026-11-18',
      'value': 90,
      'better': 'higher',
    },
    {
      'metric_key': 'dropouts',
      'location_id': 2,
      'period': 'week',
      'starts_on': '2026-11-18',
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
      identity: StaffIdentity(userId: 'u1', role: AppRole.ceo),
    ));
    when(() => repo.myScorecard(period: any(named: 'period')))
        .thenAnswer((i) async => _card(
              periodKind: i.namedArguments[#period] as String,
              startsOn: i.namedArguments[#period] == 'month'
                  ? '2026-11-01'
                  : '2026-11-18',
              endsOn: i.namedArguments[#period] == 'month'
                  ? '2026-11-30'
                  : '2026-11-24',
            ));
    when(() => repo.branchScorecards(period: any(named: 'period')))
        .thenAnswer((_) async => _branchesCard());
    when(() => repo.ceoScorecard(period: any(named: 'period')))
        .thenAnswer((_) async => _card());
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
    bool auth = false,
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    );
    await tester.pumpWidget(auth ? withAuth(app) : app);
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

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  group('Scorecard', () {
    testWidgets('the kit order: tabs, Targets, the real numbers; no fade',
        (tester) async {
      await pump(tester, const ScorecardScreen(), auth: true);
      expect(tester.takeException(), isNull);
      expect(find.text('Scorecard'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);

      final tabs = tester.widget<TeamSegmentedTabs>(
          find.byType(TeamSegmentedTabs));
      expect(tabs.labels, const ['This week', 'This month']);
      expect(tabs.selectedIndex, 0);

      // The Branch and CEO shortcuts stay; Targets left the app bar.
      expect(find.byTooltip('Every branch'), findsOneWidget);
      expect(find.byTooltip('CEO scorecard'), findsOneWidget);
      expect(find.byTooltip('Targets'), findsNothing);
      final targets = find.widgetWithText(TeamOutlineButton, 'Targets');
      expect(targets, findsOneWidget);
      expect(top(tester, find.byType(TeamSegmentedTabs)),
          lessThan(top(tester, targets)));

      expect(find.text('2026-11-18 to 2026-11-24'), findsOneWidget);
      expect(find.text('Branch One'), findsOneWidget);
      expect(find.text('Attendance'), findsOneWidget);
      expect(find.text('91.3%'), findsOneWidget);
      expect(find.text('target 90'), findsOneWidget);
      expect(find.byIcon(Icons.trending_up), findsOneWidget);
      expect(find.text('Dropouts'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.byIcon(Icons.trending_down), findsOneWidget);

      expect(find.text('Dropouts this week'), findsOneWidget);
      expect(find.text('2026-11-23 · Fees · admission ADM12345'),
          findsOneWidget);
      expect(find.text("HoO's overdue tasks"), findsOneWidget);
      expect(find.text('Follow up · Asha · 4d overdue'), findsOneWidget);
      expect(top(tester, find.text('Branch One')),
          lessThan(top(tester, find.text('Dropouts this week'))));
    });

    testWidgets('This month asks for the month; This week asks for the week',
        (tester) async {
      await pump(tester, const ScorecardScreen(), auth: true);

      await tester.tap(find.text('This month'));
      await tester.pumpAndSettle();
      expect(
          tester.widget<TeamSegmentedTabs>(
              find.byType(TeamSegmentedTabs)).selectedIndex,
          1);
      expect(find.text('2026-11-01 to 2026-11-30'), findsOneWidget);

      await tester.tap(find.text('This week'));
      await tester.pumpAndSettle();
      expect(
          tester.widget<TeamSegmentedTabs>(
              find.byType(TeamSegmentedTabs)).selectedIndex,
          0);
      expect(find.text('2026-11-18 to 2026-11-24'), findsOneWidget);
      verify(() => repo.myScorecard(period: 'week')).called(2);
      verify(() => repo.myScorecard(period: 'month')).called(1);
    });

    testWidgets('Targets opens the read-only target list', (tester) async {
      await pump(tester, const ScorecardScreen(), auth: true);
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Targets'),
          warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Period: week'), findsOneWidget);
      verify(() => repo.targets(period: 'week')).called(1);
    });

    testWidgets('an Admin Manager is shown the numbers the server sent',
        (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(userId: 'u1', role: AppRole.adminManager),
      ));
      await pump(tester, const ScorecardScreen(), auth: true);
      expect(find.byTooltip('Every branch'), findsNothing);
      expect(find.byTooltip('CEO scorecard'), findsNothing);
      expect(find.widgetWithText(TeamOutlineButton, 'Targets'), findsNothing);
      expect(find.text('Branch One'), findsOneWidget);
    });

    testWidgets('grey blocks, the error with Retry, the empty state',
        (tester) async {
      var fail = true;
      when(() => repo.myScorecard(period: any(named: 'period')))
          .thenAnswer((_) async {
        if (fail) throw const ServerFailure('Cards are down.');
        return const Scorecard(
          audience: 'hoo',
          periodKind: 'week',
          startsOn: '2026-11-18',
          endsOn: '2026-11-24',
          branches: [],
        );
      });
      await pump(tester, const ScorecardScreen(), auth: true, settle: false);
      expect(find.byType(AppLoading), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Cards are down.'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No scorecard yet.'), findsOneWidget);
    });
  });

  testWidgets('Branch scorecards keeps its fact table',
      (tester) async {
    await pump(tester, const BranchScorecardsScreen());
    expect(tester.takeException(), isNull);
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('Number'), findsOneWidget);
    expect(find.text('Branch One'), findsOneWidget);
    expect(find.text('Branch Two'), findsOneWidget);
    expect(find.text('attendance pct'), findsOneWidget);
    expect(find.text('dropouts'), findsOneWidget);
    expect(find.text('91.3%'), findsOneWidget);
    // A number a branch does not send reads as the same dash it always did.
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('Branch scorecards: no branch card', (tester) async {
    when(() => repo.branchScorecards(period: any(named: 'period')))
        .thenAnswer((_) async => const Scorecard(
              audience: 'hoo',
              periodKind: 'week',
              startsOn: '2026-11-18',
              endsOn: '2026-11-24',
              branches: [],
            ));
    await pump(tester, const BranchScorecardsScreen());
    expect(find.text('No branch card.'), findsOneWidget);
  });

  testWidgets('Branch scorecards: the error with Retry', (tester) async {
    when(() => repo.branchScorecards(period: any(named: 'period')))
        .thenAnswer((_) async => throw const ServerFailure('Branches are down.'));
    await pump(tester, const BranchScorecardsScreen());
    expect(find.text('Branches are down.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('CEO scorecard shows the same body', (tester) async {
    await pump(tester, const CeoScorecardScreen());
    expect(find.text('CEO scorecard'), findsOneWidget);
    expect(find.text('2026-11-18 to 2026-11-24'), findsOneWidget);
    expect(find.text('Branch One'), findsOneWidget);
    expect(find.widgetWithText(TeamOutlineButton, 'Targets'), findsNothing);
    expect(find.byType(TeamFadeButton), findsNothing);
  });

  group('Targets', () {
    testWidgets('Period and each target as a kit row', (tester) async {
      await pump(tester, const TargetsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Targets'), findsOneWidget);
      expect(find.text('Period: week'), findsOneWidget);
      expect(find.byType(TeamListCard), findsOneWidget);
      expect(find.text('attendance pct · branch 1'), findsOneWidget);
      expect(find.text('90'), findsOneWidget);
      expect(find.text('dropouts · branch 2'), findsOneWidget);
      expect(find.text('no target'), findsOneWidget);
    });

    testWidgets('the error with Retry', (tester) async {
      when(() => repo.targets(period: any(named: 'period')))
          .thenAnswer((_) async => throw const ServerFailure('Targets are down.'));
      await pump(tester, const TargetsScreen());
      expect(find.text('Targets are down.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  testWidgets('Scorecard at 320 x 568 at text x3, dark, keyboard: no overflow',
      (tester) async {
    await pump(tester, const ScorecardScreen(),
        auth: true,
        size: const Size(320, 568),
        text: 3,
        dark: true,
        keyboard: 300);
    expect(tester.takeException(), isNull);
    await scrollThrough(tester);
  });

  testWidgets('Targets at 320 x 568 at text x3, dark, keyboard: no overflow',
      (tester) async {
    await pump(tester, const TargetsScreen(),
        size: const Size(320, 568), text: 3, dark: true, keyboard: 300);
    expect(tester.takeException(), isNull);
    await scrollThrough(tester);
  });
}
