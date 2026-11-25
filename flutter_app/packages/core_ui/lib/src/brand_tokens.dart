import 'package:flutter/material.dart';

import 'rvm_ds_tokens.g.dart';

/// Legacy brand constants, kept so old call sites compile while the screens
/// move onto `RvmPalette` (team_app #156, build plan 2.2). Each name now
/// holds the rvm-ds@1 LIGHT value of the kit role that replaced it, so a
/// constant does not follow dark mode: read `context.palette` instead. Plan
/// step 31 removes the names nothing reads.
///
/// [studentSeed] and [staffSeed] are the other apps' seed colours, not part
/// of the Team look, and keep their values.
abstract final class RvmColors {
  // The old clay / forge-orange accents are the kit primary orange.
  static const brand = RvmDsLight.primary;
  static const teamSeed = RvmDsLight.primary;
  static const clay = RvmDsLight.primary;
  static const clayDark = RvmDsLight.primaryHover;
  static const claySoft = RvmDsLight.primaryTint;

  static const studentSeed = Color(0xFF1E5EFF);
  static const staffSeed = Color(0xFF0F766E);

  // The old ironwood header band (and its gradient end) is the flat shell.
  static const ironwood = RvmDsLight.shell;
  static const ironwoodEnd = RvmDsLight.shell;

  // Surfaces and text.
  static const ivory = RvmDsLight.bg;
  static const cream = RvmDsLight.surface2;
  static const sand = RvmDsLight.surface2;
  static const line = RvmDsLight.border;
  static const ink = RvmDsLight.text;
  static const muted = RvmDsLight.textMuted;
  static const subtle = RvmDsLight.textMuted;
  static const white = Color(0xFFFFFFFF);

  // Status colours, as RvmPalette maps them (build plan 2.2; success and
  // warning are foreground text, their "soft" fills carry the meaning).
  static const danger = RvmDsLight.danger;
  static const dangerSoft = RvmDsLight.dangerTint;
  static const success = RvmDsLight.text;
  static const successSoft = RvmDsLight.accentTint;
  static const warning = RvmDsLight.text;
  static const warningSoft = RvmDsLight.bg;
  static const info = RvmDsLight.info;
  static const infoSoft = RvmDsLight.surface2;
}

/// The brand on the phone's own surfaces, outside the app's screens (team_app
/// #156, build plan section 6 and step 13): the launcher and iOS app icons,
/// the launch screen and the notifications. The phone draws these before
/// the app runs or outside it, so they are fixed values and do not follow
/// the app's light or dark setting (the Team app's dark mode is its own
/// switch in Me, not the phone's). Android's resources repeat them
/// (`res/values/colors.xml`, `drawable/ic_launcher_background.xml`) and so
/// does iOS's launch screen; the app's icon test checks every copy.
abstract final class RvmBrand {
  /// The logo orange (README "Logo": "#FE7300, the same as primary").
  static const logo = RvmDsLight.primary;

  /// The plate the logo sits on in the launcher and iOS icons, and the
  /// launch screen's colour: the kit shell (README "Dark shell"; 7.09:1
  /// under the logo). The logo's own colour is the kit's; the plate's is the
  /// default taken for the kit's QUESTIONS Q2 until the designer answers.
  static const plate = RvmDsLight.shell;

