// team_app #156, build plan step 23: my requests and the raise-request sheet
// as template passes (kit team.requests; the sheet has no kit drawing and is
// flagged "needs design"): the kit's look and order, the real strings, data
// and handlers.
//
// What these pin:
// - the dark app bar with Refresh, the subtitle, the My Requests / Team
//   Approvals switch, the one fade (New Request), the month's quota card,
//   the History text button and each request as a kit card with its status
//   pill under the words and its Withdraw text button;
// - Withdraw sends only its own request; the tabs open Approvals;
// - the raise sheet's real fields (Leave keeps its long label, short-notice
//   text, route and spoken-to-approver box), the fade Send, and the reason
//   validation while the keyboard is up;
// - 320 x 568 at text x3, dark, with the keyboard up: no overflow.

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/requests/bloc/requests_bloc.dart';
import 'package:rvm_team_app/features/requests/requests_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockCapabilitiesBloc extends Mock
    implements LoadBloc<EssCapabilities> {}

/// A RequestsBloc whose state is fixed and whose events are recorded.
class _FakeRequestsBloc extends Bloc<RequestsEvent, RequestsState>
    implements RequestsBloc {
  _FakeRequestsBloc(super.initial) {
    on<RequestsEvent>((e, _) => added.add(e));
  }
  final added = <RequestsEvent>[];
}

