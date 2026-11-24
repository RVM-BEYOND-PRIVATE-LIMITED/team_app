// team_app #156, build plan step 9 (critic findings 16 and 18): the rvm
// logo as a vector in core_ui, from the wordmark the Student app commits
// (brand_mark.dart `_kWordmark`), in the logo orange #FE7300, with the kit's
// sizes and the README's minimum width.

import 'dart:ui' as ui;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the outline is the 495.83 x 123.41 drawing', () {
    final bounds = rvmLogoPath().getBounds();
    expect(bounds.left, closeTo(0, 0.01));
    expect(bounds.top, closeTo(0, 0.01));
    expect(bounds.width, closeTo(495.83, 0.01));
    expect(bounds.height, closeTo(123.41, 0.01));
    // The kit's logo has the same proportions (viewBox 495.832 x 123.410).
    expect(RvmLogo.aspectRatio, closeTo(495.832 / 123.410, 0.001));
    // The three letters: the r's stem, the v's point, the m's last leg.
    final path = rvmLogoPath();
    for (final inside in const [
      Offset(20, 100),
      Offset(181, 110),
      Offset(475, 100),
    ]) {
      expect(path.contains(inside), isTrue, reason: '$inside');
    }
    // The counters are open: inside the m's arches, under the r's arm.
    for (final outside in const [Offset(342, 100), Offset(65, 100)]) {
      expect(path.contains(outside), isFalse, reason: '$outside');
    }
  });

  test('the kit sizes, widths in logical pixels', () {
    expect(RvmLogo.hero, 72); // team.home design.html
    expect(RvmLogo.compact, 60); // components.html app-bar root-with-logo
    expect(RvmLogo.splash, 134); // today's splash footprint
    expect(RvmLogo.loading, 56);
    expect(RvmLogo.minWidth, 56); // README "Logo"
    for (final w in [
      RvmLogo.hero,
      RvmLogo.compact,
      RvmLogo.splash,
      RvmLogo.loading,
    ]) {
      expect(w, greaterThanOrEqualTo(RvmLogo.minWidth));
    }
    final tooSmall = RvmLogo.minWidth - 1;
    expect(() => RvmLogo(width: tooSmall), throwsAssertionError);
  });

  testWidgets('its height follows the width; it reads "RVM"', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: const Center(child: RvmLogo()),
    ));
    expect(tester.getSize(find.byType(RvmLogo)),
        Size(72, 72 / RvmLogo.aspectRatio));
    expect(tester.getSize(find.byType(RvmLogo)).height, closeTo(17.9, 0.05));
    expect(find.bySemanticsLabel('RVM'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: drawn in the logo orange #FE7300',
        (tester) async {
      const key = ValueKey('logo');
      await tester.pumpWidget(MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: const Center(
          child:
              RepaintBoundary(key: key, child: RvmLogo(width: RvmLogo.splash)),
        ),
      ));
      final boundary =
          tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final rgba = await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final w = image.width;
        image.dispose();
        // The r's stem, drawing (20, 100), scaled to the 134 px width.
        final s = RvmLogo.splash / 495.83;
        final x = (20 * s).round(), y = (100 * s).round();
        final i = (y * w + x) * 4;
        return [for (var k = 0; k < 4; k++) data!.getUint8(i + k)];
      });
      expect(rgba, [0xFE, 0x73, 0x00, 0xFF]);
      expect(RvmPalette.light.primary, const Color(0xFFFE7300));
      expect(RvmPalette.dark.primary, const Color(0xFFFE7300));
    });
  }
}
