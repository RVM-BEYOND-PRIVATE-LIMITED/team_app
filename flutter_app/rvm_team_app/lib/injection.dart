import 'package:core_auth/core_auth.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import 'bloc/connectivity_bloc.dart';
import 'bloc/crm_module_bloc.dart';
import 'bloc/forgot_password_bloc.dart';
import 'auth/team_permissions.dart';
import 'bloc/team_auth_bloc.dart';
import 'bloc/team_modules_bloc.dart';
import 'data/datasources/announcements_remote_data_source.dart';
import 'data/datasources/crm_remote_data_source.dart';
import 'data/datasources/auth_remote_data_source.dart';
import 'data/datasources/ess_remote_data_source.dart';
import 'data/datasources/hod_remote_data_source.dart';
import 'data/datasources/me_remote_data_source.dart';
import 'data/datasources/my_attendance_remote_data_source.dart';
import 'data/datasources/priority_tasks_remote_data_source.dart';
import 'data/datasources/team_modules_remote_data_source.dart';
import 'data/datasources/team_stage2_remote_data_source.dart';
import 'data/datasources/work_remote_data_source.dart';
import 'data/location_service.dart';
import 'data/repositories/announcements_repository.dart';
import 'data/repositories/crm_repository.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/ess_repository.dart';
import 'data/repositories/hod_repository.dart';
import 'data/repositories/leave_repository.dart';
import 'data/repositories/me_repository.dart';
import 'data/repositories/my_attendance_repository.dart';
import 'data/repositories/priority_tasks_repository.dart';
import 'data/repositories/team_modules_repository.dart';
import 'data/repositories/team_stage2_repository.dart';
import 'data/repositories/work_repository.dart';
import 'domain/ess_models.dart';
import 'domain/models.dart';
import 'features/attendance/bloc/punch_bloc.dart';
import 'features/crm/crm_refresh.dart';
import 'features/requests/approvals_summary.dart';
import 'features/hod/bloc/hod_write_bloc.dart';
import 'features/hr/bloc/employee_personal_bloc.dart';
import 'features/hr/bloc/hr_tools_bloc.dart';
import 'features/hr/bloc/wfh_allowances_bloc.dart';
import 'features/inbox/bloc/task_action_bloc.dart';
import 'features/me/bloc/account_action_bloc.dart';
import 'features/me/bloc/attendance_day_bloc.dart';
import 'features/me/bloc/data_requests_bloc.dart';
import 'features/me/bloc/personal_bloc.dart';
import 'features/me/bloc/sessions_bloc.dart';
import 'features/helpdesk/bloc/helpdesk_bloc.dart';
import 'features/my_team/bloc/team_today_bloc.dart';
import 'features/notifications/bloc/notifications_bloc.dart';
import 'features/requests/bloc/approvals_bloc.dart';
import 'features/wall/bloc/wall_bloc.dart';
import 'features/requests/bloc/requests_bloc.dart';
import 'features/work/bloc/absent_remark_bloc.dart';
import 'features/work/bloc/interview_action_bloc.dart';
import 'features/work/bloc/mark_attendance_bloc.dart';
import 'theme/theme_cubit.dart';
import 'theme/theme_local_store.dart';
import 'theme/theme_preferences_remote_data_source.dart';
import 'theme/theme_preferences_repository.dart';
import 'platform/call_launcher.dart';

/// Service locator — same provided stack as staff_app / student_app:
/// get_it + dio behind the data layer + bloc. Blocs get deps by constructor;
/// dio never leaves the data layer.
final getIt = GetIt.instance;

// LoadBloc instances get readable names by type.
typedef MeBloc = LoadBloc<TeamProfile>;
typedef InboxBloc = LoadBloc<PriorityInbox>;
typedef MyBatchesBloc = LoadBloc<List<TeamBatch>>;
typedef InterviewsBloc = LoadBloc<List<InterviewRound>>;

