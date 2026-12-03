// team_app #156, build plan step 8: the kit's cards, pills, icon box,
// notice, section header, info row, avatar, progress bar and the segmented
// tabs with the SLIDING selected thumb (components.html `card`, `list`,
// `pill`, `tabs`, `.avatar`, `.sect`). Light and dark: every word reads on
// its fill (WCAG AA 4.5:1), icons 3:1.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

Future<void> _pump(WidgetTester tester, Widget child,
        {bool dark = false, bool reduced = false}) =>
    tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: Scaffold(
            body: Center(child: SizedBox(width: 300, child: child)),
          ),
        ),
      ),
    ));

/// The card's Material.
Material _card(WidgetTester tester) => tester.widget<Material>(find
    .descendant(of: find.byType(TeamCard), matching: find.byType(Material))
    .first);

/// The thumb's left edge relative to the track's.
double _thumbLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(TeamSegmentedTabs.thumbKey)).dx -
    tester.getTopLeft(find.byType(TeamSegmentedTabs)).dx;

void main() {
  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$name: TeamCard (components.html card)', () {
      testWidgets('radius 18, padding 16, no border, no shadow',
          (tester) async {
        await _pump(tester, const TeamCard(child: Text('x')), dark: dark);
        final m = _card(tester);
        expect(m.color, p.surface);
        expect(m.elevation, 0);
        final shape = m.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(18));
        expect(shape.side, BorderSide.none);
        expect(
            tester.widget<Padding>(find
                .ancestor(of: find.text('x'), matching: find.byType(Padding))
                .first),
            isA<Padding>()
                .having((w) => w.padding, 'padding', const EdgeInsets.all(16)));
      });

      testWidgets('tight is 8 / 16', (tester) async {
        await _pump(tester, const TeamCard(tight: true, child: Text('x')),
            dark: dark);
        expect(
            tester
                .widget<Padding>(find
                    .ancestor(
                        of: find.text('x'), matching: find.byType(Padding))
                    .first)
                .padding,
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8));
      });

      testWidgets('variants: highlight, good news, inverse', (tester) async {
        for (final (variant, fill, words) in [
          (TeamCardVariant.highlight, p.primaryTint, p.text),
          (TeamCardVariant.goodNews, p.accentTint, p.text),
          (TeamCardVariant.inverse, p.inverse, p.onInverse),
        ]) {
          await _pump(
              tester,
              TeamCard(
                variant: variant,
                child: Builder(
                  builder: (context) => Column(children: [
                    const Text('plain'),
                    Text('themed',
                        style: Theme.of(context).textTheme.titleLarge),
                    const Icon(Icons.call_rounded),
                  ]),
                ),
              ),
              dark: dark);
          expect(_card(tester).color, fill, reason: '$variant');
          for (final f in [find.text('plain'), find.text('themed')]) {
            final c = drawnColor(tester, f);
            if (variant == TeamCardVariant.inverse) expect(c, words);
            expect(contrast(c, fill), greaterThanOrEqualTo(4.5),
                reason: '$variant $f');
          }
          expect(
              contrast(
                  drawnColor(tester, find.byIcon(Icons.call_rounded)), fill),
              greaterThanOrEqualTo(3));
        }
      });

      testWidgets('a borderColor still draws a 1 px edge; taps work',
          (tester) async {
        var taps = 0;
        await _pump(
            tester,
            TeamCard(
                borderColor: p.danger,
                onTap: () => taps++,
                child: const Text('x')),
            dark: dark);
        final side = (_card(tester).shape! as RoundedRectangleBorder).side;
        expect(side.color, p.danger);
        expect(side.width, 1);
        await tester.tap(find.text('x'));
        expect(taps, 1);
      });
    });

    group('$name: TeamPill (components.html pill)', () {
      final looks = {
        TeamPillTone.neutral: (p.surface2, p.text),
        TeamPillTone.success: (p.accentTint, p.text),
        TeamPillTone.danger: (p.dangerTint, p.danger),
        TeamPillTone.info: (p.surface2, p.textMuted),
        TeamPillTone.clay: (p.primaryTint, p.text),
        TeamPillTone.orange: (p.primaryTint, p.text),
        TeamPillTone.warning: (p.bg, p.text),
        TeamPillTone.dark: (p.inverse, p.onInverse),
        TeamPillTone.onDark: (p.shellSurface2, p.onShell),
        TeamPillTone.shell: (p.shell, p.onShell),
      };
      for (final MapEntry(key: tone, value: (fill, words)) in looks.entries) {
        testWidgets('$tone', (tester) async {
          await _pump(
              tester, Center(child: TeamPill(label: 'Pill', tone: tone)),
              dark: dark);
          expect(fillAbove(tester, find.text('Pill')), fill);
          final c = drawnColor(tester, find.text('Pill'));
          expect(c, words);
          expect(contrast(c, fill), greaterThanOrEqualTo(4.5));
          expect(c, isNot(p.primary), reason: 'never orange words');
          expect(tester.getSize(find.byType(TeamPill)).height, 24);
          final style = tester
              .widget<RichText>(find.descendant(
                  of: find.text('Pill'), matching: find.byType(RichText)))
              .text
              .style!;
          expect(style.fontSize, 12);
          expect(style.fontWeight, FontWeight.w700);
        });
      }

      testWidgets('warning: a 1.5 px yellow outline', (tester) async {
        await _pump(
            tester,
            const Center(
                child: TeamPill(label: 'Late', tone: TeamPillTone.warning)),
            dark: dark);
        final box = tester
            .widget<Container>(find.ancestor(
                of: find.text('Late'), matching: find.byType(Container)))
            .decoration! as BoxDecoration;
        final edge = (box.border! as Border).top;
        expect(edge.color, p.accent);
        expect(edge.width, 1.5);
      });

      testWidgets('dense is 20 high', (tester) async {
        await _pump(
            tester, const Center(child: TeamPill(label: '4', dense: true)),
            dark: dark);
        expect(tester.getSize(find.byType(TeamPill)).height, 20);
      });
    });

    group('$name: TeamNotice', () {
      for (final tone in TeamPillTone.values) {
        testWidgets('$tone: words and icon read on its fill', (tester) async {
          await _pump(
              tester,
              TeamNotice(
                  tone: tone,
                  title: 'Device',
                  icon: Icons.phone_android_rounded,
                  text: 'Use your own phone.'),
              dark: dark);
          final fill = fillAbove(tester, find.text('Device'));
          for (final words in ['Device', 'Use your own phone.']) {
            final c = drawnColor(tester, find.text(words));
            expect(contrast(c, fill), greaterThanOrEqualTo(4.5),
                reason: '$tone $words');
            expect(c, isNot(p.primary));
          }
          expect(
              contrast(
                  drawnColor(tester, find.byIcon(Icons.phone_android_rounded)),
                  fill),
              greaterThanOrEqualTo(3),
              reason: '$tone icon');
        });
      }
    });

    testWidgets('$name: icon box: surface-2, 40, radius 12, text icon',
        (tester) async {
      await _pump(tester,
          const Center(child: TeamIconBadge(icon: Icons.event_note_rounded)),
          dark: dark);
      final box = tester
          .widget<Container>(find.ancestor(
              of: find.byIcon(Icons.event_note_rounded),
              matching: find.byType(Container)))
          .decoration! as BoxDecoration;
      expect(box.color, p.surface2);
      expect(box.borderRadius, BorderRadius.circular(12));
      expect(tester.getSize(find.byType(TeamIconBadge)), const Size(40, 40));
      final icon = drawnColor(tester, find.byIcon(Icons.event_note_rounded));
      expect(icon, p.text);
      expect(contrast(icon, p.surface2), greaterThanOrEqualTo(3));
    });

    testWidgets('$name: section header: an h3 title', (tester) async {
      await _pump(
          tester,
          TeamSectionHeader(
              title: 'Announcements',
              trailing: TeamTextButton(
                  label: 'History', size: TeamButtonSize.sm, onPressed: () {})),
          dark: dark);
      final style = tester
          .widget<RichText>(find.descendant(
              of: find.text('Announcements'), matching: find.byType(RichText)))
          .text
          .style!;
      expect(style.fontFamily, RvmType.displayFamily);
      expect(style.fontSize, 18);
      expect(style.color, p.text);
    });

    testWidgets('$name: info row: muted label, mono value', (tester) async {
      await _pump(
          tester,
          const Column(children: [
            TeamInfoRow(label: 'Account', value: 'XXXX4521', mono: true),
            TeamInfoRow(label: 'Branch', value: 'Faridabad'),
          ]),
          dark: dark);
      expect(drawnColor(tester, find.text('Account')), p.textMuted);
      final mono = tester
          .widget<RichText>(find.descendant(
              of: find.text('XXXX4521'), matching: find.byType(RichText)))
          .text
          .style!;
      expect(mono.fontFamily, RvmType.monoFamily);
      expect(drawnColor(tester, find.text('Faridabad')), p.text);
    });

    testWidgets('$name: avatar: the kit .avatar on the shell', (tester) async {
      await _pump(
          tester,
          const TeamShellScope(
              child: Center(child: TeamAvatar(name: 'Neha Sharma'))),
          dark: dark);
      final disc = fillAbove(tester, find.text('N'));
      expect(disc, p.onShell);
      final letters = drawnColor(tester, find.text('N'));
      expect(letters, p.shell);
      expect(contrast(letters, disc), greaterThanOrEqualTo(4.5));
      expect(contrast(disc, p.shell), greaterThanOrEqualTo(3));
    });

    testWidgets('$name: avatar: the icon-box look on the work area',
        (tester) async {
      await _pump(tester, const Center(child: TeamAvatar(name: 'Neha Sharma')),
          dark: dark);
      final disc = fillAbove(tester, find.text('N'));
      expect(disc, p.surface2);
      final letters = drawnColor(tester, find.text('N'));
      expect(letters, p.text);
      expect(contrast(letters, disc), greaterThanOrEqualTo(4.5));
    });
  }

  for (final dark in [false, true]) {
    final p = dark ? RvmPalette.dark : RvmPalette.light;
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: on the shell the card is .hero .card', (tester) async {
      await _pump(
          tester,
          const TeamShellScope(
            child: TeamCard(
              child: Row(children: [
                Icon(Icons.call_rounded),
                Text('Calls today'),
              ]),
            ),
          ),
          dark: dark);
      expect(_card(tester).color, p.shellSurface);
      final words = drawnColor(tester, find.text('Calls today'));
      expect(words, p.onShell);
      expect(contrast(words, p.shellSurface), greaterThanOrEqualTo(4.5));
      expect(drawnColor(tester, find.byIcon(Icons.call_rounded)), p.onShell);
      // The other variants and a caller's colour keep their fills.
      await _pump(
          tester,
          const TeamShellScope(
              child: TeamCard(
                  variant: TeamCardVariant.goodNews, child: Text('Paid'))),
          dark: dark);
      expect(_card(tester).color, p.accentTint);
    });

    testWidgets('$name: on the shell the pills are .hero .pill and .pill.good',
        (tester) async {
      for (final (tone, fill, words) in [
        (TeamPillTone.neutral, p.shellSurface2, p.onShell),
        (TeamPillTone.success, p.accent, p.onAccent),
        (TeamPillTone.danger, p.dangerTint, p.danger),
      ]) {
        await _pump(
            tester,
            TeamShellScope(
                child: Center(child: TeamPill(label: 'Pill', tone: tone))),
            dark: dark);
        expect(fillAbove(tester, find.text('Pill')), fill, reason: '$tone');
        final c = drawnColor(tester, find.text('Pill'));
        expect(c, words, reason: '$tone');
        expect(contrast(c, fill), greaterThanOrEqualTo(4.5), reason: '$tone');
      }
    });
  }

  group('TeamAvatar initials', () {
    test('one by default, two on request where the name has two words', () {
      expect(TeamAvatar.initialsOf('Rishi Ojha'), 'R');
      expect(TeamAvatar.initialsOf('Rishi Ojha', two: true), 'RO');
      expect(TeamAvatar.initialsOf('  neha  s.  sharma ', two: true), 'NS');
      expect(TeamAvatar.initialsOf('Prakash', two: true), 'P');
      expect(TeamAvatar.initialsOf('   ', two: true), '?');
      // A whole first letter of a Hindi name (a grapheme, not a code unit).
      expect(TeamAvatar.initialsOf('क्षितिज वर्मा', two: true), 'क्षिव');
    });

    testWidgets('twoInitials shows "RK"', (tester) async {
      await _pump(
          tester,
          const Center(
              child: TeamAvatar(name: 'Rohit Kumar', twoInitials: true)));
      expect(find.text('RK'), findsOneWidget);
    });
  });

  group('TeamSegmentedTabs: the sliding thumb', () {
    Widget tabs(int selected, ValueChanged<int> onChanged,
            {bool onDark = false}) =>
        TeamSegmentedTabs(
          labels: const ['Leave', 'Attendance', 'Other'],
          counts: const ['2', '', '5'],
          selectedIndex: selected,
          onChanged: onChanged,
          onDark: onDark,
        );

    testWidgets('slides over 200 ms on the kit easing', (tester) async {
      var selected = 0;
      await _pump(
          tester,
          StatefulBuilder(
              builder: (context, setState) =>
                  tabs(selected, (i) => setState(() => selected = i))));
      final width =
          tester.getSize(find.byKey(TeamSegmentedTabs.thumbKey)).width;
      // Track 300, 4 px padding: three tabs of 292 / 3.
      expect(width, closeTo(292 / 3, 0.01));
      expect(_thumbLeft(tester), 4);
      await tester.tap(find.text('Other'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = _thumbLeft(tester);
      final end = 4 + 2 * 292 / 3;
      expect(mid, greaterThan(4));
      expect(mid, lessThan(end));
      // The kit easing is well past half way at half the time.
      expect(mid - 4, greaterThan((end - 4) * 0.5));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_thumbLeft(tester), closeTo(end, 0.01));
      expect(selected, 2);
    });

    testWidgets('reduce motion: it moves at once', (tester) async {
      var selected = 0;
      await _pump(
          tester,
          StatefulBuilder(
              builder: (context, setState) =>
                  tabs(selected, (i) => setState(() => selected = i))),
          reduced: true);
      await tester.tap(find.text('Attendance'));
      await tester.pump();
      expect(_thumbLeft(tester), closeTo(4 + 292 / 3, 0.01));
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets('${dark ? 'dark' : 'light'}: kit colours', (tester) async {
        await _pump(tester, tabs(1, (_) {}), dark: dark);
        final thumb = tester
            .widget<DecoratedBox>(find.byKey(TeamSegmentedTabs.thumbKey))
            .decoration as BoxDecoration;
        expect(thumb.color, p.bg);
        expect(thumb.boxShadow, RvmShadow.sm);
        expect(fillAbove(tester, find.text('Leave')), p.surface);
        await tester.pumpAndSettle();
        for (final label in ['Leave', 'Attendance']) {
          final c = drawnColor(tester, find.text(label));
          expect(c, p.text);
          expect(contrast(c, label == 'Leave' ? p.surface : p.bg),
              greaterThanOrEqualTo(4.5));
        }
        final style = tester
            .widget<RichText>(find.descendant(
                of: find.text('Leave'), matching: find.byType(RichText)))
            .text
            .style!;
        expect(style.fontSize, 14);
        expect(style.fontWeight, FontWeight.w700);
        expect(tester.getSize(find.byType(TeamSegmentedTabs)).height,
            greaterThanOrEqualTo(48));
      });
    }

    testWidgets('large text: the whole slot is the tap target, 40 high',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var selected = 0;
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(3)),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) => TeamSegmentedTabs(
                    labels: const ['All', 'Bug', 'Suggestion', 'Other'],
                    selectedIndex: selected,
                    onChanged: (i) => setState(() => selected = i),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      final track = tester.getRect(find.byType(TeamSegmentedTabs));
      expect(track.height, greaterThanOrEqualTo(48));
      // Taps near the edges of each quarter land on that tab.
      final slot = (track.width - 8) / 4;
      for (final i in [3, 0, 2, 1]) {
        await tester
            .tapAt(Offset(track.left + 4 + slot * i + 3, track.center.dy));
        await tester.pump();
        expect(selected, i);
        await tester.tapAt(
            Offset(track.left + 4 + slot * (i + 1) - 3, track.center.dy));
        await tester.pump();
        expect(selected, i);
      }
    });

    testWidgets('inside an AlertDialog (it measures intrinsic sizes)',
        (tester) async {
      for (final scale in [1.0, 3.0]) {
        await tester.pumpWidget(MaterialApp(
          theme: RvmTheme.light(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: AlertDialog(
                content: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TeamSegmentedTabs(
                        labels: const ['Password', 'Email', '2-Factor'],
                        selectedIndex: 0,
                        onChanged: (_) {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ));
        expect(tester.takeException(), isNull, reason: 'x$scale');
        expect(find.text('2-Factor'), findsOneWidget);
      }
    });

    testWidgets('large text: no overflow at 320, labels ellipsize',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(3)),
            child: Scaffold(
                body: Padding(
                    padding: const EdgeInsets.all(16), child: tabs(0, (_) {}))),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
    });
  });

  group('TeamProgressBar', () {
    double value(WidgetTester tester) => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;

    testWidgets('a new value slides there in 200 ms', (tester) async {
      await _pump(tester, const TeamProgressBar(value: 0.2));
      expect(value(tester), 0.2);
      await _pump(tester, const TeamProgressBar(value: 0.8));
      await tester.pump(const Duration(milliseconds: 100));
      expect(value(tester), inExclusiveRange(0.2, 0.8));
      await tester.pump(const Duration(milliseconds: 100));
      expect(value(tester), closeTo(0.8, 1e-9));
    });

    testWidgets('reduce motion: at once', (tester) async {
      await _pump(tester, const TeamProgressBar(value: 0.2), reduced: true);
      await _pump(tester, const TeamProgressBar(value: 0.8), reduced: true);
      await tester.pump();
      expect(value(tester), closeTo(0.8, 1e-9));
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: the text colour on the surface-2 '
          'track, 3:1 or more (WCAG 1.4.11)', (tester) async {
        await _pump(tester, const TeamProgressBar(value: 0.5), dark: dark);
        final bar = tester.widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator));
        expect(bar.color, p.text);
        expect(bar.backgroundColor, p.surface2);
        expect(contrast(p.text, p.surface2), greaterThanOrEqualTo(3));
        // The orange it had: 2.30:1 on the light track (#156 review); the
        // fill is the same role in both themes.
        if (!dark) expect(contrast(p.primary, p.surface2), lessThan(3));
      });
    }

    testWidgets('a colour still sets the fill', (tester) async {
      await _pump(
          tester, TeamProgressBar(value: 0.5, color: RvmPalette.light.inverse));
      expect(
          tester
              .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator))
              .color,
          RvmPalette.light.inverse);
    });
  });
}
