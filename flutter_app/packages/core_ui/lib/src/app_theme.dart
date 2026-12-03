import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand_tokens.dart';
import 'rvm_ds_tokens.g.dart';
import 'rvm_page_transitions.dart';
import 'rvm_palette.dart';

/// The Team RVM ThemeData on rvm-ds@1 (team_app #156; kit README,
/// tokens.json and components.html; build plan 2.4 and step 6).
///
/// "Dark shell, light work": the app bar is the near-black shell, the work
/// area white with soft grey fields and cards, and buttons are pills. A
/// plain [FilledButton] is the kit's dark button (`.btn-dark`), because the
/// orange fade belongs to the ONE main button of a screen (README rule 1),
/// which the screens pick on purpose. Every colour comes from [RvmPalette],
/// every size, radius and duration from the kit tokens; the theme holds no
/// colour literal of its own.
///
/// Both brightnesses register [RvmPalette] as a [ThemeExtension]. Components
/// and screens read `context.palette` so Light and Dark cannot drift apart.
abstract final class RvmTheme {
  /// [seed] only seeds the Material roles the palette does not set (the
  /// fixed and dim/bright surface roles, scrim, shadow); every role a
  /// component of this app reads is set from the palette.
  static ThemeData light({Color seed = RvmDsLight.primary}) =>
      _base(seed, Brightness.light);
  static ThemeData dark({Color seed = RvmDsDark.primary}) =>
      _base(seed, Brightness.dark);

