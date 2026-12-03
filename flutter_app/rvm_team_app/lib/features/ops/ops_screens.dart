import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../platform/call_launcher.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_pack.dart';
import '../stage2/stage2_shared.dart';

AppRole packRole(BuildContext context) =>
    context.read<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown;

String packName(BuildContext context) {
  final identity = context.read<TeamAuthBloc>().state.identity;
  final name = identity?.username;
  return (name == null || name.isEmpty) ? '' : name;
}

class _OpsData {
  const _OpsData({
    required this.counts,
    required this.health,
    required this.money,
    required this.card,
    this.alerts,
  });
  final List<PendingCount> counts;
  final BranchHealth health;
  final BranchHealthMoney? money;
  final Scorecard? card;

  /// Branches under the joining threshold (Pack 04 item 18).
  final OpsAlerts? alerts;

  int count(String key) => counts
      .where((c) => c.key == key && c.available)
      .fold(0, (sum, c) => sum + c.count);

  bool has(String key) => counts.any((c) => c.key == key && c.available);

  int get expected =>
      health.branches.fold(0, (sum, b) => sum + (b.joining?.expected ?? 0));
  int get joined =>
      health.branches.fold(0, (sum, b) => sum + (b.joining?.joined ?? 0));
  int get overdue1to30 =>
      health.branches.fold(0, (sum, b) => sum + (b.overdue1to30 ?? 0));
  int get overdue31to60 =>
      health.branches.fold(0, (sum, b) => sum + (b.overdue31to60 ?? 0));
  int get overdueOver60 =>
      health.branches.fold(0, (sum, b) => sum + (b.overdueOver60 ?? 0));
  int get overdueTotal =>
      health.branches.fold(0, (sum, b) => sum + (b.overdueTotal ?? 0));
  int get onTarget => card == null
      ? 0
      : card!.branches
          .expand((b) => b.numbers)
          .where((n) => n.state == 'green')
          .length;
  int get judged => card == null
      ? 0
      : card!.branches
          .expand((b) => b.numbers)
          .where((n) => n.target != null)
          .length;
}

/// `/ops` — the Admin Manager's and Head of Operations' operations home
/// (Pack 04, team.ops_home).
class OpsHomeScreen extends StatefulWidget {
  const OpsHomeScreen({super.key, this.clock});

  /// The device clock unless a test passes one (keeps the goldens stable
  /// across days).
  final DateTime Function()? clock;

  @override
  State<OpsHomeScreen> createState() => _OpsHomeScreenState();
}

class _OpsHomeScreenState extends State<OpsHomeScreen> {
  Future<_OpsData>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<_OpsData>? _load() {
    setState(() {
      _future = _loadAll();
    });
    return _future;
  }

  Future<_OpsData> _loadAll() async {
    final repo = stage2Repository();
    final role = packRole(context);
    final counts = await repo.pendingCounts();
    final health = await repo.branchHealth();
    BranchHealthMoney? money;
    if (canSeeFeeFigures(role)) {
      try {
        money = await repo.branchHealthMoney();
      } catch (_) {
        money = null;
      }
    }
    Scorecard? card;
    try {
      card = await repo.myScorecard();
    } catch (_) {
      card = null;
    }
    OpsAlerts? alerts;
    if (canSeeFeeFigures(role)) {
      try {
        alerts = await repo.opsAlerts();
      } catch (_) {
        alerts = null;
      }
    }
    return _OpsData(
        counts: counts,
        health: health,
        money: money,
        card: card,
        alerts: alerts);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final role = packRole(context);
    final hoo = canSeeFeeFigures(role);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Operations'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<_OpsData>(
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          if (loading && !snapshot.hasData) {
            return const AppLoading(label: 'Loading operations…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final data = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                hoo ? _hooHero(context, data) : _adminHero(context, data),
                Padding(
                  padding: stage2BodyPadding,
                  child:
                      hoo ? _hooBody(context, data) : _adminBody(context, data),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _adminHero(BuildContext context, _OpsData data) {
    return PackHero(
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackHeroHeading(
            title: packName(context).isEmpty
                ? 'Good morning'
                : 'Good morning, ${packName(context)}',
            caption: _today()),
        const SizedBox(height: RvmSpacing.md),
        PackStatsRow(stats: [
          PackStat(
              value: '${data.count('fee_followups_due')}',
              label: 'Fees due',
              onTap: () => context.push('/fees')),
          PackStat(
              value: '${data.count('absent_three_in_a_row')}',
              label: 'Absent 3+',
              bad: data.count('absent_three_in_a_row') > 0,
              onTap: () => context.push('/ops/absent')),
          PackStat(
              value: '${data.count('complaints_open')}',
              label: 'Complaints',
              bad: data.count('complaints_open') > 0,
              onTap: () => context.push('/complaints')),
          PackStat(
              value: '${data.expected}',
              label: 'Join Mon',
              onTap: () => context.push('/ops/joining')),
        ]),
        const SizedBox(height: RvmSpacing.md),
        TeamFadeButton(
          label: 'Start fee calls',
          icon: Icons.play_arrow_rounded,
          block: true,
          onPressed: _startFeeCalls,
        ),
        const SizedBox(height: RvmSpacing.sm),
        TeamOutlineButton(
          label: 'Monday joining',
          icon: Icons.groups_outlined,
          block: true,
          onPressed: () => context.push('/ops/joining'),
        ),
      ],
    ));
  }

  Widget _hooHero(BuildContext context, _OpsData data) {
    final p = context.palette;
    final money = data.money;
    final branches = data.health.branches.map((b) => b.name).join(', ');
    return PackHero(
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackHeroHeading(
            title: packName(context).isEmpty
                ? 'Operations'
                : '${packName(context)} · '
                    '${data.health.branches.length} '
                    'branch${data.health.branches.length == 1 ? '' : 'es'}',
            caption: _today()),
        if (branches.isNotEmpty) ...[
          const SizedBox(height: 2),
          TeamFitText(branches,
              style: RvmType.caption.copyWith(color: p.shellMuted)),
        ],
        const SizedBox(height: RvmSpacing.md),
        PackStatsRow(stats: [
          PackStat(
              value: '${data.joined}/${data.expected}',
              label: 'Joined Mon',
              onTap: () => context.push('/ops/joining')),
          PackStat(
              value: money == null
                  ? '—'
                  : RvmMoney.fromPaise(money.totalCollected),
              label: 'Collected',
              onTap: money == null
                  ? null
                  : () => context.push('/ops/fees-report')),
          PackStat(
              value:
                  money == null ? '—' : RvmMoney.fromPaise(money.totalOverdue),
              label: 'Overdue',
              onTap: () => context.push('/fees')),
        ]),
        const SizedBox(height: RvmSpacing.md),
        TeamOutlineButton(
          label: 'Admin Manager scorecards',
          icon: Icons.stacked_bar_chart_outlined,
          block: true,
          onPressed: () => context.push('/scorecards/branches'),
        ),
      ],
    ));
  }

