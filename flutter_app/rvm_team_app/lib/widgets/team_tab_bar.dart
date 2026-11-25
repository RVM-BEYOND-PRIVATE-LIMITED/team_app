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
///   colours cross over and the icon crossfades to its selected form
///   (#156: "a smooth sliding indicator"). The kit draws no indicator; the
///   capsule is the shell's own raised grey (`.hero .pill`), so it brings
///   in no new colour.
/// * A press scales the tab to 0.97 in 120 ms, with no ripple. When the
///   phone asks for less motion everything is instant and a press shows a
///   light tint instead.
/// * The labels are drawn at one size: the phone's text size up to
///   [maxLabelTextScale] times the 11 px (as Flutter's NavigationBar does
///   beside icons that do not grow), smaller when they would not fit, but
///   never below [minLabelFontSize] (the old bar drew 9.5): past that a
///   label wraps between its words ("My / Team"), and the bar grows taller.
///   A word is never broken.
/// * The tabs share the bar like the kit's `.nt{flex:1 1 0}`: equal, except
///   that a tab is never narrower than its label needs (CSS's min-content:
///   "Attendance" gets more room than "Me"). Each tab is at least a 48 px
///   target; the 12 px side margins give way first when the tabs need the
///   room (seven or eight tabs, a long label). When a phone is too narrow
///   for every tab to be 48 px (eight tabs under 384 px) the bar takes the
///   whole width and the tabs are as wide as they can be. More than five
///   tabs is a question for the designer (the kit draws four and five).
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

  /// `.tabbar{margin:0 var(--space-3) var(--space-1)}`. The side margin is
  /// the most the bar keeps; it gives way when the tabs need the room.
  static const sideMargin = RvmSpacing.s3;
  static const bottomMargin = RvmSpacing.xs;

  /// `.nt{font-size:11px}` at the phone's normal text size.
  static const labelFontSize = 11.0;

  /// The least the labels are drawn at (#156 review: never below the old
  /// bar's 9.5 px). A label that does not fit at it wraps between words.
  static const minLabelFontSize = 10.0;

  /// How far the labels grow with the phone's text size (Flutter's own
  /// NavigationBar limit): past it the 22 px icons would sit beside labels
  /// three times their size, and a long label would shrink anyway.
  static const maxLabelTextScale = 1.3;

  /// The least width of a tab, the kit's `tap-min-app`, whenever the
  /// phone is wide enough for every tab to have it.
  static const minTabWidth = RvmSize.tapMin;

  /// `.nt svg{width:22px}`.
  static const iconSize = 22.0;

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
    final needs = _labelNeeds(context);
    final grown = _grownLabelSize(context);
    return SafeArea(
      top: false,
      child: LayoutBuilder(builder: (context, box) {
        final layout =
            _BarLayout.solve(width: box.maxWidth, needs: needs, grown: grown);
        final widths = layout.widths;
        final tab = widths[selected];
        final capsuleWidth = math.max(
            0.0, math.min(tab - 2 * _Tab.capsuleClear, capsuleMaxWidth));
        var capsuleLeft = (tab - capsuleWidth) / 2;
        for (var i = 0; i < selected; i++) {
          capsuleLeft += widths[i];
        }
        return Padding(
          padding: EdgeInsets.fromLTRB(
              layout.margin, 0, layout.margin, bottomMargin),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: p.shell,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(RvmRadius.xl)),
            ),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              child: Stack(
                children: [
                  AnimatedPositioned(
                    duration: RvmMotion.of(context, RvmMotion.base),
                    curve: RvmMotion.curve,
                    top: capsuleTop,
                    height: capsuleHeight,
                    left: capsuleLeft,
                    width: capsuleWidth,
                    child: DecoratedBox(
                      key: indicatorKey,
                      decoration: ShapeDecoration(
                          color: p.shellSurface2, shape: const StadiumBorder()),
                    ),
                  ),
                  // Every tab as tall as the tallest label needs.
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < n; i++)
                          _sized(
                            last: i == n - 1,
                            width: widths[i],
                            child: _Tab(
                              item: items[i],
                              index: i,
                              count: n,
                              selected: i == selected,
                              labelSize: layout.labelSize,
                              wrap: layout.wrap,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  /// A tab at its [width]; the last one takes what is left, so rounding
  /// never overflows the row.
  static Widget _sized(
          {required bool last, required double width, required Widget child}) =>
      last ? Expanded(child: child) : SizedBox(width: width, child: child);

  /// 11 px grown with the phone's text size, up to [maxLabelTextScale].
  static double _grownLabelSize(BuildContext context) =>
      MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: maxLabelTextScale)
          .scale(labelFontSize);

  /// What each label needs, per pixel of its size, in the open tab's 800
  /// (the wider weight, so a label never needs more room when its tab
  /// opens): on one line, and on two lines broken between words.
  List<_LabelNeed> _labelNeeds(BuildContext context) {
    const size = minLabelFontSize;
    final direction = Directionality.of(context);
    final style = _Tab.labelStyle(size, FontWeight.w800);
    double widthOf(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width / size;
    }

    return [
      for (final item in items)
        () {
          final words = item.label.split(' ');
          final line = widthOf(item.label);
          var twoLines = line;
          for (var k = 1; k < words.length; k++) {
            twoLines = math.min(
                twoLines,
                math.max(widthOf(words.sublist(0, k).join(' ')),
                    widthOf(words.sublist(k).join(' '))));
          }
          return (line: line, twoLines: twoLines);
        }(),
    ];
  }
}

/// What a label needs, per pixel of its size: its width on one line, and
/// the width of its wider line when it takes two, broken between words.
typedef _LabelNeed = ({double line, double twoLines});

/// The bar on a phone of a given width: its side margin, each tab's width,
/// the labels' one size and whether they may take two lines.
class _BarLayout {
  const _BarLayout({
    required this.margin,
    required this.widths,
    required this.labelSize,
    required this.wrap,
  });

  final double margin;
  final List<double> widths;
  final double labelSize;
  final bool wrap;

  /// Between a label and its tab's sides (the focus ring's inset and the
  /// label's gap, both sides), and half a pixel so a word never breaks on
  /// a rounding.
  static const _labelClear = 2 * (_Tab.inset + _Tab.labelGap) + 0.5;

  /// The least side margin the bar floats with; less is none.
  static const _leastMargin = RvmSpacing.xs;

  /// Lays the bar out across [width] for labels that need [needs], at most
  /// [grown] px. In this order: every tab a 48 px target; the labels on
  /// one line before two, as large as they can be up to [grown] (one line
  /// while it keeps them within 10/11 of it, so large text is not shrunk to
  /// keep a line), never below [TeamTabBar.minLabelFontSize]; the 12 px
  /// margins with what room is left. When the phone cannot give every tab
  /// 48 px, the whole width, the tabs equal where the labels allow.
  static _BarLayout solve({
    required double width,
    required List<_LabelNeed> needs,
    required double grown,
  }) {
    final n = needs.length;
    // Never shrunk below 10 px to fit; a phone set to small text keeps its
    // own, smaller size.
    final floor = math.min(TeamTabBar.minLabelFontSize, grown);
    if (width <= 0) {
      // A frame with no room (a window being resized): nothing to share.
      return _BarLayout(
          margin: 0, widths: List.filled(n, 0), labelSize: floor, wrap: true);
    }
    double need(int i, double size, bool wrap) =>
        (wrap ? needs[i].twoLines : needs[i].line) * size + _labelClear;
    List<double> mins(double size, bool wrap, double target) => [
          for (var i = 0; i < n; i++) math.max(target, need(i, size, wrap)),
        ];
    double total(List<double> widths) => widths.fold(0.0, (a, b) => a + b);

    // The largest size in [lo, hi] at which [fits] holds, if any.
    double? largest(double lo, double hi, bool Function(double size) fits) {
      if (hi < lo || !fits(lo)) return null;
      if (fits(hi)) return hi;
      var a = lo, b = hi;
      for (var k = 0; k < 24; k++) {
        final m = (a + b) / 2;
        if (fits(m)) {
          a = m;
        } else {
          b = m;
        }
      }
      return a;
    }

    // Every tab a 48 px target.
    const target = TeamTabBar.minTabWidth;
    final keep =
        math.max(floor, grown * floor / TeamTabBar.labelFontSize); // 10 at x1
    for (final (lo, hi, wrap) in [
      (keep, grown, false),
      (keep, grown, true),
      (floor, keep, false),
      (floor, keep, true),
    ]) {
      final size =
          largest(lo, hi, (s) => total(mins(s, wrap, target)) <= width);
      if (size == null) continue;
      final least = mins(size, wrap, target);
      var margin = ((width - total(least)) / 2)
          .floorToDouble()
          .clamp(0.0, TeamTabBar.sideMargin);
      // A sliver of a margin reads as a slip, not a float: under 4 px the
      // bar takes the whole width.
      if (margin < _leastMargin) margin = 0;
      return _BarLayout(
        margin: margin,
        widths: _share(width - 2 * margin, least),
        labelSize: size,
        wrap: wrap,
      );
    }

    // Too narrow for that: the whole width. The tabs equal, the labels as
    // large as that lets them be (two lines allowed) ...
    final equal = width / n;
    final size = largest(floor, grown, (s) {
      for (var i = 0; i < n; i++) {
        if (need(i, s, true) > equal) return false;
      }
      return true;
    });
    if (size != null) {
      return _BarLayout(
          margin: 0,
          widths: List.filled(n, equal),
          labelSize: size,
          wrap: true);
    }
    // ... else a label whose word is wider than its share keeps it whole
    // at the floor, and the others share the rest equally ...
    var least = mins(floor, true, 0);
    if (total(least) <= width) {
      return _BarLayout(
          margin: 0,
          widths: _share(width, least),
          labelSize: floor,
          wrap: true);
    }
    // ... and narrower than any phone the app is for: below the floor,
    // still no word broken.
    final small =
        largest(1, floor, (s) => total(mins(s, true, 0)) <= width) ?? 1.0;
    least = mins(small, true, 0);
    return _BarLayout(
        margin: 0, widths: _share(width, least), labelSize: small, wrap: true);
  }

  /// [available] shared like CSS flex `1 1 0` with min-content: equal
  /// parts, except that a part is never below its [least]; the parts that
  /// would be take exactly that, and the others share the rest equally.
  static List<double> _share(double available, List<double> least) {
    final n = least.length;
    final widths = List<double>.filled(n, 0);
    final open = [for (var i = 0; i < n; i++) i];
    var left = available;
    while (open.isNotEmpty) {
      final each = left / open.length;
      final tight = [
        for (final i in open)
          if (least[i] > each) i
      ];
      if (tight.isEmpty) {
        for (final i in open) {
          widths[i] = each;
        }
        break;
      }
      for (final i in tight) {
        widths[i] = least[i];
        left -= least[i];
        open.remove(i);
      }
    }
    return widths;
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.item,
    required this.index,
    required this.count,
    required this.selected,
    required this.labelSize,
    required this.wrap,
    required this.onTap,
  });

  final TeamTabItem item;
  final int index;
  final int count;
  final bool selected;

  /// The label's drawn size, the same for every tab (it already holds the
  /// phone's text size).
  final double labelSize;

  /// Whether the label may take two lines, broken between words.
  final bool wrap;
  final VoidCallback onTap;

  /// Between the tab's sides and its focus ring.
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
        final label = Text(
          item.label,
          maxLines: widget.wrap ? 2 : 1,
          softWrap: widget.wrap,
          textAlign: TextAlign.center,
          // The size already holds the phone's text size.
          textScaler: TextScaler.noScaling,
          style: _Tab.labelStyle(
            widget.labelSize,
            FontWeight.lerp(FontWeight.w600, FontWeight.w800, on)!,
          ).copyWith(color: colour),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: TeamTabBar.capsuleHeight,
              child: Center(child: _icon(item, on, colour)),
            ),
            const SizedBox(height: _Tab._iconLabelGap),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _Tab.labelGap),
              // One line at the bar's shared size, which already fits it
              // (the FittedBox only takes a rounding pixel); or up to two,
              // broken between words, when the bar says so.
              child: widget.wrap
                  ? label
                  : FittedBox(fit: BoxFit.scaleDown, child: label),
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

  /// The tab's icon at [on] (0 closed, 1 open): its own icon, its selected
  /// icon, or both crossfading on the way, in step with the colour (no
  /// swap in one frame); one icon at rest.
  static Widget _icon(TeamTabItem item, double on, Color colour) {
    Icon draw(IconData icon, double opacity) => Icon(icon,
        size: TeamTabBar.iconSize,
        color: colour.withValues(alpha: colour.a * opacity));
    if (on <= 0) return draw(item.icon, 1);
    if (on >= 1 || item.icon == item.selectedIcon) {
      return draw(item.selectedIcon, 1);
    }
    return Stack(
      alignment: Alignment.center,
      children: [draw(item.icon, 1 - on), draw(item.selectedIcon, on)],
    );
  }
}
