import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'team_fit_text.dart';

/// The rvm-ds@1 buttons (team_app #156; kit components.html `button`, README
/// "Shape and size" and "Motion"; build plan section 3 and step 7).
///
/// Every kit button is a pill (`radius.full`) and every one of them scales
/// to 0.97 in 120 ms on the kit easing while it is pressed
/// (components.html `.btn:active{transform:scale(.97)}` on every `.btn`;
/// critic finding 12). Reduce motion (RvmMotion.reduced) turns the scale
/// off.
///
/// The kinds and their colours (components.html `.btn-*`):
/// - [TeamFadeButton]: the orange fade, dark text, no ripple. The ONE main
///   action of a screen (README rule 1);
/// - [TeamDarkButton]: the dark pill (`secondary` / `on-secondary`, the
///   palette's inverse roles), flat;
/// - [TeamOutlineButton]: the soft grey with a 1 px border, flat;
/// - [TeamWhatsAppButton]: the green fade, WhatsApp only (README "Colours");
/// - [TeamDangerButton]: the crimson fade for a destructive main action;
/// - [TeamDangerOutlineButton]: white with a 1.5 px crimson edge;
/// - [TeamTextButton]: text colour, 700, underlined, 48 tap target.
///
/// Only orange, green and crimson carry a fade (README rule 3); those three
/// have no ripple (README "No ripple on the fade buttons"), the flat ones
/// keep Material's.
///
/// Inside the shell (a [TeamShellScope], which the Team headers and the
/// summary block put up) the dark and outline buttons take their on-shell
/// look (components.html `.hero .btn-dark`, `.hero .btn-outline`).
///
/// Each kind is a real [FilledButton], [OutlinedButton] or [TextButton], so
/// the theme, focus, semantics and the `ButtonStyleButton` checks in the
/// tests keep working (build plan section 7).

/// The kit button heights (README: 58 main action in a summary block, 52
/// standard, 44 secondary, 36 small; components.html `.btn-xl`, `.btn`,
/// `.btn-md`, `.btn-sm`).
enum TeamButtonSize {
  xl(RvmSize.controlXl),
  lg(RvmSize.controlLg),
  md(RvmSize.controlMd),
  sm(RvmSize.controlSm);

  const TeamButtonSize(this.height);

  /// The pill's height. Material pads a shorter button's tap target to 48
  /// (README "Minimum tap target in the apps: 48").
  final double height;

  /// 17 / 15 / 14 / 13, all 700 (components.html).
  TextStyle get textStyle => switch (this) {
        xl => RvmType.buttonXl,
        lg => RvmType.buttonLg,
        md => RvmType.buttonMd,
        sm => RvmType.buttonSm,
      };

  /// `.btn{padding:0 var(--space-5)}`, `.btn-sm{padding:0 var(--space-3)}`.
  double get horizontalPadding => this == sm ? RvmSpacing.s3 : RvmSpacing.s5;
}

/// The icon in a kit button: 18 px (the size of every button icon in
/// components.html), 8 px from the label (`.btn{gap:var(--space-2)}`).
const double _iconSize = 18;

/// The sides of a kit button that shares a row with another in a `.hstack`
/// (`.hstack>.btn{flex:1 1 0;min-width:0;padding:0 var(--space-2)}`): 8 px
/// instead of its size's 20 (team.crm_leads draws "Find by number" and
/// "Refresh" so, side by side on its 390 px phone).
const double teamButtonPairedPadding = RvmSpacing.sm;

