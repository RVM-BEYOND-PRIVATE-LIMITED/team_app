// team_app #157, build plan M1: the progress ring and bar in every state
// (info grey, good yellow, warning in its yellow outline, bad crimson), in
// light and dark, on the work area and on a card; at rest, part way through
// the first move (a frame 350 ms in: the ring is half way through its
// 700 ms sweep), and under reduce motion, where the first frame is the end.
// Made with the local Flutter 3.35.7 on Linux
// (`flutter test --update-goldens test/goldens`). No text here, so no
// fonts: the count-up digits are drawn in the app's metric goldens, which
// load the bundled JetBrains Mono.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _sheet = ValueKey('sheet');

/// Each state at the values a metric shows: two thirds, a quarter and full.
Widget _rows(RvmPalette p, Color on) => Container(
      color: on,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final state in RvmMetricState.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  RvmProgressRing(value: 0.68, state: state, size: 56),
                  const SizedBox(width: 12),
                  RvmProgressRing(
                      value: 0.25, state: state, size: 40, strokeWidth: 6),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        RvmProgressBar(value: 0.68, state: state),
                        const SizedBox(height: 10),
                        RvmProgressBar(value: 1, state: state, height: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

Future<void> _pump(WidgetTester tester,
    {required bool dark, bool reduced = false}) async {
  tester.view.physicalSize = const Size(320, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final p = dark ? RvmPalette.dark : RvmPalette.light;
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: dark ? RvmTheme.dark() : RvmTheme.light(),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            key: _sheet,
            child: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [_rows(p, p.bg), _rows(p, p.surface)],
              ),
            ),
          ),
        ),
      ),
    ),
  ));
}

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('ring and bar at rest, $theme', (tester) async {
      await _pump(tester, dark: dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      await expectLater(
          find.byKey(_sheet), matchesGoldenFile('images/metrics_$theme.png'));
    });

    testWidgets('ring and bar mid-move (350 ms), $theme', (tester) async {
      await _pump(tester, dark: dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await expectLater(find.byKey(_sheet),
          matchesGoldenFile('images/metrics_mid_$theme.png'));
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('ring and bar under reduce motion: the end at once, $theme',
        (tester) async {
      await _pump(tester, dark: dark, reduced: true);
      expect(tester.hasRunningAnimations, isFalse);
      await expectLater(find.byKey(_sheet),
          matchesGoldenFile('images/metrics_reduced_$theme.png'));
    });
  }
}
