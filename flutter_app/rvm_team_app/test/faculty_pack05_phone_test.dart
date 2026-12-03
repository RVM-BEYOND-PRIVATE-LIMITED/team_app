import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_faculty_repository.dart';
import 'package:rvm_team_app/domain/team_faculty_models.dart';
import 'package:rvm_team_app/features/marks/marks_screen.dart';
import 'package:rvm_team_app/features/work/batch_detail_screen.dart';
import 'package:rvm_team_app/features/work/faculty_day_screen.dart';
import 'package:rvm_team_app/features/work/faculty_indicators_screen.dart';
import 'package:rvm_team_app/features/work/faculty_shared.dart';
import 'package:rvm_team_app/features/work/faculty_ticket_screen.dart';
import 'package:rvm_team_app/features/work/faculty_tickets_screen.dart';
import 'package:rvm_team_app/features/work/faculty_week_screen.dart';
import 'package:rvm_team_app/features/work/my_batches_screen.dart';
import 'package:rvm_team_app/features/work/raise_ticket_screen.dart';
import 'package:rvm_team_app/features/work/shoot_detail_screen.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockFacultyRepository extends Mock implements TeamFacultyRepository {}

DateTime _fixedNow() => DateTime(2026, 11, 30, 10, 30);

final _dayJson = {
  'date': '2026-11-30',
  'tests_due': [
    {
      'course_id': 'c1',
      'course_name': 'CAD',
      'course_short_name': 'CADX',
      'module_no': 2,
      'module_name': '3D Modelling',
    },
  ],
  'tests_due_count': 1,
  'sessions': [
    {
      'id': 'b1',
      'name': 'Morning batch',
      'start_time': '10:00',
      'end_time': '11:00',
      'location_name': 'Room 1',
      'room': 'LAB 2',
      'covered': true,
      'original_faculty_name': 'Ravi',
      'covering_faculty_name': 'Asha',
      'students': 12,
      'marked': true,
      'marked_at': '2026-11-30T05:00:00Z',
      'tests_due': [
        {
          'course_id': 'c1',
          'course_name': 'CAD',
          'module_no': 2,
          'module_name': '3D Modelling',
        },
      ],
    },
  ],
  'shoots': [],
  'open_tickets': 3,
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
};

final _weekJson = {
  'from': '2026-11-30',
  'to': '2026-12-05',
  'free_slots_available': true,
  'days': [
    {
      'date': '2026-11-30',
      'weekday': 'Monday',
      'off': false,
      'sessions': [
        {
          'id': 'b1',
          'name': 'Morning batch',
          'start_time': '10:00',
          'end_time': '11:00',
          'room': 'LAB 2',
          'covered': false,
          'students': 12,
          'marked': false,
        },
        {
          'id': 'b2',
          'name': 'Cover batch',
          'start_time': '12:00',
          'end_time': '13:00',
          'covered': true,
          'original_faculty_name': 'Ravi',
          'covering_faculty_name': 'Asha',
          'students': 8,
          'marked': false,
        },
      ],
      'shoots': [
        {
          'id': 'sh1',
          'card_id': 'c1',
          'title': 'Shoot',
          'day': '2026-11-30',
          'start_time': '14:00',
          'minutes': 60,
          'place': 'Lab 2',
          'prepare': 'Clean',
          'status': 'upcoming',
          'people': [],
        },
      ],
      'free_slots': [
        {'day': '2026-11-30', 'start_time': '15:00', 'end_time': '16:00'},
      ],
    },
    {'date': '2026-12-01', 'weekday': 'Tuesday', 'off': true, 'sessions': [], 'shoots': [], 'free_slots': []},
  ],
};

final _batchListJson = {
  'status': null,
  'counts': {'active': 1, 'upcoming': 0, 'completed': 0},
  'batches': [
    {
      'id': 'b1',
      'name': 'VMC_Programming',
      'status': 'active',
      'start_time': '09:00',
      'end_time': '11:00',
      'days_of_week': ['Monday', 'Tuesday'],
      'room': 'LAB 2',
      'location_name': 'Faridabad',
      'students': 22,
      'roster_count': 22,
      'fee_hold_count': 2,
      'attendance_pct': 85.5,
      'course_short_codes': ['CADX', 'VMC'],
      'courses': [
        {
          'id': 'c1',
          'name': 'CAD',
          'short_name': 'CADX',
          'modules_total': 3,
          'modules_tested': 1,
          'progress_pct': 33,
          'next_test_module': '3D Modelling',
        },
      ],
    },
  ],
};

