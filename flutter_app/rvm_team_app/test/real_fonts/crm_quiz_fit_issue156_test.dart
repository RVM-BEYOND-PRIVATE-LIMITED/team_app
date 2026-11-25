// team_app #156 review of plan step 18: the CRM quiz (no kit drawing,
// "needs design") in the app's real fonts, on a 320 px phone:
//
// - an option's words stay whole at text x3 ("B. Micrometer" broke as
//   "B. / Micromete / r"): the label wraps between words and a word too
//   long for the pill shrinks, as on every kit button (TeamFitText);
// - the countdown card: the clock at its start, "1 question" ending at its
//   far edge (it ended mid-card, the free room split in two);
// - My quiz: "This month" takes two lines at text x1, and the three counts
//   still share one line (centred, its count sat 8 px lower).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_quiz_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

const _options = ['Steel rule', 'Micrometer', 'Try square'];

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

/// Every word of [text] sits on one line.
void _wholeWords(WidgetTester tester, String text) {
  final p = _paragraph(tester, text);
  var start = 0;
  for (final word in text.split(' ')) {
    final tops = p
        .getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + word.length))
        .map((box) => box.top.round())
        .toSet();
    expect(tops, hasLength(1), reason: '"$word" of "$text" broke');
    start += word.length + 1;
  }
}

void main() {
  setUp(() async {
    await getIt.reset();
    final crm = _MockCrmRepository();
    // A round already open: the question shows at once.
    when(() => crm.quizCurrentSafe()).thenAnswer((_) async => (
          data: const QuizCurrent(
            round: QuizRound(
              id: 7,
              status: 'opened',
              question: 'Which tool reads to a hundredth of a millimetre?',
              options: _options,
              secondsLeft: 42,
            ),
          ),
          failure: null,
        ));
    when(() => crm.quizMe()).thenAnswer((_) async => const QuizMe(
          today: QuizTally(rounds: 2, answered: 1, accuracy: 100),
          week: QuizTally(rounds: 10, answered: 8, accuracy: 75),
          month: QuizTally(rounds: 40, answered: 31, accuracy: 68),
          streak: 3,
          history: [],
        ));
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(WidgetTester tester, Widget screen,
      {double text = 1}) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(theme: RvmTheme.light(), home: screen));
    // The countdown never lets the frames settle: fixed frames.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  }

  testWidgets('text x3: each option\'s words stay whole', (tester) async {
    await pump(tester, const CrmQuizScreen(), text: 3);
    for (var i = 0; i < _options.length; i++) {
      final label = '${String.fromCharCode(65 + i)}. ${_options[i]}';
      await tester.scrollUntilVisible(find.text(label), 100,
          scrollable: find.byType(Scrollable).first);
      await tester.pump();
      expect(tester.takeException(), isNull);
      _wholeWords(tester, label);
      // Inside its pill.
      final pill = tester.getRect(find.widgetWithText(OutlinedButton, label));
      final ink = _ink(tester, label);
      expect(ink.left, greaterThanOrEqualTo(pill.left), reason: label);
      expect(ink.right, lessThanOrEqualTo(pill.right), reason: label);
    }
    await tester.pumpWidget(const SizedBox());
  });

  for (final text in [1.0, 3.0]) {
    testWidgets(
        'text x${text.round()}: the clock at the card\'s start, "1 question" '
        'at its far edge', (tester) async {
      await pump(tester, const CrmQuizScreen(), text: text);
      final content = TeamCard.padded.deflateRect(tester.getRect(find.ancestor(
          of: find.text('1 question'), matching: find.byType(TeamCard))));
      expect(_ink(tester, '1 question').right, closeTo(content.right, 1));
      final clock = find.byIcon(Icons.timer_outlined);
      expect(tester.getRect(clock).left, closeTo(content.left, 1));
      expect(
          _ink(tester, '00:41').left, greaterThan(tester.getRect(clock).right));
      expect(_ink(tester, '00:41').right,
          lessThan(_ink(tester, '1 question').left));
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
      'My quiz, text x1: "This month" on two lines, the three counts on one',
      (tester) async {
    await pump(tester, const CrmQuizMeScreen());
    expect(_lines(tester, 'Today'), 1);
    expect(_lines(tester, 'This month'), 2);
    Rect card(String label) => tester.getRect(
        find.ancestor(of: find.text(label), matching: find.byType(TeamCard)));
    expect(card('This month').top, card('Today').top);
    expect(card('This month').height, card('Today').height);
    for (final row in [
      ['Today', 'This week', 'This month'],
      ['1/2', '8/10', '31/40'],
      ['100%', '75%', '68%'],
    ]) {
      final tops = {for (final t in row) _ink(tester, t).top.round()};
      expect(tops, hasLength(1), reason: '$row');
    }
  });
}
