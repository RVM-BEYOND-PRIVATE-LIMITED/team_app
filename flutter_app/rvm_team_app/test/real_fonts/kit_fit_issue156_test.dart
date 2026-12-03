// team_app #156 review: at 320 px and text x3, in the bundled fonts
// (flutter_test_config.dart in this folder), the kit pieces stay readable.
// The FlutterTest font has no word shapes worth measuring, so these checks
// live here:
//
// - TeamSegmentedTabs: every label paints letters (the Feedback list's four
//   tabs painted none at x3: the ellipsis alone did not fit), never below
//   its 100 % size, all tabs of a row at one size;
// - kit button labels, TeamInfoRow and the role pill wrap between words
//   and never break inside one ("Op/en", "Fini/sh/for/m", "Accou/nt",
//   "Farida/bad", "SALES EX/ECUTIVE");
// - TeamStatRow draws every number at one size and every label at one size
//   (each cell shrank on its own before, so "14" and "3" stayed large while
//   "27" shrank), and the numbers keep as much of the large text as fits.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

Future<void> _pump(WidgetTester tester, Widget child,
    {required double scale, bool dark = false}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(RvmSpacing.md),
        child: child,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

RenderParagraph _paragraph(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)));

/// The glyphs [text] paints: the width of the laid-out glyph boxes (an
/// ellipsized-away tail has none).
double _paintedWidth(WidgetTester tester, String text) =>
    _paragraph(tester, text)
        .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length))
        .fold(0.0, (sum, box) => sum + (box.right - box.left));

/// How many letters of [text] are drawn before an ellipsis (all of them
/// when nothing is cut).
int _lettersShown(WidgetTester tester, String text) {
  final p = _paragraph(tester, text);
  if (!p.didExceedMaxLines) return text.length;
  // The caret position at the paragraph's right edge on its one line.
  return p
      .getPositionForOffset(Offset(p.size.width - 0.01, p.size.height / 2))
      .offset;
}

/// The font size [text] is drawn at on screen: its style's size, the text
/// scale and any scale-down by its parents.
double _drawnSize(WidgetTester tester, String text) {
  final p = _paragraph(tester, text);
  final style = (tester.widget<RichText>(find.descendant(
          of: find.text(text), matching: find.byType(RichText))))
      .text
      .style!;
  final onScreen = tester.getRect(find.text(text)).height;
  return p.textScaler.scale(style.fontSize!) * onScreen / p.size.height;
}

/// Every word of [text] sits on one line.
void _wholeWords(WidgetTester tester, String text) {
  final p = _paragraph(tester, text);
  var start = 0;
  for (final word in text.split(' ')) {
    final boxes = p.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length));
    final tops = boxes.map((b) => b.top.round()).toSet();
    expect(tops, hasLength(1), reason: '"$word" of "$text" broke');
    start += word.length + 1;
  }
}

