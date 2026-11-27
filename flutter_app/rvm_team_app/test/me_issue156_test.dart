// team_app #156, build plan step 21: the Me tab as a template pass (kit
// team.me, 7 controls): the kit's look and order, the real strings, data
// and handlers. Appearance (the dark mode switch) stays on Me: kit
// question Q5.
//
// What these pin:
// - the tab's shell header (the name, Refresh); the person on the white
//   work area (the avatar, the name as the h2, the role pill in upper case,
//   the email and phone); Appearance while the theme is open, opening its
//   sheet; each section's title as the h3 (upper case, as the role tests
//   pin it) over its pages as rows in one card, a row opening its page;
//   Sign out as the crimson outline pill, sending the sign-out; the build
//   line; no fade;
// - an attendance-only sign-in: ATTENDANCE, the HR record's designation
//   and its code line;
// - 320 x 568 at text x3, light and dark: no exception, Sign out and the
//   build line reachable, Sign out 48 high.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/me/appearance_sheet.dart';
import 'package:rvm_team_app/features/me/me_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/theme/theme_cubit.dart';
import 'package:rvm_team_app/theme/theme_preference.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockCapabilitiesBloc
    extends MockBloc<LoadEvent, LoadState<EssCapabilities>>
    implements CapabilitiesBloc {}

class _MockThemeCubit extends MockCubit<ThemeState> implements ThemeCubit {}

const _profile = TeamProfile(
  id: 'u1',
  username: 'Test Admin',
  role: 'admin',
  email: 'test.admin@example.test',
  phoneNumber: '98XXXXXX10',
);

