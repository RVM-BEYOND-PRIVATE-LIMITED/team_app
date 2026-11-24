// team_app #156 "Fonts": Outfit, Inter, JetBrains Mono and Noto Sans
// Devanagari are bundled (subset, only the weights the kit uses) with their
// licences, the licences reach LicenseRegistry, and Plus Jakarta Sans is gone.

import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/font_licenses.dart';

/// family -> weight -> asset, as tool/subset_fonts.sh writes them.
const _expected = <String, Map<int, String>>{
  'Outfit': {600: 'assets/fonts/Outfit-SemiBold.ttf'},
  'Inter': {
    400: 'assets/fonts/Inter-Regular.ttf',
    500: 'assets/fonts/Inter-Medium.ttf',
    600: 'assets/fonts/Inter-SemiBold.ttf',
    700: 'assets/fonts/Inter-Bold.ttf',
    800: 'assets/fonts/Inter-ExtraBold.ttf',
  },
  'JetBrains Mono': {
    500: 'assets/fonts/JetBrainsMono-Medium.ttf',
    700: 'assets/fonts/JetBrainsMono-Bold.ttf',
  },
  'Noto Sans Devanagari': {
    500: 'assets/fonts/NotoSansDevanagari-Medium.ttf',
    600: 'assets/fonts/NotoSansDevanagari-SemiBold.ttf',
    700: 'assets/fonts/NotoSansDevanagari-Bold.ttf',
  },
};

/// The `flutter: fonts:` block of pubspec.yaml: family -> weight -> asset.
Map<String, Map<int, String>> _pubspecFonts() {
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

/// The TrueType tables of [bytes]: tag -> (offset, length).
Map<String, (int, int)> _tables(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  expect(data.getUint32(0), 0x00010000, reason: 'a TrueType font');
  final count = data.getUint16(4);
  return {
    for (var i = 0; i < count; i++)
      String.fromCharCodes(bytes.sublist(12 + 16 * i, 16 + 16 * i)): (
        data.getUint32(12 + 16 * i + 8),
        data.getUint32(12 + 16 * i + 12),
      ),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pubspec bundles exactly the kit fonts and weights', () {
    expect(_pubspecFonts(), _expected);
  });

  test('the family names are the ones core_ui RvmType asks for', () {
    expect(_expected.keys, [
      RvmType.displayFamily,
      RvmType.bodyFamily,
      RvmType.monoFamily,
      RvmType.devanagariFamily,
    ]);
    expect(RvmType.fallback, [RvmType.devanagariFamily]);
  });

  test('each file is a static instance of its declared weight', () {
    _expected.forEach((family, weights) {
      weights.forEach((weight, path) {
        final bytes = File(path).readAsBytesSync();
        final tables = _tables(bytes);
        expect(tables.containsKey('fvar'), isFalse,
            reason: '$path must not be a variable font');
        expect(tables.keys, containsAll(['cmap', 'glyf', 'OS/2', 'name']));
        final (os2, _) = tables['OS/2']!;
        final weightClass = ByteData.sublistView(bytes).getUint16(os2 + 4);
        expect(weightClass, weight, reason: path);
        // Subset: well under the size of the google/fonts variable files.
        expect(bytes.length, lessThan(200 * 1024), reason: path);
      });
    });
  });

  test('Plus Jakarta Sans is gone', () {
    final files = Directory('assets/fonts')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .toList();
    expect(files.where((f) => f.contains('Jakarta')), isEmpty);
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('Jakarta')));
    expect(RvmType.family, isNot(contains('Jakarta')));
  });

  test('each family ships its SIL Open Font License', () {
    expect(fontLicenseAssets.keys, _expected.keys);
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('    - assets/fonts/licenses/\n'));
    fontLicenseAssets.forEach((family, path) {
      final text = File(path).readAsStringSync();
      expect(text, startsWith('Copyright '), reason: path);
      expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'),
          reason: path);
    });
  });

  test('fontLicenses reads one entry per family from the asset bundle',
      () async {
    final entries = await fontLicenses(rootBundle).toList();
    expect(entries.map((e) => e.packages.single), _expected.keys);
    for (final entry in entries) {
      final text = entry.paragraphs.map((p) => p.text).join('\n');
      expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    }
  });

  test('main() registers the font licences with LicenseRegistry', () async {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('registerFontLicenses();'));

    registerFontLicenses();
    registerFontLicenses(); // a second call adds nothing
    final fontEntries = await LicenseRegistry.licenses
        .where((e) => fontLicenseAssets.containsKey(e.packages.first))
        .toList();
    expect(fontEntries.map((e) => e.packages.single), _expected.keys);
  });
}
