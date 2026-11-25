import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

String scoreValue(ScoreNumber n) {
  if (!n.available || n.value == null) return '—';
  if (n.unit == 'paise') return RvmMoney.fromPaise(n.value!.toInt());
  if (n.unit == 'percent') return '${n.value!.toStringAsFixed(1)}%';
  return '${n.value}';
}

IconData scoreIcon(String state) => switch (state) {
      'green' => Icons.trending_up,
      'red' => Icons.trending_down,
      _ => Icons.remove,
    };

Color scoreColor(BuildContext context, String state) {
  final p = context.palette;
  return switch (state) {
    'green' => p.success,
    'red' => p.danger,
    _ => p.muted,
  };
}

/// `/scorecards` — the caller's own card (#55). An Admin Manager's money
/// numbers are dropped before they can render (D9).
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit team.scorecard):
/// the shell app bar "Scorecard" with the Branch and CEO shortcuts it
/// already had, the kit's sliding "This week / This month" tabs (the same
/// two periods the SegmentedButton offered), "Targets" as the kit's outline
/// pill in the body (it was an app-bar icon), then the real numbers in the
/// order and layout they already had — no count-up, ring or bar from #157.
/// No main action, so no fade.
class ScorecardScreen extends StatefulWidget {
  const ScorecardScreen({super.key});
  @override
  State<ScorecardScreen> createState() => _ScorecardScreenState();
}

class _ScorecardScreenState extends State<ScorecardScreen> {
  Future<Scorecard>? _future;
  String _period = 'week';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().myScorecard(period: _period);
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final role =
        context.watch<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Scorecard'),
        actions: [
          if (canSeeBranchScorecards(role))
            IconButton(
                tooltip: 'Every branch',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BranchScorecardsScreen())),
                icon: const Icon(Icons.stacked_bar_chart_outlined)),
          if (canSeeCeoScorecard(role))
            IconButton(
                tooltip: 'CEO scorecard',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const CeoScorecardScreen())),
                icon: const Icon(Icons.workspace_premium_outlined)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5, 0),
            child: TeamSegmentedTabs(
              labels: const ['This week', 'This month'],
              selectedIndex: _period == 'month' ? 1 : 0,
              onChanged: (i) {
                _period = i == 1 ? 'month' : 'week';
                _load();
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<Scorecard>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AppLoading(label: 'Loading the scorecard…');
                }
                if (snapshot.hasError) {
                  return stage2Failure(
                      snapshot.error is Failure ? snapshot.error as Failure : null,
                      onRetry: _load);
                }
                final card = snapshot.data!.withoutMoneyForAdminManager();
                return _ScoreBody(
                  card: card,
                  header: canSeeTargets(role)
                      ? TeamOutlineButton(
                          label: 'Targets',
                          icon: Icons.flag_outlined,
                          block: true,
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const TargetsScreen())),
                        )
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreBody extends StatelessWidget {
  const _ScoreBody({required this.card, this.header});
  final Scorecard card;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    if (card.branches.isEmpty) return stage2Empty('No scorecard yet.');
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        if (header != null) ...[
          header!,
          const SizedBox(height: RvmSpacing.md),
        ],
        Text('${card.startsOn} to ${card.endsOn}',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: context.palette.textMuted)),
        const SizedBox(height: RvmSpacing.md),
        for (final branch in card.branches) ...[
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(branch.name, style: RvmType.h3.copyWith(color: context.palette.text)),
                const SizedBox(height: RvmSpacing.sm),
                for (final n in branch.numbers) _NumberRow(number: n),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
        ],
        if (card.dropoutsAvailable) ...[
          const SizedBox(height: RvmSpacing.xs),
          const TeamSectionHeader(title: 'Dropouts this week'),
          const SizedBox(height: RvmSpacing.sm),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (card.dropouts.isEmpty)
                  const Text('No dropouts this week.')
                else
                  for (final d in card.dropouts)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                          '${d.day} · ${d.reasonLabel} · admission ${d.admissionId.length > 8 ? d.admissionId.substring(0, 8) : d.admissionId}'),
                    ),
              ],
            ),
          ),
        ],
        if (card.overdueTasksAvailable) ...[
          const SizedBox(height: RvmSpacing.md),
          const TeamSectionHeader(title: "HoO's overdue tasks"),
          const SizedBox(height: RvmSpacing.sm),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (card.overdueTasks.isEmpty)
                  const Text('No overdue tasks.')
                else
                  for (final t in card.overdueTasks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                          '${t.title}${t.assigneeName.isEmpty ? '' : ' · ${t.assigneeName}'} · ${t.daysOverdue}d overdue'),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NumberRow extends StatelessWidget {
  const _NumberRow({required this.number});
  final ScoreNumber number;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: () => showTeamSheet<void>(
        context: context,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(number.label,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('How it is calculated: from the Scheduler records for this period.'),
              if (number.target != null)
                Text('Target: ${number.target} (${number.better})'),
              if (number.detail.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('${number.detail}'),
              ],
            ],
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(number.label),
                  // The target sits under its label, where it wraps at large
                  // text instead of squeezing the value off a 320 px row.
                  if (number.target != null)
                    Text('target ${number.target}',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: p.muted)),
                ],
              ),
            ),
            const SizedBox(width: RvmSpacing.sm),
            // The value may shrink to its kit size at large text rather than
            // push the label off the row (a 320 px phone at text x3).
            Flexible(
              flex: 2,
              child: TeamFitText(
                scoreValue(number),
                textAlign: TextAlign.right,
                style: RvmType.body.copyWith(
                    fontWeight: FontWeight.w700, color: p.text),
              ),
            ),
            const SizedBox(width: 6),
            Icon(scoreIcon(number.state),
                size: 18, color: scoreColor(context, number.state)),
          ],
        ),
      ),
    );
  }
}

