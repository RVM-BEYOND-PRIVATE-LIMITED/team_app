import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/bundled_fonts.dart';

/// A golden comparator with a small tolerance (Flutter's own example,
/// `packages/flutter_test/lib/src/goldens.dart`). The same Flutter tag draws
/// text slightly differently on the CI image and on a developer's Linux
/// host (font fallback for the few glyphs no bundled font carries), which
/// moved single rows by under 1% of the pixels. A zero-tolerance comparator
/// turned that into a red build on every PR. Everything above 1% still fails.
class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile,
      {required this.precisionTolerance});

  /// How much the golden image may differ from the test image, 0 to 1.
  final double precisionTolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    final passed =
        result.passed || result.diffPercent <= precisionTolerance;
    if (passed) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}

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
  // 1%: under the 0.71% the CI font fallback moved these images.
  goldenFileComparator = _TolerantGoldenComparator(
    Uri.parse('test/goldens/flutter_test_config.dart'),
    precisionTolerance: 0.01,
  );
  await testMain();
}
