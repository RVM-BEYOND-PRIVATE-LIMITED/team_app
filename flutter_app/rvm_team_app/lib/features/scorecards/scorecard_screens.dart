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
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_pack.dart';
import '../stage2/stage2_shared.dart';

String scoreValue(ScoreNumber n) {
  if (!n.available || n.value == null) return '—';
  if (n.unit == 'paise') return RvmMoney.fromPaise(n.value!.toInt());
  if (n.unit == 'percent') return '${n.value!.toStringAsFixed(1)}%';
  return '${n.value}';
}

String scoreTargetValue(ScoreNumber n) {
  final target = n.target;
  if (target == null) return '';
  if (n.unit == 'paise') return RvmMoney.fromPaise(target.toInt());
  if (n.unit == 'percent') return '$target%';
  return '$target';
}

bool scoreOnTarget(ScoreNumber n) => n.target != null && n.state != 'red';

String scoreStateLabel(ScoreNumber n) {
  if (n.target == null) return 'No target';
  if (n.state == 'red') return 'Below';
  return 'On target';
}

TeamPillTone scorePillTone(ScoreNumber n) {
  if (n.target == null) return TeamPillTone.neutral;
  if (n.state == 'red') return TeamPillTone.danger;
  return TeamPillTone.success;
}

Color scoreColor(BuildContext context, String state) {
  final p = context.palette;
  return switch (state) {
    'green' => p.text,
    'red' => p.danger,
    _ => p.textMuted,
  };
}

int branchOnTarget(ScoreBranch b) => b.numbers.where(scoreOnTarget).length;

int branchJudged(ScoreBranch b) =>
    b.numbers.where((n) => n.target != null).length;

bool scorecardHasTargets(Scorecard card) =>
    card.branches.expand((b) => b.numbers).any((n) => n.target != null);

String _name(BuildContext context) {
  final identity = context.read<TeamAuthBloc>().state.identity;
  final name = identity?.username;
  return (name == null || name.isEmpty) ? 'My scorecard' : name;
}

