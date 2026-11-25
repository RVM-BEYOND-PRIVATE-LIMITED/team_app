// team_app #156, build plan step 13: the splash in rvm-ds@1. The flat shell,
// the rvm logo (vector, no image) and "Team RVM"; no spinner (README
// "Motion"): the logo fades in, the title follows, then the logo breathes on
// the skeleton pulse's rhythm while the session probe runs. Reduce motion
// and an out-of-view TickerMode stop it all; it fits a 320 x 568 phone at
// text x3 in both themes, with the keyboard up.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/features/auth/login_screen.dart';
import 'package:rvm_team_app/features/auth/splash_screen.dart';
import 'package:rvm_team_app/widgets/team_skeleton.dart';

import 'support/on_shell.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

/// The logo's clear space (README "Logo"): its own height, at least, to the
/// title below it.
void _expectClearSpaceAbove(WidgetTester tester, Finder title) {
  final logo = tester.getRect(find.byType(RvmLogo));
  expect(tester.getRect(title).top - logo.bottom,
      greaterThanOrEqualTo(logo.height));
}

Future<void> _pump(
  WidgetTester tester, {
  bool dark = false,
  bool reduced = false,
  Widget Function(Widget splash)? wrap,
}) async {
  const splash = SplashScreen();
  await tester.pumpWidget(MaterialApp(
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child!,
    ),
    home: wrap?.call(splash) ?? splash,
  ));
}

/// The opacity [finder] is drawn at: every FadeTransition above it.
double _opacity(WidgetTester tester, Finder finder) {
  var opacity = 1.0;
  for (final fade in tester.widgetList<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)))) {
    opacity *= fade.opacity.value;
  }
  return opacity;
}

double _logo(WidgetTester tester) => _opacity(tester, find.byType(RvmLogo));
double _title(WidgetTester tester) => _opacity(tester, find.text('Team RVM'));

/// How far below its place the title is drawn.
double _titleDrop(WidgetTester tester) => tester
    .widget<Transform>(find
        .ancestor(of: find.text('Team RVM'), matching: find.byType(Transform))
        .first)
    .transform
    .getTranslation()
    .y;

