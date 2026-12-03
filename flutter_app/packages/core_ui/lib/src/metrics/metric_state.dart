import 'package:flutter/widgets.dart';

import '../rvm_palette.dart';

/// What a metric's number means, as #156's colour meanings put it (kit
/// README "Colours"): the ring and the bar take their colours from it.
///
/// The caller decides the state from a real threshold or a state the
/// server sent; with neither, a metric is [info]. A metric never works out
/// a state on its own.
///
/// There is no orange state. The kit keeps orange for the one main action,
/// icons, the active tab and the logo, never small text on white (README
/// rules 1 and 2), and a flat orange fill is 2.30:1 on the grey track, under
/// the 3:1 a graphic needs (WCAG 1.4.11; the #156 review of the progress
/// bar). If the designer wants an orange metric, it is a fill only.
enum RvmMetricState {
  /// Grey: information, no judgement (README "grey is info"). The default.
  info,

  /// Good news: the yellow, on the shell's dark (README: "yellow ... good
  /// news only"; the kit's good pill on the shell, `.hero .pill.good`).
  good,

  /// Warning: dark marks with a yellow outline (#156 "Colour meanings").
  warning,

  /// Bad: crimson on its tint (README "crimson ... errors, missed").
  bad,
}

/// The colours a ring or a bar draws for an [RvmMetricState].
@immutable
class RvmMetricColors {
  const RvmMetricColors({
    required this.track,
    required this.fill,
    this.outline,
  });

  /// The colours of [state] in the palette [p].
  ///
  /// The mark (the arc or the bar's filled part) carries the state's colour
  /// and is at least 3:1 against its track in both themes (WCAG 1.4.11):
  /// the yellow on shell-surface-2 10.35:1 light and 11.31:1 dark, crimson
  /// on its tint 5.49:1 light and 7.18:1 dark, the grey on surface-2 5.25:1
  /// light and 5.50:1 dark, the text colour on surface-2 15.84:1 light and
  /// 13.20:1 dark (palette values; the test checks them).
  ///
  /// The good track is the shell's dark, not a light grey: the yellow is
  /// 1.2:1 on surface-2 and 1.45:1 on white, so a yellow mark on a light
  /// track would not show where the value ends. A dark mark on a yellow
  /// track (tried first) showed a good ring as a black ring with a yellow
  /// gap, and as plain black when full.
  factory RvmMetricColors.of(RvmMetricState state, RvmPalette p) =>
      switch (state) {
        RvmMetricState.info => RvmMetricColors(track: p.surface2, fill: p.info),
        RvmMetricState.good =>
          RvmMetricColors(track: p.shellSurface2, fill: p.accent),
        // Dark marks with the yellow outline: the grey track edged in
        // yellow (the warning pill is the page colour edged in yellow).
        RvmMetricState.warning => RvmMetricColors(
            track: p.surface2, fill: p.text, outline: p.accent),
        RvmMetricState.bad =>
          RvmMetricColors(track: p.dangerTint, fill: p.danger),
      };

  /// The unfilled part (the whole ring or bar behind the mark).
  final Color track;

  /// The filled part: the arc or the bar up to the value.
  final Color fill;

  /// The yellow edge round the track for a warning, or null.
  final Color? outline;

  /// How thick the warning's outline is: the kit warning pill's 1.5 px.
  static const outlineWidth = 1.5;
}
