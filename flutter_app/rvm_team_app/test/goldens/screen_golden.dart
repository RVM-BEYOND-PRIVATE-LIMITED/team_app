import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A whole screen as a golden (team_app #156, plan steps 14-17): [screen]
/// on a [size] phone (320 wide by default, the narrowest the app supports,
/// with a 24 px status bar), at text [scale], light or [dark], cut to the
/// phone, `images/<name>_<light|dark>_x<scale>.png`.
///
/// [wrap] puts the screen's blocs around the app; [before] acts on the
/// screen (a tap) before the image is taken. The frames are fixed
/// (500 ms twice, past every kit animation), not pumpAndSettle: a loading
/// pulse or a ticking clock never settles. The shadows are drawn blurred,
/// as on a phone (golden_matrix.dart says why).
Future<void> expectScreenGolden(
  WidgetTester tester,
  String name, {
  required Widget screen,
  required bool dark,
  Size size = const Size(320, 568),
  double scale = 1,
  Widget Function(Widget app)? wrap,
  Future<void> Function(WidgetTester tester)? before,
}) async {
  debugDisableShadows = false;
  try {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const key = ValueKey('screen-golden');
    final app = RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: screen,
      ),
    );
    await tester.pumpWidget(wrap == null ? app : wrap(app));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    if (before != null) await before(tester);
    expect(tester.takeException(), isNull);
    final theme = dark ? 'dark' : 'light';
    await expectLater(find.byKey(key),
        matchesGoldenFile('images/${name}_${theme}_x${scale.round()}.png'));
  } finally {
    debugDisableShadows = true;
  }
}
