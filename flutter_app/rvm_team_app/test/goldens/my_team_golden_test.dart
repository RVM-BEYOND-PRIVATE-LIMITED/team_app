// team_app #156, build plan step 21: the My Team tab (kit team.my_team, a
// template pass: the kit's look and order, the real strings and handlers)
// and the colleague's sheet (no kit drawing: the kit's parts, "needs
// design").
//
// - my_team: the tab's shell header (the logo, Search colleagues), Team
//   today (the filter chips, the people with In / Late / Not in), Off this
//   week, Hierarchy (Collapse all, the tree with the tonal expand buttons,
//   the You and Notice pills), on a 320 x 1100 phone;
// - colleague_sheet: the sheet over the tab: the tonal refresh, the
//   initials, the name as the h2, the role, the branch, Notice period, then
//   Details as a kit card.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/my_team/bloc/team_today_bloc.dart';
import 'package:rvm_team_app/features/my_team/my_team_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockTeamTodayBloc extends MockBloc<TeamTodayEvent, TeamTodayState>
    implements TeamTodayBloc {}

class _MockEssRepository extends Mock implements EssRepository {}

OrgCard _card(String id, String name,
        {String? designation, bool notice = false}) =>
    OrgCard(
      id: id,
      fullName: name,
      designation: designation,
      noticePeriod: notice,
      employeeCode: 'RVM/T/$id',
      department: const BranchRef(id: 'd1', name: '[Department]'),
      branch: const BranchRef(id: 'b1', name: '[Centre]'),
      employmentStatus: 'active',
    );

void main() {
  setUp(() async {
    await getIt.reset();
    final today = _MockTeamTodayBloc();
    when(() => today.state).thenReturn(TeamTodayState(
      status: LoadStatus.success,
      data: TeamTodayView(
        scope: 'reports',
        date: '2026-11-25',
        filter: 'all',
        all: 3,
        notIn: 1,
        late: 1,
        onLeave: 0,
        people: [
          TeamPerson(
              card: _card('p1', 'Asha Test', designation: 'Faculty'),
              state: 'in',
              late: false),
          TeamPerson(
              card: _card('p2', 'Bala Test', designation: 'Counsellor'),
              state: 'in',
              late: true),
          TeamPerson(
              card: _card('p3', 'Chitra Test'), state: 'not_in', late: false),
        ],
      ),
    ));
    getIt.registerFactory<TeamTodayBloc>(() => today);
    getIt.registerFactory<LoadBloc<TeamOffWeek>>(
        () => LoadBloc<TeamOffWeek>(() async => TeamOffWeek(
              from: '2026-11-23',
              to: '2026-11-29',
              scope: 'reports',
              people: [
                OffWeekPerson(
                    card: _card('p4', 'Dev Test'), days: const ['Mon', 'Tue']),
              ],
            )));
    getIt.registerFactory<LoadBloc<OrgView>>(() => LoadBloc<OrgView>(
          () async => OrgView(
            managerChain: const [],
            reportsToCeoNotRecorded: false,
            peers: const [],
            directReportCount: 0,
            directReports: const [],
            departmentPeople: const [],
            tree: [
              OrgNode(
                  card: _card('m1', 'Head Test', designation: 'Branch head'),
                  isMe: false,
                  children: [
                    OrgNode(
                        card: _card('u1', 'Self Test', designation: 'Admin'),
                        isMe: true,
                        children: [
                          OrgNode(
                              card: _card('r1', 'Report Test',
                                  designation: 'Faculty', notice: true),
                              isMe: false),
                        ]),
                  ]),
            ],
          ),
        ));
    final ess = _MockEssRepository();
    when(() => ess.colleagueProfile(any()))
        .thenAnswer((_) async => ColleagueProfile(
              person: _card('p1', 'Asha Test',
                  designation: 'Faculty', notice: true),
              // No joining date: its anniversary line counts the years
              // to today, which would change the image every year.
              dateOfBirth: '1990-08-21',
              bloodGroup: 'B+',
            ));
    when(() => ess.myPraise(employeeId: any(named: 'employeeId')))
        .thenAnswer((_) async => const PraisePage(praise: [], badges: []));
    getIt.registerSingleton<EssRepository>(ess);
  });
  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('my_team $theme', (tester) async {
      await expectScreenGolden(tester, 'my_team',
          size: const Size(320, 1100),
          screen: const MyTeamScreen(),
          dark: dark);
    });

    testWidgets('colleague_sheet $theme', (tester) async {
      await expectScreenGolden(tester, 'colleague_sheet',
          size: const Size(320, 640),
          screen: const MyTeamScreen(),
          dark: dark, before: (tester) async {
        await tester.tap(find.text('Asha Test'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
      });
    });
  }
}