  /// The style an [IconButton.filled] passes (a composer's send button):
  /// the flat orange with on-primary icons, the kit's disabled look
  /// (components.html `.btn[disabled]`).
  ///
  /// The theme's [IconButtonThemeData] gives every IconButton the text
  /// colour (`.iconbtn`), and Flutter applies it to the filled variant too,
  /// whose fill stays the orange: text on orange is 6.90:1 in light but
  /// 2.37:1 in dark (#F3EEE6 on #FE7300), under the 3:1 a control needs.
  /// A theme cannot tell the variants apart, so the call site passes this.
  static ButtonStyle filledIconButton(RvmPalette p) => IconButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        disabledBackgroundColor: p.surface2,
        disabledForegroundColor: p.textMuted,
      );

  /// The screen change (README "Screen change: 200 ms slide"): the kit slide
  /// on Android and the other platforms. iOS and macOS keep the Cupertino
  /// page transition, because only it carries the edge-swipe back gesture.
  static const pageTransitions = PageTransitionsTheme(builders: {
    TargetPlatform.android: RvmSlidePageTransitionsBuilder(),
    TargetPlatform.fuchsia: RvmSlidePageTransitionsBuilder(),
    TargetPlatform.linux: RvmSlidePageTransitionsBuilder(),
    TargetPlatform.windows: RvmSlidePageTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
  });

  static ThemeData _base(Color seed, Brightness brightness) {
    final p =
        brightness == Brightness.light ? RvmPalette.light : RvmPalette.dark;

    // build plan 2.4. Two changes from it, both so a pair reads in dark
    // mode: onSecondaryContainer and onTertiaryContainer are text, not
    // on-accent (#14100F is 1.1:1 on the dark accent tint).
    final scheme =
        ColorScheme.fromSeed(seedColor: seed, brightness: brightness).copyWith(
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.primaryTint,
      onPrimaryContainer: p.text,
      inversePrimary: p.primary,
      secondary: p.inverse,
      onSecondary: p.onInverse,
      secondaryContainer: p.accentTint,
      onSecondaryContainer: p.text,
      tertiary: p.accent,
      onTertiary: p.onAccent,
      tertiaryContainer: p.accentTint,
      onTertiaryContainer: p.text,
      surface: p.bg,
      onSurface: p.text,
      onSurfaceVariant: p.textMuted,
      surfaceContainerLowest: p.bg,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface2,
      surfaceContainerHighest: p.surface2,
      surfaceTint: Colors.transparent,
      outline: p.border,
      outlineVariant: p.border,
      error: p.danger,
      onError: p.onDanger,
      errorContainer: p.dangerTint,
      onErrorContainer: p.danger,
      inverseSurface: p.inverse,
      onInverseSurface: p.onInverse,
    );

    final text = RvmType.textTheme(p.text, p.textMuted)
        .apply(bodyColor: p.text, displayColor: p.text);

    // Pill buttons (README "Shape and size"; components.html `.btn`): 52
    // high by default, Inter 15/700, the kit's disabled look. The full-width
    // minimum stays as before, so no layout changes width.
    const pill = StadiumBorder();
    final buttonText = RvmType.buttonLg;
    const buttonPadding = EdgeInsets.symmetric(horizontal: RvmSpacing.s5);
    const buttonMinimum = Size.fromHeight(RvmSize.controlLg);

    // components.html `.input`: soft grey, 1 px border, radius 16, 56 high
    // (Inter 15/22 text + 17 above and below).
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(RvmRadius.lg),
          borderSide: BorderSide(color: color, width: width),
        );

    // components.html `.btn-text`: text colour (orange is never small text
    // on white, README rule 2), 700, underlined, 48 tap target.
    final textButtonStyle = TextButton.styleFrom(
      foregroundColor: p.text,
      disabledForegroundColor: p.textMuted,
      minimumSize: const Size(RvmSize.tapMin, RvmSize.tapMin),
      padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.sm),
      textStyle: buttonText.copyWith(decoration: TextDecoration.underline),
      shape: pill,
    );

    Color selectedOr(Set<WidgetState> s, Color selected, Color other) =>
        s.contains(WidgetState.selected) ? selected : other;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: RvmType.family,
      fontFamilyFallback: RvmType.fallback,
      colorScheme: scheme,
      textTheme: text,
      extensions: [p],
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      cardColor: p.surface,
      dividerColor: p.border,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      pageTransitionsTheme: pageTransitions,

      // components.html `.appbar`: the shell, 56 high, Inter 17/22 700 title
      // at the start, on-shell icons; light status-bar icons over it.
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: p.shell,
        foregroundColor: p.onShell,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: RvmSize.appBar,
        titleTextStyle: RvmType.appBarTitle.copyWith(color: p.onShell),
        toolbarTextStyle: RvmType.bodySm.copyWith(color: p.onShell),
        iconTheme: IconThemeData(color: p.onShell, size: RvmSize.iconLg),
        actionsIconTheme: IconThemeData(color: p.onShell, size: RvmSize.iconLg),
        systemOverlayStyle: SystemUiOverlayStyle.light
            .copyWith(statusBarColor: Colors.transparent),
      ),

      // README "Cards: radius 18, soft grey, no border, no shadow".
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.card)),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        isDense: false,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: RvmSpacing.md, vertical: 17),
        hintStyle: RvmType.body.copyWith(color: p.textMuted),
        labelStyle: RvmType.body.copyWith(color: p.textMuted),
        // `.field>span`: the label is 13/700 in the text colour.
        floatingLabelStyle: RvmType.label.copyWith(color: p.text),
        helperStyle: RvmType.caption.copyWith(color: p.textMuted),
        errorStyle: RvmType.caption.copyWith(color: p.danger),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        border: field(p.border),
        enabledBorder: field(p.border),
        disabledBorder: field(p.border),
        // The ring passes 3:1 in both themes (RvmPalette.focusRing).
        focusedBorder: field(p.focusRing, 2),
        errorBorder: field(p.danger, 1.5),
        focusedErrorBorder: field(p.danger, 2),
      ),

      // `.btn-dark`: the default filled button.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.inverse,
          foregroundColor: p.onInverse,
          disabledBackgroundColor: p.surface2,
          disabledForegroundColor: p.textMuted,
          elevation: 0,
          minimumSize: buttonMinimum,
          padding: buttonPadding,
          textStyle: buttonText,
          shape: pill,
        ),
      ),
      // `.btn-outline`: surface fill, 1 px border, text colour. At the
      // kit's secondary size, `btn-md` (README: "44 secondary"; the
      // hand-drawn screens draw their outline buttons md), 14/700. The
      // padded tap target keeps 48 (README: "Minimum tap target 48").
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          backgroundColor: p.surface,
          disabledForegroundColor: p.textMuted,
          disabledBackgroundColor: p.surface2,
          minimumSize: const Size.fromHeight(RvmSize.controlMd),
          padding: buttonPadding,
          textStyle: RvmType.buttonMd,
          side: BorderSide(color: p.border),
          shape: pill,
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: textButtonStyle),
      // `.iconbtn`: 48 round, text-coloured icon. On the work area only:
      // an app bar re-themes its own icon buttons with on-shell (but loses
      // the disabled colour, so a disabled app-bar action passes
      // `disabledColor: shellMuted`), the Team page header puts its content
      // under on-shell button themes, and IconButton.filled passes
      // [filledIconButton].
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(RvmSize.tapMin, RvmSize.tapMin),
        ),
      ),
      // No kit FAB: the dark pill, flat like every black or white button
      // (README rule 3). A screen whose FAB is its main action passes the
      // orange itself.
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.inverse,
        foregroundColor: p.onInverse,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        extendedTextStyle: buttonText.copyWith(color: p.onInverse),
        shape: pill,
      ),

      // `.chip`: 36 high pill, bg fill, 1 px border, 13/700; selected is
      // the dark fill (`.chip.is-on`).
      chipTheme: ChipThemeData(
        backgroundColor: p.bg,
        selectedColor: p.inverse,
        disabledColor: p.surface2,
        checkmarkColor: p.onInverse,
        showCheckmark: false,
        side: WidgetStateBorderSide.resolveWith(
            (s) => BorderSide(color: selectedOr(s, p.inverse, p.border))),
        shape: pill,
        labelStyle: RvmType.bodySm.copyWith(
          fontWeight: FontWeight.w700,
          color: WidgetStateColor.resolveWith((s) =>
              s.contains(WidgetState.disabled)
                  ? p.textMuted
                  : selectedOr(s, p.onInverse, p.text)),
        ),
        iconTheme: IconThemeData(color: p.textMuted, size: RvmSize.iconSm),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7.5),
      ),
      // components.html `tabs` read as buttons: the selected segment is
      // the dark fill, like the selected chip; never the yellow (good news
      // only), which Material would take from secondaryContainer.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => selectedOr(s, p.inverse, p.surface)),
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.disabled)
                  ? p.textMuted
                  : selectedOr(s, p.onInverse, p.text)),
          iconColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.disabled)
                  ? p.textMuted
                  : selectedOr(s, p.onInverse, p.text)),
          side: WidgetStatePropertyAll(BorderSide(color: p.border)),
          textStyle: WidgetStatePropertyAll(
              RvmType.bodySm.copyWith(fontWeight: FontWeight.w700)),
          shape: const WidgetStatePropertyAll(pill),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textMuted,
        textColor: p.text,
        // Material's selected tile is primary-coloured text: orange on white.
        selectedColor: p.text,
        titleTextStyle: text.titleSmall,
        subtitleTextStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        minLeadingWidth: 20,
      ),

      // No kit section for dialogs (build plan 3: "needs design"): the
      // white work area, radius 22 (`radius.xl`), h3 title, muted body, a
      // soft shadow in the kit's `shadow.md` colour.
      //
      // Open question for the designer (build plan section 10, "sheet and
      // dialog surface in dark"): in dark mode this bg (#121110) all but
      // vanishes on its scrim. Flutter's black54 barrier over a dark page
      // is about #080807, 1.06:1 against the dialog (measured on the #156
      // dialog_screen_dark golden; 4.61:1 in light), and the shadow does not
      // show on dark. The kit's `surface` or `shell-surface` are the
      // candidates; no colour is picked here until the designer answers.
      // The sheets below have the same question.
      dialogTheme: DialogThemeData(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: RvmShadow.md.first.color,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.xl)),
        titleTextStyle: RvmType.h3.copyWith(color: p.text),
        contentTextStyle: RvmType.body.copyWith(color: p.textMuted),
      ),
      // No kit section for sheets either: white, top radius 22, a muted
      // handle. The 320 ms (README "Bottom sheets: 320 ms") cannot come from
      // the theme; it is RvmMotion.sheet, passed by the sheet helper.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.bg,
        showDragHandle: true,
        dragHandleColor: p.textMuted,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(RvmRadius.xl)),
        ),
      ),
      // components.html `tab-bar` (the app draws its own bar; this keeps any
      // Material NavigationBar on the kit look): the shell, the orange
      // active item, shell-muted inactive, 62 high.
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.shell,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.shellSurface2,
        height: RvmSize.tabBar,
        labelTextStyle: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? RvmType.tabLabelActive.copyWith(color: p.primary)
                : RvmType.tabLabel.copyWith(color: p.shellMuted)),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              size: RvmSize.iconLg,
              color: selectedOr(s, p.primary, p.shellMuted),
            )),
      ),
      // Toast-like snack bar on the dark fill (no kit section).
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.inverse,
        contentTextStyle: RvmType.bodySm.copyWith(color: p.onInverse),
        actionTextColor: p.onInverse,
        closeIconColor: p.onInverse,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.md)),
        elevation: 2,
      ),
      // Pull-to-refresh and bars: the orange on the grey track.
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.surface2,
        circularTrackColor: p.surface2,
        refreshBackgroundColor: p.bg,
      ),
      // `.switch`: on is the orange track. The thumb is the kit's light knob
      // on the track only where it reads: Flutter draws no thumb shadow, and
      // a white knob is 2.6:1 on the orange, so on-primary takes it (the
      // kit's own dark-mode knob colour, 6.9:1) and the off knob is
      // text-muted on surface-2 (5.25:1), both 3:1 or more (WCAG 1.4.11).
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? p.surface2
                : selectedOr(s, p.onPrimary, p.textMuted)),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? p.surface
                : selectedOr(s, p.primary, p.surface2)),
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => selectedOr(s, p.primary, p.border)),
        trackOutlineWidth: const WidgetStatePropertyAll(1),
      ),
      // `.check` / `.check.radio`: a 2 px text-coloured edge; checked fills
      // with the text colour (the selected chip's dark fill).
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => selectedOr(s, p.inverse, Colors.transparent)),
        checkColor: WidgetStatePropertyAll(p.onInverse),
        side: WidgetStateBorderSide.resolveWith((s) => BorderSide(
            color: s.contains(WidgetState.disabled) ? p.textMuted : p.text,
            width: 2)),
        // The kit's 8 on a 24 box, scaled to Flutter's 18 box.
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.sm * 18 / 24)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.disabled) ? p.textMuted : p.text),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.bg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RvmRadius.md),
          side: BorderSide(color: p.border),
        ),
        textStyle: text.bodyMedium,
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorColor: p.primary,
        labelColor: p.text,
        unselectedLabelColor: p.textMuted,
        labelStyle: text.labelLarge,
        unselectedLabelStyle: text.labelLarge?.copyWith(color: p.textMuted),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
            color: p.inverse,
            borderRadius: BorderRadius.circular(RvmRadius.sm)),
        textStyle: RvmType.caption.copyWith(color: p.onInverse),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.focusRing,
        selectionColor: p.primary.withValues(alpha: 0.22),
        selectionHandleColor: p.primary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(p.textMuted.withValues(alpha: 0.4)),
        radius: const Radius.circular(RvmRadius.sm),
        thickness: const WidgetStatePropertyAll(4),
      ),

      // Date and time pickers (no kit section; build plan 3): the shell
      // header, the orange selected day with dark text, text buttons. Today
      // gets a ring in the text colour: Flutter draws the ring in today's
      // digit colour (DatePickerThemeData.todayBorder ignores its own
      // colour), and an orange ring would mean orange digits on white
      // (README rule 2).
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: RvmShadow.md.first.color,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.xl)),
        headerBackgroundColor: p.shell,
        headerForegroundColor: p.onShell,
        headerHeadlineStyle: RvmType.h1,
        headerHelpStyle: RvmType.label,
        weekdayStyle: RvmType.caption.copyWith(color: p.textMuted),
        dayStyle: RvmType.bodySm,
        dayForegroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? p.textMuted
                : selectedOr(s, p.onPrimary, p.text)),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
            (s) => selectedOr(s, p.primary, Colors.transparent)),
        todayForegroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? p.textMuted
                : selectedOr(s, p.onPrimary, p.text)),
        todayBackgroundColor: WidgetStateProperty.resolveWith(
            (s) => selectedOr(s, p.primary, Colors.transparent)),
        todayBorder: const BorderSide(width: 1.5),
        yearStyle: RvmType.body,
        yearForegroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? p.textMuted
                : selectedOr(s, p.onPrimary, p.text)),
        yearBackgroundColor: WidgetStateProperty.resolveWith(
            (s) => selectedOr(s, p.primary, Colors.transparent)),
        rangePickerBackgroundColor: p.bg,
        rangePickerSurfaceTintColor: Colors.transparent,
        rangePickerHeaderBackgroundColor: p.shell,
        rangePickerHeaderForegroundColor: p.onShell,
        rangeSelectionBackgroundColor: p.primaryTint,
        dividerColor: p.border,
        subHeaderForegroundColor: p.textMuted,
        cancelButtonStyle: textButtonStyle,
        confirmButtonStyle: textButtonStyle,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.bg,
        elevation: 6,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.xl)),
        helpTextStyle: RvmType.label.copyWith(color: p.textMuted),
        hourMinuteColor: WidgetStateColor.resolveWith(
            (s) => selectedOr(s, p.primaryTint, p.surface)),
        hourMinuteTextColor: WidgetStateColor.resolveWith((_) => p.text),
        hourMinuteShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.md)),
        dayPeriodColor: WidgetStateColor.resolveWith(
            (s) => selectedOr(s, p.inverse, Colors.transparent)),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
            (s) => selectedOr(s, p.onInverse, p.textMuted)),
        dayPeriodBorderSide: BorderSide(color: p.border),
        dayPeriodShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RvmRadius.md)),
        dialBackgroundColor: p.surface,
        dialHandColor: p.primary,
        dialTextColor: WidgetStateColor.resolveWith(
            (s) => selectedOr(s, p.onPrimary, p.text)),
        entryModeIconColor: p.textMuted,
        timeSelectorSeparatorColor: WidgetStatePropertyAll(p.text),
        cancelButtonStyle: textButtonStyle,
        confirmButtonStyle: textButtonStyle,
      ),
    );
  }
}