  Widget _adminBody(BuildContext context, _OpsData data) {
    final p = context.palette;
    final past48 = data.count('complaints_past_48_hours');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (past48 > 0) ...[
          TeamCard(
            variant: TeamCardVariant.highlight,
            color: p.dangerTint,
            onTap: () => context.push('/complaints?filter=overdue'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$past48 complaints past 48 hours',
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.danger)),
                const SizedBox(height: 2),
                Text(
                    'At 48 hours they move to the Head of Operations. Reply now.',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ],
            ),
          ),
          stage2Gap,
        ],
        _deskQueues(context, data),
        stage2Gap,
        _branchHealth(context, data),
        stage2Gap,
        _overdueAges(context, data),
        stage2Gap,
        TeamListCard(rows: [
          TeamListRow(
            title: 'My scorecard',
            subtitle: data.card == null
                ? 'Open your scorecard'
                : '${data.onTarget} of ${data.judged} on target this week',
            icon: Icons.insights_outlined,
            onTap: () => context.push('/scorecards'),
          ),
        ]),
      ],
    );
  }

  Widget _hooBody(BuildContext context, _OpsData data) {
    final p = context.palette;
    final moneyByBranch = {
      for (final b in data.money?.branches ?? const <BranchMoneyRow>[])
        b.locationId: b,
    };
    final past48 = data.count('complaints_past_48_hours');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final branch in data.health.branches) ...[
          TeamCard(
            onTap: () =>
                _openBranch(context, branch.locationId, branch.name),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TeamFitText(branch.name,
                    style: RvmType.body
                        .copyWith(fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: RvmSpacing.xs),
                TeamInfoRow(
                    label: 'Joined Mon',
                    value:
                        '${branch.joining?.joined ?? 0}/${branch.joining?.expected ?? 0}'
                        '${_pct(branch.joining?.joined, branch.joining?.expected)}',
                    mono: true),
                if (moneyByBranch[branch.locationId] != null)
                  TeamInfoRow(
                      label: 'Collected',
                      value: RvmMoney.fromPaise(
                          moneyByBranch[branch.locationId]!.collectedPaise),
                      mono: true),
                TeamInfoRow(
                    label: 'Attendance',
                    value: branch.attendancePct == null
                        ? '—'
                        : '${branch.attendancePct!.toStringAsFixed(0)}%',
                    mono: true),
                TeamInfoRow(
                    label: 'Dropouts',
                    value: '${branch.dropouts ?? '—'}',
                    mono: true),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
        ],
        if (past48 > 0) ...[
          TeamCard(
            variant: TeamCardVariant.highlight,
            color: p.dangerTint,
            onTap: () => context.push('/complaints?filter=overdue'),
            child: Text('$past48 complaints past 48 hours · now yours to close',
                style: RvmType.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.danger)),
          ),
          stage2Gap,
        ],
        if (data.alerts != null && data.alerts!.alerts.isNotEmpty) ...[
          _joiningAlerts(context, data.alerts!),
          stage2Gap,
        ],
        _deskQueues(context, data),
        if (data.money != null) ...[
          stage2Gap,
          TeamListCard(rows: [
            TeamListRow(
              title: 'Total fees report',
              subtitle: 'Collected, due and overdue by branch',
              icon: Icons.receipt_long_outlined,
              onTap: () => context.push('/ops/fees-report'),
            ),
          ]),
        ],
      ],
    );
  }

  Widget _deskQueues(BuildContext context, _OpsData data) {
    final rows = <Widget>[];
    void add(
        String key, String title, String caption, IconData icon, String route,
        {bool bad = false}) {
      if (!data.has(key)) return;
      rows.add(TeamListRow(
        title: title,
        subtitle: caption,
        icon: icon,
        onTap: () => context.push(route),
        trailing: PackCount(data.count(key), bad: bad),
      ));
    }

    add(
        'fee_plan_pending',
        'App sign-ups waiting for a fee plan',
        'Head of Operations enters the plan',
        Icons.assignment_outlined,
        '/desk/fee-plan');
    add(
        'paid_number_not_linked',
        'Paid students not linked',
        'Their number is not on their admission',
        Icons.link_rounded,
        '/desk/link');
    add('phone_change_requests', 'Phone change requests', 'Oldest first',
        Icons.sync_alt_rounded, '/desk/phone-changes');
    add(
        'extra_view_requests',
        'Extra video views',
        'Asked by students this week',
        Icons.play_circle_outline_rounded,
        '/desk/views');
    add(
        'complaints_open',
        'Open complaints',
        '${data.count('complaints_past_48_hours')} past 48 hours',
        Icons.chat_bubble_outline_rounded,
        '/complaints',
        bad: data.count('complaints_open') > 0);
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    final total = rows.length == 1
        ? 1
        : data.count('fee_plan_pending') +
            data.count('paid_number_not_linked') +
            data.count('phone_change_requests') +
            data.count('extra_view_requests') +
            data.count('complaints_open');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackSection(
            title: 'Waiting at the student desk', caption: '$total items'),
        const SizedBox(height: RvmSpacing.sm),
        TeamListCard(rows: rows),
      ],
    );
  }

  void _openBranch(BuildContext context, int locationId, String? name) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            OpsBranchScreen(locationId: locationId, branchName: name)));
  }

  Widget _joiningAlerts(BuildContext context, OpsAlerts alerts) {
    final p = context.palette;
    final threshold = alerts.thresholdPct;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackSection(
            title: 'Joining alerts',
            caption: '${alerts.alerts.length} under '
                '${threshold == null ? '70' : threshold.toStringAsFixed(0)}%'),
        const SizedBox(height: RvmSpacing.sm),
        TeamListCard(rows: [
          for (final a in alerts.alerts)
            TeamListRow(
              title: a.branchName ?? 'Branch ${a.locationId}',
              subtitle: '${a.joined} of ${a.expected} joined'
                  '${a.joinedPct == null ? '' : ' · ${a.joinedPct!.toStringAsFixed(1)}%'}',
              icon: Icons.trending_down_rounded,
              onTap: () => _openBranch(context, a.locationId, a.branchName),
              trailing: PackCount(a.joined,
                  bad: true, zero: a.joined == 0),
            ),
        ]),
        const SizedBox(height: RvmSpacing.xs),
        TeamFitText('Branches under the joining line. Tap one to drill down.',
            style: RvmType.bodySm.copyWith(color: p.textMuted)),
      ],
    );
  }

  Widget _branchHealth(BuildContext context, _OpsData data) {
    final rows = data.health.branches;
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PackSection(
            title: 'Branch health', caption: 'This week · counts only'),
        const SizedBox(height: RvmSpacing.sm),
        for (final b in rows) ...[
          TeamCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _mini('${b.admissions ?? '—'}', 'Admissions')),
                Expanded(
                    child: _mini(
                        '${b.joining?.joined ?? 0}/${b.joining?.expected ?? 0}',
                        'Joined')),
                Expanded(
                    child: _mini(
                        b.attendancePct == null
                            ? '—'
                            : '${b.attendancePct!.toStringAsFixed(0)}%',
                        'Attendance')),
                Expanded(child: _mini('${b.dropouts ?? '—'}', 'Dropouts')),
              ],
            ),
          ),
          if (b != rows.last) const SizedBox(height: RvmSpacing.s3),
        ],
      ],
    );
  }

  Widget _mini(String value, String label) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamFitText(value, style: RvmType.h2.copyWith(color: p.text)),
        TeamFitText(label, style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }

  Widget _overdueAges(BuildContext context, _OpsData data) {
    if (data.overdueTotal == 0) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PackSection(
            title: 'Overdue students by age',
            caption: '${data.overdueTotal} students'),
        const SizedBox(height: RvmSpacing.sm),
        TeamListCard(rows: [
          _ageRow(context, '1 to 30 days', 'Fee callers working them',
              data.overdue1to30),
          _ageRow(context, '31 to 60 days', 'Call and meet in person',
              data.overdue31to60),
          _ageRow(context, 'More than 60 days',
              'Decide with the Head of Operations', data.overdueOver60,
              bad: true),
        ]),
      ],
    );
  }

  Widget _ageRow(BuildContext context, String title, String caption, int count,
      {bool bad = false}) {
    return TeamListRow(
      title: title,
      subtitle: caption,
      onTap: () => context.push('/fees?tab=overdue'),
      trailing: PackCount(count, bad: bad, zero: count == 0),
    );
  }

  Future<void> _startFeeCalls() async {
    try {
      final next = await stage2Repository().feesNext();
      final row = next.row;
      if (!mounted) return;
      if (row == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No student is due for a call now.')));
        return;
      }
      Navigator.of(context)
          .push(MaterialPageRoute(
              builder: (_) =>
                  FeeDetailScreen(admissionId: row.admissionId, initial: row)))
          .then((_) {
        _load();
      });
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  String _today() {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    final now = widget.clock?.call() ?? DateTime.now();
    return '${days[now.weekday - 1]} ${now.day} ${months[now.month - 1]}';
  }

  static String _pct(int? joined, int? expected) {
    if (joined == null || expected == null || expected == 0) return '';
    return ' · ${(joined * 100 / expected).round()}%';
  }
}

class AbsentStreaksScreen extends StatefulWidget {
  const AbsentStreaksScreen({super.key});
  @override
  State<AbsentStreaksScreen> createState() => _AbsentStreaksScreenState();
}

class _AbsentStreaksScreenState extends State<AbsentStreaksScreen> {
  Future<List<AbsentStreak>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<AbsentStreak>>? _load() {
    setState(() {
      _future = stage2Repository().absentStreaks();
    });
    return _future;
  }

  Future<void> _revealAbsent(AbsentStreak s) async {
    try {
      final result = await getIt<CallLauncher>().dial(() => stage2Repository()
          .revealAbsent(s.studentId,
              key: 'absent-reveal-${DateTime.now().microsecondsSinceEpoch}'));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message)));
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.bg,
      appBar: AppBar(
        title: const Text('Absent 3 in a row'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<List<AbsentStreak>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading absences…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final rows = snapshot.data ?? const <AbsentStreak>[];
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                if (rows.isEmpty)
                  stage2Empty('Nobody has missed 3 classes in a row.')
                else ...[
                  PackSection(title: 'Students', caption: '${rows.length}'),
                  const SizedBox(height: RvmSpacing.sm),
                  TeamListCard(rows: [
                    for (final s in rows)
                      TeamListRow(
                        title: s.studentName,
                        subtitleWidget: Stage2RowLines(
                          lines: [
                            '${s.admissionNumber}${s.batchName == null ? '' : ' · ${s.batchName}'}',
                            'Last absent ${s.lastAbsent ?? '—'}',
                            if (s.streakCount > 0 || s.missedClasses > 0)
                              '${s.streakCount} in a row · ${s.missedClasses} missed',
                            if (s.phoneMasked != null) s.phoneMasked!,
                          ],
                          pills: [
                            if (s.feeHold)
                              const TeamPill(
                                  label: 'Fee hold',
                                  tone: TeamPillTone.warning),
                            if (s.dropoutRecommended)
                              const TeamPill(
                                  label: 'Dropout recommended',
                                  tone: TeamPillTone.danger),
                          ],
                        ),
                        trailing: IconButton(
                          tooltip: 'Call',
                          onPressed: () => _revealAbsent(s),
                          icon: Icon(Icons.call_outlined,
                              color: context.palette.primary),
                        ),
                      ),
                  ]),
                  stage2Gap,
                  const TeamNotice(
                    text:
                        'A student on fee hold is on this list; the reason is the fee. '
                        'Call from here to reach the number on the admission.',
                    icon: Icons.info_outline_rounded,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class FeesListScreen extends StatefulWidget {
  const FeesListScreen({super.key, this.initialTab = 'today'});
  final String initialTab;
  @override
  State<FeesListScreen> createState() => _FeesListScreenState();
}

class _FeesListScreenState extends State<FeesListScreen> {
  static const _tabs = ['today', 'overdue', 'upcoming'];
  static const _labels = ['Today', 'Overdue', 'Upcoming'];

  late String _tab = widget.initialTab;
  Future<FeeList>? _future;
  ({int today, int overdue, int upcoming}) _counts =
      (today: 0, overdue: 0, upcoming: 0);
  String? _age;
  bool _calling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<FeeList>? _load() {
    setState(() {
      _future = stage2Repository().fees(tab: _tab).then((list) {
        _counts =
            (today: list.today, overdue: list.overdue, upcoming: list.upcoming);
        return list;
      });
    });
    return _future;
  }

  List<String> get _tabLabels {
    final counts = [_counts.today, _counts.overdue, _counts.upcoming];
    return [
      for (var i = 0; i < _tabs.length; i++) '${_labels[i]} ${counts[i]}',
    ];
  }

  bool _matchesAge(FeeFollowup row) {
    final days = row.daysOverdue;
    return switch (_age) {
      null => true,
      '1-7' => days >= 1 && days <= 7,
      '8-30' => days >= 8 && days <= 30,
      '31-60' => days >= 31 && days <= 60,
      '60+' => days > 60,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Fees follow-up'),
        actions: [
          IconButton(
            tooltip: 'Give a colleague access',
            onPressed: _share,
            icon: const Icon(Icons.group_add_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<FeeList>(
        key: ValueKey('$_tab-${_age ?? 'all'}'),
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          if (loading && !snapshot.hasData) {
            return const AppLoading(label: 'Loading follow-ups…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final list = snapshot.data!;
          final rows = list.rows.where(_matchesAge).toList();
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                TeamSegmentedTabs(
                  labels: _tabLabels,
                  selectedIndex: _tabs.indexOf(_tab),
                  onChanged: (i) {
                    if (_tabs[i] == _tab) return;
                    _tab = _tabs[i];
                    _load();
                  },
                ),
                const SizedBox(height: RvmSpacing.s3),
                Row(
                  children: [
                    Expanded(
                      child: TeamTextButton(
                        label: 'Start calling',
                        onPressed: list.rows.isEmpty || _calling
                            ? null
                            : () => _startCalling(list),
                      ),
                    ),
                  ],
                ),
                if (_tab == 'overdue') ...[
                  Wrap(
                    spacing: RvmSpacing.sm,
                    runSpacing: RvmSpacing.xs,
                    children: [
                      _ageChip('All', null),
                      _ageChip('1 to 7 days', '1-7'),
                      _ageChip('8 to 30 days', '8-30'),
                      _ageChip('31 to 60 days', '31-60'),
                      _ageChip('More than 60', '60+'),
                    ],
                  ),
                  const SizedBox(height: RvmSpacing.s3),
                ],
                if (rows.isEmpty)
                  TeamCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            _tab == 'today'
                                ? "Today's list is done"
                                : 'No students ${_labels[_tabs.indexOf(_tab)].toLowerCase()}',
                            style: RvmType.body.copyWith(
                                fontWeight: FontWeight.w700, color: p.text)),
                        const SizedBox(height: 2),
                        Text(
                            _tab == 'today'
                                ? 'Nobody is due for a call now. Promised dates come back on the day promised.'
                                : 'The list is empty for this tab.',
                            style: RvmType.bodySm.copyWith(color: p.textMuted)),
                      ],
                    ),
                  )
                else
                  TeamListCard(rows: [
                    for (final row in rows) _feeRow(context, row),
                  ]),
                stage2Gap,
                TeamListCard(rows: [
                  TeamListRow(
                    title: 'Old portal list',
                    subtitle:
                        'Students from the old portal · not counted in any number',
                    icon: Icons.history_rounded,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const LegacyFeesScreen())),
                  ),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _ageChip(String label, String? value) {
    return ChoiceChip(
      selected: _age == value,
      label: Text(label),
      onSelected: (_) {
        if (_age == value) return;
        _age = value;
        _load();
      },
    );
  }

  Widget _feeRow(BuildContext context, FeeFollowup row) {
    final p = context.palette;
    final outcome = row.lastOutcome;
    final line = [
      '${row.daysOverdue} days overdue',
      if (row.hasAmounts)
        'Due ${RvmMoney.fromPaise(row.totalDuePaise ?? 0)}'
            '${(row.overduePaise ?? 0) > 0 ? ' · overdue ${RvmMoney.fromPaise(row.overduePaise!)}' : ''}',
      '${row.admissionNumber} · ${row.courses ?? 'Course'}'
          '${row.batchName == null ? '' : ' · ${row.batchName}'}',
      if (row.lastRemark != null) '“${row.lastRemark}”',
      '${row.phoneMasked ?? 'number masked'}'
          '${outcome == null ? '' : ' · $outcome'}',
    ];
    return TeamListRow(
      title: row.studentName,
      onTap: () => _open(row),
      subtitleWidget: Stage2RowLines(
        lines: line,
        danger: {if (row.daysOverdue > 0) 0},
      ),
      trailing: IconButton(
        tooltip: 'Call',
        onPressed: _calling ? null : () => _call(row),
        icon: Icon(Icons.call_outlined, color: p.primary),
      ),
    );
  }

  Future<void> _startCalling(FeeList list) async {
    try {
      final next = await stage2Repository().feesNext();
      if (!mounted) return;
      _open(next.row ?? list.rows.first);
    } catch (_) {
      if (mounted) _open(list.rows.first);
    }
  }

  void _open(FeeFollowup row) {
    Navigator.of(context)
        .push(MaterialPageRoute(
            builder: (_) =>
                FeeDetailScreen(admissionId: row.admissionId, initial: row)))
        .then((_) {
      _load();
    });
  }

  Future<void> _call(FeeFollowup row) async {
    setState(() => _calling = true);
    try {
      final result = await getIt<CallLauncher>().dial(() => stage2Repository()
          .revealFee(row.admissionId,
              key: 'fee-reveal-${DateTime.now().microsecondsSinceEpoch}'));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
      if (result is CallDialerOpened) _open(row);
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _calling = false);
    }
  }

  Future<void> _share() async {
    try {
      final shares = await stage2Repository().feeShares();
      if (!mounted) return;
      final userId = await showTeamDialog<String>(
        context: context,
        builder: (_) => _ShareDialog(shares: shares),
      );
      if (userId != null && userId.isNotEmpty) {
        await stage2Repository().addFeeShare(userId);
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('List shared.')));
        }
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }
}

class _ShareDialog extends StatefulWidget {
  const _ShareDialog({required this.shares});
  final FeeShares shares;
  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _stop(FeeShare s) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await stage2Repository().removeFeeShare(s.userId);
      if (mounted) Navigator.of(context).pop(_controller.text.trim());
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _error = failure.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      scrollable: true,
      title: const Text('Give a colleague access'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
              'They see this same list and call from their own phone. They never see an amount.',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.sm),
          for (final s in widget.shares.mine)
            TeamListRow(
              title: s.name,
              subtitle: 'Fee caller',
              trailing: TeamTextButton(
                label: 'Remove',
                size: TeamButtonSize.md,
                onPressed: _busy ? null : () => _stop(s),
              ),
            ),
          if (widget.shares.mine.isNotEmpty) stage2Gap,
          TeamField(
            label: 'Staff user id',
            child: TextField(
              controller: _controller,
              decoration: const InputDecoration(
                  helperText: 'A portal login of this branch'),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
          ],
        ],
      ),
      actions: [
        TeamDialogActions(
          cancelLabel: 'Done',
          confirmLabel: 'Give access',
          onConfirm: _busy
              ? null
              : () => Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
  }
}

class FeeDetailScreen extends StatefulWidget {
  const FeeDetailScreen({super.key, required this.admissionId, this.initial});
  final String admissionId;
  final FeeFollowup? initial;
  @override
  State<FeeDetailScreen> createState() => _FeeDetailScreenState();
}

class _FeeDetailScreenState extends State<FeeDetailScreen> {
  Future<List<FeeHistoryRow>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<FeeHistoryRow>>? _load() {
    setState(() {
      _future = stage2Repository().feeHistory(widget.admissionId);
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = widget.initial;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Fee follow-up'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<List<FeeHistoryRow>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the follow-up…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final history = snapshot.data ?? const <FeeHistoryRow>[];
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                if (row != null) _studentHeader(context, row),
                const SizedBox(height: RvmSpacing.md),
                TeamButtonPair(
                  labels: const [
                    (label: 'Call the student', icon: Icons.call_outlined),
                    (label: 'Save an outcome', icon: Icons.edit_note),
                  ],
                  builder: (paired) => [
                    TeamFadeButton(
                      label: 'Call the student',
                      icon: Icons.call_outlined,
                      block: true,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: _call,
                    ),
                    TeamOutlineButton(
                      label: 'Save an outcome',
                      icon: Icons.edit_note,
                      block: true,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: _outcome,
                    ),
                  ],
                ),
                if (row != null) ...[
                  stage2Gap,
                  TeamCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TeamInfoRow(
                            label: 'Admission', value: row.admissionNumber),
                        TeamInfoRow(label: 'Course', value: row.courses ?? '—'),
                        TeamInfoRow(
                            label: 'Batch', value: row.batchName ?? '—'),
                      ],
                    ),
                  ),
                ],
                if (row != null && row.hasAmounts) ...[
                  stage2Gap,
                  TeamCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TeamInfoRow(
                            label: 'Course fee',
                            value: RvmMoney.fromPaise(row.courseFeePaise ?? 0),
                            mono: true),
                        TeamInfoRow(
                            label: 'Paid',
                            value: RvmMoney.fromPaise(row.paidPaise ?? 0),
                            mono: true),
                        TeamInfoRow(
                            label: 'Balance',
                            value: RvmMoney.fromPaise(row.totalDuePaise ?? 0),
                            mono: true),
                        TeamInfoRow(
                            label: 'Overdue',
                            value: RvmMoney.fromPaise(row.overduePaise ?? 0),
                            mono: true),
                      ],
                    ),
                  ),
                ],
                stage2Gap,
                TeamSectionHeader(
                    title: 'Follow-ups', count: '${history.length}'),
                const SizedBox(height: RvmSpacing.sm),
                if (history.isEmpty)
                  stage2Empty('No follow-up yet.')
                else
                  TeamListCard(rows: [
                    for (final h in history)
                      TeamListRow(
                        title:
                            '${h.type}${h.outcome == null ? '' : ' · ${h.outcome}'}',
                        subtitleWidget: Stage2RowLines(lines: [
                          if (h.remark != null) h.remark!,
                          '${stage2DateTime(h.at)} · ${h.by}'
                              '${h.nextFollowupDate == null ? '' : ' · next ${h.nextFollowupDate}'}',
                        ]),
                      ),
                  ]),
                if (row == null || !row.hasAmounts) ...[
                  stage2Gap,
                  const TeamNotice(
                    text:
                        'Amounts are shown to the Head of Operations, the CEO and Super Admins. WhatsApp reminders need the Gallabox template, which the Team API does not serve to this screen yet.',
                    icon: Icons.info_outline_rounded,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _studentHeader(BuildContext context, FeeFollowup row) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamAvatar(name: row.studentName),
        const SizedBox(width: RvmSpacing.s3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TeamFitText(row.studentName,
                  style: RvmType.h2.copyWith(color: p.text)),
              TeamFitText(row.phoneMasked ?? 'number masked',
                  style: RvmType.mono.copyWith(color: p.textMuted)),
              if (row.daysOverdue > 0)
                TeamFitText('${row.daysOverdue} days overdue',
                    style: RvmType.bodySm.copyWith(
                        fontWeight: FontWeight.w700, color: p.danger)),
              if (row.lastRemark != null)
                TeamFitText('“${row.lastRemark}”',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _call() async {
    try {
      final result = await getIt<CallLauncher>().dial(() => stage2Repository()
          .revealFee(widget.admissionId,
              key: 'fee-reveal-${DateTime.now().microsecondsSinceEpoch}'));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
      if (result is CallDialerOpened) _outcome();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _outcome() async {
    final draft = await showTeamSheet<FeeOutcomeDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _FeeOutcomeSheet(studentName: widget.initial?.studentName),
    );
    if (draft == null) return;
    try {
      await stage2Repository().saveFeeOutcome(widget.admissionId, draft,
          key: 'fee-outcome-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Outcome saved.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }
}

class _FeeOutcomeSheet extends StatefulWidget {
  const _FeeOutcomeSheet({this.studentName});
  final String? studentName;
  @override
  State<_FeeOutcomeSheet> createState() => _FeeOutcomeSheetState();
}

class _FeeOutcomeSheetState extends State<_FeeOutcomeSheet> {
  static const _statuses = ['Answered', 'No answer'];

  FeeOutcomeDraft _draft = const FeeOutcomeDraft();
  final _remark = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final answered = _draft.status != 'No answer';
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
              TeamSheetHeader(
                  title: widget.studentName == null
                      ? 'Outcome'
                      : 'Outcome · ${widget.studentName}'),
              const SizedBox(height: RvmSpacing.s3),
              TeamFitText('Did the student answer?',
                  style: RvmType.body
                      .copyWith(fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: RvmSpacing.xs),
              TeamSegmentedTabs(
                labels: _statuses,
                selectedIndex: _statuses.indexOf(_draft.status),
                onChanged: (i) => setState(
                    () => _draft = _draft.copyWith(status: _statuses[i])),
              ),
              const SizedBox(height: RvmSpacing.s3),
              if (answered)
                TeamOutlineButton(
                  label: _draft.nextDate == null
                      ? 'He will pay on'
                      : 'He will pay on ${stage2Date(_draft.nextDate)}',
                  icon: Icons.event_outlined,
                  block: true,
                  onPressed: () => _pickDate(answered: true),
                )
              else ...[
                TeamFitText('Try again',
                    style: RvmType.label.copyWith(color: p.text)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.xs,
                  children: [
                    _tryChip('Tomorrow', 1),
                    _tryChip('In 2 days', 2),
                    ActionChip(
                      label: const Text('Pick a date'),
                      onPressed: () => _pickDate(answered: false),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: answered ? 'Remark (required)' : 'Remark',
                child: TextField(
                  controller: _remark,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                      hintText: answered
                          ? 'What did he say?'
                          : 'What happened on the call?'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: RvmSpacing.sm),
                Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamDarkButton(
                label: 'Save and next student',
                block: true,
                onPressed: () {
                  final draft = _draft.copyWith(remark: _remark.text);
                  if (answered && _remark.text.trim().isEmpty) {
                    setState(() => _error = 'Write what the student said.');
                    return;
                  }
                  final problem = draft.validate();
                  if (problem != null) {
                    setState(() => _error = problem);
                    return;
                  }
                  Navigator.of(context).pop(draft);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tryChip(String label, int days) {
    final today = DateTime.now();
    final target = DateTime(today.year, today.month, today.day + days);
    final selected = _draft.nextDate != null &&
        _draft.nextDate!.year == target.year &&
        _draft.nextDate!.month == target.month &&
        _draft.nextDate!.day == target.day;
    return ChoiceChip(
      selected: selected,
      label: Text(label),
      onSelected: (_) =>
          setState(() => _draft = _draft.copyWith(nextDate: target)),
    );
  }

  Future<void> _pickDate({required bool answered}) async {
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day + 1);
    final date =
        await pickStage2Date(context, _draft.nextDate ?? first, first: first);
    if (date != null && mounted) {
      setState(() => _draft = _draft.copyWith(nextDate: date));
    }
  }
}

class LegacyFeesScreen extends StatefulWidget {
  const LegacyFeesScreen({super.key});
  @override
  State<LegacyFeesScreen> createState() => _LegacyFeesScreenState();
}

class _LegacyFeesScreenState extends State<LegacyFeesScreen> {
  Future<FeeList>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<FeeList>? _load() {
    setState(() {
      _future = stage2Repository().fees(tab: 'overdue', source: 'legacy');
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Old portal list'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<FeeList>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the old portal list…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final rows = snapshot.data?.rows ?? const <FeeFollowup>[];
          return ListView(
            padding: stage2BodyPadding,
            children: [
              const TeamNotice(
                text:
                    'Re-sales and clean-up list. These students are kept out of collections, overdue counts, targets and every scorecard.',
                icon: Icons.history_rounded,
              ),
              stage2Gap,
              if (rows.isEmpty)
                stage2Empty('No students in the old portal list.')
              else
                TeamListCard(rows: [
                  for (final row in rows)
                    TeamListRow(
                      title: row.studentName,
                      subtitleWidget: Stage2RowLines(lines: [
                        'Old portal · ${row.admissionNumber} · ${row.courses ?? 'Course'}',
                        if (row.lastRemark != null) '“${row.lastRemark}”',
                        if (row.lastOutcome != null) row.lastOutcome!,
                      ]),
                    ),
                ]),
            ],
          );
        },
      ),
    );
  }
}

class OpsJoiningScreen extends StatefulWidget {
  const OpsJoiningScreen({super.key, this.branchId});
  final int? branchId;
  @override
  State<OpsJoiningScreen> createState() => _OpsJoiningScreenState();
}

class _OpsJoiningScreenState extends State<OpsJoiningScreen> {
  static const _phases = ['no_batch', 'allotted', 'joined'];
  static const _labels = ['No batch', 'Allotted', 'Joined'];

  int _tab = 0;
  Future<({OpsJoining joining, OpsJoiningCourses courses})>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<({OpsJoining joining, OpsJoiningCourses courses})>? _load() {
    setState(() {
      _future = _loadAll();
    });
    return _future;
  }

  Future<({OpsJoining joining, OpsJoiningCourses courses})> _loadAll() async {
    final repo = stage2Repository();
    final results = await Future.wait<Object>([
      repo.opsJoining(branchId: widget.branchId),
      repo.opsJoiningCourses(branchId: widget.branchId),
    ]);
    return (
      joining: results[0] as OpsJoining,
      courses: results[1] as OpsJoiningCourses,
    );
  }

  Future<void> _reason(JoiningStudent s) async {
    final reason = await showTeamDialog<String>(
      context: context,
      builder: (_) => Stage2NoteDialog(
        title: 'Why did ${s.studentName} not join?',
        label: 'Reason',
        confirmLabel: 'Save reason',
      ),
    );
    if (reason == null || reason.trim().length < 3) return;
    try {
      await stage2Repository().setJoiningReason(s.admissionId,
          reason: reason.trim(),
          key: 'joining-reason-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  void _allot(JoiningStudent s) {
    Navigator.of(context)
        .push(MaterialPageRoute(
            builder: (_) => BatchAllotScreen(
                admissionId: s.admissionId, studentName: s.studentName)))
        .then((_) {
      if (mounted) _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Joining'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<({OpsJoining joining, OpsJoiningCourses courses})>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading joining…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final data = snapshot.data!;
          final j = data.joining;
          final counts = [j.noBatch, j.allotted, j.joined];
          final students =
              j.students.where((s) => s.phase == _phases[_tab]).toList();
          final pct = j.joinedPct ??
              (j.expected == 0 ? 0 : (j.joined * 100 / j.expected));
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                PackHero(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PackHeroHeading(
                          title: 'Joining · ${j.date.isEmpty ? 'this Monday' : j.date}',
                          caption: 'Chart freezes Sun 9 PM'),
                      const SizedBox(height: RvmSpacing.md),
                      PackStatsRow(stats: [
                        PackStat(value: '${j.expected}', label: 'Expected'),
                        PackStat(value: '${j.joined}', label: 'Joined'),
                        PackStat(
                            value: '${pct.toStringAsFixed(1)}%',
                            label: 'Joined'),
                        PackStat(value: '${j.noBatch}', label: 'No batch'),
                      ]),
                    ],
                  ),
                ),
                Padding(
                  padding: stage2BodyPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TeamSegmentedTabs(
                        labels: [
                          for (var i = 0; i < 3; i++)
                            '${_labels[i]} ${counts[i]}',
                        ],
                        selectedIndex: _tab,
                        onChanged: (i) => setState(() => _tab = i),
                      ),
                      stage2Gap,
                      if (data.courses.courses.isNotEmpty) ...[
                        PackSection(
                            title: 'By course',
                            caption: data.courses.date.isEmpty
                                ? null
                                : data.courses.date),
                        const SizedBox(height: RvmSpacing.sm),
                        TeamListCard(rows: [
                          for (final c in data.courses.courses)
                            TeamListRow(
                              title: c.name,
                              subtitle: '${c.joined} of ${c.expected} joined'
                                  ' · ${c.notJoined} not joined',
                              trailing: PackCount(c.joined,
                                  zero: c.joined == 0),
                            ),
                        ]),
                        stage2Gap,
                      ],
                      if (students.isEmpty)
                        stage2Empty(
                            'Nobody is in ${_labels[_tab].toLowerCase()} on this Monday.')
                      else
                        TeamListCard(rows: [
                          for (final s in students) _studentRow(context, s),
                        ]),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _studentRow(BuildContext context, JoiningStudent s) {
    final p = context.palette;
    return TeamListRow(
      title: s.studentName,
      onTap: s.phase == 'no_batch' ? () => _allot(s) : null,
      subtitleWidget: Stage2RowLines(lines: [
        '${s.admissionNumber}'
            '${s.courses == null ? '' : ' · ${s.courses}'}'
            '${s.branchName == null ? '' : ' · ${s.branchName}'}',
        if (s.batchNames.isNotEmpty) 'Batches: ${s.batchNames.join(', ')}',
        if (s.reason != null && s.reason!.isNotEmpty) 'Reason: ${s.reason}',
      ]),
      trailing: IconButton(
        tooltip: 'Write the reason',
        onPressed: () => _reason(s),
        icon: Icon(Icons.edit_note_rounded, color: p.primary),
      ),
    );
  }
}

class BatchAllotScreen extends StatefulWidget {
  const BatchAllotScreen({super.key, this.studentName, required this.admissionId});
  final String? studentName;
  final String admissionId;

  @override
  State<BatchAllotScreen> createState() => _BatchAllotScreenState();
}

class _BatchAllotScreenState extends State<BatchAllotScreen> {
  Future<OpsBatchList>? _future;
  String? _banner;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<OpsBatchList>? _load() {
    setState(() {
      _future = stage2Repository().opsBatches(widget.admissionId);
    });
    return _future;
  }

  Future<void> _allot(OpsBatch b) async {
    setState(() => _busy = true);
    try {
      await stage2Repository().allotBatch(widget.admissionId, b.batchId,
          key: 'allot-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      setState(() => _banner = 'Allotted to ${b.name}.');
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joined() async {
    setState(() => _busy = true);
    try {
      await stage2Repository().markBatchJoined(widget.admissionId,
          key: 'joined-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      setState(() => _banner = 'Marked joined.');
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Batch allotment'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<OpsBatchList>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading batches…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final list = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                if (widget.studentName != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RvmSpacing.md),
                    child: Text(widget.studentName!,
                        style: RvmType.h2.copyWith(color: p.text)),
                  ),
                if (_banner != null) ...[
                  TeamCard(
                    variant: TeamCardVariant.goodNews,
                    child: Text(_banner!,
                        style: RvmType.bodySm
                            .copyWith(fontWeight: FontWeight.w700)),
                  ),
                  stage2Gap,
                ],
                const TeamNotice(
                  text:
                      'Batches of this student\'s course with live seats, starting 3 days ago to 14 days ahead. Allot puts him on the roster.',
                  icon: Icons.info_outline_rounded,
                ),
                stage2Gap,
                if (list.batches.isEmpty)
                  stage2Empty('No batch with live seats for this course yet.')
                else
                  TeamListCard(rows: [
                    for (final b in list.batches)
                      TeamListRow(
                        title: b.name,
                        subtitleWidget: Stage2RowLines(lines: [
                          '${b.startDate ?? '—'}'
                              '${b.startTime == null ? '' : ' · ${b.startTime}${b.endTime == null ? '' : '-${b.endTime}'}'}',
                          if (b.facultyName != null) 'Faculty ${b.facultyName}',
                        ]),
                        trailing: PackCount(b.seatsLeft,
                            zero: b.seatsLeft == 0),
                        onTap: _busy ? null : () => _allot(b),
                      ),
                  ]),
                stage2Gap,
                TeamFadeButton(
                  label: 'Mark joined',
                  icon: Icons.check_circle_outline,
                  block: true,
                  busy: _busy,
                  onPressed: _busy ? null : _joined,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class OpsDropoutScreen extends StatefulWidget {
  const OpsDropoutScreen({super.key});
  @override
  State<OpsDropoutScreen> createState() => _OpsDropoutScreenState();
}

class _OpsDropoutScreenState extends State<OpsDropoutScreen> {
  Future<OpsDropoutList>? _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<OpsDropoutList>? _load() {
    setState(() {
      _future = stage2Repository().opsDropouts();
    });
    return _future;
  }

  Future<void> _recommend() async {
    final out = await showTeamSheet<({String admissionId, String reason})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _DropoutRecommendSheet(),
    );
    if (out == null) return;
    setState(() => _busy = true);
    try {
      await stage2Repository().recommendDropout(out.admissionId,
          reason: out.reason,
          key: 'dropout-rec-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Recommendation sent to the Head of Operations.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(OpsDropout d, String decision) async {
    setState(() => _busy = true);
    try {
      await stage2Repository().decideDropout(d.id,
          decision: decision,
          key: 'dropout-decide-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(decision == 'mark'
                ? '${d.studentName} marked dropout.'
                : '${d.studentName} kept.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final canDecide = canSeeFeeFigures(packRole(context));
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Dropout'),
        actions: [
          IconButton(
              tooltip: 'Recommend a dropout',
              disabledColor: p.shellMuted,
              onPressed: _busy ? null : _recommend,
              icon: const Icon(Icons.person_remove_outlined)),
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<OpsDropoutList>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading dropouts…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final rows = snapshot.data!.dropouts;
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                const TeamNotice(
                  text:
                      'An Admin Manager recommends; the Head of Operations, the CEO and Super Admins decide. Marking stops the fee follow-up.',
                  icon: Icons.info_outline_rounded,
                ),
                stage2Gap,
                if (rows.isEmpty)
                  stage2Empty('No dropout recommendation waiting.')
                else
                  TeamListCard(rows: [
                    for (final d in rows) _dropoutRow(context, d, canDecide),
                  ]),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _dropoutRow(BuildContext context, OpsDropout d, bool canDecide) {
    final pending = d.isPending;
    return TeamListRow(
      title: d.studentName.isEmpty ? d.admissionId : d.studentName,
      subtitleWidget: Stage2RowLines(
        lines: [
          '${d.admissionNumber} · ${d.reason}',
          if (d.note != null && d.note!.isNotEmpty) '“${d.note}”',
          if (!pending && d.decisionNote != null) 'Decision: ${d.decisionNote}',
        ],
        pills: [
          TeamPill(
              label: switch (d.decision) {
                'pending' => 'Waiting',
                'marked' => 'Dropout',
                'kept' => 'Kept',
                _ => d.decision,
              },
              tone: pending
                  ? TeamPillTone.warning
                  : d.decision == 'marked'
                      ? TeamPillTone.danger
                      : TeamPillTone.success),
        ],
      ),
      trailing: pending && canDecide
          ? PopupMenuButton<String>(
              tooltip: 'Decide',
              enabled: !_busy,
              onSelected: (v) => _decide(d, v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'mark', child: Text('Mark dropout')),
                PopupMenuItem(value: 'keep', child: Text('Keep student')),
              ],
            )
          : null,
    );
  }
}

class _DropoutRecommendSheet extends StatefulWidget {
  const _DropoutRecommendSheet();
  @override
  State<_DropoutRecommendSheet> createState() => _DropoutRecommendSheetState();
}

class _DropoutRecommendSheetState extends State<_DropoutRecommendSheet> {
  final _admission = TextEditingController();
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _admission.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
              const TeamSheetHeader(title: 'Recommend a dropout'),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Admission id',
                child: TextField(controller: _admission),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Reason',
                child: TextField(
                  controller: _reason,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: RvmSpacing.sm),
                Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamDarkButton(
                label: 'Send to the Head of Operations',
                block: true,
                onPressed: () {
                  final admission = _admission.text.trim();
                  final reason = _reason.text.trim();
                  if (admission.isEmpty) {
                    setState(() => _error = 'Enter the admission id.');
                    return;
                  }
                  if (reason.length < 3) {
                    setState(() => _error = 'Write the reason.');
                    return;
                  }
                  Navigator.of(context)
                      .pop((admissionId: admission, reason: reason));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FeesReportScreen extends StatefulWidget {
  const FeesReportScreen({super.key});
  @override
  State<FeesReportScreen> createState() => _FeesReportScreenState();
}

class _FeesReportScreenState extends State<FeesReportScreen> {
  Future<TotalFeesReport>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<TotalFeesReport>? _load() {
    setState(() {
      _future = stage2Repository().totalFees();
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.bg,
      appBar: AppBar(
        title: const Text('Total fees report'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<TotalFeesReport>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the report…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final report = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                TeamCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TeamInfoRow(
                          label: 'Students',
                          value: '${report.students}',
                          mono: true),
                      TeamInfoRow(
                          label: 'Total fees',
                          value: RvmMoney.fromPaise(report.totalFeesPaise),
                          mono: true),
                      TeamInfoRow(
                          label: 'Collected',
                          value: RvmMoney.fromPaise(report.paidPaise),
                          mono: true),
                      TeamInfoRow(
                          label: 'Due',
                          value: RvmMoney.fromPaise(report.duePaise),
                          mono: true),
                    ],
                  ),
                ),
                stage2Gap,
                PackSection(title: 'By branch'),
                const SizedBox(height: RvmSpacing.sm),
                if (report.branches.isEmpty)
                  stage2Empty('No fees for these branches.')
                else
                  TeamListCard(rows: [
                    for (final b in report.branches) ...[
                      TeamListRow(
                        title: b.name,
                        subtitle:
                            '${b.students} students · collected ${RvmMoney.fromPaise(b.paidPaise)} · '
                            'due ${RvmMoney.fromPaise(b.duePaise)}',
                        trailing: PackCount(b.students, zero: true),
                      ),
                      for (final c in b.byCourse)
                        TeamListRow(
                          title: '· ${c.name}',
                          subtitle:
                              '${c.students} students · due ${RvmMoney.fromPaise(c.duePaise)}',
                        ),
                    ],
                  ]),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One branch's operations overview from `GET /api/team/ops/branches/{id}`
/// (Pack 04 item 18): the joining phase, the desk, absences, dropouts and,
/// for a money role, the branch's fees.
class OpsBranchScreen extends StatefulWidget {
  const OpsBranchScreen({super.key, required this.locationId, this.branchName});
  final int locationId;
  final String? branchName;

  @override
  State<OpsBranchScreen> createState() => _OpsBranchScreenState();
}

class _OpsBranchScreenState extends State<OpsBranchScreen> {
  Future<OpsBranchOverview>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<OpsBranchOverview>? _load() {
    setState(() {
      _future = stage2Repository().opsBranchOverview(widget.locationId);
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: Text(widget.branchName ?? 'Branch'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<OpsBranchOverview>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the branch…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final b = snapshot.data!;
          final fees = b.fees;
          String? money(String key) {
            final v = fees?[key];
            final n = v is num ? v.toInt() : int.tryParse('$v');
            return n == null ? null : RvmMoney.fromPaise(n);
          }

          final pct = b.joinedPct;
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                PackHero(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PackHeroHeading(
                          title: b.branchName ?? widget.branchName ?? 'Branch',
                          caption: b.date),
                      const SizedBox(height: RvmSpacing.md),
                      PackStatsRow(stats: [
                        PackStat(
                            value: '${b.joined}/${b.expected}',
                            label: 'Joined Mon'),
                        PackStat(
                            value: pct == null
                                ? '—'
                                : '${pct.toStringAsFixed(1)}%',
                            label: 'Joined'),
                        PackStat(
                            value: '${b.dropoutsPending ?? '—'}',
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
                      TeamCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TeamInfoRow(
                                label: 'No batch',
                                value: '${b.noBatch}',
                                mono: true),
                            TeamInfoRow(
                                label: 'Allotted',
                                value: '${b.allotted}',
                                mono: true),
                            TeamInfoRow(
                                label: 'Absent three in a row',
                                value: '${b.absentThreeInARow ?? '—'}',
                                mono: true),
                            TeamInfoRow(
                                label: 'Dropouts waiting',
                                value: '${b.dropoutsPending ?? '—'}',
                                mono: true),
                            if (money('total_fees_paise') != null)
                              TeamInfoRow(
                                  label: 'Total fees',
                                  value: money('total_fees_paise')!,
                                  mono: true),
                            if (money('paid_paise') != null)
                              TeamInfoRow(
                                  label: 'Collected',
                                  value: money('paid_paise')!,
                                  mono: true),
                            if (money('due_paise') != null)
                              TeamInfoRow(
                                  label: 'Due',
                                  value: money('due_paise')!,
                                  mono: true),
                          ],
                        ),
                      ),
                      if (b.desk != null) ...[
                        stage2Gap,
                        PackSection(
                            title: 'Student desk', caption: 'Open queues'),
                        const SizedBox(height: RvmSpacing.sm),
                        TeamCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (label, key) in const [
                                ('Complaints open', 'complaints_open'),
                                (
                                  'Complaint replies overdue',
                                  'complaints_reply_overdue'
                                ),
                                (
                                  'Complaint resolves overdue',
                                  'complaints_resolve_overdue'
                                ),
                                ('Complaints escalated', 'complaints_escalated'),
                                ('Phone changes open', 'phone_changes_open'),
                                ('View requests open', 'view_requests_open'),
                                ('Unlinked paid', 'unlinked_paid'),
                              ])
                                TeamInfoRow(
                                  label: label,
                                  value: '${b.desk![key] ?? 0}',
                                  mono: true,
                                ),
                            ],
                          ),
                        ),
                      ],
                      stage2Gap,
                      TeamListCard(rows: [
                        TeamListRow(
                          title: 'Joining',
                          subtitle: 'Everyone due this Monday',
                          icon: Icons.groups_outlined,
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => OpsJoiningScreen(
                                      branchId: b.locationId))),
                        ),
                        TeamListRow(
                          title: 'Absent three in a row',
                          subtitle: 'Students to call',
                          icon: Icons.person_off_outlined,
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const AbsentStreaksScreen())),
                        ),
                        TeamListRow(
                          title: 'Dropout recommendations',
                          subtitle: 'Waiting for a decision',
                          icon: Icons.person_remove_outlined,
                          onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const OpsDropoutScreen())),
                        ),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
