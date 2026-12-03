import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/data/repositories/team_faculty_repository.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/team_faculty_models.dart';
import 'package:rvm_team_app/features/marks/marks_screen.dart';
import 'package:rvm_team_app/features/work/batch_detail_screen.dart';
import 'package:rvm_team_app/features/work/bloc/mark_attendance_bloc.dart';
import 'package:rvm_team_app/features/work/faculty_day_screen.dart';
import 'package:rvm_team_app/features/work/faculty_indicators_screen.dart';
import 'package:rvm_team_app/features/work/faculty_shared.dart';
import 'package:rvm_team_app/features/work/faculty_ticket_screen.dart';
import 'package:rvm_team_app/features/work/faculty_tickets_screen.dart';
import 'package:rvm_team_app/features/work/faculty_week_screen.dart';
import 'package:rvm_team_app/features/work/mark_attendance_screen.dart';
import 'package:rvm_team_app/features/work/my_batches_screen.dart';
import 'package:rvm_team_app/features/work/raise_ticket_screen.dart';
import 'package:rvm_team_app/features/work/shoot_detail_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _F extends Mock implements TeamFacultyRepository {}

class _E extends Mock implements EssRepository {}

class _S extends Mock implements TeamStage2Repository {}

DateTime _fixedNow() => DateTime(2026, 11, 30, 10, 30);

final _day = FacultyDayReply.fromJson({
  'date': '2026-11-30',
  'tests_due': [
    {'course_id': 'c1', 'course_name': 'CAD', 'module_no': 2, 'module_name': '3D Modelling'}
  ],
  'tests_due_count': 1,
  'sessions': [
    {
      'id': 'b1', 'name': 'VMC Programming', 'start_time': '09:00', 'end_time': '11:00',
      'location_name': 'Lab 2', 'room': 'LAB 2', 'covered': false, 'students': 22,
      'marked': false, 'tests_due': [
        {'course_id': 'c1', 'course_name': 'CAD', 'module_no': 2, 'module_name': '3D Modelling'}
      ],
    },
    {
      'id': 'b2', 'name': 'CNC Turning', 'start_time': '11:30', 'end_time': '13:30',
      'location_name': 'Lab 1', 'covered': true, 'original_faculty_name': 'Ravi',
      'covering_faculty_name': 'Asha', 'students': 18, 'marked': false,
    },
  ],
  'shoots': [],
  'open_tickets': 2,
  'indicators': {
    'sessions_today': 2, 'marked_today': 1, 'today_percentage': 50,
    'month_expected': 20, 'month_marked': 18, 'month_percentage': 90,
    'active_students': 40, 'total_students': 40, 'sessions_without_attendance': 1,
  },
  'settings': {'marks_edit_hours': 48},
});

final _week = FacultyWeekReply.fromJson({
  'from': '2026-11-30', 'to': '2026-12-05', 'free_slots_available': true,
  'days': [
    {
      'date': '2026-11-30', 'weekday': 'Monday', 'off': false,
      'sessions': [
        {'id': 'b1', 'name': 'VMC Programming', 'start_time': '09:00', 'end_time': '11:00', 'room': 'LAB 2', 'covered': false, 'students': 22, 'marked': false},
        {'id': 'b2', 'name': 'CNC Turning', 'start_time': '12:00', 'end_time': '13:00', 'covered': true, 'original_faculty_name': 'Ravi', 'covering_faculty_name': 'Asha', 'students': 18, 'marked': false},
      ],
      'shoots': [
        {'id': 'sh1', 'card_id': 'c1', 'title': 'Shoot', 'day': '2026-11-30', 'start_time': '14:00', 'minutes': 60, 'place': 'Lab 2', 'prepare': 'Clean', 'status': 'upcoming', 'people': []},
      ],
      'free_slots': [
        {'day': '2026-11-30', 'start_time': '15:00', 'end_time': '16:00'},
      ],
    },
    {
      'date': '2026-12-01', 'weekday': 'Tuesday', 'off': true,
      'sessions': [], 'shoots': [], 'free_slots': [],
    },
  ],
});

final _batches = FacultyBatchList.fromJson({
  'status': null,
  'counts': {'active': 1, 'upcoming': 0, 'completed': 0},
  'batches': [
    {
      'id': 'b1', 'name': 'VMC_Programming', 'status': 'active',
      'start_time': '09:00', 'end_time': '11:00',
      'days_of_week': ['Monday', 'Tuesday', 'Wednesday'],
      'room': 'LAB 2', 'location_name': 'Faridabad', 'students': 22,
      'roster_count': 22, 'fee_hold_count': 2, 'attendance_pct': 85.5,
      'course_short_codes': ['CADX'],
      'courses': [
        {'id': 'c1', 'name': 'CAD', 'short_name': 'CADX', 'modules_total': 3, 'modules_tested': 1, 'progress_pct': 33, 'next_test_module': '3D Modelling'}
      ],
    },
  ],
});

