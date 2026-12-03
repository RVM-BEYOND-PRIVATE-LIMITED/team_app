// The rvm-ds@1 component themes (team_app #156, build plan step 6; kit
// README, components.html): shell app bar, pill buttons with the dark
// filled default, 56/16 fields, cards, chips, switch, sheet, dialog, snack
// bar, tooltip, date and time pickers, the 200 ms page transition, and no
// colour literal in the theme.

import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _resolve(WidgetStateProperty<Color?>? p, Set<WidgetState> states) =>
    p!.resolve(states)!;

const _selected = {WidgetState.selected};
const _none = <WidgetState>{};
const _disabled = {WidgetState.disabled};

Future<void> _pump(WidgetTester tester, ThemeData theme, Widget child) =>
    tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(body: Center(child: child)),
    ));

/// The Material a button paints (its fill and shape).
Material _buttonMaterial(WidgetTester tester, Finder button) =>
    tester.widget<Material>(
        find.descendant(of: button, matching: find.byType(Material)).first);

void main() {
  test('the theme holds no colour literal of its own', () {
    final source = File('lib/src/app_theme.dart').readAsLinesSync();
    final offenders = [
      for (final (i, line) in source.indexed)
        if (!line.trimLeft().startsWith('//') &&
            RegExp(r'Color\(0x|Color\.from|RvmColors\.|\bColors\.(?!transparent\b)')
                .hasMatch(line))
          '${i + 1}: $line',
    ];
    expect(offenders, isEmpty);
  });

  for (final (name, theme, p) in [
    ('light', RvmTheme.light(), RvmPalette.light),
    ('dark', RvmTheme.dark(), RvmPalette.dark),
  ]) {
    group(name, () {
      test('ColorScheme from the palette (build plan 2.4)', () {
        final s = theme.colorScheme;
        expect(s.primary, p.primary);
        expect(s.onPrimary, p.onPrimary);
        expect(s.primaryContainer, p.primaryTint);
        expect(s.secondary, p.inverse);
        expect(s.onSecondary, p.onInverse);
        expect(s.tertiary, p.accent);
        expect(s.surface, p.bg);
        expect(s.onSurface, p.text);
        expect(s.onSurfaceVariant, p.textMuted);
        expect(s.surfaceContainer, p.surface);
        expect(s.surfaceContainerHighest, p.surface2);
        expect(s.outline, p.border);
        expect(s.error, p.danger);
        expect(s.onError, p.onDanger);
        expect(s.errorContainer, p.dangerTint);
        expect(s.inverseSurface, p.inverse);
        // Every container pair reads, in both themes.
        for (final (fg, bg) in [
          (s.onPrimaryContainer, s.primaryContainer),
          (s.onSecondaryContainer, s.secondaryContainer),
          (s.onTertiaryContainer, s.tertiaryContainer),
          (s.onErrorContainer, s.errorContainer),
          (s.onInverseSurface, s.inverseSurface),
          (s.onPrimary, s.primary),
          (s.onSecondary, s.secondary),
          (s.onTertiary, s.tertiary),
          (s.onSurface, s.surface),
          (s.onSurfaceVariant, s.surfaceContainerHighest),
        ]) {
          expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5),
              reason: '$fg on $bg');
        }
        expect(theme.scaffoldBackgroundColor, p.bg);
        expect(theme.cardColor, p.surface);
      });

      test('page transitions: the 200 ms kit slide, Cupertino on iOS', () {
        final builders = theme.pageTransitionsTheme.builders;
        for (final platform in [
          TargetPlatform.android,
          TargetPlatform.fuchsia,
          TargetPlatform.linux,
          TargetPlatform.windows,
        ]) {
          final b = builders[platform];
          expect(b, isA<RvmSlidePageTransitionsBuilder>(), reason: '$platform');
          expect(b!.transitionDuration, const Duration(milliseconds: 200));
        }
        // Only the Cupertino transition carries the edge-swipe back gesture.
        expect(builders[TargetPlatform.iOS],
            isA<CupertinoPageTransitionsBuilder>());
      });

      testWidgets('a pushed screen slides in over 200 ms', (tester) async {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(MaterialApp(
            navigatorKey: key, theme: theme, home: const SizedBox()));
        key.currentState!
            .push(MaterialPageRoute<void>(builder: (_) => const Text('next')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(RvmSlideTransition), findsWidgets);
        final mid = tester.getTopLeft(find.text('next')).dx;
        expect(mid, greaterThan(0));
        await tester.pump(const Duration(milliseconds: 100));
        // At 200 ms the screen is in place; the route reports completed on
        // the next frame (the controller is done strictly after 200 ms).
        expect(tester.getTopLeft(find.text('next')).dx, 0);
        await tester.pump(const Duration(milliseconds: 1));
        expect(
            ModalRoute.of(tester.element(find.text('next')))!.animation!.status,
            AnimationStatus.completed);
      });

      testWidgets('app bar: the shell, on-shell title and icons, 56 high',
          (tester) async {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(MaterialApp(
          navigatorKey: key,
          theme: theme,
          home: const SizedBox(),
        ));
        key.currentState!.push(MaterialPageRoute<void>(
            builder: (_) => Scaffold(
                  appBar: AppBar(
                    title: const Text('Sales CRM'),
                    actions: [
                      IconButton(
                          onPressed: () {}, icon: const Icon(Icons.refresh)),
                    ],
                  ),
                )));
        await tester.pumpAndSettle();
        final bar = find.byType(AppBar);
        final material = tester.widget<Material>(
            find.descendant(of: bar, matching: find.byType(Material)).first);
        expect(material.color, p.shell);
        expect(tester.getSize(bar).height, 56);
        final title =
            DefaultTextStyle.of(tester.element(find.text('Sales CRM'))).style;
        expect(title.color, p.onShell);
        expect(title.fontSize, 17);
        expect(title.fontWeight, FontWeight.w700);
        expect(_contrast(title.color!, p.shell), greaterThanOrEqualTo(4.5));
        // Title at the start (components.html `.appbar h1`), after the back
        // button.
        expect(tester.getTopLeft(find.text('Sales CRM')).dx, 72);
        for (final icon in [Icons.refresh, Icons.arrow_back]) {
          final drawn = tester.widget<RichText>(find.descendant(
              of: find.byIcon(icon), matching: find.byType(RichText)));
          expect(drawn.text.style!.color, p.onShell, reason: '$icon');
        }
        expect(theme.appBarTheme.systemOverlayStyle!.statusBarIconBrightness,
            Brightness.light);
        expect(
            theme.appBarTheme.systemOverlayStyle!.statusBarColor,
            SystemUiOverlayStyle.light
                .copyWith(statusBarColor: Colors.transparent)
                .statusBarColor);
      });

      testWidgets('filled button: the dark pill, 52 high, Inter 15/700',
          (tester) async {
        await _pump(
            tester,
            theme,
            Column(mainAxisSize: MainAxisSize.min, children: [
              FilledButton(
                  key: const Key('on'),
                  onPressed: () {},
                  child: const Text('Go')),
              const FilledButton(
                  key: Key('off'), onPressed: null, child: Text('Off')),
            ]));
        final on = _buttonMaterial(tester, find.byKey(const Key('on')));
        expect(on.color, p.inverse);
        expect(on.shape, isA<StadiumBorder>());
        expect(on.elevation, 0);
        expect(tester.getSize(find.byKey(const Key('on'))).height, 52);
        final label =
            DefaultTextStyle.of(tester.element(find.text('Go'))).style;
        expect(label.color, p.onInverse);
        expect(label.fontSize, 15);
        expect(label.fontWeight, FontWeight.w700);
        final off = _buttonMaterial(tester, find.byKey(const Key('off')));
        expect(off.color, p.surface2);
        expect(
            DefaultTextStyle.of(tester.element(find.text('Off'))).style.color,
            p.textMuted);
        expect(_contrast(p.onInverse, p.inverse), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.textMuted, p.surface2), greaterThanOrEqualTo(4.5));
      });

      testWidgets('outlined button: surface, 1 px border, 44 (secondary)',
          (tester) async {
        await _pump(tester, theme,
            OutlinedButton(onPressed: () {}, child: const Text('Break')));
        final m = _buttonMaterial(tester, find.byType(OutlinedButton));
        expect(m.color, p.surface);
        final shape = m.shape! as StadiumBorder;
        expect(shape.side.color, p.border);
        expect(shape.side.width, 1);
        // 44 drawn, 48 to tap (README: minimum tap target 48).
        expect(tester.getSize(find.byType(OutlinedButton)).height, 48);
        expect(
            tester
                .getSize(find.descendant(
                    of: find.byType(OutlinedButton),
                    matching: find.byType(Material)))
                .height,
            44);
        final label =
            DefaultTextStyle.of(tester.element(find.text('Break'))).style;
        expect(label.color, p.text);
        expect(label.fontSize, 14);
        expect(_contrast(p.text, p.surface), greaterThanOrEqualTo(4.5));
      });

      testWidgets('text button: text colour, underlined, 48 tap',
          (tester) async {
        await _pump(tester, theme,
            TextButton(onPressed: () {}, child: const Text('View logs')));
        final label =
            DefaultTextStyle.of(tester.element(find.text('View logs'))).style;
        // Orange is never small text on white (README rule 2).
        expect(label.color, p.text);
        expect(label.decoration, TextDecoration.underline);
        expect(label.fontWeight, FontWeight.w700);
        expect(tester.getSize(find.byType(TextButton)).height, 48);
        expect(_contrast(p.text, p.bg), greaterThanOrEqualTo(4.5));
      });

      testWidgets(
          'IconButton.filled: on-primary on the orange with filledIconButton',
          (tester) async {
        Color icon(IconData data) => tester
            .widget<RichText>(find.descendant(
                of: find.byIcon(data), matching: find.byType(RichText)))
            .text
            .style!
            .color!;
        Color fill(IconData data) => _buttonMaterial(
                tester,
                find.ancestor(
                    of: find.byIcon(data), matching: find.byType(IconButton)))
            .color!;
        await _pump(
            tester,
            theme,
            Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton.filled(
                  style: RvmTheme.filledIconButton(p),
                  onPressed: () {},
                  icon: const Icon(Icons.send)),
              IconButton.filled(
                  style: RvmTheme.filledIconButton(p),
                  onPressed: null,
                  icon: const Icon(Icons.block)),
              IconButton.filled(onPressed: () {}, icon: const Icon(Icons.add)),
            ]));
        expect(fill(Icons.send), p.primary);
        expect(icon(Icons.send), p.onPrimary);
        expect(_contrast(icon(Icons.send), fill(Icons.send)),
            greaterThanOrEqualTo(4.5));
        // Disabled: the kit's `.btn[disabled]`.
        expect(fill(Icons.block), p.surface2);
        expect(icon(Icons.block), p.textMuted);
        expect(_contrast(icon(Icons.block), fill(Icons.block)),
            greaterThanOrEqualTo(4.5));
        // Why the style exists: without it the filled variant takes the
        // theme's text-coloured foreground on the orange (2.37:1 in dark).
        expect(fill(Icons.add), p.primary);
        expect(icon(Icons.add), p.text);
      });

      testWidgets('app bar: a disabled action passes disabledColor shellMuted',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: AppBar(title: const Text('Mark'), actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.refresh)),
              IconButton(
                  disabledColor: p.shellMuted,
                  onPressed: null,
                  icon: const Icon(Icons.done_all)),
              const IconButton(onPressed: null, icon: Icon(Icons.block)),
            ]),
          ),
        ));
        Color icon(IconData data) => tester
            .widget<RichText>(find.descendant(
                of: find.byIcon(data), matching: find.byType(RichText)))
            .text
            .style!
            .color!;
        expect(icon(Icons.refresh), p.onShell);
        expect(icon(Icons.done_all), p.shellMuted);
        expect(_contrast(p.shellMuted, p.shell), greaterThanOrEqualTo(4.5));
        // Why call sites pass it: the app bar re-themes its actions with
        // on-shell but no disabled colour, so Flutter falls back to its
        // onSurface (text) at 38%, near-black on the near-black shell in
        // light mode.
        final fallback = icon(Icons.block);
        expect(fallback.withValues(alpha: 1), p.text);
        expect(fallback.a, closeTo(0.38, 0.005));
        if (!p.isDark) {
          expect(_contrast(Color.alphaBlend(fallback, p.shell), p.shell),
              lessThan(1.5));
        }
      });

      testWidgets('fields: 56 high, radius 16, grey fill, passing focus ring',
          (tester) async {
        await _pump(
            tester,
            theme,
            const Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  key: Key('label'),
                  decoration: InputDecoration(labelText: 'Mobile number')),
              TextField(
                  key: Key('hint'),
                  decoration: InputDecoration(hintText: 'Name')),
            ]));
        expect(tester.getSize(find.byKey(const Key('label'))).height, 56);
        expect(tester.getSize(find.byKey(const Key('hint'))).height, 56);
        final d = theme.inputDecorationTheme;
        expect(d.filled, isTrue);
        expect(d.fillColor, p.surface);
        expect(d.isDense, isFalse);
        final enabled = d.enabledBorder! as OutlineInputBorder;
        expect(enabled.borderRadius, BorderRadius.circular(16));
        expect(enabled.borderSide.color, p.border);
        expect(enabled.borderSide.width, 1);
        final focused = d.focusedBorder! as OutlineInputBorder;
        expect(focused.borderSide.color, p.focusRing);
        expect(focused.borderSide.width, 2);
        for (final bg in [p.bg, p.surface, p.surface2]) {
          expect(_contrast(p.focusRing, bg), greaterThanOrEqualTo(3));
        }
        expect(theme.textSelectionTheme.cursorColor, p.focusRing);
        expect(_contrast(d.hintStyle!.color!, p.surface),
            greaterThanOrEqualTo(4.5));
        expect(_contrast(d.floatingLabelStyle!.color!, p.bg),
            greaterThanOrEqualTo(4.5));
        expect(d.floatingLabelStyle!.fontSize, 13);
        expect(d.floatingLabelStyle!.fontWeight, FontWeight.w700);
      });

      test('cards: radius 18, soft grey, no border, no shadow', () {
        final c = theme.cardTheme;
        expect(c.color, p.surface);
        expect(c.elevation, 0);
        final shape = c.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(18));
        expect(shape.side, BorderSide.none);
      });

      testWidgets('chips: 36 high pills, selected is the dark fill',
          (tester) async {
        await _pump(
            tester,
            theme,
            Row(mainAxisSize: MainAxisSize.min, children: [
              FilterChip(
                  key: const Key('on'),
                  label: const Text('All'),
                  selected: true,
                  onSelected: (_) {}),
              FilterChip(
                  key: const Key('off'),
                  label: const Text('Follow-up'),
                  selected: false,
                  onSelected: (_) {}),
            ]));
        for (final key in ['on', 'off']) {
          final visual = find
              .descendant(
                  of: find.byKey(Key(key)), matching: find.byType(Material))
              .first;
          expect(tester.getSize(visual).height, 36, reason: key);
        }
        final c = theme.chipTheme;
        expect(c.selectedColor, p.inverse);
        expect(c.backgroundColor, p.bg);
        expect(c.shape, isA<StadiumBorder>());
        final on = DefaultTextStyle.of(tester.element(find.text('All'))).style;
        final off =
            DefaultTextStyle.of(tester.element(find.text('Follow-up'))).style;
        expect(on.color, p.onInverse);
        expect(off.color, p.text);
        expect(on.fontSize, 13);
        expect(on.fontWeight, FontWeight.w700);
        expect(_contrast(p.onInverse, p.inverse), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.text, p.bg), greaterThanOrEqualTo(4.5));
        final side = c.side! as WidgetStateBorderSide;
        expect(side.resolve(_selected)!.color, p.inverse);
        expect(side.resolve(_none)!.color, p.border);
      });

      test('segmented buttons: the dark fill, never the yellow', () {
        final s = theme.segmentedButtonTheme.style!;
        expect(_resolve(s.backgroundColor, _selected), p.inverse);
        expect(_resolve(s.foregroundColor, _selected), p.onInverse);
        expect(_resolve(s.backgroundColor, _none), p.surface);
        expect(_resolve(s.foregroundColor, _none), p.text);
        expect(_resolve(s.backgroundColor, _selected), isNot(p.accentTint));
      });

      test('switch: orange track when on; knobs reach 3:1 on their track', () {
        final s = theme.switchTheme;
        expect(_resolve(s.trackColor, _selected), p.primary);
        expect(_resolve(s.trackColor, _none), p.surface2);
        expect(_resolve(s.trackOutlineColor, _none), p.border);
        expect(
            _contrast(_resolve(s.thumbColor, _selected),
                _resolve(s.trackColor, _selected)),
            greaterThanOrEqualTo(3));
        expect(
            _contrast(
                _resolve(s.thumbColor, _none), _resolve(s.trackColor, _none)),
            greaterThanOrEqualTo(3));
      });

      test('checkbox and radio: the 2 px text-coloured edge', () {
        final c = theme.checkboxTheme;
        expect(c.side, isA<WidgetStateBorderSide>());
        final edge = (c.side! as WidgetStateBorderSide).resolve(_none)!;
        expect(edge.color, p.text);
        expect(edge.width, 2);
        expect(_resolve(c.fillColor, _selected), p.inverse);
        expect(_resolve(c.checkColor, _selected), p.onInverse);
        expect(_resolve(theme.radioTheme.fillColor, _selected), p.text);
        expect(_resolve(theme.radioTheme.fillColor, _disabled), p.textMuted);
      });

      test('sheet, dialog, snack bar and tooltip read', () {
        final sheet = theme.bottomSheetTheme;
        expect(sheet.backgroundColor, p.bg);
        expect(sheet.modalBackgroundColor, p.bg);
        expect((sheet.shape! as RoundedRectangleBorder).borderRadius,
            const BorderRadius.vertical(top: Radius.circular(22)));
        final dialog = theme.dialogTheme;
        expect(dialog.backgroundColor, p.bg);
        expect(_contrast(dialog.titleTextStyle!.color!, p.bg),
            greaterThanOrEqualTo(4.5));
        expect(_contrast(dialog.contentTextStyle!.color!, p.bg),
            greaterThanOrEqualTo(4.5));
        final snack = theme.snackBarTheme;
        expect(snack.backgroundColor, p.inverse);
        expect(_contrast(snack.contentTextStyle!.color!, p.inverse),
            greaterThanOrEqualTo(4.5));
        expect(_contrast(snack.actionTextColor!, p.inverse),
            greaterThanOrEqualTo(4.5));
        final tip = theme.tooltipTheme;
        expect(
            _contrast(tip.textStyle!.color!,
                (tip.decoration! as BoxDecoration).color!),
            greaterThanOrEqualTo(4.5));
        // No orange text on white: selected list tiles and tab labels.
        expect(theme.listTileTheme.selectedColor, p.text);
        expect(theme.tabBarTheme.labelColor, p.text);
        expect(theme.progressIndicatorTheme.color, p.primary);
        expect(theme.progressIndicatorTheme.refreshBackgroundColor, p.bg);
      });

      test('navigation bar: the kit tab bar on the shell', () {
        final n = theme.navigationBarTheme;
        expect(n.backgroundColor, p.shell);
        expect(n.height, 62);
        final on = n.labelTextStyle!.resolve(_selected)!;
        final off = n.labelTextStyle!.resolve(_none)!;
        expect(on.color, p.primary);
        expect(on.fontWeight, FontWeight.w800);
        expect(off.color, p.shellMuted);
        expect(_contrast(on.color!, p.shell), greaterThanOrEqualTo(4.5));
        expect(_contrast(off.color!, p.shell), greaterThanOrEqualTo(4.5));
      });

      testWidgets('date picker: shell header, orange selected day, text today',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 11, 24),
                  currentDate: DateTime(2026, 11, 20),
                  firstDate: DateTime(2026),
                  lastDate: DateTime(2027),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final d = theme.datePickerTheme;
        expect(d.headerBackgroundColor, p.shell);
        expect(d.headerForegroundColor, p.onShell);
        expect(_contrast(p.onShell, p.shell), greaterThanOrEqualTo(4.5));
        expect(_resolve(d.dayBackgroundColor, _selected), p.primary);
        expect(_resolve(d.dayForegroundColor, _selected), p.onPrimary);
        expect(_contrast(p.onPrimary, p.primary), greaterThanOrEqualTo(4.5));
        // Today's digits (and so its ring) are never orange on white.
        expect(_resolve(d.todayForegroundColor, _none), p.text);
        expect(_resolve(d.dayForegroundColor, _none), p.text);
        // The drawn selected day and today.
        Color digit(String day) =>
            tester.widget<Text>(find.text(day)).style!.color!;
        expect(digit('24'), p.onPrimary);
        expect(digit('20'), p.text);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      });

      testWidgets('time picker opens on the theme', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showTimePicker(
                    context: context,
                    initialTime: const TimeOfDay(hour: 9, minute: 30)),
                child: const Text('open'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final t = theme.timePickerTheme;
        expect(t.dialHandColor, p.primary);
        expect(
            _contrast(
                WidgetStateProperty.resolveAs(t.dialTextColor!, _selected),
                p.primary),
            greaterThanOrEqualTo(4.5));
        expect(
            _contrast(
                WidgetStateProperty.resolveAs(t.dayPeriodTextColor!, _selected),
                WidgetStateProperty.resolveAs(t.dayPeriodColor!, _selected)),
            greaterThanOrEqualTo(4.5));
        expect(
            _contrast(
                WidgetStateProperty.resolveAs(
                    t.hourMinuteTextColor!, _selected),
                WidgetStateProperty.resolveAs(t.hourMinuteColor!, _selected)),
            greaterThanOrEqualTo(4.5));
      });
    });
  }
}
