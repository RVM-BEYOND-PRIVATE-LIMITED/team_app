// team_app #156, build plan step 20: sign-in and the password reset as
// template passes (kit team.login, 12 controls; team.forgot_password, 6):
// the kit's look and order, the real strings, checks and handlers.
//
// What these pin:
// - Sign-in: the shell app bar with the rvm logo and no back; the form in
//   the kit's order (the h2, the muted line, the two kit fields with their
//   labels above 56 px boxes, Sign in as the one fade, Forgot password? and
//   Send me a sign-in code instead as text buttons, the company line last);
//   the checks before sending; the sign-in sent; the code request (and its
//   check); the password's show / hide; the server's message as a crimson
//   caption; busy; the two-step and attendance-code steps, each with its
//   own one fade and its text buttons, their events.
// - Reset: the app bar with its back; asking for a code (the check, the
//   request sent); the code step (the checks, the new password sent, Start
//   over), Change password and Start over side by side while they fit
//   their halves, stacked at large text; done back to sign-in.
// - Each step at 320 x 568 at text x3 with the keyboard up, light and
//   dark: no exception, its main action scrolls into what the keyboard
//   leaves, every button 48 high.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/forgot_password_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/features/auth/forgot_password_screen.dart';
import 'package:rvm_team_app/features/auth/login_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

class _MockForgotBloc extends MockBloc<ForgotEvent, ForgotState>
    implements ForgotPasswordBloc {}

const _signedOut = TeamAuthState(status: TeamAuthStatus.unauthenticated);

const _twoFactor = TeamAuthState(
  status: TeamAuthStatus.unauthenticated,
  twoFactor: TeamTwoFactorChallenge(challengeId: 'c1', sentTo: 'r***@rvm.in'),
);

const _attendance = TeamAuthState(
  status: TeamAuthStatus.unauthenticated,
  attendanceCode: AttendanceCodeSent(
      challengeId: 'a1', channel: 'SMS', sentTo: '98XXXXXX10'),
);

