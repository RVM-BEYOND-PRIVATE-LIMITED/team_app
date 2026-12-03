// team_app #156 "Fonts": Outfit, Inter, JetBrains Mono and Noto Sans
// Devanagari are bundled (subset, only the weights the kit uses) with their
// licences, the licences reach LicenseRegistry, and Plus Jakarta Sans is gone.

import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/font_licenses.dart';

import 'support/bundled_fonts.dart';
import 'support/source_scan.dart';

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

/// The code points [bytes] maps to a glyph, from its Unicode cmap
/// subtables (platform 0, or platform 3 encoding 1 or 10) in format 4 or 12.
Set<int> _codePoints(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final (cmap, _) = _tables(bytes)['cmap']!;
  final points = <int>{};
  var read = 0;
  for (var i = 0; i < data.getUint16(cmap + 2); i++) {
    final record = cmap + 4 + 8 * i;
    final platform = data.getUint16(record);
    final encoding = data.getUint16(record + 2);
    if (!(platform == 0 ||
        (platform == 3 && (encoding == 1 || encoding == 10)))) {
      continue;
    }
    final sub = cmap + data.getUint32(record + 4);
    switch (data.getUint16(sub)) {
      case 4:
        final segX2 = data.getUint16(sub + 6);
        final ends = sub + 14;
        final starts = ends + segX2 + 2;
        final deltas = starts + segX2;
        final rangeOffsets = deltas + segX2;
        for (var seg = 0; seg < segX2 ~/ 2; seg++) {
          final start = data.getUint16(starts + 2 * seg);
          final end = data.getUint16(ends + 2 * seg);
          final delta = data.getInt16(deltas + 2 * seg);
          final rangeOffset = data.getUint16(rangeOffsets + 2 * seg);
          for (var c = start; c <= end && c != 0xFFFF; c++) {
            var glyph = c;
            if (rangeOffset != 0) {
              glyph = data.getUint16(
                  rangeOffsets + 2 * seg + rangeOffset + 2 * (c - start));
              if (glyph == 0) continue;
            }
            if ((glyph + delta) & 0xFFFF != 0) points.add(c);
          }
        }
        read++;
      case 12:
        for (var g = 0; g < data.getUint32(sub + 12); g++) {
          final group = sub + 16 + 12 * g;
          final start = data.getUint32(group);
          final end = data.getUint32(group + 4);
          final firstGlyph = data.getUint32(group + 8);
          for (var c = start; c <= end; c++) {
            if (firstGlyph + c - start != 0) points.add(c);
          }
        }
        read++;
    }
  }
  expect(read, greaterThan(0), reason: 'no Unicode cmap in format 4 or 12');
  return points;
}

/// The OpenType layout feature tags of [bytes]'s GSUB table.
Set<String> _gsubFeatures(Uint8List bytes) {
  final gsub = _tables(bytes)['GSUB'];
  if (gsub == null) return {};
  final data = ByteData.sublistView(bytes);
  final list = gsub.$1 + data.getUint16(gsub.$1 + 6);
  return {
    for (var i = 0; i < data.getUint16(list); i++)
      String.fromCharCodes(bytes.sublist(list + 2 + 6 * i, list + 6 + 6 * i)),
  };
}

/// Every non-ASCII character the app writes, as checked by hand on
/// 2026-11-24 in the string literals of rvm_team_app/lib and core_ui/lib
/// (emoji aside): · • … — – ’ “ ” → ± × and the rupee sign.
const _appPunctuation = <int>[
  0x00B7, 0x2022, 0x2026, 0x2014, 0x2013, 0x2019, 0x201C, 0x201D, //
  0x2192, 0x00B1, 0x00D7,
];
const _rupee = 0x20B9;

/// Emoji come from the phone's emoji font, not from the bundled ones.
bool _isEmoji(int c) =>
    c >= 0x1F000 || (c >= 0x2600 && c <= 0x27BF) || c == 0xFE0F || c == 0x200D;

