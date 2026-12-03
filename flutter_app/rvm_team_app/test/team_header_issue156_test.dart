// team_app #156, build plan step 9: the header chrome on rvm-ds@1. The
// summary block (components.html `.hero`), the page header on it, the
// collapsing header and its compact app bar (`.appbar` root-with-logo),
// the header action, pill and back button, the stat row (`.stats`), and the
// scroll-linked collapse, which must keep working (header_branding_test.dart
// pins it too). Everything on the shell reads in light and dark.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

Future<void> _pump(WidgetTester tester, Widget body,
        {bool dark = false, double scale = 1}) =>
    tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: Scaffold(body: body),
        ),
      ),
    ));

/// A tab screen: the collapsing header over a long list.
Widget _tab({
  double contentHeight = 140,
  Widget expanded = const TeamPageHeader(title: 'Inbox expanded'),
  List<Widget> actions = const [],
}) =>
    CustomScrollView(slivers: [
      TeamCollapsingHeader(
        title: 'Inbox',
        contentHeight: contentHeight,
        actions: actions,
        expanded: expanded,
      ),
      SliverList.builder(
          itemCount: 60,
          itemBuilder: (_, i) => SizedBox(height: 60, child: Text('row $i'))),
    ]);

/// The collapsing header's band (its first decorated box).
BoxDecoration _band(WidgetTester tester) => tester
    .widgetList<Container>(find.descendant(
        of: find.byType(TeamCollapsingHeader),
        matching: find.byType(Container)))
    .map((c) => c.decoration)
    .whereType<BoxDecoration>()
    .first;

/// The collapsing header's box (a sliver itself, so its first box below).
Rect _header(WidgetTester tester) => tester.getRect(find
    .descendant(
        of: find.byType(TeamCollapsingHeader), matching: find.byType(ClipRect))
    .first);

ButtonStyle _iconStyle(WidgetTester tester, IconData icon) => tester
    .widget<IconButton>(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)))
    .style!;

