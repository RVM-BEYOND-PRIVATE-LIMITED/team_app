// team_app #156, build plan step 29 (fourth group): the WFH allowances and
// the leaders' overview as template passes (kits team.hr_wfh_allowances,
// team.leaders).
//
// What these pin, with the real strings and handlers:
// - WFH allowances: the shell app bar "WFH allowances" with its back arrow,
//   the search box with its hint, the people as kit rows (the avatar, the
//   name, the code / branch / department, the WFH pill and the days a month,
//   the switch) and "Add an employee" as the screen's one fade, pinned under
//   the list; the search asks after its pause; the editor sheet opens from a
//   row and saves the switched-off days and the trimmed note; Add searches
//   the directory in a sheet that fits above the keyboard, then opens the
//   editor; the truncated note; the error and empty states.
// - Leaders: the shell app bar "Leaders" with its back arrow, "Organisation
//   at a glance", "Refresh" as the first row, the five counts as the kit's
//   stat tiles, and the approval queue card with the oldest wait as a warning
//   pill; Refresh asks again; the error state.
// - Both at 320 x 568 at text x3, the keyboard up for WFH, light and dark:
//   nothing overflows.

import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/bloc/wfh_allowances_bloc.dart';
import 'package:rvm_team_app/features/hr/hr_wfh_allowances_screen.dart';
import 'package:rvm_team_app/features/hr/leaders_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _person = OrgCard(
  id: 'e1',
  fullName: 'Suresh Yadav',
  employeeCode: 'RVM-0217',
  branch: BranchRef(id: 'b1', name: 'Faridabad'),
  department: BranchRef(id: 'd1', name: 'Technical Training'),
  noticePeriod: false,
);

const _allowance = HrWfhAllowance(
  employeeId: 'e1',
  employee: _person,
  enabled: true,
  monthlyLimitDays: 4,
  note: 'Two days a week while the centre is painted.',
);

const _page = HrWfhAllowancePage(rows: [_allowance], truncated: false);

const _overview = LeadersOverview(
  headcount: 120,
  inCount: 42,
  doneCount: 8,
  notIn: 6,
  onLeave: 4,
  weekOff: 10,
  holiday: 0,
  offThisWeek: 12,
  pendingAttendance: 5,
  pendingLeave: 2,
  pendingTotal: 7,
  oldestDays: 3,
);

