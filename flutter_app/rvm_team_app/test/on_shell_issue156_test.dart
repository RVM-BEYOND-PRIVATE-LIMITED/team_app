// team_app #156 (review of the flip, plan steps 5 and 6): what is drawn on
// the shell (#0E0D0C light, #070606 dark) must read there in both themes.
// The app theme gives a plain IconButton and TextButton the text colour,
// which in light mode is the shell's own near-black (1.03:1), so the Team
// headers put their content under on-shell button themes (TeamOnShell).
// Icons need 3:1 (WCAG 1.4.11), words 4.5:1 (WCAG 1.4.3).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// The colour a Text or Icon is drawn in: the style of the RichText it
/// paints (an Icon draws its glyph as a RichText too), with inherited
/// DefaultTextStyle and IconTheme already applied.
Color _drawn(WidgetTester tester, Finder finder) {
  final rich = find.descendant(
      of: finder, matching: find.byType(RichText), matchRoot: true);
  final color = tester.widget<RichText>(rich.first).text.style?.color;
  expect(color, isNotNull, reason: '$finder draws no colour');
  return color!;
}

/// [color] composited on [background] (a translucent colour reads as what
/// it shows over).
Color _over(Color color, Color background) =>
    Color.alphaBlend(color, background);

void main() {
  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final theme = dark ? RvmTheme.dark() : RvmTheme.light();
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$name: header buttons draw on the shell', () {
      Widget header({bool busy = false}) => TeamPageHeader(
            title: 'TCK-0042',
            subtitle: const Text('Support ticket'),
            actions: [
              // Written like the ticket's "Assign" (ticket_screen.dart):
              // a plain IconButton, no colour of its own.
              IconButton(
                  tooltip: 'Assign',
                  onPressed: busy ? null : () {},
                  icon: const Icon(Icons.person_add_alt)),
              TextButton(
                  onPressed: busy ? null : () {}, child: const Text('Edit')),
              const Icon(Icons.lock_rounded),
            ],
          );

      testWidgets('a plain IconButton, TextButton and Icon read',
          (tester) async {
        await tester.pumpWidget(
            MaterialApp(theme: theme, home: Scaffold(body: header())));
        final icon = _drawn(tester, find.byIcon(Icons.person_add_alt));
        expect(icon, p.onShell);
        expect(_contrast(icon, p.shell), greaterThanOrEqualTo(3));
        final words = _drawn(tester, find.text('Edit'));
        expect(words, p.onShell);
        expect(_contrast(words, p.shell), greaterThanOrEqualTo(4.5));
        final plain = _drawn(tester, find.byIcon(Icons.lock_rounded));
        expect(plain, p.onShell);
        // The theme still draws the work area's buttons in the text colour.
        await tester.pumpWidget(MaterialApp(
            theme: theme,
            home: Scaffold(
                body: IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.person_add_alt)))));
        expect(_drawn(tester, find.byIcon(Icons.person_add_alt)), p.text);
      });

      testWidgets('disabled, they are shell-muted, still 3:1', (tester) async {
        await tester.pumpWidget(MaterialApp(
            theme: theme, home: Scaffold(body: header(busy: true))));
        for (final finder in [
          find.byIcon(Icons.person_add_alt),
          find.text('Edit'),
        ]) {
          final color = _drawn(tester, finder);
          expect(color, p.shellMuted, reason: '$finder');
          expect(_contrast(_over(color, p.shell), p.shell),
              greaterThanOrEqualTo(3),
              reason: '$finder');
        }
      });

      testWidgets('a TeamHeaderAction is on-shell, shell-muted when disabled',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: TeamPageHeader(title: 'Notifications', actions: [
              TeamHeaderAction(
                  icon: Icons.tune_rounded,
                  tooltip: 'Settings',
                  onPressed: () {}),
              const TeamHeaderAction(
                  icon: Icons.done_all_rounded, tooltip: 'Mark all read'),
            ]),
          ),
        ));
        final on = _drawn(tester, find.byIcon(Icons.tune_rounded));
        expect(on, p.onShell);
        expect(_contrast(on, p.shell), greaterThanOrEqualTo(3));
        final off = _drawn(tester, find.byIcon(Icons.done_all_rounded));
        expect(off, p.shellMuted);
        expect(_contrast(off, p.shell), greaterThanOrEqualTo(3));
      });
    });
  }
}
