import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'team_kit.dart';

/// The rvm-ds@1 loading look (team_app #156; build plan section 3 and step
/// 10): grey skeleton blocks, never a spinner on a blank screen (README
/// "Motion": "Loading is always grey skeleton blocks").
///
/// - [TeamSkeleton]: one block. `.line` is the kit's `.sk` (16 high, radius
///   8), `.card` its `.sk.big` (88 high, radius 18, components.html), `.box`
///   and `.circle` an icon box or an avatar.
/// - [TeamSkeletonList]: a card of list rows (components.html `list`
///   rows-in-card), for a screen that is a list.
/// - [TeamSkeletonCards]: a stack of card blocks, for a screen of cards.
/// - [TeamShimmer]: one gentle highlight that sweeps across every block
///   under it, all in step. The list, the cards and `AppLoading` put one up
///   themselves; a screen that lays out its own blocks wraps them in one.
///
/// The blocks are surface-2 (`.sk{background:var(--color-surface-2)}`); the
/// sweep lightens them to one step lighter than surface-2: surface in light
/// mode, border in dark (the kit has no shimmer colour; both are palette
/// roles, so no colour is hard-coded, README rule 4).

/// One sweep of the highlight across a skeleton, then a short rest.
///
/// The kit's motion tokens (120 / 200 / 320 ms) time a change from one state
/// to the next; a skeleton has no end state, so its loop is its own: the
/// band crosses in 1200 ms on a sine ease in and out (an even, unhurried
/// glide; the kit's ease-out curve would rush in and crawl out), then rests
/// 400 ms off the blocks.
const Duration _period = Duration(milliseconds: 1600);

/// The part of [_period] the band moves in.
const double _sweepEnd = 0.75;

/// Puts one shimmer over the [TeamSkeleton] blocks below it.
///
/// Every block paints the same band in the shimmer's own coordinates, so the
/// highlight crosses the whole skeleton as one, wherever the blocks are
/// (inside cards, rows or lists), and the cards and rows around them keep
/// their own colours.
///
/// The band stands still under reduce motion (RvmMotion.reduced: the
/// blocks are plain grey) and while the subtree's [TickerMode] is off (a tab
/// kept alive out of view), so a hidden skeleton costs no frames.
class TeamShimmer extends StatefulWidget {
  const TeamShimmer({super.key, required this.child});

  final Widget child;

  /// One loop of the shimmer: the sweep and its rest.
  static const Duration period = _period;

  @override
  State<TeamShimmer> createState() => _TeamShimmerState();
}

class _TeamShimmerState extends State<TeamShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: _period);
  late final Animation<double> _sweep = CurvedAnimation(
    parent: _loop,
    curve: const Interval(0, _sweepEnd, curve: Curves.easeInOutSine),
  );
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
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  RenderBox? _area() {
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  @override
  Widget build(BuildContext context) => _ShimmerScope(
        sweep: _still ? null : _sweep,
        area: _area,
        // The blocks repaint every frame of the sweep; keep that inside.
        child: RepaintBoundary(child: widget.child),
      );
}

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({
    required this.sweep,
    required this.area,
    required super.child,
  });

  /// Where the band is, 0 (off the left edge) to 1 (off the right); null
  /// when it stands still.
  final Animation<double>? sweep;

  /// The shimmer's own box: the band is laid across it.
  final RenderBox? Function() area;

  @override
  bool updateShouldNotify(_ShimmerScope oldWidget) =>
      oldWidget.sweep != sweep || oldWidget.area != area;
}

/// One grey skeleton block (components.html `.sk`, `.sk.big`). Under a
/// [TeamShimmer] it carries the sweep; alone it is plain grey.
///
/// A block sizes itself: a [TeamSkeleton.line] or [TeamSkeleton.card] takes
/// its share of the width it is given (300 px, the kit's own sample width,
/// where the width is unbounded), the rest a fixed size. It answers
/// intrinsic sizes, so it can sit in any row, dialog or list, and has no
/// semantics of its own (the loading state names itself).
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

  /// A fixed width, or null to take [widthFactor] of the width given.
  final double? width;
  final double widthFactor;
  final double height;
  final double radius;

  /// The block's colour (`.sk{background:var(--color-surface-2)}`).
  static Color baseOf(RvmPalette p) => p.surface2;

  /// The sweep's colour: one step lighter than surface-2 in either theme.
  static Color highlightOf(RvmPalette p) => p.isDark ? p.border : p.surface;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scope = context.dependOnInheritedWidgetOfExactType<_ShimmerScope>();
    return _SkeletonBlock(
      width: width,
      widthFactor: widthFactor,
      height: height,
      radius: radius,
      base: baseOf(p),
      highlight: highlightOf(p),
      sweep: scope?.sweep,
      area: scope?.area,
    );
  }
}

class _SkeletonBlock extends LeafRenderObjectWidget {
  const _SkeletonBlock({
    required this.width,
    required this.widthFactor,
    required this.height,
    required this.radius,
    required this.base,
    required this.highlight,
    required this.sweep,
    required this.area,
  });

  final double? width;
  final double widthFactor;
  final double height;
  final double radius;
  final Color base;
  final Color highlight;
  final Animation<double>? sweep;
  final RenderBox? Function()? area;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSkeleton()
    ..width = width
    ..widthFactor = widthFactor
    ..height = height
    ..radius = radius
    ..base = base
    ..highlight = highlight
    ..sweep = sweep
    ..area = area;

  @override
  void updateRenderObject(BuildContext context, _RenderSkeleton renderObject) {
    renderObject
      ..width = width
      ..widthFactor = widthFactor
      ..height = height
      ..radius = radius
      ..base = base
      ..highlight = highlight
      ..sweep = sweep
      ..area = area;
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

  Color _base = Colors.transparent;
  set base(Color v) {
    if (v == _base) return;
    _base = v;
    markNeedsPaint();
  }

  Color _highlight = Colors.transparent;
  set highlight(Color v) {
    if (v == _highlight) return;
    _highlight = v;
    markNeedsPaint();
  }

  Animation<double>? _sweep;
  set sweep(Animation<double>? v) {
    if (v == _sweep) return;
    if (attached) _sweep?.removeListener(markNeedsPaint);
    _sweep = v;
    if (attached) _sweep?.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  RenderBox? Function()? area;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _sweep?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _sweep?.removeListener(markNeedsPaint);
    super.detach();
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
    final rrect = RRect.fromRectAndRadius(offset & size,
        Radius.circular(math.min(_radius, size.shortestSide / 2)));
    final paint = Paint()..color = _base;
    final sweep = _sweep;
    final area = this.area?.call();
    if (sweep != null && area != null) {
      // The band is laid across the shimmer's box: where that box starts in
      // this paint's coordinates.
      final origin = localToGlobal(Offset.zero, ancestor: area);
      paint.shader = LinearGradient(
        // A slight tilt, so the light reads as a sweep, not a wipe.
        begin: const Alignment(-1, -0.25),
        end: const Alignment(1, 0.25),
        colors: [_base, _highlight, _base],
        stops: const [0.35, 0.5, 0.65],
        transform: _Slide(sweep.value),
      ).createShader((offset - origin) & area.size);
    }
    context.canvas.drawRRect(rrect, paint);
  }
}

/// Moves the band from off the left edge (0) to off the right (1).
class _Slide extends GradientTransform {
  const _Slide(this.t);

  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues((2 * t - 1) * bounds.width, 0, 0);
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
      child: TeamShimmer(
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
  Widget build(BuildContext context) => TeamShimmer(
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
