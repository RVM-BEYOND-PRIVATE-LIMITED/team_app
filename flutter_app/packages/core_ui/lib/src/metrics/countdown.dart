import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A one-second ticker for countdowns and running clocks (team_app #157,
/// "Countdown chip"): it rebuilds [builder] when the shown second changes,
/// and at no other time.
///
/// - [RvmCountdown.new] counts down to [until]: the builder gets the time
///   left, rounded up to the whole second (3:00 at the start, 0:00 exactly
///   when it ends, never below zero), and [onDone] runs once at zero.
/// - [RvmCountdown.elapsed] counts up from [since]: the builder gets the
///   whole seconds gone (a form open for 10:00).
///
/// The time comes from [now] (the phone clock by default; a caller with a
/// server-synced clock passes it), so a phone that slept or a screen that
/// came back shows the right time at once instead of having counted ticks.
/// It wakes on the second boundary of the time it shows, so the digits
/// change on time and it costs one timer callback a second. While its
/// [TickerMode] is off (a tab kept alive out of view) it stops and catches
/// up when it shows again.
///
/// It is not an animation: the digits change in one step, so reduce motion
/// changes nothing here.
class RvmCountdown extends StatefulWidget {
  /// Counts down to [until].
  const RvmCountdown({
    super.key,
    required DateTime this.until,
    required this.builder,
    this.now = DateTime.now,
    this.onDone,
  }) : since = null;

  /// Counts up from [since].
  const RvmCountdown.elapsed({
    super.key,
    required DateTime this.since,
    required this.builder,
    this.now = DateTime.now,
  })  : until = null,
        onDone = null;

  final DateTime? until;
  final DateTime? since;

  /// The time left (or gone), in whole seconds.
  final Widget Function(BuildContext context, Duration time) builder;
  final DateTime Function() now;
  final VoidCallback? onDone;

  /// A clock for [time]: `m:ss` under an hour (`28:30`, `0:09`), `h:mm:ss`
  /// from an hour (`1:02:03`).
  static String clock(Duration time) {
    final t = time.isNegative ? Duration.zero : time;
    final h = t.inHours;
    final m = t.inMinutes.remainder(60);
    final s = t.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
  }

  @override
  State<RvmCountdown> createState() => _RvmCountdownState();
}

class _RvmCountdownState extends State<RvmCountdown> {
  Timer? _timer;
  ValueListenable<bool>? _tickerMode;
  bool _doneCalled = false;

  bool get _countsDown => widget.until != null;

  /// What the builder shows now, and how long until it changes.
  (Duration shown, Duration? next) _read() {
    final now = widget.now();
    if (_countsDown) {
      final left = widget.until!.difference(now);
      if (left <= Duration.zero) return (Duration.zero, null);
      // Rounded up: 2.4 s left shows 0:03 until 2.0 s.
      final ms = left.inMilliseconds;
      final whole = (ms + 999) ~/ 1000;
      final toNext = ms - (whole - 1) * 1000;
      return (Duration(seconds: whole), Duration(milliseconds: toNext));
    }
    final gone = now.difference(widget.since!);
    if (gone.isNegative) {
      return (Duration.zero, Duration(milliseconds: -gone.inMilliseconds));
    }
    final ms = gone.inMilliseconds;
    return (
      Duration(seconds: ms ~/ 1000),
      Duration(milliseconds: 1000 - ms % 1000)
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mode = TickerMode.getNotifier(context);
    if (!identical(mode, _tickerMode)) {
      _tickerMode?.removeListener(_modeChanged);
      _tickerMode = mode..addListener(_modeChanged);
    }
    _arm();
  }

  @override
  void didUpdateWidget(RvmCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.until != widget.until || oldWidget.since != widget.since) {
      _doneCalled = false;
      _arm();
    }
  }

  void _modeChanged() {
    if (!mounted) return;
    setState(() {}); // catch up at once when it shows again
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    _timer = null;
    if (_tickerMode?.value == false) return;
    final (_, next) = _read();
    if (next == null) {
      _finish();
      return;
    }
    _timer = Timer(next, () {
      if (!mounted) return;
      setState(() {});
      _arm();
    });
  }

  void _finish() {
    if (_doneCalled || widget.onDone == null) return;
    _doneCalled = true;
    // Never during a build: after this frame.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDone?.call();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tickerMode?.removeListener(_modeChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _read().$1);
}
