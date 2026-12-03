// Draws every Team RVM icon (tool/brand_icons.dart) from the rvm logo
// (core_ui RvmLogo) as a PNG with alpha into build/brand_icons/, with a
// manifest.json saying where each file goes and in which format;
// tool/brand_icons_finish.py then writes them into the Android and iOS
// projects (team_app #156, build plan step 13). Run both with
//
//   cd flutter_app/rvm_team_app && tool/brand_icons.sh
//
// It is a flutter test because only Flutter draws RvmLogo (a CustomPaint),
// and it lives outside test/, so the normal `flutter test` run (and CI)
// never runs it; test/brand_icons_issue156_test.dart checks what it made.
//
// Each icon is laid out on a 1024 px square and drawn at its own size
// (toImage's pixel ratio), so the vector logo and plate are drawn at the
// target resolution, never scaled from a bitmap, and RvmLogo never drops
// below its 56 px minimum while being laid out.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'brand_icons.dart';

/// Where the drawn PNGs go, from the app's directory (build/ is ignored).
const stagePath = 'build/brand_icons';

/// The square every icon is laid out on, in logical pixels.
const double _canvas = 1024;

/// The silhouettes are white: Android reads only their alpha.
const _silhouette = Color(0xFFFFFFFF);

/// The icon [icon] laid out on the [_canvas] square.
Widget _iconWidget(BrandIcon icon) {
  final k = _canvas / icon.size; // logical pixels per icon pixel
  final plate = icon.plate;
  final logo = icon.logoOrigin;
  return Stack(
    children: [
      if (plate != null)
        Positioned(
          left: plate.left * k,
          top: plate.top * k,
          width: plate.side * k,
          height: plate.side * k,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: RvmBrand.plate,
              borderRadius: BorderRadius.circular(plate.radius * k),
            ),
          ),
        ),
      Positioned(
        left: logo.left * k,
        top: logo.top * k,
        child: RvmLogo(
          width: icon.logoWidth * k,
          color: icon.isSilhouette ? _silhouette : RvmBrand.logo,
        ),
      ),
    ],
  );
}

void main() {
  testWidgets('draws every Team RVM icon', (tester) async {
    tester.view.physicalSize = const Size(_canvas, _canvas);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stage = Directory(stagePath);
    if (stage.existsSync()) stage.deleteSync(recursive: true);
    stage.createSync(recursive: true);

    final manifest = <Map<String, Object>>[];
    const key = ValueKey('icon');
    for (final icon in brandIcons) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(key: key, child: _iconWidget(icon)),
      ));
      final boundary =
          tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final png = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: icon.size / _canvas);
        expect([image.width, image.height], [icon.size, icon.size],
            reason: icon.path);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data!.buffer.asUint8List();
      });
      final staged = '${icon.path}.png';
      File('$stagePath/$staged')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!);
      manifest.add({
        'png': staged,
        'target': icon.path,
        'size': icon.size,
        'format': icon.format.name,
      });
    }
    File('$stagePath/manifest.json').writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(manifest));
    expect(manifest, hasLength(brandIcons.length));
  });
}