  /// The notification accent: Android draws the small icon (the logo's
  /// silhouette) in it inside the notification (the status bar keeps it
  /// white). The logo orange, the kit's colour for the logo and for icons
  /// (README `primary`: "icons ... the logo"). The value is the default
  /// taken until the designer answers (build plan question 10).
  static const notificationTint = logo;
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

/// The old radius names, now on the rvm-ds@1 scale (build plan 2.3): xs 8,
/// sm 12, md 16 (fields), lg 18 (cards), xl 22. New code reads [RvmRadius].
abstract final class RvmRadii {
  static const xs = RvmRadius.sm; // 8
  static const sm = RvmRadius.md; // 12
  static const md = RvmRadius.lg; // 16
  static const lg = RvmRadius.card; // 18
  static const xl = RvmRadius.xl; // 22
}

/// rvm-ds@1 corner radii (`radius`).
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
///
/// The blur radii are the kit's CSS blurs converted to the same Gaussian
/// (CSS sigma = blur / 2; tool/gen_tokens.dart `cssBlurToBlurRadius`), so
/// they read smaller than the CSS numbers: 2 -> 0.87, 22 -> 18.19.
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
  /// the phone's reduce motion setting"). Every animated kit widget checks
  /// this and shows its end state at once when it is on.
  ///
  /// The two phones say it with different flags, and Flutter 3.35.7 puts
  /// only one of them into [MediaQueryData]:
  /// - Android "Remove animations" sets `disableAnimations` (engine
  ///   AccessibilityBridge.java), which [MediaQueryData.fromView] copies
  ///   into [MediaQueryData.disableAnimations];
  /// - iOS "Reduce Motion" sets only `reduceMotion` (engine
  ///   FlutterViewController.mm, `UIAccessibilityIsReduceMotionEnabled`),
  ///   which MediaQuery does not carry, so it is read from the [View]'s
  ///   [PlatformDispatcher.accessibilityFeatures].
  ///
  /// Either one turns motion off, and so does a MediaQuery that sets
  /// `disableAnimations` itself. False with neither a MediaQuery nor a View.
  ///
  /// A change of the MediaQuery flag rebuilds the widgets that asked. A
  /// change of the iOS flag while the app is open does not (the
  /// MediaQueryData stays equal, so nothing is marked dirty); it applies
  /// from the next build, which every new screen, sheet and animation start
  /// goes through.
  static bool reduced(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      (View.maybeOf(context)
              ?.platformDispatcher
              .accessibilityFeatures
              .reduceMotion ??
          false);

  /// [duration], or [Duration.zero] when [reduced].
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;

  /// How a bottom sheet opens and closes (README "Motion": "Bottom sheets:
  /// 320 ms"), on the kit easing; no animation when [reduced]. For
  /// `showModalBottomSheet(sheetAnimationStyle:)`: the theme cannot set a
  /// sheet's duration, so the sheet helper (build plan step 11) passes it.
  static AnimationStyle sheet(BuildContext context) => reduced(context)
      ? AnimationStyle.noAnimation
      : AnimationStyle(
          duration: slow,
          reverseDuration: slow,
          curve: curve,
          reverseCurve: curve.flipped,
        );

  /// How a dialog fades in and out: [base] on the kit easing, none when
  /// [reduced]. For `showDialog(animationStyle:)` (build plan step 11).
  static AnimationStyle dialog(BuildContext context) => reduced(context)
      ? AnimationStyle.noAnimation
      : AnimationStyle(
          duration: base,
          reverseDuration: base,
          curve: curve,
          reverseCurve: curve.flipped,
        );
}

/// rvm-ds@1 type (team_app #156; kit README "Fonts", tokens `font` and
/// `type`, components.html; build plan 2.3).
///
/// The app bundles the fonts (rvm_team_app/assets/fonts, pubspec `fonts:`)
/// under the kit's family names, only in the weights the kit uses: Outfit
/// 600, Inter 400 to 800, JetBrains Mono 500 and 700, Noto Sans Devanagari
/// 500 to 700. Noto Sans Devanagari is the fallback of every family (README:
/// "Hindi ... as the fallback in every family"), so Hindi names and posts
/// render in it, and so does the rupee sign where Outfit and JetBrains Mono
/// have none.
///
/// Line heights follow CSS (`leadingDistribution: even`) and tracking is
/// converted from em to logical pixels.
abstract final class RvmType {
  /// Headings and big numbers (`font.display`).
  static const displayFamily = RvmDsFont.display;

  /// Body, buttons and labels (`font.body`).
  static const bodyFamily = RvmDsFont.body;

  /// Numbers that must line up, phone numbers, timestamps (`font.mono`).
  static const monoFamily = RvmDsFont.mono;

  /// Hindi (`font.devanagari`).
  static const devanagariFamily = RvmDsFont.devanagari;

  /// The fallback list every style carries.
  static const fallback = <String>[devanagariFamily];

  /// The app's default family ([ThemeData.fontFamily]).
  static const family = bodyFamily;

  // The kit type scale (`type`).
  static final display = _step(RvmDsType.display, displayFamily); // 40/44
  static final h1 = _step(RvmDsType.h1, displayFamily); // 28/32
  static final h2 = _step(RvmDsType.h2, displayFamily); // 22/26
  static final h3 = _step(RvmDsType.h3, displayFamily); // 18/22
  static final body = _step(RvmDsType.body, bodyFamily); // 15/22 500
  static final bodySm = _step(RvmDsType.bodySm, bodyFamily); // 13/19 500
  static final label = _step(RvmDsType.label, bodyFamily); // 13/16 700
  static final caption = _step(RvmDsType.caption, bodyFamily); // 12/16 600

