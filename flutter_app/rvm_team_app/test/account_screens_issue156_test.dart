// team_app #156, build plan steps 22: the P2 account screens as template
// passes (kit team.account_security, team.security_events and
// team.sessions): the kit's look and order, the real strings, data and
// handlers.
//
// What these pin:
// - Account & security: the dark app bar, the sign-in details as rows in
//   one card (Verified is the good-news pill, Unverified offers the
//   outline pill), the security rows in one card, Two-factor as a switch
//   row, no fade on the portal screen; the attendance-only card keeps its
//   real fields and its one fade (Update password);
// - Security activity: the events as rows in one card, the server's
//   underscores shown as spaces, the IP and date as the second line, no
//   action;
// - Signed-in devices: one card per device with the good-news "Current"
//   pill, the others with the crimson outline Sign out that ends only that
//   sign-in; Refresh in the app bar;
// - each at 320 x 568 at text x3 (account also with the keyboard up), light
//   and dark: no exception and the last control reachable.

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/me/account_security_screen.dart';
import 'package:rvm_team_app/features/me/bloc/sessions_bloc.dart';
import 'package:rvm_team_app/features/me/security_events_screen.dart';
import 'package:rvm_team_app/features/me/sessions_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockTeamAuthBloc extends Mock implements TeamAuthBloc {}

class _MockEssRepository extends Mock implements EssRepository {}

const _profile = TeamProfile(
  id: 'u1',
  username: 'Rishi Ojha',
  role: 'faculty',
  email: 'rishi@example.test',
  emailVerified: true,
  phoneNumber: '98XXXXXX10',
);

const _account = EssAccount(
  loginKind: 'attendance',
  username: 'RVM/0217',
  email: 'mohit@rvmcad.org',
  emailVerified: true,
  phoneNumber: '9876500020',
  canChangeEmail: false,
  canChangePhone: false,
  canChangePassword: true,
  canUseTwoFactor: false,
  note: 'Ask HR to change your email or phone number. You can change your '
      'password here.',
);

const _events = [
  SecurityEvent(
      id: 'e1', event: 'password_changed', ip: '10.0.0.7', createdAt: null),
  SecurityEvent(id: 'e2', event: 'signed_in'),
];

final _sessions = [
  const TeamSession(id: 's1', deviceLabel: 'Pixel 8', current: true),
  TeamSession(
      id: 's2',
      deviceLabel: 'Old Android',
      current: false,
      lastUsedAt: DateTime(2026, 11, 20, 9, 30)),
  TeamSession(
      id: 's3',
      deviceLabel: 'Office iPad',
      current: false,
      expiresAt: DateTime(2026, 12, 1)),
];

