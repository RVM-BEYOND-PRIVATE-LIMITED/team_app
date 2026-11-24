// RvmType on the rvm-ds@1 type scale (team_app #156 "Fonts"; build plan
// 2.3; kit tokens `type`, components.html).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('families are the kit fonts, with Noto Sans Devanagari as fallback', () {
    expect(RvmType.displayFamily, 'Outfit');
    expect(RvmType.bodyFamily, 'Inter');
    expect(RvmType.monoFamily, 'JetBrains Mono');
    expect(RvmType.devanagariFamily, 'Noto Sans Devanagari');
    expect(RvmType.fallback, ['Noto Sans Devanagari']);
    expect(RvmType.family, 'Inter');
  });

  group('kit steps', () {
    // style: family, size, line, weight, tracking in px
    final steps =
        <String, (TextStyle, String, double, double, FontWeight, double)>{
      'display': (RvmType.display, 'Outfit', 40, 44, FontWeight.w600, -0.8),
      'h1': (RvmType.h1, 'Outfit', 28, 32, FontWeight.w600, -0.56),
      'h2': (RvmType.h2, 'Outfit', 22, 26, FontWeight.w600, -0.44),
      'h3': (RvmType.h3, 'Outfit', 18, 22, FontWeight.w600, -0.18),
      'body': (RvmType.body, 'Inter', 15, 22, FontWeight.w500, 0),
      'body-sm': (RvmType.bodySm, 'Inter', 13, 19, FontWeight.w500, 0),
      'label': (RvmType.label, 'Inter', 13, 16, FontWeight.w700, 0),
      'caption': (RvmType.caption, 'Inter', 12, 16, FontWeight.w600, 0),
      'app-bar title': (
        RvmType.appBarTitle,
        'Inter',
        17,
        22,
        FontWeight.w700,
        0
      ),
      'stat': (RvmType.stat, 'Outfit', 30, 34, FontWeight.w600, 0),
    };
    steps.forEach((name, e) {
      final (style, family, size, line, weight, tracking) = e;
      test(name, () {
        expect(style.fontFamily, family);
        expect(style.fontFamilyFallback, RvmType.fallback);
        expect(style.fontSize, size);
        expect(style.height! * size, closeTo(line, 1e-9));
        expect(style.fontWeight, weight);
        expect(style.letterSpacing, closeTo(tracking, 1e-9));
        expect(style.leadingDistribution, TextLeadingDistribution.even);
        expect(style.color, isNull, reason: 'the theme sets colours');
      });
    });

    test('buttons, pill, tab label and mono (components.html)', () {
      for (final (style, size, weight) in [
        (RvmType.buttonXl, 17.0, FontWeight.w700),
        (RvmType.buttonLg, 15.0, FontWeight.w700),
        (RvmType.buttonMd, 14.0, FontWeight.w700),
        (RvmType.buttonSm, 13.0, FontWeight.w700),
        (RvmType.pill, 12.0, FontWeight.w700),
        (RvmType.tabLabel, 11.0, FontWeight.w600),
        (RvmType.tabLabelActive, 11.0, FontWeight.w800),
      ]) {
        expect(style.fontFamily, 'Inter');
        expect(style.fontSize, size);
        expect(style.fontWeight, weight);
        expect(style.fontFamilyFallback, RvmType.fallback);
      }
      expect(RvmType.mono.fontFamily, 'JetBrains Mono');
      expect(RvmType.mono.fontSize, 12);
      expect(RvmType.mono.fontWeight, FontWeight.w700);
      expect(RvmType.mono.fontFamilyFallback, RvmType.fallback);
    });
  });

  group('TextTheme', () {
    const ink = Color(0xFF111111);
    const muted = Color(0xFF777777);
    final t = RvmType.textTheme(ink, muted);

    test('kit steps fill the slots of build plan 2.3', () {
      void same(TextStyle? slot, TextStyle step, Color colour) {
        expect(slot, step.copyWith(color: colour));
      }

      same(t.displaySmall, RvmType.display, ink);
      same(t.headlineMedium, RvmType.h1, ink);
      same(t.headlineSmall, RvmType.h2, ink);
      same(t.titleLarge, RvmType.h3, ink);
      same(t.bodyLarge, RvmType.body, ink);
      same(t.bodyMedium, RvmType.bodySm, ink);
      same(t.bodySmall, RvmType.caption, muted);
      same(t.labelLarge, RvmType.label, ink);
    });

    test('the other heading slots are Outfit 600', () {
      for (final (slot, size) in [
        (t.displayLarge, 57.0),
        (t.displayMedium, 45.0),
        (t.headlineLarge, 32.0),
      ]) {
        expect(slot!.fontFamily, 'Outfit');
        expect(slot.fontWeight, FontWeight.w600);
        expect(slot.fontSize, size);
        expect(slot.letterSpacing, closeTo(-0.02 * size, 1e-9));
        expect(slot.color, ink);
      }
    });

    test('slots with no kit step keep their size and weight, in Inter', () {
      for (final (slot, size, height, weight, spacing, colour) in [
        (t.titleMedium, 15.5, 1.35, FontWeight.w600, null, ink),
        (t.titleSmall, 14.0, 1.35, FontWeight.w600, null, ink),
        (t.labelMedium, 11.0, 1.3, FontWeight.w600, 0.3, muted),
        (t.labelSmall, 10.0, 1.3, FontWeight.w700, 0.6, muted),
      ]) {
        expect(slot!.fontFamily, 'Inter');
        expect(slot.fontSize, size);
        expect(slot.height, height);
        expect(slot.fontWeight, weight);
        expect(slot.letterSpacing, spacing);
        expect(slot.color, colour);
      }
    });

    test('every slot falls back to Noto Sans Devanagari', () {
      final slots = [
        t.displayLarge, t.displayMedium, t.displaySmall, //
        t.headlineLarge, t.headlineMedium, t.headlineSmall,
        t.titleLarge, t.titleMedium, t.titleSmall,
        t.bodyLarge, t.bodyMedium, t.bodySmall,
        t.labelLarge, t.labelMedium, t.labelSmall,
      ];
      for (final slot in slots) {
        expect(slot!.fontFamilyFallback, ['Noto Sans Devanagari']);
      }
    });
  });

  test('RvmTheme uses Inter with the Devanagari fallback in both modes', () {
    for (final theme in [RvmTheme.light(), RvmTheme.dark()]) {
      expect(theme.textTheme.bodyLarge!.fontFamily, 'Inter');
      expect(theme.textTheme.bodyLarge!.fontFamilyFallback,
          contains('Noto Sans Devanagari'));
      expect(theme.textTheme.headlineSmall!.fontFamily, 'Outfit');
      expect(theme.textTheme.bodySmall!.fontWeight, FontWeight.w600);
      // ThemeData.fontFamily also reaches the styles it builds itself.
      expect(theme.primaryTextTheme.bodyLarge!.fontFamily, 'Inter');
      expect(theme.primaryTextTheme.bodyLarge!.fontFamilyFallback,
          contains('Noto Sans Devanagari'));
    }
  });
}
