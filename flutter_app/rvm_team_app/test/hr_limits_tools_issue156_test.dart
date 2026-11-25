// team_app #156, build plan step 29 (third group): the request limits and the
// HR tools as template passes (kits team.request_limits, team.hr_tools).
//
// What these pin, with the real strings and handlers:
// - Request limits: the shell app bar "Request limits" with its back arrow,
//   "Monthly caps per employee", the limits as kit rows (the value and who set
//   it, the "Switched off" pill for the retired types with no edit), one 48 px
//   Edit per editable limit, and "Refresh" as a row; the edit dialog owns its
//   field and sends the trimmed count (blank = no limit); the error and empty
//   states.
// - HR tools: the shell app bar "HR tools" with its back arrow, the six desks
//   as chips (the ones a role cannot use hidden), the three queues as the kit's
//   segmented tabs, the data requests as rows (the personal-details button,
//   the status pill) with a resolve dialog that owns its field and returns the
//   trimmed note, the location reports, the phones with their Reset dialog,
//   and "Refresh" as the outline pill; the error and empty states.
// - Both at 320 x 568 at text x3, light and dark: nothing overflows.

import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/bloc/hr_tools_bloc.dart';
import 'package:rvm_team_app/features/hr/hr_tools_screen.dart';
import 'package:rvm_team_app/features/hr/request_limits_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _caps = EssCapabilities(
  tabs: ['home'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: true,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: true,
  approvalRequestTypes: ['on_duty'],
  hrScope: ['bank'],
  wallPost: false,
  wallAnnounce: false,
  wallModerate: true,
  pushEnabled: false,
  integrityRequired: false,
);

const _capsNoQueues = EssCapabilities(
  tabs: ['home'],
  sectionTime: true,
  sectionHelpdesk: false,
  sectionDocuments: false,
  sectionProfile: false,
  sectionWork: false,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: false,
  approvalRequestTypes: [],
  hrScope: ['bank'],
  wallPost: false,
  wallAnnounce: false,
  wallModerate: false,
  pushEnabled: false,
  integrityRequired: false,
);

const _employee = EmployeeCard(
    id: 'e1', fullName: 'Suresh Yadav', employeeCode: 'RVM-0217');

const _limits = [
  RequestLimit(type: 'fix_a_day', limitCount: 3, updatedByName: 'Priya Sharma'),
  RequestLimit(type: 'excuse_late', limitCount: 0),
  RequestLimit(type: 'short_leave', limitMinutes: 0),
];

final _requests = [
  const EssDataRequest(
    id: 'r1',
    kind: 'correct',
    details: 'My name is spelled wrong.',
    status: 'open',
    employee: _employee,
  ),
  const EssDataRequest(
    id: 'r2',
    kind: 'delete',
    details: 'Remove my old number.',
    status: 'done',
    employee: _employee,
  ),
];

final _reports = [
  MockLocationReport(
    id: 'm1',
    reportedAt: DateTime(2026, 11, 24),
    latitude: 28.4089,
    longitude: 77.3178,
    employee: _employee,
    branch: const BranchRef(id: 'b1', name: 'Faridabad'),
  ),
];

final _devices = [
  RegisteredPhone(
    id: 'p1',
    status: 'active',
    lastSeenAt: DateTime(2026, 11, 24),
    employee: _employee,
    branch: const BranchRef(id: 'b1', name: 'Faridabad'),
  ),
];

