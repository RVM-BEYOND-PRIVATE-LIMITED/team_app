// team_app #157, build plan M2: the kit's metric components — the metric
// tile with and without a real previous period, the scorecard grid, the
// leaderboard row, the countdown chip (count down and up, inside and past a
// caller's threshold) and the punch status chips — at 320 px, text x1 and
// x3, light and dark, at rest, part way through the first move and under
// reduce motion (metric_frames.dart). The values are sample values for the
// pictures only; the /dev/metrics demo shows the server's.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:rvm_team_app/features/scorecards/score_state.dart';
import 'package:rvm_team_app/widgets/metric_kit.dart';
import 'package:rvm_team_app/widgets/team_kit.dart' hide TeamMetricTile;

import 'golden_matrix.dart' show caption;
import 'metric_frames.dart';

/// A fixed clock, so a countdown draws the same image on every run.
final _now = DateTime(2026, 11, 25, 10);

List<Widget> _sheet(BuildContext context) {
  final p = context.palette;
  return [
    caption(context, 'metric tile: plain, good, warning, bad'),
    Wrap(
      spacing: RvmSpacing.sm,
      runSpacing: RvmSpacing.sm,
      children: const [
        TeamMetricTile(value: 18, label: 'Present'),
        TeamMetricTile(value: 2, label: 'Half-day', tone: TeamPillTone.warning),
        TeamMetricTile(value: 4, label: 'Absent', tone: TeamPillTone.danger),
        TeamMetricTile(value: 6, label: 'Off-days', tone: TeamPillTone.info),
      ],
    ),
    caption(context, 'metric tile: a real change against last month'),
    Wrap(
      spacing: RvmSpacing.sm,
      runSpacing: RvmSpacing.sm,
      children: [
        TeamMetricTile(
          value: 18,
          label: 'Present',
          tone: TeamPillTone.success,
          change: const TeamMetricChange(previous: 15, period: 'October'),
        ),
        TeamMetricTile(
          value: 4,
          label: 'Absent',
          tone: TeamPillTone.danger,
          change: const TeamMetricChange(previous: 6, period: 'October'),
        ),
        TeamMetricTile(
          value: 82.5,
          label: 'Attendance',
          format: const RvmCountFormat.percent(decimals: 1),
          unit: 'this month',
          change: const TeamMetricChange(
              previous: 85, period: 'October', unit: ' pts'),
        ),
        const TeamMetricTile(
          value: 12345600,
          label: 'Collected',
          format: RvmCountFormat.paise(),
        ),
      ],
    ),
    caption(context, 'scorecard grid: a branch per row, the server state'),
    const TeamScorecardGrid(rows: [
      TeamScoreRow(name: 'Sector 14', cells: [
        TeamScoreCell(
            label: 'Attendance',
            value: 92.4,
            format: RvmCountFormat.percent(decimals: 1),
            state: ScoreState.green),
        TeamScoreCell(label: 'Dropouts', value: 7, state: ScoreState.red),
        TeamScoreCell(label: 'Collections', value: null, state: ScoreState.none),
      ]),
      TeamScoreRow(name: 'Sector 22', cells: [
        TeamScoreCell(
            label: 'Attendance',
            value: 78.1,
            format: RvmCountFormat.percent(decimals: 1),
            state: ScoreState.red),
        TeamScoreCell(label: 'Dropouts', value: 2, state: ScoreState.green),
        TeamScoreCell(label: 'Collections', value: 2460000,
            format: RvmCountFormat.paise(), state: ScoreState.green),
      ]),
    ]),
    caption(context, 'leaderboard: plain words and a 40 px avatar'),
    TeamCard(
      padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.s3),
      child: Column(children: [
        for (final (rank, name, value) in const [
          (1, 'Aarav Sharma', 96.0),
          (2, 'Nisha Kumari', 91.5),
          (3, 'Rohit Verma', null),
        ])
          TeamLeaderboardRow(
            rank: rank,
            name: name,
            value: value,
            fraction: (value ?? 0) / 100,
            format: const RvmCountFormat.percent(decimals: 1),
            subtitle: 'Quiz accuracy',
          ),
      ]),
    ),
    caption(context, 'countdown chip: count down, and count up, in and past '
        'the threshold the caller gives'),
    Wrap(
      spacing: RvmSpacing.sm,
      runSpacing: RvmSpacing.sm,
      children: [
        TeamCountdownChip(
          until: _now.add(const Duration(minutes: 3)),
          label: 'Next punch in',
          now: () => _now,
        ),
        TeamCountdownChip(
          until: _now.add(const Duration(seconds: 9)),
          label: 'Quiz',
          dangerWithin: const Duration(seconds: 10),
          now: () => _now,
        ),
        TeamCountdownChip.elapsed(
          since: _now.subtract(const Duration(minutes: 2, seconds: 14)),
          label: 'Form open',
          dangerAfter: const Duration(minutes: 10),
          now: () => _now,
        ),
        TeamCountdownChip.elapsed(
          since: _now.subtract(const Duration(minutes: 11, seconds: 32)),
          label: 'Form open',
          dangerAfter: const Duration(minutes: 10),
          now: () => _now,
        ),
      ],
    ),
    caption(context, 'punch status chips: good, warning, bad, not known'),
    TeamStatusChips.punch(
      online: true,
      thisPhone: 'own',
      accuracyMeters: 8,
      maxAccuracyMeters: 50,
      distanceMeters: 120,
      radiusMeters: 200,
    ),
    const SizedBox(height: RvmSpacing.sm),
    TeamStatusChips.punch(
      online: true,
      thisPhone: 'own',
      accuracyMeters: 80,
      maxAccuracyMeters: 50,
      distanceMeters: 410,
      radiusMeters: 200,
    ),
    const SizedBox(height: RvmSpacing.sm),
    TeamStatusChips.punch(
      online: false,
      thisPhone: 'other',
      locating: true,
      distanceMeters: 410,
      radiusMeters: 200,
    ),
    const SizedBox(height: RvmSpacing.sm),
    TeamStatusChips.punch(
      online: true,
      canRegister: true,
      locationFailed: true,
      geofenceConfigured: false,
    ),
    const SizedBox(height: RvmSpacing.sm),
    Text('A metric never colours a number the caller did not judge; the '
        'change line is a fact, never a verdict.',
        style: RvmType.caption.copyWith(color: p.textMuted)),
  ];
}

void main() {
  metricMatrix('metric_kit', _sheet);
}
