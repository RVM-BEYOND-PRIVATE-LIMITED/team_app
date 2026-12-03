import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_performance_models.dart';
import 'package:rvm_team_app/features/crm/crm_performance_home.dart';
import 'package:rvm_team_app/features/crm/crm_performance_team_screens.dart';
import 'package:rvm_team_app/features/crm/crm_training_screens.dart';
import 'package:rvm_team_app/injection.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

/// Contract-shaped, invented data only.
CrmPerformanceTeam _team() => CrmPerformanceTeam.parse({
      'from': '2026-11-30',
      'to': '2026-12-06',
      'pass_percent': 66,
      'weights': {'quiz': 30, 'one_on_one': 40, 'calling': 30},
      'verdict_parts': ['quiz', 'one_on_one', 'calling'],
      'generated_at': '2026-12-01T10:00:00.000Z',
      'topic': null,
      'tiles': {
        'callers': 4,
        'pass': 2,
        'needs_training': 1,
        'pending': 1,
      },
      'people': [
        {
          'employee_id': 'e-1',
          'name': 'Caller A',
          'branch': {'id': 1, 'name': 'Branch one'},
          'has_login': true,
          'slot': null,
          'parts': {
            'quiz': {'pct': 80, 'n': 10},
            'one_on_one': {'pct': 75, 'n': 2},
            'skill_test': {'pct': 70, 'n': 1},
            'calling': {'pct': null, 'n': 12},
          },
          'combined': {'pct': 77.1, 'parts_used': 2},
          'rank': 2,
          'verdict': 'pass',
          'weak_topics': [
            {'code': 'Topic one', 'pct': 40, 'n': 5},
          ],
          'topic_pct': null,
          'meetings': {
            'last_held_at': null,
            'next_at': '2026-12-02T10:00:00.000Z',
            'no_shows': 0,
            'reschedules': 0,
          },
          'training': {'invited': 2, 'present': 1},
        },
      ],
    });

CrmMySchedule _schedule() => CrmMySchedule.parse({
      'installed': true,
      'on_roster': true,
      'one_on_one': {
        'slot': {
          'weekday': 2,
          'start_time': '15:30',
          'minutes': 20,
          'mode': 'in_person',
        },
        'next': {
          'id': 41,
          'scheduled_at': '2026-12-02T10:00:00.000Z',
          'minutes': 20,
          'mode': 'online',
          'meet_url': 'https://meet.example.test/room',
        },
      },
      'sessions': [
        {
          'id': 7,
          'topic_code': 'C12',
          'topic_title': 'Topic one',
          'title': 'Session one',
          'starts_at': '2026-12-03T09:30:00.000Z',
          'minutes': 60,
          'mode': 'online',
          'location_name': null,
          'meet_url': 'https://meet.example.test/training',
          'status': 'scheduled',
        },
      ],
    });

