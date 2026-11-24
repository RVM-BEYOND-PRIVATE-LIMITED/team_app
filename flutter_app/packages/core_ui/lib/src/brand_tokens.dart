import 'package:flutter/material.dart';

import 'rvm_ds_tokens.g.dart';

/// Brand primitives shared across both apps. Change here => changes everywhere.
///
/// Team RVM's palette is taken from the 2026 design reference: ironwood-brown
/// headers, a warm ivory canvas, white cards with hairline sand borders, clay
/// primary actions and a forge-orange accent for links and live markers.
abstract final class RvmColors {
  static const brand = Color(0xFF7D432E); // clay — primary action
  static const studentSeed = Color(0xFF1E5EFF);
  static const staffSeed = Color(0xFF0F766E);
  static const teamSeed = Color(0xFFB04E24); // Forge Orange accent (AA on ivory)
  static const ironwood = Color(0xFF2E1712); // header top
  static const ironwoodEnd = Color(0xFF52201A); // header gradient end
  static const clay = Color(0xFF7D432E);
  static const clayDark = Color(0xFF673725);
  static const claySoft = Color(0xFFF6E9E1);
  static const ivory = Color(0xFFF9F6F1); // page canvas
  static const cream = Color(0xFFFDF8F1); // tinted fill
  static const sand = Color(0xFFF3EBE1);
  static const line = Color(0xFFEDE4DA); // hairline card border
  static const ink = Color(0xFF2D2420);
  static const muted = Color(0xFF6E6157); // AA on ivory and white
  static const subtle = Color(0xFF7B6E64); // AA on white
  static const white = Color(0xFFFFFFFF);

  static const danger = Color(0xFFB23A30);
  static const dangerSoft = Color(0xFFFBECEA);
  static const success = Color(0xFF147A52);
  static const successSoft = Color(0xFFE7F6EE);
  static const warning = Color(0xFF8A5A00);
  static const warningSoft = Color(0xFFFDF6E3);
  static const info = Color(0xFF3D5BB5);
  static const infoSoft = Color(0xFFEEF2FD);
}

/// 4pt spacing scale. xs ... xl are the kit's space 1, 2, 4, 6 and 8; the
/// s* names add the kit steps the old scale did not have (rvm-ds@1 `space`).
abstract final class RvmSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;

  static const s3 = RvmDsSpace.s3; // 12
  static const s5 = RvmDsSpace.s5; // 20
  static const s10 = RvmDsSpace.s10; // 40
  static const s12 = RvmDsSpace.s12; // 48
  static const s16 = RvmDsSpace.s16; // 64
}

abstract final class RvmRadii {
  static const xs = 8.0;
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 18.0;
  static const xl = 24.0;
}

/// rvm-ds@1 corner radii (`radius`). [RvmRadii] keeps the old values until
/// the flip (build plan step 5).
abstract final class RvmRadius {
  static const sm = RvmDsRadius.sm; // 8
  static const md = RvmDsRadius.md; // 12: list-row icon boxes
  static const lg = RvmDsRadius.lg; // 16: fields, quick-action tiles
  static const xl = RvmDsRadius.xl; // 22: the floating tab bar
  static const card = RvmDsRadius.card; // 18: cards
  static const full = RvmDsRadius.full; // pills: buttons, chips, tabs

  /// Bottom corners of the summary block under the app bar (README "Shape
  /// and size": "rounded bottom corners (26)"; components.html `.hero`).
  static const summary = 26.0;
}

/// rvm-ds@1 sizes (`size`), in logical pixels.
abstract final class RvmSize {
  /// Button heights (README: 58 main action in a summary block, 52
  /// standard, 44 secondary, 36 small).
  static const controlSm = RvmDsSize.controlSm;
  static const controlMd = RvmDsSize.controlMd;
  static const controlLg = RvmDsSize.controlLg;
  static const controlXl = RvmDsSize.controlXl;

  /// Minimum tap target in the apps (`tap-min-app`).
  static const tapMin = RvmDsSize.tapMinApp;

  static const iconSm = RvmDsSize.iconSm;
  static const iconMd = RvmDsSize.iconMd;
  static const iconLg = RvmDsSize.iconLg;
  static const appBar = RvmDsSize.appBar;
  static const tabBar = RvmDsSize.tabBar;
  static const field = RvmDsSize.field;
}

/// rvm-ds@1 shadows (`shadow`). Cards have none (README "Cards: ... no
/// shadow"); [sm] is the selected segmented tab and the switch thumb.
abstract final class RvmShadow {
  static const sm = RvmDsShadow.sm;
  static const md = RvmDsShadow.md;
  static const lg = RvmDsShadow.lg;

  /// The orange glow under the main (fade) button.
  static const glowPrimary = RvmDsShadow.glowPrimary;
}

/// rvm-ds@1 motion (`motion`; README "Motion").
abstract final class RvmMotion {
  /// 120 ms: the button press.
  static const fast = RvmDsMotion.fast;

  /// 200 ms: screen changes and small state changes.
  static const base = RvmDsMotion.base;

  /// 320 ms: bottom sheets.
  static const slow = RvmDsMotion.slow;

  /// The kit easing, `cubic-bezier(.2,.8,.2,1)`.
  static const curve = RvmDsMotion.easing;

  /// "Button press: scale to 0.97 in 120 ms" (README "Motion";
  /// components.html `.btn:active{transform:scale(.97)}`).
  static const pressScale = 0.97;

  /// Whether the phone asks for reduced motion (README "Motion": "Respect
  /// the phone's reduce motion setting"; Android "Remove animations", iOS
  /// "Reduce Motion"). Every animated kit widget checks this and shows its
  /// end state at once when it is on. False where there is no MediaQuery.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [duration], or [Duration.zero] when [reduced].
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}

/// The type scale used by the design reference. Plus Jakarta Sans is bundled in
/// `rvm_team_app/assets/fonts`; the family name is set by [RvmTheme].
abstract final class RvmType {
  static const family = 'PlusJakartaSans';

  static TextTheme textTheme(Color ink, Color muted) => TextTheme(
        displaySmall: TextStyle(
            fontFamily: family,
            fontSize: 30,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: ink),
        headlineMedium: TextStyle(
            fontFamily: family,
            fontSize: 24,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: ink),
        headlineSmall: TextStyle(
            fontFamily: family,
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: ink),
        titleLarge: TextStyle(
            fontFamily: family,
            fontSize: 18,
            height: 1.3,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: ink),
        titleMedium: TextStyle(
            fontFamily: family,
            fontSize: 15.5,
            height: 1.35,
            fontWeight: FontWeight.w600,
            color: ink),
        titleSmall: TextStyle(
            fontFamily: family,
            fontSize: 14,
            height: 1.35,
            fontWeight: FontWeight.w600,
            color: ink),
        bodyLarge: TextStyle(
            fontFamily: family,
            fontSize: 14.5,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: ink),
        bodyMedium: TextStyle(
            fontFamily: family,
            fontSize: 13.5,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: ink),
        bodySmall: TextStyle(
            fontFamily: family,
            fontSize: 12,
            height: 1.4,
            fontWeight: FontWeight.w400,
            color: muted),
        labelLarge: TextStyle(
            fontFamily: family,
            fontSize: 12.5,
            height: 1.3,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
            color: ink),
        labelMedium: TextStyle(
            fontFamily: family,
            fontSize: 11,
            height: 1.3,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            color: muted),
        labelSmall: TextStyle(
            fontFamily: family,
            fontSize: 10,
            height: 1.3,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: muted),
      );
}
