// team_app #156, build plan step 29 (fourth group): the WFH allowances (with
// its editor sheet) and the leaders' overview as template passes.
//
// - hr_wfh_allowances: the search box, the person as a kit row (the WFH pill,
//   the days a month, the note, the switch), "Add an employee";
// - wfh_editor: the sheet open (no kit drawing: "needs design");
// - leaders: "Refresh", the five counts as stat tiles, "Approval queue" with
//   the oldest wait as a warning pill.
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:core_bloc/core_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/bloc/wfh_allowances_bloc.dart';
import 'package:rvm_team_app/features/hr/hr_wfh_allowances_screen.dart';
import 'package:rvm_team_app/features/hr/leaders_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockEss extends Mock implements EssRepository {}

const _person = OrgCard(
  id: 'e1',
  fullName: 'Asha Test',
  employeeCode: 'RVM-0217',
  branch: BranchRef(id: 'b1', name: '[Branch]'),
  department: BranchRef(id: 'd1', name: '[Department]'),
  noticePeriod: false,
);

const _allowance = HrWfhAllowance(
  employeeId: 'e1',
  employee: _person,
  enabled: true,
  monthlyLimitDays: 4,
  note: '[The note the HR left.]',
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
  setUp(() {
    final repo = _MockEss();
    when(() => repo.wfhAllowances(query: any(named: 'query')))
        .thenAnswer((_) async => _page);
    when(() => repo.leadersOverview()).thenAnswer((_) async => _overview);
    getIt.registerSingleton<EssRepository>(repo);
    getIt.registerFactory<WfhAllowancesBloc>(() => WfhAllowancesBloc(repo));
    getIt.registerFactory<LoadBloc<LeadersOverview>>(
        () => LoadBloc<LeadersOverview>(() => repo.leadersOverview()));
  });
  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    testWidgets('hr_wfh_allowances ${dark ? 'dark' : 'light'}',
        (tester) async {
      await expectScreenGolden(tester, 'hr_wfh_allowances',
          size: const Size(320, 640),
          screen: const HrWfhAllowancesScreen(),
          dark: dark);
    });

    testWidgets('wfh_editor ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'wfh_editor',
          size: const Size(320, 760),
          screen: const HrWfhAllowancesScreen(),
          dark: dark, before: (tester) async {
        await tester.tap(find.text('Asha Test'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      });
    });

    testWidgets('leaders ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'leaders',
          size: const Size(320, 1000),
          screen: const LeadersScreen(),
          dark: dark);
    });
  }
}