void main() {
  late _MockTeamAuthBloc auth;
  late _MockCapabilitiesBloc caps;
  late List<String> pushed;

  setUpAll(() => registerFallbackValue(const TeamSignedOut()));

  setUp(() async {
    await getIt.reset();
    getIt.registerFactory<MeBloc>(
        () => LoadBloc<TeamProfile>(() async => _profile));
    auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.admin),
    ));
    caps = _MockCapabilitiesBloc();
    when(() => caps.state).thenReturn(const LoadState<EssCapabilities>());
    pushed = [];
  });
  tearDown(() => getIt.reset());

  /// Me under a router; opening Account & security is recorded.
  Future<void> pumpMe(WidgetTester tester,
      {bool dark = false, ThemeCubit? theme}) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const MeScreen()),
      GoRoute(
          path: '/account/security',
          builder: (_, state) {
            pushed.add(state.uri.toString());
            return const Scaffold(body: Text('elsewhere'));
          }),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<TeamAuthBloc>.value(value: auth),
        BlocProvider<CapabilitiesBloc>.value(value: caps),
        if (theme != null) BlocProvider<ThemeCubit>.value(value: theme),
      ],
      child: MaterialApp.router(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        routerConfig: router,
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  _MockThemeCubit openTheme() {
    final cubit = _MockThemeCubit();
    when(() => cubit.state).thenReturn(
        const ThemeState(open: true, loaded: true, choice: ThemeChoice.dark));
    return cubit;
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  final signOut = find.widgetWithText(TeamDangerOutlineButton, 'Sign out');

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the person, Appearance, the sections, Sign out',
        (tester) async {
      // A tall phone, so every section is built at once.
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpMe(tester, dark: dark, theme: openTheme());
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      expect(find.byTooltip('Refresh'), findsWidgets);
      // The person: the name as the h2 (and the header's title), the role
      // in upper case, the email and phone in the muted line.
      expect(find.text('Test Admin'), findsNWidgets(2));
      final nameText = tester.widget<Text>(find.descendant(
          of: find.byType(ListView), matching: find.text('Test Admin')));
      expect(nameText.style, RvmType.h2.copyWith(color: p.text));
      expect(find.widgetWithText(TeamPill, 'ADMIN'), findsOneWidget);
      expectReads(tester, find.text('test.admin@example.test'),
          roles: [p.textMuted], background: p.bg, min: 4.5);
      expect(find.text('98XXXXXX10'), findsOneWidget);
      expect(find.byType(TeamAvatar), findsOneWidget);

      // Appearance first (kit Q5: it stays on Me), then the sections.
      final appearance = find.widgetWithText(TeamListRow, 'Appearance');
      expect(appearance, findsOneWidget);
      expect(find.text('APPEARANCE'), findsOneWidget);
      expect(tester.getRect(find.text('ACCOUNT')).top,
          greaterThan(tester.getRect(appearance).top));
      // Section titles are the kit's h3.
      expect(tester.widget<Text>(find.text('ACCOUNT')).style,
          RvmType.h3.copyWith(color: p.text));
      // Rows in cards.
      expect(find.widgetWithText(TeamListRow, 'Account & security'),
          findsOneWidget);
      // No fade on Me.
      expect(find.byType(TeamFadeButton), findsNothing);

      await reach(tester, find.textContaining('Team RVM v'));
      expect(signOut, findsOneWidget);
      expect(
          tester.getRect(signOut).bottom,
          lessThanOrEqualTo(
              tester.getRect(find.textContaining('Team RVM v')).top));
      expectReads(tester, find.textContaining('Team RVM v'),
          roles: [p.textMuted], background: p.bg, min: 4.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568, text x3: Sign out and the build line',
        (tester) async {
      smallPhone(tester);
      await pumpMe(tester, dark: dark, theme: openTheme());
      expect(tester.takeException(), isNull);
      await reach(tester, signOut);
      expect(tester.getSize(signOut).height, greaterThanOrEqualTo(48));
      await reach(tester, find.textContaining('Team RVM v'));
    });
  }

  testWidgets('Appearance is not shown while the theme is not open',
      (tester) async {
    await pumpMe(tester);
    expect(find.text('Appearance'), findsNothing);
    expect(find.text('APPEARANCE'), findsNothing);
  });

  testWidgets('Appearance opens its sheet', (tester) async {
    await pumpMe(tester, theme: openTheme());
    await tester.tap(find.widgetWithText(TeamListRow, 'Appearance'));
    await tester.pumpAndSettle();
    expect(find.byType(AppearanceSheet), findsOneWidget);
  });

  testWidgets('a row opens its page', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpMe(tester);
    await tester.tap(find.text('Account & security'));
    await tester.pumpAndSettle();
    expect(pushed, ['/account/security']);
  });

  testWidgets('Sign out asks first, then sends the sign-out', (tester) async {
    await pumpMe(tester);
    await tester.scrollUntilVisible(signOut, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(
        find.descendant(of: signOut, matching: find.byType(OutlinedButton)));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Sign out?'), findsOneWidget);
    verifyNever(() => auth.add(any(that: isA<TeamSignedOut>())));

    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Sign out')));
    await tester.pumpAndSettle();
    verify(() => auth.add(any(that: isA<TeamSignedOut>()))).called(1);
  });

  testWidgets('Cancel keeps the user signed in', (tester) async {
    await pumpMe(tester);
    await tester.scrollUntilVisible(signOut, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(
        find.descendant(of: signOut, matching: find.byType(OutlinedButton)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    verifyNever(() => auth.add(any(that: isA<TeamSignedOut>())));
  });

  testWidgets('attendance only: ATTENDANCE, the HR record\'s lines',
      (tester) async {
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity:
          StaffIdentity(userId: 'u1', role: AppRole.admin, attendance: true),
      attendanceName: 'Test Person',
    ));
    getIt.registerFactory<LoadBloc<EssMe>>(
        () => LoadBloc<EssMe>(() async => const EssMe(
              employee: EssEmployee(
                id: 'e1',
                fullName: 'Test Person',
                employeeCode: 'RVM/T/01',
                designation: 'Test Designation',
                employmentStatus: 'active',
              ),
              login: EssLogin(kind: 'attendance'),
            )));
    await pumpMe(tester);
    expect(find.widgetWithText(TeamPill, 'ATTENDANCE'), findsOneWidget);
    expect(find.text('Test Designation'), findsOneWidget);
    expect(find.text('RVM/T/01'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