final _batchDetailJson = {
  'id': 'b1',
  'name': 'VMC_Programming',
  'status': 'active',
  'start_time': '09:00',
  'end_time': '11:00',
  'days_of_week': ['Monday'],
  'room': 'LAB 2',
  'location_name': 'Faridabad',
  'roster_count': 2,
  'joined_count': 2,
  'fee_hold_count': 1,
  'attendance_pct': 70,
  'courses': [
    {'id': 'c1', 'name': 'CAD', 'short_name': 'CADX'}
  ],
  'modules': [
    {
      'course_id': 'c1',
      'course_name': 'CAD',
      'short_name': 'CADX',
      'current_module': '3D Modelling',
      'next_untested': {'module_no': 2, 'name': '3D Modelling', 'next_untested': true},
      'modules': [
        {'module_no': 1, 'name': 'AutoCAD Basics', 'status': 'completed', 'tested': true, 'started': true},
        {'module_no': 2, 'name': '3D Modelling', 'status': 'in_progress', 'tested': false, 'started': true, 'next_untested': true},
        {'module_no': 3, 'name': 'CAM', 'status': 'not_started'},
      ],
    },
  ],
  'current_module': '3D Modelling',
  'next_test_module': '3D Modelling',
};

final _rosterJson = {
  'batch': {'id': 'b1', 'name': 'VMC_Programming', 'room': 'LAB 2', 'start_time': '09:00', 'end_time': '11:00'},
  'date': '2026-11-30',
  'already_marked': true,
  'can_edit': false,
  'can_reopen': true,
  'reopened': false,
  'marked_by': 'user-fac-1',
  'marked_at': '2026-11-30T05:00:00Z',
  'students': [
    {
      'id': 's1',
      'full_name': 'Aarav Sharma',
      'admission_number': 'ADM-001',
      'marked': 'present',
      'fee_hold': false,
      'attendance_pct': 70,
      'last_classes': [
        {'date': '2026-11-29', 'state': 'absent'},
        {'date': '2026-11-30', 'state': 'present'},
      ],
    },
    {
      'id': 's2',
      'full_name': 'Diya Patel',
      'admission_number': 'ADM-002',
      'marked': 'absent',
      'absent_reason': 'Fever',
      'fee_hold': true,
      'attendance_pct': 55,
      'last_classes': [
        {'date': '2026-11-30', 'state': 'absent'},
      ],
    },
  ],
};

final _historyJson = {
  'batch_id': 'b1',
  'batch_name': 'VMC_Programming',
  'days': ['2026-11-30', '2026-11-29'],
  'students': [
    {
      'id': 's1',
      'full_name': 'Aarav Sharma',
      'attendance_pct': 70,
      'dots': [
        {'date': '2026-11-29', 'state': 'absent'},
        {'date': '2026-11-30', 'state': 'present'},
      ],
    },
  ],
};

final _logJson = {
  'batch_id': 'b1',
  'batch_name': 'VMC_Programming',
  'days': [
    {
      'date': '2026-11-30',
      'present': 1,
      'absent': 1,
      'total': 2,
      'marked_by': 'user-fac-1',
      'marked_at': '2026-11-30T05:00:00Z',
      'can_edit': true,
    },
  ],
};

final _testsJson = {
  'batch_id': 'b1',
  'batch_name': 'VMC_Programming',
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
      'scores': [
        {'student_id': 's1', 'name': 'Aarav Sharma', 'marks': 15, 'absent': false, 'pct': 75},
      ],
    },
  ],
  'modules': [
    {
      'course_id': 'c1',
      'course_name': 'CAD',
      'short_name': 'CADX',
      'modules': [
        {'module_no': 1, 'name': 'AutoCAD Basics', 'status': 'completed', 'tested': true},
        {'module_no': 2, 'name': '3D Modelling', 'status': 'in_progress', 'next_untested': true},
        {'module_no': 3, 'name': 'CAM', 'status': 'not_started'},
      ],
      'current_module': '3D Modelling',
      'next_untested': {'module_no': 2, 'name': '3D Modelling', 'next_untested': true},
    },
  ],
};

final _healthJson = {
  'filter': 'under_75',
  'counts': {'all': 2, 'under_75': 1, 'streak': 1, 'low_score': 0},
  'thresholds': {'attendance_under_pct': 75, 'absent_streak': 3, 'low_score_pct': 40},
  'students': [
    {
      'id': 's1',
      'name': 'Aarav Sharma',
      'admission_number': 'ADM-001',
      'batch_names': ['VMC Programming'],
      'attendance_pct': 70,
      'absent_streak': 3,
      'low_score_pct': null,
      'reasons': ['under_75', 'absent_streak'],
      'am_told': false,
      'flagged_at': null,
    },
  ],
};

