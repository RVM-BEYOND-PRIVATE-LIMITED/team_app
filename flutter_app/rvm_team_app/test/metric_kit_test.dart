// team_app #157, build plan M2: the kit metric components' behaviour that is
// not a picture. The motion itself is core_ui's (metrics_test.dart); these
// check the meanings the kit layer adds: a change line is a fact, a
// countdown turns only at the caller's threshold, and the status chips take
// their level from real state.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/scorecards/score_state.dart';
import 'package:rvm_team_app/widgets/metric_kit.dart';
import 'package:rvm_team_app/widgets/team_kit.dart' hide TeamMetricTile;

final _theme = RvmTheme.light();

Widget _app(Widget child) => MaterialApp(
      theme: _theme,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('TeamMetricChange', () {
    test('names the change against the previous period', () {
      expect(const TeamMetricChange(previous: 15, period: 'October')
          .describe(18), '+3 vs October');
      expect(const TeamMetricChange(previous: 6, period: 'October')
          .describe(4), '−2 vs October');
      expect(const TeamMetricChange(previous: 6, period: 'October')
          .describe(6), 'Same as October');
      expect(const TeamMetricChange(previous: 85, period: 'October', unit: ' pts')
          .describe(82.5), '−2.5 pts vs October');
    });

    test('direction is up, down or level, never a verdict', () {
      expect(const TeamMetricChange(previous: 1, period: 'x').direction(3), 1);
      expect(const TeamMetricChange(previous: 3, period: 'x').direction(1), -1);
      expect(const TeamMetricChange(previous: 2, period: 'x').direction(2), 0);
    });
  });

  group('TeamMetricTile', () {
    testWidgets('shows the label and no change line without a real previous',
        (tester) async {
      await tester.pumpWidget(_app(
          const TeamMetricTile(
              value: 7,
              label: 'Absent',
              tone: TeamPillTone.danger,
              key: ValueKey('tile'))));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('ABSENT'), findsOneWidget);
      expect(find.textContaining('vs '), findsNothing);
    });

    testWidgets('shows the change line only when it is given', (tester) async {
      await tester.pumpWidget(_app(const TeamMetricTile(
        value: 18,
        label: 'Present',
        tone: TeamPillTone.success,
        change: TeamMetricChange(previous: 15, period: 'October'),
        key: ValueKey('tile'),
      )));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('+3 vs October'), findsOneWidget);
    });
  });

  group('TeamCountdownChip', () {
    test('a countdown turns at the threshold the caller gives, and not '
        'before', () {
      final chip = TeamCountdownChip(
        until: DateTime(2026, 11, 25, 10),
        dangerWithin: const Duration(seconds: 10),
      );
      expect(chip.dangerAt(const Duration(seconds: 11)), isFalse);
      expect(chip.dangerAt(const Duration(seconds: 10)), isTrue);
      expect(chip.dangerAt(const Duration(seconds: 1)), isTrue);
    });

    test('a running clock turns after the caller\'s threshold', () {
      final chip = TeamCountdownChip.elapsed(
        since: DateTime(2026, 11, 25, 10),
        dangerAfter: const Duration(minutes: 10),
      );
      expect(chip.dangerAt(const Duration(minutes: 9, seconds: 59)), isFalse);
      expect(chip.dangerAt(const Duration(minutes: 10)), isTrue);
    });

    test('no threshold, no colour: the app invents none', () {
      final chip =
          TeamCountdownChip(until: DateTime(2026, 11, 25, 10));
      expect(chip.dangerAt(const Duration(seconds: 1)), isFalse);
    });
  });

  group('TeamStatusChips', () {
    test('good, warning, bad and unknown come from real state', () {
      final ok = TeamStatusChips.punch(
        online: true,
        thisPhone: 'own',
        accuracyMeters: 8,
        maxAccuracyMeters: 50,
        distanceMeters: 120,
        radiusMeters: 200,
      );
      expect(ok.chips.map((c) => c.level),
          everyElement(TeamStatusLevel.ok));

      final warning = TeamStatusChips.punch(
        online: true,
        thisPhone: 'own',
        accuracyMeters: 80,
        maxAccuracyMeters: 50,
        distanceMeters: 120,
        radiusMeters: 200,
      );
      expect(warning.chips.first.level, TeamStatusLevel.warning);
      expect(warning.chips.last.level, TeamStatusLevel.ok);

      final bad = TeamStatusChips.punch(
        online: false,
        thisPhone: 'other',
        locationFailed: true,
        distanceMeters: 410,
        radiusMeters: 200,
      );
      expect(bad.chips.map((c) => c.level), [
        TeamStatusLevel.bad, // no fix
        TeamStatusLevel.bad, // another person's phone
        TeamStatusLevel.bad, // offline
        TeamStatusLevel.bad, // outside
      ]);

      final unknown = TeamStatusChips.punch(online: true);
      expect(unknown.chips.map((c) => c.level), [
        TeamStatusLevel.info, // GPS not checked
        TeamStatusLevel.info, // phone not checked
        TeamStatusLevel.ok, // online
        TeamStatusLevel.info, // distance not measured
      ]);
    });

    test('a missing server limit or geofence is not judged', () {
      final noLimit = TeamStatusChips.punch(
        online: true,
        thisPhone: 'own',
        accuracyMeters: 900,
        distanceMeters: 10,
        radiusMeters: 200,
      );
      expect(noLimit.chips.first.level, TeamStatusLevel.info);
      final noGeofence = TeamStatusChips.punch(
        online: true,
        thisPhone: 'own',
        geofenceConfigured: false,
      );
      expect(noGeofence.chips.last.level, TeamStatusLevel.info);
    });
  });

  group('the scorecard grid and the leaderboard', () {
    testWidgets('a number the server did not have is a dash, with its state',
        (tester) async {
      await tester.pumpWidget(_app(const TeamScorecardGrid(rows: [
        TeamScoreRow(name: 'Sector 14', cells: [
          TeamScoreCell(
              label: 'Attendance',
              value: null,
              state: ScoreState.none),
        ]),
      ])));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Sector 14'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      expect(find.text('No target'), findsOneWidget);
    });

    testWidgets('a leaderboard row draws a dash for a missing value',
        (tester) async {
      await tester.pumpWidget(_app(const TeamLeaderboardRow(
        rank: 3,
        name: 'Rohit Verma',
        value: null,
        fraction: 0,
        subtitle: 'Quiz accuracy',
        key: ValueKey('row'),
      )));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Rohit Verma'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
    });
  });
}
