import 'package:flutter/widgets.dart';

import '../brand_tokens.dart';
import '../rvm_palette.dart';
import 'metric_motion.dart';
import 'metric_state.dart';

/// A progress bar (team_app #157, "fills on view"): a rounded track, filled
/// from the start edge to [value] (0 to 1). It fills from empty over
/// [duration] on its first view and from where it stands when [value]
/// changes; never on a rebuild with the same value. Under reduce motion it
/// shows [value] at once. It waits for its RvmFirstView, if it has one, and
/// while [TickerMode] is off.
///
/// Its colours follow [state] (RvmMetricColors), like the ring's. It fills
/// the width it is given; [semanticsLabel] names it for screen readers,
/// with the value as a percentage.
class RvmProgressBar extends StatefulWidget {
  const RvmProgressBar({
    super.key,
    required this.value,
    this.state = RvmMetricState.info,
    this.height = 8,
    this.duration = defaultDuration,
    this.semanticsLabel,
  });

  /// 0 to 1; values outside are clamped.
  final double value;
  final RvmMetricState state;
  final double height;
  final Duration duration;
  final String? semanticsLabel;

  /// #157 gives the bar no time of its own; it takes the count-up's 600 ms,
  /// so a bar and the number beside it arrive together.
  static const defaultDuration = Duration(milliseconds: 600);

  @override
  State<RvmProgressBar> createState() => _RvmProgressBarState();
}

class _RvmProgressBarState extends RvmMetricMotionState<RvmProgressBar> {
  @override
  double get target => widget.value.clamp(0.0, 1.0).toDouble();

  @override
  Duration get duration => widget.duration;

  @override
  Widget build(BuildContext context) {
    final colors = RvmMetricColors.of(widget.state, context.palette);
    final radius = BorderRadius.circular(RvmRadius.full);
    final outline = colors.outline;
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      value: '${(target * 100).round()}%',
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        // The warning's yellow edge sits over the fill, so it shows all
        // round the bar.
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: outline == null
                ? null
                : Border.all(
                    color: outline, width: RvmMetricColors.outlineWidth),
          ),
          child: DecoratedBox(
            decoration:
                BoxDecoration(color: colors.track, borderRadius: radius),
            child: ClipRRect(
              borderRadius: radius,
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) => FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: current.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.fill,
                      borderRadius: radius,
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