void main() {
  testWidgets('the logo is the vector RvmLogo; no spinner, no image',
      (tester) async {
    await _pump(tester);
    expect(find.byType(RvmLogo), findsOneWidget);
    expect(tester.widget<RvmLogo>(find.byType(RvmLogo)).width, RvmLogo.splash);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Team RVM'), findsOneWidget);
  });

  testWidgets('the entrance: the logo in 320 ms, the title 120 ms later',
      (tester) async {
    await _pump(tester);
    expect(_logo(tester), 0);
    expect(_title(tester), 0);
    expect(_titleDrop(tester), SplashScreen.titleRise);

    // 120 ms: the logo is well on its way (the kit easing is quick to
    // start); the title has not begun.
    await tester.pump(RvmMotion.fast);
    expect(_logo(tester), inExclusiveRange(0.5, 1));
    expect(_title(tester), 0);

    await tester.pump(const Duration(milliseconds: 100));
    expect(_title(tester), inExclusiveRange(0, 1));
    expect(_titleDrop(tester), inExclusiveRange(0, SplashScreen.titleRise));

    // 320 ms: both in, the title in its place.
    await tester.pump(const Duration(milliseconds: 100));
    expect(_logo(tester), 1);
    expect(_title(tester), 1);
    expect(_titleDrop(tester), 0);
  });

  testWidgets('then the logo breathes on the skeleton rhythm; the title not',
      (tester) async {
    await _pump(tester);
    await tester.pump(RvmMotion.slow);
    expect(_logo(tester), 1);
    // The entrance is done on the first frame past its 320 ms (an
    // AnimationController completes once its time is over), and the breath
    // starts there.
    await tester.pump(const Duration(milliseconds: 1));
    expect(_logo(tester), 1);

    // Half a breath down to the dim, half a breath back.
    final half = TeamSkeletonPulse.period ~/ 2;
    await tester.pump(half);
    expect(_logo(tester), closeTo(SplashScreen.breathDim, 1e-6));
    expect(_title(tester), 1);
    await tester.pump(half);
    expect(_logo(tester), closeTo(1, 1e-6));

    // It keeps breathing while the probe runs, never below the dim.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(_logo(tester), inInclusiveRange(SplashScreen.breathDim, 1));
      expect(_title(tester), 1);
    }
    expect(tester.hasRunningAnimations, isTrue);
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    testWidgets('$name: the logo reads on the shell at the bottom of a breath',
        (tester) async {
      await _pump(tester, dark: dark);
      final logo = tester.widget<RvmLogo>(find.byType(RvmLogo));
      // The logo takes the palette's orange (no colour of its own).
      expect(logo.color, isNull);
      expect(p.primary, RvmBrand.logo);
      final dimmest =
          over(p.primary.withValues(alpha: SplashScreen.breathDim), p.shell);
      expect(contrast(p.primary, p.shell), greaterThan(7));
      expect(contrast(dimmest, p.shell), greaterThanOrEqualTo(3),
          reason: 'WCAG 1.4.11: a graphic reads at 3:1');
    });

    testWidgets('$name: 320 x 568, text x3, keyboard up: no overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(tester, dark: dark);
      await tester.pump(RvmMotion.slow);
      expect(tester.takeException(), isNull);
      final screen = tester.getRect(find.byType(SplashScreen));
      for (final f in [find.byType(RvmLogo), find.text('Team RVM')]) {
        final r = tester.getRect(f);
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight),
            isTrue,
            reason: '$f inside the screen');
      }
      // Centred on the screen, like the phone's launch screen before it,
      // with its clear space to the title.
      final logo = tester.getRect(find.byType(RvmLogo));
      expect(logo.center.dx, closeTo(screen.center.dx, 0.5));
      _expectClearSpaceAbove(tester, find.text('Team RVM'));

      // A keyboard (from the screen before) leaves 268 px: it scrolls rather
      // than overflow.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the status bar draws light icons over the shell',
      (tester) async {
    await _pump(tester);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find
        .ancestor(
            of: find.byType(Scaffold),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>))
        .first);
    expect(region.value.statusBarIconBrightness, Brightness.light);
    expect(region.value.statusBarBrightness, Brightness.dark);
    expect(region.value.statusBarColor, Colors.transparent);
  });

  testWidgets('reduce motion: logo and title at full at once, no frames',
      (tester) async {
    await _pump(tester, reduced: true);
    expect(_logo(tester), 1);
    expect(_title(tester), 1);
    expect(_titleDrop(tester), 0);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pump(TeamSkeletonPulse.period);
    expect(_logo(tester), 1);
  });

  testWidgets('out of view (TickerMode off): no frames', (tester) async {
    await _pump(tester,
        wrap: (splash) => TickerMode(enabled: false, child: splash));
    expect(tester.hasRunningAnimations, isFalse);
  });
  group('sign-in', () {
    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: the vector logo, centred, with its '
          'clear space', (tester) async {
        final auth = _MockTeamAuthBloc();
        final connectivity = _MockConnectivityBloc();
        when(() => connectivity.state)
            .thenReturn(const ConnectivityState(online: true));
        when(() => auth.state).thenReturn(
            const TeamAuthState(status: TeamAuthStatus.unauthenticated));
        await tester.pumpWidget(MultiBlocProvider(
          providers: [
            BlocProvider<TeamAuthBloc>.value(value: auth),
            BlocProvider<ConnectivityBloc>.value(value: connectivity),
          ],
          child: MaterialApp(
              theme: dark ? RvmTheme.dark() : RvmTheme.light(),
              home: const LoginScreen()),
        ));
        await tester.pump();
        expect(find.byType(Image), findsNothing);
        final logo = tester.widget<RvmLogo>(find.byType(RvmLogo));
        expect(logo.width, RvmLogo.splash);
        expect(logo.color, isNull, reason: 'the palette orange');
        // Its own size in the form's stretched column, centred there.
        final rect = tester.getRect(find.byType(RvmLogo));
        expect(rect.width, RvmLogo.splash);
        final title = find.text('Sign in to Team RVM');
        expect(rect.center.dx, closeTo(tester.getRect(title).center.dx, 0.5));
        _expectClearSpaceAbove(tester, title);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
