import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../brand_tokens.dart';
import '../money_format.dart';
import 'metric_motion.dart';

/// How an [RvmCountUpText] writes its number, at rest and while it moves.
///
/// [format] gets the value to show this frame and the value it is moving
/// to, so a format can keep the text one shape through the whole move (the
/// money format hides the paise while it moves to an amount that has none).
@immutable
class RvmCountFormat {
  /// A whole number: `18`. A value between two whole numbers rounds.
  const RvmCountFormat.integer()
      : _kind = _Kind.integer,
        decimals = 0,
        _custom = null;

  /// A number with [decimals] places: `4.5`.
  const RvmCountFormat.decimal(this.decimals)
      : _kind = _Kind.decimal,
        _custom = null;

  /// A percentage of 0 to 100 (not a fraction of 1), with [decimals]
  /// places: `82%`, `82.5%`. The HOD KPIs and the quiz accuracy come from
  /// the server as 0 to 100 already.
  const RvmCountFormat.percent({this.decimals = 0})
      : _kind = _Kind.percent,
        _custom = null;

  /// An amount in whole paise, as [RvmMoney.fromPaise] writes it:
  /// `₹12,34,567`. While it moves it counts in whole rupees when the end
  /// amount has no paise, so the `.NN` never flickers on and off.
  const RvmCountFormat.paise()
      : _kind = _Kind.paise,
        decimals = 0,
        _custom = null;

  /// Any other text: [format] gets the value this frame and the end value.
  const RvmCountFormat.custom(String Function(num value, num target) format)
      : _kind = _Kind.custom,
        decimals = 0,
        _custom = format;

  final _Kind _kind;

  /// Decimal places, for [RvmCountFormat.decimal] and
  /// [RvmCountFormat.percent].
  final int decimals;
  final String Function(num value, num target)? _custom;

  /// The text for [value] on the way to [target].
  String format(num value, num target) => switch (_kind) {
        _Kind.integer => '${value.round()}',
        _Kind.decimal => value.toStringAsFixed(decimals),
        _Kind.percent => '${value.toStringAsFixed(decimals)}%',
        _Kind.paise => RvmMoney.fromPaise(target.round() % 100 == 0
            ? (value / 100).round() * 100
            : value.round()),
        _Kind.custom => _custom!(value, target),
      };

  @override
  bool operator ==(Object other) =>
      other is RvmCountFormat &&
      other._kind == _kind &&
      other.decimals == decimals &&
      other._custom == _custom;

  @override
  int get hashCode => Object.hash(_kind, decimals, _custom);
}

enum _Kind { integer, decimal, percent, paise, custom }

/// A number that counts up (team_app #157, "Metric tile"): from zero to
/// [value] over 600 ms on its first view, and from the number it shows to
/// the new one when [value] changes; never on a rebuild with the same
/// value. Under reduce motion it shows [value] at once. It waits for its
/// RvmFirstView, if it has one (see there), and while [TickerMode] is off.
///
/// The digits are JetBrains Mono (README: "numbers that must line up") with
/// tabular figures, so they do not jitter as they change, and the box keeps
/// the width of the widest end of the move (the start or the end), so the
/// words around it do not jump either.
///
/// It is one line. When the room it is given is too narrow (a small phone
/// at a large text size) the number scales down to fit instead of wrapping
/// or overflowing.
///
/// Screen readers hear the end value ("82.5%"), never a frame of the move;
/// [semanticsLabel] goes in front of it ("Present, 18").
class RvmCountUpText extends StatefulWidget {
  const RvmCountUpText(
    this.value, {
    super.key,
    this.format = const RvmCountFormat.integer(),
    this.style,
    this.duration = defaultDuration,
    this.alignment = AlignmentDirectional.centerStart,
    this.semanticsLabel,
  });

  final num value;
  final RvmCountFormat format;

  /// Merged over [defaultStyle] (and the ambient text style).
  final TextStyle? style;
  final Duration duration;

  /// Where the number sits in its box: the start by default, like the
  /// kit's stats; the end for a column of numbers.
  final AlignmentGeometry alignment;
  final String? semanticsLabel;

  /// #157: "counts up over 600 ms".
  static const defaultDuration = Duration(milliseconds: 600);

  /// The number: JetBrains Mono 700 with tabular figures, at the kit's stat
  /// size (`.stat b`, 30/34).
  static final TextStyle defaultStyle = RvmType.stat.copyWith(
    fontFamily: RvmType.monoFamily,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  State<RvmCountUpText> createState() => _RvmCountUpTextState();
}

class _RvmCountUpTextState extends RvmMetricMotionState<RvmCountUpText> {
  @override
  double get target => widget.value.toDouble();

  @override
  Duration get duration => widget.duration;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context)
        .style
        .merge(RvmCountUpText.defaultStyle)
        .merge(widget.style);
    final end = widget.format.format(widget.value, widget.value);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double width(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    return Semantics(
      container: true,
      label: widget.semanticsLabel == null
          ? end
          : '${widget.semanticsLabel}, $end',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            // At rest the end text itself, so the number is exactly the
            // format of the value (no rounding of the move left over).
            final text = !moving && current == target
                ? end
                : widget.format.format(current, widget.value);
            final room = math.max(
              width(widget.format.format(from, widget.value)),
              width(end),
            );
            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: widget.alignment,
              child: SizedBox(
                width: math.max(room, width(text)).ceilToDouble(),
                child: Align(
                  alignment: widget.alignment,
                  child: Text(
                    text,
                    style: style,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
