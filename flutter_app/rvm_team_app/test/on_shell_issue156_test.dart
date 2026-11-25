// team_app #156 (review of the flip, plan steps 5 and 6): what is drawn on
// the shell (#0E0D0C light, #070606 dark) must read there in both themes.
// The app theme gives a plain IconButton and TextButton the text colour,
// which in light mode is the shell's own near-black (1.03:1), so the Team
// headers put their content under on-shell button themes (TeamOnShell).
// Icons need 3:1 (WCAG 1.4.11), words 4.5:1 (WCAG 1.4.3).

import 'dart:ui' as ui;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/auth/splash_screen.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

/// The fill of TeamSegmentedTabs' sliding thumb.
Color _thumb(WidgetTester tester) => (tester
        .widget<DecoratedBox>(find.byKey(TeamSegmentedTabs.thumbKey))
        .decoration as BoxDecoration)
    .color!;

/// An asset bundle with nothing in it: the brand mark needs no asset.
class _NoAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      throw FlutterError('no asset $key in this test');
}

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
        final icon = drawnColor(tester, find.byIcon(Icons.person_add_alt));
        expect(icon, p.onShell);
        expect(contrast(icon, p.shell), greaterThanOrEqualTo(3));
        final words = drawnColor(tester, find.text('Edit'));
        expect(words, p.onShell);
        expect(contrast(words, p.shell), greaterThanOrEqualTo(4.5));
        final plain = drawnColor(tester, find.byIcon(Icons.lock_rounded));
        expect(plain, p.onShell);
        // The theme still draws the work area's buttons in the text colour.
        await tester.pumpWidget(MaterialApp(
            theme: theme,
            home: Scaffold(
                body: IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.person_add_alt)))));
        expect(drawnColor(tester, find.byIcon(Icons.person_add_alt)), p.text);
      });

      testWidgets('disabled, they are shell-muted, still 3:1', (tester) async {
        await tester.pumpWidget(MaterialApp(
            theme: theme, home: Scaffold(body: header(busy: true))));
        for (final finder in [
          find.byIcon(Icons.person_add_alt),
          find.text('Edit'),
        ]) {
          final color = drawnColor(tester, finder);
          expect(color, p.shellMuted, reason: '$finder');
          expect(
              contrast(over(color, p.shell), p.shell), greaterThanOrEqualTo(3),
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
        final on = drawnColor(tester, find.byIcon(Icons.tune_rounded));
        expect(on, p.onShell);
        expect(contrast(on, p.shell), greaterThanOrEqualTo(3));
        final off = drawnColor(tester, find.byIcon(Icons.done_all_rounded));
        expect(off, p.shellMuted);
        expect(contrast(off, p.shell), greaterThanOrEqualTo(3));
      });
    });

    group('$name: the shell bands follow the theme', () {
      testWidgets('page header and its collapsed band are the flat shell',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: CustomScrollView(slivers: [
              const TeamCollapsingHeader(
                title: 'Inbox',
                contentHeight: 140,
                expanded: TeamPageHeader(title: 'Inbox expanded'),
              ),
              SliverList.builder(
                  itemCount: 40,
                  itemBuilder: (_, i) =>
                      SizedBox(height: 60, child: Text('$i'))),
            ]),
          ),
        ));
        expect(fillAbove(tester, find.text('Inbox expanded')), p.shell);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.text('Inbox expanded'), findsNothing);
        // Collapsed, the band sits behind the compact bar (a Stack sibling).
        final band = tester
            .widgetList<Container>(find.descendant(
                of: find.byType(TeamCollapsingHeader),
                matching: find.byType(Container)))
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .first;
        expect(band.gradient, isNull);
        expect(band.color, p.shell);
      });

      testWidgets('the splash is the flat shell', (tester) async {
        await tester
            .pumpWidget(MaterialApp(theme: theme, home: const SplashScreen()));
        expect(fillAbove(tester, find.text('Team RVM')), p.shell);
      });

      testWidgets('TeamPill.dark is the kit inverse pill', (tester) async {
        await tester.pumpWidget(MaterialApp(
            theme: theme,
            home: const Scaffold(
                body: Center(
                    child: TeamPill(label: 'Paid', tone: TeamPillTone.dark)))));
        final fill = fillAbove(tester, find.text('Paid'));
        expect(fill, p.inverse);
        final words = drawnColor(tester, find.text('Paid'));
        expect(words, p.onInverse);
        expect(contrast(words, fill), greaterThanOrEqualTo(4.5));
        // It stands out from the work area in both themes (the old ironwood
        // fill was 1.03:1 on the dark work area).
        expect(contrast(fill, p.bg), greaterThanOrEqualTo(3));
      });

      testWidgets('the selected on-dark segment count is the shell pill',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: ColoredBox(
              color: p.shell,
              child: TeamSegmentedTabs(
                labels: const ['Pending', 'Done'],
                counts: const ['4', '9'],
                selectedIndex: 0,
                onChanged: (_) {},
                onDark: true,
              ),
            ),
          ),
        ));
        // The thumb slides under the tabs (plan step 8), so it is a sibling
        // of the words, not a box above them.
        final thumb = _thumb(tester);
        expect(thumb, p.onShell);
        final pill = fillAbove(tester, find.text('4'));
        expect(pill, p.shell);
        expect(contrast(pill, thumb), greaterThanOrEqualTo(3));
        expect(contrast(drawnColor(tester, find.text('4')), pill),
            greaterThanOrEqualTo(4.5));
      });
    });

    // The sites the flip moved off p.canvas (near-black in dark mode, the
    // #156 dark-mode bug; build plan 1.4). A regression to p.canvas, or to
    // any colour that does not read on the shell, fails here.
    group('$name: on-shell sites of the shared widgets', () {
      testWidgets('page header: back, eyebrow, title, subtitle, header pill',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          initialRoute: '/probe',
          routes: {
            '/': (_) => const SizedBox(),
            '/probe': (_) => const Scaffold(
                  body: TeamPageHeader(
                    title: 'Attendance correction',
                    eyebrow: 'Requests',
                    subtitle: Text('Pick the day'),
                    footer: TeamHeaderPill(label: 'SALES EXECUTIVE'),
                  ),
                ),
          },
        ));
        await tester.pumpAndSettle();
        final band = fillAbove(tester, find.text('Attendance correction'));
        expect(band, p.shell);
        expectReads(tester, find.byIcon(Icons.arrow_back_ios_new_rounded),
            roles: [p.onShell], background: band, min: 3);
        expectReads(tester, find.text('Attendance correction'),
            roles: [p.onShell], background: band, min: 4.5);
        // Eyebrow and subtitle: shell-muted (components.html `.hero .muted`;
        // plan step 9).
        for (final words in ['REQUESTS', 'Pick the day']) {
          expectReads(tester, find.text(words),
              roles: [p.shellMuted], background: band, min: 4.5);
        }
        // The role pill: the kit's `.hero .pill`, on-shell words on
        // shell-surface-2 (plan step 9; it was on-primary on the orange).
        final pill = fillAbove(tester, find.text('SALES EXECUTIVE'));
        expect(pill, p.shellSurface2);
        expectReads(tester, find.text('SALES EXECUTIVE'),
            roles: [p.onShell], background: pill, min: 4.5);
      });

      testWidgets('compact bar: title, actions and the brand mark',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: CustomScrollView(slivers: [
              TeamCollapsingHeader(
                title: 'Home',
                contentHeight: 140,
                actions: [
                  TeamHeaderAction(
                      icon: Icons.notifications_none_rounded,
                      tooltip: 'Notifications',
                      badge: true,
                      onPressed: () {}),
                  const Icon(Icons.refresh_rounded),
                ],
                expanded: const TeamPageHeader(title: 'Home expanded'),
              ),
              SliverList.builder(
                  itemCount: 40,
                  itemBuilder: (_, i) =>
                      SizedBox(height: 60, child: Text('row $i'))),
            ]),
          ),
        ));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.text('Home expanded'), findsNothing);
        expectReads(tester, find.text('Home'),
            roles: [p.onShell], background: p.shell, min: 4.5);
        for (final icon in [
          Icons.notifications_none_rounded,
          Icons.refresh_rounded,
        ]) {
          expectReads(tester, find.byIcon(icon),
              roles: [p.onShell], background: p.shell, min: 3);
        }
        // The badge dot is the orange with a shell ring.
        final dot = tester
            .widgetList<Container>(find.descendant(
                of: find.byType(TeamHeaderAction),
                matching: find.byType(Container)))
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .firstWhere((d) => d.color == p.primary);
        expect((dot.border! as Border).top.color, p.shell);
        expect(contrast(p.primary, p.shell), greaterThanOrEqualTo(3));
      });

      testWidgets('TeamBrandMark is the vector logo, orange on the shell',
          (tester) async {
        // No asset is needed any more (plan step 9: RvmLogo in core_ui), so
        // an empty bundle cannot turn it into a fallback icon.
        const key = ValueKey('mark');
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: DefaultAssetBundle(
            bundle: _NoAssets(),
            child: const Scaffold(
              body: TeamPageHeader(
                  title: 'Home',
                  actions: [RepaintBoundary(key: key, child: TeamBrandMark())]),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(RvmLogo), findsOneWidget);
        expect(find.byType(Image), findsNothing);
        expect(tester.getSize(find.byType(RvmLogo)).width, RvmLogo.hero);
        final boundary =
            tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        final rgba = await tester.runAsync(() async {
          final image = await boundary.toImage();
          final data =
              await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          final w = image.width;
          image.dispose();
          // The r's stem (drawing 20, 100) at 72 px wide.
          const s = RvmLogo.hero / 495.83;
          final i = ((100 * s).round() * w + (20 * s).round()) * 4;
          return Color.fromARGB(data!.getUint8(i + 3), data.getUint8(i),
              data.getUint8(i + 1), data.getUint8(i + 2));
        });
        expect(rgba, p.primary);
        expect(contrast(p.primary, p.shell), greaterThanOrEqualTo(3));
      });

      testWidgets('on-dark segmented tabs and the on-dark pill',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: ColoredBox(
              color: p.shell,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TeamSegmentedTabs(
                  labels: const ['Pending', 'Done'],
                  counts: const ['4', '9'],
                  selectedIndex: 0,
                  onChanged: (_) {},
                  onDark: true,
                ),
                const TeamPill(
                    label: 'AES-256 Encrypted',
                    tone: TeamPillTone.onDark,
                    icon: Icons.lock_rounded),
              ]),
            ),
          ),
        ));
        // Selected: shell words on the on-shell thumb.
        final thumb = _thumb(tester);
        expect(thumb, p.onShell);
        expectReads(tester, find.text('Pending'),
            roles: [p.shell], background: thumb, min: 4.5);
        // Unselected: shell-muted on the shell-surface track.
        final track = over(fillAbove(tester, find.text('Done')), p.shell);
        expect(track, p.shellSurface);
        expectReads(tester, find.text('Done'),
            roles: [p.shellMuted], background: track, min: 4.5);
        final count = over(fillAbove(tester, find.text('9')), track);
        expectReads(tester, find.text('9'),
            roles: [p.onShell], background: count, min: 4.5);
        // The on-dark pill on the shell.
        final pill =
            over(fillAbove(tester, find.text('AES-256 Encrypted')), p.shell);
        expectReads(tester, find.text('AES-256 Encrypted'),
            roles: [p.onShell], background: pill, min: 4.5);
        expectReads(tester, find.byIcon(Icons.lock_rounded),
            roles: [p.onShell], background: pill, min: 3);
      });

      testWidgets('splash: logo and title, no spinner', (tester) async {
        await tester
            .pumpWidget(MaterialApp(theme: theme, home: const SplashScreen()));
        await tester.pump(RvmMotion.slow);
        expectReads(tester, find.text('Team RVM'),
            roles: [p.onShell], background: p.shell, min: 4.5);
        // The logo orange reads on the shell at full and at the bottom of
        // its breath (plan step 13: no spinner, the logo breathes).
        expect(contrast(p.primary, p.shell), greaterThanOrEqualTo(3));
        final dimmest =
            over(p.primary.withValues(alpha: SplashScreen.breathDim), p.shell);
        expect(contrast(dimmest, p.shell), greaterThanOrEqualTo(3));
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(RvmLogo), findsOneWidget);
      });
    });
  }
}
