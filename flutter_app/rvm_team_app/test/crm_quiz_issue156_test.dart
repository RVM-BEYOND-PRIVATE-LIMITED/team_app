// team_app #156, build plan step 18: the CRM quiz screens (#152). They were
// added after the design's inventory, so they have no kit drawing ("needs
// design", plan 5.3) and wear the kit's parts.
//
// What these pin, with the real strings and handlers:
// - the quiz of the day waiting: the kit's centred state, "Start" as the
//   one fade; Start opens the round;
// - the question: the countdown (#156 "keep the quiz countdown") ticking in
//   figures of one width, crimson and bolder from ten seconds, the same
//   words; the clock at the card's start and "1 question" at its far edge;
//   the options as outline pills that answer; back blocked while the
//   question is open;
// - the result: right on the good-news card, wrong on the grey with the
//   crimson mark; why, the section row, "Close" as the dark pill, which
//   goes back to the CRM home (and so after time up);
// - time up and none waiting: the centred state with the dark pill;
//   a failed load's Retry asks again;
// - My quiz: the three tallies (their counts on one line where a label
//   wraps), the streak, the history rows;
// - Quiz results: the accuracy, the people as rows in the server's order;
// - 320 x 568 at text x3, light and dark. The real fonts (words kept
//   whole at x3, the same two layouts at 320 px) are in
//   real_fonts/crm_quiz_fit_issue156_test.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_quiz_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

const _waiting = QuizCurrent(
    round: QuizRound(id: 7, status: 'delivered', answerSeconds: 45));

const _opened = QuizOpened(
  roundId: 7,
  question: 'Which tool reads to a hundredth of a millimetre?',
  options: ['Steel rule', 'Micrometer', 'Try square'],
  secondsLeft: 13,
);

const _me = QuizMe(
  today: QuizTally(rounds: 2, answered: 1, accuracy: 100),
  week: QuizTally(rounds: 10, answered: 8, accuracy: 75),
  month: QuizTally(rounds: 40, answered: 31, accuracy: 68),
  streak: 3,
  history: [
    QuizHistoryItem(
        roundId: 7,
        date: '2026-11-24',
        kbSection: 'Measuring tools',
        status: 'answered',
        correct: true),
    QuizHistoryItem(
        roundId: 6, date: '2026-11-23', status: 'missed', correct: false),
  ],
);

const _results = QuizResults(accuracy: 72, people: [
  QuizPersonResult(name: 'Caller Two', accuracy: 90, answered: 9, missed: 1),
  QuizPersonResult(name: 'Caller One', accuracy: 60, answered: 5, missed: 3),
]);

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)));

/// Where [text]'s letters are drawn on screen (not its whole line box,
/// nor the space that hangs past the end of a wrapped line).
Rect _ink(WidgetTester tester, String text) {
  final p = _paragraph(tester, text);
  Rect? rect;
  for (final word in RegExp(r'\S+').allMatches(text)) {
    for (final box in p.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end))) {
      rect = rect == null ? box.toRect() : rect.expandToInclude(box.toRect());
    }
  }
  return Rect.fromPoints(
      p.localToGlobal(rect!.topLeft), p.localToGlobal(rect.bottomRight));
}

/// The lines [text] is drawn on.
int _lines(WidgetTester tester, String text) => _paragraph(tester, text)
    .getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length))
    .map((box) => box.top.round())
    .toSet()
    .length;

