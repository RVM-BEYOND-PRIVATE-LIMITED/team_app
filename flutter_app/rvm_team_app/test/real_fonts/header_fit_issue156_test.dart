// team_app #156 review: the header's title is never squeezed to nothing.
// On the Wall tab at 320 x 568 and text x1, the 72 px logo plus the three
// 48 px actions staff with wall moderate or announce access get left the
// title 32 px, and "Wall" drew no letter. In the bundled fonts
// (flutter_test_config.dart in this folder), as the phone draws it.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';

List<Widget> _actions(int n) => [
      for (final (icon, tip) in [
        (Icons.shield_outlined, 'Wall desk'),
        (Icons.tune_rounded, 'Settings'),
        (Icons.refresh_rounded, 'Refresh'),
        (Icons.notifications_none_rounded, 'Notifications'),
      ].take(n))
        TeamHeaderAction(icon: icon, tooltip: tip, onPressed: () {}),
    ];

/// The Wall tab as wall_screen.dart builds it: the collapsing header with
/// the logo and [n] actions over a long list.
Widget _wall(int n, {double contentHeight = 143}) => Scaffold(
      body: CustomScrollView(slivers: [
        TeamCollapsingHeader(
          contentHeight: contentHeight,
          title: 'Wall',
          actions: _actions(n),
          expanded: TeamPageHeader(
            title: 'Wall',
            subtitle: const Text('Company feed, praise and announcements'),
            actions: [const TeamBrandMark(), ..._actions(n)],
          ),
        ),
        SliverList.builder(
            itemCount: 60,
            itemBuilder: (_, i) => SizedBox(height: 60, child: Text('row $i'))),
      ]),
    );

Future<void> _pump(WidgetTester tester, Widget screen,
    {double width = 320, double scale = 1, bool dark = false}) async {
  tester.view.physicalSize = Size(width, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(), home: screen));
  await tester.pump();
  expect(tester.takeException(), isNull);
}

/// [text] is drawn whole: not ellipsized, and as wide as it is.
void _whole(WidgetTester tester, Finder text, {String? reason}) {
  final p = tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)));
  expect(p.didExceedMaxLines, isFalse, reason: reason);
  final painter = TextPainter(
    text: p.text,
    textDirection: TextDirection.ltr,
    textScaler: p.textScaler,
    maxLines: 1,
  )..layout();
  final glyphs = p
      .getBoxesForSelection(TextSelection(
          baseOffset: 0, extentOffset: p.text.toPlainText().length))
      .fold(0.0, (sum, box) => sum + box.right - box.left);
  expect(glyphs, closeTo(painter.width, 0.5), reason: reason);
  painter.dispose();
}

Finder _expandedTitle() => find.descendant(
    of: find.byType(TeamPageHeader), matching: find.text('Wall'));

void main() {
  for (final dark in [false, true]) {
    for (final width in [320.0, 360.0, 412.0]) {
      testWidgets(
          'Wall staff at $width: logo and three actions on top, the title '
          'whole under them${dark ? ', dark' : ''}', (tester) async {
        await _pump(tester, _wall(3), width: width, dark: dark);
        _whole(tester, _expandedTitle());
        final logo = tester.getRect(find.byType(RvmLogo));
        final title = tester.getRect(_expandedTitle());
        // team.home's hero: the logo top left, the actions top right.
        expect(logo.left, 20);
        expect(logo.bottom, lessThan(title.top));
        for (final tip in ['Wall desk', 'Settings', 'Refresh']) {
          final action = tester.getRect(find.byTooltip(tip));
          expect(action.size, const Size(48, 48), reason: tip);
          expect(action.bottom, lessThan(title.top), reason: tip);
        }
        expect(tester.getRect(find.byTooltip('Refresh')).right, width - 20);
        // 143 declared (wall_screen.dart), 143 drawn: no grow frame.
        expect(tester.getSize(find.byType(TeamPageHeader)).height,
            closeTo(143, 1));
      });
    }
  }

  testWidgets('the collapsed bar at 320: logo, "Wall" whole, three actions',
      (tester) async {
    await _pump(tester, _wall(3));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.byType(TeamPageHeader), findsNothing);
    _whole(tester, find.text('Wall'));
    expect(find.byType(RvmLogo), findsOneWidget);
    for (final tip in ['Wall desk', 'Settings', 'Refresh']) {
      expect(tester.getSize(find.byTooltip(tip)), const Size(48, 48));
    }
  });

  testWidgets(
      'four actions in the collapsed bar at 320: no overflow, the logo '
      'gives way, the actions keep 48', (tester) async {
    await _pump(tester, _wall(4));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    _whole(tester, find.text('Wall'));
    // The logo is not drawn (nor announced) when it would crowd the title.
    expect(find.bySemanticsLabel('RVM'), findsNothing);
    for (final tip in ['Wall desk', 'Settings', 'Refresh', 'Notifications']) {
      final r = tester.getRect(find.byTooltip(tip));
      expect(r.size, const Size(48, 48), reason: tip);
      expect(r.right, lessThanOrEqualTo(320), reason: tip);
    }
  });

  testWidgets('a logo and one action stay beside the title (My Team, Inbox)',
      (tester) async {
    await _pump(
        tester,
        Scaffold(
          body: TeamPageHeader(
            title: 'Inbox',
            eyebrow: 'Priority tasks',
            subtitle: const Text('Priority tasks assigned to you'),
            actions: [const TeamBrandMark(), ..._actions(1)],
          ),
        ));
    final logo = tester.getRect(find.byType(RvmLogo));
    final title = tester.getRect(find.text('Inbox'));
    expect(logo.left, greaterThan(title.right));
    expect(logo.center.dy,
        closeTo(tester.getRect(find.byTooltip('Wall desk')).center.dy, 0.5));
    _whole(tester, find.text('Inbox'));
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets(
        'Wall at 320, text x${scale.round()}: no overflow, the title '
        'whole', (tester) async {
      await _pump(tester, _wall(3), scale: scale);
      await tester.pump();
      expect(tester.takeException(), isNull);
      _whole(tester, _expandedTitle());
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      _whole(tester, find.text('Wall'));
    });
  }
}
