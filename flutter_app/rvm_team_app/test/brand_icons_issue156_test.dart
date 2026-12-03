// team_app #156, build plan section 6 and step 13: the icons and launch
// screens carry the rvm-ds@1 brand. The committed files are the ones
// tool/brand_icons.sh draws from core_ui RvmLogo (tool/brand_icons.dart
// lists them): each exists at its size and format, the plate is the shell,
// the logo its orange (or the white silhouette), centred and with its clear
// space inside the launcher's safe zone; iOS icons have no alpha; and the
// colours Android and iOS repeat in XML match core_ui RvmBrand.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core_ui/core_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/brand_icons.dart';

const _res = 'android/app/src/main/res';
const _appIcon = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';

/// A decoded icon: its size and straight (not premultiplied) RGBA bytes.
class _Pixels {
  _Pixels(this.width, this.height, this.rgba);
  final int width;
  final int height;
  final ByteData rgba;

  List<int> at(int x, int y) {
    final i = (y * width + x) * 4;
    return [for (var k = 0; k < 4; k++) rgba.getUint8(i + k)];
  }
}

Future<_Pixels> _decode(WidgetTester tester, String path) async {
  final pixels = await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data =
        await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    final decoded = _Pixels(image.width, image.height, data!);
    image.dispose();
    codec.dispose();
    return decoded;
  });
  return pixels!;
}

List<int> _rgb(ui.Color c) => [
      (c.r * 255).round(),
      (c.g * 255).round(),
      (c.b * 255).round(),
    ];

String _hex(ui.Color c) =>
    '#${_rgb(c).map((v) => v.toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';

Matcher _near(List<int> rgb, {int by = 1}) => predicate<List<int>>(
    (px) =>
        px[3] == 255 &&
        [for (var k = 0; k < 3; k++) (px[k] - rgb[k]).abs() <= by]
            .every((ok) => ok),
    'opaque and within $by of $rgb');

/// The PNG colour type in the IHDR chunk (2 = RGB, 6 = RGBA).
int _pngColourType(Uint8List bytes) => bytes[25];

bool _isPng(Uint8List b) =>
    b.length > 8 && b[0] == 0x89 && ascii.decode(b.sublist(1, 4)) == 'PNG';

bool _isWebp(Uint8List b) =>
    b.length > 12 &&
    ascii.decode(b.sublist(0, 4)) == 'RIFF' &&
    ascii.decode(b.sublist(8, 12)) == 'WEBP';

