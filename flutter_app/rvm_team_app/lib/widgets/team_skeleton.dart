import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'team_kit.dart';

/// The rvm-ds@1 loading look (team_app #156; build plan section 3 and step
/// 10): grey skeleton blocks, never a spinner on a blank screen (README
/// "Motion": "Loading is always grey skeleton blocks"; the kit's loading
/// state caption: "grey blocks pulse while data arrives. No spinner.").
///
/// - [TeamSkeleton]: one block. `.line` is the kit's `.sk` (16 high, radius
///   8), `.card` its `.sk.big` (88 high, radius 18, components.html), `.box`
///   and `.circle` an icon box or an avatar.
/// - [TeamSkeletonList]: a card of list rows (components.html `list`
///   rows-in-card), for a screen that is a list.
/// - [TeamSkeletonCards]: a stack of card blocks, for a screen of cards.
/// - [TeamSkeletonPulse]: one gentle pulse: every block under it fades
///   together and back. The list, the cards and `AppLoading` put one up
///   themselves; a screen that lays out its own blocks wraps them in one.
///
/// The blocks are surface-2 (`.sk{background:var(--color-surface-2)}`) and
/// only their opacity moves, so the pulse brings in no colour of its own
/// (the kit has none for it; README rule 4).

/// One breath of the pulse: the blocks fade from full to [_dim] and back.
///
/// The kit's motion tokens (120 / 200 / 320 ms) time a change from one state
/// to the next; a skeleton has no end state, so its loop is its own: 800 ms
/// down and 800 ms back up on a sine ease in and out, which slows to a stop
/// at either end and turns without a jolt (the kit's ease-out curve would
/// snap away from full grey and creep back). There is no rest between
/// breaths: the blocks are always moving, gently, while the data loads.
const Duration _period = Duration(milliseconds: 1600);

/// How far the blocks fade at the bottom of a breath: about half way, so
/// they stay plainly grey blocks (the kit draws them at full surface-2).
const double _dim = 0.55;

/// Puts one pulse over the [TeamSkeleton] blocks below it.
///
/// Every block under it fades with the one shared animation, so the whole
/// skeleton breathes as one, wherever the blocks are (inside cards, rows or
/// lists); the cards, rows and borders around them keep their own colours.
/// Each block fades in its own composited layer (a [FadeTransition]): a
/// frame of the pulse changes the layers' opacity and repaints nothing, and
/// a frame that would not change it (the 8-bit alpha is the same) changes
/// nothing at all.
///
/// The blocks stand still at full grey under reduce motion
/// (RvmMotion.reduced) and while the subtree's [TickerMode] is off (a tab
/// kept alive out of view), so a hidden skeleton costs no frames.
class TeamSkeletonPulse extends StatefulWidget {
  const TeamSkeletonPulse({super.key, required this.child});

  final Widget child;

  /// One breath of the pulse: down and back up.
  static const Duration period = _period;

  /// The blocks' opacity at the bottom of a breath.
  static const double dim = _dim;

  @override
  State<TeamSkeletonPulse> createState() => _TeamSkeletonPulseState();
}

class _TeamSkeletonPulseState extends State<TeamSkeletonPulse>
    with SingleTickerProviderStateMixin {
  // Half a breath one way; repeat(reverse) brings it back.
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: _period ~/ 2);
  late final Animation<double> _opacity = Tween<double>(begin: 1, end: _dim)
      .chain(CurveTween(curve: Curves.easeInOutSine))
      .animate(_loop);
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = RvmMotion.reduced(context);
    if (_still) {
      _loop
        ..stop()
        ..value = 0;
    } else if (!_loop.isAnimating) {
      _loop.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _PulseScope(
        opacity: _still ? null : _opacity,
        child: widget.child,
      );
}

class _PulseScope extends InheritedWidget {
  const _PulseScope({required this.opacity, required super.child});

  /// The blocks' opacity, 1 (full grey) down to [_dim]; null when they
  /// stand still.
  final Animation<double>? opacity;

  @override
  bool updateShouldNotify(_PulseScope oldWidget) =>
      oldWidget.opacity != opacity;
}

/// One grey skeleton block (components.html `.sk`, `.sk.big`). Under a
/// [TeamSkeletonPulse] it fades with the pulse; alone it is plain grey.
///
/// A block sizes itself: a [TeamSkeleton.line] or [TeamSkeleton.card] takes
/// its share of the width it is given (300 px, the kit's own sample width,
/// where the width is unbounded), the rest a fixed size. A block answers
/// intrinsic sizes, so a block can sit in any row, dialog or list, and has
/// no semantics of its own (the loading state names itself). `AppLoading`
/// and the centred states do not answer intrinsic sizes: see their docs.
class TeamSkeleton extends StatelessWidget {
  /// A line of text (`.sk`: 16 high, radius 8), [widthFactor] of the width.
  const TeamSkeleton.line({super.key, this.widthFactor = 1, this.height = 16})
      : width = null,
        radius = RvmRadius.sm;

  /// A card (`.sk.big`: 88 high, radius 18), the full width.
  const TeamSkeleton.card({super.key, this.height = 88})
      : width = null,
        widthFactor = 1,
        radius = RvmRadius.card;

