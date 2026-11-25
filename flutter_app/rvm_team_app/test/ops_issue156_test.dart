// team_app #156, build plan step 28 (second group): operations as template
// passes (kits team.ops_home, team.absent_streaks, team.fees_list,
// team.fee_detail), the fee detail's outcome sheet, and the #108 outcome
// sheet (no kit drawing for either sheet: "needs design").
//
// What these pin, with the real strings and handlers:
// - Operations: "Pending" with the counts as rows in one card (the count at
//   the end, "Not available yet" not opening), "Branch health" with each
//   branch's figures as label and value rows, the money card only for a
//   role that may see fee figures (the Admin Manager is never asked for
//   it), "Refresh" after them (it was an app-bar icon), no fade; a count
//   opens its list.
// - Absent three in a row: the students as rows in one card.
// - Fees follow-ups: Today / Overdue / Upcoming as the sliding segmented
//   tabs (a tab asks for its list), the students as rows (crimson days
//   overdue), "Give a colleague access" and "Refresh" after them; the share
//   dialog (ops_screens.dart:404's #6dfeda0 pattern) keeps its field
//   through its closing fade, gives access, Stop removes a share, Close
//   sends nothing.
// - Student follow-up: "Call the student" as the one fade and "Save an
//   outcome" as the outline pill side by side; the history as rows; the
//   outcome sheet (the segmented choice, the remark under its label, the
//   date pill, the check's message, Save) sends the outcome.
// - The #108 sheet: the kit's tonal 48 px close and "Clear date", the
//   labels in the kit's field label (the upper-case words kept), Save as
//   the dark pill.
// - Every screen at 320 x 568 at text x3, keyboard up and down, light and
//   dark: nothing overflows while scrolled through.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/fees/outcome/followup_outcome.dart';
import 'package:rvm_team_app/features/fees/outcome/outcome_sheet.dart';
import 'package:rvm_team_app/features/ops/ops_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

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
  PendingCount(key: 'placement_flagged', count: 5, available: false, list: 'x'),
];

final _health = BranchHealth.fromJson({
  'from': '2026-11-01',
  'to': '2026-11-25',
  'branches': [
    {
      'location_id': 1,
      'name': 'Branch One',
      'admissions': 12,
      'joining': {'allotted': 8, 'joined': 6},
      'attendance': {'pct': 91.25},
      'dropouts': {'count': 1},
      'overdue_students': {'1_30': 3, '31_60': 1, 'over_60': 0, 'total': 4},
    },
  ],
});

final _money = BranchHealthMoney.fromJson({
  'from': '2026-11-01',
  'to': '2026-11-25',
  'branches': [
    {
      'location_id': 1,
      'name': 'Branch One',
      'billed_paise': 100000,
      'collected_paise': 60000,
      'outstanding_paise': 40000,
    },
  ],
  'total': {'billed_paise': 100000, 'collected_paise': 60000},
});