final _ticketsJson = {
  'tab': 'corrections',
  'counts': {'corrections': 1, 'tagged': 1, 'repairs': 1, 'total': 3},
  'corrections': [
    {
      'id': 'corr1',
      'student_id': 's1',
      'student_name': 'Aarav Sharma',
      'admission_number': 'ADM-001',
      'batch_id': 'b1',
      'batch_name': 'VMC Programming',
      'session_date': '2026-11-20',
      'reason': 'I was in the lab but not marked.',
      'status': 'open',
      'overdue': false,
    },
  ],
  'tagged': [
    {
      'id': 'tag1',
      'title': 'Was present on Friday',
      'summary': 'Sir main 9:20 pe aa gaya tha.',
      'status': 'Open',
      'category': 'Teaching',
      'message_count': 2,
      'open': true,
    },
  ],
  'repairs': [
    {
      'id': 'rep1',
      'asset_label': 'Laptop - Testbook',
      'problem_kind': 'machine_down',
      'impact': 'class_stopped',
      'description': 'The lab laptop does not start.',
      'status': 'open',
      'open': true,
      'infra_ticket_id': 'inf1',
    },
  ],
};

final _assetsJson = {
  'branch_id': 166,
  'assets': [
    {
      'id': 'a1',
      'asset_code': 'AS-00001',
      'asset_type': 'Laptop',
      'identifier': 'TEST-F05-ASSET',
      'make_model': 'Testbook',
      'quantity': 1,
      'holder_type': 'room',
      'holder_name': 'LAB 2',
      'place': 'LAB 2',
      'status': 'in_use',
    },
  ],
};

final _shootsJson = {
  'shoots': [
    {
      'id': 'sh1',
      'card_id': 'c1',
      'title': 'VMC setup explained',
      'day': '2026-12-01',
      'start_time': '13:45',
      'minutes': 60,
      'place': 'Lab 2',
      'prepare': 'VMC 1 clean, aluminium block clamped',
      'status': 'moved',
      'people': [
        {
          'employee_id': 'e1',
          'name': 'Sunil Bhati',
          'phone': '9876500166',
          'whatsapp_url': 'https://wa.me/919876500166',
        },
        {'employee_id': 'e2', 'name': 'Arjun Dagar'},
      ],
      'booked_by': {'employee_id': 'e3', 'name': 'Neha', 'phone': '9876500100'},
      'moved_by': {'employee_id': 'e3', 'name': 'Neha', 'phone': '9876500100'},
      'moved_at': '2026-11-28T05:00:00Z',
      'was_day': '2026-11-30',
      'was_start_time': '14:30',
      'was_minutes': 45,
      'progress': {'cuts': 3, 'live': 0},
    },
  ],
  'marketing_contacts': [],
};