  /// An icon box (components.html `.row .ic`: 40 square, radius 12).
  const TeamSkeleton.box({super.key, double size = 40})
      : width = size,
        height = size,
        widthFactor = 1,
        radius = RvmRadius.md;

  /// An avatar (`.avatar`: a circle, 48 by default).
  const TeamSkeleton.circle({super.key, double size = 48})
      : width = size,
        height = size,
        widthFactor = 1,
        radius = RvmRadius.full;

  /// A pill (`radius.full`): a kit button, [RvmSize.controlLg] high and the
  /// full width by default, or a status pill with a [width].
  const TeamSkeleton.pill(
      {super.key, this.width, this.height = RvmSize.controlLg})
      : widthFactor = 1,
        radius = RvmRadius.full;

  /// A fixed width, or null to take [widthFactor] of the width given.
  final double? width;
  final double widthFactor;
  final double height;
  final double radius;

  /// The block's colour (`.sk{background:var(--color-surface-2)}`), in
  /// either theme; the pulse only fades it.
  static Color baseOf(RvmPalette p) => p.surface2;

  @override
  Widget build(BuildContext context) {
    final block = _SkeletonBlock(
      width: width,
      widthFactor: widthFactor,
      height: height,
      radius: radius,
      color: baseOf(context.palette),
    );
    final opacity =
        context.dependOnInheritedWidgetOfExactType<_PulseScope>()?.opacity;
    return opacity == null
        ? block
        : FadeTransition(opacity: opacity, child: block);
  }
}

class _SkeletonBlock extends LeafRenderObjectWidget {
  const _SkeletonBlock({
    required this.width,
    required this.widthFactor,
    required this.height,
    required this.radius,
    required this.color,
  });

  final double? width;
  final double widthFactor;
  final double height;
  final double radius;
  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSkeleton()
    ..width = width
    ..widthFactor = widthFactor
    ..height = height
    ..radius = radius
    ..color = color;

  @override
  void updateRenderObject(BuildContext context, _RenderSkeleton renderObject) {
    renderObject
      ..width = width
      ..widthFactor = widthFactor
      ..height = height
      ..radius = radius
      ..color = color;
  }
}

class _RenderSkeleton extends RenderBox {
  /// The kit's own sample width (components.html `state` loading, 300 px),
  /// for a line or card where the width is unbounded.
  static const double _nominalWidth = 300;

  double? _width;
  set width(double? v) {
    if (v == _width) return;
    _width = v;
    markNeedsLayout();
  }

  double _widthFactor = 1;
  set widthFactor(double v) {
    if (v == _widthFactor) return;
    _widthFactor = v;
    markNeedsLayout();
  }

  double _height = 16;
  set height(double v) {
    if (v == _height) return;
    _height = v;
    markNeedsLayout();
  }

  double _radius = 8;
  set radius(double v) {
    if (v == _radius) return;
    _radius = v;
    markNeedsPaint();
  }

  Color _color = Colors.transparent;
  set color(Color v) {
    if (v == _color) return;
    _color = v;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  double get _naturalWidth => _width ?? _nominalWidth * _widthFactor;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = _width ??
        (constraints.hasBoundedWidth
            ? constraints.maxWidth * _widthFactor
            : _naturalWidth);
    return constraints.constrain(Size(w, _height));
  }

  @override
  double computeMinIntrinsicWidth(double height) => _naturalWidth;

  @override
  double computeMaxIntrinsicWidth(double height) => _naturalWidth;

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(offset & size,
          Radius.circular(math.min(_radius, size.shortestSide / 2))),
      Paint()..color = _color,
    );
  }
}

/// A card of list rows (components.html `list` rows-in-card: `.card.tight`,
/// rows at least 56 high with a 40 px icon box, a title and a muted line,
/// 1 px border between rows), for a list screen while it loads.
class TeamSkeletonList extends StatelessWidget {
  const TeamSkeletonList({super.key, this.rows = 4, this.icon = true});

  /// How many rows.
  final int rows;

  /// Whether each row starts with an icon box.
  final bool icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      tight: true,
      child: TeamSkeletonPulse(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows; i++)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: i == rows - 1
                      ? null
                      : Border(bottom: BorderSide(color: p.border)),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
                    child: Row(
                      children: [
                        if (icon) ...[
                          const TeamSkeleton.box(),
                          const SizedBox(width: RvmSpacing.s3),
                        ],
                        // Titles of different lengths, so the rows do not
                        // read as one grid.
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TeamSkeleton.line(
                                  widthFactor: i.isEven ? 0.6 : 0.45),
                              const SizedBox(height: RvmSpacing.sm),
                              const TeamSkeleton.line(
                                  widthFactor: 0.35, height: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A stack of card blocks (components.html `.sk.big`, 16 apart like the
/// cards of a screen body), for a screen of cards while it loads.
class TeamSkeletonCards extends StatelessWidget {
  const TeamSkeletonCards({super.key, this.cards = 2, this.height = 88});

  final int cards;
  final double height;

  @override
  Widget build(BuildContext context) => TeamSkeletonPulse(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards; i++) ...[
              if (i > 0) const SizedBox(height: RvmSpacing.md),
              TeamSkeleton.card(height: height),
            ],
          ],
        ),
      );
}