/// The width a kit button of [size] needs to show [label] and its [icon] on
/// one line at the user's text size: its words, the icon and its gap, and
/// the pill's two sides ([horizontalPadding], or the size's). Buttons laid
/// out side by side stack instead when one would not fit its slot at this
/// width (Home's faculty pair, the CRM lead's actions, My Leads' pair), so
/// a label is never squeezed into broken lines.
double teamButtonOneLineWidth(BuildContext context, String label,
    {IconData? icon,
    TeamButtonSize size = TeamButtonSize.lg,
    double? horizontalPadding}) {
  final painter = TextPainter(
    text: TextSpan(text: label, style: size.textStyle),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final words = painter.width;
  painter.dispose();
  return words +
      (icon == null ? 0 : _iconSize + RvmSpacing.sm) +
      2 * (horizontalPadding ?? size.horizontalPadding);
}

/// Two kit buttons side by side, as the kit's `.hstack` draws them (equal
/// halves 8 apart, each pill with [teamButtonPairedPadding] sides), while
/// each of [labels] fits its half on one line at the user's text size;
/// stacked at full width otherwise (a 320 px phone, large text), 12 apart
/// (`.stack`), so a label never breaks inside a word. [builder] makes the
/// two buttons, told whether they are [paired] (then give them the paired
/// padding, `block: true`).
class TeamButtonPair extends StatelessWidget {
  const TeamButtonPair({
    super.key,
    required this.labels,
    required this.builder,
    this.size = TeamButtonSize.lg,
  });

  /// The two buttons' labels and icons, measured to choose the layout.
  final List<({String label, IconData? icon})> labels;
  final List<Widget> Function(bool paired) builder;

  /// The buttons' size, for the measuring.
  final TeamButtonSize size;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final half = (box.maxWidth - RvmSpacing.sm) / 2;
        final paired = labels.every((b) =>
            teamButtonOneLineWidth(context, b.label,
                icon: b.icon,
                size: size,
                horizontalPadding: teamButtonPairedPadding) <=
            half);
        final buttons = builder(paired);
        if (!paired) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: RvmSpacing.s3,
            children: buttons,
          );
        }
        return Row(
          spacing: RvmSpacing.sm,
          children: [for (final b in buttons) Expanded(child: b)],
        );
      });
}

/// Marks a subtree as drawn on the shell, so the kit's dark and outline
/// buttons inside it take their on-shell look (components.html `.hero
/// .btn-dark`: on-shell fill with shell words; `.hero .btn-outline`:
/// shell-surface fill, shell-border edge, on-shell words). The Team headers
/// and the summary block put it up (team_header.dart `TeamOnShell`).
class TeamShellScope extends InheritedWidget {
  const TeamShellScope({super.key, this.onShell = true, required super.child});

  final bool onShell;

  /// Whether [context] is on the shell.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TeamShellScope>()?.onShell ??
      false;

  @override
  bool updateShouldNotify(TeamShellScope oldWidget) =>
      oldWidget.onShell != onShell;
}

/// Scales [child] to [RvmMotion.pressScale] while [statesController] holds
/// [WidgetState.pressed], in [RvmMotion.fast] on [RvmMotion.curve], and back
/// the same way (the CSS transition runs both ways). It follows the button's
/// own pressed state, so a press that turns into a scroll, or a button that
/// is disabled mid-press, springs back. Off under reduce motion.
///
/// A press that ends before its animation reached the bottom still plays
/// it: the scale goes down to 0.97 and then springs back (#156 review).
/// Inside a scrollable, InkWell reports the press only after the tap-down
/// deadline (kPressTimeout, 100 ms); a quicker tap sets and clears
/// `pressed` in the same event, so without this most taps on a list screen
/// would show nothing (the fades have no ripple either).
///
/// The kit buttons use it; a custom button (the Home punch button) can wrap
/// its own [ButtonStyleButton] in it with the same controller.
class TeamPressScale extends StatefulWidget {
  const TeamPressScale({
    super.key,
    required this.statesController,
    required this.child,
  });

  final WidgetStatesController statesController;
  final Widget child;

  @override
  State<TeamPressScale> createState() => _TeamPressScaleState();
}

