import 'package:flutter/material.dart';

import 'brand_tokens.dart';

/// The rvm-ds@1 screen change: a 200 ms slide (kit README "Motion": "Screen
/// change: 200 ms slide"; team_app #156 "200 ms slide page transitions").
///
/// Set it on the theme, not per route, through
/// `ThemeData.pageTransitionsTheme`: the app's go_router routes use
/// `builder:` (MaterialPage), and tests read `route.builder`
/// (build plan section 3), so every route picks this up with no edits.
///
/// The new screen slides in from the trailing edge while the one below moves
/// a quarter of the way out, both on [RvmMotion.curve]; a pop plays the same
/// motion backwards with the curve flipped, so it also settles softly. Under
/// reduce motion ([RvmMotion.reduced]) the screen appears in place, with no
/// slide.
///
/// This builder has no swipe-back gesture of its own (the Cupertino builder
/// adds one on iOS), so choose per platform where it is wired.
class RvmSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const RvmSlidePageTransitionsBuilder();

  @override
  Duration get transitionDuration => RvmMotion.base;

  @override
  Duration get reverseTransitionDuration => RvmMotion.base;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (RvmMotion.reduced(context)) return child;
    return RvmSlideTransition(
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

/// The motion of [RvmSlidePageTransitionsBuilder], usable on its own.
///
/// [animation] slides [child] in from the trailing edge (one full width);
/// [secondaryAnimation], driven by the route pushed on top, moves it a
/// quarter width towards the leading edge. Right-to-left text mirrors both.
class RvmSlideTransition extends StatefulWidget {
  const RvmSlideTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  /// How far the screen underneath moves out, as a fraction of its width.
  static const parallax = 0.25;

  @override
  State<RvmSlideTransition> createState() => _RvmSlideTransitionState();
}

class _RvmSlideTransitionState extends State<RvmSlideTransition> {
  static final _in = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero);
  static final _out = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-RvmSlideTransition.parallax, 0),
  );

  late CurvedAnimation _primary;
  late CurvedAnimation _secondary;

  @override
  void initState() {
    super.initState();
    _primary = _curve(widget.animation);
    _secondary = _curve(widget.secondaryAnimation);
  }

  @override
  void didUpdateWidget(RvmSlideTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _primary.dispose();
      _primary = _curve(widget.animation);
    }
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _secondary.dispose();
      _secondary = _curve(widget.secondaryAnimation);
    }
  }

  static CurvedAnimation _curve(Animation<double> parent) => CurvedAnimation(
        parent: parent,
        curve: RvmMotion.curve,
        reverseCurve: RvmMotion.curve.flipped,
      );

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    return SlideTransition(
      position: _secondary.drive(_out),
      textDirection: direction,
      transformHitTests: false,
      child: SlideTransition(
        position: _primary.drive(_in),
        textDirection: direction,
        child: widget.child,
      ),
    );
  }
}
