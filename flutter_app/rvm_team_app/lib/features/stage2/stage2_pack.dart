import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../widgets/team_kit.dart';

/// Parts of the Pack 04 phone drawings (team_app, admin and operations) that
/// the shared rvm-ds@1 kit does not have yet: the dark summary block under
/// the app bar, its row of stat buttons, and the count badge on a list row.
///
/// The fills and type follow `kit/tokens.css`: the shell block is
/// `--color-shell` with on-shell words and a 26 px bottom radius; the stat
/// numbers are the kit's `.stat b` (Outfit 30/34 600) with the labels in the
/// shell-muted caption; bad news is `--color-danger-on-shell`.

/// The dark summary block (`.hero`): shell fill, on-shell words, 8/20/24
/// padding, a 26 px bottom radius. A [TeamShellScope] is put up so the kit
/// buttons and cards inside take their on-shell look.
class PackHero extends StatelessWidget {
  const PackHero({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.shell,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      padding: const EdgeInsets.fromLTRB(
          RvmSpacing.s5, RvmSpacing.sm, RvmSpacing.s5, RvmSpacing.lg),
      child: TeamShellScope(
        child: DefaultTextStyle.merge(
          style: RvmType.body.copyWith(color: p.onShell),
          child: IconTheme.merge(
            data: IconThemeData(color: p.onShell),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// One stat in a [PackStatsRow]: `b` the number, `span` the label under it.
class PackStat {
  const PackStat({
    required this.value,
    required this.label,
    this.bad = false,
    this.onTap,
  });
  final String value;
  final String label;
  final bool bad;
  final VoidCallback? onTap;
}

/// `.stats` under the dark block: equal columns divided by shell borders,
/// the first with no left padding and the last no right border.
class PackStatsRow extends StatelessWidget {
  const PackStatsRow({super.key, required this.stats});
  final List<PackStat> stats;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < stats.length; i++)
          Expanded(
            child: Container(
              padding: EdgeInsets.only(
                  left: i == 0 ? 0 : RvmSpacing.s3,
                  right: i == stats.length - 1 ? 0 : RvmSpacing.s3),
              decoration: BoxDecoration(
                border: i == stats.length - 1
                    ? null
                    : Border(
                        right: BorderSide(color: p.shellBorder),
                      ),
              ),
              child: _stat(context, stats[i]),
            ),
          ),
      ],
    );
  }

  Widget _stat(BuildContext context, PackStat stat) {
    final p = context.palette;
    final child = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TeamFitText(
          stat.value,
          style: RvmType.stat
              .copyWith(color: stat.bad ? p.dangerOnShell : p.onShell),
        ),
        const SizedBox(height: 2),
        TeamFitText(stat.label,
            style: RvmType.caption.copyWith(color: p.shellMuted)),
      ],
    );
    if (stat.onTap == null) return child;
    return InkWell(
      onTap: stat.onTap,
      borderRadius: BorderRadius.circular(RvmRadius.sm),
      child: child,
    );
  }
}

/// A heading and its muted caption inside the dark block.
class PackHeroHeading extends StatelessWidget {
  const PackHeroHeading({super.key, required this.title, this.caption});
  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
            child: TeamFitText(title,
                style: RvmType.h2.copyWith(color: p.onShell))),
        if (caption != null)
          Flexible(
            child: TeamFitText(caption!,
                textAlign: TextAlign.end,
                style: RvmType.caption.copyWith(color: p.shellMuted)),
          ),
      ],
    );
  }
}

/// The pack's small count badge (`cnt`): dark fill, on-shell mono digits;
/// [bad] is the crimson tint, [zero] the soft grey.
class PackCount extends StatelessWidget {
  const PackCount(
    this.count, {
    super.key,
    this.bad = false,
    this.zero = false,
  });
  final int count;
  final bool bad;
  final bool zero;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = bad
        ? (p.dangerTint, p.danger)
        : zero
            ? (p.surface2, p.textMuted)
            : (p.inverse, p.onInverse);
    return Container(
      constraints: const BoxConstraints(minWidth: 36, minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RvmRadius.full),
      ),
      child:
          Text('$count', style: RvmType.mono.copyWith(color: fg, fontSize: 12)),
    );
  }
}

/// A kit section heading with the pack's muted caption at the end (`.sect`).
class PackSection extends StatelessWidget {
  const PackSection({super.key, required this.title, this.caption});
  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) => TeamSectionHeader(
        title: title,
        caption: caption,
      );
}

/// The kit's label/value line on the shell, used by the branch blocks.
class PackShellInfo extends StatelessWidget {
  const PackShellInfo({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
              child: TeamFitText(label,
                  style: RvmType.bodySm.copyWith(color: p.shellMuted))),
          const SizedBox(width: RvmSpacing.sm),
          Flexible(
              child: TeamFitText(value,
                  textAlign: TextAlign.end,
                  style: RvmType.bodySm.copyWith(
                      fontWeight: FontWeight.w700, color: p.onShell))),
        ],
      ),
    );
  }
}