class _TeamPressScaleState extends State<TeamPressScale>
    with SingleTickerProviderStateMixin {
  // 0 at rest, 1 pressed. animateTo never notifies synchronously (the value
  // moves on the next tick), so the listener may run while the button
  // rebuilds (ButtonStyleButton clears `pressed` in didUpdateWidget when it
  // is disabled mid-press) without a setState during build.
  late final AnimationController _press = AnimationController(vsync: this)
    ..addListener(_onValue);
  late final Animation<double> _scale =
      Tween<double>(begin: 1, end: RvmMotion.pressScale).animate(_press);
  bool _reduced = false;

  /// The button's pressed state as last seen.
  bool _pressed = false;

  /// The press ended while its animation was still going down: spring back
  /// once it reaches the bottom.
  bool _releaseAtBottom = false;

  @override
  void initState() {
    super.initState();
    _pressed = widget.statesController.value.contains(WidgetState.pressed);
    widget.statesController.addListener(_onStates);
  }

  @override
  void didUpdateWidget(TeamPressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.statesController != widget.statesController) {
      oldWidget.statesController.removeListener(_onStates);
      widget.statesController.addListener(_onStates);
      _onStates();
    }
  }

  @override
  void dispose() {
    widget.statesController.removeListener(_onStates);
    _press.dispose();
    super.dispose();
  }

  void _onStates() {
    final pressed = widget.statesController.value.contains(WidgetState.pressed);
    if (pressed == _pressed) return;
    _pressed = pressed;
    if (_reduced) return;
    if (pressed) {
      _releaseAtBottom = false;
      _animate(to: 1);
    } else if (_press.isAnimating && _press.value < 1) {
      // Still on its way down (a quick tap): finish the press first.
      _releaseAtBottom = true;
    } else {
      _animate(to: 0);
    }
  }

  /// Springs back as soon as a press that was let go early reaches 0.97.
  void _onValue() {
    if (!_releaseAtBottom || _press.value < 1) return;
    _releaseAtBottom = false;
    if (!_pressed && !_reduced) _animate(to: 0);
  }

  void _animate({required double to}) =>
      _press.animateTo(to, duration: RvmMotion.fast, curve: RvmMotion.curve);

  @override
  Widget build(BuildContext context) {
    _reduced = RvmMotion.reduced(context);
    if (_reduced) {
      _releaseAtBottom = false;
      // At rest, so the scale is right when reduce motion is turned off.
      if (_press.isAnimating || _press.value != 0) _press.value = 0;
    }
    return ScaleTransition(
      scale: _reduced ? const AlwaysStoppedAnimation<double>(1) : _scale,
      child: widget.child,
    );
  }
}

// ── the kit buttons ────────────────────────────────────────────────────────

/// The orange fade (components.html `.btn-primary`: `gradient-primary`, dark
/// `on-primary` words, 6.90:1 on the orange, 8.92:1 and 5.58:1 on the two
/// stops). The ONE main action of a screen (README rule 1), with no ripple.
///
/// [glow] adds the kit's `glow-primary` shadow under it (for the punch-in
/// button, #156 "punch in = orange fade with glow"); the plain
/// `.btn-primary` has none.
class TeamFadeButton extends StatelessWidget {
  const TeamFadeButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
    this.glow = false,
    this.horizontalPadding,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;

  /// Full width (`.btn-block`).
  final bool block;

  /// Shows a small spinner instead of the label and disables the button.
  final bool busy;
  final bool glow;

  /// The pill's left and right padding; null is the size's
  /// ([TeamButtonSize.horizontalPadding]). [teamButtonPairedPadding] for a
  /// fade side by side with another button in the kit's `.hstack`.
  final double? horizontalPadding;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.fade,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
        glow: glow,
        horizontalPadding: horizontalPadding,
      );
}

/// The dark pill (components.html `.btn-dark`: `secondary` fill with
/// `on-secondary` words, the palette's [RvmPalette.inverse] roles; light in
/// dark mode). On the shell it is the light pill with shell words (`.hero
/// .btn-dark`). Flat (README rule 3).
class TeamDarkButton extends StatelessWidget {
  const TeamDarkButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
    this.horizontalPadding,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;
  final bool block;
  final bool busy;

  /// The pill's left and right padding; null is the size's
  /// ([TeamButtonSize.horizontalPadding]). [teamButtonPairedPadding] in a
  /// [TeamButtonPair].
  final double? horizontalPadding;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.dark,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
        horizontalPadding: horizontalPadding,
      );
}

/// The outline pill (components.html `.btn-outline`: the soft grey surface,
/// a 1 px border, text-coloured words). On the shell: shell-surface fill,
/// shell-border edge, on-shell words (`.hero .btn-outline`).
class TeamOutlineButton extends StatelessWidget {
  const TeamOutlineButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
    this.horizontalPadding,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;
  final bool block;
  final bool busy;

