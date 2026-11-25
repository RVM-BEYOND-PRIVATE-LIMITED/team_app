import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

/// One tab of [TeamTabBar]: its label, its icon, and the icon it shows
/// while open (the registry's TeamTab.selectedIcon).
@immutable
class TeamTabItem {
  const TeamTabItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// The shell's floating tab bar (rvm-ds@1, team_app #156 plan step 17;
/// components.html `tab-bar`, team.home's `.tabbar`): the dark shell bar
/// 12 px in from the sides and 4 px above the phone's own bottom inset,
/// rounded ends (`radius.xl`, 22), each tab 62 high, a 22 px icon over an
/// 11 px label. The open tab is the orange icon (its selected icon) and
/// label at 800; the others shell-muted at 600.
///
/// * The open tab sits on a shell-surface-2 capsule behind its icon that
///   slides to the tapped tab in 200 ms on the kit easing while the
///   colours cross over (#156: "a smooth sliding indicator"). The kit
///   draws no indicator; the capsule is the shell's own raised grey
///   (`.hero .pill`), so it brings in no new colour.
/// * A press scales the tab to 0.97 in 120 ms, with no ripple. When the
///   phone asks for less motion everything is instant and a press shows a
///   light tint instead.
/// * The labels are drawn at one size: the phone's text size up to
///   [maxLabelTextScale] times the 11 px (as Flutter's NavigationBar does
///   beside icons that do not grow), and smaller, the same for every tab,
///   when the longest label would not fit its tab on one line (six tabs on
///   a 320 px phone). The bar grows taller if the labels need it.
/// * Each tab is a button for screen readers that says whether it is open
///   and which of the tabs it is, and works from a keyboard, with a 2 px
///   orange focus ring.
///
/// It belongs in a Scaffold's `bottomNavigationBar`: the body then ends at
/// the bar's top edge, so no content ever sits under it, and an open
/// keyboard covers the bar instead of lifting it over the content.
class TeamTabBar extends StatelessWidget {
  const TeamTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<TeamTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// `.tabbar{margin:0 var(--space-3) var(--space-1)}`.
  static const sideMargin = RvmSpacing.s3;
  static const bottomMargin = RvmSpacing.xs;

  /// `.nt{font-size:11px}` at the phone's normal text size.
  static const labelFontSize = 11.0;

  /// How far the labels grow with the phone's text size (Flutter's own
  /// NavigationBar limit): past it the 22 px icons would sit beside labels
  /// three times their size, and a long label would shrink anyway.
  static const maxLabelTextScale = 1.3;

  /// The sliding capsule, for tests.
  static const indicatorKey = ValueKey('team-tab-indicator');

