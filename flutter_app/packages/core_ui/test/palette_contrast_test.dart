import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:core_ui/src/rvm_ds_tokens.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _luminance(Color c) {
  double channel(double value) {
    final v = value <= 0.03928 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    return v;
  }

  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final l1 = _luminance(a);
  final l2 = _luminance(b);
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // The kit's rule (team_app #156 "Tests: update palette_contrast_test.dart
  // to the kit's rule"; build plan section 7): every text pair the kit draws
  // reaches WCAG AA 4.5:1, in both themes. The old ivory/clay pairs are gone
  // with the flip (plan step 5); their names are aliases now (tested below).
  group('rvm-ds@1 kit pairs (WCAG AA 4.5:1)', () {
    for (final (name, p) in [
      ('light', RvmPalette.light),
      ('dark', RvmPalette.dark),
    ]) {
      // label: (foreground, background)
      final pairs = <String, (Color, Color)>{
        'text on bg': (p.text, p.bg),
        'text on surface': (p.text, p.surface),
        'text on surface2': (p.text, p.surface2),
        'textMuted on bg': (p.textMuted, p.bg),
        'textMuted on surface': (p.textMuted, p.surface),
        'textMuted on surface2': (p.textMuted, p.surface2),
        'info on bg': (p.info, p.bg),
        'info on surface2': (p.info, p.surface2),
        'onPrimary on primary': (p.onPrimary, p.primary),
        'onPrimary on primaryFrom': (p.onPrimary, p.primaryFrom),
        'onPrimary on primaryTo': (p.onPrimary, p.primaryTo),
        'onPrimary on primaryHover': (p.onPrimary, p.primaryHover),
        'onInverse on inverse': (p.onInverse, p.inverse),
        'onAccent on accent': (p.onAccent, p.accent),
        'text on accentTint': (p.text, p.accentTint),
        'textMuted on accentTint': (p.textMuted, p.accentTint),
        'text on primaryTint': (p.text, p.primaryTint),
        'textMuted on primaryTint': (p.textMuted, p.primaryTint),
        'danger on bg': (p.danger, p.bg),
        'danger on surface': (p.danger, p.surface),
        'danger on dangerTint': (p.danger, p.dangerTint),
        'onDanger on dangerFrom': (p.onDanger, p.dangerFrom),
        'onDanger on dangerTo': (p.onDanger, p.dangerTo),
        'onDangerFade on dangerFrom': (p.onDangerFade, p.dangerFrom),
        'onDangerFade on dangerTo': (p.onDangerFade, p.dangerTo),
        'onWhatsapp on whatsappFrom': (p.onWhatsapp, p.whatsappFrom),
        'onWhatsapp on whatsappTo': (p.onWhatsapp, p.whatsappTo),
        'onShell on shell': (p.onShell, p.shell),
        'onShell on shellSurface': (p.onShell, p.shellSurface),
        'onShell on shellSurface2': (p.onShell, p.shellSurface2),
        'shell on onShell (dark button in the shell)': (p.shell, p.onShell),
        'shellMuted on shell': (p.shellMuted, p.shell),
        'shellMuted on shellSurface': (p.shellMuted, p.shellSurface),
        'shellMuted on shellSurface2': (p.shellMuted, p.shellSurface2),
        'dangerOnShell on shell': (p.dangerOnShell, p.shell),
        'dangerOnShell on shellSurface': (p.dangerOnShell, p.shellSurface),
        'primary on shell': (p.primary, p.shell),
        'primary on shellSurface': (p.primary, p.shellSurface),
        'accent on shell': (p.accent, p.shell),
        'onPhoto on photo': (p.onPhoto, p.photo),
      };
      for (final pair in pairs.entries) {
        final label = '$name ${pair.key}';
        test(label, () {
          final (fg, bg) = pair.value;
          expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
        }, skip: _kitDefects[label] ?? false);
      }
    }

    test('light orange and yellow fail as text on white (README rule 2)', () {
      // The kit's reason for "orange is never small text on white" (links
      // on white use the text colour) and for yellow being a fill with dark
      // text. Both fail even the 3:1 of large text.
      final light = RvmPalette.light;
      expect(contrast(light.primary, light.bg), closeTo(2.74, 0.01));
      expect(contrast(light.primary, light.bg), lessThan(3));
      expect(contrast(light.primary, light.surface), lessThan(3));
      expect(contrast(light.accent, light.bg), lessThan(3));
      // The kit's green is WhatsApp-only, and it fails as text on white too.
      expect(contrast(light.whatsapp, light.bg), closeTo(1.96, 0.01));
    });

    test('onDanger is the kit value; onDangerFade is the passing alternative',
        () {
      // The kit pair that fails (the skips above): dark on-danger on the
      // danger fade, which is the same fade in both themes.
      expect(contrast(RvmDsDark.onDanger, RvmDsDark.dangerFrom),
          closeTo(4.14, 0.01));
      expect(contrast(RvmDsDark.onDanger, RvmDsDark.dangerTo),
          closeTo(2.18, 0.01));
      // The palette role is not patched (build plan 2.5: ask, do not patch).
      expect(RvmPalette.light.onDanger, RvmDsLight.onDanger);
      expect(RvmPalette.dark.onDanger, RvmDsDark.onDanger);
      // Text on the danger fade uses the kit's light on-danger in both
      // themes: a kit value, recorded in RvmPalette.onDangerFade.
      for (final p in [RvmPalette.light, RvmPalette.dark]) {
        expect(p.onDangerFade, RvmDsLight.onDanger);
        expect(contrast(p.onDangerFade, p.dangerFrom), closeTo(4.56, 0.01));
        expect(contrast(p.onDangerFade, p.dangerTo), closeTo(8.66, 0.01));
      }
      expect(RvmPalette.light.onDangerFade, RvmPalette.light.onDanger);
    });

    test('light focus ring is under the 3:1 of WCAG 1.4.11 (open question)',
        () {
      // Focus indicators and other non-text UI need 3:1. The kit focus is
      // the primary orange: 2.74:1 on white bg in light, lower on the
      // surfaces. Recorded here, like "orange is never small text on white",
      // so the focus theme (build plan step 6) does not ship it unnoticed.
      final light = RvmPalette.light;
      expect(contrast(light.focus, light.bg), closeTo(2.74, 0.01));
      expect(contrast(light.focus, light.bg), lessThan(3));
      expect(contrast(light.focus, light.surface), lessThan(3));
      expect(contrast(light.focus, light.surface2), lessThan(3));
      // Dark passes on every background, and so does the shell.
      final dark = RvmPalette.dark;
      expect(contrast(dark.focus, dark.bg), closeTo(6.89, 0.01));
      expect(contrast(dark.focus, dark.surface), greaterThanOrEqualTo(3));
      expect(contrast(dark.focus, dark.surface2), greaterThanOrEqualTo(3));
      for (final p in [light, dark]) {
        expect(contrast(p.focus, p.shell), greaterThanOrEqualTo(3));
        expect(contrast(p.focus, p.shellSurface), greaterThanOrEqualTo(3));
      }
    });

    test('focusRing is the recorded passing alternative (3:1 everywhere)', () {
      // The theme draws focus with focusRing (step 6): the kit focus where
      // it passes (dark), the text colour where it does not (light).
      expect(RvmPalette.light.focusRing, RvmPalette.light.text);
      expect(RvmPalette.dark.focusRing, RvmPalette.dark.focus);
      for (final p in [RvmPalette.light, RvmPalette.dark]) {
        for (final bg in [p.bg, p.surface, p.surface2]) {
          expect(contrast(p.focusRing, bg), greaterThanOrEqualTo(3));
        }
      }
    });
  });

  group('kit roles hold the generated rvm-ds@1 values', () {
    for (final (name, p, ds) in [
      ('light', RvmPalette.light, _lightTokens),
      ('dark', RvmPalette.dark, _darkTokens),
    ]) {
      test(name, () {
        final roles = _kitRoles(p);
        expect(roles.keys, ds.keys);
        for (final role in roles.keys) {
          expect(roles[role], ds[role], reason: '$name $role');
        }
      });
    }

    test('the three fades run left to right between their stops', () {
      for (final p in [RvmPalette.light, RvmPalette.dark]) {
        for (final (g, from, to) in [
          (p.primaryGradient, p.primaryFrom, p.primaryTo),
          (p.whatsappGradient, p.whatsappFrom, p.whatsappTo),
          (p.dangerGradient, p.dangerFrom, p.dangerTo),
        ]) {
          expect(g.begin, Alignment.centerLeft);
          expect(g.end, Alignment.centerRight);
          expect(g.colors, [from, to]);
        }
      }
      expect(RvmPalette.light.primaryGradient.colors,
          RvmDsLight.primaryGradient.colors);
      expect(RvmPalette.light.whatsappGradient.colors,
          RvmDsLight.whatsappGradient.colors);
      expect(RvmPalette.light.dangerGradient.colors,
          RvmDsLight.dangerGradient.colors);
    });

    test('the kit success and warning tokens are whatsapp and accent', () {
      // The palette has no success/warning field of its own: the kit's
      // green is WhatsApp-only and its warning yellow is the accent (README
      // "Colours"), so those names are the legacy aliases below.
      expect(RvmDsLight.success, RvmDsLight.whatsapp);
      expect(RvmDsDark.success, RvmDsDark.whatsapp);
      expect(RvmDsLight.warning, RvmDsLight.accent);
      expect(RvmDsDark.warning, RvmDsDark.accent);
    });
  });

  group('legacy names alias the kit roles (build plan 2.2)', () {
    for (final (name, p) in [
      ('light', RvmPalette.light),
      ('dark', RvmPalette.dark),
    ]) {
      test(name, () {
        // old name: (what it reads, the kit role it must be)
        final aliases = <String, (Color, Color)>{
          'canvas': (p.canvas, p.bg),
          'background': (p.background, p.bg),
          'card': (p.card, p.surface),
          'cardElevated': (p.cardElevated, p.surface2),
          'surfaceElevated': (p.surfaceElevated, p.surface2),
          'sand': (p.sand, p.surface2),
          'ink': (p.ink, p.text),
          'inkSecondary': (p.inkSecondary, p.text),
          'muted': (p.muted, p.textMuted),
          'subtle': (p.subtle, p.textMuted),
          'secondary': (p.secondary, p.primary),
          'onSecondary': (p.onSecondary, p.onPrimary),
          'brand': (p.brand, p.shell),
          'header': (p.header, p.shell),
          'onBrand': (p.onBrand, p.onShell),
          'onHeader': (p.onHeader, p.onShell),
          'success': (p.success, p.text),
          'successSoft': (p.successSoft, p.accentTint),
          'warning': (p.warning, p.text),
          'warningSoft': (p.warningSoft, p.bg),
          'dangerSoft': (p.dangerSoft, p.dangerTint),
          'infoSoft': (p.infoSoft, p.surface2),
          'line': (p.line, p.border),
          'outline': (p.outline, p.border),
        };
        for (final e in aliases.entries) {
          expect(e.value.$1, e.value.$2, reason: '$name ${e.key}');
        }
      });
    }

    test('the work area is white and grey, the primary orange', () {
      final light = RvmPalette.light;
      expect(light.canvas, const Color(0xFFFFFFFF));
      expect(light.card, const Color(0xFFF4F5F7));
      expect(light.primary, const Color(0xFFFE7300));
      expect(light.onPrimary, const Color(0xFF14100F));
      expect(light.brand, const Color(0xFF0E0D0C));
      expect(RvmPalette.dark.canvas, const Color(0xFF121110));
      expect(RvmPalette.dark.brand, const Color(0xFF070606));
    });

    test('the old status pairs still read on their fills', () {
      // The legacy names keep their old pairings legible (good, warning,
      // bad, info on their soft fills).
      for (final p in [RvmPalette.light, RvmPalette.dark]) {
        expect(contrast(p.success, p.successSoft), greaterThanOrEqualTo(4.5));
        expect(contrast(p.warning, p.warningSoft), greaterThanOrEqualTo(4.5));
        expect(contrast(p.danger, p.dangerSoft), greaterThanOrEqualTo(4.5));
        expect(contrast(p.info, p.infoSoft), greaterThanOrEqualTo(4.5));
        expect(contrast(p.onBrand, p.brand), greaterThanOrEqualTo(4.5));
        expect(contrast(p.ink, p.card), greaterThanOrEqualTo(4.5));
        expect(contrast(p.subtle, p.card), greaterThanOrEqualTo(4.5));
      }
    });
  });

  test('both ThemeData carry the matching palette extension', () {
    final light = RvmTheme.light();
    final dark = RvmTheme.dark();
    expect(light.extension<RvmPalette>(), RvmPalette.light);
    expect(dark.extension<RvmPalette>(), RvmPalette.dark);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.scaffoldBackgroundColor, RvmPalette.light.bg);
    expect(dark.scaffoldBackgroundColor, RvmPalette.dark.bg);
  });

  test('copyWith and lerp preserve every role', () {
    final custom = RvmPalette.light.copyWith(primary: const Color(0xFF123456));
    expect(custom.primary, const Color(0xFF123456));
    expect(custom.secondary, const Color(0xFF123456), reason: 'alias');
    expect(custom.bg, RvmPalette.light.bg);

    final mid = RvmPalette.light.lerp(RvmPalette.dark, 0.5);
    expect(mid.bg, isNot(RvmPalette.light.bg));
    expect(mid.bg, isNot(RvmPalette.dark.bg));
    expect(mid.canvas, mid.bg, reason: 'alias');
    expect(RvmPalette.dark.lerp(null, 0.5), RvmPalette.dark);
  });

  test('copyWith sets each kit role on its own', () {
    const probe = Color(0xFF123456);
    final base = RvmPalette.light;
    final setters = <String, RvmPalette Function(RvmPalette)>{
      'bg': (p) => p.copyWith(bg: probe),
      'surface': (p) => p.copyWith(surface: probe),
      'surface2': (p) => p.copyWith(surface2: probe),
      'text': (p) => p.copyWith(text: probe),
      'textMuted': (p) => p.copyWith(textMuted: probe),
      'border': (p) => p.copyWith(border: probe),
      'primary': (p) => p.copyWith(primary: probe),
      'onPrimary': (p) => p.copyWith(onPrimary: probe),
      'primaryHover': (p) => p.copyWith(primaryHover: probe),
      'primaryFrom': (p) => p.copyWith(primaryFrom: probe),
      'primaryTo': (p) => p.copyWith(primaryTo: probe),
      'primaryTint': (p) => p.copyWith(primaryTint: probe),
      'inverse': (p) => p.copyWith(inverse: probe),
      'onInverse': (p) => p.copyWith(onInverse: probe),
      'accent': (p) => p.copyWith(accent: probe),
      'onAccent': (p) => p.copyWith(onAccent: probe),
      'accentTint': (p) => p.copyWith(accentTint: probe),
      'danger': (p) => p.copyWith(danger: probe),
      'onDanger': (p) => p.copyWith(onDanger: probe),
      'dangerFrom': (p) => p.copyWith(dangerFrom: probe),
      'dangerTo': (p) => p.copyWith(dangerTo: probe),
      'dangerTint': (p) => p.copyWith(dangerTint: probe),
      'info': (p) => p.copyWith(info: probe),
      'focus': (p) => p.copyWith(focus: probe),
      'whatsapp': (p) => p.copyWith(whatsapp: probe),
      'whatsappFrom': (p) => p.copyWith(whatsappFrom: probe),
      'whatsappTo': (p) => p.copyWith(whatsappTo: probe),
      'onWhatsapp': (p) => p.copyWith(onWhatsapp: probe),
      'shell': (p) => p.copyWith(shell: probe),
      'onShell': (p) => p.copyWith(onShell: probe),
      'shellMuted': (p) => p.copyWith(shellMuted: probe),
      'shellSurface': (p) => p.copyWith(shellSurface: probe),
      'shellSurface2': (p) => p.copyWith(shellSurface2: probe),
      'shellBorder': (p) => p.copyWith(shellBorder: probe),
      'dangerOnShell': (p) => p.copyWith(dangerOnShell: probe),
      'photo': (p) => p.copyWith(photo: probe),
      'onPhoto': (p) => p.copyWith(onPhoto: probe),
      'paper': (p) => p.copyWith(paper: probe),
    };
    expect(setters.keys, _kitRoles(base).keys);
    final before = _kitRoles(base);
    for (final entry in setters.entries) {
      final after = _kitRoles(entry.value(base));
      for (final role in before.keys) {
        expect(after[role], role == entry.key ? probe : before[role],
            reason: 'copyWith(${entry.key}:) changed $role');
      }
      expect(entry.value(base).isDark, base.isDark);
    }
  });

  test('lerp runs every kit role from light to dark', () {
    final light = _kitRoles(RvmPalette.light);
    final dark = _kitRoles(RvmPalette.dark);
    final start = _kitRoles(RvmPalette.light.lerp(RvmPalette.dark, 0));
    final end = _kitRoles(RvmPalette.light.lerp(RvmPalette.dark, 1));
    final mid = _kitRoles(RvmPalette.light.lerp(RvmPalette.dark, 0.5));
    for (final role in light.keys) {
      expect(start[role], light[role], reason: role);
      expect(end[role], dark[role], reason: role);
      expect(mid[role], Color.lerp(light[role], dark[role], 0.5), reason: role);
    }
    expect(RvmPalette.light.copyWith().isDark, isFalse);
    expect(_kitRoles(RvmPalette.dark.copyWith()), dark);
    expect(RvmPalette.light.lerp(RvmPalette.dark, 0.49).isDark, isFalse);
    expect(RvmPalette.light.lerp(RvmPalette.dark, 0.5).isDark, isTrue);
  });
}

