// The rvm-ds@1 size, radius, spacing, shadow and motion tokens that
// brand_tokens.dart exposes to the app (team_app #156, build plan 2.3).

import 'package:core_ui/core_ui.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('RvmMotion: 120 / 200 / 320 ms, the kit easing, press scale 0.97', () {
    expect(RvmMotion.fast, const Duration(milliseconds: 120));
    expect(RvmMotion.base, const Duration(milliseconds: 200));
    expect(RvmMotion.slow, const Duration(milliseconds: 320));
    expect(RvmMotion.curve, isA<Cubic>());
    expect(
      [
        RvmMotion.curve.a,
        RvmMotion.curve.b,
        RvmMotion.curve.c,
        RvmMotion.curve.d
      ],
      [0.2, 0.8, 0.2, 1.0],
    );
    expect(RvmMotion.curve.transform(0), 0);
    expect(RvmMotion.curve.transform(1), 1);
    expect(RvmMotion.pressScale, 0.97);
  });

  test('RvmRadius', () {
    expect(RvmRadius.sm, 8);
    expect(RvmRadius.md, 12);
    expect(RvmRadius.lg, 16);
    expect(RvmRadius.xl, 22);
    expect(RvmRadius.card, 18);
    expect(RvmRadius.full, 9999);
    expect(RvmRadius.summary, 26);
  });

  test('RvmSize', () {
    expect(RvmSize.controlSm, 36);
    expect(RvmSize.controlMd, 44);
    expect(RvmSize.controlLg, 52);
    expect(RvmSize.controlXl, 58);
    expect(RvmSize.tapMin, 48);
    expect(RvmSize.iconSm, 16);
    expect(RvmSize.iconMd, 20);
    expect(RvmSize.iconLg, 24);
    expect(RvmSize.appBar, 56);
    expect(RvmSize.tabBar, 62);
    expect(RvmSize.field, 56);
  });

  test('RvmSpacing keeps xs..xl and gains the missing kit steps', () {
    expect([
      RvmSpacing.xs,
      RvmSpacing.sm,
      RvmSpacing.md,
      RvmSpacing.lg,
      RvmSpacing.xl
    ], [
      4,
      8,
      16,
      24,
      32
    ]);
    expect([
      RvmSpacing.s3,
      RvmSpacing.s5,
      RvmSpacing.s10,
      RvmSpacing.s12,
      RvmSpacing.s16
    ], [
      12,
      20,
      40,
      48,
      64
    ]);
  });

  test('RvmShadow', () {
    // blurRadius is the CSS blur converted to the same Gaussian
    // (tool/gen_tokens.dart cssBlurToBlurRadius): sigma = CSS blur / 2.
    expect(RvmShadow.sm.single.offset, const Offset(0, 1));
    expect(RvmShadow.sm.single.blurRadius, 0.87);
    expect(RvmShadow.sm.single.blurSigma, closeTo(1, 0.01));
    expect(RvmShadow.md.single.offset, const Offset(0, 6));
    expect(RvmShadow.lg.single.blurRadius, 33.78);
    final glow = RvmShadow.glowPrimary.single;
    expect(glow.color, const Color(0x99FE5A00));
    expect(glow.offset, const Offset(0, 12));
    expect(glow.blurRadius, 18.19);
    expect(glow.blurSigma, closeTo(11, 0.01), reason: 'CSS blur 22');
    expect(glow.spreadRadius, -10);
  });

  test('the old radius names are on the kit scale (build plan 2.3)', () {
    expect([RvmRadii.xs, RvmRadii.sm, RvmRadii.md, RvmRadii.lg, RvmRadii.xl],
        [8, 12, 16, 18, 22]);
    expect(RvmRadii.xs, RvmRadius.sm);
    expect(RvmRadii.sm, RvmRadius.md);
    expect(RvmRadii.md, RvmRadius.lg, reason: 'fields: radius 16');
    expect(RvmRadii.lg, RvmRadius.card, reason: 'cards: radius 18');
    expect(RvmRadii.xl, RvmRadius.xl);
  });

  test('RvmBrand: the logo orange on the shell plate (build plan 6)', () {
    expect(RvmBrand.logo, const Color(0xFFFE7300));
    expect(RvmBrand.logo, RvmPalette.light.primary);
    expect(RvmBrand.plate, const Color(0xFF0E0D0C));
    expect(RvmBrand.plate, RvmPalette.light.shell);
    expect(RvmBrand.notificationTint, RvmBrand.logo);
    // Fixed values: the phone draws them before the app picks its theme.
    for (final c in [RvmBrand.plate, RvmBrand.logo]) {
      expect(c.a, 1.0, reason: 'opaque');
    }
  });

  test('RvmColors: the names a call site still reads (build plan 2.2)', () {
    final light = RvmPalette.light;
    expect(RvmColors.clay, light.primary);
    expect(RvmColors.danger, light.danger);
    expect(RvmColors.white, const Color(0xFFFFFFFF));
    // The other apps' seeds are not part of the Team look.
    expect(RvmColors.studentSeed, const Color(0xFF1E5EFF));
    expect(RvmColors.staffSeed, const Color(0xFF0F766E));
  });
}
