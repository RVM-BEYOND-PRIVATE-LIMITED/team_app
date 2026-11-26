import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/domain/crm_performance_models.dart';
import 'package:rvm_team_app/features/crm/crm_performance_shared.dart';

/// Invented callers and figures only, in the shapes of the real Scheduler CRM
/// contract 0.39.0 (`contracts/crm.openapi.yaml`). This repository is public,
/// so no real name, question, remark or score appears here.
void main() {
  group('my scores (#159)', () {
    test('parses the contract PerfMe shape', () {
      final me = CrmPerformanceMe.parse({
        'installed': true,
        'on_roster': true,
        'period': {
          'key': 'this_week',
          'from': '2026-11-30',
          'to': '2026-12-06',
        },
        'scores': {
          'quiz': {'pct': 80, 'n': 10},
          'one_on_one': {'pct': 75.5, 'n': 8},
          'calling': {'pct': null, 'n': 12},
          'combined': {'pct': 77.1, 'parts_used': 2},
        },
      });

      expect(me.visible, isTrue);
      expect(me.quiz!.pct, 80);
      expect(me.quiz!.n, 10);
      expect(me.oneOnOne!.pct, 75.5);
      expect(me.calling!.pct, isNull);
      expect(me.combined!.pct, 77.1);
      expect(me.partsUsed, 2);
      expect(me.period.key, 'this_week');
      expect(me.period.label, 'This week');
      expect(crmPct(me.calling!.pct), '-');
    });

    test('installed false, off roster or scores null hides the card', () {
      expect(CrmPerformanceMe.parse({'installed': false}).visible, isFalse);
      expect(
          CrmPerformanceMe.parse({
            'installed': true,
            'on_roster': false,
            'scores': null,
          }).visible,
          isFalse);
      expect(
          CrmPerformanceMe.parse({
            'installed': true,
            'on_roster': true,
            'scores': null,
          }).visible,
          isFalse);
    });

    test('the leaderboard reads the contract top and a null me', () {
      final board = CrmPerformanceLeaderboard.parse({
        'installed': true,
        'period': {'key': 'this_week', 'from': '2026-11-30', 'to': '2026-12-06'},
        'top': [
          {'rank': 1, 'name': 'Caller A', 'pct': 82.5},
          {'rank': 1, 'name': 'Caller B', 'pct': 82.5},
          {'rank': 3, 'name': 'Caller C', 'pct': 70},
        ],
        'me': {'rank': null, 'pct': 50, 'parts_used': 1},
        'ranked_count': 3,
        'min_parts': 2,
      });

      expect(board.visible, isTrue);
      expect(board.rows.map((row) => row.name),
          ['Caller A', 'Caller B', 'Caller C']);
      expect(board.rows.first.rank, 1);
      expect(board.me.ranked, isFalse);
      expect(board.me.pct, 50);

      final offRoster = CrmPerformanceLeaderboard.parse({
        'installed': true,
        'top': [],
        'me': null,
      });
      expect(offRoster.me.ranked, isFalse);
      expect(offRoster.me.pct, isNull);
    });

    test('the schedule reads one_on_one.slot and one_on_one.next', () {
      final schedule = CrmMySchedule.parse({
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
            'scheduled_at': '2026-12-01T10:00:00.000Z',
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

      expect(schedule.installed, isTrue);
      expect(schedule.weeklySlot!.weekdayNumber, 2);
      expect(schedule.weeklySlot!.weekday, 'Tuesday');
      expect(schedule.weeklySlot!.weekdayName, 'Tuesday');
      expect(schedule.weeklySlot!.time, '15:30');
      expect(schedule.nextOneOnOne!.at, isNotNull);
      expect(schedule.nextOneOnOne!.id, 41);
      expect(schedule.nextOneOnOne!.link,
          'https://meet.example.test/room');
      expect(schedule.sessions.single.topic, 'Topic one');
      expect(schedule.sessions.single.minutes, 60);
      expect(schedule.sessions.single.link,
          'https://meet.example.test/training');
    });

    test('a not installed schedule is marked, not invented', () {
      final schedule = CrmMySchedule.parse({'installed': false});
      expect(schedule.installed, isFalse);
      expect(schedule.sessions, isEmpty);
      expect(schedule.weeklySlot, isNull);
    });
  });

  group('the sales lead list and one person (#163)', () {
    test('team rows parse the contract parts, meetings and weak topics', () {
      final team = CrmPerformanceTeam.parse({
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
          'one_on_ones_held': 3,
          'one_on_ones_planned': 1,
          'avg_quiz_pct': 77.5,
          'training_attendance_pct': 90,
        },
        'people': [
          {
            'employee_id': 'e-1',
            'name': 'Caller A',
            'branch': {'id': 1, 'name': 'Branch one'},
            'has_login': true,
            'slot': {
              'weekday': 2,
              'start_time': '15:30',
              'minutes': 20,
              'mode': 'in_person',
            },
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
              {'code': 'Topic two', 'pct': 50, 'n': 4},
            ],
            'topic_pct': null,
            'meetings': {
              'last_held_at': null,
              'next_at': '2026-12-01T10:00:00.000Z',
              'no_shows': 0,
              'reschedules': 1,
            },
            'training': {'invited': 2, 'present': 1},
          },
        ],
        'warnings': ['calling_unavailable'],
      });

      final person = team.people.single;
      expect(person.name, 'Caller A');
      expect(person.branch, 'Branch one');
      expect(person.combinedPct, 77.1);
      expect(person.quizPct, 80);
      expect(person.oneOnOnePct, 75);
      expect(person.skillTestPct, 70);
      expect(person.callingPct, isNull);
      expect(person.weakTopics, ['Topic one', 'Topic two']);
      expect(person.nextOneOnOne!.at, isNotNull);
      expect(team.callingUnavailable, isTrue);
      expect(team.tiles.map((tile) => tile.label),
          containsAll(['Callers', 'Passing', 'Needs training', 'Pending']));
    });

    test('a person parses employee, weeks, sittings and matrix', () {
      final person = CrmPerfPersonDetail.parse({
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
            'week_start': '2026-11-30',
            'scheduled_at': '2026-12-01T10:00:00.000Z',
            'held_at': '2026-12-01T10:30:00.000Z',
            'minutes': 20,
            'mode': 'in_person',
            'meet_url': null,
            'origin': 'slot',
            'status': 'held',
            'started_at': '2026-12-01T10:00:00.000Z',
            'conducted_by': {'user_id': 'u-1', 'name': 'Team Lead A'},
            'conductor_label': null,
            'topics_covered': ['Topic one'],
            'private_remark': 'Invented remark',
            'action_items': null,
            'scored': 2,
            'marks': 1.5,
            'pct': 75,
            'by_level': null,
            'is_test': false,
            'changes': [],
            'items': [
              {
                'q_no': 1,
                'question_id': 9,
                'level': 2,
                'topic_code': 'Topic one',
                'question': 'Invented question',
                'expected_answer': 'Invented answer',
                'score': 0.5,
                'skipped': false,
                'remark': null,
                'marked_at': '2026-12-01T10:20:00.000Z',
              },
              {
                'q_no': 2,
                'question_id': null,
                'level': 1,
                'topic_code': 'Topic two',
                'question': 'Invented question two',
                'expected_answer': null,
                'score': null,
                'skipped': true,
                'remark': null,
                'marked_at': '2026-12-01T10:21:00.000Z',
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
            'scheduled_at': '2026-12-02T09:00:00.000Z',
            'minutes': 60,
            'origin': 'manual',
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
            'note': 'Invented note',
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

      expect(person.employeeId, 'e-1');
      expect(person.name, 'Caller A');
      expect(person.branch, 'Branch one');
      expect(person.passPercent, 66);
      expect(person.weekly.single.quizPct, 80);
      expect(person.weekly.single.oneOnOnePct, 75);
      expect(person.weekly.single.combinedPct, 77.1);
      expect(person.oneOnOnes.single.name, 'Caller A');
      expect(person.oneOnOnes.single.conductedBy, 'Team Lead A');
      expect(person.oneOnOnes.single.marks.first.topic, 'Topic one');
      expect(person.oneOnOnes.single.remark, 'Invented remark');
      expect(person.skillTests.single.name, 'Caller A');
      expect(person.skillTests.single.pct, 65);
      expect(person.quizByTopic.single.n, 5);
      expect(person.calling.single.calls, 12);
      expect(person.training.single.code, 'T1');
      expect(person.training.single.lastSession, isNotNull);
      expect(person.sessions.single.at, isNotNull);
    });
  });

  group('one-on-ones (#162)', () {
    test('the week parses made, rows and slots without a meeting', () {
      final week = CrmOneOnOneWeek.parse({
        'week_start': '2026-11-30',
        'week_end': '2026-12-06',
        'made': 2,
        'rows': [
          {
            'id': 41,
            'employee_id': 'e-1',
            'name': 'Caller A',
            'scheduled_at': '2026-12-01T10:00:00.000Z',
            'minutes': 20,
            'mode': 'in_person',
            'status': 'scheduled',
            'origin': 'slot',
            'pct': null,
            'scored': 0,
            'conducted_by': null,
            'changes_count': 0,
            'overdue': true,
          },
        ],
        'slots_without_meeting': [
          {'employee_id': 'e-2', 'name': 'Caller B'},
          {'employee_id': 'e-3', 'name': 'Caller C'},
        ],
      });

      expect(week.made, 2);
      expect(week.slotsWithoutMeeting, 2);
      expect(week.rows.single.callerName, 'Caller A');
      expect(week.rows.single.overdue, isTrue);
      expect(week.rows.single.canStart, isTrue);
      expect(crmPct(week.rows.single.pct), '-');
    });

    test('a PerfSitting keeps the items, carried names and the page flag',
        () {
      final detail = CrmOneOnOneDetail.parse({
        'id': 41,
        'kind': 'one_on_one',
        'employee_id': 'e-1',
        'name': 'Caller A',
        'status': 'in_progress',
        'pct': 50,
        'items': [
          {
            'q_no': 1,
            'level': 2,
            'topic_code': 'Topic one',
            'question': 'Invented question',
            'expected_answer': 'Invented answer',
            'score': null,
            'skipped': false,
          },
        ],
      }, id: 41);

      expect(detail.callerName, 'Caller A');
      expect(detail.items.single.topic, 'Topic one');
      expect(detail.items.single.question, 'Invented question');
      expect(detail.items.single.expected, 'Invented answer');
      expect(detail.items.single.marked, isFalse);
    });

    test('the live percent adds ½ marks and leaves SKIP and unmarked out',
        () {
      const items = [
        CrmEvalItem(qNo: 1, question: 'Invented one', score: 1),
        CrmEvalItem(qNo: 2, question: 'Invented two', score: 0.5),
        CrmEvalItem(qNo: 3, question: 'Invented three', score: 0),
        CrmEvalItem(qNo: 4, question: 'Invented four', skipped: true),
        CrmEvalItem(qNo: 5, question: 'Invented five'),
      ];

      expect(crmLivePercent(items), 50);
      expect(crmLivePercent(const <CrmEvalItem>[]), isNull);
    });
  });

  group('skill tests and training (#164)', () {
    test('the roster and the PerfSittingList parse', () {
      final roster = CrmPerfRosterPerson.parse({
        'employee_id': 'e-1',
        'name': 'Caller A',
        'branch': {'id': 1, 'name': 'Branch one'},
        'has_login': true,
      });
      final tests = [
        for (final row in [
          {
            'id': 9,
            'kind': 'skill_test',
            'employee_id': 'e-1',
            'name': 'Caller A',
            'status': 'in_progress',
            'mode': 'oral',
            'started_at': '2026-12-01T10:00:00.000Z',
            'scheduled_at': '2026-12-01T10:00:00.000Z',
          },
        ])
          CrmSkillTestSummary.parse(row),
      ];

      expect(roster!.branch, 'Branch one');
      expect(roster.hasLogin, isTrue);
      expect(tests.single!.name, 'Caller A');
      expect(tests.single!.status, 'in_progress');
    });

    test('a skill test detail keeps its items and no percent field is shown',
        () {
      final detail = CrmSkillTestDetail.parse({
        'id': 9,
        'name': 'Caller A',
        'status': 'in_progress',
        'mode': 'oral',
        'items': [
          {
            'q_no': 1,
            'topic_code': 'Topic one',
            'question': 'Invented question',
          },
        ],
      }, id: 9);

      expect(detail.items.single.qNo, 1);
      expect(detail.items.single.topic, 'Topic one');
      expect(detail.items.single.score, isNull);
    });

    test('the matrix parses the contract topics, cells and last session', () {
      final matrix = CrmTrainingMatrix.parse({
        'topics': [
          {'code': 'T1', 'title': 'Topic one', 'kind': 'viva'},
          {'code': 'T2', 'title': 'Topic two', 'kind': 'viva'},
        ],
        'pass_percent': 66,
        'people': [
          {
            'employee_id': 'e-1',
            'name': 'Caller A',
            'branch': {'id': 1, 'name': 'Branch one'},
            'cells': {
              'T1': {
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
            },
          },
        ],
      });

      expect(matrix.passPercent, 66);
      expect(matrix.topics.map((topic) => topic.code), ['T1', 'T2']);
      expect(matrix.people.single.cell('T1')!.level, 2);
      expect(matrix.people.single.cell('T1')!.needsTraining, isTrue);
      expect(matrix.people.single.cell('T1')!.lastSession, isNotNull);
    });

    test('training sessions parse the contract rows, meet link and trainer',
        () {
      final sessions = [
        for (final row in [
          {
            'id': 7,
            'topic_code': 'C12',
            'topic_title': 'Topic one',
            'title': 'Session one',
            'starts_at': '2026-12-03T09:30:00.000Z',
            'minutes': 60,
            'mode': 'online',
            'location': {'id': 1, 'name': 'Branch one'},
            'meet_url': 'https://meet.example.test/training',
            'trainer': {'user_id': null, 'name': 'Trainer One'},
            'status': 'scheduled',
            'attendees': [
              {'status': 'invited', 'attendance': 'present'},
              {'status': 'invited', 'attendance': null},
            ],
          },
        ])
          CrmTrainingSession.parse(row),
      ];

      expect(sessions.single!.topic, 'Topic one');
      expect(sessions.single!.place, 'Branch one');
      expect(sessions.single!.link, 'https://meet.example.test/training');
      expect(sessions.single!.trainer, 'Trainer One');
      expect(sessions.single!.invited, 2);
      expect(sessions.single!.present, 1);
    });
  });
}
