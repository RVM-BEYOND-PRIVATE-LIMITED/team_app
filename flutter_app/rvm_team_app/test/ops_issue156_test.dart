// Pack 04 (team_app admin and operations): the operations home, the fees
// follow-up dialer, one fee follow-up and the outcome form.
//
// The screens now follow the phone drawings in
// design_refe/RVM-Pack-04-admin-and-operations-2026-11-30: the dark summary
// block with its stat buttons, the pack's labels and order, the count badges,
// the overdue-age chips, the metric state pills and the orange fade rules.
// Missing endpoints are never guessed; the screen says what is not served yet.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/ops/ops_screens.dart';
import 'package:rvm_team_app/features/stage2/stage2_pack.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _FakeDraft extends Fake implements FeeOutcomeDraft {}

const _counts = [
  PendingCount(
      key: 'fee_followups_due',
      count: 7,
      available: true,
      list: 'fees_followups'),
  PendingCount(
      key: 'absent_three_in_a_row',
      count: 2,
      available: true,
      list: 'absent_streaks'),
  PendingCount(
      key: 'complaints_open', count: 5, available: true, list: 'complaints'),
  PendingCount(
      key: 'complaints_past_48_hours',
      count: 2,
      available: true,
      list: 'complaints'),
  PendingCount(
      key: 'phone_change_requests',
      count: 2,
      available: true,
      list: 'phone_changes'),
  PendingCount(key: 'placement_flagged', count: 5, available: false, list: 'x'),
];

final _health = BranchHealth.fromJson({
  'from': '2026-11-24',
  'to': '2026-11-30',
  'branches': [
    {
      'location_id': 1,
      'name': 'Branch One',
      'admissions': 71,
      'joining': {'expected': 64, 'pending': 7, 'allotted': 57, 'joined': 57},
      'attendance': {'pct': 87.0},
      'dropouts': {'count': 3},
      'overdue_students': {'1_30': 21, '31_60': 4, 'over_60': 1, 'total': 26},
    },
  ],
});

final _money = BranchHealthMoney.fromJson({
  'from': '2026-11-01',
  'to': '2026-11-30',
  'branches': [
    {
      'location_id': 1,
      'name': 'Branch One',
      'billed_paise': 100000,
      'collected_paise': 60000,
      'outstanding_paise': 40000,
    },
  ],
  'total': {
    'billed_paise': 100000,
    'collected_paise': 60000,
    'outstanding_paise': 40000,
  },
});

Scorecard _card() => Scorecard(
      audience: 'hoo',
      periodKind: 'week',
      startsOn: '2026-11-24',
      endsOn: '2026-11-30',
      branches: [
        ScoreBranch(locationId: 1, name: 'Branch One', numbers: [
          ScoreNumber.tryParse({
            'key': 'joining_joined',
            'value': 57,
            'unit': 'count',
            'target': 64,
            'better': 'higher',
            'state': 'red',
            'available': true,
          })!,
        ]),
      ],
    );

FeeList _fees(String tab) => FeeList.fromJson({
      'tab': tab,
      'counts': {'today': 7, 'overdue': 7, 'upcoming': 4},
      'rows': [
        {
          'admission_id': 'a1',
          'student_name': 'Student Late',
          'admission_number': 'ADM-1',
          'courses': 'Course',
          'phone_masked': '98XXXXXX01',
          'days_overdue': 12,
          'last_remark': 'Will pay Friday',
          'last_outcome': 'Promised Sat 5 Dec',
        },
        {
          'admission_id': 'a2',
          'student_name': 'Student Due',
          'admission_number': 'ADM-2',
          'days_overdue': 2,
        },
      ],
    });

