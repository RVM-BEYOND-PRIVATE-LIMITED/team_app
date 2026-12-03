// Pack 04 (team_app admin and operations): the omitted blocks now drawn from
// the live Team API — fee amounts and the next call, batch seats/allot/joined,
// Monday joining list and reasons, absent streaks, dropout recommend/decide,
// desk counts detail, phone-change ID/note, view-request detail, fee-plan
// price list, complaint Seen/reopen/resolution, ops alert drill-down, total
// fees and the targets write with the HoO setting.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/complaints/complaints_screens.dart';
import 'package:rvm_team_app/features/desk/desk_screens.dart';
import 'package:rvm_team_app/features/ops/ops_screens.dart';
import 'package:rvm_team_app/features/scorecards/scorecard_screens.dart';
import 'package:rvm_team_app/injection.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

void main() {
  late _MockStage2 repo;
  late _MockTeamAuthBloc auth;

  setUp(() {
    repo = _MockStage2();
    auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.hoo, username: 'Asha'),
    ));
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Widget withAuth(Widget app) =>
      BlocProvider<TeamAuthBloc>.value(value: auth, child: app);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(withAuth(MaterialApp(
      theme: RvmTheme.light(),
      home: screen,
    )));
    await tester.pumpAndSettle();
  }

  group('models parse the live Pack 04 shapes', () {
    test('fee amounts stay optional (an Admin Manager gets none)', () {
      final withMoney = FeeFollowup.tryParse({
        'admission_id': 'a1',
        'student_name': 'Test',
        'admission_number': 'A1',
        'course_fee_paise': 3000000,
        'paid_paise': 1000000,
        'total_due_paise': 2000000,
        'overdue_paise': 500000,
      })!;
      expect(withMoney.hasAmounts, isTrue);
      expect(withMoney.courseFeePaise, 3000000);
      expect(withMoney.overduePaise, 500000);
      final without = FeeFollowup.tryParse({
        'admission_id': 'a2',
        'student_name': 'Test',
        'admission_number': 'A2',
      })!;
      expect(without.hasAmounts, isFalse);
    });

    test('absent streak, desk detail and view detail parse', () {
      final s = AbsentStreak.tryParse({
        'student_id': 's1',
        'student_name': 'Test',
        'admission_number': 'A1',
        'streak_count': 4,
        'missed_classes': 6,
        'fee_hold': true,
        'phone_masked': 'xxxxxx1234',
        'dropout_recommended': true,
      })!;
      expect(s.streakCount, 4);
      expect(s.feeHold, isTrue);
      expect(s.dropoutRecommended, isTrue);
      final q = DeskQueue.fromJson({
        'count': 3,
        'available': true,
        'detail': {
          'oldest_age_hours': 5,
          'kinds': {'Fees': 2},
          'done_today': 1,
        },
      }, key: 'complaints_open');
      expect(q.detail?.oldestAgeHours, 5);
      expect(q.detail?.kinds['Fees'], 2);
      final v = ViewRequest.tryParse({
        'id': 'v1',
        'student_name': 'Test',
        'video_title': 'Lesson 4',
        'reason': 'Missed it',
        'watched_pct': 42.5,
        'access_ends_on': '2026-12-31',
      })!;
      expect(v.asked, 'Missed it');
      expect(v.watchedPct, 42.5);
      expect(v.accessEndsOn, '2026-12-31');
    });

    test('joining, total fees and settings parse', () {
      final joining = OpsJoining.fromJson({
        'date': '2026-11-30',
        'counts': {'no_batch': 1, 'allotted': 2, 'joined': 3, 'expected': 6},
        'students': [
          {
            'admission_id': 'a1',
            'student_name': 'Test',
            'admission_number': 'A1',
            'phase': 'allotted',
          }
        ],
      });
      expect(joining.expected, 6);
      expect(joining.students.single.phase, 'allotted');
      final fees = TotalFeesReport.fromJson({
        'branches': [
          {
            'location_id': 1,
            'name': 'Branch',
            'students': 2,
            'total_fees_paise': 100,
            'paid_paise': 40,
            'due_paise': 60,
            'by_course': [
              {'course_id': 'c1', 'name': 'Design', 'students': 2}
            ],
          }
        ],
        'total': {
          'students': 2,
          'total_fees_paise': 100,
          'paid_paise': 40,
          'due_paise': 60,
        },
      });
      expect(fees.branches.single.byCourse.single.name, 'Design');
      expect(fees.duePaise, 60);
      final settings = SettingsView.fromJson({
        'settings': [
          {
            'module': 'scorecards',
            'key': 'hoo_sets_am_targets',
            'value': true,
            'type': 'boolean',
          }
        ],
      });
      expect(settings.byKey('scorecards', 'hoo_sets_am_targets')?.asBool, isTrue);
    });
  });

  testWidgets('batch allot lists live seats, allots and marks joined',
      (tester) async {
    when(() => repo.opsBatches('a1')).thenAnswer((_) async =>
        OpsBatchList.fromJson({
          'admission_id': 'a1',
          'batches': [
            {
              'batch_id': 'b1',
              'name': 'Morning ARTCAM',
              'start_date': '2026-12-01',
              'start_time': '09:00',
              'end_time': '11:00',
              'faculty_name': 'Faculty One',
              'seats_left': 4,
            }
          ],
        }));
    when(() => repo.allotBatch(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.markBatchJoined(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});

    await pump(tester, const BatchAllotScreen(admissionId: 'a1'));
    expect(find.text('Morning ARTCAM'), findsOneWidget);
    expect(find.textContaining('Faculty One'), findsOneWidget);
    await tester.tap(find.text('Morning ARTCAM'));
    await tester.pumpAndSettle();
    verify(() => repo.allotBatch('a1', 'b1', key: any(named: 'key'))).called(1);
    await tester.tap(find.text('Mark joined'));
    await tester.pumpAndSettle();
    verify(() => repo.markBatchJoined('a1', key: any(named: 'key'))).called(1);
  });

  testWidgets('Monday joining lists students and writes a reason',
      (tester) async {
    when(() => repo.opsJoining()).thenAnswer((_) async => OpsJoining.fromJson({
          'date': '2026-11-30',
          'counts': {
            'no_batch': 1,
            'allotted': 0,
            'joined': 0,
            'expected': 1,
            'joined_pct': 0,
          },
          'students': [
            {
              'admission_id': 'a1',
              'student_name': 'Student Join',
              'admission_number': 'ADM-J',
              'courses': 'Design',
              'phase': 'no_batch',
              'batch_names': <String>[],
            }
          ],
        }));
    when(() => repo.opsJoiningCourses()).thenAnswer((_) async =>
        OpsJoiningCourses.fromJson({'date': '2026-11-30', 'courses': const []}));
    when(() => repo.setJoiningReason(any(),
        reason: any(named: 'reason'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async {});

    await pump(tester, const OpsJoiningScreen());
    expect(find.text('Student Join'), findsOneWidget);
    await tester.tap(find.byTooltip('Write the reason'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Moved to another city');
    await tester.tap(find.text('Save reason'));
    await tester.pumpAndSettle();
    verify(() => repo.setJoiningReason('a1',
        reason: 'Moved to another city',
        note: any(named: 'note'),
        key: any(named: 'key'))).called(1);
  });

  testWidgets('dropout decide is offered only to the HoO', (tester) async {
    final list = OpsDropoutList.fromJson({
      'status': null,
      'dropouts': [
        {
          'id': 'd1',
          'admission_id': 'a1',
          'student_id': 's1',
          'student_name': 'Student Drop',
          'admission_number': 'ADM-D',
          'reason': 'Fees',
          'decision': 'pending',
        }
      ],
    });
    when(() => repo.opsDropouts()).thenAnswer((_) async => list);
    when(() => repo.decideDropout(any(),
        decision: any(named: 'decision'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async {});

    await pump(tester, const OpsDropoutScreen());
    expect(find.text('Student Drop'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark dropout'));
    await tester.pumpAndSettle();
    verify(() => repo.decideDropout('d1',
        decision: 'mark', note: any(named: 'note'), key: any(named: 'key')))
        .called(1);

    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.adminManager),
    ));
    await pump(tester, const OpsDropoutScreen());
    expect(find.byType(PopupMenuButton<String>), findsNothing);
  });

  testWidgets('desk home draws the queue detail', (tester) async {
    when(() => repo.deskCounts()).thenAnswer((_) async => [
          DeskQueue.fromJson({
            'count': 3,
            'available': true,
            'detail': {
              'oldest_age_hours': 5,
              'kinds': {'Fees': 2},
              'done_today': 1,
            },
          }, key: 'complaints_open'),
        ]);
    await pump(tester, const DeskHomeScreen());
    expect(find.textContaining('oldest 5 h'), findsOneWidget);
    expect(find.textContaining('1 done today'), findsOneWidget);
    expect(find.textContaining('Fees 2'), findsOneWidget);
  });

  testWidgets('phone changes show the asked reason and the note',
      (tester) async {
    when(() => repo.phoneChanges()).thenAnswer((_) async => [
          PhoneChangeRequest.tryParse({
            'id': 'p1',
            'student_name': 'Student Phone',
            'phone_masked': '98XXXXXX01',
            'reason': 'Lost the phone',
            'note': 'Bring Aadhaar',
          })!,
        ]);
    await pump(tester, const PhoneChangesScreen());
    expect(find.textContaining('Asked: Lost the phone'), findsOneWidget);
    expect(find.textContaining('Note: Bring Aadhaar'), findsOneWidget);
  });

  testWidgets('view requests show why, how far and when access ends',
      (tester) async {
    when(() => repo.viewRequests()).thenAnswer((_) async => [
          ViewRequest.tryParse({
            'id': 'v1',
            'student_name': 'Student View',
            'video_title': 'Lesson 4',
            'reason': 'Missed it',
            'watched_pct': 42.5,
            'access_ends_on': '2026-12-31',
          })!,
        ]);
    await pump(tester, const ViewRequestsScreen());
    expect(find.textContaining('Asked: Missed it'), findsOneWidget);
    expect(find.textContaining('Watched 42.5%'), findsOneWidget);
    expect(find.textContaining('Access ends 2026-12-31'), findsOneWidget);
  });

  testWidgets('fee plan checks the sum against the server price list',
      (tester) async {
    when(() => repo.feePlanPending()).thenAnswer((_) async => [
          FeePlanPending.tryParse({
            'admission_id': 'a1',
            'admission_number': 'ADM-1',
            'student_name': 'Student Plan',
            'admission_channel': 'app',
            'course_fee_paise': 3000000,
            'paid_paise': 0,
            'balance_paise': 3000000,
          })!,
        ]);
    when(() => repo.feePlans()).thenAnswer((_) async => [
          FeePlanPending.tryParse({
            'admission_id': 'a1',
            'admission_number': 'ADM-1',
            'student_name': 'Student Plan',
            'admission_channel': 'app',
            'course_fee_paise': 3000000,
            'paid_paise': 0,
            'balance_paise': 3000000,
          })!,
        ]);
    when(() => repo.setFeePlan(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});

    await pump(tester, const FeePlanScreen());
    await tester.tap(find.text('Student Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Course fee'), findsOneWidget);
    expect(find.textContaining('course fee on the price list'), findsOneWidget);
    await tester.tap(find.text('Save plan'));
    await tester.pumpAndSettle();
    verify(() => repo.setFeePlan('a1', any(), key: any(named: 'key'))).called(1);
  });

  testWidgets('complaint thread shows the resolution note and reopen window',
      (tester) async {
    when(() => repo.complaint('c1')).thenAnswer((_) async =>
        ComplaintThread.fromJson({
          'complaint': {
            'id': 'c1',
            'category': 'Fees',
            'student_name': 'Student One',
            'status': 'resolved',
            'branch_name': 'Branch One',
            'first_seen_at': '2026-11-30T05:00:00Z',
            'resolved_at': '2026-11-30T09:00:00Z',
            'reopen_until': '2026-12-07T09:00:00Z',
            'resolution_note': 'Receipt sent',
          },
          'messages': const [],
        })!);
    await pump(tester, const ComplaintThreadScreen(id: 'c1'));
    expect(find.text('What fixed it'), findsOneWidget);
    expect(find.text('Receipt sent'), findsOneWidget);
    expect(find.textContaining('reopen until'), findsOneWidget);
    expect(find.textContaining('Branch One'), findsWidgets);
  });

  testWidgets('branch drill-down shows joining, absences and fees',
      (tester) async {
    when(() => repo.opsBranchOverview(1)).thenAnswer((_) async =>
        OpsBranchOverview.fromJson({
          'location_id': 1,
          'branch_name': 'Branch One',
          'date': '2026-11-30',
          'joining': {
            'no_batch': 1,
            'allotted': 2,
            'joined': 3,
            'expected': 6,
            'joined_pct': 50,
          },
          'absent_three_in_a_row': 2,
          'dropouts_pending': 1,
          'fees': {
            'total_fees_paise': 100000,
            'paid_paise': 60000,
            'due_paise': 40000,
          },
        }));
    await pump(tester,
        const OpsBranchScreen(locationId: 1, branchName: 'Branch One'));
    expect(find.text('Branch One'), findsWidgets);
    expect(find.text('Absent three in a row'), findsWidgets);
    expect(find.text('Total fees'), findsOneWidget);
  });

  testWidgets('total fees report shows branches and courses', (tester) async {
    when(() => repo.totalFees()).thenAnswer((_) async => TotalFeesReport.fromJson({
          'branches': [
            {
              'location_id': 1,
              'name': 'Branch One',
              'students': 2,
              'total_fees_paise': 100000,
              'paid_paise': 60000,
              'due_paise': 40000,
              'by_course': [
                {
                  'course_id': 'c1',
                  'name': 'Design',
                  'students': 2,
                  'total_fees_paise': 100000,
                  'paid_paise': 60000,
                  'due_paise': 40000,
                }
              ],
            }
          ],
          'total': {
            'students': 2,
            'total_fees_paise': 100000,
            'paid_paise': 60000,
            'due_paise': 40000,
          },
        }));
    await pump(tester, const FeesReportScreen());
    expect(find.text('Total fees'), findsOneWidget);
    expect(find.text('Branch One'), findsOneWidget);
    expect(find.textContaining('Design'), findsOneWidget);
  });

  testWidgets('targets can be set and the HoO setting toggled', (tester) async {
    when(() => repo.targets()).thenAnswer((_) async => TargetsView.fromJson({
          'period': 'week',
          'can_set': 'all',
          'keys': [
            {'key': 'attendance_pct', 'unit': 'percent', 'better': 'higher'},
          ],
          'targets': const [],
        }));
    when(() => repo.settings()).thenAnswer((_) async => SettingsView.fromJson({
          'settings': [
            {
              'module': 'scorecards',
              'key': 'hoo_sets_am_targets',
              'value': false,
              'type': 'boolean',
            }
          ],
        }));
    when(() => repo.saveTarget(
          metricKey: any(named: 'metricKey'),
          locationId: any(named: 'locationId'),
          period: any(named: 'period'),
          startsOn: any(named: 'startsOn'),
          value: any(named: 'value'),
          better: any(named: 'better'),
          key: any(named: 'key'),
        )).thenAnswer((_) async {});
    when(() => repo.saveSetting(
          module: any(named: 'module'),
          settingKey: any(named: 'settingKey'),
          value: any(named: 'value'),
          idempotencyKey: any(named: 'idempotencyKey'),
        )).thenAnswer((_) async {});

    await pump(tester, const TargetsScreen());
    expect(find.text('Set a target'), findsOneWidget);
    expect(find.textContaining('Head of Operations sets'), findsOneWidget);
    await tester.tap(find.text('Set a target'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '1');
    await tester.enterText(find.byType(TextField).at(1), '90');
    await tester.tap(find.text('Save target'));
    await tester.pumpAndSettle();
    verify(() => repo.saveTarget(
          metricKey: 'attendance_pct',
          locationId: 1,
          period: 'week',
          startsOn: any(named: 'startsOn'),
          value: 90,
          better: 'higher',
          key: any(named: 'key'),
        )).called(1);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    verify(() => repo.saveSetting(
          module: 'scorecards',
          settingKey: 'hoo_sets_am_targets',
          value: true,
          idempotencyKey: any(named: 'idempotencyKey'),
        )).called(1);
  });
}
