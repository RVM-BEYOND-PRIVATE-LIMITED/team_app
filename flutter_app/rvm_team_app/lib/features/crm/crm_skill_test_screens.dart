import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_performance_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_eval_queue.dart';
import 'crm_eval_widgets.dart';
import 'crm_performance_shared.dart';
import 'crm_shared.dart';

String crmSkillTestFailure(Failure failure) => switch (failure.code) {
      'TEST_IN_PROGRESS' => 'That caller already has a test open.',
      'SELF_TEST' => 'You cannot test yourself.',
      'SITTING_CLOSED' => 'This test is closed.',
      'ITEM_MARKED' => 'That question is already marked.',
      _ => failure.message,
    };

/// `/crm/skill-tests` — the 100-question skill test, start and marking
/// (team_app #164). The question bank and the matrix editor stay on the web.
/// A conductor never sees a percentage here.
class CrmSkillTestsScreen extends StatefulWidget {
  const CrmSkillTestsScreen({super.key});

  @override
  State<CrmSkillTestsScreen> createState() => _CrmSkillTestsScreenState();
}

class _CrmSkillTestsScreenState extends State<CrmSkillTestsScreen> {
  bool _loading = true;
  Failure? _failure;
  List<CrmSkillTestSummary> _tests = const [];
  List<CrmPerfRosterPerson> _roster = const [];
  String? _employeeId;
  int _mode = 0;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        repo.skillTests(),
        repo.performanceRoster(),
      ]);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _tests = results[0] as List<CrmSkillTestSummary>;
        _roster = results[1] as List<CrmPerfRosterPerson>;
        _employeeId ??=
            _roster.isEmpty ? null : _roster.first.employeeId;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Future<void> _start() async {
    final employeeId = _employeeId;
    if (employeeId == null || _starting) return;
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    setState(() => _starting = true);
    try {
      final test = await repo.startSkillTest(
        employeeId: employeeId,
        mode: _mode == 0 ? 'oral' : 'written',
        idempotencyKey: IdempotencyInterceptor.newKey(),
      );
      if (!mounted) return;
      setState(() => _starting = false);
      await context.push('/crm/skill-tests/${test.id}');
      if (mounted) await _load();
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() => _starting = false);
      _show(isCrmPerformanceRestricted(failure)
          ? crmPerformanceRestrictedMessage
          : crmSkillTestFailure(failure));
    }
  }

  void _show(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Skill tests'),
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
    if (failure != null && _tests.isEmpty && _roster.isEmpty) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    if (_loading && _tests.isEmpty && _roster.isEmpty) {
      return const AppLoading(label: 'Loading the skill tests…');
    }
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.md),
      children: [
        TeamCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Start a test', style: RvmType.h3.copyWith(color: p.text)),
              const SizedBox(height: RvmSpacing.sm),
              if (_roster.isEmpty)
                const CrmPerfNote(text: 'No callers are on the roster.')
              else
                DropdownButtonFormField<String>(
                  key: ValueKey('caller-$_employeeId'),
                  initialValue: _employeeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Caller'),
                  items: [
                    for (final person in _roster)
                      DropdownMenuItem<String>(
                        value: person.employeeId,
                        child: Text(
                          '${person.name}'
                          '${person.branch == null ? '' : ' · ${person.branch}'}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _employeeId = value),
                ),
              const SizedBox(height: RvmSpacing.sm),
              TeamSegmentedTabs(
                labels: const ['Oral', 'Written'],
                selectedIndex: _mode,
                onChanged: (index) => setState(() => _mode = index),
              ),
              const SizedBox(height: RvmSpacing.sm),
              TeamFadeButton(
                label: 'Start',
                block: true,
                busy: _starting,
                onPressed: _roster.isEmpty || _starting ? null : _start,
              ),
            ],
          ),
        ),
        const SizedBox(height: RvmSpacing.md),
        Text('My open tests', style: RvmType.h3.copyWith(color: p.text)),
        const SizedBox(height: RvmSpacing.sm),
        if (_tests.isEmpty)
          const AppEmpty(
              message: 'No open tests.',
              icon: Icons.fact_check_outlined)
        else
          for (final test in _tests) ...[
            TeamListRow(
              icon: Icons.fact_check_outlined,
              title: test.name ?? 'Skill test',
              subtitle: '${crmModeLabel(test.mode)} · '
                  '${test.status.replaceAll('_', ' ')}',
              onTap: () async {
                await context.push('/crm/skill-tests/${test.id}');
                if (mounted) await _load();
              },
            ),
            const SizedBox(height: RvmSpacing.xs),
          ],
      ],
    );
  }
}

/// `/crm/skill-tests/:id` — mark a 100-question skill test (team_app #164).
/// Grouped by topic with a jump list and an unmarked-only filter; the same
/// change queue as the one-on-one screen. No percentage is drawn anywhere.
class CrmSkillTestMarkScreen extends StatefulWidget {
  const CrmSkillTestMarkScreen({super.key, required this.id});

  final int id;

  @override
  State<CrmSkillTestMarkScreen> createState() => _CrmSkillTestMarkScreenState();
}