FeeList _fees(String tab) => FeeList.fromJson({
      'tab': tab,
      'rows': [
        {
          'admission_id': 'a1',
          'student_name': 'Student Late',
          'admission_number': 'ADM-1',
          'courses': 'Course',
          'phone_masked': '98XXXXXX01',
          'days_overdue': 4,
          'last_remark': 'Will pay Friday',
        },
        {
          'admission_id': 'a2',
          'student_name': 'Student Due',
          'admission_number': 'ADM-2',
          'days_overdue': 0,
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
      identity: StaffIdentity(userId: 'u1', role: AppRole.hoo),
    ));
    when(() => repo.pendingCounts()).thenAnswer((_) async => _counts);
    when(() => repo.branchHealth()).thenAnswer((_) async => _health);
    when(() => repo.branchHealthMoney()).thenAnswer((_) async => _money);
    when(() => repo.absentStreaks()).thenAnswer((_) async => [
          AbsentStreak.tryParse({
            'student_id': 's1',
            'student_name': 'Student Absent',
            'admission_number': 'ADM-5',
            'batch_name': 'Batch',
            'last_absent': '2026-11-24',
          })!,
        ]);
    when(() => repo.fees(tab: any(named: 'tab')))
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

  void expectBareAppBar() => expect(
      find.descendant(
          of: find.byType(AppBar), matching: find.byType(IconButton)),
      findsNothing);

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  /// Pumps frames through a dialog's 200 ms closing fade, checking that
  /// nothing it still draws has been disposed.
  Future<void> throughTheFade(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
  }

  group('Operations', () {
    testWidgets('the kit order; Refresh left the app bar; no fade',
        (tester) async {
      await pump(tester, const OpsHomeScreen());
      expect(tester.takeException(), isNull);
      expectBareAppBar();
      expect(find.byType(TeamFadeButton), findsNothing);
      final pending = find.text('Pending');
      final health = find.text('Branch health');
      final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
      expect(top(tester, pending),
          lessThan(top(tester, find.text('Fee follow-ups due'))));
      expect(top(tester, find.text('Placement proofs flagged')),
          lessThan(top(tester, health)));
      expect(top(tester, find.text('Money (Head of Operations)')),
          lessThan(top(tester, refresh)));
      expect(find.text('7'), findsOneWidget);
      expect(find.text('Not available yet'), findsOneWidget);
      // The branch's figures as label and value rows.
      final attendance = tester.widget<TeamInfoRow>(find.ancestor(
          of: find.text('Attendance'), matching: find.byType(TeamInfoRow)));
      expect(attendance.value, '91.3%');
      expect(attendance.mono, isTrue);
      final dropouts = tester.widget<TeamInfoRow>(find.ancestor(
          of: find.text('Dropouts'), matching: find.byType(TeamInfoRow)));
      expect(dropouts.value, '1');
      expect(find.textContaining('Total collected'), findsOneWidget);
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      verify(() => repo.pendingCounts()).called(2);
    });

    testWidgets('an Admin Manager is never asked for money', (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(userId: 'u1', role: AppRole.adminManager),
      ));
      await pump(tester, const OpsHomeScreen());
      expect(find.text('Money (Head of Operations)'), findsNothing);
      verifyNever(() => repo.branchHealthMoney());
    });

    testWidgets('a count opens its list; one not available does not',
        (tester) async {
      final router = GoRouter(initialLocation: '/ops', routes: [
        GoRoute(path: '/ops', builder: (_, __) => const OpsHomeScreen()),
        GoRoute(path: '/fees', builder: (_, s) => Text('at ${s.uri}')),
        GoRoute(path: '/ops/absent', builder: (_, s) => Text('at ${s.uri}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(withAuth(
          MaterialApp.router(theme: RvmTheme.light(), routerConfig: router)));
      await tester.pumpAndSettle();
      final closed = tester.widget<TeamListRow>(find.ancestor(
          of: find.text('Placement proofs flagged'),
          matching: find.byType(TeamListRow)));
      expect(closed.onTap, isNull);
      await tester.tap(find.text('Absent three classes in a row'));
      await tester.pumpAndSettle();
      expect(find.text('at /ops/absent'), findsOneWidget);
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
      expect(find.text('Fee follow-ups due'), findsOneWidget);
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

  group('Fees follow-ups', () {
    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: the kit order, both actions out of '
          'the app bar, crimson days overdue', (tester) async {
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        await pump(tester, const FeesListScreen(), dark: dark);
        expect(tester.takeException(), isNull);
        expectBareAppBar();
        expect(find.byType(TeamFadeButton), findsNothing);
        final tabs = find.byType(TeamSegmentedTabs);
        final share =
            find.widgetWithText(TeamOutlineButton, 'Give a colleague access');
        final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
        expect(top(tester, tabs),
            lessThan(top(tester, find.text('Student Late'))));
        expect(top(tester, find.text('Student Due')),
            lessThan(top(tester, share)));
        expect(top(tester, share), lessThan(top(tester, refresh)));
        expectReads(tester, find.text('4 days overdue · 98XXXXXX01'),
            roles: [p.danger], background: p.surface, min: 4.5);
        expect(drawnColor(tester, find.text('0 days overdue · number masked')),
            p.textMuted);
        expect(find.text('“Will pay Friday”'), findsOneWidget);
      });
    }

    testWidgets('a tab asks for its list; Refresh reloads', (tester) async {
      await pump(tester, const FeesListScreen());
      verify(() => repo.fees(tab: 'today')).called(1);
      await tester.tap(find.text('Overdue'));
      await tester.pumpAndSettle();
      verify(() => repo.fees(tab: 'overdue')).called(1);
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.fees(tab: 'overdue')).called(1);
    });

    testWidgets(
        'the share dialog lives through its closing fade and gives access',
        (tester) async {
      await pump(tester, const FeesListScreen());
      await tester.tap(
          find.widgetWithText(TeamOutlineButton, 'Give a colleague access'));
      await tester.pumpAndSettle();
      expect(find.text('Colleague Seven'), findsOneWidget);
      expect(find.text('Staff user id'), findsOneWidget);
      expect(find.text('A portal login of this branch'), findsOneWidget);
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          '  u9  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Give access'));
      await throughTheFade(tester);
      verify(() => repo.addFeeShare('u9', key: any(named: 'key'))).called(1);
      expect(find.text('List shared.'), findsOneWidget);
    });

    testWidgets('Stop removes a share; Close sends nothing', (tester) async {
      await pump(tester, const FeesListScreen());
      await tester.tap(
          find.widgetWithText(TeamOutlineButton, 'Give a colleague access'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamTextButton, 'Stop'));
      await throughTheFade(tester);
      verify(() => repo.removeFeeShare('u7', key: any(named: 'key'))).called(1);
      verifyNever(() => repo.addFeeShare(any(), key: any(named: 'key')));

      await tester.tap(
          find.widgetWithText(TeamOutlineButton, 'Give a colleague access'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'u9');
      await tester.tap(find.widgetWithText(TeamTextButton, 'Close'));
      await throughTheFade(tester);
      verifyNever(() => repo.addFeeShare(any(), key: any(named: 'key')));
    });

    testWidgets('a Stop that fails says why in the dialog', (tester) async {
      when(() => repo.removeFeeShare(any(), key: any(named: 'key')))
          .thenThrow(const ServerFailure('Could not stop sharing.'));
      await pump(tester, const FeesListScreen());
      await tester.tap(
          find.widgetWithText(TeamOutlineButton, 'Give a colleague access'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamTextButton, 'Stop'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Could not stop sharing.'), findsOneWidget);
    });
  });

  group('Student follow-up', () {
    testWidgets('one fade, the outline pill beside it, the history as rows',
        (tester) async {
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      expect(tester.takeException(), isNull);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      final call = find.widgetWithText(TeamFadeButton, 'Call the student');
      final save = find.widgetWithText(TeamOutlineButton, 'Save an outcome');
      // Side by side or stacked, the fade first (the test font is too wide
      // for the pair at 390; the golden shows it side by side in the real
      // fonts).
      expect(top(tester, call), lessThanOrEqualTo(top(tester, save)));
      expect(tester.getSize(call).height, greaterThanOrEqualTo(48));
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Call · Answered'), findsOneWidget);
      expect(find.text('Promised to pay'), findsOneWidget);
      expect(find.textContaining('next 2026-11-30'), findsOneWidget);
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
    });

    testWidgets('the outcome sheet: its parts, the check, the outcome sent',
        (tester) async {
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      await tester.tap(find.text('Save an outcome'));
      await tester.pumpAndSettle();
      expect(find.text('Outcome'), findsOneWidget);
      expect(find.byType(TeamSegmentedTabs), findsOneWidget);
      expect(find.text('Remark'), findsOneWidget);
      expect(find.text('Next follow-up (tomorrow or later)'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Save'), findsOneWidget);
      await tester.tap(find.text('No Answer'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.byType(TextField)),
          'Busy');
      // The date picker opens on tomorrow, the first day it allows.
      await tester.tap(find.text('Next follow-up (tomorrow or later)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Next follow-up: '), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Save'));
      await tester.pumpAndSettle();
      final draft = verify(() =>
              repo.saveFeeOutcome('a1', captureAny(), key: any(named: 'key')))
          .captured
          .single as FeeOutcomeDraft;
      expect(draft.status, 'No Answer');
      expect(draft.remark, 'Busy');
      expect(find.text('Outcome saved.'), findsOneWidget);
    });

    testWidgets('the outcome sheet stops a missing date with its message',
        (tester) async {
      await pump(tester, const FeeDetailScreen(admissionId: 'a1'));
      await tester.tap(find.text('Save an outcome'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Save'));
      await tester.pumpAndSettle();
      const problem = 'Pick the next follow-up date.';
      expect(find.byType(BottomSheet), findsOneWidget);
      expectReads(tester, find.text(problem),
          roles: [RvmPalette.light.danger],
          background: RvmPalette.light.bg,
          min: 4.5);
      verifyNever(
          () => repo.saveFeeOutcome(any(), any(), key: any(named: 'key')));
    });
  });

  group('the #108 outcome sheet', () {
    testWidgets('the kit parts: tonal close, labels, the dark Save',
        (tester) async {
      final results = <FollowupOutcomeDraft?>[];
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async => results.add(
                    await showFollowupOutcomeSheet(context,
                        clock: () => DateTime.utc(2026, 11, 16, 6))),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final close = find.byTooltip('Close');
      expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
      for (final label in ['OUTCOME', 'REMARK (OPTIONAL)']) {
        final text =
            tester.widget<TeamFitText>(find.widgetWithText(TeamFitText, label));
        expect(text.style?.fontWeight, FontWeight.w700, reason: label);
        expect(text.style?.fontSize, RvmType.label.fontSize, reason: label);
      }
      expect(find.widgetWithText(TeamDarkButton, 'Save'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.widgetWithText(TeamOutlineButton, 'Pick a date'),
          findsOneWidget);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(results, [null]);
    });
  });

  group('320 x 568 at text x3', () {
    final screens = <String, Widget Function()>{
      'ops': () => const OpsHomeScreen(),
      'absent': () => const AbsentStreaksScreen(),
      'fees': () => const FeesListScreen(),
      'fee detail': () => const FeeDetailScreen(admissionId: 'a1'),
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

    for (final dark in [false, true]) {
      testWidgets('the outcome sheet, ${dark ? 'dark' : 'light'}, keyboard up',
          (tester) async {
        await pump(tester, const FeeDetailScreen(admissionId: 'a1'),
            dark: dark, size: const Size(320, 568), text: 3);
        await tester.scrollUntilVisible(find.text('Save an outcome'), 100,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save an outcome'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final save = find.widgetWithText(TeamDarkButton, 'Save');
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        expect(tester.getRect(save).bottom, lessThanOrEqualTo(568 - 300));
      });

      testWidgets('the share dialog, ${dark ? 'dark' : 'light'}, keyboard up',
          (tester) async {
        await pump(tester, const FeesListScreen(),
            dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
        final share =
            find.widgetWithText(TeamOutlineButton, 'Give a colleague access');
        await tester.scrollUntilVisible(share, 100,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        await tester.tap(share);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsOneWidget);
      });
    }
  });
}