/// The full interview list (as opposed to [InterviewsBloc], the upcoming ones).
/// A distinct type so both can live in GetIt — two typedefs for the same
/// `LoadBloc<List<InterviewRound>>` would collide on registration.
class InterviewsListBloc extends LoadBloc<List<InterviewRound>> {
  // LoadBloc's fetch parameter is private, so a super parameter cannot name it.
  // ignore: use_super_parameters
  InterviewsListBloc(
    Future<List<InterviewRound>> Function() fetch, {
    bool Function(List<InterviewRound>)? isEmpty,
  }) : super(fetch, isEmpty: isEmpty);
}

typedef HomeAnnouncementsBloc = LoadBloc<List<TeamAnnouncement>>;
typedef ApprovalsSummaryBloc = LoadBloc<ApprovalsSummary>;
typedef SecurityEventsBloc = LoadBloc<List<SecurityEvent>>;
typedef HodOverviewBloc = LoadBloc<HodOverview>;
typedef HodInterviewsBloc = LoadBloc<List<HodInterview>>;
typedef HodFacultyOptionsBloc = LoadBloc<List<FacultyOption>>;
typedef FacultyReportBloc = LoadBloc<FacultyReport>;
typedef WorkExperienceBloc = LoadBloc<List<WorkExperience>>;
typedef CapabilitiesBloc = LoadBloc<EssCapabilities>;