void main() {
  late _MockCrmRepository crm;

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.quizCurrentSafe())
        .thenAnswer((_) async => (data: _waiting, failure: null));
    when(() => crm.quizOpen(7, idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => _opened);
    when(() => crm.quizMe()).thenAnswer((_) async => _me);
    when(() => crm.quizResults(from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => _results);
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1200),
    double text = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    ));
    // The countdown never lets the frames settle: fixed frames.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Opens the round from the waiting state.
  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> close(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  /// The CRM home as a stub page, then the quiz pushed over it (as CRM
  /// home's quiz card opens it), so Close can be seen going back.
  Future<void> pumpOverCrm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(initialLocation: '/crm', routes: [
      GoRoute(
        path: '/crm',
        builder: (_, __) => const Scaffold(body: Text('at /crm')),
        routes: [
          GoRoute(path: 'quiz', builder: (_, __) => const CrmQuizScreen()),
        ],
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(
        MaterialApp.router(theme: RvmTheme.light(), routerConfig: router));
    await tester.pump();
    router.push('/crm/quiz');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CrmQuizScreen), findsOneWidget);
  }

  /// After Close: the quiz is gone and the CRM home is back.
  Future<void> expectBackOnCrm(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.byType(CrmQuizScreen), findsNothing);
    expect(find.text('at /crm'), findsOneWidget);
  }

  for (final dark in [false, true]) {
    final p = dark ? RvmPalette.dark : RvmPalette.light;
    final name = dark ? 'dark' : 'light';

    testWidgets(
        '$name: waiting is the centred state, Start the one fade; the '
        'countdown ticks and turns crimson at ten seconds', (tester) async {
      await pump(tester, const CrmQuizScreen(), dark: dark);
      expect(tester.takeException(), isNull);
      expect(find.byType(TeamStateFrame), findsOneWidget);
      expect(find.text('Quiz of the day'), findsNWidgets(2));
      expect(find.text('One question. You have 45 seconds once you start.'),
          findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Start'), findsOneWidget);

      await start(tester);
      verify(() =>
              crm.quizOpen(7, idempotencyKey: any(named: 'idempotencyKey')))
          .called(1);
      // Back is blocked while the question is open, and the app bar has no
      // back arrow.
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
      expect(
          tester.widget<AppBar>(find.byType(AppBar)).automaticallyImplyLeading,
          isFalse);
      // The question view has no fade; the options are outline pills.
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.text(_opened.question), findsOneWidget);
      for (final option in [
        'A. Steel rule',
        'B. Micrometer',
        'C. Try square',
      ]) {
        expect(find.widgetWithText(OutlinedButton, option), findsOneWidget,
            reason: option);
      }
      expect(find.text('1 question'), findsOneWidget);
      expect(find.text('The Knowledge Base is hidden until you answer.'),
          findsOneWidget);

      // 13 s at the start, one taken at once (as before): 00:12, then
      // 00:11 a second later, in the text colour.
      expect(find.text('00:12'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      final clock = find.text('00:11');
      expect(clock, findsOneWidget);
      expect(drawnColor(tester, clock), p.text);
      expect(tester.widget<Text>(clock).style!.fontFeatures,
          contains(const FontFeature.tabularFigures()));
      // From ten seconds: crimson, bolder.
      await tester.pump(const Duration(seconds: 1));
      final last = find.text('00:10');
      expect(drawnColor(tester, last), p.danger);
      expect(tester.widget<Text>(last).style!.fontWeight, FontWeight.w700);
      expect(drawnColor(tester, find.byIcon(Icons.timer_outlined)), p.danger);
      await close(tester);
    });

    testWidgets('$name: a right answer on the good-news card; Close is dark',
        (tester) async {
      when(() => crm.quizAnswer(7, 1,
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => const QuizAnswerResult(
                roundId: 7,
                status: 'answered',
                correct: true,
                chosenIndex: 1,
                correctIndex: 1,
                explanation: 'A micrometer reads to 0.01 mm.',
                kbSection: 'Measuring tools',
              ));
      await pump(tester, const CrmQuizScreen(), dark: dark);
      await start(tester);
      await tester.tap(find.text('B. Micrometer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      verify(() => crm.quizAnswer(7, 1,
          idempotencyKey: any(named: 'idempotencyKey'))).called(1);

      final card = tester.widget<TeamCard>(find.ancestor(
          of: find.text('Correct'), matching: find.byType(TeamCard)));
      expect(card.variant, TeamCardVariant.goodNews);
      expect(drawnColor(tester, find.text('Correct')), p.text);
      expect(find.text('The answer was B'), findsOneWidget);
      expect(find.text('Why'), findsOneWidget);
      expect(find.text('A micrometer reads to 0.01 mm.'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Read this section'),
          findsOneWidget);
      expect(find.text('Measuring tools'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Close'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      // Back is open again.
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
      await close(tester);
    });
  }

  testWidgets('a wrong answer: the grey card with the crimson mark',
      (tester) async {
    when(() =>
            crm.quizAnswer(7, 0, idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => const QuizAnswerResult(
            roundId: 7, status: 'answered', correct: false, correctIndex: 1));
    await pump(tester, const CrmQuizScreen());
    await start(tester);
    await tester.tap(find.text('A. Steel rule'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final card = tester.widget<TeamCard>(find.ancestor(
        of: find.text('Not this time'), matching: find.byType(TeamCard)));
    expect(card.variant, TeamCardVariant.surface);
    expect(drawnColor(tester, find.byIcon(Icons.cancel_rounded)),
        RvmPalette.light.danger);
    await close(tester);
  });

  testWidgets('time up: the centred state, Close as the dark pill',
      (tester) async {
    when(() => crm.quizOpen(7, idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => const QuizOpened(
            roundId: 7, question: 'Q?', options: ['One'], secondsLeft: 2));
    await pump(tester, const CrmQuizScreen());
    await start(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Time is up'), findsOneWidget);
    expect(
        find.text('This quiz is marked missed. It will count in your results.'),
        findsOneWidget);
    expect(find.widgetWithText(TeamDarkButton, 'Close'), findsOneWidget);
    expect(find.byType(TeamFadeButton), findsNothing);
  });

  testWidgets('Close after an answer goes back to the CRM home',
      (tester) async {
    when(() =>
            crm.quizAnswer(7, 1, idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => const QuizAnswerResult(
            roundId: 7, status: 'answered', correct: true, correctIndex: 1));
    await pumpOverCrm(tester);
    await start(tester);
    await tester.tap(find.text('B. Micrometer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Correct'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await expectBackOnCrm(tester);
  });

  testWidgets('Close when the time is up goes back to the CRM home',
      (tester) async {
    when(() => crm.quizOpen(7, idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => const QuizOpened(
            roundId: 7, question: 'Q?', options: ['One'], secondsLeft: 2));
    await pumpOverCrm(tester);
    await start(tester);
    // Back is blocked while the question is open.
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Time is up'), findsOneWidget);
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
    await tester.tap(find.text('Close'));
    await expectBackOnCrm(tester);
  });

  testWidgets('a failed load: Retry asks again and shows the quiz',
      (tester) async {
    var calls = 0;
    when(() => crm.quizCurrentSafe()).thenAnswer((_) async => ++calls == 1
        ? (
            data: null,
            failure: const ServerFailure('The quiz could not be loaded.')
          )
        : (data: _waiting, failure: null));
    await pump(tester, const CrmQuizScreen());
    expect(find.byType(AppError), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(calls, 2);
    expect(find.byType(AppError), findsNothing);
    expect(find.widgetWithText(TeamFadeButton, 'Start'), findsOneWidget);
  });

  testWidgets(
      'the countdown card: the clock at its start, "1 question" ending at '
      'its far edge (#156 review: it ended mid-card)', (tester) async {
    await pump(tester, const CrmQuizScreen());
    await start(tester);
    final card = tester.getRect(find.ancestor(
        of: find.text('1 question'), matching: find.byType(TeamCard)));
    final content = TeamCard.padded.deflateRect(card);
    expect(_lines(tester, '1 question'), 1);
    expect(_ink(tester, '1 question').right, closeTo(content.right, 1));
    expect(tester.getRect(find.byIcon(Icons.timer_outlined)).left,
        closeTo(content.left, 1));
    expect(_ink(tester, '00:12').left,
        greaterThan(tester.getRect(find.byIcon(Icons.timer_outlined)).right));
    await close(tester);
  });

  testWidgets(
      'My quiz: where one label wraps, the three counts still share a line '
      '(#156 review: centred, the wrapped card\'s count sat lower)',
      (tester) async {
    // 460 px in the test font: side by side, and only "This month" needs
    // two lines (the real fonts do this at 320 px, goldens/crm_quiz_me).
    await pump(tester, const CrmQuizMeScreen(), size: const Size(460, 1200));
    expect(tester.takeException(), isNull);
    expect(_lines(tester, 'Today'), 1);
    expect(_lines(tester, 'This week'), 1);
    expect(_lines(tester, 'This month'), 2);
    Rect card(String label) => tester.getRect(
        find.ancestor(of: find.text(label), matching: find.byType(TeamCard)));
    expect(card('This week').top, card('Today').top);
    expect(card('This month').top, card('Today').top);
    // The labels at the cards' top, the counts and the accuracies each on
    // one line across the three.
    final labelTops = {
      for (final l in ['Today', 'This week', 'This month'])
        _ink(tester, l).top.round()
    };
    expect(labelTops, hasLength(1));
    for (final row in [
      ['1/2', '8/10', '31/40'],
      ['100%', '75%', '68%'],
    ]) {
      final tops = {for (final t in row) _ink(tester, t).top.round()};
      expect(tops, hasLength(1), reason: '$row');
    }
  });

  testWidgets('none waiting: Refresh as the dark pill asks again',
      (tester) async {
    when(() => crm.quizCurrentSafe()).thenAnswer(
        (_) async => (data: const QuizCurrent(round: null), failure: null));
    await pump(tester, const CrmQuizScreen());
    expect(find.text('No quiz waiting'), findsOneWidget);
    expect(find.text('A quiz arrives twice a day, inside your shift.'),
        findsOneWidget);
    expect(find.byType(TeamFadeButton), findsNothing);
    expect(find.widgetWithText(TeamDarkButton, 'Refresh'), findsOneWidget);
    // The label: the press scale's Transform is not on the hit path.
    await tester.tap(find.text('Refresh'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    verify(() => crm.quizCurrentSafe()).called(2);
  });

  testWidgets('loading: the app bar over the grey blocks', (tester) async {
    final reply = Completer<QuizMe>();
    when(() => crm.quizMe()).thenAnswer((_) => reply.future);
    await pump(tester, const CrmQuizMeScreen());
    expect(find.text('My quiz'), findsOneWidget);
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    reply.complete(_me);
    await tester.pump();
    expect(find.text('Streak: 3 correct in a row'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    final p = dark ? RvmPalette.dark : RvmPalette.light;
    testWidgets(
        '${dark ? 'dark' : 'light'}: My quiz, the tallies, the streak and '
        'the history rows', (tester) async {
      await pump(tester, const CrmQuizMeScreen(), dark: dark);
      expect(tester.takeException(), isNull);
      for (final (label, count, accuracy) in [
        ('Today', '1/2', '100%'),
        ('This week', '8/10', '75%'),
        ('This month', '31/40', '68%'),
      ]) {
        final tally = find.ancestor(
            of: find.text(label), matching: find.byType(TeamCard));
        expect(find.descendant(of: tally, matching: find.text(count)),
            findsOneWidget,
            reason: label);
        expect(find.descendant(of: tally, matching: find.text(accuracy)),
            findsOneWidget,
            reason: label);
      }
      // The three tallies are one height.
      final heights = {
        for (final label in ['Today', 'This week', 'This month'])
          tester
              .getSize(find.ancestor(
                  of: find.text(label), matching: find.byType(TeamCard)))
              .height
      };
      expect(heights, hasLength(1));
      expect(find.text('Streak: 3 correct in a row'), findsOneWidget);
      expect(find.widgetWithText(TeamSectionHeader, 'History'), findsOneWidget);
      expect(
          find.widgetWithText(TeamListRow, 'Measuring tools'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Quiz'), findsOneWidget);
      expect(find.text('2026-11-24'), findsOneWidget);
      expect(find.text('missed'), findsOneWidget);
      // Right: the tick in the text colour; missed: the cross in crimson.
      expect(
          drawnColor(tester, find.byIcon(Icons.check_circle_outline)), p.text);
      expect(drawnColor(tester, find.byIcon(Icons.cancel_outlined)), p.danger);
    });

    testWidgets(
        '${dark ? 'dark' : 'light'}: Quiz results, the accuracy and the '
        'people in the server\'s order', (tester) async {
      await pump(tester, const CrmQuizResultsScreen(), dark: dark);
      expect(tester.takeException(), isNull);
      expect(find.text('Quiz results'), findsOneWidget);
      expect(find.text('Accuracy 72% · last 7 days'), findsOneWidget);
      final two = find.widgetWithText(TeamListRow, 'Caller Two');
      final one = find.widgetWithText(TeamListRow, 'Caller One');
      expect(
          find.descendant(
              of: two, matching: find.text('9 answered · 1 missed')),
          findsOneWidget);
      expect(
          find.descendant(of: two, matching: find.text('90%')), findsOneWidget);
      expect(tester.getTopLeft(two).dy, lessThan(tester.getTopLeft(one).dy));
      expect(drawnColor(tester, find.text('90%')), p.text);
    });
  }

  testWidgets(
      'My quiz at text x3 on a 320 px phone: the tallies one under the '
      'other at the full width', (tester) async {
    await pump(tester, const CrmQuizMeScreen(),
        size: const Size(320, 1600), text: 3);
    expect(tester.takeException(), isNull);
    Rect card(String label) => tester.getRect(
        find.ancestor(of: find.text(label), matching: find.byType(TeamCard)));
    final today = card('Today'), week = card('This week');
    final month = card('This month');
    expect(week.top, greaterThan(today.bottom));
    expect(month.top, greaterThan(week.bottom));
    for (final c in [today, week, month]) {
      expect(c.left, today.left);
      expect(c.width, today.width);
    }
    // Where each third holds its words they sit side by side, one height
    // (wide here: the test font's letters are an em wide; the real fonts'
    // fit a 320 px phone at text x1, goldens/crm_quiz_me).
    await pump(tester, const CrmQuizMeScreen(), size: const Size(600, 1600));
    expect(card('This week').top, card('Today').top);
    expect(card('This month').top, card('Today').top);
    expect(card('This month').height, card('Today').height);
    expect(card('This week').left, greaterThan(card('Today').right));
  });

  testWidgets('a failed load: the error with Retry', (tester) async {
    when(() => crm.quizCurrentSafe()).thenAnswer((_) async => (
          data: null,
          failure: const ServerFailure('The quiz could not be loaded.')
        ));
    await pump(tester, const CrmQuizScreen());
    expect(find.byType(AppError), findsOneWidget);
    expect(find.text('The quiz could not be loaded.'), findsOneWidget);
    expect(find.text('Quiz of the day'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets(
        '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 (the question, '
        'the result, My quiz, Quiz results)', (tester) async {
      when(() => crm.quizAnswer(7, 1,
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => const QuizAnswerResult(
                roundId: 7,
                status: 'answered',
                correct: true,
                correctIndex: 1,
                explanation: 'A micrometer reads to 0.01 mm.',
                kbSection: 'Measuring tools',
              ));
      Future<void> scrollThrough() async {
        for (var i = 0; i < 30; i++) {
          await tester.drag(
              find.byType(Scrollable).first, const Offset(0, -150),
              warnIfMissed: false);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      }

      const size = Size(320, 568);
      await pump(tester, const CrmQuizScreen(),
          dark: dark, size: size, text: 3);
      expect(tester.takeException(), isNull);
      // At x3 the centred state scrolls: Start is below the fold.
      await tester.ensureVisible(find.text('Start'));
      await tester.pump();
      await start(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('00:12'), findsOneWidget);
      await scrollThrough();
      await tester.scrollUntilVisible(find.text('B. Micrometer'), -100,
          scrollable: find.byType(Scrollable).first);
      // The whole pill in view (it is three lines tall at x3), then tap.
      final option = find.widgetWithText(OutlinedButton, 'B. Micrometer');
      await tester.ensureVisible(option);
      await tester.pump();
      await tester.tap(option);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('Correct'), findsOneWidget);
      await scrollThrough();
      expect(find.text('Close'), findsOneWidget);

      await pump(tester, const CrmQuizMeScreen(),
          dark: dark, size: size, text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough();

      await pump(tester, const CrmQuizResultsScreen(),
          dark: dark, size: size, text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough();
    });
  }
}