void main() {
  late _MockEssRepository repo;

  setUp(() {
    repo = _MockEssRepository();
    when(() => repo.wfhAllowances(query: any(named: 'query')))
        .thenAnswer((_) async => _page);
    when(() => repo.setWfhAllowance(
          employeeId: any(named: 'employeeId'),
          enabled: any(named: 'enabled'),
          monthlyLimitDays: any(named: 'monthlyLimitDays'),
          note: any(named: 'note'),
        )).thenAnswer((_) async => _allowance);
    when(() => repo.directory(
            query: any(named: 'query'),
            branchId: any(named: 'branchId'),
            departmentId: any(named: 'departmentId')))
        .thenAnswer((_) async =>
            const DirectoryPage(people: [_person], truncated: false));
    when(() => repo.leadersOverview()).thenAnswer((_) async => _overview);
    getIt.registerSingleton<EssRepository>(repo);
    getIt.registerFactory<WfhAllowancesBloc>(() => WfhAllowancesBloc(repo));
    getIt.registerFactory<LoadBloc<LeadersOverview>>(
        () => LoadBloc<LeadersOverview>(() => repo.leadersOverview()));
  });

  tearDown(() => getIt.reset());

  Widget app(Widget screen, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: screen,
      );

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1500),
    double text = 1,
    double keyboard = 0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(app(screen, dark: dark));
    await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  group('WFH allowances', () {
    testWidgets('the kit order: the search, the row, the one fade',
        (tester) async {
      await pump(tester, const HrWfhAllowancesScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('WFH allowances'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('Search by name or employee code'), findsOneWidget);
      expect(find.text('Suresh Yadav'), findsOneWidget);
      expect(find.text('RVM-0217 · Faridabad · Technical Training'),
          findsOneWidget);
      expect(find.text('WFH on'), findsOneWidget);
      expect(find.text('4 days/month'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Add an employee'),
          findsOneWidget);
      expect(
          tester.getTopLeft(find.text('Add an employee')).dy,
          greaterThan(tester.getTopLeft(find.text('Suresh Yadav')).dy));
      verify(() => repo.wfhAllowances(query: '')).called(1);
    });

    testWidgets('the search asks after its pause', (tester) async {
      await pump(tester, const HrWfhAllowancesScreen());
      await tester.enterText(find.byType(TextField).first, 'Sur');
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pumpAndSettle();
      verify(() => repo.wfhAllowances(query: 'Sur')).called(1);
    });

    testWidgets('the editor saves the switch-off, the days and the note',
        (tester) async {
      await pump(tester, const HrWfhAllowancesScreen());
      await tester.tap(find.text('Suresh Yadav').last);
      await tester.pumpAndSettle();
      expect(find.text('Work from home · Suresh Yadav'), findsOneWidget);
      expect(find.text('Days a month'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      await tester.tap(find.text('Work from home enabled'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('One day fewer'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '  Painted.  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Save allowance'));
      await tester.pumpAndSettle();
      verify(() => repo.setWfhAllowance(
            employeeId: 'e1',
            enabled: false,
            monthlyLimitDays: 3,
            note: 'Painted.',
          )).called(1);
      expect(find.text('Allowance saved.'), findsOneWidget);
    });

    testWidgets('Add searches the directory, then opens the editor',
        (tester) async {
      await pump(tester, const HrWfhAllowancesScreen());
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Add an employee'));
      await tester.pumpAndSettle();
      expect(find.text('Enable work from home'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Sur');
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pumpAndSettle();
      verify(() => repo.directory(
          query: 'Sur', branchId: null, departmentId: null)).called(1);
      await tester.tap(find.text('Suresh Yadav').last);
      await tester.pumpAndSettle();
      expect(find.text('Work from home · Suresh Yadav'), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Save allowance'));
      await tester.pumpAndSettle();
      verify(() => repo.setWfhAllowance(
            employeeId: 'e1',
            enabled: true,
            monthlyLimitDays: 4,
            note: null,
          )).called(1);
    });

    testWidgets('the truncated list says so', (tester) async {
      when(() => repo.wfhAllowances(query: any(named: 'query'))).thenAnswer(
          (_) async => HrWfhAllowancePage(rows: [_allowance], truncated: true));
      await pump(tester, const HrWfhAllowancesScreen());
      expect(find.text('Showing the first 200. Search to narrow the list.'),
          findsOneWidget);
    });

    testWidgets('the error and empty states', (tester) async {
      when(() => repo.wfhAllowances(query: any(named: 'query')))
          .thenThrow(const ServerFailure('Allowances unavailable.'));
      await pump(tester, const HrWfhAllowancesScreen());
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Allowances unavailable.'), findsOneWidget);

      when(() => repo.wfhAllowances(query: any(named: 'query')))
          .thenAnswer((_) async =>
              const HrWfhAllowancePage(rows: [], truncated: false));
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const HrWfhAllowancesScreen());
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(
          find.text('No employee has work from home yet. Add one with the '
              'button below.'),
          findsOneWidget);
    });
  });

  group('Leaders', () {
    testWidgets('the kit order: Refresh, the counts, the approval queue',
        (tester) async {
      await pump(tester, const LeadersScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Leaders'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('Organisation at a glance'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Refresh'), findsOneWidget);
      expect(find.byType(TeamMetricTile), findsNWidgets(5));
      expect(find.text('HEADCOUNT'), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
      expect(find.text('IN TODAY'), findsOneWidget);
      expect(find.text('50'), findsOneWidget);
      expect(find.text('NOT IN'), findsOneWidget);
      expect(find.text('ON LEAVE'), findsOneWidget);
      expect(find.text('OFF THIS WEEK'), findsOneWidget);
      expect(find.text('Approval queue'), findsOneWidget);
      expect(find.text('7 pending · 5 attendance · 2 leave'), findsOneWidget);
      expect(
          tester.widget<TeamPill>(
              find.widgetWithText(TeamPill, 'Oldest waiting 3 days')).tone,
          TeamPillTone.warning);
      expect(find.byType(TeamFadeButton), findsNothing);
      // Refresh is the first row, over the counts.
      expect(
          tester.getTopLeft(find.text('Refresh')).dy,
          lessThan(tester.getTopLeft(find.text('HEADCOUNT')).dy));
    });

    testWidgets('Refresh asks again', (tester) async {
      await pump(tester, const LeadersScreen());
      await tester.tap(find.widgetWithText(TeamListRow, 'Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.leadersOverview()).called(2);
    });

    testWidgets('a failed load is the error with Retry', (tester) async {
      when(() => repo.leadersOverview())
          .thenThrow(const ServerFailure('Overview unavailable.'));
      await pump(tester, const LeadersScreen());
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Overview unavailable.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    testWidgets('wfh $name at 320 x 568, text x3, keyboard up: no overflow',
        (tester) async {
      await pump(tester, const HrWfhAllowancesScreen(),
          dark: dark, size: const Size(320, 568), text: 3, keyboard: 260);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
      // The add sheet at x3 with the keyboard up: it fits, never overflows.
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Add an employee'));
      await tester.pumpAndSettle();
      expect(find.text('Enable work from home'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaders $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester, const LeadersScreen(),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }
}
