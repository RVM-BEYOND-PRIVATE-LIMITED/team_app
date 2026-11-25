import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The #157 metric sheets (team_app #157; build plan M1 and M2). Like
/// golden_matrix.dart's sheets (320 px wide, text x1 and x3, light and
/// dark, the bundled fonts), but the metrics move for 600 to 700 ms, longer
/// than the kit's 320 ms that the matrix waits for, so each sheet is drawn
/// at a chosen moment of its first move:
///
/// - [MetricFrame.end]: at rest, a second after it appeared;
/// - [MetricFrame.mid]: 250 ms into the first move (the count part way,
///   the ring part way round);
/// - [MetricFrame.reduced]: reduce motion on, the very first frame, which
///   is already the end.
enum MetricFrame { end, mid, reduced }

/// One test per theme, text size and [frames] entry:
/// `images/<name>_<frame>_<light|dark>_x<1|3>.png` (`_end` is left out of
/// the name).
void metricMatrix(
  String name,
  List<Widget> Function(BuildContext context) build, {
  List<double> scales = const [1, 3],
  List<MetricFrame> frames = MetricFrame.values,
}) {
  for (final frame in frames) {
    for (final dark in [false, true]) {
      for (final scale in scales) {
        final theme = dark ? 'dark' : 'light';
        final tag = frame == MetricFrame.end ? '' : '_${frame.name}';
        final file = 'images/$name${tag}_${theme}_x${scale.round()}.png';
        testWidgets('$name, ${frame.name}, $theme, text x${scale.round()}',
            (tester) async {
          debugDisableShadows = false;
          try {
            await _pump(tester,
                dark: dark,
                scale: scale,
                reduced: frame == MetricFrame.reduced,
                build: build);
            switch (frame) {
              case MetricFrame.end:
                await tester.pump();
                await tester.pump(const Duration(seconds: 1));
              case MetricFrame.mid:
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 250));
              case MetricFrame.reduced:
                expect(tester.hasRunningAnimations, isFalse,
                    reason: 'reduce motion: nothing moves');
            }
            expect(tester.takeException(), isNull);
            await expectLater(
                find.byKey(metricSheetKey), matchesGoldenFile(file));
            // Let a mid-move sheet finish before the test ends.
            await tester.pump(const Duration(seconds: 1));
          } finally {
            debugDisableShadows = true;
          }
        });
      }
    }
  }
}

const metricSheetKey = ValueKey('metric-sheet');

final _light = RvmTheme.light();
final _dark = RvmTheme.dark();

Future<void> _pump(
  WidgetTester tester, {
  required bool dark,
  required double scale,
  required bool reduced,
  required List<Widget> Function(BuildContext context) build,
}) async {
  // Tall enough for every sheet at text x3, where a long sheet can run past
  // 7 000 px; the image is cut to the sheet's own height.
  tester.view.physicalSize = const Size(320, 12000);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: dark ? _dark : _light,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: RepaintBoundary(
              key: metricSheetKey,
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
      ),
    ),
  ));
}
