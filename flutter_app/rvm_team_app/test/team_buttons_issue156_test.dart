// team_app #156, build plan step 7: the rvm-ds@1 buttons (components.html
// `button`; README "Shape and size", "Motion" and rules 1-3). Every kit
// button scales to 0.97 in 120 ms while pressed and springs back
// (`.btn:active{transform:scale(.97)}` on every `.btn`; critic finding 12),
// not under reduce motion; the fades have no ripple; the words read on
// their fill in light and dark; the dark and outline kinds take their
// on-shell look inside the shell.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

Future<void> _pump(WidgetTester tester, Widget child,
    {bool dark = false, bool reduced = false, bool shell = false}) {
  Widget body = Center(child: SizedBox(width: 300, child: child));
  if (shell) body = TeamOnShell(child: body);
  return tester.pumpWidget(MaterialApp(
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: Scaffold(body: body),
      ),
    ),
  ));
}

/// The scale the press animation is at now.
double _scale(WidgetTester tester) => tester
    .widget<ScaleTransition>(find.descendant(
        of: find.byType(TeamPressScale),
        matching: find.byType(ScaleTransition)))
    .scale
    .value;

ButtonStyle _style(WidgetTester tester) => tester
    .widget<ButtonStyleButton>(
        find.byWidgetPredicate((w) => w is ButtonStyleButton))
    .style!;

/// The fade painted under the label, or null for a flat button.
LinearGradient? _fade(WidgetTester tester) {
  for (final box in tester.widgetList<DecoratedBox>(find.descendant(
      of: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      matching: find.byType(DecoratedBox)))) {
    final d = box.decoration;
    if (d is BoxDecoration && d.gradient is LinearGradient) {
      return d.gradient! as LinearGradient;
    }
  }
  return null;
}