  /// The capsule: 7 from the bar's top, 28 high, the 22 px icon centred in
  /// it where the kit draws the icon; at most 56 wide, 4 clear of its tab's
  /// sides.
  static const capsuleTop = 7.0;
  static const capsuleHeight = 28.0;
  static const capsuleMaxWidth = 56.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final n = items.length;
    if (n == 0) return const SizedBox.shrink();
    final selected = selectedIndex.clamp(0, n - 1);
    return SafeArea(
      top: false,
      child: Padding(
        padding:
            const EdgeInsets.fromLTRB(sideMargin, 0, sideMargin, bottomMargin),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: p.shell,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(RvmRadius.xl)),
          ),
          child: LayoutBuilder(builder: (context, box) {
            final slot = box.maxWidth / n;
            final labelSize = _labelSize(context, slot);
            final capsuleWidth = math.max(
                0.0, math.min(slot - 2 * _Tab.capsuleClear, capsuleMaxWidth));
            return Semantics(
              container: true,
              explicitChildNodes: true,
              child: Stack(
                children: [
                  Positioned(
                    top: capsuleTop,
                    height: capsuleHeight,
                    left: 0,
                    right: 0,
                    child: AnimatedAlign(
                      duration: RvmMotion.of(context, RvmMotion.base),
                      curve: RvmMotion.curve,
                      alignment: Alignment(
                          n == 1 ? 0 : -1 + 2 * selected / (n - 1), 0),
                      child: SizedBox(
                        width: slot,
                        child: Center(
                          child: DecoratedBox(
                            key: indicatorKey,
                            decoration: ShapeDecoration(
                                color: p.shellSurface2,
                                shape: const StadiumBorder()),
                            child: SizedBox(
                                width: capsuleWidth, height: capsuleHeight),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Every tab as tall as the tallest label needs.
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < n; i++)
                          Expanded(
                            child: _Tab(
                              item: items[i],
                              index: i,
                              count: n,
                              selected: i == selected,
                              labelSize: labelSize,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  /// 11 px grown with the phone's text size, up to [maxLabelTextScale].
  static double _grownLabelSize(BuildContext context) =>
      MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: maxLabelTextScale)
          .scale(labelFontSize);

  /// The one size every label is drawn at in a [slot] wide tab: the grown
  /// size, or less, the same for every label, when the longest would not
  /// fit on one line. Measured at the open tab's 800, so a label never
  /// needs to shrink when its tab opens.
  double _labelSize(BuildContext context, double slot) {
    final grown = _grownLabelSize(context);
    final room = slot - 2 * (_Tab.inset + _Tab.labelGap);
    if (!room.isFinite || room <= 0) return grown;
    final direction = Directionality.of(context);
    double widest(double size) {
      var width = 0.0;
      for (final item in items) {
        final painter = TextPainter(
          text: TextSpan(
              text: item.label, style: _Tab.labelStyle(size, FontWeight.w800)),
          textDirection: direction,
          maxLines: 1,
        )..layout();
        width = math.max(width, painter.width);
        painter.dispose();
      }
      return width;
    }

    var size = grown;
    // Text width is close to, not exactly, in proportion to its size, so
    // measure again after shrinking.
    for (var pass = 0; pass < 3; pass++) {
      final width = widest(size);
      if (width <= room) break;
      size *= room / width;
    }
    return size;
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.item,
    required this.index,
    required this.count,
    required this.selected,
    required this.labelSize,
    required this.onTap,
  });

  final TeamTabItem item;
  final int index;
  final int count;
  final bool selected;

  /// The label's drawn size, the same for every tab (it already holds the
  /// phone's text size).
  final double labelSize;
  final VoidCallback onTap;

  /// Between the tab's sides and its focus ring: 2, so six tabs on a
  /// 320 px phone keep their labels near the kit's 11 px.
  static const inset = 2.0;

  /// Between the tab's top and bottom and its focus ring.
  static const insetTop = 4.0;

  /// The least space between a label and the ring on either side.
  static const labelGap = 2.0;

  /// The capsule keeps 4 px clear of its tab's sides.
  static const capsuleClear = 4.0;

  /// Between the capsule and the label.
  static const _iconLabelGap = 2.0;

  /// A label's style at [size] and [weight] (its colour is set apart): the
  /// kit's 16 px line at 11 px, in proportion at other sizes.
  static TextStyle labelStyle(double size, FontWeight weight) =>
      RvmType.tabLabel.copyWith(
        fontSize: size,
        height: 16 / TeamTabBar.labelFontSize,
        fontWeight: weight,
      );

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _pressed = false;
  bool _focusRing = false;

  void _press(bool down) {
    if (_pressed != down) setState(() => _pressed = down);
  }

  /// The press tint's strength when the phone asks for less motion.
  static const _pressTint = 0.12;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final still = RvmMotion.reduced(context);
    final item = widget.item;
    final position = MaterialLocalizations.of(context)
        .tabLabel(tabIndex: widget.index + 1, tabCount: widget.count);

    final face = TweenAnimationBuilder<double>(
      tween: Tween(end: widget.selected ? 1 : 0),
      duration: still ? Duration.zero : RvmMotion.base,
      curve: RvmMotion.curve,
      builder: (context, on, _) {
        final colour = Color.lerp(p.shellMuted, p.primary, on)!;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: TeamTabBar.capsuleHeight,
              child: Center(
                child: Icon(widget.selected ? item.selectedIcon : item.icon,
                    size: RvmSize.iconLg, color: colour),
              ),
            ),
            const SizedBox(height: _Tab._iconLabelGap),
            // One line at the bar's shared size, which already fits every
            // label; the FittedBox only takes a rounding pixel.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _Tab.labelGap),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  softWrap: false,
                  // The size already holds the phone's text size.
                  textScaler: TextScaler.noScaling,
                  style: _Tab.labelStyle(
                    widget.labelSize,
                    FontWeight.lerp(FontWeight.w600, FontWeight.w800, on)!,
                  ).copyWith(color: colour),
                ),
              ),
            ),
          ],
        );
      },
    );

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: '${item.label}\n$position',
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (on) => setState(() => _focusRing = on),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onTap,
          child: ExcludeSemantics(
            child: AnimatedScale(
              scale: _pressed && !still ? RvmMotion.pressScale : 1,
              duration: still ? Duration.zero : RvmMotion.fast,
              curve: RvmMotion.curve,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: RvmSize.tabBar),
                // The focus ring sits inside the tab (2 at the sides, 4 at
                // the top and bottom), within the bar's rounded ends.
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: _Tab.inset, vertical: _Tab.insetTop),
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: ShapeDecoration(
                      color: _pressed && still
                          ? p.onShell.withValues(alpha: _pressTint)
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(RvmRadius.lg),
                        // The kit's focus orange, 7:1 on the shell.
                        side: _focusRing
                            ? BorderSide(color: p.focus, width: 2)
                            : BorderSide.none,
                      ),
                    ),
                    // The capsule's 7 from the top, less the ring's inset;
                    // the rest below the label.
                    child: Padding(
                      padding: const EdgeInsets.only(
                          top: TeamTabBar.capsuleTop - _Tab.insetTop,
                          bottom: 5),
                      child: face,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
