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
import 'package:rvm_team_app/data/repositories/team_faculty_repository.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/data/repositories/work_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/team_faculty_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/hod/hod_screen.dart';
import 'package:rvm_team_app/features/marks/marks_screen.dart';
import 'package:rvm_team_app/features/work/bloc/mark_attendance_bloc.dart';
import 'package:rvm_team_app/features/work/faculty_day_screen.dart';
import 'package:rvm_team_app/features/work/faculty_shared.dart';
import 'package:rvm_team_app/features/work/faculty_indicators_screen.dart';
import 'package:rvm_team_app/features/work/interviews_screen.dart';
import 'package:rvm_team_app/features/work/mark_attendance_screen.dart';
import 'package:rvm_team_app/features/work/my_batches_screen.dart';
import 'package:rvm_team_app/features/work/online_attendance_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

class _MockStage2Repository extends Mock implements TeamStage2Repository {}

class _MockWorkRepository extends Mock implements WorkRepository {}

class _MockFacultyRepository extends Mock implements TeamFacultyRepository {}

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
      date: '2026-11-26',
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

FacultyRoster _facultyRoster({bool canEdit = true}) => FacultyRoster.fromJson({
      'batch': {'id': 'b1', 'name': 'CAD_Morning_Batch', 'room': 'LAB 2'},
      'date': '2026-11-26',
      'already_marked': !canEdit,
      'can_edit': canEdit,
      'can_reopen': !canEdit,
      'marked_by': 'u1',
      'marked_at': '2026-11-26T05:00:00Z',
      'students': [
        {
          'id': 's1',
          'full_name': 'Aarav Sharma',
          'admission_number': 'ADM-001',
          'marked': 'present',
          'fee_hold': false,
          'attendance_pct': 70,
          'last_classes': [
            {'date': '2026-11-26', 'state': 'present'}
          ],
        },
        {
          'id': 's2',
          'full_name': 'Diya Patel',
          'admission_number': 'ADM-002',
          'marked': 'absent',
          'absent_reason': 'Fever',
          'fee_hold': false,
          'attendance_pct': 55,
          'last_classes': [
            {'date': '2026-11-26', 'state': 'absent'}
          ],
        },
      ],
    });

FacultyTestsReply _facultyTests() => FacultyTestsReply.fromJson({
      'batch_id': 'b1',
      'batch_name': 'CAD_Morning_Batch',
      'settings': {'marks_edit_hours': 48, 'low_score_pct': 40},
      'due_tests': [
        {'course_id': 'c1', 'course_name': 'CAD', 'module_no': 2, 'module_name': '3D Modelling'},
      ],
      'tests': [
        {
          'id': 't1',
          'batch_id': 'b1',
          'course_id': 'c1',
          'module_name': 'AutoCAD Basics',
          'max_marks': 20,
          'test_date': '2026-11-21',
          'entered_by_name': 'TEST faculty',
          'entered_at': '2026-11-21T05:00:00Z',
          'editable': true,
          'edit_until': '2026-11-23T05:00:00Z',
          'read_only': false,
          'module_status': 'completed',
          'past_module': false,
          'average_pct': 75,
          'scores': [],
        },
      ],
      'modules': [
        {
          'course_id': 'c1',
          'course_name': 'CAD',
          'short_name': 'CADX',
          'current_module': '3D Modelling',
          'next_untested': {'module_no': 2, 'name': '3D Modelling', 'next_untested': true},
          'modules': [
            {'module_no': 1, 'name': 'AutoCAD Basics', 'status': 'completed', 'tested': true},
            {'module_no': 2, 'name': '3D Modelling', 'status': 'in_progress', 'next_untested': true},
          ],
        },
      ],
    });

