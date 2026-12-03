// Pack 06 · Placement: the nine phone screens the CEO drew, with no Scheduler
// Dio registered. These pin the graceful fallback: the Stage 2 lists still
// draw, and the Pack 06 shapes (today so far, server search, the caller rows)
// stay hidden instead of failing. The backend shapes themselves are pinned in
// placement_pack06_backend_test.dart.
//
// What these pin:
// - Home: four real counts from the Campus lists, Start calling and Find a
//   company, the flagged proof, the next companies and the open checks; the
//   pack's "Today so far" is absent when the summary client is absent.
// - Follow-ups: the four buckets and their counts, the masked number and the
//   call disc; search falls back to the loaded rows and says so.
// - Company, Calling, Result: the real follow-up row, the number only at call
//   time, and the outcomes the Campus call endpoint accepts.
// - Proofs and the proof check: the 14-day clock, both calls, the one-reward
//   lock, Approve/Reject and Next proof check.
// - Verification call: the student and company forms save through the real
//   proof-call endpoint.
// - Head of Placement: the real overdue/late totals; caller rows are omitted
//   when the Scheduler client is absent.
// - Every screen at 320 x 568, text x3, dark: no overflow.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/placement/placement_company_screens.dart';
import 'package:rvm_team_app/features/placement/placement_screens.dart';
import 'package:rvm_team_app/features/placement/placement_shared.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

TeamAccess get _access => TeamAccess.fromJson({
      'punched_in': true,
      'on_shift': true,
      'employee': {'full_name': 'Ritika'},
      'shift': {'start': '09:00', 'end': '18:00'},
      'device': {'status': 'bound'},
      'session': {'live': true},
      'modules': [
        {'key': 'placement'}
      ],
    });

