import 'package:flutter/material.dart';

import 'brand_tokens.dart';
import 'rvm_ds_tokens.g.dart';

/// Semantic colours for the Team RVM design system.
///
/// Every theme-dependent surface, text, border and status colour lives here.
/// Screens must read a role from [RvmPalette] (or `ColorScheme`) instead of
/// using a raw `RvmColors` constant, so Light and Dark render correctly.
///
/// The original roles (canvas ... outline) still carry the warm ivory/clay
/// look. The rvm-ds@1 kit roles (bg ... paper, team_app #156) sit beside
/// them with the generated kit values, and the old names become aliases of
/// the kit roles at the flip (build plan step 5). Both palettes are checked
/// by `palette_contrast_test.dart` for WCAG AA.
@immutable
class RvmPalette extends ThemeExtension<RvmPalette> {
  const RvmPalette({
    required this.canvas,
    required this.surface,
    required this.card,
    required this.cardElevated,
    required this.sand,
    required this.ink,
    required this.inkSecondary,
    required this.muted,
    required this.subtle,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.brand,
    required this.onBrand,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.line,
    required this.outline,
    required this.bg,
    required this.surface2,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.primaryHover,
    required this.primaryFrom,
    required this.primaryTo,
    required this.primaryTint,
    required this.inverse,
    required this.onInverse,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.onDanger,
    required this.dangerFrom,
    required this.dangerTo,
    required this.dangerTint,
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

  /// Page background.
  final Color canvas;

  /// A raised page surface (dialogs, sheets, large panels).
  final Color surface;

  /// Card and input surface.
  final Color card;

  /// A tinted card above [card].
  final Color cardElevated;

  /// Warm neutral fill for chips and quiet sections.
  final Color sand;

  /// Primary text.
  final Color ink;

  /// Secondary text that still needs AA contrast.
  final Color inkSecondary;

  /// Muted body text and labels.
  final Color muted;

  /// Hints and disabled text.
  final Color subtle;

  /// Clay / forge-orange action colour.
  final Color primary;
  final Color onPrimary;

  /// Terracotta accent used for live markers and links.
  final Color secondary;
  final Color onSecondary;

  /// Ironwood header band.
  final Color brand;
  final Color onBrand;

  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;

  /// Hairline card border.
  final Color line;

  /// Stronger control border.
  final Color outline;

  // rvm-ds@1 kit roles (team_app #156, plan 2.1). Generated values from
  // rvm_ds_tokens.g.dart. Screens move onto these during the re-theme; the
  // old roles above keep their values until the flip (plan step 5).
  //
  // Seven kit names already exist above with the old look, so they stay
  // there until the flip: surface, primary, onPrimary and the status
  // colours (success, warning, danger, info).

  /// Working area behind cards (kit `bg`). The old [canvas] becomes an
  /// alias of this at the flip (plan 2.2).
  final Color bg;

  /// Icon boxes, skeleton blocks, the disabled button fill (kit
  /// `surface-2`).
  final Color surface2;

  /// All body text on [bg] and the kit surfaces (kit `text`).
  final Color text;

  /// Secondary text, captions and hints (kit `text-muted`).
  final Color textMuted;

  /// Field borders, list-row separators, outline buttons (kit `border`).
  final Color border;

  /// Pressed or hovered flat orange (kit `primary-hover`).
  final Color primaryHover;

  /// Start (left) of the orange fade (kit `primary-from`).
  final Color primaryFrom;

  /// End (right) of the orange fade (kit `primary-to`).
  final Color primaryTo;

  /// Highlight card: something needs the user (kit `primary-tint`).
  final Color primaryTint;

  /// The dark button and the inverse card (kit `secondary`; renamed
  /// because [secondary] is already the old accent role).
  final Color inverse;

  /// Text and icons on [inverse] (kit `on-secondary`).
  final Color onInverse;

  /// Yellow: good news only (paid, placed, on shift), as a fill with
  /// [onAccent] text (kit `accent`).
  final Color accent;

  /// Text on [accent] (kit `on-accent`).
  final Color onAccent;

  /// Good-news card and the good pill (kit `accent-tint`).
  final Color accentTint;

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

  /// Focus ring (kit `focus`, the same orange as the primary).
  ///
  /// Open question, not yet a rule: on light backgrounds the kit value is
  /// 2.74:1 on [bg] and lower on the surfaces, under the 3:1 that WCAG
  /// 1.4.11 asks of a focus indicator (dark passes, 6.89:1 on [bg]).
  /// palette_contrast_test.dart records this, so the focus theme (build plan
  /// step 6) must choose a ring that passes or wait for Prakash's answer.
  final Color focus;

  /// WhatsApp green. Nothing else is green (kit `whatsapp`).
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

  /// Compatibility aliases used by the existing design system.
  Color get background => canvas;
  Color get header => brand;
  Color get onHeader => onBrand;
  Color get surfaceElevated => cardElevated;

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

  static LinearGradient _fade(Color from, Color to) => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [from, to],
      );

  static const light = RvmPalette(
    canvas: Color(0xFFF9F6F1),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    cardElevated: Color(0xFFFDF8F1),
    sand: Color(0xFFF3EBE1),
    ink: Color(0xFF2D2420),
    inkSecondary: Color(0xFF4A3B33),
    // Was #8B7D73 (3.7:1). Darkened to meet AA on ivory and white.
    muted: RvmColors.muted,
    // Was #B3A79D (2.4:1). Darkened to meet AA on white.
    subtle: RvmColors.subtle,
    primary: Color(0xFF7D432E),
    onPrimary: Color(0xFFFFFFFF),
    // Was #C0562C (4.2:1). Darkened to meet AA on ivory.
    secondary: RvmColors.teamSeed,
    onSecondary: Color(0xFFFFFFFF),
    brand: Color(0xFF2E1712),
    onBrand: Color(0xFFF9F6F1),
    success: RvmColors.success,
    successSoft: Color(0xFFE7F6EE),
    warning: RvmColors.warning,
    warningSoft: Color(0xFFFDF6E3),
    danger: RvmColors.danger,
    dangerSoft: Color(0xFFFBECEA),
    info: RvmColors.info,
    infoSoft: Color(0xFFEEF2FD),
    line: Color(0xFFEDE4DA),
    outline: Color(0xFFD8CCBF),
    bg: RvmDsLight.bg,
    surface2: RvmDsLight.surface2,
    text: RvmDsLight.text,
    textMuted: RvmDsLight.textMuted,
    border: RvmDsLight.border,
    primaryHover: RvmDsLight.primaryHover,
    primaryFrom: RvmDsLight.primaryFrom,
    primaryTo: RvmDsLight.primaryTo,
    primaryTint: RvmDsLight.primaryTint,
    inverse: RvmDsLight.secondary,
    onInverse: RvmDsLight.onSecondary,
    accent: RvmDsLight.accent,
    onAccent: RvmDsLight.onAccent,
    accentTint: RvmDsLight.accentTint,
    onDanger: RvmDsLight.onDanger,
    dangerFrom: RvmDsLight.dangerFrom,
    dangerTo: RvmDsLight.dangerTo,
    dangerTint: RvmDsLight.dangerTint,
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
    canvas: Color(0xFF1C0E0B),
    surface: Color(0xFF26130F),
    card: Color(0xFF26130F),
    cardElevated: Color(0xFF331714),
    sand: Color(0xFF2E1A15),
    ink: Color(0xFFF3F5F4),
    inkSecondary: Color(0xFFE2D8D4),
    muted: Color(0xFFC9BBB6),
    subtle: Color(0xFFB7A7A2),
    primary: Color(0xFFF84E28),
    onPrimary: Color(0xFF2E1712),
    secondary: Color(0xFFF0A07F),
    onSecondary: Color(0xFF3A1A0F),
    brand: Color(0xFF2E1712),
    onBrand: Color(0xFFF3F5F4),
    success: Color(0xFF5BD6A0),
    successSoft: Color(0xFF123B2A),
    warning: Color(0xFFFFD166),
    warningSoft: Color(0xFF3C2E16),
    danger: Color(0xFFFF8A80),
    dangerSoft: Color(0xFF4A1F1B),
    info: Color(0xFF9DB7FF),
    infoSoft: Color(0xFF1E2A4A),
    line: Color(0xFF47302B),
    outline: Color(0xFF5C423B),
    bg: RvmDsDark.bg,
    surface2: RvmDsDark.surface2,
    text: RvmDsDark.text,
    textMuted: RvmDsDark.textMuted,
    border: RvmDsDark.border,
    primaryHover: RvmDsDark.primaryHover,
    primaryFrom: RvmDsDark.primaryFrom,
    primaryTo: RvmDsDark.primaryTo,
    primaryTint: RvmDsDark.primaryTint,
    inverse: RvmDsDark.secondary,
    onInverse: RvmDsDark.onSecondary,
    accent: RvmDsDark.accent,
    onAccent: RvmDsDark.onAccent,
    accentTint: RvmDsDark.accentTint,
    onDanger: RvmDsDark.onDanger,
    dangerFrom: RvmDsDark.dangerFrom,
    dangerTo: RvmDsDark.dangerTo,
    dangerTint: RvmDsDark.dangerTint,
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
    Color? canvas,
    Color? surface,
    Color? card,
    Color? cardElevated,
    Color? sand,
    Color? ink,
    Color? inkSecondary,
    Color? muted,
    Color? subtle,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? onSecondary,
    Color? brand,
    Color? onBrand,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
    Color? line,
    Color? outline,
    Color? bg,
    Color? surface2,
    Color? text,
    Color? textMuted,
    Color? border,
    Color? primaryHover,
    Color? primaryFrom,
    Color? primaryTo,
    Color? primaryTint,
    Color? inverse,
    Color? onInverse,
    Color? accent,
    Color? onAccent,
    Color? accentTint,
    Color? onDanger,
    Color? dangerFrom,
    Color? dangerTo,
    Color? dangerTint,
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
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      cardElevated: cardElevated ?? this.cardElevated,
      sand: sand ?? this.sand,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      muted: muted ?? this.muted,
      subtle: subtle ?? this.subtle,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      brand: brand ?? this.brand,
      onBrand: onBrand ?? this.onBrand,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      line: line ?? this.line,
      outline: outline ?? this.outline,
      bg: bg ?? this.bg,
      surface2: surface2 ?? this.surface2,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryFrom: primaryFrom ?? this.primaryFrom,
      primaryTo: primaryTo ?? this.primaryTo,
      primaryTint: primaryTint ?? this.primaryTint,
      inverse: inverse ?? this.inverse,
      onInverse: onInverse ?? this.onInverse,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentTint: accentTint ?? this.accentTint,
      onDanger: onDanger ?? this.onDanger,
      dangerFrom: dangerFrom ?? this.dangerFrom,
      dangerTo: dangerTo ?? this.dangerTo,
      dangerTint: dangerTint ?? this.dangerTint,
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
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardElevated: Color.lerp(cardElevated, other.cardElevated, t)!,
      sand: Color.lerp(sand, other.sand, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      onBrand: Color.lerp(onBrand, other.onBrand, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      line: Color.lerp(line, other.line, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primaryFrom: Color.lerp(primaryFrom, other.primaryFrom, t)!,
      primaryTo: Color.lerp(primaryTo, other.primaryTo, t)!,
      primaryTint: Color.lerp(primaryTint, other.primaryTint, t)!,
      inverse: Color.lerp(inverse, other.inverse, t)!,
      onInverse: Color.lerp(onInverse, other.onInverse, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      dangerFrom: Color.lerp(dangerFrom, other.dangerFrom, t)!,
      dangerTo: Color.lerp(dangerTo, other.dangerTo, t)!,
      dangerTint: Color.lerp(dangerTint, other.dangerTint, t)!,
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