void main() {
  setUpAll(() {
    registerFallbackValue(const TeamSignedOut());
    registerFallbackValue(const ForgotReset());
  });

  late _MockTeamAuthBloc auth;
  late _MockConnectivityBloc connectivity;
  late _MockForgotBloc forgot;

  setUp(() async {
    auth = _MockTeamAuthBloc();
    connectivity = _MockConnectivityBloc();
    forgot = _MockForgotBloc();
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    when(() => auth.state).thenReturn(_signedOut);
    when(() => forgot.state).thenReturn(const ForgotState());
    await getIt.reset();
    getIt.registerFactory<ForgotPasswordBloc>(() => forgot);
  });
  tearDown(() => getIt.reset());

  /// Sign-in and the reset under a router, so Forgot password? and done
  /// really move. [location] is where it starts.
  Future<GoRouter> pumpApp(WidgetTester tester,
      {bool dark = false, String location = '/login'}) async {
    final router = GoRouter(initialLocation: location, routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: '/forgot', builder: (_, __) => const ForgotPasswordScreen()),
    ]);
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
    return router;
  }

  /// A 320 x 568 phone at text [scale].
  void smallPhone(WidgetTester tester, {double scale = 3}) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// The keyboard takes 300 of the 568: no exception, [main] scrolls into
  /// what it leaves, and every kit button is at least 48 high.
  Future<void> keyboardUp(WidgetTester tester, Finder main) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(main);
    await tester.pumpAndSettle();
    final r = tester.getRect(main);
    expect(r.top, greaterThanOrEqualTo(56), reason: 'under the app bar');
    expect(r.top, lessThan(568 - 300), reason: 'above the keyboard');
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(320));
    for (final e
        in find.byWidgetPredicate((w) => w is ButtonStyleButton).evaluate()) {
      final size = (e.renderObject! as RenderBox).size;
      expect(size.height, greaterThanOrEqualTo(48), reason: '${e.widget}');
    }
    expect(tester.takeException(), isNull);
  }

  /// [label]'s kit field: the label above the box (6 apart), the box 56.
  void expectKitField(WidgetTester tester, String label) {
    final field = find.widgetWithText(TeamField, label);
    expect(field, findsOneWidget, reason: label);
    final box = find.descendant(of: field, matching: find.byType(TextField));
    expect(tester.getSize(box).height, 56, reason: '$label box');
    expect(tester.getRect(find.text(label)).bottom + TeamField.labelGap,
        moreOrLessEquals(tester.getRect(box).top, epsilon: 0.5),
        reason: '$label above its box');
  }

  Finder fade(String label) => find.widgetWithText(TeamFadeButton, label);
  Finder text(String label) => find.widgetWithText(TeamTextButton, label);

  /// Taps the Material button inside a kit button (the press scale's
  /// transform is above it).
  Future<void> press(WidgetTester tester, Finder kit) =>
      tester.tap(find.descendant(
          of: kit,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));

  group('sign-in', () {
    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the shell app bar with the logo, then the kit order',
          (tester) async {
        await pumpApp(tester, dark: dark);
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        // The app bar: the shell, the 60 px logo, no back (a root).
        final bar = find.byType(AppBar);
        expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
            p.bg);
        expect(find.descendant(of: bar, matching: find.byType(RvmLogo)),
            findsOneWidget);
        expect(tester.widget<RvmLogo>(find.byType(RvmLogo)).width,
            RvmLogo.compact);
        expect(find.byType(BackButton), findsNothing);
        expect(find.byTooltip('Back'), findsNothing);
        expect(
            Theme.of(tester.element(bar)).appBarTheme.backgroundColor, p.shell);
        // README "Logo": clear space, the logo's height, inside the bar.
        final logo = tester.getRect(find.byType(RvmLogo));
        final barRect = tester.getRect(bar);
        expect(logo.left - barRect.left, greaterThanOrEqualTo(logo.height));
        expect(logo.top - barRect.top, greaterThanOrEqualTo(logo.height));
        expect(barRect.bottom - logo.bottom, greaterThanOrEqualTo(logo.height));

        // The kit's order, top to bottom.
        final order = [
          find.text('Sign in to Team RVM'),
          find.textContaining('One sign-in for everyone.'),
          find.text('User ID / phone / email'),
          find.text('Password'),
          fade('Sign in'),
          text('Forgot password?'),
          text('Send me a sign-in code instead'),
          find.text('RVM Beyond Pvt Ltd'),
        ];
        for (var i = 1; i < order.length; i++) {
          expect(tester.getRect(order[i]).top,
              greaterThan(tester.getRect(order[i - 1]).top),
              reason: '${order[i]} after ${order[i - 1]}');
        }
        expectKitField(tester, 'User ID / phone / email');
        expectKitField(tester, 'Password');
        // One fade; no old card, no prefix icons.
        expect(find.byType(TeamFadeButton), findsOneWidget);
        expect(find.byType(TeamCard), findsNothing);
        expect(find.byIcon(Icons.person_outline), findsNothing);
        expect(find.byIcon(Icons.lock_outline), findsNothing);
        // The h2 and the muted line.
        expect(tester.widget<Text>(find.text('Sign in to Team RVM')).style,
            RvmType.h2.copyWith(color: p.text));
        expectReads(tester, find.textContaining('One sign-in for everyone.'),
            roles: [p.textMuted], background: p.bg, min: 4.5);
        expectReads(tester, find.text('RVM Beyond Pvt Ltd'),
            roles: [p.textMuted], background: p.bg, min: 4.5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568, text x3, keyboard up', (tester) async {
        smallPhone(tester);
        await pumpApp(tester, dark: dark);
        expect(tester.takeException(), isNull);
        await keyboardUp(tester, fade('Sign in'));
        await keyboardUp(tester, text('Send me a sign-in code instead'));
      });

      testWidgets('$name: two-step sign-in at 320 x 568, text x3, keyboard',
          (tester) async {
        when(() => auth.state).thenReturn(_twoFactor);
        smallPhone(tester);
        await pumpApp(tester, dark: dark);
        expect(tester.takeException(), isNull);
        await keyboardUp(tester, fade('Verify and sign in'));
        await keyboardUp(tester, text('Use a different account'));
      });

      testWidgets('$name: the attendance code at 320 x 568, text x3, keyboard',
          (tester) async {
        when(() => auth.state).thenReturn(_attendance);
        smallPhone(tester);
        await pumpApp(tester, dark: dark);
        expect(tester.takeException(), isNull);
        await keyboardUp(tester, fade('Verify and sign in'));
        await keyboardUp(tester, text('Back'));
      });
    }

    testWidgets('the checks, then the sign-in sent', (tester) async {
      await pumpApp(tester);
      await press(tester, fade('Sign in'));
      await tester.pump();
      expect(find.text('Enter your User ID, phone or email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      verifyNever(() => auth.add(any(that: isA<TeamLoginSubmitted>())));

      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'User ID / phone / email'),
              matching: find.byType(TextField)),
          '  RVM123  ');
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Password'),
              matching: find.byType(TextField)),
          'secret-1');
      await press(tester, fade('Sign in'));
      await tester.pump();
      final sent =
          verify(() => auth.add(captureAny(that: isA<TeamLoginSubmitted>())))
              .captured
              .single as TeamLoginSubmitted;
      expect(sent.username, 'RVM123');
      expect(sent.password, 'secret-1');
    });

    testWidgets('the password field: Done sends; show and hide',
        (tester) async {
      await pumpApp(tester);
      final password = find.descendant(
          of: find.widgetWithText(TeamField, 'Password'),
          matching: find.byType(TextField));
      expect(tester.widget<TextField>(password).obscureText, isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(tester.widget<TextField>(password).obscureText, isFalse);
      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();
      expect(tester.widget<TextField>(password).obscureText, isTrue);
      // The suffix button keeps a 48 px target.
      expect(tester.getSize(find.byTooltip('Show password')).height,
          greaterThanOrEqualTo(48));

      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'User ID / phone / email'),
              matching: find.byType(TextField)),
          'RVM123');
      await tester.enterText(password, 'pw');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      verify(() => auth.add(any(that: isA<TeamLoginSubmitted>()))).called(1);
    });

    testWidgets('Send me a sign-in code instead: its check, then the request',
        (tester) async {
      await pumpApp(tester);
      await press(tester, text('Send me a sign-in code instead'));
      await tester.pump();
      expect(
          find.text('Enter your User ID, phone, email or employee code first.'),
          findsOneWidget);
      verifyNever(
          () => auth.add(any(that: isA<TeamAttendanceCodeRequested>())));

      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'User ID / phone / email'),
              matching: find.byType(TextField)),
          'RVM123');
      await press(tester, text('Send me a sign-in code instead'));
      await tester.pump();
      final sent = verify(() =>
              auth.add(captureAny(that: isA<TeamAttendanceCodeRequested>())))
          .captured
          .single as TeamAttendanceCodeRequested;
      expect(sent.identifier, 'RVM123');
    });

    testWidgets('Forgot password? opens the reset', (tester) async {
      await pumpApp(tester);
      await press(tester, text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.text('Reset password'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: the message, a crimson caption',
          (tester) async {
        when(() => auth.state).thenReturn(const TeamAuthState(
            status: TeamAuthStatus.unauthenticated,
            errorMessage: 'Wrong password.'));
        await pumpApp(tester, dark: dark);
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        final message = find.text('Wrong password.');
        expect(tester.widget<Text>(message).style,
            RvmType.caption.copyWith(color: p.danger));
        expectReads(tester, message,
            roles: [p.danger], background: p.bg, min: 4.5);
        // After the fields, before Sign in.
        expect(tester.getRect(message).top,
            greaterThan(tester.getRect(find.text('Password')).bottom));
        expect(tester.getRect(message).bottom,
            lessThan(tester.getRect(fade('Sign in')).top));
        // Read out as it appears.
        expect(
            tester
                .getSemantics(message)
                .getSemanticsData()
                .flagsCollection
                .isLiveRegion,
            isTrue);
      });
    }

    testWidgets('busy: the fade shows its spinner and does nothing',
        (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
          status: TeamAuthStatus.unauthenticated, submitting: true));
      await pumpApp(tester);
      final button = find.byType(TeamFadeButton);
      expect(
          find.descendant(
              of: button, matching: find.byType(CircularProgressIndicator)),
          findsOneWidget);
      expect(
          tester
              .widget<FilledButton>(find.descendant(
                  of: button, matching: find.byType(FilledButton)))
              .onPressed,
          isNull);
      expect(
          tester
              .widget<TextButton>(find.descendant(
                  of: text('Send me a sign-in code instead'),
                  matching: find.byType(TextButton)))
              .onPressed,
          isNull);
    });

    testWidgets('two-step sign-in: its order, one fade, its events',
        (tester) async {
      when(() => auth.state).thenReturn(_twoFactor);
      await pumpApp(tester);
      final order = [
        find.text('Check your email'),
        find.textContaining('r***@rvm.in'),
        find.text('Sign-in code'),
        fade('Verify and sign in'),
        text('Resend code'),
        text('Use a different account'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(tester.getRect(order[i]).top,
            greaterThan(tester.getRect(order[i - 1]).top),
            reason: '${order[i]} after ${order[i - 1]}');
      }
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expectKitField(tester, 'Sign-in code');
      // The code in JetBrains Mono.
      final code = find.descendant(
          of: find.widgetWithText(TeamField, 'Sign-in code'),
          matching: find.byType(TextField));
      expect(tester.widget<TextField>(code).style?.fontFamily,
          RvmType.mono.fontFamily);

      await press(tester, fade('Verify and sign in'));
      await tester.pump();
      expect(find.text('Enter the 6-digit code'), findsOneWidget);
      verifyNever(() => auth.add(any(that: isA<TeamTwoFactorSubmitted>())));
      await tester.enterText(code, '123456');
      await press(tester, fade('Verify and sign in'));
      await tester.pump();
      final sent = verify(
              () => auth.add(captureAny(that: isA<TeamTwoFactorSubmitted>())))
          .captured
          .single as TeamTwoFactorSubmitted;
      expect(sent.code, '123456');

      await press(tester, text('Resend code'));
      await press(tester, text('Use a different account'));
      await tester.pump();
      verify(() => auth.add(any(that: isA<TeamTwoFactorResendRequested>())))
          .called(1);
      verify(() => auth.add(any(that: isA<TeamTwoFactorCancelled>())))
          .called(1);
    });

    testWidgets('the attendance code: its order, one fade, its events',
        (tester) async {
      when(() => auth.state).thenReturn(_attendance);
      await pumpApp(tester);
      final order = [
        find.text('Enter the code'),
        find.textContaining('98XXXXXX10 by SMS'),
        find.text('Sign-in code'),
        fade('Verify and sign in'),
        text('Back'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(tester.getRect(order[i]).top,
            greaterThan(tester.getRect(order[i - 1]).top),
            reason: '${order[i]} after ${order[i - 1]}');
      }
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expectKitField(tester, 'Sign-in code');
      final code = find.descendant(
          of: find.widgetWithText(TeamField, 'Sign-in code'),
          matching: find.byType(TextField));
      await tester.enterText(code, '654321');
      await press(tester, fade('Verify and sign in'));
      await press(tester, text('Back'));
      await tester.pump();
      final sent = verify(() =>
              auth.add(captureAny(that: isA<TeamAttendanceCodeSubmitted>())))
          .captured
          .single as TeamAttendanceCodeSubmitted;
      expect(sent.challengeId, 'a1');
      expect(sent.code, '654321');
      verify(() => auth.add(any(that: isA<TeamAttendanceBack>()))).called(1);
    });
  });

  group('reset', () {
    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: asking for a code, in the kit order', (tester) async {
        await pumpApp(tester, dark: dark, location: '/forgot');
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        expect(find.text('Reset password'), findsOneWidget);
        final order = [
          find.text('Enter your username, phone or email'),
          find.textContaining('We will send a 6-digit code'),
          find.text('Username, phone or email'),
          fade('Get a code'),
        ];
        for (var i = 1; i < order.length; i++) {
          expect(tester.getRect(order[i]).top,
              greaterThan(tester.getRect(order[i - 1]).top),
              reason: '${order[i]} after ${order[i - 1]}');
        }
        expectKitField(tester, 'Username, phone or email');
        expect(find.byType(TeamFadeButton), findsOneWidget);
        expectReads(tester, find.textContaining('We will send a 6-digit code'),
            roles: [p.textMuted], background: p.bg, min: 4.5);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: asking for a code at 320 x 568, text x3, keyboard',
          (tester) async {
        smallPhone(tester);
        await pumpApp(tester, dark: dark, location: '/forgot');
        expect(tester.takeException(), isNull);
        await keyboardUp(tester, fade('Get a code'));
      });

      testWidgets('$name: the code step at 320 x 568, text x3, keyboard',
          (tester) async {
        when(() => forgot.state).thenReturn(
            const ForgotState(codeSent: true, message: 'We sent a code.'));
        smallPhone(tester);
        await pumpApp(tester, dark: dark, location: '/forgot');
        expect(tester.takeException(), isNull);
        // Too narrow for the pair at x3: stacked, the fade first, full
        // width (side by side at the kit's 390 px in the real fonts:
        // real_fonts/auth_fit_issue156_test).
        final main = tester.getRect(fade('Change password'));
        final other = tester.getRect(text('Start over'));
        expect(other.top, greaterThan(main.bottom));
        expect(main.width, moreOrLessEquals(320 - 2 * RvmSpacing.s5));
        await keyboardUp(tester, fade('Change password'));
        await keyboardUp(tester, text('Start over'));
      });
    }

    testWidgets('asking for a code: the check, then the request',
        (tester) async {
      await pumpApp(tester, location: '/forgot');
      await press(tester, fade('Get a code'));
      await tester.pump();
      expect(find.text('Enter your username, phone or email.'), findsOneWidget);
      verifyNever(() => forgot.add(any()));
      await tester.enterText(find.byType(TextField), ' RVM123 ');
      await press(tester, fade('Get a code'));
      await tester.pump();
      final sent = verify(() => forgot.add(captureAny())).captured.single
          as ForgotRequested;
      expect(sent.identifier, 'RVM123');
      // The check's words are gone.
      expect(find.text('Enter your username, phone or email.'), findsNothing);
    });

    testWidgets('the code step: its order, the pair, the checks, sent',
        (tester) async {
      when(() => forgot.state).thenReturn(const ForgotState(
          codeSent: true, message: 'We sent a code to r***@rvm.in.'));
      await pumpApp(tester, location: '/forgot');
      final order = [
        find.text('Enter the code and choose a new password'),
        find.text('We sent a code to r***@rvm.in.'),
        find.text('6-digit code'),
        find.text('New password (8+ characters)'),
        fade('Change password'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(tester.getRect(order[i]).top,
            greaterThan(tester.getRect(order[i - 1]).top),
            reason: '${order[i]} after ${order[i - 1]}');
      }
      expectKitField(tester, '6-digit code');
      expectKitField(tester, 'New password (8+ characters)');
      // The fade first, Start over after it (side by side or stacked by
      // the real width of the words: real_fonts/auth_fit_issue156_test).
      final main = tester.getRect(fade('Change password'));
      final other = tester.getRect(text('Start over'));
      expect(other.top >= main.bottom || other.left >= main.right, isTrue);

      final fields = find.byType(TextField);
      await press(tester, fade('Change password'));
      await tester.pump();
      expect(find.text('Enter the 6-digit code.'), findsOneWidget);
      await tester.enterText(fields.at(0), '123456');
      await tester.enterText(fields.at(1), 'short');
      await press(tester, fade('Change password'));
      await tester.pump();
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      verifyNever(() => forgot.add(any()));
      await tester.enterText(fields.at(1), 'long-enough');
      await press(tester, fade('Change password'));
      await tester.pump();
      final sent = verify(() => forgot.add(captureAny())).captured.single
          as ForgotConfirmed;
      expect(sent.code, '123456');
      expect(sent.newPassword, 'long-enough');

      await press(tester, text('Start over'));
      await tester.pump();
      expect(verify(() => forgot.add(captureAny())).captured.single,
          isA<ForgotReset>());
    });

    testWidgets('the server\'s message, a crimson caption', (tester) async {
      when(() => forgot.state)
          .thenReturn(const ForgotState(error: 'No such account.'));
      await pumpApp(tester, location: '/forgot');
      final p = RvmPalette.light;
      expect(tester.widget<Text>(find.text('No such account.')).style,
          RvmType.caption.copyWith(color: p.danger));
    });

    testWidgets('done: back to sign-in', (tester) async {
      whenListen(forgot, Stream.value(const ForgotState(done: true)),
          initialState: const ForgotState());
      await pumpApp(tester, location: '/forgot');
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Password changed. Sign in with the new one.'),
          findsOneWidget);
    });
  });
}
