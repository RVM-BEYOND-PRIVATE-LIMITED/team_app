// team_app #156, build plan step 21: the Me tab (kit team.me, a template
// pass: the kit's look and order, the real strings and handlers).
//
// - me: the tab's shell header (the name, the logo, Refresh), the person
//   (initials, the name as the h2, the ADMIN pill, the email and phone),
//   Appearance (it stays on Me: kit Q5), the sections as h3 titles over
//   rows in cards, then Sign out as the crimson outline pill and the build
//   line, on a 320 x 1200 phone so the whole page shows.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/me/me_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/theme/theme_cubit.dart';
import 'package:rvm_team_app/theme/theme_preference.dart';

import 'screen_golden.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockCapabilitiesBloc
    extends MockBloc<LoadEvent, LoadState<EssCapabilities>>
    implements CapabilitiesBloc {}

class _MockThemeCubit extends MockCubit<ThemeState> implements ThemeCubit {}

void main() {
  setUp(() async {
    await getIt.reset();
    getIt.registerFactory<MeBloc>(
        () => LoadBloc<TeamProfile>(() async => const TeamProfile(
              id: 'u1',
              username: 'Test Person',
              role: 'admin',
              email: 'test.person@example.test',
              phoneNumber: '98XXXXXX10',
            )));
  });
  tearDown(() => getIt.reset());

  Widget wrap(Widget app) {
    final auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.admin),
    ));
    final caps = _MockCapabilitiesBloc();
    when(() => caps.state).thenReturn(const LoadState<EssCapabilities>());
    final theme = _MockThemeCubit();
    when(() => theme.state).thenReturn(const ThemeState(
        open: true, loaded: true, choice: ThemeChoice.system));
    return MultiBlocProvider(
      providers: [
        BlocProvider<TeamAuthBloc>.value(value: auth),
        BlocProvider<CapabilitiesBloc>.value(value: caps),
        BlocProvider<ThemeCubit>.value(value: theme),
      ],
      child: app,
    );
  }

  for (final dark in [false, true]) {
    testWidgets('me ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'me',
          size: const Size(320, 1200),
          screen: const MeScreen(),
          dark: dark,
          wrap: wrap);
    });
  }
}
