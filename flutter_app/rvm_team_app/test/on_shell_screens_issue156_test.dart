// team_app #156 (review of the flip, plan step 5): the screen-level sites
// the flip moved off p.canvas, which is near-black in dark mode (the #156
// dark-mode bug, build plan 1.4): Home's location line, the bank details
// back button, the ID card band, the shell's access error, the selected My
// batches chip and the CRM form timer. Each must be drawn in an on-shell
// role and read on the shell, in light and dark: words 4.5:1, icons 3:1.
// The shared widgets' sites are in on_shell_issue156_test.dart.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/data/repositories/team_faculty_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/team_faculty_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/attendance/bloc/punch_bloc.dart';
import 'package:rvm_team_app/features/crm/crm_disposition_screen.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';
import 'package:rvm_team_app/features/me/bank_details_screen.dart';
import 'package:rvm_team_app/features/me/id_card_screen.dart';
import 'package:rvm_team_app/features/shell/team_shell.dart';
import 'package:rvm_team_app/features/work/faculty_shared.dart';
import 'package:rvm_team_app/features/work/my_batches_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockPunchBloc extends MockBloc<PunchEvent, PunchState>
    implements PunchBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

class _MockEssRepository extends Mock implements EssRepository {}

class _MockCrmRepository extends Mock implements CrmRepository {}

class _MockFacultyRepository extends Mock implements TeamFacultyRepository {}