/// Kit pairs that fail AA, held as explicit skips until Prakash answers
/// (build plan 2.5, section 7 and section 10 question 2). The kit is
/// approved as it is, so the palette keeps the kit value and the screens use
/// RvmPalette.onDangerFade, which passes (tested above).
const _kitDefects = <String, String>{
  'dark onDanger on dangerFrom': 'kit defect, question open: dark on-danger '
      '#14100F is 4.14:1 on danger-from #D8394A; text on the fade uses '
      'onDangerFade',
  'dark onDanger on dangerTo': 'kit defect, question open: dark on-danger '
      '#14100F is 2.18:1 on danger-to #96151F; text on the fade uses '
      'onDangerFade',
};

/// Every rvm-ds@1 kit role on the palette, by name.
Map<String, Color> _kitRoles(RvmPalette p) => {
      'bg': p.bg,
      'surface': p.surface,
      'surface2': p.surface2,
      'text': p.text,
      'textMuted': p.textMuted,
      'border': p.border,
      'primary': p.primary,
      'onPrimary': p.onPrimary,
      'primaryHover': p.primaryHover,
      'primaryFrom': p.primaryFrom,
      'primaryTo': p.primaryTo,
      'primaryTint': p.primaryTint,
      'inverse': p.inverse,
      'onInverse': p.onInverse,
      'accent': p.accent,
      'onAccent': p.onAccent,
      'accentTint': p.accentTint,
      'danger': p.danger,
      'onDanger': p.onDanger,
      'dangerFrom': p.dangerFrom,
      'dangerTo': p.dangerTo,
      'dangerTint': p.dangerTint,
      'info': p.info,
      'focus': p.focus,
      'whatsapp': p.whatsapp,
      'whatsappFrom': p.whatsappFrom,
      'whatsappTo': p.whatsappTo,
      'onWhatsapp': p.onWhatsapp,
      'shell': p.shell,
      'onShell': p.onShell,
      'shellMuted': p.shellMuted,
      'shellSurface': p.shellSurface,
      'shellSurface2': p.shellSurface2,
      'shellBorder': p.shellBorder,
      'dangerOnShell': p.dangerOnShell,
      'photo': p.photo,
      'onPhoto': p.onPhoto,
      'paper': p.paper,
    };

