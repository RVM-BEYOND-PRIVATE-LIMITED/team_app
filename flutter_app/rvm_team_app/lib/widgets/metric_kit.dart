import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../features/scorecards/score_state.dart';
import '../features/scorecards/score_state_badge.dart';
// team_kit's TeamMetricTile is the first version (Punch's month tiles); this
// file's TeamMetricTile is #157's, which replaces it once the CEO approves.
// team_kit also exports team_buttons.dart and team_fit_text.dart.
import 'team_kit.dart' hide TeamMetricTile;

/// The #157 metric components (team_app #157; build plan section 8 and M2),
/// built on core_ui's RvmCountUpText, RvmProgressRing, RvmProgressBar and
/// RvmCountdown. They live in the /dev/metrics demo until Prakash brings
/// back the CEO's approval (#157: "Build them in a demo screen first");
/// no screen uses them yet.
///
/// Every number counts up on its first view and on a change of value,
/// never on a rebuild, and stands still under reduce motion (core_ui).

// ── metric tile ────────────────────────────────────────────────────────────

/// The real value of a tile's previous period, for its change line.
///
/// Give it only where the server answered for the previous period too (the
/// punch month and the leave month take `?month=`, the HOD overview takes
/// `?month=`); a tile with no real previous value has no change line.
@immutable
class TeamMetricChange {
  const TeamMetricChange({
    required this.previous,
    required this.period,
    this.unit = '',
  });

  /// The previous period's value, as the server sent it.
  final num previous;

  /// The previous period as the line names it: "October".
  final String period;

  /// After the difference: nothing for counts, " pts" for percentage
  /// points.
  final String unit;

  /// The change line for [value]: "+3 vs October", "−2.5 pts vs October",
  /// "Same as October". A change is a fact, not a verdict: it is never
  /// coloured good or bad (more absences and more present days both go up).
  String describe(num value) {
    final diff = value - previous;
    if (diff == 0) return 'Same as $period';
    final whole = value is int && previous is int;
    final size = whole ? '${diff.abs()}' : diff.abs().toStringAsFixed(1);
    if (size == '0.0') return 'Same as $period';
    return '${diff > 0 ? '+' : '−'}$size$unit vs $period';
  }

  /// Up, down or level, for the line's arrow.
  int direction(num value) => (value - previous).sign.toInt();
}

/// #157's metric tile (the second version of team_kit's [TeamMetricTile]):
/// the [value] in JetBrains Mono counting up (RvmCountUpText), an optional
/// [unit] in the muted caption, the [label] in upper case under it, and,
/// only when [change] is given, the change against the previous period.
///
/// The fill follows [tone] as a pill's does: [TeamPillTone.success] the
/// yellow tint (good news), [TeamPillTone.warning] the page in a yellow
/// outline, [TeamPillTone.danger] crimson on its tint; any other tone the
/// grey card. The caller picks the tone from a real threshold or a state
/// the server sent, never from the number alone.
///
/// It is one button when [onTap] is given, and one node for screen readers
/// ("18, PRESENT, +3 vs October").
class TeamMetricTile extends StatelessWidget {
  const TeamMetricTile({
    super.key,
    required this.value,
    required this.label,
    this.format = const RvmCountFormat.integer(),
    this.tone = TeamPillTone.neutral,
    this.unit,
    this.change,
    this.onTap,
  });

  final num value;
  final String label;
  final RvmCountFormat format;
  final TeamPillTone tone;
  final String? unit;

  /// The previous period, or null where there is no real one.
  final TeamMetricChange? change;
  final VoidCallback? onTap;

  /// The number: JetBrains Mono 700 at the kit's stat size, 30/34.
  static final valueStyle = RvmCountUpText.defaultStyle;

  /// The label: `.cap`, Inter 12/16 600, in upper case.
  static final labelStyle = RvmType.caption;