final _batchDetail = FacultyBatchDetail.fromJson({
  'id': 'b1', 'name': 'VMC_Programming', 'status': 'active',
  'start_time': '09:00', 'end_time': '11:00', 'days_of_week': ['Monday'],
  'room': 'LAB 2', 'location_name': 'Faridabad', 'roster_count': 3,
  'joined_count': 3, 'fee_hold_count': 1, 'attendance_pct': 70,
  'courses': [{'id': 'c1', 'name': 'CAD', 'short_name': 'CADX'}],
  'modules': [
    {
      'course_id': 'c1', 'course_name': 'CAD', 'short_name': 'CADX', 'current_module': '3D Modelling',
      'next_untested': {'module_no': 2, 'name': '3D Modelling', 'next_untested': true},
      'modules': [
        {'module_no': 1, 'name': 'AutoCAD Basics', 'status': 'completed', 'tested': true, 'started': true},
        {'module_no': 2, 'name': '3D Modelling', 'status': 'in_progress', 'tested': false, 'started': true, 'next_untested': true},
        {'module_no': 3, 'name': 'CAM', 'status': 'not_started'},
      ],
    },
  ],
  'current_module': '3D Modelling', 'next_test_module': '3D Modelling',
});

final _roster = FacultyRoster.fromJson({
  'batch': {'id': 'b1', 'name': 'VMC_Programming', 'room': 'LAB 2', 'start_time': '09:00', 'end_time': '11:00'},
  'date': '2026-11-30', 'already_marked': true, 'can_edit': true,
  'can_reopen': false, 'reopened': true, 'marked_by': 'user-fac-1',
  'marked_at': '2026-11-30T05:00:00Z',
  'students': [
    {'id': 's1', 'full_name': 'Aman Chauhan', 'admission_number': 'FBD/2610/0412', 'marked': 'present', 'fee_hold': false, 'attendance_pct': 70, 'last_classes': [{'date': '2026-11-29', 'state': 'absent'}, {'date': '2026-11-30', 'state': 'present'}]},
    {'id': 's2', 'full_name': 'Bhupesh Rana', 'admission_number': 'FBD/2610/0419', 'marked': 'present', 'fee_hold': false, 'attendance_pct': 88, 'last_classes': [{'date': '2026-11-30', 'state': 'present'}]},
    {'id': 's3', 'full_name': 'Dilshad Ahmed', 'admission_number': 'FBD/2610/0436', 'marked': 'absent', 'absent_reason': 'Fever', 'fee_hold': true, 'attendance_pct': 55, 'last_classes': [{'date': '2026-11-30', 'state': 'absent'}]},
  ],
});

final _history = FacultyRosterHistory.fromJson({
  'batch_id': 'b1', 'batch_name': 'VMC_Programming', 'days': ['2026-11-30', '2026-11-29'],
  'students': [
    {'id': 's1', 'full_name': 'Aman Chauhan', 'attendance_pct': 70, 'dots': [{'date': '2026-11-29', 'state': 'absent'}, {'date': '2026-11-30', 'state': 'present'}]},
  ],
});

final _log = FacultyAttendanceLog.fromJson({
  'batch_id': 'b1', 'batch_name': 'VMC_Programming',
  'days': [
    {'date': '2026-11-30', 'present': 2, 'absent': 1, 'total': 3, 'marked_by': 'user-fac-1', 'marked_at': '2026-11-30T05:00:00Z', 'can_edit': true},
    {'date': '2026-11-29', 'present': 3, 'absent': 0, 'total': 3, 'marked_by': 'user-fac-1', 'marked_at': '2026-11-29T05:00:00Z', 'can_edit': false},
  ],
});