  /// The pill's left and right padding; null is the size's
  /// ([TeamButtonSize.horizontalPadding]). [teamButtonPairedPadding] for a
  /// button side by side with another in the kit's `.hstack`.
  final double? horizontalPadding;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.outline,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
        horizontalPadding: horizontalPadding,
      );
}

/// The WhatsApp fade (components.html `.btn-whatsapp`: `gradient-whatsapp`
/// with dark `on-whatsapp` words, 12.22:1 and 7.30:1 on the stops). Green
/// is for WhatsApp only (README "Colours"). No ripple.
class TeamWhatsAppButton extends StatelessWidget {
  const TeamWhatsAppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;
  final bool block;
  final bool busy;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.whatsapp,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
      );
}

/// The crimson fade for a destructive main action (components.html
/// `.btn-danger`: `gradient-danger`). No ripple.
///
/// Its words are [RvmPalette.onDangerFade] (#FFFFFF) in both themes, not
/// the kit's `on-danger`: the kit's dark `on-danger` (#14100F) is 4.14:1 on
/// the fade's start and 2.18:1 on its end, under WCAG AA (build plan 2.5,
/// question 2). The fade is the same in both themes, and white passes on
/// it (4.56:1 and 8.66:1); recorded on [RvmPalette.onDangerFade].
class TeamDangerButton extends StatelessWidget {
  const TeamDangerButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;
  final bool block;
  final bool busy;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.danger,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
      );
}

/// White with a 1.5 px crimson edge and crimson words (components.html
/// `.btn-danger-outline`). On the shell the edge and words are
/// `danger-on-shell` (README "On dark use danger-on-shell").
class TeamDangerOutlineButton extends StatelessWidget {
  const TeamDangerOutlineButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;
  final bool block;
  final bool busy;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.dangerOutline,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
      );
}

/// The text button (components.html `.btn-text`): text-coloured (orange is
/// never small text on white, README rule 2), 700, underlined, a 48 tap
/// target. [TeamButtonSize.sm] is `.btn-text.btn-sm` (13 px, still 48
/// high). It takes its colours from the theme, so on the shell
/// (`TeamOnShell`) it is on-shell.
///
/// Flutter's underline sits where the font puts it: TextDecoration has no
/// offset, so the kit's `text-underline-offset: 3px` is not drawn.
class TeamTextButton extends StatelessWidget {
  const TeamTextButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.size = TeamButtonSize.lg,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Drawn before the label in [icon]'s place when the mark is not an icon
  /// (the Wall's reaction emoji).
  final Widget? leading;
  final TeamButtonSize size;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.text,
        label: label,
        onPressed: onPressed,
        icon: icon,
        leading: leading,
        size: size,
        block: false,
        busy: false,
      );
}

/// A flat pill in a caller's [fill] (no kit kind): `TeamPrimaryButton` with
/// a colour of its own, e.g. the Punch screen's "Punch unavailable" grey.
/// The words take whichever of the light and dark kit text reads better on
/// [fill].
class TeamFlatButton extends StatelessWidget {
  const TeamFlatButton({
    super.key,
    required this.label,
    required this.fill,
    this.onPressed,
    this.icon,
    this.size = TeamButtonSize.lg,
    this.block = false,
    this.busy = false,
  });

  final String label;
  final Color fill;
  final VoidCallback? onPressed;
  final IconData? icon;
  final TeamButtonSize size;
  final bool block;
  final bool busy;

  @override
  Widget build(BuildContext context) => _KitButton(
        kind: _Kind.flat,
        fill: fill,
        label: label,
        onPressed: onPressed,
        icon: icon,
        size: size,
        block: block,
        busy: busy,
      );
}