void main() {
  group('TeamSegmentedTabs at 320 px', () {
    // feedback_list_screen.dart's real tabs, and the golden's three tabs
    // with counts (Requests / Approvals style).
    const feedback = ['All', 'Bug', 'Suggestion', 'Other'];
    const counted = ['Pending', 'Approved', 'Rejected'];

    for (final scale in [1.0, 2.0, 3.0]) {
      for (final dark in [false, true]) {
        testWidgets(
            'every label paints letters, text x${scale.round()}'
            '${dark ? ', dark' : ''}', (tester) async {
          await _pump(
              tester,
              Column(children: [
                TeamSegmentedTabs(
                    labels: feedback, selectedIndex: 2, onChanged: (_) {}),
                const SizedBox(height: RvmSpacing.md),
                TeamSegmentedTabs(
                    labels: counted,
                    counts: const ['4', '', '1'],
                    selectedIndex: 1,
                    onChanged: (_) {}),
              ]),
              scale: scale,
              dark: dark);
          for (final label in [...feedback, ...counted]) {
            expect(_paintedWidth(tester, label), greaterThan(0),
                reason: '$label paints nothing');
            expect(_lettersShown(tester, label), greaterThanOrEqualTo(1),
                reason: '$label shows no letter');
            // Never below the kit's 14 px; at most the user's size.
            final size = _drawnSize(tester, label);
            expect(size, greaterThanOrEqualTo(14 - 0.05), reason: label);
            expect(size, lessThanOrEqualTo(14 * scale + 0.05), reason: label);
            // The label stays inside its tab.
            final tabs = tester.getRect(find.ancestor(
                of: find.text(label),
                matching: find.byType(TeamSegmentedTabs)));
            final rect = tester.getRect(find.text(label));
            expect(rect.left, greaterThanOrEqualTo(tabs.left), reason: label);
            expect(rect.right, lessThanOrEqualTo(tabs.right), reason: label);
          }
          // One size for every tab of a row (one shared scale).
          for (final row in [feedback, counted]) {
            final sizes = [for (final l in row) _drawnSize(tester, l)];
            expect(sizes.every((s) => (s - sizes.first).abs() < 0.01), isTrue,
                reason: '$row drawn at $sizes');
          }
        });
      }
    }

    testWidgets('at text x1 nothing changes: 14 px, whole where it fits',
        (tester) async {
      await _pump(
          tester,
          TeamSegmentedTabs(
              labels: const ['My Requests', 'Team Approvals'],
              selectedIndex: 0,
              onChanged: (_) {}),
          scale: 1);
      for (final label in ['My Requests', 'Team Approvals']) {
        expect(_drawnSize(tester, label), closeTo(14, 0.01));
        expect(_lettersShown(tester, label), label.length);
      }
    });

    testWidgets('a label that fits at the larger size keeps it (x2)',
        (tester) async {
      await _pump(
          tester,
          TeamSegmentedTabs(
              labels: const ['English', 'हिन्दी'],
              selectedIndex: 0,
              onChanged: (_) {}),
          scale: 2);
      expect(_drawnSize(tester, 'English'), closeTo(28, 0.01));
      expect(_lettersShown(tester, 'English'), 'English'.length);
    });
  });

  group('whole words at text x3, 320 px', () {
    testWidgets('kit buttons: two side by side, and full width',
        (tester) async {
      await _pump(
          tester,
          Column(children: [
            Row(children: [
              Expanded(
                child: TeamDarkButton(
                    label: 'Open',
                    size: TeamButtonSize.md,
                    block: true,
                    onPressed: () {}),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamOutlineButton(
                    label: 'Finish form',
                    size: TeamButtonSize.md,
                    block: true,
                    onPressed: () {}),
              ),
            ]),
            const SizedBox(height: RvmSpacing.sm),
            TeamPrimaryButton(
                label: 'Punch unavailable',
                icon: Icons.info_outline_rounded,
                color: RvmPalette.light.muted,
                onPressed: () {}),
          ]),
          scale: 3);
      for (final label in ['Open', 'Finish form', 'Punch unavailable']) {
        _wholeWords(tester, label);
        // Smaller than the user's x3 only as far as needed, never below
        // the button's own 100 % size.
        expect(_drawnSize(tester, label), greaterThanOrEqualTo(14 - 0.05));
      }
    });

    testWidgets('info rows and the role pill', (tester) async {
      await _pump(
          tester,
          Column(children: [
            const TeamInfoRow(label: 'Account', value: 'XXXX4521', mono: true),
            const TeamInfoRow(label: 'Branch', value: 'Faridabad'),
            const SizedBox(height: RvmSpacing.md),
            TeamSummaryBlock(children: [
              Row(children: [
                const TeamAvatar(name: 'Neha Sharma', size: 48),
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: Wrap(spacing: RvmSpacing.sm, children: [
                    const TeamHeaderPill(label: 'SALES EXECUTIVE'),
                    TeamPill(
                        label: 'SALES EXECUTIVE', tone: TeamPillTone.onDark),
                  ]),
                ),
              ]),
            ]),
          ]),
          scale: 3);
      for (final text in ['Account', 'XXXX4521', 'Branch', 'Faridabad']) {
        _wholeWords(tester, text);
      }
      for (final pill in tester
          .widgetList<Text>(find.text('SALES EXECUTIVE'))
          .map((w) => find.byWidget(w))) {
        final p = tester.renderObject<RenderParagraph>(
            find.descendant(of: pill, matching: find.byType(RichText)));
        var start = 0;
        for (final word in ['SALES', 'EXECUTIVE']) {
          final tops = p
              .getBoxesForSelection(TextSelection(
                  baseOffset: start, extentOffset: start + word.length))
              .map((b) => b.top.round())
              .toSet();
          expect(tops, hasLength(1), reason: '$word broke');
          start += word.length + 1;
        }
      }
    });
  });

  group('TeamStatRow: one size for the numbers, one for the labels', () {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('text x${scale.round()}', (tester) async {
        await _pump(
            tester,
            TeamSummaryBlock(children: [
              TeamStatRow(stats: [
                TeamStat(value: '14', label: 'Due today', onTap: () {}),
                TeamStat(
                    value: '3', label: 'Missed', danger: true, onTap: () {}),
                TeamStat(value: '27', label: 'Callbacks', onTap: () {}),
              ]),
            ]),
            scale: scale);
        final numbers = [
          for (final n in ['14', '3', '27']) _drawnSize(tester, n)
        ];
        final labels = [
          for (final l in ['Due today', 'Missed', 'Callbacks'])
            _drawnSize(tester, l)
        ];
        for (final sizes in [numbers, labels]) {
          final spread = sizes.reduce((a, b) => a > b ? a : b) -
              sizes.reduce((a, b) => a < b ? a : b);
          // Alike to within 2 % (letter spacing does not scale, so the
          // last fraction may be taken by one cell's own scale-down).
          expect(spread, lessThan(sizes.first * 0.02), reason: '$sizes');
        }
        // Every number and label is inside its cell.
        final row = tester.getRect(find.byType(TeamStatRow));
        final cell = row.width / 3;
        for (final (i, t) in [
          (0, '14'),
          (1, '3'),
          (2, '27'),
          (0, 'Due today'),
          (1, 'Missed'),
          (2, 'Callbacks'),
        ]) {
          final r = tester.getRect(find.text(t));
          expect(r.left, greaterThanOrEqualTo(row.left + cell * i - 0.5),
              reason: t);
          expect(r.right, lessThanOrEqualTo(row.left + cell * (i + 1) + 0.5),
              reason: t);
        }
        if (scale == 1) {
          expect(numbers.first, closeTo(30, 0.01), reason: 'Outfit 30');
        } else {
          // Not held down to the labels' size: larger than at 100 %.
          expect(numbers.first, greaterThan(30 * 1.2), reason: '$numbers');
        }
      });
    }
  });
}