final _tests = FacultyTestsReply.fromJson({
  'batch_id': 'b1', 'batch_name': 'VMC_Programming',
  'settings': {'marks_edit_hours': 48, 'low_score_pct': 40},
  'due_tests': [{'course_id': 'c1', 'course_name': 'CAD', 'module_no': 2, 'module_name': '3D Modelling'}],
  'tests': [
    {'id': 't1', 'batch_id': 'b1', 'course_id': 'c1', 'module_name': 'AutoCAD Basics', 'max_marks': 20, 'test_date': '2026-11-21', 'entered_by_name': 'TEST faculty', 'entered_at': '2026-11-21T05:00:00Z', 'editable': true, 'edit_until': '2026-11-23T05:00:00Z', 'read_only': false, 'module_status': 'completed', 'past_module': false, 'average_pct': 75, 'scores': [{'student_id': 's1', 'name': 'Aman Chauhan', 'marks': 15, 'absent': false, 'pct': 75}]},
  ],
  'modules': [
    {'course_id': 'c1', 'course_name': 'CAD', 'short_name': 'CADX', 'current_module': '3D Modelling', 'next_untested': {'module_no': 2, 'name': '3D Modelling', 'next_untested': true}, 'modules': [
      {'module_no': 1, 'name': 'AutoCAD Basics', 'status': 'completed', 'tested': true},
      {'module_no': 2, 'name': '3D Modelling', 'status': 'in_progress', 'next_untested': true},
      {'module_no': 3, 'name': 'CAM', 'status': 'not_started'},
    ]},
  ],
});

final _health = FacultyHealthReply.fromJson({
  'filter': 'all',
  'counts': {'all': 2, 'under_75': 1, 'streak': 1, 'low_score': 1},
  'thresholds': {'attendance_under_pct': 75, 'absent_streak': 3, 'low_score_pct': 40},
  'students': [
    {'id': 's1', 'name': 'Aman Chauhan', 'admission_number': 'FBD/2610/0412', 'batch_names': ['VMC Programming'], 'attendance_pct': 70, 'absent_streak': 3, 'low_score_pct': 35, 'reasons': ['under_75', 'absent_streak', 'low_score'], 'am_told': false},
    {'id': 's2', 'name': 'Bhupesh Rana', 'admission_number': 'FBD/2610/0419', 'batch_names': ['VMC Programming'], 'attendance_pct': 88, 'absent_streak': 0, 'low_score_pct': null, 'reasons': [], 'am_told': true},
  ],
});

final _tickets = FacultyTicketsReply.fromJson({
  'tab': 'corrections',
  'counts': {'corrections': 1, 'tagged': 1, 'repairs': 1, 'total': 3},
  'corrections': [
    {'id': 'corr1', 'student_id': 's1', 'student_name': 'Aman Chauhan', 'admission_number': 'FBD/2610/0412', 'batch_id': 'b1', 'batch_name': 'VMC Programming', 'session_date': '2026-11-20', 'reason': 'I was in the lab but not marked.', 'status': 'open', 'overdue': false},
  ],
  'tagged': [
    {'id': 'tag1', 'title': 'Was present on Friday', 'summary': 'Sir main 9:20 pe aa gaya tha, bus late thi.', 'status': 'Open', 'category': 'Teaching', 'message_count': 2, 'open': true},
  ],
  'repairs': [
    {'id': 'rep1', 'asset_label': 'Laptop - Testbook', 'problem_kind': 'machine_down', 'impact': 'class_stopped', 'description': 'The lab laptop does not start.', 'status': 'open', 'open': true, 'infra_ticket_id': 'inf1'},
  ],
});

final _assets = FacultyAssetsReply.fromJson({
  'branch_id': 166,
  'assets': [
    {'id': 'a1', 'asset_code': 'AS-00001', 'asset_type': 'Laptop', 'identifier': 'TEST-F05-ASSET', 'make_model': 'Testbook', 'quantity': 1, 'holder_type': 'room', 'holder_name': 'LAB 2', 'place': 'LAB 2', 'status': 'in_use'},
  ],
});

final _shoots = FacultyShootsReply.fromJson({
  'shoots': [
    {
      'id': 'sh1', 'card_id': 'c1', 'title': 'VMC setup explained', 'day': '2026-12-01',
      'start_time': '13:45', 'minutes': 60, 'place': 'Lab 2 · VMC 1 · Faridabad',
      'prepare': 'VMC 1 clean, aluminium block clamped\nEdge finder and 3 tools in the magazine\nRVM T-shirt',
      'status': 'moved',
      'people': [
        {'employee_id': 'e1', 'name': 'Sunil Bhati', 'phone': '9876500166', 'whatsapp_url': 'https://wa.me/919876500166'},
        {'employee_id': 'e2', 'name': 'Arjun Dagar'},
      ],
      'booked_by': {'employee_id': 'e3', 'name': 'Neha', 'phone': '9876500100'},
      'moved_by': {'employee_id': 'e3', 'name': 'Neha', 'phone': '9876500100'},
      'moved_at': '2026-11-28T05:00:00Z', 'was_day': '2026-11-30',
      'was_start_time': '14:30', 'was_minutes': 45,
      'progress': {'cuts': 3, 'live': 0},
    },
  ],
  'marketing_contacts': [],
});

