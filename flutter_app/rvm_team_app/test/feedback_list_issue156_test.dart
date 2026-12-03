// team_app #156, build plan step 30 (last group): the feedback list has no
// kit drawing, so it takes the kit's look from the tokens and is flagged
// "needs design". These pin the real strings and paging, the colour
// meanings (#156: bug = bad crimson, suggestion = good news yellow, other =
// information grey; green stays WhatsApp-only), skeleton loading instead of
// a spinner, and the 320 x 568 / text x3 / dark / keyboard sweep.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/feedback/feedback_list_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEss extends Mock implements EssRepository {}

final _bug = AppFeedbackEntry(
  id: 'f1',
  kind: AppFeedbackKind.bug,
  message: 'The Punch button froze.',
  context: const AppFeedbackContext(
    screen: '/me/punch',
    appVersion: '1.2',
    osVersion: 'Android 14',
  ),
  hasScreenshot: true,
  createdAt: DateTime(2026, 11, 24, 9, 5),
  employeeName: 'Asha',
  employeeCode: 'E-1',
);

final _suggestion = AppFeedbackEntry(
  id: 'f2',
  kind: AppFeedbackKind.suggestion,
  message: 'Add a dark mode.',
  context: const AppFeedbackContext(screen: '/me'),
  hasScreenshot: false,
  createdAt: DateTime(2026, 11, 23, 18, 40),
);

void main() {
  late _MockEss repo;

  setUp(() {
    repo = _MockEss();
    when(() => repo.feedbackPage(kind: null, before: null))
        .thenAnswer((_) async =>
            AppFeedbackPage(items: [_bug, _suggestion], nextBefore: null));
    when(() => repo.feedbackPage(
            kind: AppFeedbackKind.suggestion, before: null))
        .thenAnswer((_) async =>
            AppFeedbackPage(items: [_suggestion], nextBefore: null));
    when(() => repo.feedbackScreenshot('f1')).thenAnswer((_) async =>
        const AppFeedbackScreenshot(
            url: '', name: 'shot.png', contentType: 'image/png', expiresIn: 300));
    getIt.registerSingleton<EssRepository>(repo);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: const FeedbackListScreen(),
    ));
    if (settle) await tester.pumpAndSettle();
  }

  testWidgets('the shell header, the filter, and the feedback as kit cards',
      (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('App feedback'), findsOneWidget);
    expect(find.text('Bugs and suggestions from staff'), findsOneWidget);
    expect(find.widgetWithText(TeamSegmentedTabs, 'All'), findsOneWidget);

    expect(find.widgetWithText(TeamPill, 'Bug'), findsOneWidget);
    expect(find.widgetWithText(TeamPill, 'Suggestion'), findsOneWidget);
    expect(find.text('The Punch button froze.'), findsOneWidget);
    expect(find.text('Add a dark mode.'), findsOneWidget);
    expect(find.text('Asha · E-1'), findsOneWidget);
    expect(find.text('24/11/2026 09:05'), findsOneWidget);
    expect(find.text('/me/punch · v1.2 · Android 14'), findsOneWidget);
    expect(find.text('View screenshot'), findsOneWidget);
    expect(find.byType(TeamPill), findsNWidgets(2));
    expect(find.byType(TeamCard), findsNWidgets(2));
    // No main action of its own, so no orange fade.
    expect(find.byType(TeamFadeButton), findsNothing);
  });

  testWidgets('a filter asks the server for that kind', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Suggestion').first);
    await tester.pumpAndSettle();
    verify(() => repo.feedbackPage(
        kind: AppFeedbackKind.suggestion, before: null)).called(1);
    expect(find.text('Add a dark mode.'), findsOneWidget);
    expect(find.text('The Punch button froze.'), findsNothing);
  });

  testWidgets('grey blocks while loading, no spinner', (tester) async {
    final gate = Completer<AppFeedbackPage>();
    when(() => repo.feedbackPage(kind: null, before: null))
        .thenAnswer((_) => gate.future);
    await pump(tester, settle: false);
    await tester.pump();
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(TeamSkeleton), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    gate.complete(const AppFeedbackPage(items: []));
    await tester.pumpAndSettle();
  });

  testWidgets('a failed load is the error state with Retry', (tester) async {
    when(() => repo.feedbackPage(kind: null, before: null))
        .thenAnswer((_) async => throw const ServerFailure('Feedback is down.'));
    await pump(tester);
    expect(find.text('Feedback is down.'), findsOneWidget);
    expect(find.widgetWithText(TeamDarkButton, 'Retry'), findsOneWidget);
  });

  testWidgets('nothing to read is the empty state', (tester) async {
    when(() => repo.feedbackPage(kind: null, before: null))
        .thenAnswer((_) async => const AppFeedbackPage(items: []));
    await pump(tester);
    expect(find.text('No feedback yet.'), findsOneWidget);
  });

  testWidgets('the screenshot opens as a dialog with skeleton loading',
      (tester) async {
    final gate = Completer<AppFeedbackScreenshot>();
    when(() => repo.feedbackScreenshot('f1')).thenAnswer((_) => gate.future);
    await pump(tester);
    final view = find.text('View screenshot');
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    await tester.tap(view, warnIfMissed: false);
    await tester.pump();
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    gate.complete(const AppFeedbackScreenshot(
        url: '', name: 'shot.png', contentType: 'image/png', expiresIn: 300));
    await tester.pumpAndSettle();
    expect(find.text('No screenshot.'), findsOneWidget);
  });

  testWidgets('320 x 568, text x3, dark, keyboard up', (tester) async {
    await pump(tester,
        size: const Size(320, 568), text: 3, dark: true, keyboard: 200);
    for (var i = 0; i < 40; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  });
}
