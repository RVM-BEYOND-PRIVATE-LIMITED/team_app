import 'package:flutter/material.dart';

import 'rvm_ds_tokens.g.dart';

/// Semantic colours for the Team RVM design system, rvm-ds@1 (team_app #156).
///
/// Every theme-dependent surface, text, border and status colour lives here.
/// Screens must read a role from [RvmPalette] (or `ColorScheme`) instead of
/// using a raw `RvmColors` constant, so Light and Dark render correctly.
///
/// The fields are the kit roles (tokens.json `color.light` / `color.dark`,
/// generated into rvm_ds_tokens.g.dart). The names the app used before the
/// kit (canvas, card, ink, muted, secondary, brand, ...) are getters that
/// alias a kit role (build plan 2.2), so the screens keep compiling while
/// they move onto the kit names; an alias goes when nothing reads it (plan
/// step 31). `palette_contrast_test.dart` checks the kit pairs for WCAG AA.
///
/// The kit's rules for these roles (kit README "Colours"):
/// 1. one orange fade ([primaryGradient]) per screen; every other button is
///    dark ([inverse]), outline or text;
/// 2. orange is never small text on white: links on white use [text];
/// 3. yellow ([accent]) is good news, as a fill with dark text;
/// 4. green ([whatsapp]) is for WhatsApp only;
/// 5. crimson ([danger]) is danger; on the shell use [dangerOnShell].
@immutable
class RvmPalette extends ThemeExtension<RvmPalette> {
  const RvmPalette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.primaryHover,
    required this.primaryFrom,
    required this.primaryTo,
    required this.primaryTint,
    required this.inverse,
    required this.onInverse,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.danger,
    required this.onDanger,
    required this.dangerFrom,
    required this.dangerTo,
    required this.dangerTint,
    required this.info,
    required this.focus,
    required this.whatsapp,
    required this.whatsappFrom,
    required this.whatsappTo,
    required this.onWhatsapp,
    required this.shell,
    required this.onShell,
    required this.shellMuted,
    required this.shellSurface,
    required this.shellSurface2,
    required this.shellBorder,
    required this.dangerOnShell,
    required this.photo,
    required this.onPhoto,
    required this.paper,
    required this.isDark,
  });

  /// Working area behind cards (kit `bg`): white, #121110 in dark.
  final Color bg;

  /// Cards, fields and outline buttons: the soft grey (kit `surface`).
  final Color surface;

  /// Icon boxes, skeleton blocks, the disabled button fill (kit
  /// `surface-2`).
  final Color surface2;

  /// All body text on [bg] and the kit surfaces (kit `text`).
  final Color text;

  /// Secondary text, captions and hints (kit `text-muted`).
  final Color textMuted;

  /// Field borders, list-row separators, outline buttons (kit `border`).
  final Color border;

  /// The flat orange: icons, the active tab, links on dark, the logo (kit
  /// `primary`). 2.74:1 on white, so never small text on white.
  final Color primary;

  /// Text and icons on [primary] and on the orange fade (kit `on-primary`).
  final Color onPrimary;

  /// Pressed or hovered flat orange (kit `primary-hover`).
  final Color primaryHover;

  /// Start (left) of the orange fade (kit `primary-from`).
  final Color primaryFrom;

  /// End (right) of the orange fade (kit `primary-to`).
  final Color primaryTo;

  /// Highlight card: something needs the user (kit `primary-tint`).
  final Color primaryTint;

  /// The dark button, the inverse card and the selected chip (kit
  /// `secondary`; renamed because `secondary` was the old accent role and
  /// stays as its alias).
  final Color inverse;

  /// Text and icons on [inverse] (kit `on-secondary`).
  final Color onInverse;

  /// Yellow: good news only (paid, placed, on shift), as a fill with
  /// [onAccent] text (kit `accent`; the kit `warning` token has the same
  /// value).
  final Color accent;

  /// Text on [accent] (kit `on-accent`).
  final Color onAccent;

  /// Good-news card and the good pill (kit `accent-tint`).
  final Color accentTint;

  /// Crimson: errors, missed, delete (kit `danger`).
  final Color danger;

  /// The kit `on-danger`, exactly as the kit has it: #FFFFFF light,
  /// #14100F dark. The kit uses it only for the text of `.btn-danger`, on
  /// the danger fade.
  ///
  /// The dark value fails there: the fade (`gradient-danger`) is the same in
  /// both themes, and #14100F is 4.14:1 on [dangerFrom] and 2.18:1 on
  /// [dangerTo], below WCAG AA 4.5:1. The kit is approved as it is and the
  /// question is open (build plan 2.5 and section 10, question 2), so this
  /// role is not patched; text on the danger fade uses [onDangerFade].
  final Color onDanger;

  /// Start (left) of the crimson fade (kit `danger-from`).
  final Color dangerFrom;

  /// End (right) of the crimson fade (kit `danger-to`).
  final Color dangerTo;

  /// The bad pill and danger notices (kit `danger-tint`).
  final Color dangerTint;

  /// Information: the kit's grey (kit `info`, the same value as
  /// [textMuted]).
  final Color info;

  /// Focus ring (kit `focus`, the same orange as the primary).
  ///
  /// On light backgrounds the kit value is 2.74:1 on [bg] and lower on the
  /// surfaces, under the 3:1 that WCAG 1.4.11 asks of a focus indicator
  /// (dark passes, 6.89:1 on [bg]). palette_contrast_test.dart records
  /// this; the theme draws focus with [focusRing], which passes.
  final Color focus;

  /// WhatsApp green. Nothing else is green (kit `whatsapp`; the kit
  /// `success` token has the same value).
  final Color whatsapp;

  /// Start (left) of the WhatsApp fade (kit `whatsapp-from`).
  final Color whatsappFrom;

  /// End (right) of the WhatsApp fade (kit `whatsapp-to`).
  final Color whatsappTo;

  /// Text on the WhatsApp fade (kit `on-whatsapp`).
  final Color onWhatsapp;

  /// Near-black shell: status bar, app bar, summary block and tab bar
  /// (kit `shell`).
  final Color shell;

  /// Text and icons on [shell] and the shell surfaces (kit `on-shell`).
  /// Use this, never [canvas], on dark headers (#156 dark-mode bug).
  final Color onShell;

  /// Secondary text and inactive tabs on the shell (kit `shell-muted`).
  final Color shellMuted;

  /// A card or outline button inside the shell (kit `shell-surface`).
  final Color shellSurface;

  /// Pills inside the shell (kit `shell-surface-2`).
  final Color shellSurface2;

  /// Dividers and rings inside the shell (kit `shell-border`).
  final Color shellBorder;

  /// Danger text on the shell (kit `danger-on-shell`).
  final Color dangerOnShell;

  /// Placeholder behind photos and videos (kit `photo`).
  final Color photo;

  /// Text on [photo] (kit `on-photo`).
  final Color onPhoto;

  /// Warm paper colour, the same in both themes (kit `paper`).
  final Color paper;

  final bool isDark;

  // ── The orange, green and crimson fades (kit `gradient.*`) ──────────────

  /// The orange fade: the ONE main button per screen, play buttons (kit
  /// `gradient.primary`, left to right).
  LinearGradient get primaryGradient => _fade(primaryFrom, primaryTo);

  /// The WhatsApp fade (kit `gradient.whatsapp`).
  LinearGradient get whatsappGradient => _fade(whatsappFrom, whatsappTo);

  /// The crimson fade for destructive main actions (kit `gradient.danger`).
  LinearGradient get dangerGradient => _fade(dangerFrom, dangerTo);

  /// Text and icons on [dangerGradient], in both themes: the kit's light
  /// `on-danger` (#FFFFFF), 4.56:1 on [dangerFrom] and 8.66:1 on [dangerTo].
  ///
  /// The recorded passing alternative to the kit's dark `on-danger`, which
  /// fails on the same fade (see [onDanger]). It is a kit value, not a new
  /// colour, and since the fade does not change with the theme, neither
  /// does its text. Replace it with [onDanger] if Prakash fixes the kit
  /// pair instead (build plan section 10, question 2).
  Color get onDangerFade => RvmDsLight.onDanger;

  /// The focus indicator the theme draws (focused field border, text
  /// cursor): [focus] where it reaches the 3:1 WCAG 1.4.11 asks of a focus
  /// indicator, [text] where it does not.
  ///
  /// The recorded passing alternative to the kit `focus`: the orange is
  /// 6.89:1 on the dark bg but 2.74:1 on the white one and lower on the
  /// grey surfaces (see [focus]; palette_contrast_test.dart). A kit value,
  /// not a new colour. Replace it with [focus] if Prakash changes the kit
  /// (build plan section 10).
  Color get focusRing => isDark ? focus : text;

  static LinearGradient _fade(Color from, Color to) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [from, to],
      );

  // ── Legacy names (build plan 2.2) ───────────────────────────────────────
  //
  // The roles the app used before rvm-ds@1, each an alias of the kit role
  // that replaces it. New code reads the kit name; the screen passes move
  // the old reads over and plan step 31 removes the aliases nobody reads.

  /// Page background. Alias of [bg].
  Color get canvas => bg;

  /// Card and input surface. Alias of [surface]: cards are the soft grey,
  /// with no border (kit README "Cards").
  Color get card => surface;

  /// A tinted box on a card (icon boxes, the selected segment). Alias of
  /// [surface2].
  Color get cardElevated => surface2;

  /// Neutral fill for chips, tracks and quiet sections. Alias of [surface2].
  Color get sand => surface2;

  /// Primary text. Alias of [text].
  Color get ink => text;

  /// Secondary text that still needs AA contrast. Alias of [text].
  Color get inkSecondary => text;

  /// Muted body text and labels. Alias of [textMuted].
  Color get muted => textMuted;

  /// Hints and disabled text. Alias of [textMuted]: the kit has no separate
  /// hint colour (5.75:1 on [surface]).
  Color get subtle => textMuted;

  /// The old accent for icons, live markers and links. Alias of [primary]
  /// (the kit `secondary` is a different role: [inverse]). Links on white
  /// take [text] instead (kit README rule 2).
  Color get secondary => primary;

  /// Alias of [onPrimary].
  Color get onSecondary => onPrimary;

  /// The old ironwood header band. Alias of [shell].
  Color get brand => shell;

  /// Alias of [onShell].
  Color get onBrand => onShell;

  /// Good as a foreground (a tick, "Approved"). Alias of [text].
  ///
  /// Colour meanings are still to be confirmed by the CEO (#156 "Colour
  /// meanings"; build plan 2.2 and section 10, question 1). The kit's green
  /// is WhatsApp-only and fails as text on white (1.96:1), and its yellow is
  /// a fill (1.5:1 as text), so good news shows as the [successSoft] fill
  /// with text-coloured words.
  Color get success => text;

  /// The good-news fill (good pill, good-news card). Alias of [accentTint].
  Color get successSoft => accentTint;

  /// Warning as a foreground. Alias of [text]: #156 "warning = dark text
  /// with a yellow outline", the outline being [accent].
  Color get warning => text;

  /// The warning fill. Alias of [bg]; the widgets add the [accent] outline
  /// (build plan 2.2).
  Color get warningSoft => bg;

  /// The bad fill. Alias of [dangerTint].
  Color get dangerSoft => dangerTint;

  /// The info fill. Alias of [surface2].
  Color get infoSoft => surface2;

  /// Hairline card border. Alias of [border].
  Color get line => border;

  /// Stronger control border. Alias of [border].
  Color get outline => border;

  /// Alias of [bg].
  Color get background => bg;

  /// Alias of [shell].
  Color get header => shell;

  /// Alias of [onShell].
  Color get onHeader => onShell;

  /// Alias of [surface2].
  Color get surfaceElevated => surface2;

  static const light = RvmPalette(
    bg: RvmDsLight.bg,
    surface: RvmDsLight.surface,
    surface2: RvmDsLight.surface2,
    text: RvmDsLight.text,
    textMuted: RvmDsLight.textMuted,
    border: RvmDsLight.border,
    primary: RvmDsLight.primary,
    onPrimary: RvmDsLight.onPrimary,
    primaryHover: RvmDsLight.primaryHover,
    primaryFrom: RvmDsLight.primaryFrom,
    primaryTo: RvmDsLight.primaryTo,
    primaryTint: RvmDsLight.primaryTint,
    inverse: RvmDsLight.secondary,
    onInverse: RvmDsLight.onSecondary,
    accent: RvmDsLight.accent,
    onAccent: RvmDsLight.onAccent,
    accentTint: RvmDsLight.accentTint,
    danger: RvmDsLight.danger,
    onDanger: RvmDsLight.onDanger,
    dangerFrom: RvmDsLight.dangerFrom,
    dangerTo: RvmDsLight.dangerTo,
    dangerTint: RvmDsLight.dangerTint,
    info: RvmDsLight.info,
    focus: RvmDsLight.focus,
    whatsapp: RvmDsLight.whatsapp,
    whatsappFrom: RvmDsLight.whatsappFrom,
    whatsappTo: RvmDsLight.whatsappTo,
    onWhatsapp: RvmDsLight.onWhatsapp,
    shell: RvmDsLight.shell,
    onShell: RvmDsLight.onShell,
    shellMuted: RvmDsLight.shellMuted,
    shellSurface: RvmDsLight.shellSurface,
    shellSurface2: RvmDsLight.shellSurface2,
    shellBorder: RvmDsLight.shellBorder,
    dangerOnShell: RvmDsLight.dangerOnShell,
    photo: RvmDsLight.photo,
    onPhoto: RvmDsLight.onPhoto,
    paper: RvmDsLight.paper,
    isDark: false,
  );

  static const dark = RvmPalette(
    bg: RvmDsDark.bg,
    surface: RvmDsDark.surface,
    surface2: RvmDsDark.surface2,
    text: RvmDsDark.text,
    textMuted: RvmDsDark.textMuted,
    border: RvmDsDark.border,
    primary: RvmDsDark.primary,
    onPrimary: RvmDsDark.onPrimary,
    primaryHover: RvmDsDark.primaryHover,
    primaryFrom: RvmDsDark.primaryFrom,
    primaryTo: RvmDsDark.primaryTo,
    primaryTint: RvmDsDark.primaryTint,
    inverse: RvmDsDark.secondary,
    onInverse: RvmDsDark.onSecondary,
    accent: RvmDsDark.accent,
    onAccent: RvmDsDark.onAccent,
    accentTint: RvmDsDark.accentTint,
    danger: RvmDsDark.danger,
    onDanger: RvmDsDark.onDanger,
    dangerFrom: RvmDsDark.dangerFrom,
    dangerTo: RvmDsDark.dangerTo,
    dangerTint: RvmDsDark.dangerTint,
    info: RvmDsDark.info,
    focus: RvmDsDark.focus,
    whatsapp: RvmDsDark.whatsapp,
    whatsappFrom: RvmDsDark.whatsappFrom,
    whatsappTo: RvmDsDark.whatsappTo,
    onWhatsapp: RvmDsDark.onWhatsapp,
    shell: RvmDsDark.shell,
    onShell: RvmDsDark.onShell,
    shellMuted: RvmDsDark.shellMuted,
    shellSurface: RvmDsDark.shellSurface,
    shellSurface2: RvmDsDark.shellSurface2,
    shellBorder: RvmDsDark.shellBorder,
    dangerOnShell: RvmDsDark.dangerOnShell,
    photo: RvmDsDark.photo,
    onPhoto: RvmDsDark.onPhoto,
    paper: RvmDsDark.paper,
    isDark: true,
  );

  @override
  RvmPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surface2,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? primaryHover,
    Color? primaryFrom,
    Color? primaryTo,
    Color? primaryTint,
    Color? inverse,
    Color? onInverse,
    Color? accent,
    Color? onAccent,
    Color? accentTint,
    Color? danger,
    Color? onDanger,
    Color? dangerFrom,
    Color? dangerTo,
    Color? dangerTint,
    Color? info,
    Color? focus,
    Color? whatsapp,
    Color? whatsappFrom,
    Color? whatsappTo,
    Color? onWhatsapp,
    Color? shell,
    Color? onShell,
    Color? shellMuted,
    Color? shellSurface,
    Color? shellSurface2,
    Color? shellBorder,
    Color? dangerOnShell,
    Color? photo,
    Color? onPhoto,
    Color? paper,
    bool? isDark,
  }) {
    return RvmPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryFrom: primaryFrom ?? this.primaryFrom,
      primaryTo: primaryTo ?? this.primaryTo,
      primaryTint: primaryTint ?? this.primaryTint,
      inverse: inverse ?? this.inverse,
      onInverse: onInverse ?? this.onInverse,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentTint: accentTint ?? this.accentTint,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      dangerFrom: dangerFrom ?? this.dangerFrom,
      dangerTo: dangerTo ?? this.dangerTo,
      dangerTint: dangerTint ?? this.dangerTint,
      info: info ?? this.info,
      focus: focus ?? this.focus,
      whatsapp: whatsapp ?? this.whatsapp,
      whatsappFrom: whatsappFrom ?? this.whatsappFrom,
      whatsappTo: whatsappTo ?? this.whatsappTo,
      onWhatsapp: onWhatsapp ?? this.onWhatsapp,
      shell: shell ?? this.shell,
      onShell: onShell ?? this.onShell,
      shellMuted: shellMuted ?? this.shellMuted,
      shellSurface: shellSurface ?? this.shellSurface,
      shellSurface2: shellSurface2 ?? this.shellSurface2,
      shellBorder: shellBorder ?? this.shellBorder,
      dangerOnShell: dangerOnShell ?? this.dangerOnShell,
      photo: photo ?? this.photo,
      onPhoto: onPhoto ?? this.onPhoto,
      paper: paper ?? this.paper,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  RvmPalette lerp(covariant RvmPalette? other, double t) {
    if (other == null) return this;
    return RvmPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primaryFrom: Color.lerp(primaryFrom, other.primaryFrom, t)!,
      primaryTo: Color.lerp(primaryTo, other.primaryTo, t)!,
      primaryTint: Color.lerp(primaryTint, other.primaryTint, t)!,
      inverse: Color.lerp(inverse, other.inverse, t)!,
      onInverse: Color.lerp(onInverse, other.onInverse, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      dangerFrom: Color.lerp(dangerFrom, other.dangerFrom, t)!,
      dangerTo: Color.lerp(dangerTo, other.dangerTo, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
      info: Color.lerp(info, other.info, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      whatsapp: Color.lerp(whatsapp, other.whatsapp, t)!,
      whatsappFrom: Color.lerp(whatsappFrom, other.whatsappFrom, t)!,
      whatsappTo: Color.lerp(whatsappTo, other.whatsappTo, t)!,
      onWhatsapp: Color.lerp(onWhatsapp, other.onWhatsapp, t)!,
      shell: Color.lerp(shell, other.shell, t)!,
      onShell: Color.lerp(onShell, other.onShell, t)!,
      shellMuted: Color.lerp(shellMuted, other.shellMuted, t)!,
      shellSurface: Color.lerp(shellSurface, other.shellSurface, t)!,
      shellSurface2: Color.lerp(shellSurface2, other.shellSurface2, t)!,
      shellBorder: Color.lerp(shellBorder, other.shellBorder, t)!,
      dangerOnShell: Color.lerp(dangerOnShell, other.dangerOnShell, t)!,
      photo: Color.lerp(photo, other.photo, t)!,
      onPhoto: Color.lerp(onPhoto, other.onPhoto, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

/// `context.rvmPalette` / `context.palette` -> the active [RvmPalette].
extension RvmPaletteContext on BuildContext {
  RvmPalette get rvmPalette =>
      Theme.of(this).extension<RvmPalette>() ?? RvmPalette.light;

  RvmPalette get palette => rvmPalette;
}
