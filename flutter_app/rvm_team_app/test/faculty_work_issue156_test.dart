// team_app #156, build plan step 27 (P3 faculty): mark attendance, marks, my
// batches, HOD, faculty indicators, interviews, faculty day and the online
// attendance screen (no kit drawing: needs design) as template passes.
//
// What these pin:
// - each screen's real words and handlers in the kit's look (dark app bar,
//   soft grey cards, kit pills and rows, one fade on the main action);
// - the absence-reason sheet owns its fields and closes cleanly (the
//   6dfeda0 controller-disposal pattern);
// - 320 x 568 at text x3, light and dark: no exception.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/hod/hod_screen.dart';
import 'package:rvm_team_app/features/marks/marks_screen.dart';
import 'package:rvm_team_app/features/work/bloc/absent_remark_bloc.dart';
import 'package:rvm_team_app/features/work/bloc/mark_attendance_bloc.dart';
import 'package:rvm_team_app/features/work/faculty_day_screen.dart';
import 'package:rvm_team_app/features/work/faculty_indicators_screen.dart';
import 'package:rvm_team_app/features/work/interviews_screen.dart';
import 'package:rvm_team_app/features/work/mark_attendance_screen.dart';
import 'package:rvm_team_app/features/work/my_batches_screen.dart';
import 'package:rvm_team_app/features/work/online_attendance_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

class _MockStage2Repository extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

const _studentA = ClassRosterStudent(
    id: 's1', fullName: 'Aarav Sharma', admissionNumber: 'ADM-001');
const _studentB = ClassRosterStudent(
  id: 's2',
  fullName: 'Diya Patel',
  admissionNumber: 'ADM-002',
  marked: 'absent',
  absentReason: 'Fever',
);

ClassRoster _roster({bool canEdit = true}) => ClassRoster(
      batchId: 'b1',
      batchName: 'CAD_Morning_Batch',
      date: '2026-10-26',
      alreadyMarked: !canEdit,
      canEdit: canEdit,
      students: const [_studentA, _studentB],
    );

final _day = FacultyDay(
  date: '2026-11-26',
  sessions: const [
    FacultySession(
      id: 'b1',
      name: 'Morning batch',
      startTime: '10:00',
      endTime: '11:00',
      locationName: 'Room 1',
      meetLink: 'https://meet.example/abc',
      covered: true,
      students: 12,
      marked: true,
    ),
  ],
  pendingRemarks: 1,
  sessionsToday: 2,
  markedToday: 1,
  todayPercentage: 50,
  monthExpected: 20,
  monthMarked: 18,
  monthPercentage: 90,
  activeStudents: 10,
  totalStudents: 12,
  sessionsWithoutAttendance: 1,
);