  // Component styles from components.html.

  /// `.appbar h1`: Inter 17/22 700.
  static final appBarTitle = _style(bodyFamily, 17, FontWeight.w700, line: 22);

  /// `.btn-xl` (58 high): 17/700.
  static final buttonXl = _style(bodyFamily, 17, FontWeight.w700);

  /// `.btn` (52 high): body size, 700.
  static final buttonLg =
      _style(bodyFamily, RvmDsType.body.size, FontWeight.w700);

  /// `.btn-md` (44 high): 14/700.
  static final buttonMd = _style(bodyFamily, 14, FontWeight.w700);

  /// `.btn-sm` (36 high): body-sm size, 700.
  static final buttonSm =
      _style(bodyFamily, RvmDsType.bodySm.size, FontWeight.w700);

  /// `.pill`: 12/700.
  static final pill = _style(bodyFamily, 12, FontWeight.w700);

  /// `.nt` tab-bar label: 11/600; [tabLabelActive] is `.nt.is-on`, 800.
  static final tabLabel = _style(bodyFamily, 11, FontWeight.w600);
  static final tabLabelActive = _style(bodyFamily, 11, FontWeight.w800);

  /// `.stat b`: Outfit 30/34 600, the summary-block numbers.
  static final stat = _style(displayFamily, 30, FontWeight.w600, line: 34);

  /// `.mono`: JetBrains Mono at caption size, 700 (500 is also bundled).
  static final mono =
      _style(monoFamily, RvmDsType.caption.size, FontWeight.w700);

  static TextStyle _step(RvmDsTypeStep step, String family) => _style(
        family,
        step.size,
        step.weight,
        line: step.line,
        letterSpacing: step.letterSpacing,
      );

  static TextStyle _style(String family, double size, FontWeight weight,
          {double? line, double letterSpacing = 0}) =>
      TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: size,
        height: line == null ? null : line / size,
        leadingDistribution: TextLeadingDistribution.even,
        fontWeight: weight,
        letterSpacing: letterSpacing,
      );

  /// The Material [TextTheme] on the kit scale (build plan 2.3): display ->
  /// displaySmall, h1 -> headlineMedium, h2 -> headlineSmall, h3 ->
  /// titleLarge, body -> bodyLarge, body-sm -> bodyMedium, caption ->
  /// bodySmall (in [muted]), label -> labelLarge.
  ///
  /// The kit has no step for the other slots. displayLarge, displayMedium
  /// and headlineLarge are headings, so they take Outfit 600 with the kit
  /// display tracking at the Material 3 sizes (57/64, 45/52, 32/40; none is
  /// used today). titleMedium, titleSmall, labelMedium and labelSmall keep
  /// their current size, weight and spacing in Inter until the screen
  /// passes restyle them.
  static TextTheme textTheme(Color ink, Color muted) {
    TextStyle heading(double size, double line) => _style(
          displayFamily,
          size,
          RvmDsType.display.weight,
          line: line,
          letterSpacing: RvmDsType.display.tracking * size,
        ).copyWith(color: ink);
    return TextTheme(
      displayLarge: heading(57, 64),
      displayMedium: heading(45, 52),
      displaySmall: display.copyWith(color: ink),
      headlineLarge: heading(32, 40),
      headlineMedium: h1.copyWith(color: ink),
      headlineSmall: h2.copyWith(color: ink),
      titleLarge: h3.copyWith(color: ink),
      titleMedium: _kept(15.5, 1.35, FontWeight.w600, ink),
      titleSmall: _kept(14, 1.35, FontWeight.w600, ink),
      bodyLarge: body.copyWith(color: ink),
      bodyMedium: bodySm.copyWith(color: ink),
      bodySmall: caption.copyWith(color: muted),
      labelLarge: label.copyWith(color: ink),
      labelMedium: _kept(11, 1.3, FontWeight.w600, muted, letterSpacing: 0.3),
      labelSmall: _kept(10, 1.3, FontWeight.w700, muted, letterSpacing: 0.6),
    );
  }

  /// A slot the kit has no step for: today's size, height, weight and
  /// spacing (null spacing keeps the Material 3 default, as before), in
  /// Inter with the Devanagari fallback.
  static TextStyle _kept(
          double size, double height, FontWeight weight, Color color,
          {double? letterSpacing}) =>
      TextStyle(
        fontFamily: bodyFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        height: height,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
      );
}
