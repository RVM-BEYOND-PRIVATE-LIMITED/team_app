// What the Team RVM app's icons are (team_app #156, build plan section 6 and
// step 13): every launcher, notification and iOS icon file, its size, and
// how the logo sits on it. tool/brand_icons_test.dart draws them from the
// rvm logo (core_ui RvmLogo, the vector wordmark) and
// tool/brand_icons_finish.py writes the files; run both with
//
//   cd flutter_app/rvm_team_app && tool/brand_icons.sh
//
// test/brand_icons_issue156_test.dart checks the committed files against
// this list: their sizes, their colours and where the logo is.
//
// The look (kit README "Logo" and "The idea in one line"): the logo in its
// orange #FE7300 on the near-black shell plate (core_ui RvmBrand). The
// logo is never stretched, outlined or given the fade, and keeps clear
// space the height of its "r" on every side; the "r" is as tall as the
// whole wordmark, so the clear space is the logo's height.

import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';

/// How one icon is drawn.
enum BrandIconKind {
  /// Android 8+ adaptive icon, foreground layer: the orange logo on a
  /// transparent 108 dp square; the launcher puts it on the plate colour
  /// (`@color/ic_launcher_background`) and masks it.
  adaptiveForeground,

  /// Android 13+ themed icon layer: the logo's silhouette; the launcher
  /// reads only its alpha and tints it.
  adaptiveMonochrome,

  /// Android 7 (API 24 and 25, the app's minSdk) launcher icon: a rounded
  /// square plate, 38 of 48 dp, on a transparent square.
  legacySquare,

  /// Android 7.1 round launcher icon: a plate 44 of 48 dp across.
  legacyRound,

  /// The notification's small icon: the logo's silhouette across the
  /// 22 dp live area of the 24 dp status-bar icon. Android reads only its
  /// alpha: white in the status bar, the notification accent
  /// (RvmBrand.notificationTint) in the notification itself.
  notificationSmall,

  /// iOS app icon: the whole square is the plate, with no transparency
  /// (iOS rounds the corners itself; the App Store icon may have no alpha).
  iosFull,
}

/// How the finishing step writes the drawn PNG.
enum BrandIconFormat {
  /// Lossless WebP with alpha (the Android mipmaps, as before).
  webp,

  /// PNG with alpha.
  png,

  /// PNG with no alpha channel (iOS app icons).
  pngOpaque,
}

/// One icon file: its path from the app's directory, its width and height
/// in pixels, and how it is drawn and written.
class BrandIcon {
  const BrandIcon(this.path, this.size, this.kind, this.format);

  final String path;
  final int size;
  final BrandIconKind kind;
  final BrandIconFormat format;

  /// Whether the logo is drawn in its own colour on the plate (the
  /// silhouettes are white on nothing).
  bool get hasPlate =>
      kind != BrandIconKind.adaptiveForeground &&
      kind != BrandIconKind.adaptiveMonochrome &&
      kind != BrandIconKind.notificationSmall;

  /// Whether the logo is the white silhouette.
  bool get isSilhouette =>
      kind == BrandIconKind.adaptiveMonochrome ||
      kind == BrandIconKind.notificationSmall;

  /// The plate's rectangle and corner radius, in pixels (null when the icon
  /// has none).
  ({double left, double top, double side, double radius})? get plate {
    final dp = size / 48; // pixels per dp on a 48 dp launcher icon
    return switch (kind) {
      BrandIconKind.legacySquare => (
          left: 5 * dp,
          top: 5 * dp,
          side: 38 * dp,
          radius: 3 * dp
        ),
      BrandIconKind.legacyRound => (
          left: 2 * dp,
          top: 2 * dp,
          side: 44 * dp,
          radius: 22 * dp
        ),
      BrandIconKind.iosFull => (
          left: 0,
          top: 0,
          side: size.toDouble(),
          radius: 0
        ),
      _ => null,
    };
  }

  /// The logo's width in pixels.
  ///
  /// The adaptive layers set the rule: the logo with its clear space fits
  /// the 66 dp circle every launcher mask keeps (Android's safe zone, in the
  /// 72 dp of the 108 dp layer a launcher shows), which makes it 39.4 dp
  /// wide, about 55 % of the 72 dp shown. Every plate gets the same share
  /// of its own width ([logoShareOfPlate]), so the logo looks the same size
  /// on every plate and its clear space fits there too.
  ///
  /// The status-bar icon instead fills its 22 dp live area (Material's
  /// system icon grid): at 24 dp the logo is already 5.5 dp high, and the
  /// phone, not the app, places it among other icons.
  double get logoWidth {
    final dp = size / 108; // pixels per dp on a 108 dp adaptive layer
    return switch (kind) {
      BrandIconKind.adaptiveForeground ||
      BrandIconKind.adaptiveMonochrome =>
        logoWidthInCircle(66 * dp),
      BrandIconKind.notificationSmall => size * 22 / 24,
      _ => plate!.side * logoShareOfPlate,
    };
  }

