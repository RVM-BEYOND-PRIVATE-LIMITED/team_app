import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shown while the stored session is probed; the router then moves to /login or
/// /home. It never lingers — it only states what is happening.
///
/// rvm-ds@1 (team_app #156, build plan step 13): the flat shell with the rvm
/// logo in its orange and "Team RVM" (the kit's h2, as team.splash marks it)
/// in on-shell, centred. The shell is the colour of the phone's launch
/// screen before it (core_ui RvmBrand.plate). On Android 12 and later that
/// launch screen also shows the launcher icon's logo, smaller and at the
/// very centre; this logo takes over from it on Flutter's first frame.
///
/// It stands still: no spinner (README "Motion": never a spinner), and no
/// entrance or busy motion either, which the kit does not draw. The logo is
/// at full colour from the first frame, so it never blinks out after the
/// launch screen's logo goes (README "Logo": never faded).
///
/// The kit's team.splash is a template pass (a shell app bar over a white
/// work area, the title top left); this full shell with everything centred
/// is a deviation listed for Prakash.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
                        const RvmLogo(width: RvmLogo.splash),
                        // The logo's clear space: at least its own height
                        // (33) between it and the title (README "Logo").
                        const SizedBox(height: RvmSpacing.s10),
                        Text(
                          'Team RVM',
                          textAlign: TextAlign.center,
                          // The kit's h2 (Outfit 22/26 600), in on-shell.
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: p.onShell),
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
