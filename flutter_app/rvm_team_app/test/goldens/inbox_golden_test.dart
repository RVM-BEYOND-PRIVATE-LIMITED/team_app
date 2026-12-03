// team_app #156, build plan step 21: the Inbox tab (kit team.inbox, a
// template pass: the kit's look and order, the real strings and handlers).
//
// - inbox: the tab's shell header (the logo, Refresh), the summary row with
//   its "1 new" pill, the tasks as rows in one card (Overdue in crimson,
//   the priority pills, the done task crossed out on the yellow check);
// - inbox_faculty: a teacher's Inbox: the day's summary with "2 remarks
//   due", "Today's batches" with "All batches", the classes as rows (Mark,
//   Covered, Marked) and Join for the class with a Meet link.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/inbox/inbox_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

const _inbox = PriorityInbox(
  outstanding: 2,
  unread: 1,
  tasks: [
    PriorityTask(
      id: 't1',
      title: 'Call the parents of the new batch',
      priority: 'urgent',
      locationName: '[Centre]',
      assignedByName: '[Head]',
      overdue: true,
    ),
    PriorityTask(
      id: 't2',
      title: 'Send the weekly report',
      priority: 'high',
      assignedByName: '[Head]',
    ),
    PriorityTask(
        id: 't3', title: 'Lab inventory', priority: 'normal', status: 'done'),
  ],
);

const _day = FacultyDay(
  date: '2026-11-25',
  sessions: [
    FacultySession(
      id: 'b1',
      name: 'Morning_Batch',
      startTime: '09:00',
      endTime: '11:00',
      locationName: '[Centre]',
      covered: false,
      students: 12,
      marked: false,
    ),
    FacultySession(
      id: 'b2',
      name: 'Online Batch',
      startTime: '14:00',
      meetLink: 'https://meet.example.test/abc',
      covered: true,
      students: 8,
      marked: true,
    ),
  ],
  pendingRemarks: 2,
  sessionsToday: 2,
  markedToday: 1,
  todayPercentage: 50,
  monthExpected: 40,
  monthMarked: 30,
  monthPercentage: 75,
  activeStudents: 20,
  totalStudents: 22,
  sessionsWithoutAttendance: 1,
);

void main() {
  setUp(() async {
    await getIt.reset();
    getIt.registerFactory<InboxBloc>(
        () => LoadBloc<PriorityInbox>(() async => _inbox));
    getIt.registerFactory<LoadBloc<FacultyDay>>(
        () => LoadBloc<FacultyDay>(() async => _day));
  });
  tearDown(() => getIt.reset());

  Widget Function(Widget) signedInAs(AppRole role) => (app) {
        final auth = _MockTeamAuthBloc();
        when(() => auth.state).thenReturn(TeamAuthState(
          status: TeamAuthStatus.authenticated,
          identity: StaffIdentity(userId: 'u1', role: role),
        ));
        return BlocProvider<TeamAuthBloc>.value(value: auth, child: app);
      };

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('inbox $theme', (tester) async {
      await expectScreenGolden(tester, 'inbox',
          size: const Size(320, 640),
          screen: const InboxScreen(),
          dark: dark,
          wrap: signedInAs(AppRole.admin));
    });

    testWidgets('inbox_faculty $theme', (tester) async {
      await expectScreenGolden(tester, 'inbox_faculty',
          size: const Size(320, 640),
          screen: const InboxScreen(),
          dark: dark,
          wrap: signedInAs(AppRole.faculty));
    });
  }
}
