import 'package:flutter/material.dart';

import 'brand_tokens.dart';

/// The largest text scale the date picker's day numbers are drawn at.
///
/// Flutter caps the day grid's text at 2.0x (calendar_date_picker.dart,
/// `_kDayPickerGridPortraitMaxScaleFactor`), but on a 320 px phone a day
/// cell is about 30 px wide: the dialog is 288 wide, the grid has 12 px on
/// each side and every day 4 px around it. Two digits of the theme's day
/// style (Inter 13/500, widest pair "30" 1.27 em) are 33 px at 2.0x, so
/// days 10 to 31 wrapped and showed only their first digit ("24" as "2").
/// At 1.6x they are 26.5 px, which fits; 1.6 is also the cap Flutter itself
/// puts on the whole dialog in landscape.
const double rvmDayMaxTextScale = 1.6;

/// A [showDatePicker] builder that keeps two-digit days whole at large text
/// (team_app #156 review). Above [rvmDayMaxTextScale] only the day numbers
/// get a smaller base size, so they are drawn at the size they have at that
/// scale; the header, the weekday row, the year list and the buttons keep
/// the reader's text size. At normal sizes nothing changes.
Widget rvmDatePickerFit(BuildContext context, Widget? child) {
  final picker = DatePickerTheme.of(context);
  final day = picker.dayStyle ?? RvmType.bodySm;
  final size = day.fontSize ?? RvmType.bodySm.fontSize!;
  // The grid's own clamp (2.0 in portrait; landscape clamps lower).
  final scale =
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2.0).scale(size) /
          size;
  if (scale <= rvmDayMaxTextScale) return child!;
  return DatePickerTheme(
    data: picker.copyWith(
        dayStyle: day.copyWith(fontSize: size * rvmDayMaxTextScale / scale)),
    child: child!,
  );
}

/// [showDatePicker] with [rvmDatePickerFit]: every date picker in the app
/// opens through this, so the day numbers stay readable at large text.
/// The parameters are the ones the app uses, passed on unchanged.
Future<DateTime?> showRvmDatePicker({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? currentDate,
  String? helpText,
}) =>
    showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      currentDate: currentDate,
      helpText: helpText,
      builder: rvmDatePickerFit,
    );
