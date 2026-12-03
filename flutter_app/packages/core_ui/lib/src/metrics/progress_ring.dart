import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../rvm_palette.dart';
import 'metric_motion.dart';
import 'metric_state.dart';

/// A progress ring (team_app #157): a round track with an arc from the top,
/// clockwise, to [value] (0 to 1). The arc sweeps from empty to [value]
/// over 700 ms on its first view, and from where it stands to the new value
/// when [value] changes; never on a rebuild with the same value. Under
/// reduce motion it shows [value] at once. It waits for its RvmFirstView,
/// if it has one, and while [TickerMode] is off.
///
/// Its colours follow [state] (RvmMetricColors): grey for information, the
/// yellow track with a dark arc for good news, a dark arc in a yellow
/// outline for a warning, crimson on its tint for bad.
///
/// [child] sits in the middle (an RvmCountUpText, for example) and scales
/// down to fit inside the ring at a large text size. The ring is
/// [semanticsLabel] for screen readers, with the value as a percentage.
class RvmProgressRing extends StatefulWidget {
  const RvmProgressRing({
    super.key,
    required this.value,
    this.state = RvmMetricState.info,
    this.size = 72,
    this.strokeWidth = 8,
    this.duration = defaultDuration,
    this.semanticsLabel,
    this.child,
  });

  /// 0 to 1; values outside are clamped.
  final double value;
  final RvmMetricState state;
  final double size;
  final double strokeWidth;
  final Duration duration;
  final String? semanticsLabel;
  final Widget? child;

  /// #157: "sweeps to the value over 700 ms".
  static const defaultDuration = Duration(milliseconds: 700);

  @override
  State<RvmProgressRing> createState() => _RvmProgressRingState();
}

class _RvmProgressRingState extends RvmMetricMotionState<RvmProgressRing> {
  @override
  double get target => widget.value.clamp(0.0, 1.0).toDouble();

  @override
  Duration get duration => widget.duration;

  @override
  Widget build(BuildContext context) {
    final colors = RvmMetricColors.of(widget.state, context.palette);
    final inset = widget.strokeWidth + 4;
    final child = widget.child;
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      value: '${(target * 100).round()}%',
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _RingPainter(
            animation: animation,
            value: () => current,
            colors: colors,
            strokeWidth: widget.strokeWidth,
          ),
          child: child == null
              ? null
              : Padding(
                  padding: EdgeInsets.all(inset),
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: child),
                  ),
                ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required Listenable animation,
    required this.value,
    required this.colors,
    required this.strokeWidth,
  }) : super(repaint: animation);

  /// Read at paint time, so a frame of the sweep repaints without a build.
  final double Function() value;
  final RvmMetricColors colors;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;
    final ring = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = colors.track,
    );
    final v = value().clamp(0.0, 1.0);
    if (v > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2,
        2 * math.pi * v,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          // Round ends, except a full ring, which closes on itself.
          ..strokeCap = v >= 1 ? StrokeCap.butt : StrokeCap.round
          ..color = colors.fill,
      );
    }
    // The warning's yellow edges go over the arc, so they show all round.
    final outline = colors.outline;
    if (outline != null) {
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = RvmMetricColors.outlineWidth
        ..color = outline;
      const w = RvmMetricColors.outlineWidth;
      canvas.drawCircle(center, radius + strokeWidth / 2 - w / 2, edge);
      canvas.drawCircle(center, radius - strokeWidth / 2 + w / 2, edge);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.colors.track != colors.track ||
      old.colors.fill != colors.fill ||
      old.colors.outline != colors.outline ||
      old.strokeWidth != strokeWidth ||
      old.value() != value();
}
