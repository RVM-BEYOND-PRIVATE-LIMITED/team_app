import 'package:flutter/widgets.dart';

import 'rvm_palette.dart';

/// The rvm logo: the lowercase blocky "rvm" wordmark (kit README "Logo"),
/// drawn as a vector at any size with no image file and no SVG package.
///
/// The outline is the one the Student app already commits
/// (student_app mobile/lib/widgets/brand_mark.dart `_kWordmark`, student_app
/// commit cdcf88a), from the September 2026 brand guidelines: absolute M, L,
/// C and Z commands in a 495.83 x 123.41 drawing, the same proportions as
/// the kit's logo (viewBox 495.832 x 123.410). Only the colour differs from
/// the Student app's: the logo orange #FE7300, the kit `primary` (README
/// "The logo orange is #FE7300, the same as primary").
///
/// Colours (README "Logo"): [RvmPalette.primary] on dark and on white (the
/// default); [RvmPalette.text] on yellow or orange (logo-ink); the on-photo
/// white or [RvmPalette.onShell] on photos (logo-cream). Never stretched,
/// outlined or faded: the height always follows the width.
///
/// Sizes are widths ([hero], [compact], [splash], [loading]); the kit's
/// minimum in the apps is 56 ([minWidth]). Keep clear space the height of
/// the "r" (the logo's height) on every side; the logo adds none itself.
class RvmLogo extends StatelessWidget {
  const RvmLogo({super.key, this.width = hero, this.color})
      : assert(width >= minWidth, 'README "Logo": minimum width 56 px');

  /// The logo's width; its height is `width / aspectRatio`.
  final double width;

  /// Defaults to the palette's primary orange.
  final Color? color;

  /// Width / height of the drawing.
  static const aspectRatio = _width / _height;

  /// README "Logo": "Minimum width 56 px in the apps".
  static const minWidth = 56.0;

  /// The summary block of a tab screen (team.home design.html: the hero's
  /// logo is 72 x 17.9).
  static const hero = 72.0;

  /// The app bar (components.html `app-bar` root-with-logo: 60 x 14.9).
  static const compact = 60.0;

  /// The splash, and the sign-in form. The kit draws no logo on team.splash
  /// (a template pass), so this keeps the footprint of the old logo image
  /// both used (38 high, 608 x 172 image: 134 wide).
  static const splash = 134.0;

  /// A loading state on the shell: the kit's minimum (loading is skeleton
  /// blocks, README "Motion"; the logo stays small).
  static const loading = minWidth;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'RVM',
      image: true,
      child: SizedBox(
        width: width,
        height: width / aspectRatio,
        child: CustomPaint(
            painter: _RvmLogoPainter(color ?? context.palette.primary)),
      ),
    );
  }
}

const double _width = 495.83;
const double _height = 123.41;

/// The wordmark's outline, as in the brand's SVG (absolute M, L, C and Z).
const String _wordmark =
    'M87.07 0.79C87.07 0.37 86.72 0.02 86.29 0.02L43.53 0.02L43.53 0L0 0L0 0.02L0 43.55L0 122.63C0 123.06 0.35 123.41 0.77 123.41L42.76 123.41C43.19 123.41 43.53 123.06 43.53 122.63L43.53 44.33C43.53 43.9 43.88 43.55 44.31 43.55L86.29 43.55C86.72 43.55 87.07 43.21 87.07 42.78L87.07 0.79Z '
    'M452.3 0L407.79 0L364.25 0L319.74 0L276.98 0C276.55 0 276.21 0.35 276.21 0.77L276.21 43.53L276.21 122.63C276.21 123.06 276.55 123.41 276.98 123.41L318.97 123.41C319.39 123.41 319.74 123.06 319.74 122.63L319.74 44.31C319.74 43.88 320.09 43.53 320.51 43.53L363.48 43.53C363.91 43.53 364.25 43.88 364.25 44.31L364.25 122.63C364.25 123.06 364.6 123.41 365.03 123.41L407.01 123.41C407.44 123.41 407.79 123.06 407.79 122.63L407.79 44.31C407.79 43.88 408.13 43.53 408.56 43.53L451.52 43.53C451.95 43.53 452.3 43.88 452.3 44.31L452.3 122.63C452.3 123.06 452.64 123.41 453.07 123.41L495.06 123.41C495.49 123.41 495.83 123.06 495.83 122.63L495.83 43.53L495.83 0.77C495.83 0.35 495.49 0 495.06 0L452.3 0Z '
    'M213.42 0L213.41 0.02L199.74 35.97L181.75 83.28L181.53 83.28L171.43 56.73L171.44 56.73L150.06 0.5C149.94 0.2 149.66 0 149.33 0L104.41 0C103.87 0 103.49 0.54 103.69 1.05L109.18 15.49L130.74 72.2L134.96 83.28L150.02 122.91C150.13 123.21 150.42 123.41 150.74 123.41L172.58 123.41L190.7 123.41L212.53 123.41C212.86 123.41 213.14 123.21 213.26 122.91L224.43 93.52L240.43 51.44L254.1 15.49L259.59 1.05C259.78 0.54 259.41 0 258.87 0L213.42 0Z';

/// The outline as a [Path] in the drawing's own units (495.83 x 123.41).
@visibleForTesting
Path rvmLogoPath() {
  final tokens = RegExp(r'[MLCZ]|-?\d*\.?\d+')
      .allMatches(_wordmark)
      .map((m) => m.group(0)!)
      .toList();
  final path = Path();
  var i = 0;
  var command = 'M';
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    final token = tokens[i];
    if (token == 'M' || token == 'L' || token == 'C' || token == 'Z') {
      i++;
      command = token;
      if (token == 'Z') path.close();
      continue;
    }
    switch (command) {
      case 'M':
        path.moveTo(next(), next());
        command = 'L';
      case 'L':
        path.lineTo(next(), next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), next(), next());
      default:
        i++;
    }
  }
  return path;
}

final Path _logoPath = rvmLogoPath();

class _RvmLogoPainter extends CustomPainter {
  const _RvmLogoPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _width;
    canvas
      ..save()
      ..scale(scale, scale)
      ..drawPath(_logoPath, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_RvmLogoPainter oldDelegate) => oldDelegate.color != color;
}
