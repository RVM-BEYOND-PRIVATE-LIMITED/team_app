// team_app #156, build plan step 20: sign-in and the reset (kit team.login,
// team.forgot_password; template passes: the kit's look and order, the real
// strings and handlers).
//
// - login: the shell app bar with the 60 px rvm logo, "Sign in to Team
//   RVM", the muted line, the two kit fields, Sign in as the one fade,
//   Forgot password? and Send me a sign-in code instead as text buttons,
//   "RVM Beyond Pvt Ltd" last;
// - login_message: the server's message as the crimson caption over the
//   fade;
// - forgot_code: "Reset password" with its back, the code step: the h2,
//   the server's note, the two fields, Change password (the fade) and
//   Start over side by side.

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/forgot_password_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/features/auth/forgot_password_screen.dart';
import 'package:rvm_team_app/features/auth/login_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

class _MockForgotBloc extends MockBloc<ForgotEvent, ForgotState>
    implements ForgotPasswordBloc {}

void main() {
  late _MockTeamAuthBloc auth;
  late _MockConnectivityBloc connectivity;

  setUp(() async {
    auth = _MockTeamAuthBloc();
    connectivity = _MockConnectivityBloc();
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    when(() => auth.state).thenReturn(
        const TeamAuthState(status: TeamAuthStatus.unauthenticated));
    final forgot = _MockForgotBloc();
    when(() => forgot.state).thenReturn(const ForgotState(
        codeSent: true,
        message: 'We sent a 6-digit code to r•••@rvm.in. It is valid for '
            '10 minutes.'));
    await getIt.reset();
    getIt.registerFactory<ForgotPasswordBloc>(() => forgot);
  });
  tearDown(() => getIt.reset());

  Widget wrap(Widget app) => MultiBlocProvider(
        providers: [
          BlocProvider<TeamAuthBloc>.value(value: auth),
          BlocProvider<ConnectivityBloc>.value(value: connectivity),
        ],
        child: app,
      );

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('login $theme', (tester) async {
      await expectScreenGolden(tester, 'login',
          screen: const LoginScreen(), dark: dark, wrap: wrap);
    });

    testWidgets('login_message $theme', (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
          status: TeamAuthStatus.unauthenticated,
          errorMessage: 'That password is not right. Try again.'));
      await expectScreenGolden(tester, 'login_message',
          screen: const LoginScreen(), dark: dark, wrap: wrap);
    });

    testWidgets('forgot_code $theme', (tester) async {
      await expectScreenGolden(tester, 'forgot_code',
          size: const Size(390, 700),
          screen: const ForgotPasswordScreen(),
          dark: dark,
          wrap: wrap);
    });
  }
}
