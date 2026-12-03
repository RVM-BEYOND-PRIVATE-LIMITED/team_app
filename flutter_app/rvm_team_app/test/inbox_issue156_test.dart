// team_app #156, build plan step 21: the Inbox tab and the faculty
// attendance inbox as template passes (kit team.inbox): the kit's look and
// order, the real strings, data and handlers.
//
// What these pin:
// - Inbox: the tab's shell header with Refresh; the summary as a kit row
//   (outstanding, unread, the new / all-read pill) then the tasks as rows
//   in one card (the title, crossed out when done; where and who; Overdue
//   or the priority as a pill under the words); no fade; a row opens the
//   task's sheet, whose Mark seen, Mark done / Reopen and Mark in progress
//   send their events; the loading blocks (no spinner), the error with
//   Retry, no tasks; a pull that waits for the answer; Refresh.
// - Faculty: the day's summary row with its remarks pill, "Today's
//   batches" with "All batches", the classes as rows in one card (Mark /
//   Marked / Covered pills), a row opening its marking, Join its own button;
//   no class today: the empty state and "Open all my batches".
// - Each at 320 x 568 at text x3, light and dark (the task sheet too, with
//   the keyboard up): no exception, the last thing reachable.

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/inbox/bloc/task_action_bloc.dart';
import 'package:rvm_team_app/features/inbox/faculty_attendance_inbox.dart';
import 'package:rvm_team_app/features/inbox/inbox_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockTaskActionBloc extends MockBloc<TaskActionEvent, TaskActionState>
    implements TaskActionBloc {}

const _inbox = PriorityInbox(
  outstanding: 2,
  unread: 1,
  tasks: [
    PriorityTask(
      id: 't1',
      title: 'Call the parents of the new batch',
      priority: 'urgent',
      locationName: 'Test Centre',
      assignedByName: 'Test Head',
      overdue: true,
      notes: 'Before the weekend.',
    ),
    PriorityTask(
      id: 't2',
      title: 'Send the weekly report',
      priority: 'high',
      assignedByName: 'Test Head',
      read: true,
    ),
    PriorityTask(
      id: 't3',
      title: 'Lab inventory',
      priority: 'normal',
      status: 'done',
    ),
  ],
);