void main() {
  setUp(() async => getIt.reset());
  tearDown(getIt.reset);

  Widget app(Widget home, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: home,
      );

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  _MockTeamAuthBloc signedInAs(AppRole role, {String? facultyId}) {
    final auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: role, facultyId: facultyId),
    ));
    return auth;
  }

  group('mark attendance', () {
    late _MockEssRepository ess;

    setUp(() {
      ess = _MockEssRepository();
      getIt.registerSingleton<EssRepository>(ess);
      when(() => ess.classRoster(
              batchId: any(named: 'batchId'), date: any(named: 'date')))
          .thenAnswer((_) async => _roster(canEdit: false));
      getIt.registerFactoryParam<MarkAttendanceBloc, String, DateTime>(
          (batchId, date) =>
              MarkAttendanceBloc(ess, batchId: batchId, date: date));
    });

    testWidgets('the locked day is the kit notice; Save is off',
        (tester) async {
      await tester.pumpWidget(app(const MarkAttendanceScreen(
          batchId: 'b1', batchName: 'CAD_Morning_Batch')));
      await tester.pumpAndSettle();

      expect(find.text('CAD Morning Batch'), findsOneWidget);
      expect(find.byType(TeamNotice), findsOneWidget);
      expect(find.textContaining('The marks are locked'), findsOneWidget);
      expect(find.text('1 of 2 present'), findsNothing);
      expect(find.text('0 of 2 present'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNWidgets(2));
      expect(find.byTooltip('Absent reason'), findsOneWidget);
      final save = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Save attendance'));
      expect(save.onPressed, isNull);
      expect(tester.takeException(), isNull);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: 320 x 568 at text x3',
          (tester) async {
        smallPhone(tester);
        await tester.pumpWidget(app(
            const MarkAttendanceScreen(
                batchId: 'b1', batchName: 'CAD_Morning_Batch'),
            dark: dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the absent-reason sheet owns its fields and closes cleanly',
        (tester) async {
      getIt.registerFactory<AbsentRemarkBloc>(() => AbsentRemarkBloc(ess));
      await tester.pumpWidget(app(const MarkAttendanceScreen(
          batchId: 'b1', batchName: 'CAD_Morning_Batch')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Absent reason'));
      await tester.pumpAndSettle();
      expect(find.text('Reason for absence'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'Reason for absence'), 'Fever');
      await tester.pump();
      // Close the sheet while its fields are on screen; its controllers are
      // let go only with the sheet.
      Navigator.of(tester.element(find.byType(TextField).first)).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('marks', () {
    late _MockEssRepository ess;
    late _MockStage2Repository stage2;

    setUp(() {
      ess = _MockEssRepository();
      stage2 = _MockStage2Repository();
      getIt
        ..registerSingleton<EssRepository>(ess)
        ..registerSingleton<TeamStage2Repository>(stage2);
      when(() => ess.classRoster(
          batchId: any(named: 'batchId'),
          date: any(named: 'date'))).thenAnswer((_) async => _roster());
      when(() => stage2.batchTests(any())).thenAnswer((_) async => const [
            BatchTest(
              id: 't1',
              courseId: 'c1',
              moduleName: 'Module',
              maxMarks: 100,
              testDate: '2026-10-20',
              scores: [],
            ),
          ]);
    });

    testWidgets('the fields, earlier tests and the one fade', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
          const MarksScreen(batchId: 'b1', batchName: 'CAD_Morning_Batch')));
      await tester.pumpAndSettle();

      expect(find.text('CAD_Morning_Batch'), findsOneWidget);
      expect(find.text('Module'), findsOneWidget);
      expect(find.text('Course ID'), findsOneWidget);
      expect(find.text('Maximum marks'), findsOneWidget);
      expect(find.text('Earlier tests: Module 2026-10-20'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Save all marks'),
          findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('Low score'), findsNothing);

      await tester.tap(find.text('Save all marks'));
      await tester.pumpAndSettle();
      expect(find.text('Pick the course and the module.'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: 320 x 568 at text x3',
          (tester) async {
        smallPhone(tester);
        await tester.pumpWidget(app(
            const MarksScreen(batchId: 'b1', batchName: 'CAD_Morning_Batch'),
            dark: dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('my batches', () {
    testWidgets('the header, the search and a batch card', (tester) async {
      getIt.registerSingleton<MyBatchesBloc>(
          LoadBloc<List<TeamBatch>>(() async => const [
                TeamBatch(
                  id: 'b1',
                  name: 'ARTCAM_Morning',
                  skillName: 'ARTCAM',
                  facultyName: 'Mohit',
                  students: 5,
                  joinedCount: 5,
                  status: 'Active',
                  startTime: '10:00:00',
                  endTime: '13:00:00',
                  daysOfWeek: ['Monday', 'Wednesday', 'Friday'],
                  scheduleDays: [1, 2, 3, 4, 5],
                  startDate: '2026-05-01',
                  endDate: '2026-07-31',
                ),
              ]));
      await tester.pumpWidget(app(const MyBatchesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('My batches'), findsOneWidget);
      expect(find.text('Instructor portal & schedules'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search batch, skill or faculty'), findsOneWidget);
      expect(find.text('ARTCAM_Morning'), findsOneWidget);
      expect(find.text('View logs'), findsOneWidget);
      expect(find.byType(TeamCard), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: 320 x 568 at text x3',
          (tester) async {
        smallPhone(tester);
        getIt.registerSingleton<MyBatchesBloc>(
            LoadBloc<List<TeamBatch>>(() async => const [
                  TeamBatch(
                    id: 'b1',
                    name: 'ARTCAM_Morning',
                    skillName: 'ARTCAM',
                    facultyName: 'Mohit',
                    students: 5,
                    joinedCount: 5,
                    status: 'Active',
                  ),
                ]));
        await tester.pumpWidget(app(const MyBatchesScreen(), dark: dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('HOD', () {
    setUp(() {
      getIt
        ..registerFactory<HodOverviewBloc>(
            () => LoadBloc<HodOverview>(() async => const HodOverview(actions: [
                  HodAction(
                      key: 'marks',
                      label: 'Mark attendance',
                      detail: '2 batches',
                      count: 2,
                      severity: 'high'),
                ])))
        ..registerFactory<HodInterviewsBloc>(() => LoadBloc<List<HodInterview>>(
            () async => const [
                  HodInterview(
                    id: 'i1',
                    candidateName: 'Asha Test',
                    position: 'Faculty',
                    interviewDate: '2026-11-25',
                    slaBreached: true,
                  ),
                ],
            isEmpty: (l) => l.isEmpty));
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the to-do and the verdict',
          (tester) async {
        await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
          value: signedInAs(AppRole.hod),
          child: app(const HodScreen(), dark: dark),
        ));
        await tester.pumpAndSettle();

        expect(find.text('Faculty Development'), findsOneWidget);
        expect(find.text('To-do this month'), findsOneWidget);
        expect(find.text('Mark attendance'), findsOneWidget);
        expect(find.text('2 batches'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Interview verdicts'), findsOneWidget);
        expect(find.text('Asha Test'), findsOneWidget);
        expect(find.textContaining('SLA breached'), findsOneWidget);
        expect(find.widgetWithText(TeamDarkButton, 'Verdict'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('320 x 568 at text x3, dark', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
        value: signedInAs(AppRole.hod),
        child: app(const HodScreen(), dark: true),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('faculty indicators', () {
    setUp(() {
      getIt.registerFactoryParam<FacultyReportBloc, String, void>(
          (facultyId, _) =>
              LoadBloc<FacultyReport>(() async => const FacultyReport(
                    facultyId: 'f1',
                    percentage: 82.5,
                    batches: [
                      FacultyBatchReport(
                        batchId: 'b1',
                        batchName: 'ARTCAM_Morning',
                        studentCount: 5,
                        expectedSessions: 20,
                        markedSessions: 18,
                        attendancePercentage: 90,
                        missingSessions: 2,
                        isComplete: false,
                      ),
                    ],
                  )));
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the health and the batches',
          (tester) async {
        await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
          value: signedInAs(AppRole.faculty, facultyId: 'f1'),
          child: app(const FacultyIndicatorsScreen(), dark: dark),
        ));
        await tester.pumpAndSettle();

        expect(find.text('My indicators'), findsOneWidget);
        expect(find.text('My attendance health'), findsOneWidget);
        expect(find.text('82.5%'), findsOneWidget);
        expect(find.text('Target 80% · month to date'), findsOneWidget);
        expect(find.text('80%+'), findsOneWidget);
        expect(find.text('Batches'), findsOneWidget);
        expect(find.text('ARTCAM_Morning'), findsOneWidget);
        expect(find.text('18/20 sessions marked · 5 students'), findsOneWidget);
        expect(find.text('2 session(s) missing attendance'), findsOneWidget);
        expect(find.text('2 sessions not marked'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('320 x 568 at text x3, dark', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
        value: signedInAs(AppRole.faculty, facultyId: 'f1'),
        child: app(const FacultyIndicatorsScreen(), dark: true),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('interviews', () {
    setUp(() {
      getIt.registerFactory<InterviewsListBloc>(() => InterviewsListBloc(
            () async => [
              InterviewRound(
                id: 'r1',
                roundName: 'Technical round',
                scheduledAt: DateTime(2026, 11, 25, 10, 0),
                mode: 'Online',
                status: 'scheduled',
                candidateName: 'Asha Test',
                position: 'Faculty',
              ),
            ],
            isEmpty: (l) => l.isEmpty,
          ));
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the round and its two actions',
          (tester) async {
        await tester.pumpWidget(app(const InterviewsScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('Interviews'), findsOneWidget);
        expect(find.text('Asha Test'), findsOneWidget);
        expect(find.text('Technical round'), findsOneWidget);
        expect(find.text('Online'), findsOneWidget);
        expect(find.text('2026-11-25 10:00'), findsOneWidget);
        expect(find.widgetWithText(TeamOutlineButton, 'Record outcome'),
            findsOneWidget);
        expect(find.widgetWithText(TeamTextButton, "Can't make it"),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('320 x 568 at text x3, dark', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(const InterviewsScreen(), dark: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('faculty day', () {
    late _MockEssRepository ess;

    setUp(() {
      ess = _MockEssRepository();
      getIt.registerSingleton<EssRepository>(ess);
      when(() => ess.facultyDay(date: any(named: 'date')))
          .thenAnswer((_) async => _day);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: indicators and sessions',
          (tester) async {
        await tester.pumpWidget(app(const FacultyDayScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('My day'), findsOneWidget);
        expect(find.text('Indicators'), findsOneWidget);
        expect(find.text('Sessions today'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Sessions'), findsOneWidget);
        expect(find.text('Morning batch'), findsOneWidget);
        expect(find.text('10:00–11:00 · Room 1 · 12 students · covered'),
            findsOneWidget);
        expect(find.widgetWithText(TeamOutlineButton, 'Test marks'),
            findsOneWidget);
        expect(find.text('Marked'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('320 x 568 at text x3, dark', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(const FacultyDayScreen(), dark: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('online attendance (needs design)', () {
    late _MockStage2Repository stage2;

    setUp(() {
      stage2 = _MockStage2Repository();
      getIt
        ..registerSingleton<TeamStage2Repository>(stage2)
        ..registerSingleton<EssRepository>(_MockEssRepository());
      when(() => stage2.onlineClassesForBatch(any())).thenAnswer((_) async => [
            const OnlineClass(
              id: 'c1',
              batchId: 'b1',
              classDate: '2026-11-26',
              startTime: '10:00',
              endTime: '11:00',
            ),
          ]);
      when(() => stage2.onlineAttendance(any()))
          .thenAnswer((_) async => const OnlineAttendancePrefill(
                classId: 'c1',
                classDate: '2026-11-26',
                students: [
                  OnlineAttendanceStudent(
                      studentId: 's1',
                      name: 'Aarav Sharma',
                      secondsOnline: 1800,
                      suggested: 'present'),
                  OnlineAttendanceStudent(
                      studentId: 's2',
                      name: 'Diya Patel',
                      secondsOnline: 0,
                      feeHold: true),
                ],
                unmatched: [
                  OnlineUnmatched(
                      id: 'u1', displayName: 'Guest One', seconds: 900),
                ],
              ));
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the Meet list and the one fade',
          (tester) async {
        await tester.pumpWidget(app(
            const OnlineAttendanceScreen(batchId: 'b1', batchName: 'CAD'),
            dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('Online · CAD'), findsOneWidget);
        expect(find.textContaining('Meet list for 2026-11-26'), findsOneWidget);
        expect(find.text('Aarav Sharma'), findsOneWidget);
        expect(find.text('30 min online'), findsOneWidget);
        expect(find.text('Diya Patel'), findsOneWidget);
        expect(find.text('0 min online · Fee hold'), findsOneWidget);
        expect(find.text('People not matched to the roster'), findsOneWidget);
        expect(find.text('Guest One'), findsOneWidget);
        expect(find.text('15 min in Meet'), findsOneWidget);
        expect(find.widgetWithText(TeamTextButton, 'Match'), findsOneWidget);
        expect(find.widgetWithText(TeamFadeButton, 'Save online attendance'),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('320 x 568 at text x3, dark', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(
          const OnlineAttendanceScreen(batchId: 'b1', batchName: 'CAD'),
          dark: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