/// The generated value each kit role must hold.
const _lightTokens = <String, Color>{
  'bg': RvmDsLight.bg,
  'surface': RvmDsLight.surface,
  'surface2': RvmDsLight.surface2,
  'text': RvmDsLight.text,
  'textMuted': RvmDsLight.textMuted,
  'border': RvmDsLight.border,
  'primary': RvmDsLight.primary,
  'onPrimary': RvmDsLight.onPrimary,
  'primaryHover': RvmDsLight.primaryHover,
  'primaryFrom': RvmDsLight.primaryFrom,
  'primaryTo': RvmDsLight.primaryTo,
  'primaryTint': RvmDsLight.primaryTint,
  'inverse': RvmDsLight.secondary,
  'onInverse': RvmDsLight.onSecondary,
  'accent': RvmDsLight.accent,
  'onAccent': RvmDsLight.onAccent,
  'accentTint': RvmDsLight.accentTint,
  'danger': RvmDsLight.danger,
  'onDanger': RvmDsLight.onDanger,
  'dangerFrom': RvmDsLight.dangerFrom,
  'dangerTo': RvmDsLight.dangerTo,
  'dangerTint': RvmDsLight.dangerTint,
  'info': RvmDsLight.info,
  'focus': RvmDsLight.focus,
  'whatsapp': RvmDsLight.whatsapp,
  'whatsappFrom': RvmDsLight.whatsappFrom,
  'whatsappTo': RvmDsLight.whatsappTo,
  'onWhatsapp': RvmDsLight.onWhatsapp,
  'shell': RvmDsLight.shell,
  'onShell': RvmDsLight.onShell,
  'shellMuted': RvmDsLight.shellMuted,
  'shellSurface': RvmDsLight.shellSurface,
  'shellSurface2': RvmDsLight.shellSurface2,
  'shellBorder': RvmDsLight.shellBorder,
  'dangerOnShell': RvmDsLight.dangerOnShell,
  'photo': RvmDsLight.photo,
  'onPhoto': RvmDsLight.onPhoto,
  'paper': RvmDsLight.paper,
};