/// `/scorecards/branches` — every Admin Manager card side by side (#55).
class BranchScorecardsScreen extends StatefulWidget {
  const BranchScorecardsScreen({super.key});
  @override
  State<BranchScorecardsScreen> createState() => _BranchScorecardsScreenState();
}

class _BranchScorecardsScreenState extends State<BranchScorecardsScreen> {
  Future<Scorecard>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().branchScorecards();
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Branch scorecards')),
      body: FutureBuilder<Scorecard>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading the branches…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final card = snapshot.data!;
          if (card.branches.isEmpty) return stage2Empty('No branch card.');
          final keys = {
            for (final b in card.branches)
              for (final n in b.numbers) n.key,
          }.toList();
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: DataTable(
              columns: [
                const DataColumn(label: Text('Number')),
                for (final b in card.branches) DataColumn(label: Text(b.name)),
              ],
              rows: [
                for (final key in keys)
                  DataRow(cells: [
                    DataCell(Text(key.replaceAll('_', ' '))),
                    for (final b in card.branches)
                      DataCell(_ScoreCell(
                          number: b.numbers.firstWhere(
                              (n) => n.key == key,
                              orElse: () => ScoreNumber(
                                  key: '',
                                  value: null,
                                  unit: '',
                                  target: null,
                                  better: '',
                                  state: 'none',
                                  available: false,
                                  detail: {})))),
                  ]),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// `/scorecards/ceo` — the CEO's card and the HoO's overdue tasks (#55).
class CeoScorecardScreen extends StatefulWidget {
  const CeoScorecardScreen({super.key});
  @override
  State<CeoScorecardScreen> createState() => _CeoScorecardScreenState();
}

class _CeoScorecardScreenState extends State<CeoScorecardScreen> {
  Future<Scorecard>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().ceoScorecard();
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('CEO scorecard')),
      body: FutureBuilder<Scorecard>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading the CEO card…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          return _ScoreBody(card: snapshot.data!);
        },
      ),
    );
  }
}

/// Read-only targets (#55 item 10). Editing stays on the Scheduler web.
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit team.targets):
/// the shell app bar "Targets" and "Period: [period]" in the muted line, the
/// targets as kit rows of one card, each label with its real value or "no
/// target" at the end. Same data, same words.
class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key});
  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> {
  Future<TargetsView>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().targets();
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Targets')),
      body: FutureBuilder<TargetsView>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading the targets…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final view = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              Text('Period: ${view.period}',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
              const SizedBox(height: RvmSpacing.md),
              if (view.targets.isNotEmpty)
                TeamListCard(rows: [
                  for (final t in view.targets) _TargetRow(target: t),
                ]),
            ],
          );
        },
      ),
    );
  }
}

/// One target: its real label on the left, its real value at the end. Both
/// shrink to their kit size at large text rather than run off a 320 px row.
class _TargetRow extends StatelessWidget {
  const _TargetRow({required this.target});
  final ScoreTarget target;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TeamFitText(
              '${target.metricKey.replaceAll('_', ' ')} · branch ${target.locationId}',
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text),
            ),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Flexible(
            flex: 2,
            child: TeamFitText(
              target.value == null ? 'no target' : '${target.value}',
              textAlign: TextAlign.right,
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreCell extends StatelessWidget {
  const _ScoreCell({required this.number});
  final ScoreNumber number;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(scoreValue(number)),
          const SizedBox(width: 4),
          Icon(scoreIcon(number.state), size: 14, color: scoreColor(context, number.state)),
        ],
      );
}
