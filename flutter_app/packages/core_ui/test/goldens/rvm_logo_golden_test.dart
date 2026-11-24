// team_app #156, build plan step 9: the rvm logo at the kit's sizes and in
// its three colours (README "Logo": orange on dark and white, ink on yellow
// or orange, cream on photos). Made with the local Flutter 3.35.7 on Linux
// (`flutter test --update-goldens test/goldens`); no text, so no fonts.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rvm logo: sizes and colours', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const p = RvmPalette.light;
    Widget band(Color bg, List<Widget> logos) => Container(
          color: bg,
          padding: const EdgeInsets.all(18),
          child: Wrap(
            spacing: 18,
            runSpacing: 18,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: logos,
          ),
        );
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: RvmTheme.light(),
      home: Align(
        alignment: Alignment.topCenter,
        child: RepaintBoundary(
          key: const ValueKey('sheet'),
          child: SizedBox(
            width: 320,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  band(p.shell, const [
                    RvmLogo(width: RvmLogo.splash),
                    RvmLogo(),
                    RvmLogo(width: RvmLogo.compact),
                    RvmLogo(width: RvmLogo.loading),
                  ]),
                  band(
                      p.bg, const [RvmLogo(), RvmLogo(width: RvmLogo.compact)]),
                  band(p.accent, [RvmLogo(color: p.text)]),
                  band(p.photo, [RvmLogo(color: p.onPhoto)]),
                ]),
          ),
        ),
      ),
    ));
    await expectLater(find.byKey(const ValueKey('sheet')),
        matchesGoldenFile('images/rvm_logo.png'));
  });
}