class _CrmSkillTestMarkScreenState extends State<CrmSkillTestMarkScreen>
    with CrmRefreshTimerMixin {
  bool _loading = true;
  bool _saved = false;
  bool _unmarkedOnly = false;
  Failure? _failure;
  CrmSkillTestDetail? _detail;
  final Map<String, GlobalKey> _topicKeys = {};
  late final CrmEvalQueue _queue = CrmEvalQueue(_send);

  @override
  Duration get refreshInterval => const Duration(seconds: 10);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void onRefreshTick() {
    if (_queue.hasPending) _queue.retry();
  }

  Future<void> _send(CrmEvalChange change) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    await repo.skillTestItem(
      widget.id,
      qNo: change.qNo,
      score: change.score,
      skipped: change.skipped,
      remark: change.remark,
      idempotencyKey: change.key,
    );
  }

  Future<void> _load({bool silent = false}) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    if (!silent) setState(() => _loading = true);
    try {
      final detail = await repo.skillTest(widget.id);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _detail = detail;
        _topicKeys.clear();
        for (final topic in _topics(detail.items).keys) {
          _topicKeys[topic] = GlobalKey();
        }
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Map<String, List<CrmEvalItem>> _topics(List<CrmEvalItem> items) {
    final groups = <String, List<CrmEvalItem>>{};
    for (final item in items) {
      groups.putIfAbsent(item.topic ?? 'General', () => []).add(item);
    }
    return groups;
  }

  Future<void> _mark(
    CrmEvalItem item, {
    double? score,
    required bool skipped,
    String? remark,
  }) async {
    await _queue.enqueue(CrmEvalChange(
      qNo: item.qNo,
      score: score,
      skipped: skipped,
      remark: remark,
    ));
    if (!mounted) return;
    final failure = _queue.lastFailure;
    if (failure != null) {
      _show(crmSkillTestFailure(failure));
      return;
    }
    await _load(silent: true);
  }

  Future<void> _finish() async {
    final remark = await _askRemark();
    if (remark == null || !mounted) return;
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.skillTestFinish(widget.id,
          remark: remark, idempotencyKey: IdempotencyInterceptor.newKey());
      if (!mounted) return;
      setState(() => _saved = true);
    } on Failure catch (failure) {
      if (mounted) _show(crmSkillTestFailure(failure));
    }
  }

  Future<String?> _askRemark() {
    final controller = TextEditingController();
    return showTeamSheet<String>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(
          left: RvmSpacing.md,
          right: RvmSpacing.md,
          top: RvmSpacing.md,
          bottom: MediaQuery.viewInsetsOf(sheet).bottom + RvmSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeamSheetHeader(
                title: 'Finish the test',
                onClose: () => Navigator.pop(sheet)),
            const SizedBox(height: RvmSpacing.sm),
            TextField(
              controller: controller,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                  labelText: 'Private remark'),
            ),
            const SizedBox(height: RvmSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TeamOutlineButton(
                    label: 'Cancel',
                    block: true,
                    onPressed: () => Navigator.pop(sheet),
                  ),
                ),
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: TeamFadeButton(
                    label: 'Finish',
                    block: true,
                    onPressed: () =>
                        Navigator.pop(sheet, controller.text.trim()),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _show(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_saved) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Skill test')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle_outline_rounded,
                    size: 48, color: p.success),
                const SizedBox(height: RvmSpacing.md),
                Text(
                  'Saved. The sales lead sees the result.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: RvmSpacing.lg),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: Text(_detail?.name ?? 'Skill test'),
        actions: [
          TextButton(
            onPressed: _detail == null ? null : _finish,
            child: const Text('Finish'),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final failure = _failure;
    if (failure != null && _detail == null) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    final detail = _detail;
    if (_loading && detail == null) {
      return const AppLoading(label: 'Loading the questions…');
    }
    if (detail == null) return const SizedBox.shrink();
    final p = context.palette;
    final groups = _topics(detail.items);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
              horizontal: RvmSpacing.md, vertical: RvmSpacing.sm),
          child: Row(
            children: [
              for (final topic in groups.keys)
                Padding(
                  padding: const EdgeInsets.only(right: RvmSpacing.xs),
                  child: ActionChip(
                    label: Text(topic),
                    onPressed: () {
                      final target = _topicKeys[topic]?.currentContext;
                      if (target != null) {
                        Scrollable.ensureVisible(target,
                            duration: const Duration(milliseconds: 250));
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.md),
          child: Row(
            children: [
              const Expanded(
                  child: CrmPerfNote(
                      text: 'Tap a topic above to jump, or mark below.')),
              Text('Unmarked only',
                  style:
                      RvmType.bodySm.copyWith(color: p.textMuted)),
              Switch(
                value: _unmarkedOnly,
                onChanged: (value) => setState(() => _unmarkedOnly = value),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(RvmSpacing.md),
            children: [
              for (final entry in groups.entries) ...[
                Padding(
                  key: _topicKeys[entry.key],
                  padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
                  child: Text(entry.key,
                      style: RvmType.h3.copyWith(color: p.text)),
                ),
                for (final item in entry.value)
                  if (!_unmarkedOnly || !item.marked) ...[
                    CrmEvalCard(
                      key: ValueKey('skill-${item.qNo}'),
                      item: item,
                      onMark: ({score, required skipped, remark}) => _mark(
                          item,
                          score: score,
                          skipped: skipped,
                          remark: remark),
                    ),
                    const SizedBox(height: RvmSpacing.sm),
                  ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}