/// Wires the whole graph at startup. [session] is the hydrated auth session.
void configureDependencies(AuthSession session) {
  getIt
    ..registerSingleton<AuthSession>(session)
    ..registerLazySingleton<ConnectivityService>(ConnectivityService.new)
    ..registerLazySingleton<ApiEnvironment>(ApiEnvironment.fromDefines)
    // One renewal of the kept sign-in for both clients (#50): the one-hour
    // access token serves the Scheduler and the ESS, and the two renew it in
    // one flight, so a Scheduler-only screen keeps working past the hour.
    ..registerLazySingleton<SessionRotator>(() => DioFactory.sessionRotator(
          env: getIt<ApiEnvironment>(),
          tokens: getIt<AuthSession>(),
          essTokens: getIt<AuthSession>(),
        ))
    // Scheduler client: bearer JWT + the persistent punch device cookie (B8/B13).
    ..registerLazySingleton<Dio>(() {
      final dio = DioFactory.scheduler(
        env: getIt<ApiEnvironment>(),
        tokens: getIt<AuthSession>(),
        cookieJar: getIt<AuthSession>().schedulerCookieJar,
        sessions: getIt<SessionRotator>(),
        logging: kDebugMode,
      );
      // Refused responses are values, not exceptions (the same rule the ESS
      // client uses). A 400/403/409/5xx must reach the data source as a typed
      // Failure so the screen shows the reason; before this, a server refusal
      // escaped as a raw DioException (notably when switching accounts and the
      // new user's first Scheduler card was refused). 401 still throws: the
      // bearer interceptor needs it to end a rejected session.
      dio.options.validateStatus = (status) => status != null && status != 401;
      return dio;
    })
    // ESS client: bearer + rotating kept sign-in (A3).
    ..registerLazySingleton<Dio>(
      () {
        final dio = DioFactory.ess(
          env: getIt<ApiEnvironment>(),
          tokens: getIt<AuthSession>(),
          essTokens: getIt<AuthSession>(),
          sessions: getIt<SessionRotator>(),
          logging: kDebugMode,
        );
        // Let refused responses reach the data source as a typed Failure instead
        // of throwing a DioException. The debugger stops on every thrown error
        // even when the app catches it (a 503 on the Wall and a 400 on a request
        // form used to surface that way), and a server 4xx/5xx is a result the UI
        // must render, not a crash. A 401 still throws: the EssAuthInterceptor's
        // kept-sign-in rotation runs on that error, and a rejected token must end
        // the session rather than become a plain reply.
        dio.options.validateStatus = (status) =>
            status != null &&
            ((status >= 200 && status < 300) ||
                (status >= 400 && status != 401));
        return dio;
      },
      instanceName: 'ess',
    );

  // Data sources (dio stays here).
  getIt
    ..registerLazySingleton<AuthRemoteDataSource>(
        () => AuthRemoteDataSource(getIt<Dio>()))
    // The Sales CRM's own API (#51), on the Scheduler client.
    ..registerLazySingleton<CrmRemoteDataSource>(
        () => CrmRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<MeRemoteDataSource>(
        () => MeRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<PriorityTasksRemoteDataSource>(
        () => PriorityTasksRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<WorkRemoteDataSource>(
        () => WorkRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<AnnouncementsRemoteDataSource>(
        () => AnnouncementsRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<HodRemoteDataSource>(
        () => HodRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<EssRemoteDataSource>(
        () => EssRemoteDataSource(getIt<Dio>(instanceName: 'ess')))
    ..registerLazySingleton<MyAttendanceRemoteDataSource>(
        () => MyAttendanceRemoteDataSource(getIt<Dio>()))
    // The modules open to the person (#50 item 5), on the Scheduler client.
    ..registerLazySingleton<TeamModulesRemoteDataSource>(
        () => TeamModulesRemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<TeamStage2RemoteDataSource>(
        () => TeamStage2RemoteDataSource(getIt<Dio>()))
    ..registerLazySingleton<LocationService>(LocationService.new)
    // Dialer hand-off for module calls (#50 item 1). No screen uses it yet: a
    // module wires it when its start-call route exists.
    ..registerLazySingleton<CallLauncher>(CallLauncher.new)
    ..registerLazySingleton<ThemePreferencesRemoteDataSource>(
        () => ThemePreferencesRemoteDataSource(getIt<Dio>()));

  // Repositories.
  getIt
    ..registerLazySingleton<AuthRepository>(
        () => AuthRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<CrmRepository>(
        () => CrmRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<MeRepository>(
        () => MeRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<EssRepository>(() => EssRepository(
          remote: getIt(),
          tokens: getIt<AuthSession>(),
          schedulerTokens: getIt<AuthSession>(),
          connectivity: getIt(),
        ))
    ..registerLazySingleton<PriorityTasksRepository>(
        () => PriorityTasksRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<WorkRepository>(
        () => WorkRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<HodRepository>(
        () => HodRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<AnnouncementsRepository>(
        () => AnnouncementsRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<MyAttendanceRepository>(
        () => MyAttendanceRepository(
              remote: getIt(),
              location: getIt(),
              connectivity: getIt(),
            ))
    // Casual leave / leave without pay on the Scheduler (#43). The Scheduler
    // client renews the kept sign-in itself now (#50).
    ..registerLazySingleton<LeaveRepository>(
        () => LeaveRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<TeamModulesRepository>(
        () => TeamModulesRepository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<TeamStage2Repository>(
        () => TeamStage2Repository(remote: getIt(), connectivity: getIt()))
    ..registerLazySingleton<ThemePreferencesRepository>(
        () => ThemePreferencesRepository(
              remote: getIt(),
              connectivity: getIt(),
            ));

  // Session-wide blocs.
  getIt
    ..registerLazySingleton<ThemeLocalStore>(
        () => SharedPreferencesThemeStore())
    ..registerLazySingleton<ThemeCubit>(() => ThemeCubit(
          repository: getIt(),
          localStore: getIt(),
        ))
    ..registerLazySingleton<TeamAuthBloc>(
        () => TeamAuthBloc(repository: getIt(), session: getIt(), ess: getIt()))
    ..registerLazySingleton<ConnectivityBloc>(() => ConnectivityBloc(getIt()))
    // The router's module guard reads it (#50 items 5 and 7b); the shell
    // loads it, main.dart clears it on sign-out.
    ..registerLazySingleton<TeamModulesBloc>(
        () => TeamModulesBloc(getIt<TeamModulesRepository>().modules))
    // The CRM's own tab list (#161): the shell's CRM tab and the CRM hub read
    // the same answer. A 404 from /crm/module is the module off.
    ..registerLazySingleton<CrmModuleBloc>(() => CrmModuleBloc(
          getIt<CrmRepository>().module,
          loadMe: getIt<CrmRepository>().me,
        ))
    // A saved call form tells the CRM's open screens (the home counts and the
    // performance cards) to reload, so the numbers never trail the web CRM.
    ..registerLazySingleton<CrmRefreshBus>(CrmRefreshBus.new);

  // Feature blocs.
  getIt
    ..registerFactory<ForgotPasswordBloc>(() => ForgotPasswordBloc(getIt()))
    ..registerFactory<AccountActionBloc>(() => AccountActionBloc(getIt()))
    ..registerFactory<TaskActionBloc>(() => TaskActionBloc(getIt()))
    ..registerFactory<MeBloc>(
        () => LoadBloc<TeamProfile>(() => getIt<MeRepository>().me()))
    ..registerFactory<InboxBloc>(() =>
        LoadBloc<PriorityInbox>(() => getIt<PriorityTasksRepository>().inbox()))
    ..registerFactory<MyBatchesBloc>(() => LoadBloc<List<TeamBatch>>(
        () => getIt<WorkRepository>().batches(),
        isEmpty: (l) => l.isEmpty))
    ..registerFactory<InterviewsBloc>(() => LoadBloc<List<InterviewRound>>(
        () => getIt<WorkRepository>().upcomingInterviews(),
        isEmpty: (l) => l.isEmpty))
    ..registerFactory<HomeAnnouncementsBloc>(() =>
        LoadBloc<List<TeamAnnouncement>>(
            () => getIt<AnnouncementsRepository>().list(),
            isEmpty: (l) => l.isEmpty))
    ..registerFactory<SecurityEventsBloc>(() => LoadBloc<List<SecurityEvent>>(
        () => getIt<MeRepository>().securityEvents(),
        isEmpty: (l) => l.isEmpty))
    ..registerFactory<InterviewsListBloc>(() => InterviewsListBloc(
        () => getIt<WorkRepository>().interviews(),
        isEmpty: (l) => l.isEmpty))
    ..registerFactory<HodOverviewBloc>(
        () => LoadBloc<HodOverview>(() => getIt<HodRepository>().overview()))
    ..registerFactory<HodInterviewsBloc>(() => LoadBloc<List<HodInterview>>(
        () => getIt<HodRepository>().interviews(),
        isEmpty: (l) => l.isEmpty))
    ..registerFactory<HodFacultyOptionsBloc>(() =>
        LoadBloc<List<FacultyOption>>(
            () => getIt<HodRepository>().facultyOptions(),
            isEmpty: (l) => l.isEmpty))
    ..registerFactoryParam<FacultyReportBloc, String, void>((facultyId, _) =>
        LoadBloc<FacultyReport>(() => getIt<WorkRepository>().facultyReport(
            facultyId,
            startDate: _monthStart(),
            endDate: _today())))
    ..registerFactory<AbsentRemarkBloc>(() => AbsentRemarkBloc(getIt()))
    ..registerFactory<HodWriteBloc>(() => HodWriteBloc(getIt()))
    ..registerFactory<InterviewActionBloc>(() => InterviewActionBloc(getIt()))
    // ── Team RVM ESS (1A/1B) ──────────────────────────────────────────────
    ..registerFactory<CapabilitiesBloc>(() =>
        LoadBloc<EssCapabilities>(() => getIt<EssRepository>().capabilities()))
    // Issue #13: the identity and account card for an attendance-only sign-in.
    ..registerFactory<LoadBloc<EssMe>>(
        () => LoadBloc<EssMe>(() => getIt<EssRepository>().me()))
    ..registerFactory<LoadBloc<EssAccount>>(
        () => LoadBloc<EssAccount>(() => getIt<EssRepository>().myAccount()))
    ..registerFactory<PersonalBloc>(() => PersonalBloc(getIt()))
    ..registerFactory<DataRequestsBloc>(() => DataRequestsBloc(getIt()))
    ..registerFactory<AttendanceDayBloc>(
        () => AttendanceDayBloc(getIt(), getIt<MyAttendanceRepository>()))
    ..registerFactory<SessionsBloc>(() => SessionsBloc(getIt()))
    ..registerFactory<HrToolsBloc>(() => HrToolsBloc(getIt()))
    ..registerFactory<WfhAllowancesBloc>(() => WfhAllowancesBloc(getIt()))
    ..registerFactory<PunchBloc>(
        () => PunchBloc(getIt(), getIt(), getIt<AuthSession>()))
    ..registerFactoryParam<EmployeePersonalBloc, String, void>(
        (employeeId, _) => EmployeePersonalBloc(getIt(), employeeId))
    // ── Team RVM ESS (1E: Me & My Team) ───────────────────────────────────
    ..registerFactory<TeamTodayBloc>(() => TeamTodayBloc(getIt()))
    ..registerFactory<LoadBloc<OrgView>>(
        () => LoadBloc<OrgView>(() => getIt<EssRepository>().myOrg()))
    ..registerFactory<LoadBloc<TeamOffWeek>>(() =>
        LoadBloc<TeamOffWeek>(() => getIt<EssRepository>().teamOffThisWeek()))
    ..registerFactory<LoadBloc<MyProfile>>(
        () => LoadBloc<MyProfile>(() => getIt<EssRepository>().myProfile()))
    ..registerFactory<LoadBloc<PraisePage>>(
        () => LoadBloc<PraisePage>(() => getIt<EssRepository>().myPraise()))
    ..registerFactory<WorkExperienceBloc>(() => LoadBloc<List<WorkExperience>>(
        () => getIt<EssRepository>().workExperience(),
        isEmpty: (entries) => entries.isEmpty))
    ..registerFactory<LoadBloc<FacultyDay>>(
        () => LoadBloc<FacultyDay>(() => getIt<EssRepository>().facultyDay()))
    // ── Team RVM ESS (2D: leaders) ───────────────────────────────────────
    ..registerFactory<LoadBloc<LeadersOverview>>(() =>
        LoadBloc<LeadersOverview>(
            () => getIt<EssRepository>().leadersOverview()))
    // ── Team RVM ESS (1C: requests, leave, approvals) ─────────────────────
    ..registerFactory<ApprovalsSummaryBloc>(() => LoadBloc<ApprovalsSummary>(
        () => loadApprovalsSummary(
            getIt<EssRepository>(), getIt<LeaveRepository>(),
            includePhones: canAdministerAttendance(
                getIt<TeamAuthBloc>().state.identity?.role))))
    ..registerFactory<RequestsBloc>(() => RequestsBloc(getIt(), getIt()))
    ..registerFactory<ApprovalsBloc>(() => ApprovalsBloc(getIt(), getIt()))
    // ── Team RVM ESS (1D: notifications) ─────────────────────────────────
    ..registerFactory<NotificationsBloc>(() => NotificationsBloc(getIt()))
    // ── Team RVM ESS (2A: the Wall) ──────────────────────────────────────
    ..registerFactory<WallBloc>(() => WallBloc(getIt()))
    // ── Team RVM ESS (2B: Helpdesk) ───────────────────────────────────────
    ..registerFactory<HelpdeskBloc>(() => HelpdeskBloc(getIt()))
    // Mark screen is per (batch, date) — resolve with param1=batchId, param2=date.
    ..registerFactoryParam<MarkAttendanceBloc, String, DateTime>(
        (batchId, date) =>
            MarkAttendanceBloc(getIt(), batchId: batchId, date: date));
}

/// D5: register this phone for push. A real token exists only once the Firebase project is
/// configured (ADR-0016); until then the backend logs push instead of sending it. Pass a token
/// today with `--dart-define=FCM_TOKEN=...`, or call this from the Firebase setup later.
Future<void> registerPushToken(String token) async {
  try {
    final installId = await getIt<AuthSession>().installId();
    await getIt<EssRepository>().registerPushDevice(
      token: token,
      deviceLabel: switch (defaultTargetPlatform) {
        TargetPlatform.android => 'Android',
        TargetPlatform.iOS => 'iPhone',
        TargetPlatform.macOS => 'macOS',
        _ => defaultTargetPlatform.name,
      },
      installId: installId,
    );
  } catch (_) {
    // Best effort, unawaited at launch: a refused or offline registration must
    // never surface on the splash or as an uncaught zone error.
  }
}

String _today() {
  final d = DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String _monthStart() {
  final d = DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-01';
}
