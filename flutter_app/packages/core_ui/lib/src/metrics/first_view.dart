import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// "On first view" for the #157 metric components (team_app #157: "animate
/// only on first appearance and on value change").
///
/// A metric under an [RvmFirstView] holds its start state (a zero, an empty
/// ring or bar) until enough of the [RvmFirstView] has scrolled into view,
/// then plays once. Without an [RvmFirstView] above it, a metric plays on
/// its first mount. Either way a value that changes later plays from the
/// old value, and a rebuild with the same value plays nothing.
///
/// It needs no visibility package: it watches the [ScrollPosition] of every
/// [Scrollable] around it and checks its own box against each viewport
/// after its first layout, after each layout and paint of its subtree, and
/// on every scroll, until it has been seen once. [fraction] is how much of
/// it must show: that share of its own area, or of the viewport's when it
/// is larger than the viewport. With no [Scrollable] around it, it counts
/// as seen after its first frame.
///
/// A tab kept alive out of view (an `IndexedStack` with [TickerMode] off)
/// can count as seen while it is hidden; the metrics animate with tickers,
/// which do not run while [TickerMode] is off, so they still start when the
/// tab is shown.
class RvmFirstView extends StatefulWidget {
  const RvmFirstView({super.key, required this.child, this.fraction = 0.5})
      : assert(fraction > 0 && fraction <= 1);

  final Widget child;

  /// The share that must be in view, 0 to 1.
  final double fraction;

  /// Whether the [RvmFirstView] above [context] has been seen; true when
  /// there is none. Registers [context] for the change.
  static bool seenOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_FirstViewScope>()
          ?.notifier
          ?.value ??
      true;

  @override
  State<RvmFirstView> createState() => _RvmFirstViewState();
}

class _RvmFirstViewState extends State<RvmFirstView> {
  final _seen = ValueNotifier<bool>(false);
  final _positions = <ScrollPosition>[];
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seen.value) return;
    _listen();
    _scheduleCheck();
  }

  /// Listens to every scrollable around this one (a sideways list inside a
  /// page that scrolls down has two).
  void _listen() {
    _unlisten();
    BuildContext? at = context;
    while (at != null) {
      final scrollable = Scrollable.maybeOf(at);
      if (scrollable == null) break;
      final position = scrollable.position;
      position.addListener(_scheduleCheck);
      _positions.add(position);
      at = scrollable.context;
    }
  }

  void _unlisten() {
    for (final position in _positions) {
      position.removeListener(_scheduleCheck);
    }
    _positions.clear();
  }

  void _scheduleCheck() {
    if (_seen.value || _checkScheduled || !mounted) return;
    _checkScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      _check();
    });
    // A scroll already asks for a frame; a layout or paint is in one. Make
    // sure there is a frame for the check after the first mount too.
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _check() {
    if (!mounted || _seen.value) return;
    // The probe's box: the first render object under this state.
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    if (box.size.isEmpty) return;
    // Enough of it inside every viewport around it; with none around it, it
    // is on screen from its first frame.
    BuildContext? at = context;
    while (at != null) {
      final scrollable = Scrollable.maybeOf(at);
      if (scrollable == null) break;
      final viewport = scrollable.context.findRenderObject();
      if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
        return;
      }
      final own = MatrixUtils.transformRect(
          box.getTransformTo(viewport), Offset.zero & box.size);
      final view = Offset.zero & viewport.size;
      final shown = own.intersect(view);
      if (shown.width <= 0 || shown.height <= 0) return;
      final need = widget.fraction *
          math.min(own.width * own.height, view.width * view.height);
      if (shown.width * shown.height + 0.5 < need) return;
      at = scrollable.context;
    }
    _seen.value = true;
    _unlisten();
  }

  @override
  void dispose() {
    _unlisten();
    _seen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FirstViewScope(
        notifier: _seen,
        child: _LayoutPaintProbe(
          onChange: _scheduleCheck,
          child: widget.child,
        ),
      );
}

class _FirstViewScope extends InheritedNotifier<ValueNotifier<bool>> {
  const _FirstViewScope({required super.notifier, required super.child});
}

/// Calls [onChange] after each layout and paint of its subtree, so a
/// section that moves into view without a scroll (the content above it got
/// shorter) is checked too.
class _LayoutPaintProbe extends SingleChildRenderObjectWidget {
  const _LayoutPaintProbe({required this.onChange, required super.child});

  final VoidCallback onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutPaintProbe(onChange);

  @override
  void updateRenderObject(
          BuildContext context, _RenderLayoutPaintProbe renderObject) =>
      renderObject.onChange = onChange;
}

class _RenderLayoutPaintProbe extends RenderProxyBox {
  _RenderLayoutPaintProbe(this.onChange);

  VoidCallback onChange;

  @override
  void performLayout() {
    super.performLayout();
    onChange();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    onChange();
  }
}