/// The large full-width main button (Punch in, Save; team_app #156:
/// "TeamPrimaryButton becomes the fade button"). The kit maps it to
/// `button primary-lg` (`_components/team.cmp.TeamPrimaryButton` C01).
///
/// Without a [color] it is the [TeamFadeButton]. A [color] keeps working as
/// before and picks the kit kind of that colour (README rule 3: only orange,
/// green and crimson carry the fade): the orange is the fade, the inverse
/// the [TeamDarkButton], the crimson the [TeamDangerButton], the WhatsApp
/// green the [TeamWhatsAppButton], and any other colour a flat pill
/// ([TeamFlatButton]). [height] is its minimum height (it grows with large
/// text instead of clipping the label).
class TeamPrimaryButton extends StatelessWidget {
  const TeamPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.color,
    this.height = RvmSize.controlLg,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final double height;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = color;
    final kind = c == null || c == p.primary
        ? _Kind.fade
        : c == p.inverse
            ? _Kind.dark
            : c == p.danger
                ? _Kind.danger
                : c == p.whatsapp
                    ? _Kind.whatsapp
                    : _Kind.flat;
    return _KitButton(
      kind: kind,
      fill: kind == _Kind.flat ? c : null,
      label: label,
      onPressed: onPressed,
      icon: icon,
      size: TeamButtonSize.lg,
      block: true,
      busy: busy,
      minHeight: height,
    );
  }
}

enum _Kind { fade, dark, outline, whatsapp, danger, dangerOutline, text, flat }

/// The one engine behind every kit button.
class _KitButton extends StatefulWidget {
  const _KitButton({
    required this.kind,
    required this.label,
    required this.onPressed,
    required this.icon,
    required this.size,
    required this.block,
    required this.busy,
    this.glow = false,
    this.fill,
    this.minHeight,
    this.horizontalPadding,
    this.leading,
  });

  final _Kind kind;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// A mark before the label in [icon]'s place (TeamTextButton.leading).
  final Widget? leading;
  final TeamButtonSize size;
  final bool block;
  final bool busy;
  final bool glow;
  final Color? fill;

  /// Overrides [TeamButtonSize.height] (TeamPrimaryButton's `height`).
  final double? minHeight;

  /// Overrides [TeamButtonSize.horizontalPadding] (a paired outline
  /// button's [teamButtonPairedPadding]).
  final double? horizontalPadding;

  @override
  State<_KitButton> createState() => _KitButtonState();
}

class _KitButtonState extends State<_KitButton> {
  final WidgetStatesController _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onShell = TeamShellScope.of(context);
    final kind = widget.kind;
    final size = widget.size;
    final enabled = widget.onPressed != null && !widget.busy;

    // Fill, words and edge of the enabled button (components.html), and the
    // fade where the kind has one. Disabled is the kit's `.btn[disabled]`
    // for every kind and place: surface-2 with text-muted words.
    final LinearGradient? fade = switch (kind) {
      _Kind.fade => p.primaryGradient,
      _Kind.whatsapp => p.whatsappGradient,
      _Kind.danger => p.dangerGradient,
      _ => null,
    };
    final (Color fill, Color content, BorderSide side) = switch (kind) {
      // Under a fade the button's own fill is the fade's start colour, so
      // the style's background (and the antialiased edge) is a colour the
      // words were checked on: on-primary 8.92:1, on-whatsapp 12.22:1,
      // white 4.56:1 (build plan 2.5).
      _Kind.fade => (p.primaryFrom, p.onPrimary, BorderSide.none),
      _Kind.whatsapp => (p.whatsappFrom, p.onWhatsapp, BorderSide.none),
      _Kind.danger => (p.dangerFrom, p.onDangerFade, BorderSide.none),
      _Kind.dark => onShell
          ? (p.onShell, p.shell, BorderSide.none)
          : (p.inverse, p.onInverse, BorderSide.none),
      _Kind.outline => onShell
          ? (p.shellSurface, p.onShell, BorderSide(color: p.shellBorder))
          : (p.surface, p.text, BorderSide(color: p.border)),
      _Kind.dangerOutline => onShell
          ? (
              p.shellSurface,
              p.dangerOnShell,
              BorderSide(color: p.dangerOnShell, width: 1.5)
            )
          : (p.bg, p.danger, BorderSide(color: p.danger, width: 1.5)),
      _Kind.flat => (
          widget.fill!,
          _readableOn(widget.fill!, p.onShell, p.onPrimary),
          BorderSide.none
        ),
      // Colours from the theme (or TeamOnShell's on-shell theme).
      _Kind.text => (Colors.transparent, p.text, BorderSide.none),
    };
    final shown = enabled ? content : p.textMuted;