void main() {
  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$name: TeamSummaryBlock (components.html .hero)', () {
      testWidgets('shell, bottom corners 26, padding 8/20/24, rows 16 apart',
          (tester) async {
        await _pump(
            tester,
            const TeamSummaryBlock(children: [
              SizedBox(key: ValueKey('a'), height: 10, width: 10),
              SizedBox(key: ValueKey('b'), height: 10, width: 10),
            ]),
            dark: dark);
        final box = tester
            .widget<Container>(find
                .ancestor(
                    of: find.byKey(const ValueKey('a')),
                    matching: find.byType(Container))
                .first)
            .decoration! as BoxDecoration;
        expect(box.color, p.shell);
        expect(box.gradient, isNull);
        expect(box.borderRadius,
            const BorderRadius.vertical(bottom: Radius.circular(26)));
        final block = tester.getRect(find.byType(TeamSummaryBlock));
        final a = tester.getRect(find.byKey(const ValueKey('a')));
        final b = tester.getRect(find.byKey(const ValueKey('b')));
        expect(a.top - block.top, 8);
        expect(a.left - block.left, 20);
        expect(b.top - a.bottom, 16);
        expect(block.bottom - b.bottom, 24);
      });

      testWidgets('kit buttons, avatars and icons inside take the shell look',
          (tester) async {
        await _pump(
            tester,
            TeamSummaryBlock(children: [
              TeamDarkButton(label: 'Open', onPressed: () {}),
              const TeamAvatar(name: 'Rohit Kumar', twoInitials: true),
              IconButton(onPressed: () {}, icon: const Icon(Icons.refresh)),
            ]),
            dark: dark);
        expect(drawnColor(tester, find.text('Open')), p.shell);
        expect(fillAbove(tester, find.text('RK')), p.onShell);
        expect(drawnColor(tester, find.byIcon(Icons.refresh)), p.onShell);
      });

      testWidgets('safeTop: under the status bar, light icons', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(padding: const EdgeInsets.only(top: 30)),
              child: const Scaffold(
                body: TeamSummaryBlock(
                    safeTop: true,
                    children: [SizedBox(key: ValueKey('a'), height: 10)]),
              ),
            ),
          ),
        ));
        expect(tester.getTopLeft(find.byKey(const ValueKey('a'))).dy, 30 + 8);
        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first);
        expect(region.value.statusBarIconBrightness, Brightness.light);
      });
    });

    group('$name: TeamPageHeader', () {
      testWidgets('title h2 on-shell; eyebrow and subtitle shell-muted',
          (tester) async {
        await _pump(
            tester,
            const TeamPageHeader(
                title: 'Notifications',
                eyebrow: 'My account',
                subtitle: Text('2 unread')),
            dark: dark);
        final title = tester
            .widget<RichText>(find.descendant(
                of: find.text('Notifications'),
                matching: find.byType(RichText)))
            .text
            .style!;
        expect(title.fontFamily, RvmType.displayFamily);
        expect(title.fontSize, 22);
        expect(title.color, p.onShell);
        expect(drawnColor(tester, find.text('MY ACCOUNT')), p.shellMuted);
        expect(drawnColor(tester, find.text('2 unread')), p.shellMuted);
        expect(contrast(p.shellMuted, p.shell), greaterThanOrEqualTo(4.5));
      });

      testWidgets('a back button when the route can pop: 48, "Back"',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          initialRoute: '/probe',
          routes: {
            '/': (_) => const Scaffold(body: Text('home')),
            '/probe': (_) =>
                const Scaffold(body: TeamPageHeader(title: 'Bank Details')),
          },
        ));
        await tester.pumpAndSettle();
        final back = find.byType(TeamHeaderBack);
        expect(tester.getSize(back), const Size(48, 48));
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(
            drawnColor(tester, find.byIcon(Icons.arrow_back_ios_new_rounded)),
            p.onShell);
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(find.text('home'), findsOneWidget);
      });
    });

    group('$name: TeamHeaderAction, TeamHeaderPill', () {
      testWidgets('in the block: 48, a shell-border ring, the badge dot',
          (tester) async {
        var taps = 0;
        await _pump(
            tester,
            TeamPageHeader(title: 'Home', actions: [
              TeamHeaderAction(
                  icon: Icons.notifications_none_rounded,
                  tooltip: 'Notifications',
                  badge: true,
                  onPressed: () => taps++),
            ]),
            dark: dark);
        expect(
            tester.getSize(find.byType(TeamHeaderAction)), const Size(48, 48));
        final style = _iconStyle(tester, Icons.notifications_none_rounded);
        expect(style.side!.resolve({})!.color, p.shellBorder);
        expect(style.shape!.resolve({}), isA<CircleBorder>());
        expect(style.iconSize!.resolve({}), 22);
        final dot = tester
            .widgetList<Container>(find.descendant(
                of: find.byType(TeamHeaderAction),
                matching: find.byType(Container)))
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .single;
        expect(dot.color, p.primary);
        expect((dot.border! as Border).top.color, p.shell);
        await tester.tap(find.byTooltip('Notifications'));
        expect(taps, 1);
      });

      testWidgets('pills: shell-surface-2, or the yellow good pill',
          (tester) async {
        await _pump(
            tester,
            const TeamPageHeader(
              title: 'Sales CRM',
              footer: Row(children: [
                TeamHeaderPill(label: 'SALES EXECUTIVE'),
                TeamHeaderPill(label: 'On shift', good: true),
              ]),
            ),
            dark: dark);
        for (final (label, fill, words) in [
          ('SALES EXECUTIVE', p.shellSurface2, p.onShell),
          ('On shift', p.accent, p.onAccent),
        ]) {
          expect(fillAbove(tester, find.text(label)), fill);
          expect(drawnColor(tester, find.text(label)), words);
          expect(contrast(words, fill), greaterThanOrEqualTo(4.5));
          expect(
              tester
                  .getSize(find.ancestor(
                      of: find.text(label),
                      matching: find.byType(TeamHeaderPill)))
                  .height,
              24);
        }
      });
    });

    group('$name: TeamStatRow (components.html .stats)', () {
      testWidgets('numbers, labels, dividers, the danger number, taps',
          (tester) async {
        final tapped = <String>[];
        await _pump(
            tester,
            TeamSummaryBlock(children: [
              TeamStatRow(stats: [
                TeamStat(
                    value: '14',
                    label: 'Due today',
                    onTap: () => tapped.add('due')),
                TeamStat(
                    value: '3',
                    label: 'Missed',
                    danger: true,
                    onTap: () => tapped.add('missed')),
                const TeamStat(value: '27', label: 'Callbacks'),
              ]),
            ]),
            dark: dark);
        final number = tester
            .widget<RichText>(find.descendant(
                of: find.text('14'), matching: find.byType(RichText)))
            .text
            .style!;
        expect(number.fontFamily, RvmType.displayFamily);
        expect(number.fontSize, 30);
        expect(number.color, p.onShell);
        final missed = drawnColor(tester, find.text('3'));
        expect(missed, p.dangerOnShell);
        expect(contrast(missed, p.shell), greaterThanOrEqualTo(4.5));
        expect(drawnColor(tester, find.text('Due today')), p.shellMuted);
        final dividers = tester
            .widgetList<DecoratedBox>(find.descendant(
                of: find.byType(TeamStatRow),
                matching: find.byType(DecoratedBox)))
            .map((b) => b.decoration)
            .whereType<BoxDecoration>()
            .where((d) => d.border != null)
            .toList();
        expect(dividers, hasLength(2));
        for (final d in dividers) {
          expect((d.border! as Border).right.color, p.shellBorder);
        }
        // The first cell has no left padding (`.stat:first-child`).
        expect(tester.getTopLeft(find.text('14')).dx,
            tester.getTopLeft(find.byType(TeamStatRow)).dx);
        await tester.tap(find.text('Missed'));
        await tester.tap(find.text('14'));
        expect(tapped, ['missed', 'due']);
      });
    });

    group('$name: TeamCollapsingHeader', () {
      testWidgets('rest: the summary block; collapsed: the 56 app bar',
          (tester) async {
        await _pump(
            tester,
            _tab(actions: [
              TeamHeaderAction(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onPressed: () {}),
            ]),
            dark: dark);
        expect(find.text('Inbox expanded'), findsOneWidget);
        expect(_header(tester).height, 140);
        expect(_band(tester).borderRadius,
            const BorderRadius.vertical(bottom: Radius.circular(26)));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(find.text('Inbox expanded'), findsNothing);
        expect(_header(tester).height, 56);
        expect(_band(tester).borderRadius,
            const BorderRadius.vertical(bottom: Radius.zero));
        // The compact bar: the logo (60) first, then the title, then the
        // actions, plain (no ring) in the app bar.
        final logo = tester.getRect(find.byType(RvmLogo));
        expect(logo.width, RvmLogo.compact);
        expect(logo.left, 16);
        expect(
            tester.getTopLeft(find.text('Inbox')).dx, greaterThan(logo.right));
        final title = tester
            .widget<RichText>(find.descendant(
                of: find.text('Inbox'), matching: find.byType(RichText)))
            .text
            .style!;
        expect(title.fontSize, 17);
        expect(title.fontWeight, FontWeight.w700);
        expect(title.color, p.onShell);
        expect(_iconStyle(tester, Icons.refresh_rounded).side, isNull);
        expect(
            drawnColor(tester, find.byIcon(Icons.refresh_rounded)), p.onShell);
      });

      testWidgets('the collapse follows the scroll', (tester) async {
        await _pump(tester, _tab(contentHeight: 156), dark: dark);
        double opacityOf(Finder f) => tester
            .widget<Opacity>(
                find.ancestor(of: f, matching: find.byType(Opacity)).first)
            .opacity;
        // A quarter of the 100 px range: the block fades, the bar is not in.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -25),
            touchSlopY: 0);
        await tester.pump();
        expect(_header(tester).height, 131);
        expect(opacityOf(find.text('Inbox expanded')), closeTo(0.65, 0.01));
        expect(find.text('Inbox'), findsNothing);
        expect(
            _band(tester).borderRadius!.resolve(TextDirection.ltr).bottomLeft,
            const Radius.circular(26 * 0.75));
        // Most of the way: the bar fades in.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -50),
            touchSlopY: 0);
        await tester.pump();
        expect(
            opacityOf(find.text('Inbox')), closeTo((0.75 - 0.35) / 0.65, 0.01));
      });

      testWidgets('a header taller than declared grows to fit (text x3)',
          (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _pump(
            tester,
            _tab(
              contentHeight: 100,
              expanded: const TeamPageHeader(
                title: 'Inbox expanded',
                eyebrow: 'Priority tasks',
                subtitle: Text('3 waiting'),
              ),
            ),
            dark: dark,
            scale: 3);
        expect(tester.takeException(), isNull);
        await tester.pump();
        final header = _header(tester);
        expect(header.height, greaterThan(100));
        // Every line of the header is inside it, none cut off.
        for (final words in ['PRIORITY TASKS', 'Inbox expanded', '3 waiting']) {
          expect(tester.getRect(find.text(words)).bottom,
              lessThanOrEqualTo(header.bottom),
              reason: words);
        }
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('the title row gives the title room (#156 review)', () {
    List<Widget> actions(int n) => [
          for (var i = 0; i < n; i++)
            TeamHeaderAction(
                icon: Icons.refresh_rounded, tooltip: 'a$i', onPressed: () {}),
        ];

    testWidgets('tight: logo top left, actions top right, title under',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(
          tester,
          Align(
            alignment: Alignment.topCenter,
            child: TeamPageHeader(
                title: 'Wall',
                subtitle: const Text('Feed'),
                actions: [const TeamBrandMark(), ...actions(3)]),
          ));
      final block = tester.getRect(find.byType(TeamPageHeader));
      final logo = tester.getRect(find.byType(RvmLogo));
      final title = tester.getRect(find.text('Wall'));
      expect(logo.left, block.left + 20);
      expect(tester.getRect(find.byTooltip('a2')).right, block.right - 20);
      // The title row starts 16 under the 48 high top row.
      expect(title.left, block.left + 20);
      expect(title.top, greaterThanOrEqualTo(block.top + 8 + 48 + 16));
      // It gets the whole width.
      final paragraph = tester.renderObject<RenderBox>(find
          .ancestor(of: find.text('Wall'), matching: find.byType(Column))
          .first);
      expect(paragraph.size.width, 280);
    });

    testWidgets('roomy: one row, the logo and actions after the title',
        (tester) async {
      await _pump(
          tester,
          Align(
            alignment: Alignment.topCenter,
            child: TeamPageHeader(
                title: 'Me', actions: [const TeamBrandMark(), ...actions(1)]),
          ));
      final logo = tester.getRect(find.byType(RvmLogo));
      final title = tester.getRect(find.text('Me'));
      final action = tester.getRect(find.byTooltip('a0'));
      expect(logo.left, greaterThan(title.right));
      expect(action.left, logo.right + 8);
      expect(logo.center.dy, closeTo(action.center.dy, 0.01));
    });

    testWidgets('answers intrinsic sizes (inside IntrinsicHeight)',
        (tester) async {
      await _pump(
          tester,
          IntrinsicHeight(
            child: TeamPageHeader(
                title: 'Wall', actions: [const TeamBrandMark(), ...actions(3)]),
          ));
      expect(tester.takeException(), isNull);
      expect(find.text('Wall'), findsOneWidget);
    });
  });

  testWidgets('TeamBrandMark: the vector logo, 72 wide in the block',
      (tester) async {
    await _pump(tester,
        const TeamPageHeader(title: 'Home', actions: [TeamBrandMark()]));
    expect(tester.getSize(find.byType(RvmLogo)),
        Size(RvmLogo.hero, RvmLogo.hero / RvmLogo.aspectRatio));
    expect(find.bySemanticsLabel('RVM'), findsOneWidget);
  });
}