FacultyDayReply _facultyDay() => FacultyDayReply.fromJson({
      'date': '2026-11-26',
      'tests_due': [
        {'course_id': 'c1', 'course_name': 'CAD', 'module_no': 2, 'module_name': '3D Modelling'},
      ],
      'tests_due_count': 1,
      'sessions': [
        {
          'id': 'b1',
          'name': 'Morning batch',
          'start_time': '10:00',
          'end_time': '11:00',
          'location_name': 'Room 1',
          'covered': true,
          'original_faculty_name': 'Ravi',
          'covering_faculty_name': 'Arjun Dagar',
          'students': 12,
          'marked': true,
        },
      ],
      'shoots': [],
      'open_tickets': 0,
      'indicators': {
        'sessions_today': 2,
        'marked_today': 1,
        'today_percentage': 50,
        'month_expected': 20,
        'month_marked': 18,
        'month_percentage': 90,
        'active_students': 10,
        'total_students': 12,
        'sessions_without_attendance': 1,
      },
      'settings': {'marks_edit_hours': 48},
    });

FacultyWeekReply _facultyWeek({bool off = false}) => FacultyWeekReply.fromJson({
      'from': facultyIso(DateTime.now()),
      'to': facultyIso(DateTime.now().add(const Duration(days: 5))),
      'free_slots_available': true,
      'days': [
        {
          'date': facultyIso(DateTime.now()),
          'weekday': 'Today',
          'off': off,
          'sessions': [
            {
              'id': 'b1',
              'name': 'Morning batch',
              'start_time': '10:00',
              'end_time': '11:00',
              'covered': true,
              'original_faculty_name': 'Ravi',
              'covering_faculty_name': 'Arjun Dagar',
              'students': 12,
              'marked': true,
            },
          ],
          'shoots': [],
          'free_slots': [],
        },
      ],
    });

FacultyBatchList _facultyBatches() => FacultyBatchList.fromJson({
      'status': null,
      'counts': {'active': 1, 'upcoming': 0, 'completed': 0},
      'batches': [
        {
          'id': 'b1',
          'name': 'ARTCAM_Morning',
          'status': 'active',
          'start_time': '10:00',
          'end_time': '13:00',
          'days_of_week': ['Monday', 'Wednesday', 'Friday'],
          'room': 'LAB 2',
          'location_name': 'Faridabad',
          'students': 5,
          'roster_count': 5,
          'fee_hold_count': 0,
          'attendance_pct': 85,
          'course_short_codes': ['ARTCAM'],
          'courses': [
            {'id': 'c1', 'name': 'ARTCAM', 'short_name': 'ARTCAM', 'modules_total': 2, 'modules_tested': 1, 'progress_pct': 50, 'next_test_module': '3D Modelling'},
          ],
        },
      ],
    });

FacultyHealthReply _facultyHealth() => FacultyHealthReply.fromJson({
      'filter': 'all',
      'counts': {'all': 2, 'under_75': 1, 'streak': 1, 'low_score': 0},
      'thresholds': {'attendance_under_pct': 75, 'absent_streak': 3, 'low_score_pct': 40},
      'students': [
        {
          'id': 's1',
          'name': 'Aarav Sharma',
          'admission_number': 'ADM-001',
          'batch_names': ['ARTCAM Morning'],
          'attendance_pct': 70,
          'absent_streak': 3,
          'low_score_pct': null,
          'reasons': ['under_75', 'absent_streak'],
          'am_told': false,
        },
      ],
    });

_MockFacultyRepository _faculty() {
  final repo = _MockFacultyRepository();
  setFacultyRepositoryForTesting(repo);
  when(() => repo.roster(any(), date: any(named: 'date')))
      .thenAnswer((_) async => _facultyRoster());
  when(() => repo.tests(any())).thenAnswer((_) async => _facultyTests());
  when(() => repo.day(date: any(named: 'date')))
      .thenAnswer((_) async => _facultyDay());
  when(() => repo.week(from: any(named: 'from'), to: any(named: 'to')))
      .thenAnswer((_) async => _facultyWeek());
  when(() => repo.batches(status: any(named: 'status')))
      .thenAnswer((_) async => _facultyBatches());
  when(() => repo.studentsHealth(filter: any(named: 'filter')))
      .thenAnswer((_) async => _facultyHealth());
  return repo;
}

