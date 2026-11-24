// team_app #156, build plan step 5 (the flip): the old palette names now
// alias the rvm-ds@1 roles, so a fill that was clay or green is orange or
// the text colour, light or dark with the theme. These checks pin that the
// shared pieces still pick content that reads on their fill, in light and
// dark: WCAG AA 4.5:1 for their words.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Future<void> _pump(WidgetTester tester, Widget child, {required bool dark}) =>
    tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 320, child: child)),
      ),
    ));

/// The fill of the nearest decorated box above [finder].
Color _fillAbove(WidgetTester tester, Finder finder) {
  for (final c in tester.widgetList<Container>(
      find.ancestor(of: finder, matching: find.byType(Container)))) {
    final d = c.decoration;
    if (d is BoxDecoration && d.color != null) return d.color!;
  }
  for (final c in tester.widgetList<AnimatedContainer>(
      find.ancestor(of: finder, matching: find.byType(AnimatedContainer)))) {
    final d = c.decoration;
    if (d is BoxDecoration && d.color != null) return d.color!;
  }
  throw StateError('no filled box above $finder');
}

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$theme: HomePunchButton', () {
      final now = DateTime.now();
      final states = {
        // label to find: (onDuty, lastPunchAt, expected fill)
        'Punch In': (false, now.subtract(const Duration(hours: 1)), p.primary),
        'Punch Out': (true, now.subtract(const Duration(hours: 1)), p.inverse),
        'Punch Out in': (true, now, p.surface2),
      };
      for (final MapEntry(key: label, value: (onDuty, last, fill))
          in states.entries) {
        testWidgets('"$label" reads on its fill', (tester) async {
          await _pump(
              tester,
              HomePunchButton(
                onDuty: onDuty,
                busy: false,
                lastPunchAt: last,
                onDutySince:
                    onDuty ? now.subtract(const Duration(minutes: 28)) : null,
                onPressed: () {},
              ),
              dark: dark);
          await tester.pump();
          final text = find.textContaining(label);
          expect(text, findsOneWidget);
          final words = tester.widget<Text>(text).style!.color!;
          expect(_fillAbove(tester, text), fill);
          expect(_contrast(words, fill), greaterThanOrEqualTo(4.5));
          // Green is WhatsApp-only (kit README "Colours").
          expect(fill, isNot(p.whatsapp));
        });
      }
    });

    group('$theme: TeamPrimaryButton content follows the fill', () {
      final fills = {
        'orange (default)': null,
        'dark pill': p.inverse,
        'muted grey': p.muted,
        'crimson': p.danger,
      };
      for (final MapEntry(key: name, value: fill) in fills.entries) {
        testWidgets(name, (tester) async {
          await _pump(
              tester,
              TeamPrimaryButton(
                  label: 'Go',
                  icon: Icons.add_rounded,
                  color: fill,
                  onPressed: () {}),
              dark: dark);
          final button = tester.widget<FilledButton>(find.byType(FilledButton));
          final style = button.style!;
          final bg = style.backgroundColor!.resolve({})!;
          final fg = style.foregroundColor!.resolve({})!;
          expect(bg, fill ?? p.primary);
          expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5),
              reason: '$name: $fg on $bg');
          final icon = tester.widget<Icon>(find.byIcon(Icons.add_rounded));
          expect(icon.color, fg);
        });
      }
    });

    testWidgets('$theme: TeamNotice words read on its tint', (tester) async {
      for (final tone in [TeamPillTone.clay, TeamPillTone.orange]) {
        await _pump(tester,
            TeamNotice(tone: tone, title: 'Device', text: 'Use your phone.'),
            dark: dark);
        final fill = _fillAbove(tester, find.text('Device'));
        expect(fill, p.primaryTint, reason: '$tone');
        for (final words in ['Device', 'Use your phone.']) {
          final color = tester.widget<Text>(find.text(words)).style!.color!;
          expect(_contrast(color, fill), greaterThanOrEqualTo(4.5),
              reason: '$tone $words');
        }
      }
    });

    testWidgets('$theme: TeamPill words read on every light-area tone',
        (tester) async {
      for (final tone in [
        TeamPillTone.neutral,
        TeamPillTone.clay,
        TeamPillTone.orange,
        TeamPillTone.success,
        TeamPillTone.warning,
        TeamPillTone.danger,
        TeamPillTone.info,
      ]) {
        await _pump(tester, TeamPill(label: 'Pill', tone: tone), dark: dark);
        final color = tester.widget<Text>(find.text('Pill')).style!.color!;
        final fill = _fillAbove(tester, find.text('Pill'));
        expect(_contrast(color, fill), greaterThanOrEqualTo(4.5),
            reason: '$tone: $color on $fill');
        // Orange is never small text (kit README rule 2).
        expect(color, isNot(p.primary), reason: '$tone');
      }
    });
  }
}