void main() {
  void go() {}

  group('press scale', () {
    final kinds = <String, Widget>{
      'fade': TeamFadeButton(label: 'Go', onPressed: go),
      'dark': TeamDarkButton(label: 'Go', onPressed: go),
      'outline': TeamOutlineButton(label: 'Go', onPressed: go),
      'whatsapp': TeamWhatsAppButton(label: 'Go', onPressed: go),
      'danger': TeamDangerButton(label: 'Go', onPressed: go),
      'danger outline': TeamDangerOutlineButton(label: 'Go', onPressed: go),
      'text': TeamTextButton(label: 'Go', onPressed: go),
      'primary': TeamPrimaryButton(label: 'Go', onPressed: go),
    };
    for (final MapEntry(key: name, value: button) in kinds.entries) {
      testWidgets('$name: 0.97 in 120 ms on the kit easing, and back',
          (tester) async {
        await _pump(tester, button);
        expect(_scale(tester), 1);
        final gesture =
            await tester.startGesture(tester.getCenter(find.text('Go')));
        // InkWell reports the press after the tap-down deadline.
        await tester.pump(kPressTimeout);
        await tester.pump(const Duration(milliseconds: 60));
        final mid = _scale(tester);
        expect(mid, lessThan(1));
        expect(mid, greaterThan(RvmMotion.pressScale));
        // The kit easing is ahead of linear half way (cubic-bezier(.2,.8,.2,1)).
        expect(mid, lessThan(1 - (1 - RvmMotion.pressScale) * 0.5));
        await tester.pump(const Duration(milliseconds: 60));
        expect(_scale(tester), closeTo(RvmMotion.pressScale, 1e-9));
        await gesture.up();
        await tester.pump();
        await tester.pump(RvmMotion.fast);
        expect(_scale(tester), 1);
      });
    }

    testWidgets('reduce motion: no scale', (tester) async {
      await _pump(tester, TeamFadeButton(label: 'Go', onPressed: go),
          reduced: true);
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(kPressTimeout);
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), 1);
      await gesture.up();
    });

    testWidgets('a press that becomes a scroll springs back', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Scaffold(
          body: ListView(children: [
            TeamFadeButton(label: 'Go', onPressed: go),
            const SizedBox(height: 2000),
          ]),
        ),
      ));
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(kPressTimeout);
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), closeTo(RvmMotion.pressScale, 1e-9));
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), 1);
      await gesture.up();
    });

    testWidgets('disabled mid-press (busy) springs back, no build error',
        (tester) async {
      Widget app({required bool busy}) => MaterialApp(
            theme: RvmTheme.light(),
            home: Scaffold(
              body: TeamPrimaryButton(
                  label: 'Save', busy: busy, onPressed: () {}),
            ),
          );
      await tester.pumpWidget(app(busy: false));
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Save')));
      await tester.pump(kPressTimeout);
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), closeTo(RvmMotion.pressScale, 1e-9));
      await tester.pumpWidget(app(busy: true));
      expect(tester.takeException(), isNull);
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await gesture.up();
    });

    // #156 review: inside a scrollable, InkWell reports the press only after
    // kPressTimeout (100 ms). A quicker tap sets and clears `pressed` in the
    // same event, before the animation ticks once; the press must still
    // show (most screens are lists, and the fades have no ripple).
    Future<List<double>> quickTap(WidgetTester tester,
        {required bool inList, bool reduced = false}) async {
      var taps = 0;
      final button = TeamFadeButton(label: 'Go', onPressed: () => taps++);
      await tester.pumpWidget(MaterialApp(
        theme: RvmTheme.light(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: Scaffold(
              body: inList
                  ? ListView(
                      children: [button, const SizedBox(height: 2000)])
                  : Center(child: button),
            ),
          ),
        ),
      ));
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      // Every frame for 400 ms (the press and the spring-back are 240).
      final scales = <double>[_scale(tester)];
      for (var t = 0; t < 40; t++) {
        await tester.pump(const Duration(milliseconds: 10));
        scales.add(_scale(tester));
      }
      expect(taps, 1, reason: 'the tap runs the handler');
      return scales;
    }

    testWidgets('a 50 ms tap in a list goes down to 0.97 and back',
        (tester) async {
      final scales = await quickTap(tester, inList: true);
      final bottom = scales.reduce((a, b) => a < b ? a : b);
      expect(bottom, closeTo(RvmMotion.pressScale, 1e-6),
          reason: 'the press plays to the bottom');
      // Down, then up: never pressed again after it starts coming back.
      final at = scales.indexOf(bottom);
      for (var i = at + 1; i < scales.length; i++) {
        expect(scales[i], greaterThanOrEqualTo(scales[i - 1]));
      }
      expect(scales.last, 1, reason: 'it springs back');
      // 120 ms down, 120 ms back (a frame of slack each way).
      expect(at * 10, inInclusiveRange(110, 140));
      expect(scales.indexOf(1, at) * 10, inInclusiveRange(230, 270));
    });

    testWidgets('a 50 ms tap outside a list: the same full press',
        (tester) async {
      final scales = await quickTap(tester, inList: false);
      expect(scales.reduce((a, b) => a < b ? a : b),
          closeTo(RvmMotion.pressScale, 1e-6));
      expect(scales.last, 1);
    });

    testWidgets('a quick tap under reduce motion: no scale', (tester) async {
      final scales = await quickTap(tester, inList: true, reduced: true);
      expect(scales.every((s) => s == 1), isTrue);
    });

    testWidgets('pressed again while springing back: it goes down again',
        (tester) async {
      await _pump(tester, TeamFadeButton(label: 'Go', onPressed: go));
      final first =
          await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(kPressTimeout);
      await tester.pump(RvmMotion.fast);
      await first.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final rising = _scale(tester);
      expect(rising, greaterThan(RvmMotion.pressScale));
      final second =
          await tester.startGesture(tester.getCenter(find.text('Go')));
      await tester.pump(kPressTimeout);
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), closeTo(RvmMotion.pressScale, 1e-9));
      await second.up();
      await tester.pump();
      await tester.pump(RvmMotion.fast);
      expect(_scale(tester), 1);
    });

    testWidgets('a tap still runs the handler', (tester) async {
      var taps = 0;
      await _pump(tester, TeamFadeButton(label: 'Go', onPressed: () => taps++));
      await tester.tap(find.text('Go'));
      await tester.pump(RvmMotion.fast);
      expect(taps, 1);
    });
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    final p = dark ? RvmPalette.dark : RvmPalette.light;

    group('$name: colours (components.html .btn-*)', () {
      // kind: (widget, fade stops or null, flat fill, words, edge)
      final kinds = <String, (Widget, List<Color>?, Color, Color, Color?)>{
        'fade': (
          TeamFadeButton(label: 'Go', onPressed: go),
          [p.primaryFrom, p.primaryTo],
          p.primaryFrom,
          p.onPrimary,
          null
        ),
        'whatsapp': (
          TeamWhatsAppButton(label: 'Go', onPressed: go),
          [p.whatsappFrom, p.whatsappTo],
          p.whatsappFrom,
          p.onWhatsapp,
          null
        ),
        'danger': (
          TeamDangerButton(label: 'Go', onPressed: go),
          [p.dangerFrom, p.dangerTo],
          p.dangerFrom,
          p.onDangerFade,
          null
        ),
        'dark': (
          TeamDarkButton(label: 'Go', onPressed: go),
          null,
          p.inverse,
          p.onInverse,
          null
        ),
        'outline': (
          TeamOutlineButton(label: 'Go', onPressed: go),
          null,
          p.surface,
          p.text,
          p.border
        ),
        'danger outline': (
          TeamDangerOutlineButton(label: 'Go', onPressed: go),
          null,
          p.bg,
          p.danger,
          p.danger
        ),
      };
      for (final MapEntry(key: kind, value: (button, stops, fill, words, edge))
          in kinds.entries) {
        testWidgets(kind, (tester) async {
          await _pump(tester, button, dark: dark);
          final style = _style(tester);
          expect(style.backgroundColor!.resolve({}), fill);
          expect(style.foregroundColor!.resolve({}), words);
          expect(drawnColor(tester, find.text('Go')), words);
          expect(_fade(tester)?.colors, stops);
          for (final under in stops ?? [fill]) {
            expect(contrast(words, under), greaterThanOrEqualTo(4.5),
                reason: '$kind: $words on $under');
          }
          if (edge != null) {
            final side = style.side!.resolve({})!;
            expect(side.color, edge);
            expect(side.width, kind == 'outline' ? 1 : 1.5);
          }
          expect(style.shape!.resolve({}), isA<StadiumBorder>());
        });
      }

      testWidgets('text: the text colour, never orange (README rule 2)',
          (tester) async {
        await _pump(tester, TeamTextButton(label: 'View logs', onPressed: go),
            dark: dark);
        final words = drawnColor(tester, find.text('View logs'));
        expect(words, p.text);
        expect(words, isNot(p.primary));
        final style = tester.widget<RichText>(find.descendant(
            of: find.text('View logs'), matching: find.byType(RichText)));
        expect(style.text.style!.decoration, TextDecoration.underline);
        expect(tester.getSize(find.byType(TextButton)).height,
            greaterThanOrEqualTo(RvmSize.tapMin));
      });

      testWidgets('disabled is surface-2 with text-muted (.btn[disabled])',
          (tester) async {
        for (final button in [
          const TeamFadeButton(label: 'Go'),
          const TeamDarkButton(label: 'Go'),
          const TeamOutlineButton(label: 'Go'),
          const TeamDangerButton(label: 'Go'),
        ]) {
          await _pump(tester, button, dark: dark);
          final style = _style(tester);
          expect(style.backgroundColor!.resolve({WidgetState.disabled}),
              p.surface2);
          expect(drawnColor(tester, find.text('Go')), p.textMuted);
          expect(_fade(tester), isNull, reason: 'no fade when disabled');
          expect(contrast(p.textMuted, p.surface2), greaterThanOrEqualTo(4.5));
        }
      });

      testWidgets('on the shell: dark, outline and danger outline invert',
          (tester) async {
        final looks = <Widget, (Color, Color)>{
          TeamDarkButton(label: 'Go', onPressed: go): (p.onShell, p.shell),
          TeamOutlineButton(label: 'Go', onPressed: go): (
            p.shellSurface,
            p.onShell
          ),
          TeamDangerOutlineButton(label: 'Go', onPressed: go): (
            p.shellSurface,
            p.dangerOnShell
          ),
          TeamFadeButton(label: 'Go', onPressed: go): (
            p.primaryFrom,
            p.onPrimary
          ),
        };
        for (final MapEntry(key: button, value: (fill, words))
            in looks.entries) {
          await _pump(tester, button, dark: dark, shell: true);
          final style = _style(tester);
          expect(style.backgroundColor!.resolve({}), fill);
          expect(drawnColor(tester, find.text('Go')), words);
          expect(contrast(words, fill), greaterThanOrEqualTo(4.5));
        }
        await _pump(tester, TeamTextButton(label: 'Go', onPressed: go),
            dark: dark, shell: true);
        expect(drawnColor(tester, find.text('Go')), p.onShell);
      });
    });
  }

  group('the fades have no ripple, the flat buttons keep it', () {
    testWidgets('splash and overlay', (tester) async {
      for (final button in [
        TeamFadeButton(label: 'Go', onPressed: go),
        TeamWhatsAppButton(label: 'Go', onPressed: go),
        TeamDangerButton(label: 'Go', onPressed: go),
      ]) {
        await _pump(tester, button);
        final style = _style(tester);
        expect(style.splashFactory, NoSplash.splashFactory);
        for (final s in [WidgetState.pressed, WidgetState.hovered]) {
          expect(style.overlayColor!.resolve({s}), Colors.transparent);
        }
      }
      await _pump(tester, TeamDarkButton(label: 'Go', onPressed: go));
      expect(_style(tester).splashFactory, isNull,
          reason: 'the theme ripple (InkSparkle) applies');
    });

    testWidgets('a focused fade draws a ring in its words colour',
        (tester) async {
      await _pump(tester, TeamFadeButton(label: 'Go', onPressed: go));
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final ring = tester
          .widgetList<Container>(find.descendant(
              of: find.byType(FilledButton), matching: find.byType(Container)))
          .map((c) => c.foregroundDecoration)
          .whereType<ShapeDecoration>()
          .single;
      final side = (ring.shape as StadiumBorder).side;
      expect(side.color, RvmPalette.light.onPrimary);
      expect(side.width, 2);
    });
  });

  group('sizes (README: 58 / 52 / 44 / 36)', () {
    testWidgets('heights and block width', (tester) async {
      for (final (size, height) in [
        (TeamButtonSize.xl, 58.0),
        (TeamButtonSize.lg, 52.0),
        (TeamButtonSize.md, 44.0),
        (TeamButtonSize.sm, 36.0),
      ]) {
        await _pump(
            tester,
            Align(
                child: TeamDarkButton(label: 'Go', size: size, onPressed: go)));
        // The pill (the button's Material), not the padded tap target.
        final pill = tester.getSize(find.descendant(
            of: find.byType(FilledButton), matching: find.byType(Material)));
        expect(pill.height, height, reason: '$size');
        expect(pill.width, lessThan(300), reason: '$size inline');
        // The tap target is at least 48 (README).
        expect(tester.getSize(find.byType(FilledButton)).height,
            greaterThanOrEqualTo(RvmSize.tapMin));
      }
      await _pump(
          tester, TeamDarkButton(label: 'Go', block: true, onPressed: go));
      expect(tester.getSize(find.byType(FilledButton)).width, 300);
    });

    testWidgets('label sizes: 17 / 15 / 14 / 13, all 700', (tester) async {
      for (final (size, px) in [
        (TeamButtonSize.xl, 17.0),
        (TeamButtonSize.lg, 15.0),
        (TeamButtonSize.md, 14.0),
        (TeamButtonSize.sm, 13.0),
      ]) {
        await _pump(
            tester, TeamFadeButton(label: 'Go', size: size, onPressed: go));
        // Material animates a text style change (kThemeChangeDuration).
        await tester.pumpAndSettle();
        final style = tester
            .widget<RichText>(find.descendant(
                of: find.text('Go'), matching: find.byType(RichText)))
            .text
            .style!;
        expect(style.fontSize, px);
        expect(style.fontWeight, FontWeight.w700);
        expect(style.fontFamily, RvmType.bodyFamily);
      }
    });
  });

  group('TeamPrimaryButton (#156: it becomes the fade)', () {
    testWidgets('without a colour it is the orange fade, full width',
        (tester) async {
      await _pump(tester, TeamPrimaryButton(label: 'Save', onPressed: go));
      expect(_fade(tester)!.colors,
          [RvmPalette.light.primaryFrom, RvmPalette.light.primaryTo]);
      expect(_style(tester).splashFactory, NoSplash.splashFactory);
      expect(tester.getSize(find.byType(FilledButton)),
          const Size(300, RvmSize.controlLg));
    });

    testWidgets('a colour picks the kit kind of that colour', (tester) async {
      const p = RvmPalette.light;
      await _pump(tester,
          TeamPrimaryButton(label: 'Go', color: p.primary, onPressed: go));
      expect(_fade(tester), isNotNull);
      await _pump(tester,
          TeamPrimaryButton(label: 'Go', color: p.inverse, onPressed: go));
      expect(_fade(tester), isNull);
      expect(_style(tester).backgroundColor!.resolve({}), p.inverse);
      await _pump(tester,
          TeamPrimaryButton(label: 'Go', color: p.danger, onPressed: go));
      expect(_fade(tester)!.colors, [p.dangerFrom, p.dangerTo]);
      await _pump(tester,
          TeamPrimaryButton(label: 'Go', color: p.muted, onPressed: go));
      expect(_fade(tester), isNull);
      expect(_style(tester).backgroundColor!.resolve({}), p.muted);
    });

    testWidgets('busy: a spinner, disabled', (tester) async {
      var taps = 0;
      await _pump(
          tester,
          TeamPrimaryButton(
              label: 'Save', busy: true, onPressed: () => taps++));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
    });

    testWidgets('height is a minimum: large text grows it, no overflow',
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
                padding: const EdgeInsets.all(16),
                child: TeamPrimaryButton(
                    label: 'Submit Report to HR',
                    icon: Icons.send_rounded,
                    onPressed: go),
              ),
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(FilledButton)).height,
          greaterThan(RvmSize.controlLg));
      expect(find.text('Submit Report to HR'), findsOneWidget);
    });
  });
}