void main() {
  setUp(() async => getIt.reset());
  tearDown(() {
    setFacultyRepositoryForTesting(null);
    getIt.reset();
  });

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
    late _MockStage2Repository stage2;

    setUp(() {
      ess = _MockEssRepository();
      stage2 = _MockStage2Repository();
      getIt
        ..registerSingleton<EssRepository>(ess)
        ..registerSingleton<TeamStage2Repository>(stage2);
      when(() => ess.classRoster(
              batchId: any(named: 'batchId'), date: any(named: 'date')))
          .thenAnswer((_) async => _roster());
      when(() => ess.myTickets()).thenAnswer((_) async => const []);
      when(() => stage2.onlineClassesForBatch(any()))
          .thenAnswer((_) async => const []);
      getIt.registerFactoryParam<MarkAttendanceBloc, String, DateTime>(
          (batchId, date) =>
              MarkAttendanceBloc(ess, batchId: batchId, date: date));
    });

    testWidgets('P/A rows, Save off until every student is marked',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const MarkAttendanceScreen(
          batchId: 'b1', batchName: 'CAD_Morning_Batch')));
      await tester.pumpAndSettle();

      expect(find.text('Attendance'), findsOneWidget);
      expect(find.textContaining('CAD Morning Batch'), findsOneWidget);
      expect(find.text('Present'), findsOneWidget);
      expect(find.text('Absent'), findsOneWidget);
      expect(find.text('Fee hold'), findsOneWidget);
      expect(find.text('P'), findsNWidgets(2));
      expect(find.text('A'), findsNWidgets(2));
      final save = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Save attendance'));
      expect(save.onPressed, isNull);

      await tester.tap(find.byTooltip('All present'));
      await tester.pumpAndSettle();
      final save2 = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Save attendance'));
      expect(save2.onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the locked day is a notice; Save stays off', (tester) async {
      when(() => ess.classRoster(
              batchId: any(named: 'batchId'), date: any(named: 'date')))
          .thenAnswer((_) async => _roster(canEdit: false));
      await tester.pumpWidget(app(const MarkAttendanceScreen(
          batchId: 'b1', batchName: 'CAD_Morning_Batch')));
      await tester.pumpAndSettle();

      expect(find.byType(TeamNotice), findsOneWidget);
      expect(find.textContaining('You can change it until 23:59'), findsOneWidget);
      final save = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Save attendance'));
      expect(save.onPressed, isNull);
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
      _faculty();
      when(() => ess.classRoster(
          batchId: any(named: 'batchId'),
          date: any(named: 'date'))).thenAnswer((_) async => _roster());
      when(() => stage2.batchTests(any())).thenAnswer((_) async => const [
            BatchTest(
              id: 't1',
              courseId: 'c1',
              moduleName: 'Module',
              maxMarks: 20,
              testDate: '2026-10-20',
              scores: [],
            ),
          ]);
    });

    testWidgets('the module, max, date, AB and the one fade', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(
          const MarksScreen(batchId: 'b1', batchName: 'CAD_Morning_Batch')));
      await tester.pumpAndSettle();

      expect(find.text('Test marks · CAD Morning Batch'), findsOneWidget);
      expect(find.text('Module'), findsOneWidget);
      expect(find.text('Maximum marks'), findsOneWidget);
      expect(find.text('Test date'), findsOneWidget);
      expect(find.text('AB'), findsNWidgets(2));
      expect(find.text('Marks'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Save all marks'),
          findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('Low score'), findsNothing);
      expect(find.text('Test due'), findsOneWidget);
      expect(find.text('Entered tests'), findsOneWidget);
      expect(find.text('3D Modelling'), findsWidgets);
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
    testWidgets('the search, the counts and a batch card', (tester) async {
      _faculty();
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
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search batch or course'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('ARTCAM Morning'), findsOneWidget);
      expect(find.text('Attendance log'), findsOneWidget);
      expect(find.byType(TeamCard), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: 320 x 568 at text x3',
          (tester) async {
        smallPhone(tester);
        _faculty();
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
    late _MockEssRepository ess;
    late _MockStage2Repository stage2;
    late _MockWorkRepository work;

    setUp(() {
      ess = _MockEssRepository();
      stage2 = _MockStage2Repository();
      work = _MockWorkRepository();
      getIt
        ..registerSingleton<EssRepository>(ess)
        ..registerSingleton<TeamStage2Repository>(stage2)
        ..registerSingleton<WorkRepository>(work);
      _faculty();
      when(() => stage2.absentStreaks()).thenAnswer((_) async => const [
            AbsentStreak(
              studentId: 's1',
              studentName: 'Aarav Sharma',
              admissionNumber: 'ADM-001',
              batchName: 'ARTCAM_Morning',
              lastAbsent: '2026-11-27',
              lastPresent: '2026-11-20',
            ),
          ]);
      when(() => stage2.batchTests(any())).thenAnswer((_) async => const []);
      when(() => work.batches()).thenAnswer((_) async => const [
            TeamBatch(id: 'b1', name: 'ARTCAM_Morning', students: 5),
          ]);
      when(() => ess.classRoster(
          batchId: any(named: 'batchId'),
          date: any(named: 'date'))).thenAnswer((_) async => _roster());
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the streaks and the filters',
          (tester) async {
        await tester.pumpWidget(app(const FacultyIndicatorsScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('Student health'), findsOneWidget);
        expect(find.textContaining('Under 75'), findsWidgets);
        expect(find.text('Streak 3+'), findsOneWidget);
        expect(find.text('Aarav Sharma'), findsOneWidget);
        expect(find.text('3 absent in a row'), findsOneWidget);
        expect(find.textContaining('Streak'), findsWidgets);
        expect(find.text('Low score'), findsWidgets);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('320 x 568 at text x3, dark', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(const FacultyIndicatorsScreen(), dark: true));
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
    late _MockStage2Repository stage2;

    setUp(() {
      ess = _MockEssRepository();
      stage2 = _MockStage2Repository();
      getIt
        ..registerSingleton<EssRepository>(ess)
        ..registerSingleton<TeamStage2Repository>(stage2);
      _faculty();
      when(() => ess.facultyDay(date: any(named: 'date')))
          .thenAnswer((_) async => _day);
      when(() => ess.myTickets()).thenAnswer((_) async => const []);
      when(() => stage2.onlineClassesToday())
          .thenAnswer((_) async => const []);
      when(() => stage2.myShoots()).thenAnswer((_) async => const []);
      when(() => stage2.absentStreaks()).thenAnswer((_) async => const []);
      when(() => ess.myLeaveRequests()).thenAnswer((_) async => const []);
    });

    testWidgets('approved leave replaces the now block', (tester) async {
      final faculty = _faculty();
      when(() => faculty.week(
              from: any(named: 'from'), to: any(named: 'to')))
          .thenAnswer((_) async => _facultyWeek(off: true));
      when(() => ess.myLeaveRequests()).thenAnswer((_) async => [
            EssRequest.fromJson({
              'id': 'l1',
              'family': 'leave',
              'type': 'cl',
              'status': 'approved',
              'day': facultyIso(DateTime.now()),
              'substitute_faculty_name': 'Arjun Dagar',
            }),
          ]);
      await tester.pumpWidget(app(const FacultyDayScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Approved leave'), findsOneWidget);
      expect(find.text('You are on leave today'), findsOneWidget);
      expect(find.textContaining('Covered by Arjun Dagar'), findsOneWidget);
      expect(find.text('Mark attendance'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the day at a glance',
          (tester) async {
        await tester.pumpWidget(app(const FacultyDayScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('My day'), findsOneWidget);
        expect(find.text('Classes'), findsOneWidget);
        expect(find.text('Students'), findsOneWidget);
        expect(find.text('To mark'), findsOneWidget);
        // The quick links sit at the end of the day's list; scroll them into
        // view so the check does not depend on how tall the platform lays
        // the rows out.
        await tester.scrollUntilVisible(
          find.text('Week timetable'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Week timetable'), findsOneWidget);
        expect(find.text('Tickets'), findsOneWidget);
        expect(find.text('Student health'), findsOneWidget);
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

  group('online attendance', () {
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
