// team_app #156, build plan step 13: the splash on a 320 x 568 phone, text
// x1 and x3, light and dark: the flat shell, the rvm logo in its orange and
// "Team RVM" in on-shell, centred like the launch screen before it. Drawn
// at the end of the entrance (320 ms), at the top of the logo's first
// breath, so the logo is at full colour.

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
        await tester.pump(RvmMotion.slow);
        await tester.pump(const Duration(milliseconds: 1));
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(SplashScreen), matchesGoldenFile(file));
      });
    }
  }
}