FacultyDay _day({List<FacultySession>? sessions, int remarks = 2}) =>
    FacultyDay(
      date: '2026-11-25',
      sessions: sessions ??
          const [
            FacultySession(
              id: 'b1',
              name: 'Test_Morning_Batch',
              startTime: '09:00',
              endTime: '11:00',
              locationName: 'Test Centre',
              covered: false,
              students: 12,
              marked: false,
            ),
            FacultySession(
              id: 'b2',
              name: 'Test Online Batch',
              startTime: '14:00',
              meetLink: 'https://meet.example.test/abc',
              covered: true,
              students: 8,
              marked: true,
            ),
          ],
      pendingRemarks: remarks,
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
  setUpAll(() => registerFallbackValue(const TaskActionCleared()));

  late _MockTaskActionBloc actions;
  late List<String> pushed;

  setUp(() async {
    await getIt.reset();
    actions = _MockTaskActionBloc();
    when(() => actions.state).thenReturn(const TaskActionState());
    getIt.registerFactory<TaskActionBloc>(() => actions);
    pushed = [];
  });
  tearDown(() => getIt.reset());

  _MockTeamAuthBloc signedInAs(AppRole role) {
    final auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: role),
    ));
    return auth;
  }

  /// The tab under a router that records where it goes.
  Future<void> pumpTab(WidgetTester tester,
      {required AppRole role, bool dark = false}) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const InboxScreen()),
      GoRoute(
          path: '/work/batches',
          builder: (_, s) {
            pushed.add(s.uri.toString());
            return const Scaffold(body: Text('batches'));
          }),
      GoRoute(
          path: '/work/batch/:id/mark',
          builder: (_, s) {
            pushed.add(s.uri.toString());
            return const Scaffold(body: Text('marking'));
          }),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
      value: signedInAs(role),
      child: MaterialApp.router(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        routerConfig: router,
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// Scrolls the tab's list to [target] and checks it is whole on screen.
  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  Finder row(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(TeamListRow));

  group('inbox', () {
    void answerWith(LoadBloc<PriorityInbox> Function() make) =>
        getIt.registerFactory<InboxBloc>(make);

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the summary row, then the tasks in one card',
          (tester) async {
        answerWith(() => LoadBloc<PriorityInbox>(() async => _inbox));
        await pumpTab(tester, role: AppRole.admin, dark: dark);
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        expect(find.text('Inbox'), findsWidgets);
        expect(find.byTooltip('Refresh'), findsWidgets);
        expect(
            tester
                .widget<Scaffold>(find.byType(Scaffold).first)
                .backgroundColor,
            p.bg);

        // The summary, then the tasks, in order.
        final order = [
          find.text('2 outstanding'),
          find.text('1 unread · assigned to you'),
          find.text('1 new'),
          find.text('Call the parents of the new batch'),
          find.text('Test Centre · by Test Head'),
          find.text('Overdue'),
          find.text('Send the weekly report'),
          find.text('HIGH'),
          find.text('Lab inventory'),
          find.text('NORMAL'),
        ];
        for (var i = 1; i < order.length; i++) {
          expect(tester.getRect(order[i]).top,
              greaterThanOrEqualTo(tester.getRect(order[i - 1]).top),
              reason: '${order[i]} after ${order[i - 1]}');
        }
        // Two cards of kit rows: the summary and the three tasks.
        expect(find.byType(TeamListCard), findsNWidgets(2));
        expect(
            find.descendant(
                of: find.byType(TeamListCard).last,
                matching: find.byType(TeamListRow)),
            findsNWidgets(3));
        // No fade: the tab has no single main action.
        expect(find.byType(TeamFadeButton), findsNothing);
        // The pills' meanings.
        TeamPill pill(String label) =>
            tester.widget<TeamPill>(find.widgetWithText(TeamPill, label));
        expect(pill('1 new').tone, TeamPillTone.orange);
        expect(pill('Overdue').tone, TeamPillTone.danger);
        expect(pill('HIGH').tone, TeamPillTone.orange);
        expect(pill('NORMAL').tone, TeamPillTone.neutral);
        // Done: crossed out, the check on the yellow tint.
        expect(
            tester.widget<Text>(find.text('Lab inventory')).style?.decoration,
            TextDecoration.lineThrough);
        final check = tester.widget<TeamIconBadge>(find.descendant(
            of: row('Lab inventory'), matching: find.byType(TeamIconBadge)));
        expect(check.icon, Icons.check_rounded);
        expect(check.background, p.accentTint);
        // Words read on the card.
        expectReads(tester, find.text('Test Centre · by Test Head'),
            roles: [p.textMuted], background: p.surface, min: 4.5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568, text x3: the last task reachable',
          (tester) async {
        answerWith(() => LoadBloc<PriorityInbox>(() async => _inbox));
        smallPhone(tester);
        await pumpTab(tester, role: AppRole.admin, dark: dark);
        expect(tester.takeException(), isNull);
        await reach(tester, find.text('NORMAL'));
      });

      testWidgets('$name: the task sheet at 320 x 568, text x3, keyboard',
          (tester) async {
        answerWith(() => LoadBloc<PriorityInbox>(() async => _inbox));
        smallPhone(tester);
        await pumpTab(tester, role: AppRole.admin, dark: dark);
        await reach(tester, find.text('Call the parents of the new batch'));
        await tester.tap(find.text('Call the parents of the new batch'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pump();
        expect(tester.takeException(), isNull);
        final progress =
            find.widgetWithText(TeamTextButton, 'Mark in progress');
        await tester.ensureVisible(progress);
        await tester.pumpAndSettle();
        expect(tester.getRect(progress).bottom, lessThanOrEqualTo(568 - 300));
        // Stacked at x3, full width, 48 high at least.
        final seen =
            tester.getRect(find.widgetWithText(TeamOutlineButton, 'Mark seen'));
        final done =
            tester.getRect(find.widgetWithText(TeamDarkButton, 'Mark done'));
        expect(done.top, greaterThan(seen.bottom));
        expect(seen.height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a row opens its sheet; each action sends its event',
        (tester) async {
      answerWith(() => LoadBloc<PriorityInbox>(() async => _inbox));
      await pumpTab(tester, role: AppRole.admin);
      await tester.tap(find.text('Call the parents of the new batch'));
      await tester.pumpAndSettle();
      // The sheet: its title, who and where, the notes, the actions.
      expect(
          find.widgetWithText(
              TeamSheetHeader, 'Call the parents of the new batch'),
          findsOneWidget);
      expect(find.text('Test Centre · Set by Test Head'), findsOneWidget);
      expect(find.text('Before the weekend.'), findsOneWidget);
      Future<void> press(Finder kit) async {
        await tester.tap(find.descendant(
            of: kit,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
        await tester.pump();
      }

      await press(find.widgetWithText(TeamOutlineButton, 'Mark seen'));
      await press(find.widgetWithText(TeamDarkButton, 'Mark done'));
      await press(find.widgetWithText(TeamTextButton, 'Mark in progress'));
      final sent = verify(() => actions.add(captureAny())).captured;
      expect(sent[0], isA<TaskAcknowledged>());
      expect((sent[1] as TaskStatusChanged).status, 'done');
      expect((sent[2] as TaskStatusChanged).status, 'in_progress');
      expect(
          sent.every((e) => switch (e) {
                TaskAcknowledged(:final id) => id == 't1',
                TaskStatusChanged(:final id) => id == 't1',
                _ => false,
              }),
          isTrue);
    });

    testWidgets('a done task: Reopen, and no Mark in progress', (tester) async {
      answerWith(() => LoadBloc<PriorityInbox>(() async => _inbox));
      await pumpTab(tester, role: AppRole.admin);
      await tester.tap(find.text('Lab inventory'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TeamDarkButton, 'Reopen'), findsOneWidget);
      expect(find.text('Mark in progress'), findsNothing);
      await tester.tap(find.descendant(
          of: find.widgetWithText(TeamDarkButton, 'Reopen'),
          matching: find.byType(FilledButton)));
      await tester.pump();
      final sent = verify(() => actions.add(captureAny())).captured.single
          as TaskStatusChanged;
      expect(sent.status, 'open');
    });

    testWidgets('loading: the kit blocks, no spinner; then the error',
        (tester) async {
      final answer = Completer<PriorityInbox>();
      answerWith(() => LoadBloc<PriorityInbox>(() => answer.future));
      await pumpTab(tester, role: AppRole.admin);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      answer.completeError(const UnknownFailure());
      await tester.pumpAndSettle();
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('no tasks: the empty state', (tester) async {
      answerWith(() => LoadBloc<PriorityInbox>(
          () async => const PriorityInbox(tasks: [], outstanding: 0)));
      await pumpTab(tester, role: AppRole.admin);
      expect(find.text('No tasks right now.'), findsOneWidget);
      expect(find.text('All read'), findsOneWidget);
      expect(
          tester
              .widget<TeamPill>(find.widgetWithText(TeamPill, 'All read'))
              .tone,
          TeamPillTone.success);
    });

    testWidgets('a pull waits for the answer; Refresh reloads', (tester) async {
      var calls = 0;
      Completer<PriorityInbox>? next;
      answerWith(() => LoadBloc<PriorityInbox>(() {
            calls++;
            if (calls == 1) return Future.value(_inbox);
            next = Completer<PriorityInbox>();
            return next!.future;
          }));
      await pumpTab(tester, role: AppRole.admin);
      expect(calls, 1);
      await tester.fling(
          find.text('2 outstanding'), const Offset(0, 400), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(calls, 2);
      // Still waiting: the indicator is up.
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      next!.complete(_inbox);
      await tester.pumpAndSettle();
      expect(find.byType(RefreshProgressIndicator), findsNothing);

      await tester.tap(find.byTooltip('Refresh').first);
      await tester.pump();
      expect(calls, 3);
      next!.complete(_inbox);
      await tester.pumpAndSettle();
    });
  });

  group('faculty', () {
    void answerWith(FacultyDay day) =>
        getIt.registerFactory<LoadBloc<FacultyDay>>(
            () => LoadBloc<FacultyDay>(() async => day));

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the summary, Today\'s batches, the classes',
          (tester) async {
        answerWith(_day());
        await pumpTab(tester, role: AppRole.faculty, dark: dark);
        expect(find.byType(FacultyAttendanceInbox), findsOneWidget);
        final order = [
          find.text('1 of 2 marked today'),
          find.text('This month 75% · 20 active students'),
          find.text('2 remarks due'),
          find.text("Today's batches"),
          find.text('Test Morning Batch'),
          find.text('09:00–11:00 · Test Centre · 12 students'),
          find.text('Mark'),
          find.text('Test Online Batch'),
          find.text('Covered'),
          find.text('Marked'),
        ];
        for (var i = 1; i < order.length; i++) {
          expect(tester.getRect(order[i]).top,
              greaterThanOrEqualTo(tester.getRect(order[i - 1]).top),
              reason: '${order[i]} after ${order[i - 1]}');
        }
        TeamPill pill(String label) =>
            tester.widget<TeamPill>(find.widgetWithText(TeamPill, label));
        expect(pill('2 remarks due').tone, TeamPillTone.warning);
        expect(pill('Mark').tone, TeamPillTone.orange);
        expect(pill('Marked').tone, TeamPillTone.success);
        expect(pill('Covered').tone, TeamPillTone.info);
        expect(
            find.widgetWithText(TeamTextButton, 'All batches'), findsOneWidget);
        // Join only for the class with a link, its own button.
        expect(find.widgetWithText(TeamTextButton, 'Join'), findsOneWidget);
        expect(
            find.descendant(
                of: row('Test Online Batch'),
                matching: find.widgetWithText(TeamTextButton, 'Join')),
            findsNothing);
        expect(find.byType(TeamFadeButton), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568, text x3: the last class reachable',
          (tester) async {
        answerWith(_day());
        smallPhone(tester);
        await pumpTab(tester, role: AppRole.faculty, dark: dark);
        expect(tester.takeException(), isNull);
        await reach(tester, find.text('Marked'));
        await reach(tester, find.widgetWithText(TeamTextButton, 'Join'));
      });

      testWidgets('$name: no class today at 320 x 568, text x3',
          (tester) async {
        answerWith(_day(sessions: const [], remarks: 0));
        smallPhone(tester);
        await pumpTab(tester, role: AppRole.faculty, dark: dark);
        expect(tester.takeException(), isNull);
        await reach(tester,
            find.widgetWithText(TeamOutlineButton, 'Open all my batches'));
      });
    }

    testWidgets('a class opens its marking', (tester) async {
      answerWith(_day());
      await pumpTab(tester, role: AppRole.faculty);
      await tester.tap(find.text('Test Morning Batch'));
      await tester.pumpAndSettle();
      expect(pushed, ['/work/batch/b1/mark']);
    });

    testWidgets('All batches opens the list', (tester) async {
      answerWith(_day());
      await pumpTab(tester, role: AppRole.faculty);
      await tester.tap(find.descendant(
          of: find.widgetWithText(TeamTextButton, 'All batches'),
          matching: find.byType(TextButton)));
      await tester.pumpAndSettle();
      expect(pushed, ['/work/batches']);
    });

    testWidgets('no class today: the empty state and Open all my batches',
        (tester) async {
      answerWith(_day(sessions: const [], remarks: 0));
      await pumpTab(tester, role: AppRole.faculty);
      expect(find.text('No classes are scheduled for today.'), findsOneWidget);
      expect(find.text('On track'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.widgetWithText(TeamOutlineButton, 'Open all my batches'),
          matching: find.byType(OutlinedButton)));
      await tester.pumpAndSettle();
      expect(pushed, ['/work/batches']);
    });
  });
}