  /// Around the number and the words.
  static const padding = EdgeInsets.all(RvmSpacing.s3);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (fill, number, edge) = switch (tone) {
      TeamPillTone.success => (p.accentTint, p.text, null),
      TeamPillTone.warning => (p.bg, p.text, p.accent),
      TeamPillTone.danger => (p.dangerTint, p.danger, null),
      _ => (p.surface, p.text, null),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(RvmRadius.card),
      side:
          edge == null ? BorderSide.none : BorderSide(color: edge, width: 1.5),
    );
    final change = this.change;
    final muted = labelStyle.copyWith(color: p.textMuted);
    return MergeSemantics(
      child: Material(
        color: fill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: RvmCountUpText(
                        value,
                        format: format,
                        style: valueStyle.copyWith(color: number),
                      ),
                    ),
                    if (unit != null) ...[
                      const SizedBox(width: RvmSpacing.xs),
                      Flexible(child: Text(unit!, style: muted)),
                    ],
                  ],
                ),
                TeamFitText(label.toUpperCase(), style: muted),
                if (change != null) ...[
                  const SizedBox(height: RvmSpacing.xs),
                  _ChangeLine(change: change, value: value),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChangeLine extends StatelessWidget {
  const _ChangeLine({required this.change, required this.value});

  final TeamMetricChange change;
  final num value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = RvmType.caption.copyWith(color: p.textMuted);
    final icon = switch (change.direction(value)) {
      > 0 => Icons.arrow_upward_rounded,
      < 0 => Icons.arrow_downward_rounded,
      _ => Icons.remove_rounded,
    };
    final size = MediaQuery.textScalerOf(context).scale(14);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: size, color: p.textMuted),
          ),
        ),
        const SizedBox(width: 2),
        Expanded(child: Text(change.describe(value), style: style)),
      ],
    );
  }
}

// ── scorecard grid ─────────────────────────────────────────────────────────

/// One number of a [TeamScoreRow]: its [label], its [value] (null when the
/// server says it is not available, drawn as a dash) and the [state] the
/// server sent for it against its target.
@immutable
class TeamScoreCell {
  const TeamScoreCell({
    required this.label,
    required this.value,
    this.format = const RvmCountFormat.integer(),
    this.state = ScoreState.none,
  });

  final String label;
  final num? value;
  final RvmCountFormat format;
  final ScoreState state;
}

/// One row of a [TeamScorecardGrid]: a branch or a person and its numbers.
@immutable
class TeamScoreRow {
  const TeamScoreRow({required this.name, required this.cells});

  final String name;
  final List<TeamScoreCell> cells;
}

/// The scorecard grid (#157): one card per row (a branch, or a person when
/// the server sends people), its name as the h3, then each number as a kit
/// row: the label, the number counting up in JetBrains Mono and its state
/// chip (ScoreStateBadge: "On target", "Off target", "No target", with an
/// icon, so colour is never the only signal).
///
/// A phone is too narrow for a true table, so a row's numbers stack; where
/// a label and its number do not fit on one line (a small phone, large
/// text) the number and its chip go under the label instead of squeezing.
class TeamScorecardGrid extends StatelessWidget {
  const TeamScorecardGrid({super.key, required this.rows});

