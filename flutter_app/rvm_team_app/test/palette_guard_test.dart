import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Files that still keep a literal colour (rvm-ds@1 flip, team_app #156):
///  * the shell header band (the remapped `RvmColors.ironwood`) and the
///    white content drawn on it, until the header pass (build plan step 9);
///  * the fixed-dark image cropper;
///  * medal/celebration artwork that is the same in both themes;
///  * the notification small-icon tint and the TEST SERVER ribbon;
///  * the old warm tints the screen passes replace (plan steps 14-30).
///
/// The list only shrinks: a file leaves it once it has no literal left
/// (wall_widgets, punch_screen, outcome_sheet and id_card_screen left at the
/// flip). Every other file must use `context.palette` or `ColorScheme`: no
/// `RvmColors` (its legacy names hold light values that do not follow dark
/// mode), no `Color(0x..)`, `Color.fromARGB/fromRGBO` or `Colors.*` other
/// than `Colors.transparent`, and no `Theme.cardColor` (read the palette).
const _allowList = {
  'lib/app_feedback.dart',
  'lib/features/auth/splash_screen.dart',
  'lib/features/home/home_screen.dart',
  'lib/features/me/bank_details_screen.dart',
  'lib/features/me/profile_screen.dart',
  'lib/features/requests/approvals_screen.dart',
  'lib/features/requests/requests_screen.dart',
  'lib/features/shell/team_shell.dart',
  'lib/main.dart',
  'lib/push/push_service.dart',
  'lib/widgets/badge_kit.dart',
  'lib/widgets/env_ribbon.dart',
  'lib/widgets/image_crop_screen.dart',
  'lib/widgets/team_header.dart',
  'lib/widgets/team_kit.dart',
};

/// Every colour token on a line: a literal, a legacy `RvmColors` constant,
/// a Material `Colors` constant or the theme's card colour.
final _colourToken = RegExp(
    r'RvmColors\.\w+|Color\(0x|Color\.from(ARGB|RGBO)\b|\bColors\.\w+|\.cardColor\b');

/// The one token every file may use.
const _allowedTokens = {'Colors.transparent'};

/// Whether [line] has a colour token that is not allowed.
bool _offends(String line) => _colourToken
    .allMatches(line)
    .any((m) => !_allowedTokens.contains(m.group(0)));

void main() {
  test('no raw colours outside the palette allow-list', () {
    final root = Directory('lib');
    expect(root.existsSync(), isTrue, reason: 'run from rvm_team_app');
    final offenders = <String>[];
    for (final entity in root.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll('\\', '/');
      if (_allowList.contains(path)) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_offends(lines[i])) {
          offenders.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'Use context.palette or ColorScheme:\n${offenders.join('\n')}');
  });

  test('every allow-listed file still needs its place', () {
    // A file with no literal colour left must leave the list, so the list
    // shrinks as the re-theme cleans each file (team_app #156).
    final stale = [
      for (final path in _allowList)
        if (!File(path).existsSync() ||
            !File(path).readAsLinesSync().any(_offends))
          path,
    ];
    expect(stale, isEmpty, reason: 'Remove from _allowList: $stale');
  });

  test('the guard sees every kind of raw colour', () {
    for (final line in [
      "color: RvmColors.ironwood,",
      "color: RvmColors.white,",
      "color: const Color(0xFF7C7C7C),",
      "color: Color.fromARGB(255, 0, 0, 0),",
      "color: Color.fromRGBO(0, 0, 0, 1),",
      "color: Colors.white,",
      "color: Colors.black.withValues(alpha: 0.2),",
      "color: Theme.of(context).cardColor,",
      "color: Colors.transparent, border: Border.all(color: Colors.white),",
    ]) {
      expect(_offends(line), isTrue, reason: line);
    }
    for (final line in [
      "color: Colors.transparent,",
      "color: p.card,",
      "color: context.palette.shell,",
      "color: scheme.primary,",
    ]) {
      expect(_offends(line), isFalse, reason: line);
    }
  });
}