/// `/scorecards` — the caller's own card (Pack 04, team.scorecard).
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
        title: const Text('My scorecard'),
        actions: [
          if (canSeeBranchScorecards(role))
            IconButton(
                tooltip: 'Every branch',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const BranchScorecardsScreen())),
                icon: const Icon(Icons.stacked_bar_chart_outlined)),
          IconButton(
              tooltip: 'Targets',
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TargetsScreen())),
              icon: const Icon(Icons.flag_outlined)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, 0),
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
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const AppLoading(label: 'Loading the scorecard…');
                }
                if (snapshot.hasError) {
                  return stage2Failure(
                      snapshot.error is Failure
                          ? snapshot.error as Failure
                          : null,
                      onRetry: _load);
                }
                final card = snapshot.data!.withoutMoneyForAdminManager();
                if (card.branches.isEmpty) {
                  return stage2Empty('No scorecard yet.');
                }
                final onTarget = card.branches
                    .expand((b) => b.numbers)
                    .where(scoreOnTarget)
                    .length;
                final judged = card.branches
                    .expand((b) => b.numbers)
                    .where((n) => n.target != null)
                    .length;
                final hasTargets = scorecardHasTargets(card);
                final identity = context.read<TeamAuthBloc>().state.identity;
                return RefreshIndicator(
                  onRefresh: () async {
                    _load();
                    await stage2Pull(() => _future);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      PackHero(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PackHeroHeading(
                                title: _name(context),
                                caption: [
                                  identity?.locationName,
                                  card.startsOn.isEmpty
                                      ? null
                                      : '${card.startsOn} to ${card.endsOn}',
                                ].whereType<String>().join(' · ')),
                            const SizedBox(height: RvmSpacing.md),
                            PackStatsRow(stats: [
                              PackStat(
                                  value:
                                      judged == 0 ? '—' : '$onTarget/$judged',
                                  label:
                                      hasTargets ? 'On target' : 'No targets'),
                              PackStat(
                                  value: card.periodKind == 'month'
                                      ? 'This month'
                                      : 'This week',
                                  label: 'Period'),
                            ]),
                          ],
                        ),
                      ),
                      Padding(
                        padding: stage2BodyPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!hasTargets)
                              const Padding(
                                padding: EdgeInsets.only(bottom: RvmSpacing.md),
                                child: TeamNotice(
                                  title: 'No targets',
                                  text:
                                      'Targets are not set yet. The numbers show without colour until the CEO sets them.',
                                  icon: Icons.flag_outlined,
                                ),
                              ),
                            for (final branch in card.branches) ...[
                              _BranchBlock(branch: branch),
                              const SizedBox(height: RvmSpacing.s3),
                            ],
                            if (card.dropoutsAvailable) ...[
                              PackSection(title: 'Dropouts this period'),
                              const SizedBox(height: RvmSpacing.sm),
                              TeamListCard(rows: [
                                if (card.dropouts.isEmpty)
                                  const TeamListRow(title: 'No dropouts.')
                                else
                                  for (final d in card.dropouts)
                                    TeamListRow(
                                      title: d.reasonLabel,
                                      subtitle:
                                          '${d.day} · admission ${d.admissionId}',
                                    ),
                              ]),
                              stage2Gap,
                            ],
                            if (card.overdueTasksAvailable) ...[
                              PackSection(title: "HoO's overdue tasks"),
                              const SizedBox(height: RvmSpacing.sm),
                              TeamListCard(rows: [
                                if (card.overdueTasks.isEmpty)
                                  const TeamListRow(title: 'No overdue tasks.')
                                else
                                  for (final t in card.overdueTasks)
                                    TeamListRow(
                                      title: t.title,
                                      subtitle:
                                          '${t.assigneeName.isEmpty ? '' : '${t.assigneeName} · '}${t.daysOverdue}d late',
                                    ),
                              ]),
                              stage2Gap,
                            ],
                            if (canSeeBranchScorecards(role))
                              TeamOutlineButton(
                                label: 'Admin Manager scorecards',
                                icon: Icons.stacked_bar_chart_outlined,
                                block: true,
                                onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            const BranchScorecardsScreen())),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchBlock extends StatelessWidget {
  const _BranchBlock({required this.branch});
  final ScoreBranch branch;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onTarget = branchOnTarget(branch);
    final judged = branchJudged(branch);
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                  child: TeamFitText(branch.name,
                      style: RvmType.h3.copyWith(color: p.text))),
              Text(judged == 0 ? '—' : '$onTarget/$judged',
                  style:
                      RvmType.mono.copyWith(fontSize: 13, color: p.textMuted)),
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          TeamListCard(rows: [
            for (final n in branch.numbers) _MetricRow(number: n),
          ]),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.number});
  final ScoreNumber number;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final target = scoreTargetValue(number);
    return TeamListRow(
      title: number.label,
      subtitle: [
        if (number.detail.isNotEmpty) _detailLine(number.detail),
        if (target.isNotEmpty) 'Target $target',
      ].where((s) => s.isNotEmpty).join(' · '),
      onTap: () => _drill(context),
      trailing: Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            TeamFitText(scoreValue(number),
                textAlign: TextAlign.end,
                style: RvmType.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: number.state == 'red' ? p.danger : p.text)),
            const SizedBox(height: 2),
            TeamPill(
                label: scoreStateLabel(number), tone: scorePillTone(number)),
          ],
        ),
      ),
    );
  }

  void _drill(BuildContext context) {
    showTeamSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TeamSheetHeader(title: number.label),
            const SizedBox(height: RvmSpacing.s3),
            TeamInfoRow(label: 'Value', value: scoreValue(number), mono: true),
            if (number.target != null)
              TeamInfoRow(
                  label: 'Target', value: scoreTargetValue(number), mono: true),
            TeamInfoRow(label: 'Better', value: number.better),
            const SizedBox(height: RvmSpacing.sm),
            Text(
                'Every number is counted from the Scheduler records for this period.',
                style:
                    RvmType.bodySm.copyWith(color: context.palette.textMuted)),
            if (number.detail.isNotEmpty) ...[
              const SizedBox(height: RvmSpacing.sm),
              Text(_detailLine(number.detail),
                  style: RvmType.bodySm.copyWith(color: context.palette.text)),
            ],
          ],
        ),
      ),
    );
  }

  static String _detailLine(Map<String, dynamic> detail) => detail.entries
      .map((e) => '${e.key.replaceAll('_', ' ')}: ${e.value}')
      .join(' · ');
}

/// `/scorecards/branches` — every Admin Manager block (team.branch_scorecards).
class BranchScorecardsScreen extends StatefulWidget {
  const BranchScorecardsScreen({super.key});
  @override
  State<BranchScorecardsScreen> createState() => _BranchScorecardsScreenState();
}

