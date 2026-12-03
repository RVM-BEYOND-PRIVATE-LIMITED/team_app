import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// One golden sheet of kit pieces in the #156 matrix (build plan section 7):
/// the narrowest phone width (320), text x1 and x3, light and dark. Each
/// combination is its own test and its own image,
/// `images/<name>_<light|dark>_x<1|3>.png`, cut to the sheet's height.
///
/// [build] returns the sheet's children; they are laid out in a column on
/// the theme's work area with 16 px sides, like a screen's body.
void goldenMatrix(
  String name,
  List<Widget> Function(BuildContext context) build, {
  List<double> scales = const [1, 3],
}) {
  for (final dark in [false, true]) {
    for (final scale in scales) {
      final theme = dark ? 'dark' : 'light';
      final file = 'images/${name}_${theme}_x${scale.round()}.png';
      testWidgets('$name, $theme, text x${scale.round()}', (tester) async {
        // flutter_test draws every shadow without its blur
        // (`debugDisableShadows`, which the test binding sets), so the
        // fade's glow-primary and the segmented thumb's shadow-sm would be
        // hard bands. The sheets draw the real, blurred shadows. The binding
        // checks the flag is back to true at the end of the test body,
        // before any tear-down runs, hence the finally.
        debugDisableShadows = false;
        try {
          await pumpSheet(tester, dark: dark, scale: scale, build: build);
          await expectLater(find.byKey(sheetKey), matchesGoldenFile(file));
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}

/// The sheet's RepaintBoundary.
const sheetKey = ValueKey('golden-sheet');

/// Pumps the sheet: a 320 px wide surface (tall enough for any sheet; the
/// image is cut to the sheet), the bundled fonts, the app theme.
Future<void> pumpSheet(
  WidgetTester tester, {
  required bool dark,
  required double scale,
  required List<Widget> Function(BuildContext context) build,
}) async {
  tester.view.physicalSize = const Size(320, 6000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: sheetKey,
          child: Builder(
            builder: (context) => ColoredBox(
              color: context.palette.bg,
              child: Padding(
                padding: const EdgeInsets.all(RvmSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: build(context),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ));
  // Fixed frames, not pumpAndSettle: a busy spinner never settles. Every
  // kit animation is done by 320 ms, so the image is the end state.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.takeException(), isNull);
}

/// A caption over a row of the sheet, like components.html's `.cap`.
Widget caption(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(top: RvmSpacing.s3, bottom: 6),
      child: Text(text,
          style: RvmType.caption.copyWith(color: context.palette.textMuted)),
    );
