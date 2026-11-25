// team_app #157, build plan M3: the /dev/metrics preview's states. It reads
// real repositories and blocs (no new API); these tests stand in for the
// repositories so each section's empty, error with Retry and success state
// is checked, and a 320 x 568 phone at text x3 lays out without overflow.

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
import 'package:rvm_team_app/bloc/team_modules_bloc.dart';
import 'package:rvm_team_app/data/repositories/my_attendance_repository.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/team_modules.dart';
import 'package:rvm_team_app/features/design_preview/metrics_preview_screen.dart';
import 'package:rvm_team_app/features/my_team/bloc/team_today_bloc.dart';
import 'package:rvm_team_app/injection.dart';

class _MockAuth extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockModules extends MockBloc<TeamModulesEvent, TeamModulesState>
    implements TeamModulesBloc {}

class _MockConnectivity extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

class _MockTeamTodayBloc extends MockBloc<TeamTodayEvent, TeamTodayState>
    implements TeamTodayBloc {}

class _MockAttendanceRepository extends Mock
    implements MyAttendanceRepository {}

const _faculty = StaffIdentity(userId: 'u-test', role: AppRole.faculty);

AttendanceMonthDay _day(String day, String status) =>
    AttendanceMonthDay(day: day, status: status);

MyAttendance _month(List<AttendanceMonthDay> days) => MyAttendance(
      linked: true,
      month: '2026-11',
      days: days,
    );

TeamTodayView _teamToday({String? scope = 'reports'}) => TeamTodayView(
      scope: scope,
      date: '2026-11-25',
      filter: 'all',
      all: 4,
      notIn: 1,
      late: 1,
      onLeave: 0,
      people: const [],
    );

String _key(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}';

void main() {
  late _MockAuth auth;
  late _MockModules modules;
  late _MockConnectivity connectivity;
  late _MockTeamTodayBloc today;
  late _MockAttendanceRepository attendance;
  late bool failPunch;
  late MyAttendance current;
  late MyAttendance previous;
  late ApprovalsSummary approvals;

  setUpAll(() => registerFallbackValue(const LoadRequested()));

  setUp(() async {
    await getIt.reset();
    auth = _MockAuth();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: _faculty,
    ));
    modules = _MockModules();
    when(() => modules.state).thenReturn(const TeamModulesState(
      status: TeamModulesStatus.ready,
      modules: TeamModules.none,
    ));
    connectivity = _MockConnectivity();
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));

    failPunch = false;
    final now = DateTime.now();
    current = _month([_day('2026-11-03', 'present'), _day('2026-11-04', 'absent')]);
    previous = _month([_day('2026-10-03', 'present')]);
    attendance = _MockAttendanceRepository();
    when(() => attendance.myAttendance(month: any(named: 'month')))
        .thenAnswer((invocation) async {
      if (failPunch) throw const UnknownFailure();
      final month = invocation.namedArguments[#month] as String?;
      return month == _key(now) ? current : previous;
    });
    getIt.registerSingleton<MyAttendanceRepository>(attendance);

    today = _MockTeamTodayBloc();
    getIt.registerFactory<TeamTodayBloc>(() => today);
    approvals =
        const ApprovalsSummary(pending: 2, canApproveLeave: true);
    getIt.registerFactory<ApprovalsSummaryBloc>(
        () => LoadBloc<ApprovalsSummary>(() async => approvals));
  });

  tearDown(() => getIt.reset());

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(400, 4000), double scale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<TeamAuthBloc>.value(value: auth),
        BlocProvider<TeamModulesBloc>.value(value: modules),
        BlocProvider<ConnectivityBloc>.value(value: connectivity),
      ],
      child: MaterialApp(
        theme: RvmTheme.light(),
        home: const MetricsPreviewScreen(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
  }

  testWidgets('empty surfaces show their empty state, not an error',
      (tester) async {
    when(() => today.state).thenReturn(TeamTodayState(
      status: LoadStatus.success,
      data: _teamToday(scope: null),
    ));
    current = _month(const []);
    previous = _month(const []);
    approvals =
        const ApprovalsSummary(pending: 0, canApproveLeave: false);
    await pump(tester);

    expect(find.text('No attendance recorded this month yet.'), findsOneWidget);
    expect(find.text('No team roster for this sign-in.'), findsOneWidget);
    expect(find.text('Nothing is waiting on this sign-in.'), findsOneWidget);
    expect(find.text('The CRM is not open to this sign-in.'), findsOneWidget);
    expect(find.text('Faculty Development is not open to this sign-in.'),
        findsOneWidget);
    expect(find.text('Scorecards are not open to this sign-in.'),
        findsOneWidget);
    expect(find.text('The quiz is not open to this sign-in.'), findsOneWidget);
    expect(find.textContaining('vs '), findsNothing);
  });

  testWidgets('a real failure shows Retry, and Retry reloads', (tester) async {
    when(() => today.state).thenReturn(TeamTodayState(
      status: LoadStatus.success,
      data: _teamToday(),
    ));
    failPunch = true;
    await pump(tester);
    expect(find.text('Retry'), findsOneWidget);

    failPunch = false;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('Retry'), findsNothing);
    expect(find.text('PRESENT'), findsOneWidget);
  });

  testWidgets('real counts show, with a change line only where a previous '
      'period answered', (tester) async {
    when(() => today.state).thenReturn(TeamTodayState(
      status: LoadStatus.success,
      data: _teamToday(),
    ));
    await pump(tester);

    expect(find.text('PRESENT'), findsOneWidget);
    expect(find.text('ABSENT'), findsOneWidget);
    expect(find.text('NOT IN'), findsOneWidget);
    expect(find.text('PENDING'), findsOneWidget);
    expect(find.textContaining('+1 vs '), findsOneWidget);
  });

  testWidgets('320 x 568 at text x3 scrolls without overflow', (tester) async {
    when(() => today.state).thenReturn(TeamTodayState(
      status: LoadStatus.success,
      data: _teamToday(),
    ));
    await pump(tester, size: const Size(320, 568), scale: 3);

    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  });
}