CrmPerfPersonDetail _person() => CrmPerfPersonDetail.parse({
      'employee': {
        'id': 'e-1',
        'name': 'Caller A',
        'branch': {'id': 1, 'name': 'Branch one'},
        'has_login': true,
        'designation': 'Counsellor',
        'on_roster': true,
      },
      'from': '2026-09-01',
      'to': '2026-12-06',
      'pass_percent': 66,
      'weeks': [
        {
          'week_start': '2026-11-30',
          'quiz': {'pct': 80, 'n': 5},
          'one_on_one': {'pct': 75, 'n': 2},
          'skill_test': {'pct': 70, 'n': 1},
          'calling': {'pct': null, 'n': 12},
          'combined': {'pct': 77.1, 'parts_used': 2},
          'verdict': 'pass',
        },
      ],
      'sittings': [
        {
          'id': 1,
          'kind': 'one_on_one',
          'employee_id': 'e-1',
          'name': 'Caller A',
          'status': 'held',
          'scheduled_at': '2026-12-01T10:00:00.000Z',
          'held_at': '2026-12-01T10:30:00.000Z',
          'minutes': 20,
          'mode': 'in_person',
          'conducted_by': {'user_id': 'u-1', 'name': 'Team Lead A'},
          'private_remark': 'Invented remark',
          'pct': 75,
          'items': [
            {
              'q_no': 1,
              'level': 2,
              'topic_code': 'Topic one',
              'question': 'Invented question',
              'expected_answer': 'Invented answer',
              'score': 1,
              'skipped': false,
            },
          ],
        },
        {
          'id': 2,
          'kind': 'skill_test',
          'employee_id': 'e-1',
          'name': 'Caller A',
          'status': 'held',
          'held_at': '2026-12-02T10:00:00.000Z',
          'mode': 'oral',
          'pct': 65,
        },
      ],
      'quiz_topics': [
        {
          'code': 'C1',
          'title': 'Topic one',
          'asked': 5,
          'correct': 4,
          'missed': 1,
          'pct': 80,
        },
      ],
      'calling_weeks': [
        {
          'week_start': '2026-11-30',
          'calls': 12,
          'days_worked': 4,
          'calls_per_day': 3,
          'connected_pct': 60,
          'followups_on_time_pct': 80,
          'conversions_paid': 1,
          'pct': 70,
        },
      ],
      'matrix': [
        {
          'code': 'T1',
          'title': 'Topic one',
          'level': 2,
          'needs_training': true,
          'target_level': 3,
          'target_date': null,
          'note': null,
          'latest_pct': 70,
          'latest_n': 4,
          'last_session': {
            'id': 3,
            'starts_at': '2026-11-28T09:00:00.000Z',
            'attendance': 'present',
          },
        },
      ],
      'sessions': [
        {
          'id': 3,
          'topic_code': 'T1',
          'title': 'Session one',
          'starts_at': '2026-11-28T09:00:00.000Z',
          'status': 'held',
          'invite': 'invited',
          'attendance': 'present',
        },
      ],
    }, employeeId: 'e-1');

void main() {
  late _MockCrmRepository repository;

  setUp(() async {
    await getIt.reset();
    repository = _MockCrmRepository();
    when(() => repository.performanceTeam(
          from: any(named: 'from'),
          to: any(named: 'to'),
          branchId: any(named: 'branchId'),
          verdict: any(named: 'verdict'),
          topic: any(named: 'topic'),
          opened: true,
        )).thenAnswer((_) async => _team());
    when(() => repository.performanceSettings())
        .thenAnswer((_) async => CrmPerfSettings.parse({
              'topics': [
                {'code': 'C1', 'title': 'Topic one'},
              ],
              'branches': [
                {'id': 1, 'name': 'Branch one'},
              ],
            }));
    when(() => repository.mySchedule(days: 7))
        .thenAnswer((_) async => _schedule());
    when(() => repository.performancePerson('e-1',
            from: any(named: 'from'),
            to: any(named: 'to'),
            opened: true))
        .thenAnswer((_) async => _person());
    when(() => repository.trainingSessions(
          from: any(named: 'from'),
          to: any(named: 'to'),
          topic: any(named: 'topic'),
          status: any(named: 'status'),
        )).thenAnswer((_) async => _schedule().sessions);
    getIt.registerSingleton<CrmRepository>(repository);
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('the performance list shows the contract fields', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(const MaterialApp(home: CrmPerformanceScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Caller A'), findsOneWidget);
    expect(find.textContaining('Combined 77.1%'), findsOneWidget);
    expect(find.textContaining('Weak: Topic one'), findsOneWidget);
    expect(find.textContaining('Next one-on-one'), findsOneWidget);
    expect(find.text('Branch one'), findsOneWidget);
    expect(find.text('Topic one'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('My schedule shows the slot, next meeting and session link',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CrmMyScheduleScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Tuesday'), findsOneWidget);
    expect(find.text('15:30'), findsOneWidget);
    expect(find.textContaining('02/12'), findsOneWidget);
    expect(find.text('Join online'), findsWidgets);
    expect(find.text('Topic one'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the person page shows the employee, history and matrix',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        const MaterialApp(home: CrmPerfPersonScreen(employeeId: 'e-1')));
    await tester.pumpAndSettle();

    expect(find.text('Caller A'), findsWidgets);
    expect(find.text('One-on-one history'), findsOneWidget);
    expect(find.textContaining('Invented remark'), findsOneWidget);
    expect(find.text('Skill tests'), findsOneWidget);
    expect(find.text('Training cells'), findsOneWidget);
    expect(find.text('T1 · 2 · 70%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the training sessions list shows the contract session',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: CrmTrainingSessionsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Topic one'), findsOneWidget);
    expect(find.text('Join online'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