const _caps = EssCapabilities(
  tabs: ['home', 'inbox', 'wall', 'team', 'me'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: false,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: false,
  approvalRequestTypes: [],
  hrScope: [],
  wallPost: true,
  wallAnnounce: false,
  wallModerate: false,
  pushEnabled: true,
  integrityRequired: false,
);

/// The Home cards' blocs, quiet (as sales_role_issue50_test registers them).
void _registerHome() {
  getIt
    ..registerFactory<PunchBloc>(() {
      final punch = _MockPunchBloc();
      when(() => punch.state).thenReturn(const PunchState());
      return punch;
    })
    ..registerFactory<LoadBloc<TeamOffWeek>>(
        () => LoadBloc<TeamOffWeek>(() async => throw const UnknownFailure()))
    ..registerFactory<ApprovalsSummaryBloc>(() =>
        LoadBloc<ApprovalsSummary>(() async => throw const UnknownFailure()))
    ..registerFactory<InterviewsBloc>(() => LoadBloc<List<InterviewRound>>(
        () async => const [],
        isEmpty: (l) => l.isEmpty))
    ..registerFactory<HomeAnnouncementsBloc>(() =>
        LoadBloc<List<TeamAnnouncement>>(() async => const [],
            isEmpty: (l) => l.isEmpty))
    ..registerFactory<InboxBloc>(() =>
        LoadBloc<PriorityInbox>(() async => const PriorityInbox(tasks: [])));
}

final _setup = CrmSetup.fromJson({
  'pipeline': {'id': 1, 'name': 'Sales'},
  'stages': [
    {'id': 1, 'name': 'OPEN', 'kind': 'open', 'position': 1, 'tags': []},
    {
      'id': 3,
      'name': 'IN PROGRESS',
      'kind': 'in_progress',
      'position': 3,
      'tags': []
    },
  ],
  'moves': [
    {'from_stage_id': 1, 'to_stage_id': 3},
  ],
  'campaigns': [
    {
      'id': 1,
      'name': 'Enquiries',
      'priority': 2,
      'distribution': 'round_robin',
      'paused': false,
    },
  ],
  'properties': [],
});

final _lead = CrmLeadDetail.tryParse({
  'id': 501,
  'name': 'Test Lead',
  'phone_masked': '90xxxxxx01',
  'campaign': {'id': 1, 'name': 'Enquiries'},
  'stage': {'id': 1, 'name': 'OPEN', 'kind': 'open'},
  'tag': null,
  'owner': null,
  'status': 'open',
  'next_followup_at': null,
  'attempts': 0,
  'last_contact_at': null,
  'latest_remark': null,
  'source': 'meta',
  'alt_phone_masked': null,
  'props': {},
  'source_detail': {},
  'created_at': '2026-11-20T10:00:00+05:30',
  'assigned_at': null,
  'whatsapp_opt_out': false,
  'referrer_lead_id': null,
  'open_call_id': 9001,
})!;

void main() {
  late _MockTeamAuthBloc auth;
  late _MockConnectivityBloc connectivity;
  late LoadBloc<EssCapabilities> caps;

  setUp(() async {
    await getIt.reset();
    auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(
          userId: 'u-test',
          role: AppRole.salesExecutive,
          username: 'Test Sales',
          locationName: 'Test Branch',
        )));
    connectivity = _MockConnectivityBloc();
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    caps = LoadBloc<EssCapabilities>(() async => _caps)
      ..add(const LoadSucceeded(_caps));
  });

  tearDown(() async {
    setFacultyRepositoryForTesting(null);
    await caps.close();
    await getIt.reset();
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final theme = dark ? RvmTheme.dark() : RvmTheme.light();
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    Future<void> pump(WidgetTester tester, Widget screen,
        {bool settle = true}) async {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiBlocProvider(
        providers: [
          BlocProvider<TeamAuthBloc>.value(value: auth),
          BlocProvider<ConnectivityBloc>.value(value: connectivity),
          BlocProvider<CapabilitiesBloc>.value(value: caps),
        ],
        child: MaterialApp(theme: theme, home: screen),
      ));
      if (settle) await tester.pumpAndSettle();
    }

    group('$name:', () {
      testWidgets('Home header: the location line', (tester) async {
        _registerHome();
        await pump(tester, const HomeScreen());
        expect(tester.takeException(), isNull);
        final band = fillAbove(tester, find.text('Test Branch'));
        expect(band, p.shell);
        expectReads(tester, find.text('Test Branch'),
            roles: [p.shellMuted], background: band, min: 4.5);
        // The hand-drawn hero (plan step 14) writes the centre as a caption
        // with no location pin.
        expect(find.byIcon(Icons.location_on_outlined), findsNothing);
        expectReads(tester, find.text('Test Sales'),
            roles: [p.onShell], background: band, min: 4.5);
      });

      testWidgets('bank details: the back button and the on-dark pill',
          (tester) async {
        final ess = _MockEssRepository();
        when(() => ess.myBankDetails()).thenAnswer((_) async => null);
        getIt.registerSingleton<EssRepository>(ess);
        await pump(tester, const BankDetailsScreen());
        final band = fillAbove(tester, find.text('Bank Details'));
        expect(band, p.shell);
        final back = find.byIcon(Icons.arrow_back_ios_new_rounded);
        expectReads(tester, back,
            roles: [p.onShell],
            background: over(fillAbove(tester, back), band),
            min: 3);
        final pill = find.text('AES-256 Encrypted');
        expectReads(tester, pill,
            roles: [p.onShell],
            background: over(fillAbove(tester, pill), band),
            min: 4.5);
      });

      testWidgets('ID card: every line on the shell band', (tester) async {
        final ess = _MockEssRepository();
        when(() => ess.myIdCard()).thenAnswer((_) async => const IdCard(
              fullName: 'Test Person',
              employeeCode: 'E-0001',
              designation: 'Counsellor',
              departmentName: 'Sales',
              branchName: 'Test Branch',
            ));
        getIt.registerSingleton<EssRepository>(ess);
        await pump(tester, const IdCardScreen());
        final band = fillAbove(tester, find.text('Test Person'));
        expect(band, p.shell);
        expectReads(tester, find.text('Test Person'),
            roles: [p.onShell], background: band, min: 4.5);
        for (final line in [
          'Counsellor',
          'Employee E-0001',
          'Sales · Test Branch',
        ]) {
          expectReads(tester, find.text(line),
              roles: [p.shellMuted], background: band, min: 4.5);
        }
        // The orange reads on the shell (7.09:1 light, 7.39:1 dark).
        expectReads(tester, find.text('ACTIVE EMPLOYEE'),
            roles: [p.primary], background: band, min: 4.5);
        // The photo fallback: the shell initial on an on-shell disc.
        final disc = fillAbove(tester, find.text('T'));
        expect(disc, p.onShell);
        expectReads(tester, find.text('T'),
            roles: [p.shell], background: disc, min: 4.5);
      });

      testWidgets('shell access error: the kit state, the fade, the outline',
          (tester) async {
        final ess = _MockEssRepository();
        when(() => ess.capabilitiesSafe()).thenAnswer(
            (_) async => (data: null, failure: const ForbiddenFailure()));
        getIt
          ..registerSingleton<EssRepository>(ess)
          ..registerFactory<CapabilitiesBloc>(
              () => LoadBloc<EssCapabilities>(() async => _caps));
        await pump(tester, const TeamShell());
        expect(find.text('Try again'), findsOneWidget);
        // Plan step 17: the kit's centred state on the work area (its
        // `.center .ic`: the icon in the text colour on the soft grey
        // circle), no longer a shell box.
        final icon = find.byIcon(Icons.link_off_rounded);
        final box = fillAbove(tester, icon);
        expect(box, p.surface);
        expectReads(tester, icon, roles: [p.text], background: box, min: 3);
        expect(
            find.widgetWithText(TeamFadeButton, 'Try again'), findsOneWidget);
        expect(find.widgetWithText(TeamDangerOutlineButton, 'Sign out'),
            findsOneWidget);
      });

      testWidgets('My batches: the selected status chip', (tester) async {
        final faculty = _MockFacultyRepository();
        setFacultyRepositoryForTesting(faculty);
        when(() => faculty.batches(status: any(named: 'status')))
            .thenAnswer((_) async => FacultyBatchList.fromJson({
                  'status': null,
                  'counts': {'active': 1, 'upcoming': 0, 'completed': 0},
                  'batches': [
                    {
                      'id': 'b1',
                      'name': 'Test_Morning',
                      'status': 'active',
                      'students': 5,
                      'roster_count': 5,
                      'fee_hold_count': 0,
                      'course_short_codes': [],
                      'courses': [],
                    },
                  ],
                }));
        await pump(tester, const MyBatchesScreen());
        final chip = fillAbove(tester, find.text('Active'));
        expect(chip, p.shell);
        expectReads(tester, find.text('Active'),
            roles: [p.onShell], background: chip, min: 4.5);
        final count = find.descendant(
            of: find
                .ancestor(of: find.text('Active'), matching: find.byType(Row))
                .first,
            matching: find.text('1'));
        expectReads(tester, count,
            roles: [p.shellMuted], background: chip, min: 4.5);
      });

      testWidgets('CRM call form: the timer on the app bar', (tester) async {
        final crm = _MockCrmRepository();
        when(() => crm.setup()).thenAnswer((_) async => _setup);
        when(() => crm.lead(501)).thenAnswer((_) async => _lead);
        when(() => crm.courseNames()).thenAnswer((_) async => const []);
        getIt.registerSingleton<CrmRepository>(crm);
        await pump(
            tester, const CrmDispositionScreen(leadId: 501, callId: 9001),
            settle: false);
        await tester.pump();
        await tester.pump();
        expect(find.text('Test Lead'), findsWidgets);
        expectReads(tester, find.textContaining('Form 00:'),
            roles: [p.shellMuted], background: p.shell, min: 4.5);
        // After ten minutes: danger on the shell (kit README "On dark use
        // danger-on-shell"); the words and the threshold are unchanged.
        await tester.pump(const Duration(minutes: 10, seconds: 2));
        expectReads(tester, find.textContaining('Form 10:'),
            roles: [p.dangerOnShell], background: p.shell, min: 4.5);
        // Close the form so its one-second timer stops.
        await tester.pumpWidget(const SizedBox());
      });
    });
  }
}