Set<int> _familyPoints(String family) {
  // Every weight of a family is cut from the same subset, so each must
  // cover the same characters: intersect them.
  Set<int>? common;
  for (final path in _expected[family]!.values) {
    final points = _codePoints(File(path).readAsBytesSync());
    common = common == null ? points : common.intersection(points);
  }
  return common!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('glyph coverage of the subsets', () {
    const latinFamilies = ['Outfit', 'Inter', 'JetBrains Mono'];
    final ascii = [for (var c = 0x20; c <= 0x7E; c++) c];

    test('the cmap reader reads every weight', () {
      // Noto is cut to Devanagari only (tool/subset_fonts.sh): KA, not A.
      _expected.forEach((family, weights) {
        final sample = family == 'Noto Sans Devanagari' ? 0x0915 : 0x41;
        for (final path in weights.values) {
          final points = _codePoints(File(path).readAsBytesSync());
          expect(points, contains(sample), reason: path);
          expect(points.length, greaterThan(100), reason: path);
        }
      });
    });

    for (final family in latinFamilies) {
      test('$family covers ASCII and the punctuation the app uses', () {
        final points = _familyPoints(family);
        for (final c in [...ascii, ..._appPunctuation]) {
          expect(points, contains(c),
              reason: '$family is missing U+${_hex(c)}');
        }
      });
    }

    test('the rupee sign is in Inter and in the Devanagari fallback', () {
      expect(_familyPoints('Inter'), contains(_rupee));
      expect(_familyPoints('Noto Sans Devanagari'), contains(_rupee));
      // Outfit and JetBrains Mono have none; RvmType.fallback covers them.
      for (final family in latinFamilies) {
        expect(
            _familyPoints(family).contains(_rupee) ||
                _familyPoints(RvmType.fallback.single).contains(_rupee),
            isTrue,
            reason: family);
      }
    });

    test(
        'Noto Sans Devanagari covers the block, ZWNJ, ZWJ and the dotted '
        'circle', () {
      final points = _familyPoints('Noto Sans Devanagari');
      for (var c = 0x0900; c <= 0x097F; c++) {
        expect(points, contains(c), reason: 'missing U+${_hex(c)}');
      }
      for (final c in [0x200C, 0x200D, 0x25CC]) {
        expect(points, contains(c), reason: 'missing U+${_hex(c)}');
      }
    });

    test('tabular figures (tnum) survive in Inter and Outfit', () {
      for (final family in ['Inter', 'Outfit']) {
        for (final path in _expected[family]!.values) {
          expect(_gsubFeatures(File(path).readAsBytesSync()), contains('tnum'),
              reason: path);
        }
      }
    });

    test('every character in the app\'s strings is in Inter or the fallback',
        () {
      // A guard for new text: the fixed list above is today's; this reads
      // the string literals again (comments are not drawn).
      final inter = _familyPoints('Inter');
      final noto = _familyPoints('Noto Sans Devanagari');
      final sources = {
        ...libSources(),
        for (final f in dartFilesUnder('../packages/core_ui/lib'))
          slashes(f.path): f.readAsStringSync(),
      };
      expect(sources.length, greaterThan(100));
      final missing = <String>{};
      final seen = <int>{};
      sources.forEach((path, source) {
        for (final string in lex(source).strings) {
          for (final c in string.text.runes) {
            if (c <= 0x7E || _isEmoji(c)) continue;
            seen.add(c);
            if (!inter.contains(c) && !noto.contains(c)) {
              missing.add('U+${_hex(c)} in $path');
            }
          }
        }
      });
      expect(missing, isEmpty);
      expect(seen, containsAll([..._appPunctuation, _rupee]),
          reason: 'the scan finds today\'s characters');
    });
  });

  test('pubspec bundles exactly the kit fonts and weights', () {
    expect(pubspecFonts(), _expected);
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
      expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'), reason: path);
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

String _hex(int c) => c.toRadixString(16).toUpperCase().padLeft(4, '0');