void main() {
  setUp(() => getIt.reset());
  tearDown(() => getIt.reset());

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

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  Widget app(Widget home, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: home,
      );

  _MockTeamAuthBloc auth({required bool attendance}) {
    final bloc = _MockTeamAuthBloc();
    when(() => bloc.state).thenReturn(TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(
          userId: 'u1', role: AppRole.faculty, attendance: attendance),
    ));
    when(() => bloc.stream)
        .thenAnswer((_) => const Stream<TeamAuthState>.empty());
    return bloc;
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: account rows, the portal has no fade', (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      getIt.registerFactory<MeBloc>(
          () => LoadBloc<TeamProfile>(() async => _profile));
      final authBloc = auth(attendance: false);
      await tester.pumpWidget(
          BlocProvider<TeamAuthBloc>.value(value: authBloc, child: app(const AccountSecurityScreen(), dark: dark)));
      await tester.pumpAndSettle();

      expect(find.text('Sign-in details'), findsOneWidget);
      expect(find.text('Security Center'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Change photo'), findsOneWidget);
      expect(
          find.widgetWithText(TeamListRow, 'Change password'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Change email'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Change phone number'),
          findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Two-factor sign-in'),
          findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
      expect(find.widgetWithText(TeamPill, 'Verified'), findsOneWidget);
      // No main action on the portal screen: no fade.
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568, text x3 with the keyboard: reach the note',
        (tester) async {
      smallPhone(tester, keyboard: true);
      getIt.registerFactory<MeBloc>(
          () => LoadBloc<TeamProfile>(() async => _profile));
      final authBloc = auth(attendance: false);
      await tester.pumpWidget(
          BlocProvider<TeamAuthBloc>.value(value: authBloc, child: app(const AccountSecurityScreen(), dark: dark)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.textContaining('Attendance-only logins'));
    });
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the attendance card keeps its fields and one fade',
        (tester) async {
      getIt.registerFactory<LoadBloc<EssAccount>>(
          () => LoadBloc<EssAccount>(() async => _account));
      final authBloc = auth(attendance: true);
      await tester.pumpWidget(
          BlocProvider<TeamAuthBloc>.value(value: authBloc, child: app(const AccountSecurityScreen(), dark: dark)));
      await tester.pumpAndSettle();

      expect(find.text('RVM/0217'), findsOneWidget);
      expect(find.text('Employee code'), findsOneWidget);
      expect(find.text('mohit@rvmcad.org'), findsOneWidget);
      expect(find.text('Current password'), findsOneWidget);
      expect(find.text('Update password'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Update password'),
          findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.text('Two-factor sign-in'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: attendance at 320 x 568, text x3 with the keyboard',
        (tester) async {
      smallPhone(tester, keyboard: true);
      getIt.registerFactory<LoadBloc<EssAccount>>(
          () => LoadBloc<EssAccount>(() async => _account));
      final authBloc = auth(attendance: true);
      await tester.pumpWidget(
          BlocProvider<TeamAuthBloc>.value(value: authBloc, child: app(const AccountSecurityScreen(), dark: dark)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.textContaining('Changing your password'));
    });
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: security activity rows', (tester) async {
      getIt.registerFactory<SecurityEventsBloc>(() =>
          LoadBloc<List<SecurityEvent>>(() async => _events,
              isEmpty: (l) => l.isEmpty));
      await tester.pumpWidget(app(const SecurityEventsScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Security activity'), findsOneWidget);
      expect(find.text('password changed'), findsOneWidget);
      expect(find.text('signed in'), findsOneWidget);
      expect(find.text('10.0.0.7'), findsOneWidget);
      expect(find.byType(TeamListCard), findsOneWidget);
      expect(find.byType(TeamListRow), findsNWidgets(2));
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: security activity at 320 x 568, text x3',
        (tester) async {
      smallPhone(tester);
      final many = [
        for (var i = 0; i < 12; i++)
          SecurityEvent(id: 'e$i', event: 'signed_in_from_a_new_phone'),
      ];
      getIt.registerFactory<SecurityEventsBloc>(() =>
          LoadBloc<List<SecurityEvent>>(() async => many,
              isEmpty: (l) => l.isEmpty));
      await tester.pumpWidget(app(const SecurityEventsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('signed in from a new phone').last);
    });
  }

  testWidgets('the sessions: Current, then one Sign out that ends only it',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    when(() => repo.sessions()).thenAnswer((_) async => _sessions);
    when(() => repo.endSession(any())).thenAnswer((_) async {});
    getIt.registerFactory<SessionsBloc>(() => SessionsBloc(repo));
    await tester.pumpWidget(app(const SessionsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Signed-in devices'), findsOneWidget);
    expect(find.text('Pixel 8'), findsOneWidget);
    expect(find.text('This phone'), findsOneWidget);
    expect(find.text('Old Android'), findsOneWidget);
    expect(find.text('Office iPad'), findsOneWidget);
    expect(find.widgetWithText(TeamPill, 'Current'), findsOneWidget);
    final signOuts = find.widgetWithText(TeamDangerOutlineButton, 'Sign out');
    expect(signOuts, findsNWidgets(2));
    expect(find.byTooltip('Refresh'), findsOneWidget);

    await tester.tap(
        find.descendant(of: signOuts.first, matching: find.byType(OutlinedButton)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    verify(() => repo.endSession('s2')).called(1);
    verifyNever(() => repo.endSession('s1'));
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: sessions at 320 x 568, text x3', (tester) async {
      smallPhone(tester);
      final repo = _MockEssRepository();
      when(() => repo.sessions()).thenAnswer((_) async => _sessions);
      getIt.registerFactory<SessionsBloc>(() => SessionsBloc(repo));
      await tester.pumpWidget(app(const SessionsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final signOut =
          find.widgetWithText(TeamDangerOutlineButton, 'Sign out').first;
      await reach(tester, signOut);
      expect(tester.getSize(signOut).height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets('no kept sign-ins shows the empty state', (tester) async {
    final repo = _MockEssRepository();
    when(() => repo.sessions()).thenAnswer((_) async => const []);
    getIt.registerFactory<SessionsBloc>(() => SessionsBloc(repo));
    await tester.pumpWidget(app(const SessionsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('No kept sign-ins.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
