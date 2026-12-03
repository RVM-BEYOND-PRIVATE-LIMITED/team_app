import 'dart:math' as math;

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_performance_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_performance_shared.dart';
import 'crm_shared.dart';

/// `/crm/performance` — the sales lead's read-only performance list
/// (team_app #163). Week chips, filter chips, tiles and one card per person;
/// the caller's own numbers are #159's cards on the CRM home. Management and
/// editing stay on the web: there is no write, export or share control here.
class CrmPerformanceScreen extends StatefulWidget {
  const CrmPerformanceScreen({super.key});

  @override
  State<CrmPerformanceScreen> createState() => _CrmPerformanceScreenState();
}

class _CrmPerformanceScreenState extends State<CrmPerformanceScreen>
    with CrmRefreshTimerMixin {
  int _week = 0;
  String? _branch;
  String? _verdict;
  String? _topic;
  bool _loading = true;
  bool _opened = false;
  bool _settingsLoaded = false;
  Failure? _failure;
  CrmPerformanceTeam? _team;
  CrmPerfSettings? _settings;

  @override
  Duration get refreshInterval => const Duration(seconds: 30);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void onRefreshTick() => _load(silent: true);

  ({DateTime from, DateTime to}) _window(int index) {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    if (index == 2) {
      return (from: DateTime(day.year, day.month), to: day);
    }
    final monday = day.subtract(Duration(days: day.weekday - DateTime.monday));
    if (index == 1) {
      final last = monday.subtract(const Duration(days: 7));
      return (from: last, to: last.add(const Duration(days: 6)));
    }
    return (from: monday, to: monday.add(const Duration(days: 6)));
  }

  Future<void> _load({bool silent = false}) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    if (!silent) setState(() => _loading = true);
    final window = _window(_week);
    try {
      final team = await repo.performanceTeam(
        from: crmDateOnly(window.from),
        to: crmDateOnly(window.to),
        branchId: _branch,
        verdict: _verdict,
        topic: _topic,
        opened: !_opened,
      );
      _opened = true;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _team = team;
      });
      await _loadSettings();
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Future<void> _loadSettings() async {
    if (_settingsLoaded) return;
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      final settings = await repo.performanceSettings();
      _settingsLoaded = true;
      if (!mounted) return;
      setState(() => _settings = settings);
    } catch (_) {
      // The list still works; the branch and topic chips stay out.
    }
  }

  Future<void> _selectWeek(int index) async {
    if (index == _week) return;
    setState(() => _week = index);
    await _load();
  }

  Future<void> _filter({String? branch, String? verdict, String? topic}) async {
    setState(() {
      if (branch != null) _branch = branch.isEmpty ? null : branch;
      if (verdict != null) _verdict = verdict.isEmpty ? null : verdict;
      if (topic != null) _topic = topic.isEmpty ? null : topic;
    });
    await _load();
  }

  void _resetFilters() {
    setState(() {
      _branch = null;
      _verdict = null;
      _topic = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Performance'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            disabledColor: context.palette.shellMuted,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final failure = _failure;
    if (failure != null && _team == null) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    final team = _team;
    if (_loading && team == null) {
      return const AppLoading(label: 'Loading the performance list…');
    }
    if (team == null) return const SizedBox.shrink();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.md),
        children: [
          TeamSegmentedTabs(
            labels: crmPeriodLabels,
            selectedIndex: _week,
            onChanged: _selectWeek,
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (team.from != null && team.to != null)
            CrmPerfNote(
                text:
                    '${crmShortDate(team.from)} – ${crmShortDate(team.to)}'),
          const SizedBox(height: RvmSpacing.sm),
          _filters(team),
          const SizedBox(height: RvmSpacing.md),
          if (team.tiles.isNotEmpty)
            Wrap(
              spacing: RvmSpacing.md,
              runSpacing: RvmSpacing.md,
              children: [
                for (final tile in team.tiles.take(4))
                  SizedBox(
                    width: 140,
                    child: TeamCard(
                      child: CrmPerfStat(
                          value: tile.value, label: tile.label),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: RvmSpacing.md),
          _entries(),
          const SizedBox(height: RvmSpacing.md),
          if (team.people.isEmpty)
            const AppEmpty(
                message: 'No caller matches these filters.',
                icon: Icons.people_outline)
          else
            for (final person in team.people) ...[
              _personCard(person, team.callingUnavailable),
              const SizedBox(height: RvmSpacing.sm),
            ],
        ],
      ),
    );
  }

  Widget _filters(CrmPerformanceTeam team) {
    final p = context.palette;
    final branches = _settings?.branches ?? team.branches;
    final topics = _settings?.topics ??
        [for (final topic in team.topics) CrmPerfSettingTopic(code: topic)];
    final verdicts = const [
      (wire: '', label: 'All'),
      (wire: 'pass', label: 'Pass'),
      (wire: 'needs_training', label: 'Needs training'),
      (wire: 'pending', label: 'Pending'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: RvmSpacing.sm,
          runSpacing: RvmSpacing.xs,
          children: [
            for (final verdict in verdicts)
              ChoiceChip(
                label: Text(verdict.label),
                selected: _verdict ==
                    (verdict.wire.isEmpty ? null : verdict.wire),
                onSelected: (_) => _filter(verdict: verdict.wire),
              ),
          ],
        ),
        if (branches.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              ChoiceChip(
                label: const Text('All branches'),
                selected: _branch == null,
                onSelected: (_) => _filter(branch: ''),
              ),
              for (final branch in branches)
                ChoiceChip(
                  label: Text(branch.name),
                  selected: _branch == branch.id,
                  onSelected: (_) => _filter(branch: branch.id),
                ),
            ],
          ),
        ],
        if (topics.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              ChoiceChip(
                label: const Text('All topics'),
                selected: _topic == null,
                onSelected: (_) => _filter(topic: ''),
              ),
              for (final topic in topics)
                ChoiceChip(
                  label: Text(topic.title ?? topic.code),
                  selected: _topic == topic.code,
                  onSelected: (_) => _filter(topic: topic.code),
                ),
            ],
          ),
        ],
        if (_branch != null || _verdict != null || _topic != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: _resetFilters,
              child: Text('Clear filters',
                  style: RvmType.bodySm.copyWith(color: p.primary)),
            ),
          ),
      ],
    );
  }

  Widget _entries() {
    final p = context.palette;
    return TeamListCard(rows: [
      TeamListRow(
        icon: Icons.event_repeat_outlined,
        title: 'Weekly one-on-ones',
        subtitle: 'Mark or move this week’s meetings',
        onTap: () => context.push('/crm/performance/one-on-ones'),
      ),
      TeamListRow(
        icon: Icons.grid_on_outlined,
        title: 'Training matrix',
        subtitle: 'Callers and the 18 topics',
        onTap: () => context.push('/crm/performance/training/matrix'),
      ),
      TeamListRow(
        icon: Icons.school_outlined,
        title: 'Training sessions',
        subtitle: 'What is scheduled',
        trailing: Icon(Icons.chevron_right_rounded,
            size: 18, color: p.textMuted),
        onTap: () => context.push('/crm/performance/training/sessions'),
      ),
    ]);
  }

  Widget _personCard(CrmPerfPersonCard person, bool callingUnavailable) {
    final p = context.palette;
    final calling = callingUnavailable ? 'Pending' : crmPct(person.callingPct);
    return TeamCard(
      onTap: () => context.push('/crm/performance/people/'
          '${Uri.encodeComponent(person.employeeId)}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(person.name,
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text)),
              ),
              TeamPill(
                label: crmVerdictLabel(person.verdict),
                tone: TeamPillTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(
            'Combined ${crmPct(person.combinedPct)} · '
            'Quiz ${crmPct(person.quizPct)} · '
            'One-on-one ${crmPct(person.oneOnOnePct)} · '
            'Skill test ${crmPct(person.skillTestPct)} · '
            'Calling $calling',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          if (person.weakTopics.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text(
              'Weak: ${person.weakTopics.take(3).join(', ')}',
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          ],
          if (person.nextOneOnOne != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text(
              'Next one-on-one ${crmDateTime(person.nextOneOnOne!.at)}',
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// `/crm/performance/people/:id` — one caller's page, read-only (team_app
/// #163). The default window is the 12 weeks ending today. No edit, mark,
/// note, export or share control.
class CrmPerfPersonScreen extends StatefulWidget {
  const CrmPerfPersonScreen({super.key, required this.employeeId});

  final String employeeId;

  @override
  State<CrmPerfPersonScreen> createState() => _CrmPerfPersonScreenState();
}

class _CrmPerfPersonScreenState extends State<CrmPerfPersonScreen> {
  bool _loading = true;
  bool _opened = false;
  Failure? _failure;
  CrmPerfPersonDetail? _person;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    setState(() => _loading = true);
    final today = DateTime.now();
    final to = DateTime(today.year, today.month, today.day);
    final from = to.subtract(const Duration(days: 83));
    try {
      final person = await repo.performancePerson(
        widget.employeeId,
        from: crmDateOnly(from),
        to: crmDateOnly(to),
        opened: !_opened,
      );
      _opened = true;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _person = person;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: Text(_person?.name ?? 'Caller'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            disabledColor: context.palette.shellMuted,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final failure = _failure;
    if (failure != null && _person == null) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    final person = _person;
    if (_loading && person == null) {
      return const AppLoading(label: 'Loading this caller…');
    }
    if (person == null) return const SizedBox.shrink();
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.md),
      children: [
        _card(
          title: 'Weekly trend',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CrmPerfNote(
                  text: 'Pass mark ${crmPct(person.passPercent)}'),
              const SizedBox(height: RvmSpacing.sm),
              SizedBox(
                height: 160,
                child: CustomPaint(
                  painter: _TrendPainter(
                    points: person.weekly,
                    passPercent: person.passPercent,
                    grid: p.border,
                    lineColors: [p.primary, p.info, p.success, p.danger],
                    caption: p.textMuted,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              const SizedBox(height: RvmSpacing.xs),
              Wrap(
                spacing: RvmSpacing.md,
                children: [
                  _legend('Quiz', p.primary),
                  _legend('One-on-one', p.info),
                  _legend('Calling', p.success),
                  _legend('Combined', p.danger),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _card(
          title: 'One-on-one history',
          child: person.oneOnOnes.isEmpty
              ? const CrmPerfNote(text: 'No one-on-ones yet.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < person.oneOnOnes.length; i++) ...[
                      if (i > 0) const SizedBox(height: RvmSpacing.sm),
                      _oneOnOne(person.oneOnOnes[i]),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _card(
          title: 'Skill tests',
          child: person.skillTests.isEmpty
              ? const CrmPerfNote(text: 'No skill tests yet.')
              : Column(
                  children: [
                    for (final test in person.skillTests)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: RvmSpacing.xs),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                test.name ?? 'Skill test',
                                style: RvmType.body.copyWith(color: p.text),
                              ),
                            ),
                            Text(crmPct(test.pct),
                                style: RvmType.label
                                    .copyWith(color: p.textMuted)),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _card(
          title: 'Quiz by topic',
          child: person.quizByTopic.isEmpty
              ? const CrmPerfNote(text: 'No quiz answers yet.')
              : Column(
                  children: [
                    for (final topic in person.quizByTopic)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: RvmSpacing.xs),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(topic.topic,
                                  style: RvmType.body
                                      .copyWith(color: p.text)),
                            ),
                            Text(
                              '${crmPct(topic.pct)}'
                              '${topic.n == null ? '' : ' · ${topic.n}'}',
                              style: RvmType.label
                                  .copyWith(color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _card(
          title: 'Calling week by week',
          child: person.calling.isEmpty
              ? const CrmPerfNote(text: 'No calling figures yet.')
              : Column(
                  children: [
                    for (final week in person.calling)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: RvmSpacing.xs),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(week.week,
                                  style: RvmType.bodySm
                                      .copyWith(color: p.textMuted)),
                            ),
                            Text(
                              '${week.calls ?? crmPerfNoValue} calls · '
                              '${crmPct(week.pct)}',
                              style: RvmType.bodySm
                                  .copyWith(color: p.text),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _card(
          title: 'Training cells',
          child: person.training.isEmpty
              ? const CrmPerfNote(text: 'No training cells yet.')
              : _TrainingCells(cells: person.training),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _card(
          title: 'Training sessions',
          child: person.sessions.isEmpty
              ? const CrmPerfNote(text: 'No training sessions yet.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final session in person.sessions)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: RvmSpacing.xs),
                        child: Text(
                          '${session.topic} · ${crmDateTime(session.at)}',
                          style:
                              RvmType.body.copyWith(color: p.text),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _legend(String label, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 3, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: RvmType.caption.copyWith(color: context.palette.textMuted)),
        ],
      );

  Widget _oneOnOne(CrmPerfOneOnOneHistory one) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(crmDateTime(one.at),
            style: RvmType.label.copyWith(color: p.text)),
        if (one.conductedBy != null)
          CrmPerfNote(text: 'Conducted by ${one.conductedBy}'),
        const SizedBox(height: RvmSpacing.xs),
        for (final mark in one.marks)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Q${mark.qNo}${mark.topic == null ? '' : ' · ${mark.topic}'}',
                    style: RvmType.bodySm.copyWith(color: p.textMuted),
                  ),
                ),
                Text(
                  mark.skipped ? 'Skip' : crmMark(mark.score),
                  style: RvmType.bodySm.copyWith(color: p.text),
                ),
              ],
            ),
          ),
        if (one.remark != null) ...[
          const SizedBox(height: RvmSpacing.xs),
          Text('Remark: ${one.remark}',
              style: RvmType.bodySm.copyWith(color: p.text)),
        ],
      ],
    );
  }

  Widget _card({required String title, required Widget child}) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          child,
        ],
      ),
    );
  }
}

/// A ½ or 1 mark as the app shows it.
String crmMark(double? score) {
  if (score == null) return crmPerfNoValue;
  if (score == 0.5) return '½';
  if (score == score.roundToDouble()) return score.round().toString();
  return score.toString();
}

class _TrainingCells extends StatelessWidget {
  const _TrainingCells({required this.cells});

  final List<CrmTrainingCell> cells;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Wrap(
      spacing: RvmSpacing.sm,
      runSpacing: RvmSpacing.xs,
      children: [
        for (final cell in cells)
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: RvmSpacing.sm, vertical: RvmSpacing.xs),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(RvmRadius.md),
            ),
            child: Text(
              '${cell.code} · ${cell.level}'
              '${cell.latestPct == null ? '' : ' · ${crmPct(cell.latestPct)}'}',
              style: RvmType.caption.copyWith(color: p.text),
            ),
          ),
      ],
    );
  }
}

/// The four weekly lines with the pass-mark line from the server.
class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.points,
    required this.passPercent,
    required this.grid,
    required this.lineColors,
    required this.caption,
  });

  final List<CrmPerfWeekPoint> points;
  final double? passPercent;
  final Color grid;
  final List<Color> lineColors;
  final Color caption;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeWidth = 2;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height),
        gridPaint);
    if (points.isEmpty) return;
    final stepX = points.length == 1 ? size.width : size.width / (points.length - 1);
    List<Offset> line(double? Function(CrmPerfWeekPoint) value) {
      final offsets = <Offset>[];
      for (var i = 0; i < points.length; i++) {
        final pct = value(points[i]);
        if (pct == null) continue;
        final y = size.height - (pct.clamp(0, 100) / 100) * size.height;
        offsets.add(Offset(i * stepX, y));
      }
      return offsets;
    }

    final series = [
      line((p) => p.quizPct),
      line((p) => p.oneOnOnePct),
      line((p) => p.callingPct),
      line((p) => p.combinedPct),
    ];
    for (var s = 0; s < series.length; s++) {
      final offsets = series[s];
      if (offsets.isEmpty) continue;
      paint.color = lineColors[s];
      final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (final offset in offsets.skip(1)) {
        path.lineTo(offset.dx, offset.dy);
      }
      canvas.drawPath(path, paint);
      for (final offset in offsets) {
        canvas.drawCircle(offset, 2, paint);
      }
    }
    final pass = passPercent;
    if (pass != null) {
      final y = size.height - (pass.clamp(0, 100) / 100) * size.height;
      final dash = Paint()
        ..color = caption
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), dash);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.passPercent != passPercent ||
      oldDelegate.grid != grid;
}
