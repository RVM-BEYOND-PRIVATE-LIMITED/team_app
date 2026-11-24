// team_app #156 (review of plan step 6, the date picker theme): at text x3
// on a 320 x 568 phone the day numbers of Flutter's date picker wrapped in
// the theme's Inter 13, so "24" showed as "2" in all 25 pickers of the app.
// showRvmDatePicker (core_ui) keeps them whole. Drawn in the bundled fonts
// (this folder's flutter_test_config.dart): the FlutterTest font's square
// glyphs could not show it.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens a picker on 24 Nov 2026 at 320 x 568 and text [scale].
Future<void> _open(WidgetTester tester,
    {required ThemeData theme,
    required double scale,
    required bool fitted}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => fitted
                ? showRvmDatePicker(
                    context: context,
                    initialDate: DateTime(2026, 11, 24),
                    firstDate: DateTime(2026),
                    lastDate: DateTime(2027, 12, 31),
                    helpText: 'Next follow-up',
                  )
                : showDatePicker(
                    context: context,
                    initialDate: DateTime(2026, 11, 24),
                    firstDate: DateTime(2026),
                    lastDate: DateTime(2027, 12, 31),
                    helpText: 'Next follow-up',
                  ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

/// The two-digit days of November drawn on more than one line.
List<String> _brokenDays(WidgetTester tester) => [
      for (var day = 10; day <= 30; day++)
        if (find.text('$day').evaluate().isNotEmpty)
          if (_lines(tester, '$day') > 1) '$day',
    ];

/// How many lines the day [text] is laid out on.
int _lines(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text).first);
  final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length));
  return boxes.map((b) => b.top.round()).toSet().length;
}

void main() {
  for (final (name, theme) in [
    ('light', RvmTheme.light()),
    ('dark', RvmTheme.dark()),
  ]) {
    testWidgets('$name: the plain picker breaks two-digit days at x3',
        (tester) async {
      // Why showRvmDatePicker exists. If Flutter ever lays these out whole,
      // this fails and the helper can go.
      await _open(tester, theme: theme, scale: 3, fitted: false);
      expect(_brokenDays(tester), isNotEmpty);
    });

    testWidgets('$name: showRvmDatePicker keeps every day whole at x3',
        (tester) async {
      await _open(tester, theme: theme, scale: 3, fitted: true);
      expect(find.text('24'), findsOneWidget);
      expect(_brokenDays(tester), isEmpty);
      // Drawn at the 1.6x cap: Inter 13 x 1.6.
      final day = tester.renderObject<RenderParagraph>(find.text('24'));
      final style = day.text.style!;
      expect(day.textScaler.scale(style.fontSize!),
          closeTo(RvmType.bodySm.fontSize! * rvmDayMaxTextScale, 0.01));
      // The rest of the dialog keeps the reader's size, as far as Flutter's
      // own caps allow (the buttons x3, the weekday row x2): only the day
      // numbers were made smaller.
      for (final (other, scale) in [
        (find.text('Cancel'), 3.0),
        (find.text('M').first, 2.0),
      ]) {
        final paragraph = tester.renderObject<RenderParagraph>(other);
        expect(paragraph.textScaler.scale(10), 10 * scale, reason: '$other');
      }
      // The selected day still reads on the orange.
      expect(day.text.style!.color, theme.extension<RvmPalette>()!.onPrimary);
    });

    testWidgets('$name: at x1 the days keep the theme style', (tester) async {
      await _open(tester, theme: theme, scale: 1, fitted: true);
      expect(_brokenDays(tester), isEmpty);
      final day = tester.renderObject<RenderParagraph>(find.text('20'));
      expect(day.text.style!.fontSize, RvmType.bodySm.fontSize);
      expect(day.textScaler.scale(10), 10);
    });
  }
}