class _BranchScorecardsScreenState extends State<BranchScorecardsScreen> {
  Future<Scorecard>? _future;
  String _period = 'week';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().branchScorecards(period: _period);
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ceo = canSeeCeoScorecard(
        context.read<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: Text(ceo ? 'Admin Managers · all branches' : 'Admin Managers'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, 0),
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
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const AppLoading(label: 'Loading the branches…');
                }
                if (snapshot.hasError) {
                  return stage2Failure(
                      snapshot.error is Failure
                          ? snapshot.error as Failure
                          : null,
                      onRetry: _load);
                }
                final card = snapshot.data!;
                if (card.branches.isEmpty) {
                  return stage2Empty('No branch card.');
                }
                final sorted = [...card.branches]..sort(
                    (a, b) => branchOnTarget(b).compareTo(branchOnTarget(a)));
                return ListView(
                  padding: stage2BodyPadding,
                  children: [
                    for (final branch in sorted) ...[
                      _BranchBlock(branch: branch),
                      const SizedBox(height: RvmSpacing.s3),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// `/scorecards/ceo` — the CEO's card and the HoO's late tasks.
class CeoScorecardScreen extends StatefulWidget {
  const CeoScorecardScreen({super.key});
  @override
  State<CeoScorecardScreen> createState() => _CeoScorecardScreenState();
}

class _CeoScorecardScreenState extends State<CeoScorecardScreen> {
  Future<Scorecard>? _future;
  String _period = 'week';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().ceoScorecard(period: _period);
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('CEO scorecard'),
        actions: [
          IconButton(
              tooltip: 'Targets',
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TargetsScreen())),
              icon: const Icon(Icons.flag_outlined)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, 0),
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
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const AppLoading(label: 'Loading the CEO card…');
                }
                if (snapshot.hasError) {
                  return stage2Failure(
                      snapshot.error is Failure
                          ? snapshot.error as Failure
                          : null,
                      onRetry: _load);
                }
                final card = snapshot.data!;
                if (card.branches.isEmpty) {
                  return stage2Empty('No scorecard yet.');
                }
                return _CeoBody(card: card);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CeoBody extends StatelessWidget {
  const _CeoBody({required this.card});
  final Scorecard card;

  double? _avg(String key) {
    final values = <double>[];
    for (final b in card.branches) {
      for (final n in b.numbers) {
        if (n.key == key && n.value != null) values.add(n.value!.toDouble());
      }
    }
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  ScoreNumber? _first(String key) {
    for (final b in card.branches) {
      for (final n in b.numbers) {
        if (n.key == key) return n;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final ranked = [...card.branches]
      ..sort((a, b) => branchOnTarget(b).compareTo(branchOnTarget(a)));
    final collections = _avg('collections_pct');
    final joining = _avg('joining_rate');
    final dropouts = _avg('dropout_rate');
    final overdue60 = _first('overdue_over_60_paise');
    return RefreshIndicator(
      onRefresh: () async {},
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          PackHero(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PackHeroHeading(
                    title: 'CEO scorecard',
                    caption: card.startsOn.isEmpty
                        ? null
                        : '${card.startsOn} to ${card.endsOn}'),
                const SizedBox(height: RvmSpacing.md),
                PackStatsRow(stats: [
                  PackStat(
                      value: collections == null
                          ? '—'
                          : '${collections.toStringAsFixed(1)}%',
                      label: 'Collected'),
                  PackStat(
                      value: joining == null
                          ? '—'
                          : '${joining.toStringAsFixed(1)}%',
                      label: 'Joining'),
                  PackStat(
                      value: dropouts == null
                          ? '—'
                          : '${dropouts.toStringAsFixed(1)}%',
                      label: 'Dropouts'),
                ]),
              ],
            ),
          ),
          Padding(
            padding: stage2BodyPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PackSection(
                    title: 'Branches ranked', caption: 'numbers on target'),
                const SizedBox(height: RvmSpacing.sm),
                TeamListCard(rows: [
                  for (var i = 0; i < ranked.length; i++)
                    _rankRow(context, i + 1, ranked[i]),
                ]),
                stage2Gap,
                if (_first('joining_rate') != null) ...[
                  _metricCard(
                      context,
                      'Joining rate',
                      'Joined out of expected, every Monday',
                      _first('joining_rate')!),
                  stage2Gap,
                ],
                if (_first('dropout_rate') != null) ...[
                  _metricCard(
                      context,
                      'Dropout rate',
                      'Dropouts out of students on roll',
                      _first('dropout_rate')!),
                  stage2Gap,
                ],
                if (overdue60 != null) ...[
                  _metricCard(context, 'Fees overdue more than 60 days',
                      'With amounts and last remark', overdue60),
                  stage2Gap,
                ],
                if (card.overdueTasksAvailable) ...[
                  PackSection(
                      title: 'Heads of Operations: overdue tasks',
                      caption: '${card.overdueTasks.length} late'),
                  const SizedBox(height: RvmSpacing.sm),
                  TeamListCard(rows: [
                    if (card.overdueTasks.isEmpty)
                      const TeamListRow(title: 'No overdue tasks.')
                    else
                      for (final t in card.overdueTasks)
                        TeamListRow(
                          title: t.title,
                          subtitle:
                              '${t.assigneeName.isEmpty ? '' : '${t.assigneeName} · '}due ${t.dueDate}',
                          trailing: PackCount(t.daysOverdue, bad: true),
                        ),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rankRow(BuildContext context, int rank, ScoreBranch b) {
    final p = context.palette;
    final parts = <String>[];
    for (final key in ['collections_pct', 'joining_rate']) {
      for (final n in b.numbers) {
        if (n.key == key && n.value != null) {
          parts.add('${n.label} ${scoreValue(n)}');
          break;
        }
      }
    }
    return TeamListRow(
      leading: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: rank == 1 ? p.inverse : p.surface2,
          shape: BoxShape.circle,
        ),
        child: Text('$rank',
            style:
                RvmType.mono.copyWith(color: rank == 1 ? p.onInverse : p.text)),
      ),
      title: b.name,
      subtitle: parts.join(' · '),
      trailing: Text('${branchOnTarget(b)}/${b.numbers.length}',
          style: RvmType.mono.copyWith(fontSize: 13, color: p.textMuted)),
      onTap: () {},
    );
  }

  Widget _metricCard(
      BuildContext context, String title, String caption, ScoreNumber n) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText(title,
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          TeamFitText(caption,
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(scoreValue(n),
                    style: RvmType.h2
                        .copyWith(color: n.state == 'red' ? p.danger : p.text)),
              ),
              Flexible(
                child:
                    TeamPill(label: scoreStateLabel(n), tone: scorePillTone(n)),
              ),
            ],
          ),
          if (n.target != null)
            Text('Target ${scoreTargetValue(n)}',
                style: RvmType.caption.copyWith(color: p.textMuted)),
        ],
      ),
    );
  }
}

/// `/scorecards/targets` — targets, read only on the phone (team.targets).
class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key});
  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> {
  Future<TargetsView>? _future;
  SettingsView? _settings;

  @override
  void initState() {
    super.initState();
    _load();
    _loadSettings();
  }

  void _load() => setState(() {
        _future = stage2Repository().targets();
      });

  Future<void> _loadSettings() async {
    try {
      final settings = await stage2Repository().settings();
      if (mounted) setState(() => _settings = settings);
    } catch (_) {
      // Only the CEO and Super Admins may read the setting; others keep null.
    }
  }

  String _metricKey(Map<String, dynamic> key) =>
      (key['key'] ?? key['metric_key'] ?? '').toString();

  String _labelOf(Map<String, dynamic> key) {
    final label = key['label']?.toString();
    if (label != null && label.isNotEmpty) return label;
    return _metricKey(key).replaceAll('_', ' ');
  }

  Future<void> _setTarget(TargetsView view) async {
    final keys = view.canSet == 'admin_manager'
        ? view.keys.where((k) => k['admin_manager'] == true).toList()
        : view.keys;
    if (keys.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('The server sent no target the phone can set.')));
      return;
    }
    final out = await showTeamSheet<_TargetDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SetTargetSheet(keys: keys, period: view.period),
    );
    if (out == null) return;
    try {
      await stage2Repository().saveTarget(
        metricKey: out.metricKey,
        locationId: out.locationId,
        period: view.period,
        value: out.value,
        better: out.better,
        key: 'target-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Target saved.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _toggleHoo(bool on) async {
    try {
      await stage2Repository().saveSetting(
          module: 'scorecards',
          settingKey: 'hoo_sets_am_targets',
          value: on,
          idempotencyKey: 'setting-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) _loadSettings();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Targets'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<TargetsView>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the targets…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final view = snapshot.data!;
          final canEdit =
              view.canSet == 'all' || view.canSet == 'admin_manager';
          final legacyCeo = view.canSet == 'ceo';
          final labels = <String, String>{};
          for (final key in view.keys) {
            labels[_metricKey(key)] = _labelOf(key);
          }
          final hooSetting = _settings?.byKey(
              'scorecards', 'hoo_sets_am_targets');
          return ListView(
            padding: stage2BodyPadding,
            children: [
              if (canEdit)
                const TeamNotice(
                  text:
                      'Choose a target below to change it, or clear one. Every change is logged with your name.',
                  icon: Icons.edit_outlined,
                )
              else if (legacyCeo)
                const TeamNotice(
                  text:
                      'Editing targets and saving them is on the Scheduler web. The phone shows the targets the scorecards use.',
                  icon: Icons.info_outline_rounded,
                )
              else
                const TeamNotice(
                  title: 'Set by the CEO.',
                  text:
                      'You can see the targets you and your Admin Managers are judged on.',
                  icon: Icons.flag_outlined,
                ),
              if (canEdit) ...[
                stage2Gap,
                TeamOutlineButton(
                  label: 'Set a target',
                  icon: Icons.flag_outlined,
                  block: true,
                  onPressed: () => _setTarget(view),
                ),
              ],
              if (canEdit && view.canSet == 'all' && hooSetting != null) ...[
                stage2Gap,
                TeamCard(
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: hooSetting.asBool,
                    onChanged: _toggleHoo,
                    title: const Text('Head of Operations sets Admin Manager targets'),
                    subtitle:
                        const Text('When off, only the CEO and Super Admins set them.'),
                  ),
                ),
              ],
              stage2Gap,
              PackSection(title: 'Targets', caption: view.period),
              const SizedBox(height: RvmSpacing.sm),
              if (view.targets.isEmpty)
                stage2Empty('No targets set yet.')
              else
                TeamListCard(rows: [
                  for (final t in view.targets)
                    TeamListRow(
                      title:
                          '${labels[t.metricKey] ?? t.metricKey.replaceAll('_', ' ')} · branch ${t.locationId}',
                      subtitle: t.startsOn.isEmpty
                          ? null
                          : 'Applies from ${t.startsOn}',
                      trailing: Flexible(
                        child: TeamFitText(_value(t),
                            textAlign: TextAlign.end,
                            style: RvmType.body.copyWith(
                                fontWeight: FontWeight.w700, color: p.text)),
                      ),
                    ),
                ]),
            ],
          );
        },
      ),
    );
  }

  String _value(ScoreTarget t) {
    final value = t.value;
    if (value == null) return 'Not set';
    if (t.metricKey.contains('paise') || t.metricKey.contains('collections')) {
      return RvmMoney.fromPaise(value.toInt());
    }
    if (t.metricKey.contains('pct') || t.metricKey == 'joining') {
      return '$value%';
    }
    return '$value';
  }
}

