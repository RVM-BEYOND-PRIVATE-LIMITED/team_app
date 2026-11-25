// team_app #156, plan step 19: the Punch screen's words in the app's real
// fonts on the narrowest phone (320 px), at normal and at large text.
//
// - The live clock is JetBrains Mono: every time of day is one width, so
//   the seconds tick without the line moving (in Inter, the body font,
//   "11:11:11" is narrower than "10:04:05"); and it stays on one line at
//   text x3 instead of breaking at a colon ("10:04:" / "05", seen in the
//   step's x3 render).
// - The day's headline wraps between words, never inside one ("Punche" /
//   "d in", seen there too: "punched" is wider than the card at x3); the
//   month's tiles keep each label on one line.
// - #156 review: "Punch unavailable on this phone" (the dialog of a phone
//   that may not punch) wraps between words at x3 ("Punch un" /
//   "available" before), and stays inside the phone with Report to HR.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/features/attendance/bloc/punch_bloc.dart';
import 'package:rvm_team_app/features/attendance/punch_screen.dart';
import 'package:rvm_team_app/injection.dart';

class _MockPunchBloc extends MockBloc<PunchEvent, PunchState>
    implements PunchBloc {}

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

/// The width [text] takes in [style] at 100 %.
double _width(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

PunchState _day(
        {required bool onDuty,
        AttendanceDevice device = const AttendanceDevice(
            thisPhone: 'own', hasRegisteredPhone: true)}) =>
    PunchState(
      status: LoadStatus.success,
      data: MyAttendance(
        linked: true,
        branch: const AttendanceBranch(
            id: 'b1', name: '[Centre]', radiusM: 200, configured: true),
        shift: const AttendanceShift(start: '09:30', end: '18:30'),
        device: device,
        today: PunchToday(
          day: '2026-11-20',
          punchedIn: onDuty,
          done: false,
          punches: [
            AttendancePunch(kind: 'in', at: DateTime(2026, 11, 20, 9, 31)),
          ],
        ),
        days: const [
          AttendanceMonthDay(day: '2026-11-18', status: 'half_day'),
          AttendanceMonthDay(day: '2026-11-19', status: 'absent'),
        ],
      ),
    );

void main() {
  late _MockPunchBloc bloc;

  setUp(() async {
    await getIt.reset();
    bloc = _MockPunchBloc();
    getIt.registerFactory<PunchBloc>(() => bloc);
  });

  tearDown(() => getIt.reset());

  test('the clock\'s figures are one width in JetBrains Mono, not in Inter',
      () {
    final mono = RvmType.mono.copyWith(fontSize: RvmType.h2.fontSize);
    final inter = RvmType.body.copyWith(fontSize: RvmType.h2.fontSize);
    expect(_width('11:11:11', mono), _width('10:04:05', mono));
    expect(_width('11:11:11', mono), _width('00:00:00', mono));
    expect(_width('11:11:11', inter), isNot(_width('10:04:05', inter)));
  });

  for (final scale in [1.0, 3.0]) {
    testWidgets(
        '320 px at text x${scale.round()}: the clock on one line, whole '
        'words in the headline and the tiles', (tester) async {
      var now = DateTime(2026, 11, 25, 10, 4, 5);
      when(() => bloc.state).thenReturn(_day(onDuty: false));
      // Tall enough that the list builds the tiles at x3 as well.
      tester.view.physicalSize = const Size(320, 6000);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
          theme: RvmTheme.light(), home: PunchScreen(clock: () => now)));
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(_lines(tester, find.text('10:04:05')), ['10:04:05']);
      final before = tester.getRect(find.text('10:04:05'));
      now = DateTime(2026, 11, 25, 11, 11, 11);
      await tester.pump(const Duration(seconds: 1));
      expect(_lines(tester, find.text('11:11:11')), ['11:11:11']);
      // The line does not move as the figures change.
      expect(tester.getRect(find.text('11:11:11')), before);

      const headline = 'Not punched in';
      final words = headline.split(' ');
      for (final line in _lines(tester, find.text(headline))) {
        expect(line.split(' ').every(words.contains), isTrue,
            reason: '$headline broke into "$line"');
      }
      for (final label in ['PRESENT', 'HALF-DAY', 'ABSENT', 'OFF-DAYS']) {
        expect(_lines(tester, find.text(label)), [label], reason: label);
      }
    });
  }

  for (final dark in [false, true]) {
    testWidgets(
        '${dark ? 'dark' : 'light'}, 320 x 568 at text x3: "Punch '
        'unavailable on this phone" in whole words, Report to HR in view',
        (tester) async {
      when(() => bloc.state).thenReturn(_day(
          onDuty: false,
          device: const AttendanceDevice(
              thisPhone: 'revoked', hasRegisteredPhone: true)));
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          home: PunchScreen(clock: () => DateTime(2026, 11, 25, 10, 4, 5))));
      await tester.pump();
      await tester.ensureVisible(find.text('Punch unavailable'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Punch unavailable'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      const title = 'Punch unavailable on this phone';
      final words = title.split(' ');
      final lines = _lines(tester, find.text(title));
      expect(lines.length, greaterThan(1));
      for (final line in lines) {
        expect(line.split(' ').every(words.contains), isTrue,
            reason: '$title broke into "$line"');
      }
      final report = tester.getRect(find.text('Report to HR'));
      expect(report.top, greaterThanOrEqualTo(0));
      expect(report.bottom, lessThanOrEqualTo(568));
      expect(report.right, lessThanOrEqualTo(320));
    });
  }
}
