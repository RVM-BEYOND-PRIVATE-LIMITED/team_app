// team_app #156, build plan step 13: the splash in rvm-ds@1. The flat shell,
// the rvm logo (vector, no image) and "Team RVM" in the kit's h2; no
// spinner (README "Motion"). It stands still (#156 review): the logo is at
// full colour from the first frame, so it never blinks out after the phone's
// launch screen, and nothing moves. It fits a 320 x 568 phone at text x3 in
// both themes, with the keyboard up.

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
import 'package:rvm_team_app/widgets/team_kit.dart';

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
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child!,
    ),
    home: const SplashScreen(),
  ));
}

/// The opacity [finder] is drawn at: every fade above it.
double _opacity(WidgetTester tester, Finder finder) {
  var opacity = 1.0;
  for (final widget in tester.widgetList(find.ancestor(
      of: finder,
      matching: find.byWidgetPredicate((w) =>
          w is FadeTransition || w is Opacity || w is AnimatedOpacity)))) {
    opacity *= switch (widget) {
      FadeTransition(:final opacity) => opacity.value,
      Opacity(:final opacity) => opacity,
      AnimatedOpacity(:final opacity) => opacity,
      _ => 1.0,
    };
  }
  return opacity;
}

double _logo(WidgetTester tester) => _opacity(tester, find.byType(RvmLogo));
double _title(WidgetTester tester) => _opacity(tester, find.text('Team RVM'));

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

  testWidgets(
      'the first frame: logo and title at full colour, in place; nothing '
      'moves', (tester) async {
    // Reduce motion off: the phone's own launch screen hands over to this
    // frame, so the logo must already be there (no blink, README "Logo":
    // never faded).
    await _pump(tester);
    expect(_logo(tester), 1);
    expect(_title(tester), 1);
    final logo = tester.getRect(find.byType(RvmLogo));
    final title = tester.getRect(find.text('Team RVM'));
    expect(tester.hasRunningAnimations, isFalse);

    // Over the session probe's time nothing changes.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(_logo(tester), 1);
      expect(_title(tester), 1);
      expect(tester.getRect(find.byType(RvmLogo)), logo);
      expect(tester.getRect(find.text('Team RVM')), title);
    }
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduce motion: the same still screen', (tester) async {
    await _pump(tester, reduced: true);
    expect(_logo(tester), 1);
    expect(_title(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    testWidgets('$name: the logo orange and the h2 title read on the shell',
        (tester) async {
      await _pump(tester, dark: dark);
      final logo = tester.widget<RvmLogo>(find.byType(RvmLogo));
      // The logo takes the palette's orange (no colour of its own).
      expect(logo.color, isNull);
      expect(p.primary, RvmBrand.logo);
      expect(contrast(p.primary, p.shell), greaterThan(7));
      // team.splash design.html: `<h2 class="h2">Team RVM</h2>`, tokens
      // h2 22/26 600 (textTheme.headlineSmall), in on-shell.
      final style = tester
          .widget<RichText>(find.descendant(
              of: find.text('Team RVM'), matching: find.byType(RichText)))
          .text
          .style!;
      final h2 = RvmType.h2;
      expect(style.fontSize, h2.fontSize);
      expect(style.height, h2.height);
      expect(style.fontWeight, h2.fontWeight);
      expect(style.letterSpacing, h2.letterSpacing);
      expect(style.fontFamily, h2.fontFamily);
      expectReads(tester, find.text('Team RVM'),
          roles: [p.onShell], background: p.shell, min: 4.5);
    });

    testWidgets('$name: 320 x 568, text x3, keyboard up: no overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(tester, dark: dark);
      expect(tester.takeException(), isNull);
      final screen = tester.getRect(find.byType(SplashScreen));
      for (final f in [find.byType(RvmLogo), find.text('Team RVM')]) {
        final r = tester.getRect(f);
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight),
            isTrue,
            reason: '$f inside the screen');
      }
      // Centred on the screen, with its clear space to the title and to
      // the screen's sides.
      final logo = tester.getRect(find.byType(RvmLogo));
      expect(logo.center.dx, closeTo(screen.center.dx, 0.5));
      expect(logo.left - screen.left, greaterThanOrEqualTo(logo.height));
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
    // The screen after it asks for its own: status_bar_issue156_test.
  });

  group('sign-in', () {
    Future<void> pumpLogin(WidgetTester tester, {required bool dark}) async {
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
    }

    final title = find.text('Sign in to Team RVM');

    /// README "Logo": clear space the height of the "r" (the logo's
    /// height) on every side: to the card's top and sides, and to the
    /// title below it.
    void expectClearSpaceAllRound(WidgetTester tester) {
      final logo = tester.getRect(find.byType(RvmLogo));
      final card = tester.getRect(find.byType(TeamCard));
      final space = logo.height;
      expect(logo.top - card.top, greaterThanOrEqualTo(space), reason: 'top');
      expect(logo.left - card.left, greaterThanOrEqualTo(space),
          reason: 'left');
      expect(card.right - logo.right, greaterThanOrEqualTo(space),
          reason: 'right');
      _expectClearSpaceAbove(tester, title);
    }

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the vector logo, centred, with its clear space',
          (tester) async {
        await pumpLogin(tester, dark: dark);
        expect(find.byType(Image), findsNothing);
        final logo = tester.widget<RvmLogo>(find.byType(RvmLogo));
        expect(logo.width, RvmLogo.splash);
        expect(logo.color, isNull, reason: 'the palette orange');
        // Its own size in the form's stretched column, centred there.
        final rect = tester.getRect(find.byType(RvmLogo));
        expect(rect.width, RvmLogo.splash);
        expect(rect.center.dx, closeTo(tester.getRect(title).center.dx, 0.5));
        expectClearSpaceAllRound(tester);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568, text x3, keyboard up: it scrolls',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpLogin(tester, dark: dark);
        expect(tester.takeException(), isNull);
        expectClearSpaceAllRound(tester);

        // The keyboard takes 300 of the 568.
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pump();
        expect(tester.takeException(), isNull);

        // The logo, the title and the sign-in button are in the form's
        // scrollable, and each scrolls into what the keyboard leaves (at
        // x3 the test font's title is taller than that, so its top does).
        final scroll = find.byType(SingleChildScrollView);
        expect(scroll, findsOneWidget);
        final viewport = tester.getRect(scroll);
        expect(viewport.bottom, lessThanOrEqualTo(568 - 300));
        for (final f in [
          find.byType(RvmLogo),
          title,
          find.widgetWithText(FilledButton, 'Sign in'),
        ]) {
          expect(find.descendant(of: scroll, matching: f), findsOneWidget,
              reason: '$f in the scrollable');
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          final r = tester.getRect(f);
          expect(r.top, inInclusiveRange(viewport.top - 0.5, viewport.bottom),
              reason: '$f top in view');
          expect(r.left, greaterThanOrEqualTo(0), reason: '$f left');
          expect(r.right, lessThanOrEqualTo(320), reason: '$f right');
        }
        // The logo is short enough to show whole.
        await tester.ensureVisible(find.byType(RvmLogo));
        await tester.pumpAndSettle();
        final logo = tester.getRect(find.byType(RvmLogo));
        expect(logo.top, greaterThanOrEqualTo(viewport.top - 0.5));
        expect(logo.bottom, lessThanOrEqualTo(viewport.bottom + 0.5));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
