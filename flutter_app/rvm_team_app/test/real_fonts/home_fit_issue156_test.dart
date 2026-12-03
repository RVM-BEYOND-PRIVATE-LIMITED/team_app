// team_app #156, plan step 14: Home's words in the app's real fonts on the
// narrowest phone (320 px). A quick-action tile there is 56 px, a little
// less than "Approvals" needs at the kit's 11.5 px: the label shrinks just
// enough instead of breaking the word ("Approval/s", seen in the step's
// golden), at normal and at large text.

import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';

import '../support/home_fixture.dart';

/// The lines [finder]'s text was laid out in.
List<String> _lines(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: finder, matching: find.byType(RichText)).first);
  final text = paragraph.text.toPlainText();
  final lines = <String>[];
  double? top;
  for (var i = 0; i < text.length; i++) {
    final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1));
    if (boxes.isEmpty) continue;
    if (top == null || boxes.first.top > top + 1) {
      lines.add('');
      top = boxes.first.top;
    }
    lines.last += text[i];
  }
  return [for (final line in lines) line.trim()];
}

void main() {
  late HomeFixture home;

  setUp(() async {
    home = HomeFixture();
    await home.setUp();
  });

  tearDown(() => home.tearDown());

  for (final scale in [1.0, 3.0]) {
    testWidgets('320 px at text x${scale.round()}: no word breaks in a tile',
        (tester) async {
      home.signIn(AppRole.ceo);
      // Tall enough that the list builds the tiles at x3 as well.
      tester.view.physicalSize = const Size(320, 9000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(home.wrap(
          MaterialApp(theme: RvmTheme.light(), home: const HomeScreen())));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // A label may wrap, but only between words: every line is whole
      // words of it.
      for (final label in [
        'My day',
        'Requests & leave',
        'Approvals',
        'New phones'
      ]) {
        final words = label.split(' ');
        for (final line in _lines(tester, find.text(label))) {
          expect(line.split(' ').every(words.contains), isTrue,
              reason: '$label broke into "$line"');
        }
      }
      expect(_lines(tester, find.text('Approvals')), ['Approvals']);
    });
  }
}