const _darkTokens = <String, Color>{
  'bg': RvmDsDark.bg,
  'surface': RvmDsDark.surface,
  'surface2': RvmDsDark.surface2,
  'text': RvmDsDark.text,
  'textMuted': RvmDsDark.textMuted,
  'border': RvmDsDark.border,
  'primary': RvmDsDark.primary,
  'onPrimary': RvmDsDark.onPrimary,
  'primaryHover': RvmDsDark.primaryHover,
  'primaryFrom': RvmDsDark.primaryFrom,
  'primaryTo': RvmDsDark.primaryTo,
  'primaryTint': RvmDsDark.primaryTint,
  'inverse': RvmDsDark.secondary,
  'onInverse': RvmDsDark.onSecondary,
  'accent': RvmDsDark.accent,
  'onAccent': RvmDsDark.onAccent,
  'accentTint': RvmDsDark.accentTint,
  'danger': RvmDsDark.danger,
  'onDanger': RvmDsDark.onDanger,
  'dangerFrom': RvmDsDark.dangerFrom,
  'dangerTo': RvmDsDark.dangerTo,
  'dangerTint': RvmDsDark.dangerTint,
  'info': RvmDsDark.info,
  'focus': RvmDsDark.focus,
  'whatsapp': RvmDsDark.whatsapp,
  'whatsappFrom': RvmDsDark.whatsappFrom,
  'whatsappTo': RvmDsDark.whatsappTo,
  'onWhatsapp': RvmDsDark.onWhatsapp,
  'shell': RvmDsDark.shell,
  'onShell': RvmDsDark.onShell,
  'shellMuted': RvmDsDark.shellMuted,
  'shellSurface': RvmDsDark.shellSurface,
  'shellSurface2': RvmDsDark.shellSurface2,
  'shellBorder': RvmDsDark.shellBorder,
  'dangerOnShell': RvmDsDark.dangerOnShell,
  'photo': RvmDsDark.photo,
  'onPhoto': RvmDsDark.onPhoto,
  'paper': RvmDsDark.paper,
};
