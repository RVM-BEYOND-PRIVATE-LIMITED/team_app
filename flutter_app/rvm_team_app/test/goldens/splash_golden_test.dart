// team_app #156, build plan step 13: the splash on a 320 x 568 phone, text
// x1 and x3, light and dark: the flat shell, the rvm logo in its orange and
// "Team RVM" in on-shell (the kit's h2), centred. It stands still (#156
// review), so this first frame is the whole screen.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/auth/splash_screen.dart';

void main() {
  for (final dark in [false, true]) {
    for (final scale in [1.0, 3.0]) {
      final theme = dark ? 'dark' : 'light';
      final file = 'images/splash_${theme}_x${scale.round()}.png';
      testWidgets('splash, $theme, text x${scale.round()}', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          home: const SplashScreen(),
        ));
        expect(tester.takeException(), isNull);
        expect(tester.hasRunningAnimations, isFalse);
        await expectLater(find.byType(SplashScreen), matchesGoldenFile(file));
      });
    }
  }
}
