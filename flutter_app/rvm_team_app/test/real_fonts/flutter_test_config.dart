import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/bundled_fonts.dart';

/// The tests in this folder draw text in the app's bundled fonts, not the
/// FlutterTest font the rest of the suite uses, so they measure real text
/// (team_app #156). This config applies only to this folder and below.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadBundledFonts();
  await testMain();
}
