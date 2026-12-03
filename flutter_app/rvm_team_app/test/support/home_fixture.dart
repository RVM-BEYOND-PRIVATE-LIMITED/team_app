import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/bloc/team_modules_bloc.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/domain/team_modules.dart';
import 'package:rvm_team_app/features/attendance/bloc/punch_bloc.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/router/module_routes.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockPunchBloc extends MockBloc<PunchEvent, PunchState>
    implements PunchBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

/// The server's module answer, ready without an async round trip: a fixture
/// signs in from `setUp` too, where an async load would never finish in the
/// test's fake clock so the first shell frame would have no modules.
class _FixedTeamModulesBloc extends TeamModulesBloc {
  _FixedTeamModulesBloc() : super(() async => TeamModules.none);

  TeamModules modules = TeamModules.none;

  @override
  TeamModulesState get state =>
      TeamModulesState(status: TeamModulesStatus.ready, modules: modules);
}

/// `/crm/module`'s answer, ready without a round trip, for the same reason:
/// the CRM tab and Home card are strict (hidden until the answer) and the
/// fixture signs in from `setUp`.
class _FixedCrmModuleBloc extends CrmModuleBloc {
  _FixedCrmModuleBloc({required bool enabled})
      : super(() async => const CrmModule(
              enabled: false,
              level: null,
              winbackVisible: false,
              winbackCanManage: false,
              tabs: [],
              defaultTab: null)) {
    _state = CrmModuleState(
      status: CrmModuleStatus.ready,
      off: !enabled,
      module: CrmModule(
        enabled: enabled,
        level: enabled ? 'counsellor' : null,
        winbackVisible: false,
        winbackCanManage: false,
        tabs: const [],
        defaultTab: null,
      ),
    );
  }

  late CrmModuleState _state;

  @override
  CrmModuleState get state => _state;

  void setEnabled(bool enabled) {
    _state = CrmModuleState(
      status: CrmModuleStatus.ready,
      off: !enabled,
      module: CrmModule(
        enabled: enabled,
        level: enabled ? 'counsellor' : null,
        winbackVisible: false,
        winbackCanManage: false,
        tabs: const [],
        defaultTab: null,
      ),
    );
  }
}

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

/// Off duty, ready to punch in, inside the geofence: nothing ticks.
const homeFixtureDay = PunchState(
  status: LoadStatus.success,
  data: MyAttendance(
    linked: true,
    shift: AttendanceShift(start: '09:30', end: '18:30'),
    branch: AttendanceBranch(
        id: 'b1',
        name: '[Centre]',
        latitude: 12.97,
        longitude: 77.59,
        radiusM: 200,
        configured: true),
    today: PunchToday(day: '2026-11-25', punchedIn: false, done: false),
  ),
  distanceMeters: 120,
  allowedRadiusMeters: 200,
  accuracyMeters: 8,
);

/// Home with fixed data and no clock running (team_app #156, plan step
/// 14), for the goldens and the real-font checks: every card's bloc in
/// get_it, the signed-in person, the connectivity and the capabilities the
/// screen reads. A new one per test: [setUp] in the test's setUp,
/// [tearDown] in its tearDown.
class HomeFixture {
  // Made at once, not lazily: a mock bloc stubs its own stream as it is
  // made, which must not happen inside another when().
  final TeamAuthBloc auth = _MockTeamAuthBloc();
  final ConnectivityBloc _connectivity = _MockConnectivityBloc();
  late LoadBloc<EssCapabilities> _capsBloc;

  Future<void> setUp() async {
    await getIt.reset();
    when(() => _connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    _capsBloc = LoadBloc<EssCapabilities>(() async => _caps)
      ..add(const LoadSucceeded(_caps));
    final punch = _MockPunchBloc();
    when(() => punch.state).thenReturn(homeFixtureDay);
    getIt
      ..registerFactory<PunchBloc>(() => punch)
      ..registerFactory<LoadBloc<TeamOffWeek>>(() => LoadBloc<TeamOffWeek>(
          () async => const TeamOffWeek(
              from: '2026-11-23', to: '2026-11-29', people: [])))
      ..registerFactory<InboxBloc>(() => LoadBloc<PriorityInbox>(() async =>
          const PriorityInbox(tasks: [], outstanding: 2, unread: 1)))
      ..registerFactory<InterviewsBloc>(() => LoadBloc<List<InterviewRound>>(
          () async => [
                InterviewRound(
                    id: 'r1',
                    candidateName: '[Candidate]',
                    position: '[Position]',
                    scheduledAt: DateTime(2026, 11, 25, 15, 30)),
              ],
          isEmpty: (l) => l.isEmpty))
      ..registerFactory<HomeAnnouncementsBloc>(
          () => LoadBloc<List<TeamAnnouncement>>(
              () async => const [
                    TeamAnnouncement(
                        id: 'a1',
                        title: '[Announcement title]',
                        message: '[Message from the company]'),
                  ],
              isEmpty: (l) => l.isEmpty))
      ..registerFactory<ApprovalsSummaryBloc>(() => LoadBloc<ApprovalsSummary>(
          () async => const ApprovalsSummary(
              pending: 3, canApproveLeave: true, pendingPhones: 1)));
  }

  Future<void> tearDown() async {
    await _capsBloc.close();
    await getIt.reset();
  }

  /// Signs in as [role]. The Scheduler's module switch follows the role here:
  /// the CRM is open for the sales sign-ins, the CEO and a Super Admin (as
  /// production lists it), and closed for everyone else (#161).
  void signIn(AppRole role, {String name = '[Employee name]'}) {
    final crmOpen = role == AppRole.salesExecutive ||
        role == AppRole.ceo ||
        role == AppRole.superAdmin;
    final modules =
        crmOpen ? TeamModules({TeamModule.crm: false}) : TeamModules.none;
    if (getIt.isRegistered<TeamModulesBloc>()) {
      getIt.unregister<TeamModulesBloc>();
    }
    final moduleBloc = _FixedTeamModulesBloc()..modules = modules;
    getIt.registerSingleton<TeamModulesBloc>(moduleBloc,
        dispose: (bloc) => bloc.close());
    if (getIt.isRegistered<CrmModuleBloc>()) {
      getIt.unregister<CrmModuleBloc>();
    }
    final crmBloc = _FixedCrmModuleBloc(enabled: crmOpen);
    getIt.registerSingleton<CrmModuleBloc>(crmBloc, dispose: (bloc) => bloc.close());
    when(() => auth.state).thenReturn(TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(
          userId: 'u', role: role, username: name, locationName: '[Centre]'),
    ));
  }

  /// [app] under the blocs Home reads.
  Widget wrap(Widget app) => MultiBlocProvider(
        providers: [
          BlocProvider<TeamAuthBloc>.value(value: auth),
          BlocProvider<ConnectivityBloc>.value(value: _connectivity),
          BlocProvider<CapabilitiesBloc>.value(value: _capsBloc),
        ],
        child: app,
      );
}
