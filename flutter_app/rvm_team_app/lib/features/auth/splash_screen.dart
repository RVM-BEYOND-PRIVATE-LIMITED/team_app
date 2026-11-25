import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../widgets/team_skeleton.dart';

/// Shown while the stored session is probed; the router then moves to /login or
/// /home. It never lingers — it only states what is happening.
///
/// rvm-ds@1 (team_app #156, build plan step 13): the flat shell with the rvm
/// logo in its orange and "Team RVM" in on-shell, centred like the phone's
/// launch screen before it (the same shell, core_ui RvmBrand.plate), so the
/// two read as one screen.
///
/// No spinner (README "Motion": never a spinner): the logo fades in over
/// 320 ms on the kit easing, the title follows 120 ms later (200 ms, rising
/// 8 px), and while the probe runs the logo breathes, gently, on the
/// skeleton pulse's rhythm ([TeamSkeletonPulse.period]): from full to
/// [SplashScreen.breathDim] and back, so the screen is plainly working.
/// Only the logo's opacity moves; it is never stretched, outlined or given
/// the fade (README "Logo"), and it never drops below 3:1 on the shell.
/// Under reduce motion everything stands still at full; in a subtree whose
/// TickerMode is off the animations cost no frames.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// The logo's opacity at the bottom of a breath: the orange then reads
  /// 3.9:1 on the light shell and 4.0:1 on the dark one (WCAG 1.4.11
  /// asks 3:1 of a graphic), against 7.1 and 7.4 at full.
  static const double breathDim = 0.7;

  /// How far the title rises as it fades in.
  static const double titleRise = 8;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  /// The entrance: the logo over all of it (320 ms, README "Motion"
  /// `motion.slow`), the title over its last 200 ms (`motion.base`).
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: RvmMotion.slow)
        ..addStatusListener(_entered);

  /// Half a breath; repeat(reverse) brings it back.
  late final AnimationController _breath =
      AnimationController(vsync: this, duration: TeamSkeletonPulse.period ~/ 2);

  late final Animation<double> _logoIn =
      CurvedAnimation(parent: _enter, curve: RvmMotion.curve);

  late final Animation<double> _titleIn = CurvedAnimation(
    parent: _enter,
    curve: Interval(
      RvmMotion.fast.inMicroseconds / RvmMotion.slow.inMicroseconds,
      1,
      curve: RvmMotion.curve,
    ),
  );

  late final Animation<double> _logoBreath =
      Tween<double>(begin: 1, end: SplashScreen.breathDim)
          .chain(CurveTween(curve: Curves.easeInOutSine))
          .animate(_breath);

  /// Whether the phone asks for reduced motion.
  bool _still = false;

  void _entered(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_still && mounted) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = RvmMotion.reduced(context);
    if (_still) {
      _breath
        ..stop()
        ..value = 0;
      _enter
        ..stop()
        ..value = 1;
    } else if (_enter.isCompleted) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else if (!_enter.isAnimating) {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = Text(
      'Team RVM',
      textAlign: TextAlign.center,
      // The kit's h3 (Outfit 600) in on-shell.
      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: p.onShell),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: p.shell,
        body: Container(
          // The flat shell, which follows dark mode (#070606 there).
          color: p.shell,
          // Centred on the whole screen; it scrolls rather than overflow on
          // a short screen with very large text.
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    minWidth: box.maxWidth, minHeight: box.maxHeight),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(RvmSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FadeTransition(
                          opacity: _logoIn,
                          child: FadeTransition(
                            opacity: _logoBreath,
                            child: const RvmLogo(width: RvmLogo.splash),
                          ),
                        ),
                        // The logo's clear space: at least its own height
                        // (33) between it and the title (README "Logo").
                        const SizedBox(height: RvmSpacing.s10),
                        FadeTransition(
                          opacity: _titleIn,
                          child: AnimatedBuilder(
                            animation: _titleIn,
                            builder: (context, child) => Transform.translate(
                              offset: Offset(
                                  0,
                                  SplashScreen.titleRise *
                                      (1 - _titleIn.value)),
                              child: child,
                            ),
                            child: title,
                          ),
                        ),
                      ],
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