    final height = widget.minHeight ?? size.height;
    final minimum =
        Size(widget.block ? double.infinity : RvmSize.tapMin, height);
    final padding = EdgeInsets.symmetric(
        horizontal: kind == _Kind.text
            ? RvmSpacing.sm
            : widget.horizontalPadding ?? size.horizontalPadding,
        vertical: RvmSpacing.sm);
    final textStyle = kind == _Kind.text
        ? size.textStyle.copyWith(decoration: TextDecoration.underline)
        : size.textStyle;

    final Widget child = widget.busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: shown),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.leading != null) ...[
                widget.leading!,
                const SizedBox(width: RvmSpacing.sm),
              ] else if (widget.icon != null) ...[
                Icon(widget.icon,
                    size: _iconSize, color: kind == _Kind.text ? null : shown),
                const SizedBox(width: RvmSpacing.sm),
              ],
              // At large text the label wraps between words and shrinks
              // (to its 100 % size at most) before a word would break.
              Flexible(
                child: TeamFitText(widget.label, textAlign: TextAlign.center),
              ),
            ],
          );

    final ButtonStyleButton button;
    switch (kind) {
      case _Kind.text:
        button = TextButton(
          statesController: _states,
          onPressed: widget.busy ? null : widget.onPressed,
          style: TextButton.styleFrom(
            textStyle: textStyle,
            padding: padding,
            minimumSize: const Size(RvmSize.tapMin, RvmSize.tapMin),
          ),
          child: child,
        );
      case _Kind.outline || _Kind.dangerOutline:
        button = OutlinedButton(
          statesController: _states,
          onPressed: widget.busy ? null : widget.onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: fill,
            foregroundColor: content,
            disabledBackgroundColor: p.surface2,
            disabledForegroundColor: p.textMuted,
            elevation: 0,
            minimumSize: minimum,
            padding: padding,
            textStyle: textStyle,
            shape: const StadiumBorder(),
          ).copyWith(side: WidgetStatePropertyAll(side)),
          child: child,
        );
      default:
        button = FilledButton(
          statesController: _states,
          onPressed: widget.busy ? null : widget.onPressed,
          // FilledButton does not clip by default; the fade is painted
          // inside the pill, so clip to its shape.
          clipBehavior: fade == null ? Clip.none : Clip.antiAlias,
          style: FilledButton.styleFrom(
            backgroundColor: fill,
            foregroundColor: content,
            disabledBackgroundColor: p.surface2,
            disabledForegroundColor: p.textMuted,
            elevation: 0,
            minimumSize: minimum,
            padding: padding,
            textStyle: textStyle,
            shape: const StadiumBorder(),
            // The fades: no ripple and no pressed or hovered wash (README
            // "No ripple on the fade buttons"); the press scale is the
            // feedback. The fade is painted under the label, and it would
            // hide Material's focus wash, so a focused fade draws a 2 px
            // ring in its words' colour instead (3:1 or more on the fade).
            splashFactory: fade == null ? null : NoSplash.splashFactory,
            overlayColor: fade == null ? null : Colors.transparent,
            backgroundBuilder: fade == null
                ? null
                : (context, states, child) => states
                        .contains(WidgetState.disabled)
                    ? child!
                    : Container(
                        decoration: BoxDecoration(gradient: fade),
                        foregroundDecoration: states
                                .contains(WidgetState.focused)
                            ? ShapeDecoration(
                                shape: StadiumBorder(
                                    side: BorderSide(color: content, width: 2)))
                            : null,
                        child: child,
                      ),
          ),
          child: child,
        );
    }

    Widget result = button;
    if (widget.glow && kind == _Kind.fade && enabled) {
      result = DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(RvmRadius.full)),
          boxShadow: RvmShadow.glowPrimary,
        ),
        child: result,
      );
    }
    return TeamPressScale(statesController: _states, child: result);
  }
}

/// Whichever of [light] and [dark] has the higher WCAG contrast on [fill].
Color _readableOn(Color fill, Color light, Color dark) {
  double ratio(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (la > lb ? la + 0.05 : lb + 0.05) /
        (la > lb ? lb + 0.05 : la + 0.05);
  }

  return ratio(light, fill) >= ratio(dark, fill) ? light : dark;
}
