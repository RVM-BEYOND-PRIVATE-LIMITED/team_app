// showRvmDatePicker / rvmDatePickerFit (team_app #156 review of plan step
// 6): above the 1.6x day cap only the day numbers get a smaller base size.
// The drawn fit in the real fonts is checked in the app
// (test/real_fonts/date_picker_fit_issue156_test.dart).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The day style the picker under [rvmDatePickerFit] reads at [scale].
Future<TextStyle?> _dayStyleAt(WidgetTester tester, double scale) async {
  TextStyle? seen;
  await tester.pumpWidget(MaterialApp(
    theme: RvmTheme.light(),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Builder(
        builder: (context) => rvmDatePickerFit(
          context,
          Builder(builder: (context) {
            seen = DatePickerTheme.of(context).dayStyle;
            return const SizedBox();
          }),
        ),
      ),
    ),
  ));
  return seen;
}

void main() {
  final themeDay = RvmTheme.light().datePickerTheme.dayStyle!;

  testWidgets('up to the cap the theme day style is used as it is',
      (tester) async {
    for (final scale in [1.0, 1.3, rvmDayMaxTextScale]) {
      expect(await _dayStyleAt(tester, scale), themeDay, reason: '$scale');
    }
  });

  testWidgets('above it the days are drawn at the cap', (tester) async {
    // Flutter clamps the grid at 2.0, so x2 and x3 both draw at 2.0.
    for (final scale in [2.0, 3.0]) {
      final day = (await _dayStyleAt(tester, scale))!;
      expect(day.fontSize! * 2.0,
          closeTo(themeDay.fontSize! * rvmDayMaxTextScale, 1e-9),
          reason: '$scale');
      expect(day.fontWeight, themeDay.fontWeight);
      expect(day.fontFamily, themeDay.fontFamily);
    }
    final between = (await _dayStyleAt(tester, 1.8))!;
    expect(between.fontSize! * 1.8,
        closeTo(themeDay.fontSize! * rvmDayMaxTextScale, 1e-9));
  });
}
