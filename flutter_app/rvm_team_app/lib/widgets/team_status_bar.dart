import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The status bar over a screen whose top is the work area, with no app bar
/// and no shell header above it: the shell's access check, its access
/// error, its device gate and the update-required screen. (Sign-in has the
/// shell app bar since its template pass, team_app #156 plan step 20.) Dark icons
/// on the light work area, light icons on the dark one, the bar itself
/// clear (team_app #156 review of step 13).
///
/// Flutter sends a status bar style only when it finds one under the status
/// bar (rendering/view.dart `_updateSystemChrome` returns early otherwise),
/// so a screen without one keeps whatever the screen before it asked for.
/// After the splash (light icons over the shell) a white screen would keep
/// white icons. The app bar (`AppBarTheme.systemOverlayStyle`),
/// the shell headers and the offline bar set their own; they sit deeper in
/// the tree, so over the status bar they win over this one.
///
/// The navigation bar is left as every other screen sets it:
/// [SystemUiOverlayStyle.light] and [SystemUiOverlayStyle.dark] give it the
/// same black with light icons.
class TeamWorkAreaStatusBar extends StatelessWidget {
  const TeamWorkAreaStatusBar({super.key, required this.child});

  final Widget child;

  /// The style over a work area of [brightness].
  static SystemUiOverlayStyle styleFor(Brightness brightness) =>
      (brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: styleFor(Theme.of(context).brightness),
        child: child,
      );
}