const _essRoster = ClassRoster(
  batchId: 'b1',
  batchName: 'VMC_Programming',
  date: '2026-11-30',
  alreadyMarked: false,
  canEdit: true,
  students: [
    ClassRosterStudent(id: 's1', fullName: 'Aman Chauhan', admissionNumber: 'FBD/2610/0412'),
    ClassRosterStudent(id: 's2', fullName: 'Bhupesh Rana', admissionNumber: 'FBD/2610/0419'),
    ClassRosterStudent(id: 's3', fullName: 'Dilshad Ahmed', admissionNumber: 'FBD/2610/0436', marked: 'absent', absentReason: 'Fever', feeHold: true),
  ],
);

void _common() {
  final f = _F();
  final e = _E();
  final s = _S();
  getIt
    ..registerSingleton<EssRepository>(e)
    ..registerSingleton<TeamStage2Repository>(s);
  setFacultyRepositoryForTesting(f);
  when(() => f.day(date: any(named: 'date'))).thenAnswer((_) async => _day);
  when(() => f.week(from: any(named: 'from'), to: any(named: 'to'))).thenAnswer((_) async => _week);
  when(() => f.batches(status: any(named: 'status'))).thenAnswer((_) async => _batches);
  when(() => f.batch(any())).thenAnswer((_) async => _batchDetail);
  when(() => f.roster(any(), date: any(named: 'date'))).thenAnswer((_) async => _roster);
  when(() => f.rosterHistory(any(), limit: any(named: 'limit'))).thenAnswer((_) async => _history);
  when(() => f.attendanceLog(any(), limit: any(named: 'limit'), before: any(named: 'before'))).thenAnswer((_) async => _log);
  when(() => f.tests(any())).thenAnswer((_) async => _tests);
  when(() => f.studentsHealth(filter: any(named: 'filter'))).thenAnswer((_) async => _health);
  when(() => f.tickets(tab: any(named: 'tab'))).thenAnswer((_) async => _tickets);
  when(() => f.repair(any())).thenAnswer((_) async => _tickets.repairs.first);
  when(() => f.assets(status: any(named: 'status'), type: any(named: 'type'), q: any(named: 'q'))).thenAnswer((_) async => _assets);
  when(() => f.shoots()).thenAnswer((_) async => _shoots);
  when(() => e.classRoster(batchId: any(named: 'batchId'), date: any(named: 'date'))).thenAnswer((_) async => _essRoster);
  when(() => s.onlineClassesForBatch(any())).thenAnswer((_) async => const []);
  when(() => s.onlineClassesToday()).thenAnswer((_) async => const []);
  getIt.registerFactoryParam<MarkAttendanceBloc, String, DateTime>(
      (batchId, date) => MarkAttendanceBloc(e, batchId: batchId, date: date));
}

void main() {
  setUp(() async {
    await getIt.reset();
    _common();
  });
  tearDown(() async {
    setFacultyRepositoryForTesting(null);
    await getIt.reset();
  });

  for (final dark in [false, true]) {
    testWidgets('faculty_day ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'faculty_day',
          screen: FacultyDayScreen(clock: _fixedNow), dark: dark);
    });
    testWidgets('faculty_week ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'faculty_week',
          screen: const FacultyWeekScreen(), dark: dark);
    });
    testWidgets('my_batches ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'my_batches',
          screen: const MyBatchesScreen(), dark: dark);
    });
    testWidgets('batch_detail ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'batch_detail',
          screen: BatchDetailScreen(
              batchId: 'b1', batchName: 'VMC_Programming', clock: _fixedNow),
          dark: dark);
    });
    testWidgets('mark_attendance ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'mark_attendance',
          screen: MarkAttendanceScreen(clock: _fixedNow,
              batchId: 'b1', batchName: 'VMC_Programming'),
          dark: dark);
    });
    testWidgets('marks ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'marks',
          screen: MarksScreen(clock: _fixedNow,
              batchId: 'b1', batchName: 'VMC_Programming'),
          dark: dark);
    });
    testWidgets('faculty_indicators ${dark ? 'dark' : 'light'}',
        (tester) async {
      await expectScreenGolden(tester, 'faculty_indicators',
          screen: const FacultyIndicatorsScreen(), dark: dark);
    });
    testWidgets('faculty_tickets ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'faculty_tickets',
          screen: const FacultyTicketsScreen(), dark: dark);
    });
    testWidgets('faculty_ticket ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'faculty_ticket',
          screen: const FacultyTicketScreen(ticketId: 'corr1'), dark: dark);
    });
    testWidgets('raise_ticket ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'raise_ticket',
          screen: const RaiseTicketScreen(), dark: dark);
    });
    testWidgets('shoot_detail ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'shoot_detail',
          screen: const ShootDetailScreen(shootId: 'sh1'), dark: dark);
    });
  }
}