  /// The logo's height in pixels (it is never stretched).
  double get logoHeight => logoWidth / RvmLogo.aspectRatio;

  /// The logo's top-left corner: it is centred.
  ({double left, double top}) get logoOrigin =>
      (left: (size - logoWidth) / 2, top: (size - logoHeight) / 2);
}

/// The widest logo whose clear space (its own height on every side) fits
/// inside a circle [diameter] across, centred on the logo.
double logoWidthInCircle(double diameter) {
  // The logo and its clear space make a box (1 + 2/a) w wide and 3w/a high
  // (a = the logo's aspect ratio); its corner must reach no further than
  // the circle's radius.
  const a = RvmLogo.aspectRatio;
  final halfDiagonalPerWidth =
      math.sqrt(math.pow(0.5 + 1 / a, 2) + math.pow(1.5 / a, 2));
  return diameter / 2 / halfDiagonalPerWidth;
}

/// The logo's width as a share of the plate it sits on: its width in the
/// 66 dp safe circle over the 72 dp a launcher shows (about 0.55).
final double logoShareOfPlate = logoWidthInCircle(66) / 72;

const _res = 'android/app/src/main/res';
const _appIcon = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';

/// Android's density buckets and their scale from mdpi.
const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

/// The iOS icon sizes in points and their scales: every entry of
/// AppIcon.appiconset/Contents.json (iPhone, iPad and the App Store).
const _iosIcons = [
  ('20x20', 20.0, 1),
  ('20x20', 20.0, 2),
  ('20x20', 20.0, 3),
  ('29x29', 29.0, 1),
  ('29x29', 29.0, 2),
  ('29x29', 29.0, 3),
  ('40x40', 40.0, 1),
  ('40x40', 40.0, 2),
  ('40x40', 40.0, 3),
  ('60x60', 60.0, 2),
  ('60x60', 60.0, 3),
  ('76x76', 76.0, 1),
  ('76x76', 76.0, 2),
  ('83.5x83.5', 83.5, 2),
  ('1024x1024', 1024.0, 1),
];

/// Every icon file the app ships, under the names the platform projects
/// already use (AndroidManifest.xml, mipmap-anydpi-v26/*.xml, keep.xml,
/// push_service.dart, Contents.json).
final List<BrandIcon> brandIcons = [
  for (final MapEntry(key: bucket, value: scale) in _densities.entries) ...[
    BrandIcon('$_res/mipmap-$bucket/ic_launcher.webp', (48 * scale).round(),
        BrandIconKind.legacySquare, BrandIconFormat.webp),
    BrandIcon('$_res/mipmap-$bucket/ic_launcher_round.webp',
        (48 * scale).round(), BrandIconKind.legacyRound, BrandIconFormat.webp),
    BrandIcon(
        '$_res/mipmap-$bucket/ic_launcher_foreground.webp',
        (108 * scale).round(),
        BrandIconKind.adaptiveForeground,
        BrandIconFormat.webp),
    BrandIcon(
        '$_res/mipmap-$bucket/ic_launcher_monochrome.webp',
        (108 * scale).round(),
        BrandIconKind.adaptiveMonochrome,
        BrandIconFormat.webp),
  ],
  // The status-bar icon, 24 dp at xxxhdpi in drawable-nodpi (as before).
  const BrandIcon('$_res/drawable-nodpi/ic_notification.png', 96,
      BrandIconKind.notificationSmall, BrandIconFormat.png),
  // The picture on the right of a notification with no image of its own:
  // the launcher icon (push_service.dart `ic_notification_large`).
  const BrandIcon('$_res/drawable-nodpi/ic_notification_large.png', 192,
      BrandIconKind.legacySquare, BrandIconFormat.png),
  for (final (name, points, scale) in _iosIcons)
    BrandIcon(
        '$_appIcon/Icon-App-$name@${scale}x.png',
        (points * scale).round(),
        BrandIconKind.iosFull,
        BrandIconFormat.pngOpaque),
];
