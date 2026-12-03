import 'dart:io';

import 'package:flutter/services.dart';

/// The `flutter: fonts:` block of pubspec.yaml: family -> weight -> asset.
/// Read from the app folder, where `flutter test` runs.
Map<String, Map<int, String>> pubspecFonts() {
  final fonts = <String, Map<int, String>>{};
  String? family;
  String? asset;
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    final f = RegExp(r'^\s*- family:\s*(.+?)\s*$').firstMatch(line);
    final a = RegExp(r'^\s*- asset:\s*(.+?)\s*$').firstMatch(line);
    final w = RegExp(r'^\s*weight:\s*(\d+)\s*$').firstMatch(line);
    if (f != null) {
      family = f.group(1);
      fonts[family!] = {};
    } else if (a != null) {
      asset = a.group(1);
    } else if (w != null && family != null && asset != null) {
      fonts[family]![int.parse(w.group(1)!)] = asset;
      asset = null;
    }
  }
  return fonts;
}

/// Registers every bundled font (pubspec `fonts:`) with the engine under its
/// family name, read from the test asset bundle, so text draws in Outfit,
/// Inter, JetBrains Mono and Noto Sans Devanagari instead of the FlutterTest
/// font. Call it from a folder's flutter_test_config.dart, before the tests:
/// that config applies only to its folder, so every other test keeps the
/// test font and its layout numbers (build plan section 7, "Goldens").
Future<void> loadBundledFonts() async {
  final fonts = pubspecFonts();
  if (fonts.isEmpty) throw StateError('No fonts in pubspec.yaml');
  for (final MapEntry(key: family, value: weights) in fonts.entries) {
    final loader = FontLoader(family);
    for (final asset in weights.values) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}