/// A day `days` ago in the same YYYY-MM-DD the server sends, so the pack's
/// "Overdue N days" text stays true on any run date.
String _daysAgo(int days) {
  final now = DateTime.now();
  final d =
      DateTime(now.year, now.month, now.day).subtract(Duration(days: days));
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

PlacementFollowup _followup(
  String id,
  String name, {
  String? due,
  String status = 'in_progress',
  bool? mine = true,
  String? owner,
  String? city = 'Faridabad',
  String remark = 'Call after lunch.',
  int calls = 2,
}) =>
    PlacementFollowup.tryParse({
      'entry_id': id,
      'company_name': name,
      'phone_masked': '98XXXXXX0${id.substring(1)}',
      'status': status,
      'next_follow_up_on': due,
      'last_call_outcome': 'connected',
      'latest_remark': remark,
      'city': city,
      'turnover_band': 'Medium',
      'contact_name': 'Mr. R. Bansal',
      'contact_role': 'HR manager',
      'call_count': calls,
      if (mine != null) 'is_mine': mine,
      if (owner != null) 'owner_name': owner,
      'industry': 'Precision machining',
      'created_at': '2026-09-03',
      'verified_students': 6,
      'latest_student': 'Amit Verma',
    })!;

PlacementVerification _proof(
  String id,
  String student, {
  bool? flagged,
  String status = 'pending',
  bool hasProof = true,
  bool studentCall = true,
  bool companyCall = false,
  int age = 3,
  String? source = 'student',
  bool alreadyRewarded = false,
  String? payout,
  String? rejection,
}) =>
    PlacementVerification.tryParse({
      'id': id,
      'student_name': student,
      'company': 'Kaveriya Precision Tools',
      'role': 'VMC operator',
      'course': 'CNC + VMC',
      'source': source,
      'created_at': '2026-11-22',
      'age_days': age,
      'flagged': flagged ?? age >= 14,
      'status': status,
      'has_proof': hasProof,
      if (studentCall) 'student_call': '2026-11-28T10:00:00Z',
      if (companyCall) 'company_call': '2026-11-30T10:00:00Z',
      'student_call_note': 'Joined 2 Nov, still working.',
      'company_call_note': 'HR confirmed he joined.',
      'salary': '₹21,000 a month',
      'joining_date': '2026-11-02',
      'sent_at': '2026-11-22',
      'company_contact_name': 'Mr. R. Bansal',
      'company_contact_role': 'HR manager',
      'company_phone_masked': '98XXXXXX01',
      'already_rewarded': alreadyRewarded,
      if (payout != null) 'payout_status': payout,
      if (rejection != null) 'rejection_reason': rejection,
    })!;

void main() {
  late _MockStage2 repo;
  late List<Uri> dialled;
  late Map<String, List<PlacementFollowup>> byTab;
  late Map<String, List<PlacementVerification>> byStatus;

  setUp(() {
    repo = _MockStage2();
    dialled = [];
    byTab = {
      'today': [
        _followup('e2', 'Aravalika Hydraulics',
            due: '2026-11-30', city: 'Sector 59, Faridabad'),
      ],
      'overdue': [
        _followup('e1', 'Kaveriya Precision Tools',
            due: _daysAgo(10), city: 'Sector 24, Faridabad'),
      ],
      'upcoming': [
        _followup('e4', 'Nexacore Engineering',
            due: '2026-12-04', city: 'Sector 63, Noida'),
      ],
      'closed': [
        _followup('e5', 'Shivrekha Auto Parts', status: 'converted', due: null),
      ],
    };
    byStatus = {
      'pending': [
        _proof('v1', 'Amit Verma', studentCall: true, companyCall: true),
        _proof('v2', 'Sunil Rawat',
            studentCall: true, companyCall: false, hasProof: true, age: 4),
        _proof('v3', 'Pradeep Yadav',
            source: 'company', hasProof: false, studentCall: false, age: 6),
      ],
      'flagged': [
        _proof('v4', 'Mohit Bhati',
            source: 'company', studentCall: true, age: 16, flagged: true),
      ],
      'done': [
        _proof('v5', 'Ravi Shankar',
            status: 'done',
            age: 9,
            payout: 'paid',
            studentCall: true,
            companyCall: true),
        _proof('v6', 'Naveen Kumar',
            status: 'done', age: 9, rejection: 'Company says he never joined'),
      ],
    };
    when(() => repo.accessSafe())
        .thenAnswer((_) async => (data: _access, failure: null));
    when(() => repo.companyFollowups(tab: any(named: 'tab')))
        .thenAnswer((i) async => byTab[i.namedArguments[#tab]] ?? const []);
    when(() => repo.verifications(status: any(named: 'status'))).thenAnswer(
        (i) async => byStatus[i.namedArguments[#status]] ?? const []);
    when(() => repo.revealCompany(any(), key: any(named: 'key')))
        .thenAnswer((_) async => '9000000001');
    when(() => repo.recordCompanyCall(any(),
        outcome: any(named: 'outcome'),
        status: any(named: 'status'),
        inProgressState: any(named: 'inProgressState'),
        nextFollowUpOn: any(named: 'nextFollowUpOn'),
        remark: any(named: 'remark'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.revealPlacement(any(),
        kind: any(named: 'kind'),
        key: any(named: 'key'))).thenAnswer((_) async => '9000000002');
    when(() => repo.placementCall(any(),
        kind: any(named: 'kind'),
        outcome: any(named: 'outcome'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.placementProofUrl(any()))
        .thenAnswer((_) async => 'https://example.test/letter');
    when(() => repo.decidePlacement(any(),
        approve: any(named: 'approve'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async => const {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
    getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
      dialled.add(uri);
      return true;
    }));
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    ));
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> pumpAt(
      WidgetTester tester, String location, List<RouteBase> routes) async {
    final router = GoRouter(initialLocation: location, routes: routes);
    addTearDown(router.dispose);
    await tester.pumpWidget(
        MaterialApp.router(theme: RvmTheme.light(), routerConfig: router));
    await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -180),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  group('Placement home', () {
    testWidgets('the four counts, the two actions and the real rows',
        (tester) async {
      await pump(tester, const PlacementHomeScreen());
      expect(tester.takeException(), isNull);
      for (final label in ['Overdue', 'Proofs', 'Late']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Due today'), findsWidgets);
      expect(
          find.widgetWithText(TeamFadeButton, 'Start calling'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Find a company'),
          findsOneWidget);
      expect(find.text('Proof check past 14 days'), findsOneWidget);
      expect(find.textContaining('Mohit Bhati'), findsWidgets);
      expect(find.text('Call next'), findsOneWidget);
      expect(find.text('Kaveriya Precision Tools'), findsOneWidget);
      expect(find.text('Aravalika Hydraulics'), findsOneWidget);
      expect(find.text('Proof checks'), findsWidgets);
      expect(find.text('Jobs, drives and the Data Bank'), findsOneWidget);
      expect(find.text('Go to punch in'), findsOneWidget);
      // The pack's summary of today's calls needs an endpoint the app lacks.
      expect(find.text('Today so far'), findsNothing);
    });

    testWidgets('nothing due is the caught-up state', (tester) async {
      byTab = {for (final key in byTab.keys) key: const <PlacementFollowup>[]};
      byStatus = {
        for (final key in byStatus.keys) key: const <PlacementVerification>[]
      };
      await pump(tester, const PlacementHomeScreen());
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.text('Start calling'), findsOneWidget);
    });

    testWidgets('not punched in draws the punch-in state', (tester) async {
      when(() => repo.accessSafe()).thenAnswer((_) async => (
            data: TeamAccess.fromJson({
              'punched_in': false,
              'on_shift': false,
              'device': {'status': 'bound'},
              'session': {'live': true},
            }),
            failure: null
          ));
      await pump(tester, const PlacementHomeScreen());
      expect(find.text('Punch in to use Placement'), findsOneWidget);
      expect(find.text('CEO and Super Admin are not locked.'), findsOneWidget);
    });

    testWidgets('outside the shift draws its own state', (tester) async {
      when(() => repo.accessSafe()).thenAnswer((_) async => (
            data: TeamAccess.fromJson({
              'punched_in': true,
              'on_shift': false,
              'device': {'status': 'bound'},
              'session': {'live': true},
            }),
            failure: null
          ));
      await pump(tester, const PlacementHomeScreen());
      expect(find.text('Outside your shift'), findsOneWidget);
      expect(find.text('Check again'), findsOneWidget);
    });

    testWidgets('a failed load is the kit error with Retry', (tester) async {
      when(() => repo.companyFollowups(tab: any(named: 'tab'))).thenAnswer(
          (_) async => throw const ServerFailure('Follow-ups are down.'));
      when(() => repo.verifications(status: any(named: 'status'))).thenAnswer(
          (_) async => throw const ServerFailure('Proofs are down.'));
      await pump(tester, const PlacementHomeScreen());
      expect(find.text('Follow-ups are down.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('Start calling dials the oldest overdue company',
        (tester) async {
      await pumpAt(tester, '/placement', [
        GoRoute(
            path: '/placement',
            builder: (_, __) => const PlacementHomeScreen()),
        GoRoute(
            path: '/placement/call/:id',
            builder: (_, s) => Text('call ${s.pathParameters['id']}')),
      ]);
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Start calling'),
          warnIfMissed: false);
      await tester.pumpAndSettle();
      verify(() => repo.revealCompany('e1', key: any(named: 'key'))).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '9000000001')]);
      expect(find.text('call e1'), findsOneWidget);
    });
  });

  group('Company follow-ups', () {
    testWidgets('the buckets, counts, masked number and call disc',
        (tester) async {
      await pump(tester, const PlacementFollowupsScreen());
      expect(find.widgetWithText(ChoiceChip, 'Overdue 1'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Today 1'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Coming up 1'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Closed'), findsOneWidget);
      expect(find.text('Kaveriya Precision Tools'), findsOneWidget);
      expect(find.textContaining('98XXXXXX01'), findsOneWidget);
      expect(find.text('Overdue 10 days'), findsOneWidget);
      expect(find.byTooltip('Call Kaveriya Precision Tools'), findsOneWidget);
    });

    testWidgets('the Today chip shows that list', (tester) async {
      await pump(tester, const PlacementFollowupsScreen());
      await tester.tap(find.widgetWithText(ChoiceChip, 'Today 1'));
      await tester.pumpAndSettle();
      expect(find.text('Aravalika Hydraulics'), findsOneWidget);
      expect(find.text('Kaveriya Precision Tools'), findsNothing);
      expect(find.widgetWithText(TeamDarkButton, 'Start calling · Today'),
          findsOneWidget);
    });

    testWidgets('search filters the loaded rows and says what it cannot do',
        (tester) async {
      await pump(tester, const PlacementFollowupsScreen(openSearch: true));
      expect(find.text('Find a company'), findsOneWidget);
      expect(find.text('Company name'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'nex');
      await tester.pumpAndSettle();
      expect(find.text('Nexacore Engineering'), findsOneWidget);
      expect(find.textContaining('server search'), findsOneWidget);
    });

    testWidgets('nothing overdue is its own state', (tester) async {
      byTab['overdue'] = const [];
      await pump(tester, const PlacementFollowupsScreen());
      expect(find.text('Nothing overdue'), findsOneWidget);
    });

    testWidgets('someone else\'s company hides the number and the call',
        (tester) async {
      byTab['overdue'] = [
        _followup('e1', 'Kaveriya Precision Tools',
            due: '2026-11-20', mine: false, owner: 'Sonam'),
      ];
      await pump(tester, const PlacementFollowupsScreen());
      expect(find.text('Number hidden · not your company'), findsOneWidget);
      expect(find.byTooltip('Call Kaveriya Precision Tools'), findsNothing);
    });
  });

  group('Company page', () {
    testWidgets('shows the real row, contact and actions', (tester) async {
      final f = _followup('e1', 'Kaveriya Precision Tools',
          due: '2026-11-20', owner: 'Ritika');
      await pump(tester, PlacementCompanyScreen(id: 'e1', initial: f));
      expect(find.text('Kaveriya Precision Tools'), findsWidgets);
      expect(find.textContaining('Faridabad, Medium'), findsOneWidget);
      expect(find.text('Mr. R. Bansal · HR manager'), findsOneWidget);
      expect(find.textContaining('98XXXXXX01'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Call'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Change follow-up'),
          findsOneWidget);
      expect(find.text('RVM students here'), findsOneWidget);
      expect(find.text('Jobs and drives with this company'), findsOneWidget);
    });

    testWidgets('a converted company has no call and says it is closed',
        (tester) async {
      final f = _followup('e5', 'Shivrekha Auto Parts',
          status: 'converted', due: null);
      await pump(tester, PlacementCompanyScreen(id: 'e5', initial: f));
      expect(find.textContaining('Closed as converted'), findsOneWidget);
      final call = tester
          .widget<TeamFadeButton>(find.widgetWithText(TeamFadeButton, 'Call'));
      expect(call.onPressed, isNull);
    });
  });

  group('Calling, Result, verification call', () {
    testWidgets('the calling screen shows the number only from the call args',
        (tester) async {
      final f = _followup('e1', 'Kaveriya Precision Tools', due: '2026-11-20');
      await pump(
          tester,
          PlacementCallScreen(
              id: 'e1',
              args: PlacementCallArgs(followup: f, phone: '9811023231')));
      expect(find.text('Calling'), findsOneWidget);
      expect(find.text('9811023231'), findsOneWidget);
      expect(find.text('On a call'), findsOneWidget);
      expect(find.text('Ask on this call'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Fill the result'),
          findsOneWidget);
      expect(
          find.widgetWithText(TeamOutlineButton, 'Call again'), findsOneWidget);
    });

    testWidgets('the remark is required on a connected result', (tester) async {
      final f = _followup('e1', 'Kaveriya Precision Tools', due: '2026-11-20');
      await pump(
          tester,
          PlacementResultScreen(
              id: 'e1', args: PlacementCallArgs(followup: f)));
      await tester
          .tap(find.widgetWithText(TeamFadeButton, 'Save and next company'));
      await tester.pumpAndSettle();
      expect(find.text('Write a remark before saving.'), findsOneWidget);
      verifyNever(() => repo.recordCompanyCall(any(),
          outcome: any(named: 'outcome'),
          status: any(named: 'status'),
          inProgressState: any(named: 'inProgressState'),
          nextFollowUpOn: any(named: 'nextFollowUpOn'),
          remark: any(named: 'remark'),
          key: any(named: 'key')));
    });

    testWidgets('save writes the Campus call outcome and remark',
        (tester) async {
      final f = _followup('e1', 'Kaveriya Precision Tools', due: '2026-11-20');
      await pumpAt(tester, '/placement/result/e1', [
        GoRoute(
            path: '/placement/result/:id',
            builder: (_, __) => PlacementResultScreen(
                id: 'e1', args: PlacementCallArgs(followup: f))),
        GoRoute(path: '/placement', builder: (_, __) => const Text('home')),
      ]);
      await tester.enterText(find.byType(TextField), 'Three VMC openings.');
      await tester.scrollUntilVisible(
          find.widgetWithText(TeamFadeButton, 'Save and next company'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester
          .tap(find.widgetWithText(TeamFadeButton, 'Save and next company'));
      await tester.pumpAndSettle();
      verify(() => repo.recordCompanyCall('e1',
          outcome: 'connected',
          status: 'in_progress',
          inProgressState: 'vacancy available',
          nextFollowUpOn: any(named: 'nextFollowUpOn'),
          remark: 'Three VMC openings.',
          key: any(named: 'key'))).called(1);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('the student verification form saves joined and testimonial',
        (tester) async {
      final proof =
          _proof('v1', 'Amit Verma', studentCall: true, companyCall: true);
      await pump(
          tester,
          PlacementVerifyCallScreen(
              id: 'v1',
              kind: 'student',
              args: PlacementVerifyCallArgs(proof: proof, kind: 'student')));
      expect(find.textContaining('Student call.'), findsOneWidget);
      expect(find.text('Did he join?'), findsOneWidget);
      await tester.enterText(
          find.byType(TextField).last, 'Shift B, Fanuc control.');
      await tester.scrollUntilVisible(
          find.widgetWithText(TeamFadeButton, 'Save the student call'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester
          .tap(find.widgetWithText(TeamFadeButton, 'Save the student call'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final captured = verify(() => repo.placementCall('v1',
          kind: 'student',
          outcome: 'confirmed',
          note: captureAny(named: 'note'),
          key: any(named: 'key'))).captured.single as String;
      expect(captured, contains('Joined: Yes, still working'));
      expect(captured, contains('Testimonial: Will send'));
      expect(captured, contains('Shift B, Fanuc control.'));
    });

    testWidgets('the company verification form saves a no with its reason',
        (tester) async {
      final proof = _proof('v4', 'Mohit Bhati',
          source: 'company', studentCall: true, age: 16, flagged: true);
      await pump(
          tester,
          PlacementVerifyCallScreen(
              id: 'v4',
              kind: 'company',
              args: PlacementVerifyCallArgs(proof: proof, kind: 'company')));
      await tester.tap(find.widgetWithText(ChoiceChip, 'No'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextField).first, 'Mrs. K. Malhotra · HR');
      await tester.enterText(find.byType(TextField).last, 'He never joined.');
      await tester.scrollUntilVisible(
          find.widgetWithText(TeamFadeButton, 'Save the company call'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester
          .tap(find.widgetWithText(TeamFadeButton, 'Save the company call'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final captured = verify(() => repo.placementCall('v4',
          kind: 'company',
          outcome: 'not_connected',
          note: captureAny(named: 'note'),
          key: any(named: 'key'))).captured.single as String;
      expect(captured, contains('Company confirms: No'));
      expect(captured, contains('He never joined.'));
    });
  });

  group('Proof checks', () {
    testWidgets('the four lists and the 14-day cards', (tester) async {
      await pump(tester, const PlacementProofsScreen());
      for (final label in [
        'Due 2',
        'Past 14 days 1',
        'Waiting for student 1',
        'Done',
      ]) {
        expect(find.widgetWithText(ChoiceChip, label), findsOneWidget,
            reason: label);
      }
      expect(find.text('Amit Verma'), findsOneWidget);
      expect(find.text('Day 4 of 14'), findsWidgets);
      expect(find.text('Company not called'), findsWidgets);
    });

    testWidgets('Done shows paid and rejected rows', (tester) async {
      await pump(tester, const PlacementProofsScreen(initialBucket: 'done'));
      expect(find.text('Paid'), findsWidgets);
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.textContaining('Ravi Shankar'), findsOneWidget);
    });

    testWidgets('an empty list says so', (tester) async {
      byStatus['pending'] = const [];
      byStatus['flagged'] = const [];
      await pump(tester, const PlacementProofsScreen());
      expect(find.text('No proof to check'), findsOneWidget);
    });
  });

  group('Proof check', () {
    testWidgets('ready to approve: two calls, letter, reward and actions',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      expect(find.text('Proof check'), findsOneWidget);
      expect(find.text('Two calls', skipOffstage: false), findsOneWidget);
      expect(find.text('What he sent'), findsOneWidget);
      expect(find.text('₹1,000 cash back'), findsOneWidget);
      expect(find.text('Open the letter'), findsOneWidget);
      final approve = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Approve'));
      expect(approve.onPressed, isNotNull);
      expect(find.widgetWithText(TeamDangerOutlineButton, 'Reject'),
          findsOneWidget);
    });

    testWidgets('Approve sends the real decision', (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Approve'));
      await tester.pumpAndSettle();
      verify(() => repo.decidePlacement('v1',
          approve: true,
          note: any(named: 'note'),
          key: any(named: 'key'))).called(1);
      expect(find.textContaining('Approved. ₹1,000'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Next proof check'),
          findsOneWidget);
    });

    testWidgets('Approve is locked until both calls and the letter are in',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v2'));
      final approve = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Approve'));
      expect(approve.onPressed, isNull);
      expect(find.textContaining('Approve opens when'), findsOneWidget);
    });

    testWidgets('waiting for the letter and already rewarded are drawn',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v3'));
      expect(find.text('Waiting for his letter'), findsOneWidget);
      expect(find.textContaining('marked him hired'), findsOneWidget);

      byStatus['pending'] = [
        _proof('v7', 'Ajay Gupta', alreadyRewarded: true, companyCall: true),
      ];
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(
          tester, const PlacementVerifyScreen(key: ValueKey('v7'), id: 'v7'));
      expect(find.text('Already rewarded for this company'), findsOneWidget);
      final approve = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Approve'));
      expect(approve.onPressed, isNull);
    });

    testWidgets('Reject needs a reason and a note, then sends both',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v2'));
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Reject this proof?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamDangerButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Write a note for the student.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Never joined.');
      await tester.tap(find.widgetWithText(TeamDangerButton, 'Reject'));
      await tester.pumpAndSettle();
      final note = verify(() => repo.decidePlacement('v2',
          approve: false,
          note: captureAny(named: 'note'),
          key: any(named: 'key'))).captured.single as String;
      expect(note, contains('Company says not joined'));
      expect(note, contains('Never joined.'));
    });

    testWidgets('Call the student reveals, dials and opens the call form',
        (tester) async {
      await pumpAt(tester, '/placement/verify/v2', [
        GoRoute(
            path: '/placement/verify/:id',
            builder: (_, s) =>
                PlacementVerifyScreen(id: s.pathParameters['id'] ?? '')),
        GoRoute(
            path: '/placement/verify/:id/call/:kind',
            builder: (_, s) => Text('verify call ${s.pathParameters['kind']}')),
      ]);
      await tester.ensureVisible(
          find.widgetWithText(TeamDarkButton, 'Call the company'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Call the company'),
          warnIfMissed: false);
      await tester.pumpAndSettle();
      verify(() => repo.revealPlacement('v2',
          kind: 'company', key: any(named: 'key'))).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '9000000002')]);
      expect(find.text('verify call company'), findsOneWidget);
    });
  });

  group('Head of Placement', () {
    testWidgets('the real overdue and late totals; no invented caller rows',
        (tester) async {
      await pump(tester, const PlacementHopHomeScreen());
      expect(find.text('Placement team'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Late'), findsOneWidget);
      expect(find.text('Callers today'), findsOneWidget);
      expect(find.textContaining('not available right now'), findsOneWidget);
      expect(find.text('Start my calling'), findsOneWidget);
    });
  });

  group('small phones, large text, dark', () {
    final screens = <String, Widget>{
      'home': const PlacementHomeScreen(),
      'followups': const PlacementFollowupsScreen(),
      'proofs': const PlacementProofsScreen(),
      'verify': const PlacementVerifyScreen(id: 'v1'),
      'hop': const PlacementHopHomeScreen(),
    };
    for (final entry in screens.entries) {
      testWidgets('${entry.key}: 320 x 568 at text x3, dark: no overflow',
          (tester) async {
        await pump(tester, entry.value,
            size: const Size(320, 568), text: 3, dark: true);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester);
      });
    }

    testWidgets('company, calling and result: no overflow', (tester) async {
      final f = _followup('e1', 'Kaveriya Precision Tools', due: '2026-11-20');
      await pump(tester, PlacementCompanyScreen(id: 'e1', initial: f),
          size: const Size(320, 568), text: 3, dark: true);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);

      await pump(
          tester,
          PlacementCallScreen(
              id: 'e1',
              args: PlacementCallArgs(followup: f, phone: '9811023231')),
          size: const Size(320, 568),
          text: 3,
          dark: true);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);

      await pump(tester,
          PlacementResultScreen(id: 'e1', args: PlacementCallArgs(followup: f)),
          size: const Size(320, 568), text: 3, dark: true);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  });
}