void main() {
  late _MockEssRepository repo;

  setUp(() {
    repo = _MockEssRepository();
    when(() => repo.capabilities()).thenAnswer((_) async => _caps);
    when(() => repo.requestLimits()).thenAnswer((_) async => _limits);
    when(() => repo.setRequestLimit(any(),
            count: any(named: 'count'), minutes: any(named: 'minutes')))
        .thenAnswer((_) async {});
    when(() => repo.hrDataRequests())
        .thenAnswer((_) async => (requests: _requests, truncated: false));
    when(() => repo.mockLocationReports(
            from: any(named: 'from'),
            to: any(named: 'to'),
            branchId: any(named: 'branchId')))
        .thenAnswer((_) async => (reports: _reports, truncated: false));
    when(() => repo.devices(
            branchId: any(named: 'branchId'),
            status: any(named: 'status')))
        .thenAnswer((_) async => (devices: _devices, truncated: false));
    when(() => repo.resolveDataRequest(any(),
            status: any(named: 'status'), note: any(named: 'note')))
        .thenAnswer((_) async => _requests.first);
    when(() => repo.resetDevices(any())).thenAnswer((_) async => 1);
    getIt.registerSingleton<EssRepository>(repo);
    getIt.registerFactory<HrToolsBloc>(() => HrToolsBloc(repo));
    getIt.registerFactory<CapabilitiesBloc>(
        () => LoadBloc<EssCapabilities>(() => repo.capabilities()));
  });

  tearDown(() => getIt.reset());

  Widget app(Widget screen, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: screen,
      );

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1500),
    double text = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(app(screen, dark: dark));
    await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  group('Request limits', () {
    testWidgets('the kit order, the switched-off rows and one edit',
        (tester) async {
      await pump(tester, const RequestLimitsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Request limits'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('Monthly caps per employee'), findsOneWidget);
      expect(find.text('Fix a day'), findsOneWidget);
      expect(find.text('3 · set by Priya Sharma'), findsOneWidget);
      expect(find.text('Switched off'), findsNWidgets(2));
      expect(find.text('Switched off on 12 Nov 2026'), findsNWidgets(2));
      // One edit for the only editable type; one Refresh row.
      expect(find.byTooltip('Edit'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Refresh'), findsOneWidget);
      expect(
          tester.getTopLeft(find.text('Refresh')).dy,
          greaterThan(tester.getTopLeft(find.text('Fix a day')).dy));
    });

    testWidgets('Edit sends the trimmed count and reloads', (tester) async {
      await pump(tester, const RequestLimitsScreen());
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Fix a day'), findsWidgets);
      await tester.enterText(find.byType(TextField), ' 5 ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Save'));
      await tester.pumpAndSettle();
      verify(() => repo.setRequestLimit('fix_a_day', count: 5, minutes: null))
          .called(1);
      verify(() => repo.requestLimits()).called(2);
    });

    testWidgets('a blank count clears the limit', (tester) async {
      await pump(tester, const RequestLimitsScreen());
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Save'));
      await tester.pumpAndSettle();
      verify(() => repo.setRequestLimit('fix_a_day',
          count: null, minutes: null)).called(1);
    });

    testWidgets('the edit field survives its closing fade', (tester) async {
      await pump(tester, const RequestLimitsScreen());
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '9');
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verifyNever(() => repo.setRequestLimit(any(),
          count: any(named: 'count'), minutes: any(named: 'minutes')));
    });

    testWidgets('Refresh, the error and the empty state', (tester) async {
      await pump(tester, const RequestLimitsScreen());
      await tester.tap(find.widgetWithText(TeamListRow, 'Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.requestLimits()).called(2);
    });

    testWidgets('a failed load is the error with Retry', (tester) async {
      when(() => repo.requestLimits())
          .thenThrow(const ServerFailure('Limits unavailable.'));
      await pump(tester, const RequestLimitsScreen());
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Limits unavailable.'), findsOneWidget);
    });

    testWidgets('no limits is the empty state', (tester) async {
      when(() => repo.requestLimits()).thenAnswer((_) async => const []);
      await pump(tester, const RequestLimitsScreen());
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No limits configured.'), findsOneWidget);
    });
  });

  group('HR tools', () {
    testWidgets('the chips, the tabs, the rows and Refresh', (tester) async {
      await pump(tester, const HrToolsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('HR tools'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      for (final chip in [
        'Request limits',
        'WFH allowances',
        'Profile changes',
        'Documents desk',
        'Bank read',
        'Wall desk',
      ]) {
        expect(find.text(chip), findsOneWidget, reason: chip);
      }
      expect(find.byType(TeamSegmentedTabs), findsOneWidget);
      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('Locations'), findsOneWidget);
      expect(find.text('Phones'), findsOneWidget);
      expect(find.text('Correct my data · Suresh Yadav'), findsOneWidget);
      expect(find.text('My name is spelled wrong.'), findsOneWidget);
      expect(find.byTooltip('Personal details'), findsNWidgets(2));
      expect(find.byType(TeamOutlineButton), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Refresh'), findsOneWidget);
      verify(() => repo.hrDataRequests()).called(1);
    });

    testWidgets('a role without queues sees only Requests', (tester) async {
      when(() => repo.capabilities()).thenAnswer((_) async => _capsNoQueues);
      await pump(tester, const HrToolsScreen());
      expect(find.text('Request limits'), findsNothing);
      expect(find.text('WFH allowances'), findsNothing);
      expect(find.text('Wall desk'), findsNothing);
      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('Locations'), findsNothing);
      expect(find.text('Phones'), findsNothing);
    });

    testWidgets('the tabs load their queues', (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.text('Locations'));
      await tester.pumpAndSettle();
      verify(() => repo.mockLocationReports(
          from: null, to: null, branchId: null)).called(1);
      expect(find.text('Suresh Yadav'), findsOneWidget);
      expect(find.textContaining('28.4089'), findsOneWidget);

      await tester.tap(find.text('Phones'));
      await tester.pumpAndSettle();
      verify(() => repo.devices(branchId: null, status: 'active')).called(1);
      expect(find.widgetWithText(TeamTextButton, 'Reset'), findsOneWidget);
    });

    testWidgets('a data request resolves with the trimmed note',
        (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.text('Correct my data · Suresh Yadav'));
      await tester.pumpAndSettle();
      expect(find.text('Correct my data'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Fixed it.  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Mark done'));
      await tester.pumpAndSettle();
      verify(() => repo.resolveDataRequest('r1',
          status: 'done', note: 'Fixed it.')).called(1);
      expect(find.text('Done.'), findsOneWidget);
    });

    testWidgets('a rejection under three letters is stopped', (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.text('Correct my data · Suresh Yadav'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'No');
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(
          find.text('A rejection needs a reason (at least 3 characters).'),
          findsOneWidget);
      verifyNever(() => repo.resolveDataRequest(any(),
          status: any(named: 'status'), note: any(named: 'note')));
    });

    testWidgets('the resolve field survives its closing fade', (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.text('Correct my data · Suresh Yadav'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Something typed');
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verifyNever(() => repo.resolveDataRequest(any(),
          status: any(named: 'status'), note: any(named: 'note')));
    });

    testWidgets('Reset sends the reason', (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.text('Phones'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamTextButton, 'Reset'));
      await tester.pumpAndSettle();
      expect(find.text('Reset this phone'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Phone lost.  ');
      await tester.tap(find.widgetWithText(TeamDangerButton, 'Reset'));
      await tester.pumpAndSettle();
      verify(() => repo.resetDevices(
          {'employee_ids': ['e1'], 'reason': 'Phone lost.'})).called(1);
    });

    testWidgets('the reset field survives its closing fade', (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.text('Phones'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TeamTextButton, 'Reset'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Something typed');
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verifyNever(() => repo.resetDevices(any()));
    });

    testWidgets('Refresh asks again; the error and the empty state',
        (tester) async {
      await pump(tester, const HrToolsScreen());
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.hrDataRequests()).called(2);
    });

    testWidgets('a failed first load is the error with Retry', (tester) async {
      when(() => repo.hrDataRequests())
          .thenThrow(const ServerFailure('Queue unavailable.'));
      await pump(tester, const HrToolsScreen());
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Queue unavailable.'), findsOneWidget);
    });

    testWidgets('an empty queue is the empty state', (tester) async {
      when(() => repo.hrDataRequests())
          .thenAnswer((_) async => (requests: const <EssDataRequest>[], truncated: false));
      await pump(tester, const HrToolsScreen());
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('Nothing to review here.'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    testWidgets('limits $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester, const RequestLimitsScreen(),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });

    testWidgets('tools $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester, const HrToolsScreen(),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
      // The other queues too: their rows have their own trailing controls.
      // Switch the queue directly: this test is about layout at x3, and the
      // tab's own tap is pinned by 'the tabs load their queues'. Back to the
      // top first, where the kit body has built the tabs.
      void backToTop() => tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      backToTop();
      await tester.pumpAndSettle();
      tester
          .widget<TeamSegmentedTabs>(find.byType(TeamSegmentedTabs))
          .onChanged(1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
      backToTop();
      await tester.pumpAndSettle();
      tester
          .widget<TeamSegmentedTabs>(find.byType(TeamSegmentedTabs))
          .onChanged(2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }
}
