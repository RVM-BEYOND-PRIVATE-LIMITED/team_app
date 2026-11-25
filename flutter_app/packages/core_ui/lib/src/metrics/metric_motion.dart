import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

import '../brand_tokens.dart';
import 'first_view.dart';

/// The motion every #157 metric shares (team_app #157; build plan section 8
/// "Motion rules"): a count, a ring or a bar moves from where it stands to
/// [target] over [duration] on the kit easing (README "Motion",
/// `cubic-bezier(.2,.8,.2,1)`).
///
/// - It plays once on first view: from zero, when its [RvmFirstView] (or,
///   with none, its first mount) says it is seen.
/// - It plays again only when [target] changes, from the value it shows at
///   that moment, so a change in the middle of a move carries on smoothly.
/// - A rebuild with the same [target] plays nothing: the animation starts in
///   [didChangeDependencies] and [didUpdateWidget], never in `build`.
/// - Under reduce motion ([RvmMotion.reduced]) it shows [target] at once,
///   seen or not, and a move already running jumps to its end.
/// - Its first move waits while [TickerMode] is off (a tab kept alive out
///   of view) and plays when the tab shows. (A move that starts while the
///   tab shows and is hidden part way ends while hidden: a ticker's clock
///   runs on while it is muted.)
///
/// Not exported: RvmCountUpText, RvmProgressRing and RvmProgressBar use it.
abstract class RvmMetricMotionState<T extends StatefulWidget> extends State<T>
    with SingleTickerProviderStateMixin<T> {
  /// The value the widget asks for now.
  double get target;

  /// How long one move takes.
  Duration get duration;

  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  double _from = 0;
  double _to = 0;
  bool _started = false;

  /// The value to draw this frame.
  double get current => _started
      ? lerpDouble(_from, _to, _curve.value)!
      : _from; // before its first view: the start (zero)

  /// Where the current move started and where it ends.
  double get from => _from;
  double get to => _to;

  /// Whether a move is running.
  bool get moving => _controller.isAnimating;

  /// Ticks while a move runs: build the moving part in an AnimatedBuilder
  /// on it, so a frame of the move rebuilds only that part.
  Listenable get animation => _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: duration);
    _curve = CurvedAnimation(parent: _controller, curve: RvmMotion.curve);
    _to = target;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = RvmMotion.reduced(context);
    final seen = RvmFirstView.seenOf(context);
    // A ticker's clock runs while its TickerMode is off (it only stops
    // calling back), so a move started in a hidden tab would be over when
    // the tab shows. The first move waits for the tab instead.
    final ticking = TickerMode.of(context);
    if (!_started && (reduced || (seen && ticking))) {
      _started = true;
      _play(reduced);
    } else if (_started && reduced && _controller.isAnimating) {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = duration;
    final next = target;
    if (next == _to) return;
    if (!_started) {
      // Not seen yet: it will move from zero to the new value when it is.
      _to = next;
      return;
    }
    _from = current;
    _to = next;
    _play(RvmMotion.reduced(context));
  }

  void _play(bool reduced) {
    if (reduced || _from == _to) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }
}