void main() {
  late _MockFacultyRepository repo;

  setUp(() {
    repo = _MockFacultyRepository();
    setFacultyRepositoryForTesting(repo);
    when(() => repo.day(date: any(named: 'date')))
        .thenAnswer((_) async => FacultyDayReply.fromJson(_dayJson));
    when(() => repo.week(from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => FacultyWeekReply.fromJson(_weekJson));
    when(() => repo.batches(status: any(named: 'status')))
        .thenAnswer((_) async => FacultyBatchList.fromJson(_batchListJson));
    when(() => repo.batch(any()))
        .thenAnswer((_) async => FacultyBatchDetail.fromJson(_batchDetailJson));
    when(() => repo.roster(any(), date: any(named: 'date')))
        .thenAnswer((_) async => FacultyRoster.fromJson(_rosterJson));
    when(() => repo.rosterHistory(any(), limit: any(named: 'limit')))
        .thenAnswer((_) async => FacultyRosterHistory.fromJson(_historyJson));
    when(() => repo.attendanceLog(any(),
            limit: any(named: 'limit'), before: any(named: 'before')))
        .thenAnswer((_) async => FacultyAttendanceLog.fromJson(_logJson));
    when(() => repo.tests(any()))
        .thenAnswer((_) async => FacultyTestsReply.fromJson(_testsJson));
    when(() => repo.studentsHealth(filter: any(named: 'filter')))
        .thenAnswer((_) async => FacultyHealthReply.fromJson(_healthJson));
    when(() => repo.tickets(tab: any(named: 'tab')))
        .thenAnswer((_) async => FacultyTicketsReply.fromJson(_ticketsJson));
    when(() => repo.repair(any()))
        .thenAnswer((_) async => FacultyRepair.fromJson(
            (_ticketsJson['repairs'] as List).first as Map<String, dynamic>));
    when(() => repo.assets(
            status: any(named: 'status'),
            type: any(named: 'type'),
            q: any(named: 'q')))
        .thenAnswer((_) async => FacultyAssetsReply.fromJson(_assetsJson));
    when(() => repo.shoots())
        .thenAnswer((_) async => FacultyShootsReply.fromJson(_shootsJson));
    when(() => repo.decideCorrection(any(),
            approve: any(named: 'approve'),
            note: any(named: 'note'),
            key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.replyTagged(any(),
            message: any(named: 'message'), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.flagStudent(any(),
            reason: any(named: 'reason'),
            note: any(named: 'note'),
            key: any(named: 'key')))
        .thenAnswer((_) async => FacultyFlagReply.fromJson({
              'id': 'f1',
              'student_id': 's1',
              'reason': 'under_75',
              'am_told': true,
              'status': 'open',
            }));
    when(() => repo.createRepair(
          assetId: any(named: 'assetId'),
          problemKind: any(named: 'problemKind'),
          impact: any(named: 'impact'),
          description: any(named: 'description'),
          photoPath: any(named: 'photoPath'),
          key: any(named: 'key'),
        )).thenAnswer((_) async => FacultyRepair.fromJson({
          'id': 'rep2',
          'asset_label': 'Laptop - Testbook',
          'problem_kind': 'machine_down',
          'impact': 'class_stopped',
          'description': 'Alarm 1001',
          'status': 'open',
          'open': true,
        }));
  });

  tearDown(() => setFacultyRepositoryForTesting(null));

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

  group('my day', () {
    testWidgets('tests due and covered-by names', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(FacultyDayScreen(clock: _fixedNow)));
      await tester.pumpAndSettle();

      expect(find.text('My day'), findsOneWidget);
      expect(find.text('Test due'), findsWidgets);
      expect(find.text('3D Modelling'), findsOneWidget);
      expect(find.textContaining('Covered by Asha'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('week timetable', () {
    testWidgets('the grid, free slots and covering names', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const FacultyWeekScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Timetable'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Next week'), findsOneWidget);
      expect(find.text('Own batch'), findsOneWidget);
      expect(find.text('Covering'), findsWidgets);
      expect(find.text('Shoot'), findsWidgets);
      expect(find.text('Free'), findsWidgets);
      expect(find.text('Off'), findsWidgets);
      expect(find.textContaining('Cover · Ravi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(const FacultyWeekScreen(), dark: true));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('batch cards', () {
    testWidgets('short codes, room, module progress and fee holds',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const MyBatchesScreen()));
      await tester.pumpAndSettle();

      expect(find.text('My batches'), findsOneWidget);
      expect(find.textContaining('CADX'), findsWidgets);
      expect(find.textContaining('LAB 2'), findsOneWidget);
      expect(find.textContaining('Faridabad'), findsOneWidget);
      expect(find.textContaining('modules tested'), findsOneWidget);
      expect(find.textContaining('2 fee hold'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('batch page', () {
    testWidgets('roster percentage, dots, modules, test author and reopen',
        (tester) async {
      tester.view.physicalSize = const Size(390, 2800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(BatchDetailScreen(
          batchId: 'b1', batchName: 'VMC_Programming', clock: _fixedNow)));
      await tester.pumpAndSettle();

      expect(find.text('VMC Programming'), findsOneWidget);
      expect(find.textContaining('Attendance saved'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.text('Diya Patel'), findsOneWidget);
      expect(find.text('Reopen today\'s attendance'), findsOneWidget);
      expect(find.text('70%'), findsWidgets);
      expect(find.text('Fee hold'), findsWidgets);

      await tester.tap(find.text('Tests'));
      await tester.pumpAndSettle();
      expect(find.text('Syllabus'), findsOneWidget);
      expect(find.text('AutoCAD Basics'), findsWidgets);
      expect(find.text('Not started'), findsOneWidget);
      expect(find.text('Next test'), findsOneWidget);
      expect(find.textContaining('TEST faculty'), findsOneWidget);
      expect(find.text('Editable'), findsOneWidget);

      await tester.tap(find.text('Log'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Saved'), findsWidgets);
      expect(find.text('Can edit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(BatchDetailScreen(
          batchId: 'b1', batchName: 'VMC_Programming', clock: _fixedNow)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('marks', () {
    testWidgets('the next module prefills and the entered test carries its window',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(MarksScreen(
          batchId: 'b1', batchName: 'VMC_Programming', clock: _fixedNow)));
      await tester.pumpAndSettle();

      expect(find.text('Test marks · VMC Programming'), findsOneWidget);
      expect(find.text('Test due'), findsOneWidget);
      expect(find.text('Entered tests'), findsOneWidget);
      expect(find.text('AutoCAD Basics'), findsWidgets);
      expect(find.text('Editable'), findsOneWidget);
      expect(find.textContaining('TEST faculty'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('student health', () {
    testWidgets('under 75, streak, low score and flag to AM', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const FacultyIndicatorsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Student health'), findsOneWidget);
      expect(find.textContaining('Under 75'), findsWidgets);
      expect(find.textContaining('Streak'), findsWidgets);
      expect(find.text('Low score'), findsOneWidget);
      expect(find.text('70% attendance'), findsOneWidget);
      expect(find.text('3 absent in a row'), findsOneWidget);

      await tester.tap(find.text('Flag to AM'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Admin Manager is told'), findsOneWidget);
      await tester.tap(find.text('Flag to AM').last);
      await tester.pumpAndSettle();
      verify(() => repo.flagStudent('s1',
          reason: any(named: 'reason'),
          note: any(named: 'note'),
          key: any(named: 'key'))).called(1);
      expect(tester.takeException(), isNull);
    });
  });

  group('tickets', () {
    testWidgets('the three lists and Raise a lab ticket', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const FacultyTicketsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Tickets'), findsOneWidget);
      expect(find.text('Corrections'), findsWidgets);
      expect(find.text('Tagged'), findsOneWidget);
      expect(find.text('Repairs'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Raise a lab ticket'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a correction can be approved', (tester) async {
      tester.view.physicalSize = const Size(390, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const FacultyTicketScreen(ticketId: 'corr1')));
      await tester.pumpAndSettle();

      expect(find.text('Attendance correction'), findsOneWidget);
      expect(find.text('Aarav Sharma'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Approve'), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Approve'));
      await tester.pumpAndSettle();
      verify(() => repo.decideCorrection('corr1',
          approve: true,
          note: any(named: 'note'),
          key: any(named: 'key'))).called(1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tagged complaint can be replied to', (tester) async {
      tester.view.physicalSize = const Size(390, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const FacultyTicketScreen(ticketId: 'tag1')));
      await tester.pumpAndSettle();

      expect(find.text('Was present on Friday'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'I have spoken to the student.');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Send reply'));
      await tester.pumpAndSettle();
      verify(() => repo.replyTagged('tag1',
          message: 'I have spoken to the student.',
          key: any(named: 'key'))).called(1);
      expect(tester.takeException(), isNull);
    });
  });

  group('raise a lab ticket', () {
    testWidgets('picks an asset from the register and sends the repair',
        (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const RaiseTicketScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Raise a lab ticket'), findsOneWidget);
      expect(find.text('What is the problem?'), findsOneWidget);
      expect(find.text('Machine down'), findsOneWidget);
      expect(find.text('Can the class run?'), findsOneWidget);
      expect(find.text('Class stopped'), findsOneWidget);
      expect(find.text('Send to Admin Manager'), findsOneWidget);
      expect(find.textContaining('Asset Register'), findsWidgets);

      await tester.enterText(
          find.widgetWithText(TextField, 'Alarm 1001 after warm-up, spindle stops.'),
          'Alarm 1001');
      await tester.tap(find.text('Send to Admin Manager'));
      await tester.pumpAndSettle();
      expect(find.text('Repair raised'), findsOneWidget);
      verify(() => repo.createRepair(
            assetId: any(named: 'assetId'),
            problemKind: any(named: 'problemKind'),
            impact: any(named: 'impact'),
            description: any(named: 'description'),
            photoPath: any(named: 'photoPath'),
            key: any(named: 'key'),
          )).called(1);
      expect(tester.takeException(), isNull);
    });
  });

  group('shoot page', () {
    testWidgets('the staff phone, WhatsApp, moved-by and was-time', (tester) async {
      tester.view.physicalSize = const Size(390, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const ShootDetailScreen(shootId: 'sh1')));
      await tester.pumpAndSettle();

      expect(find.text('VMC setup explained'), findsOneWidget);
      expect(find.text('Moved'), findsWidgets);
      expect(find.textContaining('Was'), findsOneWidget);
      expect(find.text('Sunil Bhati'), findsOneWidget);
      expect(find.text('9876500166'), findsOneWidget);
      expect(find.byIcon(Icons.chat_outlined), findsWidgets);
      expect(find.text('Booked by'), findsOneWidget);
      expect(find.text('Moved by'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await tester.pumpWidget(app(const ShootDetailScreen(shootId: 'sh1')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