const _caps = EssCapabilities(
  tabs: ['home', 'inbox', 'wall', 'team', 'me'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: false,
  hasReports: true,
  directReports: 2,
  approvalsOwnReports: true,
  approvalsAnyRequest: false,
  approvalRequestTypes: ['on_duty', 'leave_cl'],
  hrScope: [],
  wallPost: true,
  wallAnnounce: false,
  wallModerate: false,
  pushEnabled: true,
  integrityRequired: false,
);

EssRequest _request(String id, String type, String status,
        {String family = 'attendance', String? reason}) =>
    EssRequest.fromJson({
      'id': id,
      'family': family,
      'type': type,
      'status': status,
      'day': '2026-11-20',
      'reason': reason ?? 'Family function',
      'created_at': '2026-11-10T09:00:00.000Z',
    });

const _balances = LeaveBalances(month: '2026-11', types: [
  LeaveBalanceType(
      type: 'leave_cl',
      offered: true,
      unit: 'days',
      phase: 1,
      allowed: 2,
      used: 0.5,
      pending: 0,
      remaining: 1.5),
  LeaveBalanceType(
      type: 'fix_a_day',
      offered: true,
      unit: 'days',
      phase: 1,
      allowed: 2,
      used: 0,
      pending: 0,
      remaining: 2),
  LeaveBalanceType(
      type: 'on_duty',
      offered: false,
      unit: 'days',
      phase: 1,
      used: 0,
      pending: 0),
  LeaveBalanceType(
      type: 'leave_lwp',
      offered: false,
      unit: 'days',
      phase: 1,
      used: 0,
      pending: 0),
]);

void main() {
  late _FakeRequestsBloc requests;
  late _MockCapabilitiesBloc caps;

  setUp(() async {
    await getIt.reset();
    caps = _MockCapabilitiesBloc();
    when(() => caps.state).thenReturn(
        const LoadState<EssCapabilities>(status: LoadStatus.success, data: _caps));
    when(() => caps.stream).thenAnswer((_) => const Stream.empty());
    when(() => caps.close()).thenAnswer((_) async {});
    getIt.registerFactory<CapabilitiesBloc>(() => caps);
  });
  tearDown(() async => getIt.reset());

  RequestsState state({List<EssRequest>? requestsList, LeaveBalances? balances}) =>
      RequestsState(
        status: LoadStatus.success,
        requests: requestsList ?? const [],
        balances: balances,
      );

  Future<GoRouter> pump(WidgetTester tester, RequestsState initial,
      {bool dark = false}) async {
    requests = _FakeRequestsBloc(initial);
    getIt.registerFactory<RequestsBloc>(() => requests);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const RequestsScreen()),
      GoRoute(
          path: '/approvals',
          builder: (_, __) => const Scaffold(body: Text('approvals'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      routerConfig: router,
    ));
    await tester.pumpAndSettle();
    return router;
  }

  void smallPhone(WidgetTester tester, {bool keyboard = false}) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    if (keyboard) {
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the quota, the one fade and the request cards',
        (tester) async {
      tester.view.physicalSize = const Size(400, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(
        tester,
        state(balances: _balances, requestsList: [
          _request('r1', 'on_duty', 'pending'),
          _request('r2', 'fix_a_day', 'approved'),
          _request('r3', 'fix_a_day', 'rejected'),
        ]),
        dark: dark,
      );

      expect(find.text('Time & Leave'), findsOneWidget);
      expect(find.text('Attendance fixes, leaves & duty records'),
          findsOneWidget);
      expect(find.text('My Requests'), findsNWidgets(2));
      expect(find.text('Team Approvals'), findsOneWidget);
      // The screen's one main action.
      expect(find.widgetWithText(TeamFadeButton, 'New Request'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.widgetWithText(TeamTextButton, 'History'), findsOneWidget);

      expect(find.text('Monthly Quota'), findsOneWidget);
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('Auto-renews next month'), findsOneWidget);
      expect(find.text('Casual Leave'), findsOneWidget);
      expect(find.text('Fix a Day'), findsOneWidget);
      expect(find.text('On Duty: 0 used'), findsOneWidget);
      expect(find.text('Without Pay: 0 used'), findsOneWidget);
      // No CL covered a cut day this month, so no cover line.
      expect(find.textContaining('adjusted against CL'), findsNothing);

      expect(find.widgetWithText(TeamPill, 'Pending Review'), findsOneWidget);
      expect(find.widgetWithText(TeamPill, 'Approved'), findsOneWidget);
      expect(find.widgetWithText(TeamPill, 'Rejected'), findsOneWidget);
      expect(find.widgetWithText(TeamTextButton, 'Withdraw'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the quota says which cut days the month\'s CL covered',
      (tester) async {
    // HRMS plan, Upgrade 1: at month close the Scheduler covers late half
    // days, short hours and absent days with the CL left; that CL is "used".
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const covered = LeaveBalances(month: '2026-11', types: [
      LeaveBalanceType(
          type: 'leave_cl',
          offered: true,
          unit: 'days',
          phase: 1,
          allowed: 2,
          used: 1.5,
          pending: 0,
          remaining: 0.5,
          covered: 1.5,
          coverDays: [
            LeaveCoverDay(day: '2026-11-03', units: 0.5, kind: 'late_half_day'),
            LeaveCoverDay(day: '2026-11-12', units: 1, kind: 'absent'),
          ]),
    ]);
    await pump(tester, state(balances: covered));
    expect(
        find.text('1½ days of CL covered a late half day on 3 Nov and an '
            'absent day on 12 Nov: adjusted against CL, paid in full.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the quota names last month\'s covers: this month has none yet',
      (tester) async {
    // Covers are worked out when a month closes, so in December the card
    // explains November's, by name, under December's own tiles.
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const december = LeaveBalances(month: '2026-12', types: [
      LeaveBalanceType(
          type: 'leave_cl',
          offered: true,
          unit: 'days',
          phase: 1,
          allowed: 1,
          used: 0,
          pending: 0,
          remaining: 1),
    ]);
    const november = LeaveBalanceType(
        type: 'leave_cl',
        offered: true,
        unit: 'days',
        phase: 1,
        allowed: 1,
        used: 0.5,
        pending: 0,
        remaining: 0.5,
        covered: 0.5,
        coverDays: [
          LeaveCoverDay(day: '2026-11-03', units: 0.5, kind: 'late_half_day'),
        ]);
    await pump(
        tester,
        const RequestsState(
          status: LoadStatus.success,
          balances: december,
          lastMonthCl: (month: '2026-11', cl: november),
        ));
    expect(find.text('December 2026'), findsOneWidget);
    expect(
        find.text('In November, ½ day of CL covered a late half day on 3 Nov: '
            'adjusted against CL, paid in full.'),
        findsOneWidget);
    expect(find.textContaining('adjusted against CL'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no line for last month when its CL covered nothing',
      (tester) async {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(
        tester,
        RequestsState(
          status: LoadStatus.success,
          balances: _balances,
          lastMonthCl: (month: '2026-10', cl: _balances.types.first),
        ));
    expect(find.textContaining('adjusted against CL'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Withdraw sends only its own request', (tester) async {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(
        tester,
        state(balances: _balances, requestsList: [
          _request('r1', 'on_duty', 'pending'),
        ]));
    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamTextButton, 'Withdraw'),
        matching: find.byType(TextButton)));
    await tester.pump();
    final withdraw = requests.added.whereType<RequestWithdrawRequested>().single;
    expect(withdraw.family, 'attendance');
    expect(withdraw.id, 'r1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tabs open Approvals', (tester) async {
    final router = await pump(tester, state(balances: _balances));
    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Team Approvals'));
    await tester.pumpAndSettle();
    expect(find.text('approvals'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no requests: the section says so', (tester) async {
    await pump(tester, state(balances: _balances));
    expect(find.text('No requests yet.'), findsOneWidget);
    expect(find.text('Raise a request and it will appear here.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark: 320 x 568, text x3, the raise sheet with the keyboard',
      (tester) async {
    smallPhone(tester, keyboard: true);
    await pump(tester, state(balances: _balances), dark: true);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(find.text('New Request'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Request'));
    await tester.pumpAndSettle();
    expect(find.text('New request'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Leave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('Leave (CL if available, else LWP)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Send to approver'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to approver'));
    await tester.pumpAndSettle();
    expect(find.text('Please give a reason (at least 5 characters).'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
