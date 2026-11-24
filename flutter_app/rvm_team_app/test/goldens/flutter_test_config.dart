import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/bundled_fonts.dart';

/// The golden tests in this folder (team_app #156, build plan section 7 and
/// step 7) draw in the app's bundled fonts and the real Material icons, so
/// the images show what a phone shows: Outfit, Inter, JetBrains Mono and
/// Noto Sans Devanagari instead of the FlutterTest font's boxes. This config
/// applies only to this folder and below; every other test keeps the test
/// font and its layout numbers.
///
/// The images were made with the local Flutter 3.35.7 on Linux
/// (`flutter test --update-goldens test/goldens`), the SDK and OS of the CI
/// job (.github/workflows/flutter.yml), which compares them in its normal
/// `flutter test` run. Docker was not used (no multi-GB image pull).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadBundledFonts();
  // The Material icon font the app ships (`uses-material-design: true`).
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  await testMain();
}
