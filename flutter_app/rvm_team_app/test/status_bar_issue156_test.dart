// team_app #156 review of step 13: the status bar after the splash. The
// splash asks for light icons over the shell; Flutter keeps the last style it
// sent while no screen asks for another (rendering/view.dart
// `_updateSystemChrome` returns early when it finds no region), so every
// screen that can follow the splash without an app bar or a shell header
// must ask for its own: dark icons on the light work area, light icons on
// the dark one. (Sign-in has the shell app bar since its template pass,
// plan step 20, so it gets the shell's light icons from the app bar.) These tests read the style the phone is actually sent
// (SystemChrome.latestStyle), from the real router.

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/auth/login_screen.dart';
import 'package:rvm_team_app/features/auth/splash_screen.dart';
import 'package:rvm_team_app/features/startup/version_gate.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/router/app_router.dart';
import 'package:rvm_team_app/widgets/blocked_state.dart';
import 'package:rvm_team_app/widgets/team_status_bar.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

class _MockEssRepository extends Mock implements EssRepository {}

const _unknown = TeamAuthState();
const _signedOut = TeamAuthState(status: TeamAuthStatus.unauthenticated);
const _signedIn = TeamAuthState(
  status: TeamAuthStatus.authenticated,
  identity: StaffIdentity(userId: 'u-test', role: AppRole.admin),
);

/// The style the phone was last sent.
SystemUiOverlayStyle _sent() => SystemChrome.latestStyle!;

/// Light icons over the shell (the splash, the headers, the offline bar).
void _expectShellIcons() {
  expect(_sent().statusBarIconBrightness, Brightness.light);
  expect(_sent().statusBarBrightness, Brightness.dark, reason: 'iOS');
  expect(_sent().statusBarColor, Colors.transparent);
}

/// The icons over the work area of a [dark] or light theme.
void _expectWorkAreaIcons({required bool dark}) {
  expect(_sent().statusBarIconBrightness,
      dark ? Brightness.light : Brightness.dark);
  expect(_sent().statusBarBrightness, dark ? Brightness.dark : Brightness.light,
      reason: 'iOS');
  expect(_sent().statusBarColor, Colors.transparent);
  // The navigation bar as every other screen leaves it.
  expect(_sent().systemNavigationBarColor, const Color(0xFF000000));
  expect(_sent().systemNavigationBarIconBrightness, Brightness.light);
}

void main() {
  late _MockTeamAuthBloc auth;
  late _MockConnectivityBloc connectivity;
  late _MockEssRepository ess;

  setUp(() async {
    await getIt.reset();
    auth = _MockTeamAuthBloc();
    connectivity = _MockConnectivityBloc();
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    when(() => auth.state).thenReturn(_unknown);
    ess = _MockEssRepository();
    // /home stays on its access check unless a test answers it.
    when(() => ess.capabilitiesSafe()).thenAnswer(
        (_) => Completer<({EssCapabilities? data, Failure? failure})>().future);
    getIt
      ..registerSingleton<EssRepository>(ess)
      ..registerFactory<CapabilitiesBloc>(
          () => CapabilitiesBloc(() async => throw const UnknownFailure()));
  });
  tearDown(getIt.reset);

  /// The app's router on a phone with a 24 px status bar, starting on the
  /// splash.
  Future<GoRouter> pumpApp(WidgetTester tester, {required bool dark}) async {
    tester.view.padding = const FakeViewPadding(top: 72);
    addTearDown(tester.view.reset);
    final router = createRouter(auth);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<TeamAuthBloc>.value(value: auth),
        BlocProvider<ConnectivityBloc>.value(value: connectivity),
      ],
      child: MaterialApp.router(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        routerConfig: router,
      ),
    ));
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    _expectShellIcons();
    return router;
  }

  /// The session probe answered [state]: the router moves on.
  Future<void> answer(
      WidgetTester tester, GoRouter router, TeamAuthState state) async {
    when(() => auth.state).thenReturn(state);
    router.refresh();
    await tester.pump();
    // Past the 200 ms page change.
    await tester.pump(const Duration(seconds: 1));
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    // Since its template pass (plan step 20) sign-in has the shell app bar
    // with the logo (kit team.login), so its status bar is the shell's.
    testWidgets('$name: splash, then sign-in: the shell app bar\'s status bar',
        (tester) async {
      final router = await pumpApp(tester, dark: dark);
      await answer(tester, router, _signedOut);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.byType(AppBar), findsOneWidget);
      _expectShellIcons();
    });

    testWidgets('$name: splash, then the shell checking access',
        (tester) async {
      final router = await pumpApp(tester, dark: dark);
      await answer(tester, router, _signedIn);
      expect(find.text('Checking your access…'), findsOneWidget);
      _expectWorkAreaIcons(dark: dark);
    });
  }

  testWidgets('offline on sign-in: the shell bar keeps its light icons',
      (tester) async {
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: false));
    final router = await pumpApp(tester, dark: false);
    await answer(tester, router, _signedOut);
    expect(find.text('No internet connection'), findsOneWidget);
    _expectShellIcons();
  });

  testWidgets('splash, then the access error', (tester) async {
    when(() => ess.capabilitiesSafe()).thenAnswer(
        (_) async => (data: null, failure: const UnknownFailure('Refused')));
    final router = await pumpApp(tester, dark: false);
    await answer(tester, router, _signedIn);
    expect(find.text('Team RVM'), findsOneWidget);
    expect(find.byIcon(Icons.link_off_rounded), findsOneWidget);
    _expectWorkAreaIcons(dark: false);
  });

  testWidgets('the update-required screen over the whole app', (tester) async {
    when(() => auth.state).thenReturn(_signedIn);
    when(() => ess.health()).thenAnswer(
        (_) async => const EssHealth(ok: true, minAppVersion: '9.0.0'));
    tester.view.padding = const FakeViewPadding(top: 72);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
      value: auth,
      child: MaterialApp(
        theme: RvmTheme.light(),
        builder: (context, child) =>
            VersionGate(child: child ?? const SizedBox.shrink()),
        // A screen with the shell app bar: light icons until the gate shuts.
        home: Scaffold(appBar: AppBar(title: const Text('the app'))),
      ),
    ));
    expect(find.text('the app'), findsOneWidget);
    _expectShellIcons();
    await tester.pumpAndSettle();
    expect(find.byType(BlockedState), findsOneWidget);
    _expectWorkAreaIcons(dark: false);
  });

  test('the work-area style: dark icons on light, light icons on dark', () {
    final light = TeamWorkAreaStatusBar.styleFor(Brightness.light);
    expect(light.statusBarIconBrightness, Brightness.dark);
    expect(light.statusBarBrightness, Brightness.light);
    expect(light.statusBarColor, Colors.transparent);
    final dark = TeamWorkAreaStatusBar.styleFor(Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(dark.statusBarBrightness, Brightness.dark);
    expect(dark.statusBarColor, Colors.transparent);
  });
}