class _TargetDraft {
  const _TargetDraft({
    required this.metricKey,
    required this.locationId,
    required this.value,
    required this.better,
  });
  final String metricKey;
  final int locationId;
  final num? value;
  final String better;
}

class _SetTargetSheet extends StatefulWidget {
  const _SetTargetSheet({required this.keys, required this.period});
  final List<Map<String, dynamic>> keys;
  final String period;

  @override
  State<_SetTargetSheet> createState() => _SetTargetSheetState();
}

class _SetTargetSheetState extends State<_SetTargetSheet> {
  late Map<String, dynamic> _key = widget.keys.first;
  final _branch = TextEditingController();
  final _value = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _branch.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final better = (_key['better'] ?? 'higher').toString();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(title: 'Set a ${widget.period}ly target'),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Metric',
                child: DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: _key,
                  isExpanded: true,
                  items: [
                    for (final k in widget.keys)
                      DropdownMenuItem(
                        value: k,
                        child: Text(
                            ((k['label'] ?? k['key'] ?? k['metric_key']) ?? '')
                                .toString()),
                      ),
                  ],
                  onChanged: (v) => setState(() => _key = v ?? _key),
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Branch id',
                child: TextField(
                  controller: _branch,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Value (leave empty to clear)',
                child: TextField(
                  controller: _value,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: RvmSpacing.sm),
                Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamDarkButton(
                label: 'Save target',
                block: true,
                onPressed: () {
                  final branch = int.tryParse(_branch.text.trim());
                  if (branch == null || branch <= 0) {
                    setState(() => _error = 'Enter the branch id.');
                    return;
                  }
                  final raw = _value.text.trim();
                  final value = raw.isEmpty ? null : num.tryParse(raw);
                  if (raw.isNotEmpty && value == null) {
                    setState(() => _error = 'The target is a number.');
                    return;
                  }
                  Navigator.of(context).pop(_TargetDraft(
                    metricKey: (_key['key'] ?? _key['metric_key'] ?? '').toString(),
                    locationId: branch,
                    value: value,
                    better: better,
                  ));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