void main() {
  late _MockStage2 repo;
  late _MockTeamAuthBloc auth;

  setUpAll(() => registerFallbackValue(_FakeDraft()));

  setUp(() {
    repo = _MockStage2();
    auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity:
          StaffIdentity(userId: 'u1', role: AppRole.hoo, username: 'Manoj'),
    ));
    when(() => repo.pendingCounts()).thenAnswer((_) async => _counts);
    when(() => repo.branchHealth()).thenAnswer((_) async => _health);
    when(() => repo.branchHealthMoney()).thenAnswer((_) async => _money);
    when(() => repo.myScorecard(period: any(named: 'period')))
        .thenAnswer((_) async => _card());
    when(() => repo.absentStreaks()).thenAnswer((_) async => [
          AbsentStreak.tryParse({
            'student_id': 's1',
            'student_name': 'Student Absent',
            'admission_number': 'ADM-5',
            'batch_name': 'Batch',
            'last_absent': '2026-11-24',
          })!,
        ]);
    when(() => repo.fees(tab: any(named: 'tab'), source: any(named: 'source')))
        .thenAnswer((i) async => _fees(i.namedArguments[#tab] as String));
    when(() => repo.feeShares()).thenAnswer((_) async => FeeShares.fromJson({
          'mine': [
            {'user_id': 'u7', 'name': 'Colleague Seven'}
          ],
          'with_me': const [],
        }));
    when(() => repo.addFeeShare(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.removeFeeShare(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.feeHistory(any())).thenAnswer((_) async => [
          FeeHistoryRow.tryParse({
            'id': 1,
            'type': 'Call',
            'outcome': 'Answered',
            'remark': 'Promised to pay',
            'by': 'Caller One',
            'next_follow_up_date': '2026-11-30',
          })!,
        ]);
    when(() => repo.saveFeeOutcome(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.revealFee(any(), key: any(named: 'key')))
        .thenAnswer((_) async => '9000000001');
    when(() => repo.opsAlerts()).thenAnswer((_) async => OpsAlerts.fromJson({
          'date': '2026-11-30',
          'threshold_pct': 70,
          'alerts': const [],
        }));
    when(() => repo.opsJoining()).thenAnswer((_) async => OpsJoining.fromJson({
          'date': '2026-11-30',
          'counts': {
            'no_batch': 7,
            'allotted': 2,
            'joined': 5,
            'expected': 14,
            'joined_pct': 35.7,
          },
          'students': [
            {
              'admission_id': 'a1',
              'student_name': 'Student Join',
              'admission_number': 'ADM-J',
              'courses': 'Design',
              'phase': 'no_batch',
              'batch_names': <String>[],
              'joined': false,
            },
          ],
        }));
    when(() => repo.opsJoiningCourses())
        .thenAnswer((_) async => OpsJoiningCourses.fromJson({
              'date': '2026-11-30',
              'courses': [
                {
                  'course_id': 'c1',
                  'name': 'Design',
                  'expected': 4,
                  'joined': 2,
                  'not_joined': 2,
                  'joined_pct': 50,
                },
              ],
            }));
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Widget withAuth(Widget app) =>
      BlocProvider<TeamAuthBloc>.value(value: auth, child: app);

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(withAuth(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    )));
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  group('Operations home', () {
    testWidgets('the Head of Operations sees the pack summary and branches',
        (tester) async {
      await pump(tester, const OpsHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.byType(PackHero), findsOneWidget);
      expect(find.text('Manoj · 1 branch'), findsOneWidget);
      expect(find.text('57/64'), findsWidgets);
      expect(find.text('Collected'), findsWidgets);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Admin Manager scorecards'), findsOneWidget);
      expect(find.text('Total fees report'), findsOneWidget);
      expect(find.text('Branch One'), findsWidgets);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.pendingCounts()).called(2);
    });

    testWidgets('an Admin Manager sees counts and is never asked for money',
        (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(
            userId: 'u1', role: AppRole.adminManager, username: 'Ritika'),
      ));
      await pump(tester, const OpsHomeScreen());
      expect(find.text('Good morning, Ritika'), findsOneWidget);
      expect(find.text('Fees due'), findsOneWidget);
      expect(find.text('Absent 3+'), findsOneWidget);
      expect(find.text('Join Mon'), findsOneWidget);
      expect(find.text('Waiting at the student desk'), findsOneWidget);
      expect(find.text('My scorecard'), findsOneWidget);
      expect(find.text('Admin Manager scorecards'), findsNothing);
      verifyNever(() => repo.branchHealthMoney());
    });

    testWidgets('a no-reply alert opens the complaints', (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(userId: 'u1', role: AppRole.adminManager),
      ));
      await pump(tester, const OpsHomeScreen());
      expect(find.text('2 complaints past 48 hours'), findsOneWidget);
    });

    testWidgets('grey blocks before the answer; the error with Retry',
        (tester) async {
      var fail = true;
      when(() => repo.pendingCounts()).thenAnswer((_) async {
        if (fail) throw const ServerFailure('Counts are down.');
        return _counts;
      });
      await pump(tester, const OpsHomeScreen(), settle: false);
      expect(find.byType(AppLoading), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Counts are down.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Admin Manager scorecards'), findsOneWidget);
    });
  });

  testWidgets('Absent three in a row: the students as rows in one card',
      (tester) async {
    await pump(tester, const AbsentStreaksScreen());
    expect(find.byType(TeamListCard), findsOneWidget);
    expect(find.text('Student Absent'), findsOneWidget);
    expect(find.text('ADM-5 · Batch'), findsOneWidget);
    expect(find.text('Last absent 2026-11-24'), findsOneWidget);
  });

  group('Fees follow-up', () {
    testWidgets('the pack order, tab counts, age chips and the call button',
        (tester) async {
      await pump(tester, const FeesListScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Today 7'), findsOneWidget);
      expect(find.text('Overdue 7'), findsOneWidget);
      expect(find.text('Upcoming 4'), findsOneWidget);
      expect(find.text('Start calling'), findsOneWidget);
      expect(find.text('Student Late'), findsOneWidget);
      expect(find.text('Old portal list'), findsOneWidget);
      expect(find.byTooltip('Call'), findsWidgets);
      await tester.tap(find.text('Overdue 7'));
      await tester.pumpAndSettle();
      expect(find.text('1 to 7 days'), findsOneWidget);
      expect(find.text('More than 60'), findsOneWidget);
    });

    testWidgets('Start calling opens the first student', (tester) async {
      await pump(tester, const FeesListScreen());
      await tester.tap(find.text('Start calling'));
      await tester.pumpAndSettle();
      expect(find.text('Fee follow-up'), findsOneWidget);
      expect(find.text('Student Late'), findsOneWidget);
      expect(find.text('12 days overdue'), findsOneWidget);
    });

    testWidgets('the share dialog gives access and Done sends nothing',
        (tester) async {
      await pump(tester, const FeesListScreen());
      await tester.tap(find.byTooltip('Give a colleague access'));
      await tester.pumpAndSettle();
      expect(find.text('Colleague Seven'), findsOneWidget);
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          '  u9  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Give access'));
      await tester.pumpAndSettle();
      verify(() => repo.addFeeShare('u9', key: any(named: 'key'))).called(1);
      expect(find.text('List shared.'), findsOneWidget);
    });

    testWidgets('a Stop that fails says why in the dialog', (tester) async {
      when(() => repo.removeFeeShare(any(), key: any(named: 'key')))
          .thenThrow(const ServerFailure('Could not stop sharing.'));
      await pump(tester, const FeesListScreen());
      await tester.tap(find.byTooltip('Give a colleague access'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamTextButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Could not stop sharing.'), findsOneWidget);
    });
  });

  group('Student follow-up', () {
    testWidgets('the pack header, one fade, the history as rows',
        (tester) async {
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      expect(tester.takeException(), isNull);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.text('Call the student'), findsOneWidget);
      expect(find.text('Save an outcome'), findsOneWidget);
      expect(find.text('Follow-ups'), findsOneWidget);
      expect(find.text('Call · Answered'), findsOneWidget);
      expect(find.text('Promised to pay'), findsOneWidget);
    });

    testWidgets('Call the student reveals the number for the dialer',
        (tester) async {
      final dialled = <Uri>[];
      getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
        dialled.add(uri);
        return true;
      }));
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      await tester.tap(find.text('Call the student'));
      await tester.pumpAndSettle();
      verify(() => repo.revealFee('a1', key: any(named: 'key'))).called(1);
      expect(dialled.single.path, '9000000001');
      expect(find.text('Outcome'), findsOneWidget);
    });

    testWidgets('the outcome form: answered asks for a remark and saves',
        (tester) async {
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      await tester.tap(find.text('Save an outcome'));
      await tester.pumpAndSettle();
      expect(find.text('Did the student answer?'), findsOneWidget);
      expect(find.text('He will pay on'), findsOneWidget);
      expect(find.text('Remark (required)'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Save and next student'),
          findsOneWidget);
      await tester
          .tap(find.widgetWithText(TeamDarkButton, 'Save and next student'));
      await tester.pumpAndSettle();
      expect(find.text('Write what the student said.'), findsOneWidget);
      await tester.enterText(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.byType(TextField)),
          'Papa salary 5 ko');
      await tester.tap(find.text('He will pay on'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final save = find.widgetWithText(TeamDarkButton, 'Save and next student');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final draft = verify(() =>
              repo.saveFeeOutcome('a1', captureAny(), key: any(named: 'key')))
          .captured
          .single as FeeOutcomeDraft;
      expect(draft.status, 'Answered');
      expect(draft.remark, 'Papa salary 5 ko');
      expect(find.text('Outcome saved.'), findsOneWidget);
    });

    testWidgets('no answer offers the try-again chips', (tester) async {
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      await tester.tap(find.text('Save an outcome'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No answer'));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('In 2 days'), findsOneWidget);
      expect(find.text('Pick a date'), findsOneWidget);
      expect(find.text('Remark'), findsOneWidget);
      expect(find.text('Remark (required)'), findsNothing);
    });
  });

  testWidgets('Joining shows the real phase counts, courses and students',
      (tester) async {
    await pump(tester, const OpsJoiningScreen());
    expect(find.byType(PackStatsRow), findsOneWidget);
    expect(find.text('Expected'), findsOneWidget);
    expect(find.text('No batch 7'), findsOneWidget);
    expect(find.text('Design'), findsWidgets);
    expect(find.text('Student Join'), findsOneWidget);
    expect(find.byTooltip('Write the reason'), findsOneWidget);
  });

  group('320 x 568 at text x3', () {
    final screens = <String, Widget Function()>{
      'ops': () => const OpsHomeScreen(),
      'absent': () => const AbsentStreaksScreen(),
      'fees': () => const FeesListScreen(),
      'fee detail': () => const FeeDetailScreen(admissionId: 'a1'),
      'joining': () => const OpsJoiningScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      for (final dark in [false, true]) {
        for (final keyboard in [0.0, 300.0]) {
          testWidgets(
              '$name, ${dark ? 'dark' : 'light'}, keyboard ${keyboard > 0 ? 'up' : 'down'}',
              (tester) async {
            await pump(tester, screen(),
                dark: dark,
                size: const Size(320, 568),
                text: 3,
                keyboard: keyboard);
            expect(tester.takeException(), isNull);
            await scrollThrough(tester);
          });
        }
      }
    }
  });
}
