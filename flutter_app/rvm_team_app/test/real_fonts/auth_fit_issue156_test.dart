// team_app #156, plan step 20: sign-in and the reset in the app's real
// fonts. The reset's code step pairs "Change password" (the fade) and
// "Start over" (text) in the kit's `.hstack` (team.forgot_password
// design.html C03, C04), side by side on its 390 px phone; where a label
// would not fit its half on one line (a 320 px phone at large text) they
// stack, the fade full width. Sign-in's text buttons and the h2 wrap
// between words, never inside one, at 320 px and text x3.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/connectivity_bloc.dart';
import 'package:rvm_team_app/bloc/forgot_password_bloc.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/features/auth/forgot_password_screen.dart';
import 'package:rvm_team_app/features/auth/login_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

class _MockConnectivityBloc
    extends MockBloc<ConnectivityEvent, ConnectivityState>
    implements ConnectivityBloc {}

class _MockForgotBloc extends MockBloc<ForgotEvent, ForgotState>
    implements ForgotPasswordBloc {}

void main() {
  late _MockForgotBloc forgot;

  setUp(() async {
    forgot = _MockForgotBloc();
    when(() => forgot.state).thenReturn(
        const ForgotState(codeSent: true, message: 'We sent a code.'));
    await getIt.reset();
    getIt.registerFactory<ForgotPasswordBloc>(() => forgot);
  });
  tearDown(() => getIt.reset());

  Future<void> pump(WidgetTester tester, Widget screen,
      {required double width, double text = 1}) async {
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final auth = _MockTeamAuthBloc();
    final connectivity = _MockConnectivityBloc();
    when(() => auth.state).thenReturn(
        const TeamAuthState(status: TeamAuthStatus.unauthenticated));
    when(() => connectivity.state)
        .thenReturn(const ConnectivityState(online: true));
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider<TeamAuthBloc>.value(value: auth),
        BlocProvider<ConnectivityBloc>.value(value: connectivity),
      ],
      child: MaterialApp(theme: RvmTheme.light(), home: screen),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  /// The lines [label] is drawn on.
  int lines(WidgetTester tester, String label) => tester
      .renderObject<RenderParagraph>(find.descendant(
          of: find.text(label), matching: find.byType(RichText)))
      .getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length))
      .map((box) => box.top.round())
      .toSet()
      .length;

  /// Every word of [label] whole on one line.
  void expectWholeWords(WidgetTester tester, String label) {
    final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)));
    var start = 0;
    for (final word in label.split(' ')) {
      final boxes = paragraph
          .getBoxesForSelection(TextSelection(
              baseOffset: start, extentOffset: start + word.length))
          .map((b) => b.top.round())
          .toSet();
      expect(boxes.length, 1, reason: '"$word" of "$label" breaks');
      start += word.length + 1;
    }
  }

  testWidgets('390 px: Change password and Start over side by side',
      (tester) async {
    await pump(tester, const ForgotPasswordScreen(), width: 390);
    final main =
        tester.getRect(find.widgetWithText(TeamFadeButton, 'Change password'));
    final other =
        tester.getRect(find.widgetWithText(TeamTextButton, 'Start over'));
    expect(other.center.dy, moreOrLessEquals(main.center.dy, epsilon: 1));
    expect(other.left, greaterThan(main.right));
    // Equal halves of the 350 px body, 8 apart, the kit's 8 px sides.
    expect(main.width, moreOrLessEquals((350 - 8) / 2, epsilon: 0.5));
    expect(lines(tester, 'Change password'), 1);
    expect(lines(tester, 'Start over'), 1);
  });

  testWidgets('320 px at text x3: stacked, whole words', (tester) async {
    await pump(tester, const ForgotPasswordScreen(), width: 320, text: 3);
    final main =
        tester.getRect(find.widgetWithText(TeamFadeButton, 'Change password'));
    final other =
        tester.getRect(find.widgetWithText(TeamTextButton, 'Start over'));
    expect(other.top, greaterThan(main.bottom));
    expect(main.width, moreOrLessEquals(320 - 40));
    expectWholeWords(tester, 'Change password');
    expectWholeWords(tester, 'Start over');
    expectWholeWords(tester, 'Enter the code and choose a new password');
    expectWholeWords(tester, 'New password (8+ characters)');
  });

  testWidgets('sign-in at 320 px, text x3: whole words', (tester) async {
    await pump(tester, const LoginScreen(), width: 320, text: 3);
    for (final label in [
      'Sign in to Team RVM',
      'User ID / phone / email',
      'Sign in',
      'Forgot password?',
      'Send me a sign-in code instead',
    ]) {
      expectWholeWords(tester, label);
    }
    // Each button inside the 280 px body.
    for (final e
        in find.byWidgetPredicate((w) => w is ButtonStyleButton).evaluate()) {
      final r = tester.getRect(find.byWidget(e.widget));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
    }
  });
}
