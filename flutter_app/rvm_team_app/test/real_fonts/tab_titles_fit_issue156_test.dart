// team_app #156, plan step 21 (review of the P2 tabs at large text), in the
// app's real fonts: on a 320 px phone at text x3 the tab headers' titles
// and subtitles, and the section titles, keep whole words. They used to be
// cut by an ellipsis ("In…", "My…", "Te…", "Celebra…") or broken inside a
// word ("Reporti / ng chain").
//
// - TeamPageHeader: the title wraps between words (a word too long for
//   the room shrinks, to its 100 % size at most); when the title's longest
//   word is wider than half the row, the logo and actions go above it;
// - the tabs pass their subtitles as TeamFitText;
// - TeamSectionHeader: the title wraps the same way.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

Future<void> _pump(WidgetTester tester, Widget child,
    {double scale = 3}) async {
  tester.view.physicalSize = const Size(320, 900);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    theme: RvmTheme.light(),
    home: Scaffold(body: Align(alignment: Alignment.topCenter, child: child)),
  ));
  await tester.pump();
  expect(tester.takeException(), isNull);
}

/// Every word of [label] whole on one line, and nothing cut.
void _wholeWords(WidgetTester tester, String label) {
  final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(label), matching: find.byType(RichText)));
  expect(paragraph.didExceedMaxLines, isFalse, reason: '"$label" is cut');
  var start = 0;
  for (final word in label.split(' ')) {
    final tops = paragraph
        .getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + word.length))
        .map((b) => b.top.round())
        .toSet();
    expect(tops.length, 1, reason: '"$word" of "$label" breaks');
    start += word.length + 1;
  }
}

Widget _tab(String title, {String? eyebrow, required String subtitle}) =>
    TeamPageHeader(
      title: title,
      eyebrow: eyebrow,
      subtitle: TeamFitText(subtitle),
      actions: [
        const TeamBrandMark(),
        TeamHeaderAction(
            icon: Icons.refresh_rounded, tooltip: 'Refresh', onPressed: () {}),
      ],
    );

void main() {
  for (final (title, eyebrow, subtitle) in [
    ('Inbox', 'Priority tasks', 'Priority tasks assigned to you'),
    ('My Team', null, 'Reporting chain'),
    ('Mark attendance', 'Faculty', "Today's batches and student attendance"),
    ('Test Person', 'My account', 'Your Profile'),
  ]) {
    testWidgets(
        '$title at 320, text x3: whole words, the title under the '
        'logo', (tester) async {
      await _pump(tester, _tab(title, eyebrow: eyebrow, subtitle: subtitle));
      _wholeWords(tester, title);
      _wholeWords(tester, subtitle);
    });
  }

  testWidgets('"Inbox" at text x3, wider than half the row: under the logo',
      (tester) async {
    await _pump(
        tester,
        _tab('Inbox',
            eyebrow: 'Priority tasks',
            subtitle: 'Priority tasks assigned to you'));
    final logo = tester.getRect(find.byType(RvmLogo));
    expect(logo.bottom, lessThan(tester.getRect(find.text('Inbox')).top));
  });

  testWidgets('at text x1 the logo and action stay beside "Inbox"',
      (tester) async {
    await _pump(
        tester,
        _tab('Inbox',
            eyebrow: 'Priority tasks',
            subtitle: 'Priority tasks assigned to you'),
        scale: 1);
    final logo = tester.getRect(find.byType(RvmLogo));
    expect(logo.left, greaterThan(tester.getRect(find.text('Inbox')).right));
    _wholeWords(tester, 'Inbox');
  });

  testWidgets('a section title at 320, text x3: whole, with its count',
      (tester) async {
    await _pump(
        tester,
        const Padding(
          padding: EdgeInsets.all(20),
          child: TeamSectionHeader(title: 'Celebrations', count: '12'),
        ));
    _wholeWords(tester, 'Celebrations');
    expect(find.text('12'), findsOneWidget);
  });
}
