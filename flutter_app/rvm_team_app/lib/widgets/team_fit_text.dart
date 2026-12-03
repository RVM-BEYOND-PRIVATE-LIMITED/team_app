import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// A label that stays readable at large text sizes in a narrow place (team_app
/// #156 review: at text x3 on a 320 px phone, button labels broke inside
/// words, "Op/en", "Fini/sh/for/m"; info rows "Accou/nt"; the role pill
/// "SALES EX/ECUTIVE"; and segmented tab labels ellipsized to nothing).
///
/// When the text does not fit at the size the user chose, it is drawn
/// smaller, by just enough, but never smaller than its size at 100 % text
/// (the kit's own size): the text scale is given up before anything else.
///
/// - By default the longest WORD must fit, so the text wraps between words
///   and never inside one ("Finish / form", not "Fini / sh / for / m").
/// - With [oneLine] the whole label must fit on its one line (a tab, a
///   chip); past the floor it ellipsizes as before, so it always shows at
///   least the kit-size letters a tab has room for.
///
/// At 100 % text it changes nothing. It answers intrinsic sizes (dialogs and
/// IntrinsicHeight rows measure their children), unlike a LayoutBuilder.
class TeamFitText extends StatelessWidget {
  const TeamFitText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.oneLine = false,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// Fit the whole label on one line instead of its longest word.
  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    final size = DefaultTextStyle.of(context).style.merge(style).fontSize ?? 14;
    return TeamFitBox(
      minScale: TeamFitBox.floorFor(context, size),
      oneLine: oneLine,
      child: Text(
        data,
        style: style,
        textAlign: textAlign,
        maxLines: oneLine ? 1 : maxLines,
        overflow: oneLine ? (overflow ?? TextOverflow.ellipsis) : overflow,
      ),
    );
  }
}

/// The box behind [TeamFitText], for a label made of more than one piece
/// (a segmented tab's label and count): lays [child] out wider and paints
/// it scaled by the factor that makes its longest word ([oneLine]: its
/// whole width) fit, never below [minScale]. A child that fits is left
/// alone. The pieces inside scale together.
class TeamFitBox extends SingleChildRenderObjectWidget {
  const TeamFitBox({
    super.key,
    required this.minScale,
    this.oneLine = false,
    required super.child,
  }) : assert(minScale > 0 && minScale <= 1);

  final double minScale;
  final bool oneLine;

  /// The [minScale] that keeps text of [fontSize] at its 100 % size or
  /// above under the user's text scale.
  static double floorFor(BuildContext context, double fontSize) {
    final grown = MediaQuery.textScalerOf(context).scale(fontSize);
    return grown <= fontSize ? 1 : fontSize / grown;
  }

  @override
  RenderTeamFitBox createRenderObject(BuildContext context) =>
      RenderTeamFitBox(minScale: minScale, oneLine: oneLine);

  @override
  void updateRenderObject(BuildContext context, RenderTeamFitBox renderObject) {
    renderObject
      ..minScale = minScale
      ..oneLine = oneLine;
  }
}

/// The render object of [TeamFitBox].
class RenderTeamFitBox extends RenderProxyBox {
  RenderTeamFitBox({required double minScale, required bool oneLine})
      : _minScale = minScale,
        _oneLine = oneLine;

  double get minScale => _minScale;
  double _minScale;
  set minScale(double value) {
    if (value == _minScale) return;
    _minScale = value;
    markNeedsLayout();
  }

  bool get oneLine => _oneLine;
  bool _oneLine;
  set oneLine(bool value) {
    if (value == _oneLine) return;
    _oneLine = value;
    markNeedsLayout();
  }

  /// The factor the child is painted at (1: as laid out).
  double _scale = 1;

  /// The factor for a box at most [maxWidth] wide.
  double _scaleFor(double maxWidth) {
    final child = this.child;
    if (child == null || _minScale >= 1 || !maxWidth.isFinite) return 1;
    final need = _oneLine
        ? child.getMaxIntrinsicWidth(double.infinity)
        : child.getMinIntrinsicWidth(double.infinity);
    if (need <= maxWidth || need <= 0) return 1;
    return math.max(_minScale, maxWidth / need);
  }

  static BoxConstraints _inner(BoxConstraints c, double s) => BoxConstraints(
        minWidth: c.minWidth / s,
        maxWidth: c.maxWidth / s,
        minHeight: c.minHeight / s,
        maxHeight: c.maxHeight / s,
      );

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      _scale = 1;
      size = constraints.smallest;
      return;
    }
    _scale = _scaleFor(constraints.maxWidth);
    if (_scale == 1) {
      child.layout(constraints, parentUsesSize: true);
      size = child.size;
      return;
    }
    child.layout(_inner(constraints, _scale), parentUsesSize: true);
    size = constraints.constrain(child.size * _scale);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    final s = _scaleFor(constraints.maxWidth);
    if (s == 1) return child.getDryLayout(constraints);
    return constraints
        .constrain(child.getDryLayout(_inner(constraints, s)) * s);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final b = child?.getDistanceToActualBaseline(baseline);
    return b == null ? null : b * _scale;
  }

  @override
  double? computeDryBaseline(
      BoxConstraints constraints, TextBaseline baseline) {
    final child = this.child;
    if (child == null) return null;
    final s = _scaleFor(constraints.maxWidth);
    final b = child.getDryBaseline(
        s == 1 ? constraints : _inner(constraints, s), baseline);
    return b == null ? null : b * s;
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(height) ?? 0) * _minScale;

  @override
  double computeMinIntrinsicHeight(double width) {
    final child = this.child;
    if (child == null) return 0;
    final s = _scaleFor(width);
    return child.getMinIntrinsicHeight(width / s) * s;
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    final child = this.child;
    if (child == null) return 0;
    final s = _scaleFor(width);
    return child.getMaxIntrinsicHeight(width / s) * s;
  }

  Matrix4 get _transform => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_scale == 1) {
      layer = null;
      context.paintChild(child, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer is TransformLayer ? layer! as TransformLayer : null,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    if (_scale == 1) return child.hitTest(result, position: position);
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) transform.multiply(_transform);
  }
}