void main() {
  group('every icon file', () {
    test('the list covers every icon the projects ship, no old leftovers', () {
      final listed = {for (final icon in brandIcons) icon.path};
      expect(listed, hasLength(brandIcons.length), reason: 'no duplicates');
      final shipped = <String>{
        for (final dir in Directory(_res).listSync())
          if (dir is Directory &&
              RegExp(r'/(mipmap-\w+dpi|drawable-nodpi)$').hasMatch(dir.path))
            for (final f in dir.listSync()) f.path.replaceAll('\\', '/'),
        for (final f in Directory(_appIcon).listSync())
          if (f.path.endsWith('.png')) f.path.replaceAll('\\', '/'),
      };
      expect(shipped, listed);
      // Every Android density and both layers of the adaptive icon.
      expect(brandIcons.where((i) => i.path.contains('/mipmap-')),
          hasLength(5 * 4));
    });

    test('iOS: the list is AppIcon.appiconset/Contents.json', () {
      final contents =
          jsonDecode(File('$_appIcon/Contents.json').readAsStringSync())
              as Map<String, dynamic>;
      final wanted = <String, int>{};
      for (final image in contents['images'] as List<dynamic>) {
        final m = image as Map<String, dynamic>;
        final points = double.parse((m['size'] as String).split('x').first);
        final scale = int.parse((m['scale'] as String).replaceAll('x', ''));
        wanted['$_appIcon/${m['filename']}'] = (points * scale).round();
      }
      final listed = {
        for (final icon in brandIcons)
          if (icon.kind == BrandIconKind.iosFull) icon.path: icon.size,
      };
      expect(listed, wanted);
      expect(wanted.values, contains(1024), reason: 'the App Store icon');
    });

    for (final icon in brandIcons) {
      final name = icon.path
          .replaceFirst('$_res/', '')
          .replaceFirst('$_appIcon/', 'ios/');
      testWidgets('$name: ${icon.size} px ${icon.format.name}', (tester) async {
        final file = File(icon.path);
        expect(file.existsSync(), isTrue);
        final bytes = file.readAsBytesSync();
        switch (icon.format) {
          case BrandIconFormat.webp:
            expect(_isWebp(bytes), isTrue, reason: 'a WebP file');
          case BrandIconFormat.png:
            expect(_isPng(bytes), isTrue);
            expect(_pngColourType(bytes), 6, reason: 'RGBA');
          case BrandIconFormat.pngOpaque:
            expect(_isPng(bytes), isTrue);
            expect(_pngColourType(bytes), 2,
                reason: 'RGB, no alpha (the App Store refuses an alpha '
                    'channel on the app icon)');
        }
        final px = await _decode(tester, icon.path);
        expect([px.width, px.height], [icon.size, icon.size]);

        final plate = icon.plate;
        if (plate == null) {
          // A layer or silhouette: transparent round the logo.
          expect(px.at(0, 0)[3], 0);
          expect(px.at(icon.size - 1, icon.size - 1)[3], 0);
        } else {
          // The shell plate, on the logo's left, between it and the edge.
          final x = (plate.left + 0.1 * plate.side).floor();
          expect(px.at(x, icon.size ~/ 2), _near(_rgb(RvmBrand.plate)));
          if (icon.kind == BrandIconKind.iosFull) {
            expect(px.at(0, 0), _near(_rgb(RvmBrand.plate)),
                reason: 'full bleed; iOS rounds the corners');
          } else {
            expect(px.at(0, 0)[3], 0, reason: 'outside the plate');
          }
        }

        // The logo: where it is drawn, and its colour in the r's stem
        // (drawing 0..43.5 across, 43.6..123.4 down) where that is at least
        // 6 px wide, so the sample is not an edge.
        final o = icon.logoOrigin;
        final s = icon.logoWidth / 495.83;
        if (43.53 * s >= 6) {
          final stem =
              px.at((o.left + 21.77 * s).floor(), (o.top + 83.48 * s).floor());
          expect(
              stem,
              icon.isSilhouette
                  ? _near([255, 255, 255])
                  : _near(_rgb(RvmBrand.logo)));
        }
        // Its drawn extent: the logo is centred and never stretched.
        var left = icon.size, top = icon.size, right = -1, bottom = -1;
        for (var y = 0; y < icon.size; y++) {
          for (var x = 0; x < icon.size; x++) {
            final p = px.at(x, y);
            final isLogo = icon.isSilhouette
                ? p[3] > 127
                : p[3] > 127 && p[0] > 134; // orange R 254, shell R 14
            if (!isLogo) continue;
            left = math.min(left, x);
            right = math.max(right, x + 1);
            top = math.min(top, y);
            bottom = math.max(bottom, y + 1);
          }
        }
        expect(left, closeTo(o.left, 1));
        expect(right, closeTo(o.left + icon.logoWidth, 1));
        expect(top, closeTo(o.top, 1));
        expect(bottom, closeTo(o.top + icon.logoHeight, 1));

        if (icon.kind == BrandIconKind.adaptiveForeground ||
            icon.kind == BrandIconKind.adaptiveMonochrome) {
          // The logo and its clear space (its height on every side, README
          // "Logo") inside the 66 dp circle every launcher mask keeps: on it
          // by design, so up to 2 px of the drawn extent's edge pixels over.
          final dp = icon.size / 108;
          final h = bottom - top;
          final dx =
              math.max(icon.size / 2 - (left - h), (right + h) - icon.size / 2);
          final dy =
              math.max(icon.size / 2 - (top - h), (bottom + h) - icon.size / 2);
          expect(math.sqrt(dx * dx + dy * dy), lessThanOrEqualTo(33 * dp + 2));
        }
        if (plate != null && icon.kind != BrandIconKind.iosFull) {
          // The clear space fits on the plate too.
          final h = bottom - top;
          expect(left - h, greaterThanOrEqualTo(plate.left - 1));
          expect(right + h, lessThanOrEqualTo(plate.left + plate.side + 1));
        }
      });
    }

    test('the same logo share on every plate; the adaptive rule', () {
      // 39.4 dp in the 66 dp safe circle (clear space included), of the
      // 72 dp a launcher shows.
      expect(logoWidthInCircle(66), closeTo(39.44, 0.01));
      expect(logoShareOfPlate, closeTo(0.5477, 0.0001));
      for (final icon in brandIcons.where((i) => i.plate != null)) {
        expect(
            icon.logoWidth / icon.plate!.side, closeTo(logoShareOfPlate, 1e-9),
            reason: icon.path);
      }
      // The status-bar icon fills its 22 dp live area of 24 dp.
      final small = brandIcons
          .singleWhere((i) => i.kind == BrandIconKind.notificationSmall);
      expect(small.logoWidth, 88);
    });
  });

  group('the colours the platforms repeat match core_ui RvmBrand', () {
    String colour(String xml, String name) =>
        RegExp('<color name="$name">(#[0-9A-Fa-f]{6})</color>')
            .firstMatch(xml)!
            .group(1)!
            .toUpperCase();

    test('values/colors.xml', () {
      final xml = File('$_res/values/colors.xml').readAsStringSync();
      expect(colour(xml, 'ic_launcher_background'), _hex(RvmBrand.plate));
      expect(colour(xml, 'launch_background'), _hex(RvmBrand.plate));
      expect(
          colour(xml, 'notification_color'), _hex(RvmBrand.notificationTint));
      expect(_hex(RvmBrand.plate), '#0E0D0C');
      expect(_hex(RvmBrand.notificationTint), '#FE7300');
    });

    test('the plate drawable and the adaptive icons', () {
      final plate =
          File('$_res/drawable/ic_launcher_background.xml').readAsStringSync();
      expect(plate, contains('android:fillColor="${_hex(RvmBrand.plate)}"'));
      for (final name in ['ic_launcher', 'ic_launcher_round']) {
        final xml =
            File('$_res/mipmap-anydpi-v26/$name.xml').readAsStringSync();
        expect(
            xml,
            contains(
                '<background android:drawable="@color/ic_launcher_background" />'));
        expect(
            xml,
            contains(
                '<foreground android:drawable="@mipmap/ic_launcher_foreground" />'));
        expect(
            xml,
            contains(
                '<monochrome android:drawable="@mipmap/ic_launcher_monochrome" />'));
      }
    });

    test('the launch screen is the shell, Android 12+ included', () {
      for (final dir in ['drawable', 'drawable-v21']) {
        expect(File('$_res/$dir/launch_background.xml').readAsStringSync(),
            contains('<item android:drawable="@color/launch_background" />'));
      }
      for (final dir in ['values-v31', 'values-night-v31']) {
        final xml = File('$_res/$dir/styles.xml').readAsStringSync();
        expect(xml, contains('<style name="LaunchTheme"'));
        expect(
            xml,
            contains('<item name="android:windowSplashScreenBackground">'
                '@color/launch_background</item>'));
        expect(
            xml,
            contains('<item name="android:windowBackground">'
                '@drawable/launch_background</item>'));
      }
    });

    test('notifications: the icon and tint FCM and PushService use', () {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
          manifest, contains('android:resource="@drawable/ic_notification"'));
      expect(
          manifest, contains('android:resource="@color/notification_color"'));
      final push = File('lib/push/push_service.dart').readAsStringSync();
      expect(push, contains('color: RvmBrand.notificationTint,'));
      expect(push, contains("icon: 'ic_notification',"));
      expect(push,
          contains("DrawableResourceAndroidBitmap('ic_notification_large')"));
    });

    test('iOS launch screen', () {
      final storyboard = File('ios/Runner/Base.lproj/LaunchScreen.storyboard')
          .readAsStringSync();
      final m = RegExp(r'<color key="backgroundColor" red="([\d.]+)" '
              r'green="([\d.]+)" blue="([\d.]+)" alpha="1"')
          .firstMatch(storyboard);
      expect(m, isNotNull);
      final rgb = [for (var i = 1; i <= 3; i++) double.parse(m!.group(i)!)];
      final want = _rgb(RvmBrand.plate);
      for (var i = 0; i < 3; i++) {
        expect(rgb[i] * 255, closeTo(want[i], 1e-6));
      }
    });
  });

  test('the old logo images are gone; the app draws the vector logo', () {
    expect(Directory('assets/branding').existsSync(), isFalse);
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('assets/branding')));
    final users = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            f.readAsStringSync().contains(RegExp(r'team_rvm_(mark|logo)')))
          f.path,
    ];
    expect(users, isEmpty);
  });
}
