// team_app #156, build plan step 5 (the flip): the old palette names now
// alias the rvm-ds@1 roles, so a fill that was clay or green is orange or
// the text colour, light or dark with the theme. These checks pin that the
// shared pieces still pick content that reads on their fill, in light and
// dark: WCAG AA 4.5:1 for their words.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/fees/outcome/outcome_sheet.dart';
import 'package:rvm_team_app/features/helpdesk/helpdesk_screen.dart';
import 'package:rvm_team_app/features/home/home_screen.dart';
import 'package:rvm_team_app/features/my_team/my_team_screen.dart';
import 'package:rvm_team_app/features/work/faculty_indicators_screen.dart';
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

/// What the Home punch button paints under its words: the fade's two stops
/// while the fade shows, its flat fill otherwise (home_screen.dart
/// `_PunchFill`: a flat AnimatedContainer under an AnimatedOpacity fade).
List<Color> _punchFills(WidgetTester tester) {
  final under = find.byType(HomePunchButton);
  final fade =
      find.descendant(of: under, matching: find.byType(AnimatedOpacity));
  if (tester.widget<AnimatedOpacity>(fade).opacity == 1) {
    final box = tester.widget<DecoratedBox>(
        find.descendant(of: fade, matching: find.byType(DecoratedBox)));
    return (box.decoration as BoxDecoration).gradient!.colors;
  }
  return [
    for (final c in tester.widgetList<AnimatedContainer>(
        find.descendant(of: under, matching: find.byType(AnimatedContainer))))
      if (c.decoration case BoxDecoration(:final color?)) color,
  ];
}

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$theme: HomePunchButton', () {
      final now = DateTime.now();
      // Plan step 14: punch in is the orange fade (its words are checked
      // on both stops), on duty the dark pill, the cooldown the grey.
      final states = {
        // label to find: (onDuty, lastPunchAt, what is painted under it)
        'Punch In': (
          false,
          now.subtract(const Duration(hours: 1)),
          [p.primaryFrom, p.primaryTo]
        ),
        'Punch Out': (
          true,
          now.subtract(const Duration(hours: 1)),
          [p.inverse]
        ),
        'Punch Out in': (true, now, [p.surface2]),
      };
      for (final MapEntry(key: label, value: (onDuty, last, fills))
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
          expect(_punchFills(tester), fills);
          for (final fill in fills) {
            expect(_contrast(words, fill), greaterThanOrEqualTo(4.5));
            // Green is WhatsApp-only (kit README "Colours").
            expect(fill, isNot(p.whatsapp));
          }
        });
      }
    });

    group('$theme: TeamPrimaryButton content follows the fill', () {
      // Plan step 7: without a colour it is the orange fade, and the crimson
      // is the crimson fade (README rule 3), so the words are checked on
      // both stops of the fade they sit on; a flat fill on itself.
      final fills = {
        'orange fade (default)': (null, [p.primaryFrom, p.primaryTo]),
        'dark pill': (p.inverse, [p.inverse]),
        'muted grey': (p.muted, [p.muted]),
        'crimson fade': (p.danger, [p.dangerFrom, p.dangerTo]),
      };
      for (final MapEntry(key: name, value: (fill, painted)) in fills.entries) {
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
          final fg = button.style!.foregroundColor!.resolve({})!;
          final fade = tester
              .widgetList<DecoratedBox>(find.descendant(
                  of: find.byType(FilledButton),
                  matching: find.byType(DecoratedBox)))
              .map((b) => b.decoration)
              .whereType<BoxDecoration>()
              .map((d) => d.gradient)
              .whereType<LinearGradient>()
              .firstOrNull;
          final shown =
              fade?.colors ?? [button.style!.backgroundColor!.resolve({})!];
          expect(shown, painted);
          for (final bg in shown) {
            expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5),
                reason: '$name: $fg on $bg');
          }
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

    testWidgets('$theme: the chosen outcome is marked in the text colour',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
              child: FollowupOutcomeSheet(clock: () => DateTime(2026, 11, 13))),
        ),
      ));
      await tester.tap(find.text('Answered'));
      await tester.pumpAndSettle();
      final card = tester.widget<TeamCard>(find.ancestor(
          of: find.text('Answered'), matching: find.byType(TeamCard)));
      final fill = card.color!;
      expect(fill, p.primaryTint);
      // The ring and the radio: 3:1 on the tint (the orange was 2.37:1).
      final radio = tester
          .widget<Icon>(find.byIcon(Icons.radio_button_checked_rounded))
          .color!;
      for (final mark in [card.borderColor!, radio]) {
        expect(mark, p.text);
        expect(_contrast(mark, fill), greaterThanOrEqualTo(3));
      }
    });

    testWidgets('$theme: states told apart by colour alone have their own pill',
        (tester) async {
      // Since the flip good and warning text are the text colour (colour
      // meanings to confirm, plan section 10 question 1), so these states
      // differ by the kit pill's fill and border instead.
      Future<(Color, Color)> look(TeamPillTone tone) async {
        await _pump(tester, TeamPill(label: 'x', tone: tone), dark: dark);
        final box = tester
            .widget<Container>(find.ancestor(
                of: find.text('x'), matching: find.byType(Container)))
            .decoration! as BoxDecoration;
        return (box.color!, (box.border! as Border).top.color);
      }

      for (final (what, tones) in [
        (
          'helpdesk Open / In progress / Resolved',
          [
            for (final s in ['open', 'in_progress', 'resolved'])
              helpdeskStatusLook(s).$2
          ]
        ),
        (
          'My Team In / Done / On leave / Not in',
          [
            for (final s in ['in', 'done', 'on_leave', 'absent'])
              teamTodayLook(s).$2
          ]
        ),
        (
          'attendance 80%+ / 65-79% / below 65%',
          [
            for (final pct in [92.0, 70.0, 40.0]) attendanceHealthTone(pct)
          ]
        ),
      ]) {
        final looks = [for (final t in tones) await look(t)];
        expect(looks.toSet(), hasLength(looks.length), reason: what);
      }
      // The words stay the real ones.
      expect(helpdeskStatusLook('in_progress').$1, 'In progress');
      expect(teamTodayLook('on_leave').$1, 'On leave');
    });
  }
}