  final List<TeamScoreRow> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: RvmSpacing.s3),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TeamFitText(row.name,
                    style: RvmType.h3.copyWith(color: p.text)),
                const SizedBox(height: RvmSpacing.xs),
                for (final (j, cell) in row.cells.indexed)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: j == 0
                          ? null
                          : Border(top: BorderSide(color: p.border)),
                    ),
                    child: _ScoreCellRow(cell: cell),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ScoreCellRow extends StatelessWidget {
  const _ScoreCellRow({required this.cell});

  final TeamScoreCell cell;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final value = cell.value;
    final numberStyle = RvmType.body.copyWith(
      fontFamily: RvmType.monoFamily,
      fontWeight: FontWeight.w700,
      color: p.text,
    );
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              Text(cell.label, style: RvmType.bodySm.copyWith(color: p.text)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value == null)
                    Text('—', style: numberStyle)
                  else
                    Flexible(
                      child: RvmCountUpText(value,
                          format: cell.format,
                          style: numberStyle,
                          alignment: AlignmentDirectional.centerEnd),
                    ),
                  const SizedBox(width: RvmSpacing.sm),
                  Flexible(child: ScoreStateBadge(state: cell.state, dense: true)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── leaderboard row ────────────────────────────────────────────────────────

/// A leaderboard row (#157): the [rank] (the order the server sent; the app
/// never re-sorts), the person's avatar (initials; the quiz results carry
/// no photo), the name with an optional [subtitle], a value bar
/// (RvmProgressBar at [fraction] of the board's scale) and the [value]
/// counting up at the end. A kit list row: at least 56 high.
class TeamLeaderboardRow extends StatelessWidget {
  const TeamLeaderboardRow({
    super.key,
    required this.rank,
    required this.name,
    required this.value,
    required this.fraction,
    this.format = const RvmCountFormat.integer(),
    this.subtitle,
    this.photoUrl,
    this.state = RvmMetricState.info,
  });

  final int rank;
  final String name;

  /// The number shown; null draws a dash and an empty bar.
  final num? value;

  /// The bar's share, 0 to 1 (a percentage over 100, or the value over the
  /// board's largest).
  final double fraction;
  final RvmCountFormat format;
  final String? subtitle;
  final String? photoUrl;
  final RvmMetricState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mono = RvmType.label.copyWith(
      fontFamily: RvmType.monoFamily,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: p.text,
    );
    final value = this.value;
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 24),
                child: Text('$rank', style: mono, textAlign: TextAlign.center),
              ),
              const SizedBox(width: RvmSpacing.sm),
              TeamAvatar(
                  name: name, photoUrl: photoUrl, size: 40, twoInitials: true),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: RvmSpacing.sm,
                      runSpacing: RvmSpacing.xs / 2,
                      children: [
                        Text(name,
                            style: RvmType.body.copyWith(
                                fontWeight: FontWeight.w700,
                                color: p.text)),
                        if (value == null)
                          Text('—', style: mono)
                        else
                          RvmCountUpText(value,
                              format: format,
                              style: mono,
                              alignment: AlignmentDirectional.centerEnd),
                      ],
                    ),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    const SizedBox(height: RvmSpacing.xs + 2),
                    ExcludeSemantics(
                      child: RvmProgressBar(
                        value: value == null ? 0 : fraction,
                        state: state,
                        height: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── countdown chip ─────────────────────────────────────────────────────────

/// A countdown chip (#157): a kit pill with a timer icon, an optional
/// [label] and the time in JetBrains Mono, ticking once a second
/// (RvmCountdown). It turns crimson (crimson on its tint, with a warning
/// icon, so colour is not the only signal) inside a threshold the caller
/// gives: [dangerWithin] the end for a countdown, [dangerAfter] for a
/// running clock. Without a threshold it never turns: the chip invents
/// none. The change of colour takes 200 ms; under reduce motion it is
/// instant.
class TeamCountdownChip extends StatelessWidget {
  /// Counts down to [until] (quiz time left, the punch cooldown).
  const TeamCountdownChip({
    super.key,
    required DateTime this.until,
    this.label,
    this.dangerWithin,
    this.now = DateTime.now,
    this.onDone,
  })  : since = null,
        dangerAfter = null;

  /// Counts up from [since] (how long a CRM form has been open).
  const TeamCountdownChip.elapsed({
    super.key,
    required DateTime this.since,
    this.label,
    this.dangerAfter,
    this.now = DateTime.now,
  })  : until = null,
        dangerWithin = null,
        onDone = null;

  final DateTime? until;
  final DateTime? since;

  /// The words before the time ("Form", "Next punch in").
  final String? label;

  /// Crimson once this little time is left.
  final Duration? dangerWithin;

  /// Crimson once this much time has gone.
  final Duration? dangerAfter;
  final DateTime Function() now;
  final VoidCallback? onDone;

  /// Whether [time] (left, or gone) is past the caller's threshold.
  bool dangerAt(Duration time) => until != null
      ? (dangerWithin != null && time <= dangerWithin!)
      : (dangerAfter != null && time >= dangerAfter!);

  @override
  Widget build(BuildContext context) {
    Widget face(BuildContext context, Duration time) =>
        _CountdownFace(label: label, time: time, danger: dangerAt(time));
    return until != null
        ? RvmCountdown(until: until!, now: now, onDone: onDone, builder: face)
        : RvmCountdown.elapsed(since: since!, now: now, builder: face);
  }
}

class _CountdownFace extends StatelessWidget {
  const _CountdownFace(
      {required this.label, required this.time, required this.danger});

  final String? label;
  final Duration time;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onShell = TeamShellScope.of(context);
    final (bg, fg) = switch ((danger, onShell)) {
      (true, true) => (p.shellSurface2, p.dangerOnShell),
      (true, false) => (p.dangerTint, p.danger),
      (false, true) => (p.shellSurface2, p.onShell),
      (false, false) => (p.surface2, p.text),
    };
    final clock = RvmCountdown.clock(time);
    final words = RvmType.pill.copyWith(color: fg);
    final digits = words.copyWith(
      fontFamily: RvmType.monoFamily,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final iconSize = MediaQuery.textScalerOf(context).scale(13);
    return Semantics(
      label: '${label ?? 'Time'} $clock',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: RvmMotion.of(context, RvmMotion.base),
          curve: RvmMotion.curve,
          constraints: const BoxConstraints(minHeight: TeamPill.height),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(RvmRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(danger ? Icons.error_outline_rounded : Icons.timer_outlined,
                  size: iconSize, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text.rich(
                  TextSpan(children: [
                    if (label != null) TextSpan(text: '$label ', style: words),
                    TextSpan(text: clock, style: digits),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── status chips ───────────────────────────────────────────────────────────

/// How a status chip reads.
enum TeamStatusLevel {
  /// All right: the good-news pill (yellow tint, dark words) with a tick.
  ok,

  /// Needs a look: dark words in the yellow outline.
  warning,

  /// Blocks the punch: crimson on its tint.
  bad,

  /// Not known yet, or not judged: the grey pill.
  info,
}

/// One status chip: an [icon], short [label] words and its [level].
@immutable
class TeamStatusChip {
  const TeamStatusChip(
      {required this.icon, required this.label, required this.level});

  final IconData icon;
  final String label;
  final TeamStatusLevel level;
}

/// The punch status chips (#157): GPS, device, network and distance from
/// the centre, as kit pills that wrap onto more lines on a narrow phone or
/// at large text. The level's icon goes in front of each one, so colour is
/// never the only signal.
///
/// [TeamStatusChips.punch] builds the four from the punch screen's real
/// state; every threshold in it is the server's (its GPS accuracy limit and
/// the branch radius), none is the app's.
class TeamStatusChips extends StatelessWidget {
  const TeamStatusChips({super.key, required this.chips});

  /// The four punch chips:
  /// - GPS: the last fix's accuracy against the server's `max_accuracy_m`
  ///   (no limit sent: not judged), "no fix" when locating failed;
  /// - device: this phone's verdict from the server (`own`, `other`,
  ///   `revoked`, `unknown`) and whether it may still register;
  /// - network: the phone's connection;
  /// - distance: from the branch's geofence centre against its radius, or
  ///   that the geofence is not set.
  factory TeamStatusChips.punch({
    Key? key,
    required bool online,
    String? thisPhone,
    bool canRegister = false,
    double? accuracyMeters,
    double? maxAccuracyMeters,
    double? distanceMeters,
    double? radiusMeters,
    bool geofenceConfigured = true,
    bool locating = false,
    bool locationFailed = false,
  }) {
    final gps = switch (accuracyMeters) {
      _ when locating =>
        const TeamStatusChip(
            icon: Icons.gps_not_fixed_rounded,
            label: 'GPS…',
            level: TeamStatusLevel.info),
      _ when locationFailed => const TeamStatusChip(
          icon: Icons.gps_off_rounded,
          label: 'GPS: no fix',
          level: TeamStatusLevel.bad),
      null => const TeamStatusChip(
          icon: Icons.gps_not_fixed_rounded,
          label: 'GPS not checked',
          level: TeamStatusLevel.info),
      final accuracy => TeamStatusChip(
          icon: Icons.gps_fixed_rounded,
          label: 'GPS ±${accuracy.round()} m',
          level: maxAccuracyMeters == null
              ? TeamStatusLevel.info
              : (accuracy <= maxAccuracyMeters
                  ? TeamStatusLevel.ok
                  : TeamStatusLevel.warning),
        ),
    };
    final device = switch (thisPhone) {
      'own' => const TeamStatusChip(
          icon: Icons.phone_android_rounded,
          label: 'Registered phone',
          level: TeamStatusLevel.ok),
      _ when canRegister => const TeamStatusChip(
          icon: Icons.phone_android_rounded,
          label: 'Phone not registered yet',
          level: TeamStatusLevel.info),
      'other' => const TeamStatusChip(
          icon: Icons.phonelink_erase_rounded,
          label: "Another person's phone",
          level: TeamStatusLevel.bad),
      'revoked' => const TeamStatusChip(
          icon: Icons.phonelink_erase_rounded,
          label: 'Phone reset by HR',
          level: TeamStatusLevel.bad),
      null => const TeamStatusChip(
          icon: Icons.phone_android_rounded,
          label: 'Phone not checked',
          level: TeamStatusLevel.info),
      _ => const TeamStatusChip(
          icon: Icons.phonelink_erase_rounded,
          label: 'Different phone registered',
          level: TeamStatusLevel.bad),
    };
    final network = online
        ? const TeamStatusChip(
            icon: Icons.wifi_rounded,
            label: 'Online',
            level: TeamStatusLevel.ok)
        : const TeamStatusChip(
            icon: Icons.wifi_off_rounded,
            label: 'Offline',
            level: TeamStatusLevel.bad);
    final TeamStatusChip distance;
    if (!geofenceConfigured) {
      distance = const TeamStatusChip(
          icon: Icons.location_off_rounded,
          label: 'Geofence not set',
          level: TeamStatusLevel.info);
    } else if (locating) {
      distance = const TeamStatusChip(
          icon: Icons.place_outlined,
          label: 'Checking distance…',
          level: TeamStatusLevel.info);
    } else if (distanceMeters == null || radiusMeters == null) {
      distance = const TeamStatusChip(
          icon: Icons.place_outlined,
          label: 'Distance not measured',
          level: TeamStatusLevel.info);
    } else {
      final inside = distanceMeters <= radiusMeters;
      distance = TeamStatusChip(
        icon: Icons.place_rounded,
        label: '${inside ? 'Inside' : 'Outside'} · '
            '${_distanceText(distanceMeters)}',
        level: inside ? TeamStatusLevel.ok : TeamStatusLevel.bad,
      );
    }
    return TeamStatusChips(key: key, chips: [gps, device, network, distance]);
  }

  final List<TeamStatusChip> chips;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: RvmSpacing.sm,
        runSpacing: RvmSpacing.sm,
        children: [
          for (final chip in chips)
            TeamPill(
              label: chip.label,
              icon: switch (chip.level) {
                TeamStatusLevel.ok => Icons.check_circle_rounded,
                TeamStatusLevel.warning => Icons.warning_amber_rounded,
                TeamStatusLevel.bad => Icons.error_outline_rounded,
                TeamStatusLevel.info => chip.icon,
              },
              tone: switch (chip.level) {
                TeamStatusLevel.ok => TeamPillTone.success,
                TeamStatusLevel.warning => TeamPillTone.warning,
                TeamStatusLevel.bad => TeamPillTone.danger,
                TeamStatusLevel.info => TeamPillTone.info,
              },
            ),
        ],
      );
}

/// A distance with a no-break space before its unit (as Home's distance
/// line writes it).
String _distanceText(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}
