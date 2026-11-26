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

/// The words a refused one-on-one action shows (team_app #162).
String crmOneOnOneFailure(Failure failure) => switch (failure.code) {
      'SLOT_TAKEN' => 'That slot has just been taken. Pick another time.',
      'ONE_ON_ONE_THIS_WEEK' ||
      'ONE_ON_ONE_NOT_THIS_WEEK' =>
        'That time is in another week. Cancel this meeting and book it in '
            'that week.',
      'ONE_ON_ONE_OTHER_WEEK' =>
        'That time is in another week. Cancel this meeting and book it in '
            'that week.',
      'SITTING_CLOSED' => 'This meeting is closed.',
      'ITEM_MARKED' => 'That question is already marked.',
      'REASON_REQUIRED' =>
        'A reason is needed for a change after the meeting was held.',
      _ => failure.message,
    };

/// `/crm/performance/one-on-ones` — the week's one-on-ones (team_app #162).
/// Start, continue, close or move a row; the week is the server's, and moving
/// stays inside it. Editing the slots and settings remains on the web.
class CrmOneOnOneWeekScreen extends StatefulWidget {
  const CrmOneOnOneWeekScreen({super.key});

  @override
  State<CrmOneOnOneWeekScreen> createState() => _CrmOneOnOneWeekScreenState();
}

class _CrmOneOnOneWeekScreenState extends State<CrmOneOnOneWeekScreen> {
  bool _loading = true;
  Failure? _failure;
  CrmOneOnOneWeek? _week;
  DateTime? _weekStart;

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
      final week = await repo.oneOnOnes(
          week: _weekStart == null ? null : crmDateOnly(_weekStart!));
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _week = week;
        _weekStart ??= week.weekStart;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Future<void> _shift(int weeks) async {
    final base = _weekStart ?? DateTime.now();
    final monday =
        DateTime(base.year, base.month, base.day)
            .subtract(Duration(days: base.weekday - DateTime.monday));
    setState(() => _weekStart = monday.add(Duration(days: 7 * weeks)));
    await _load();
  }

  Future<void> _start(CrmOneOnOneRow row) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.oneOnOneStart(row.id,
          idempotencyKey: IdempotencyInterceptor.newKey());
      if (!mounted) return;
      await context.push('/crm/performance/one-on-ones/${row.id}');
      if (mounted) await _load();
    } on Failure catch (failure) {
      if (!mounted) return;
      _show(crmOneOnOneFailure(failure));
    }
  }

  Future<void> _close(CrmOneOnOneRow row, {required String status}) async {
    final reason = await _askReason(
      title: status == 'no_show' ? 'Mark it a no-show' : 'Cancel this meeting',
      hint: 'Why?',
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.oneOnOneClose(row.id,
          status: status,
          reason: reason,
          idempotencyKey: IdempotencyInterceptor.newKey());
      if (mounted) await _load();
    } on Failure catch (failure) {
      if (!mounted) return;
      _show(crmOneOnOneFailure(failure));
    }
  }

  Future<void> _move(CrmOneOnOneRow row) async {
    final initial = row.at ?? DateTime.now();
    final at = await pickCrmDateTime(context, initial);
    if (at == null || !mounted) return;
    final reason = await _askReason(
      title: 'Move this meeting',
      hint: 'Why is it moved?',
    );
    if (reason == null || reason.isEmpty || !mounted) return;
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.oneOnOneMove(row.id,
          at: at,
          reason: reason,
          idempotencyKey: IdempotencyInterceptor.newKey());
      if (mounted) await _load();
    } on Failure catch (failure) {
      if (!mounted) return;
      _show(crmOneOnOneFailure(failure));
    }
  }

  Future<String?> _askReason({required String title, required String hint}) {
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
            TeamSheetHeader(title: title, onClose: () => Navigator.pop(sheet)),
            const SizedBox(height: RvmSpacing.sm),
            TextField(
              controller: controller,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(hintText: hint),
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
                    label: 'Save',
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
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('One-on-ones'),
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
    if (failure != null && _week == null) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    final week = _week;
    if (_loading && week == null) {
      return const AppLoading(label: 'Loading this week…');
    }
    if (week == null) return const SizedBox.shrink();
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.md),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous week',
              onPressed: () => _shift(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    week.weekStart == null
                        ? 'This week'
                        : 'Week of ${crmShortDate(week.weekStart)}',
                    style: RvmType.h3.copyWith(color: p.text),
                  ),
                  if (week.made > 0)
                    CrmPerfNote(text: '${week.made} made'),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Next week',
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        if (week.slotsWithoutMeeting > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
            child: CrmPerfNote(
                text: '${week.slotsWithoutMeeting} slot'
                    '${week.slotsWithoutMeeting == 1 ? '' : 's'} without a '
                    'meeting.'),
          ),
        if (week.rows.isEmpty)
          const AppEmpty(
              message: 'No one-on-one this week.',
              icon: Icons.event_repeat_outlined)
        else
          for (final row in week.rows) ...[
            _row(row),
            const SizedBox(height: RvmSpacing.sm),
          ],
      ],
    );
  }

  Widget _row(CrmOneOnOneRow row) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(row.callerName,
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text)),
              ),
              TeamPill(
                label: row.status.replaceAll('_', ' '),
                tone: row.overdue
                    ? TeamPillTone.warning
                    : TeamPillTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          Text(
            [
              crmDateTime(row.at),
              crmMinutes(row.minutes),
              crmModeLabel(row.mode),
              if (row.conductedBy != null) 'by ${row.conductedBy}',
            ].where((part) => part != crmPerfNoValue).join(' · '),
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          if (row.pct != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text('Scored ${crmPct(row.pct)}',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          if (row.changesCount > 0)
            CrmPerfNote(
                text: '${row.changesCount} change'
                    '${row.changesCount == 1 ? '' : 's'} after the meeting'),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              if (row.canStart)
                TeamFadeButton(
                  label: 'Start',
                  onPressed: () => _start(row),
                ),
              if (row.canContinue)
                TeamFadeButton(
                  label: 'Continue',
                  onPressed: () async {
                    await context
                        .push('/crm/performance/one-on-ones/${row.id}');
                    if (mounted) await _load();
                  },
                ),
              if (!row.canStart && !row.canContinue)
                TeamOutlineButton(
                  label: 'Open',
                  onPressed: () async {
                    await context
                        .push('/crm/performance/one-on-ones/${row.id}');
                    if (mounted) await _load();
                  },
                ),
              if (row.canClose) ...[
                TeamOutlineButton(
                  label: 'No-show',
                  onPressed: () => _close(row, status: 'no_show'),
                ),
                TeamOutlineButton(
                  label: 'Cancel',
                  onPressed: () => _close(row, status: 'cancelled'),
                ),
              ],
              TeamOutlineButton(
                label: 'Move',
                onPressed: () => _move(row),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `/crm/performance/one-on-ones/:id` — mark one weekly one-on-one
/// (team_app #162). The change queue keeps one key per mark and resends in
/// order; a change after the meeting was held asks for a reason. The live
/// percent is shown only to a performance viewer.
class CrmOneOnOneMarkScreen extends StatefulWidget {
  const CrmOneOnOneMarkScreen({super.key, required this.id});

  final int id;

  @override
  State<CrmOneOnOneMarkScreen> createState() => _CrmOneOnOneMarkScreenState();
}

class _CrmOneOnOneMarkScreenState extends State<CrmOneOnOneMarkScreen>
    with CrmRefreshTimerMixin {
  bool _loading = true;
  Failure? _failure;
  CrmOneOnOneDetail? _detail;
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

  bool get _held {
    final status = _detail?.status;
    return status == 'held' ||
        status == 'finished' ||
        status == 'closed';
  }

  Future<void> _send(CrmEvalChange change) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    await repo.oneOnOneItem(
      widget.id,
      qNo: change.qNo,
      score: change.score,
      skipped: change.skipped,
      remark: change.remark,
      reason: change.reason,
      idempotencyKey: change.key,
    );
  }

  Future<void> _load({bool silent = false}) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    if (!silent) setState(() => _loading = true);
    try {
      final detail = await repo.oneOnOne(widget.id);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _detail = detail;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Future<void> _mark(
    CrmEvalItem item, {
    double? score,
    required bool skipped,
    String? remark,
  }) async {
    String? reason;
    if (_held) {
      reason = await _askReason();
      if (reason == null || reason.isEmpty || !mounted) return;
    }
    final change = CrmEvalChange(
      qNo: item.qNo,
      score: score,
      skipped: skipped,
      remark: remark,
      reason: reason,
    );
    await _queue.enqueue(change);
    if (!mounted) return;
    final failure = _queue.lastFailure;
    if (failure != null) {
      _show(crmOneOnOneFailure(failure));
      return;
    }
    await _load(silent: true);
  }

  Future<void> _redraw(CrmEvalItem item) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.oneOnOneRedraw(widget.id, item.qNo,
          idempotencyKey: IdempotencyInterceptor.newKey());
      await _load(silent: true);
    } on Failure catch (failure) {
      if (mounted) _show(crmOneOnOneFailure(failure));
    }
  }

  Future<String?> _askReason() {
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
                title: 'Why is this changed?',
                onClose: () => Navigator.pop(sheet)),
            const SizedBox(height: RvmSpacing.sm),
            TextField(
              controller: controller,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Reason'),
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
                    label: 'Save',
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

  Future<void> _finish() async {
    final detail = _detail;
    if (detail == null) return;
    final result = await showTeamSheet<_FinishValues>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      builder: (_) => _FinishSheet(items: detail.items),
    );
    if (result == null || !mounted) return;
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.oneOnOneFinish(
        widget.id,
        topics: result.topics,
        remark: result.remark,
        actionItems: result.actionItems,
        idempotencyKey: IdempotencyInterceptor.newKey(),
      );
      if (!mounted) return;
      _show('Saved.');
      context.pop();
    } on Failure catch (failure) {
      if (mounted) _show(crmOneOnOneFailure(failure));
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
        title: Text(_detail?.callerName ?? 'One-on-one'),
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
    final live = detail.viewer
        ? (crmLivePercent(detail.items) ?? detail.pct)
        : null;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.md),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                detail.status.replaceAll('_', ' '),
                style: RvmType.bodySm.copyWith(color: p.textMuted),
              ),
            ),
            if (live != null) CrmPerfNote(text: 'Live ${crmPct(live)}'),
          ],
        ),
        if (_queue.hasPending)
          Padding(
            padding: const EdgeInsets.only(top: RvmSpacing.xs),
            child: Row(
              children: [
                const Expanded(
                    child: CrmPerfNote(
                        text: 'Some marks have not reached the server.')),
                TextButton(
                  onPressed: () => _queue.retry(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        const SizedBox(height: RvmSpacing.sm),
        for (final item in detail.items) ...[
          CrmEvalCard(
            key: ValueKey('one-on-one-${item.qNo}'),
            item: item,
            onMark: ({score, required skipped, remark}) => _mark(item,
                score: score, skipped: skipped, remark: remark),
            onRedraw: item.marked ? null : () => _redraw(item),
          ),
          const SizedBox(height: RvmSpacing.sm),
        ],
        if (detail.items.isEmpty)
          const AppEmpty(
              message: 'No questions on this meeting.',
              icon: Icons.checklist_outlined),
      ],
    );
  }
}

class _FinishValues {
  const _FinishValues({
    required this.topics,
    required this.remark,
    required this.actionItems,
  });

  final List<String> topics;
  final String remark;
  final List<String> actionItems;
}

/// The finish sheet (team_app #162): the topics covered, a private remark and
/// action items. It closes only by its own Cancel / Finish buttons, and
/// Finish is enabled only when the topics and the remark are filled in.
class _FinishSheet extends StatefulWidget {
  const _FinishSheet({required this.items});

  final List<CrmEvalItem> items;

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  final _topics = TextEditingController();
  final _remark = TextEditingController();
  final _actions = TextEditingController();

  @override
  void dispose() {
    _topics.dispose();
    _remark.dispose();
    _actions.dispose();
    super.dispose();
  }

  bool get _ready =>
      _topics.text.trim().isNotEmpty && _remark.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: RvmSpacing.md,
        right: RvmSpacing.md,
        top: RvmSpacing.md,
        bottom: MediaQuery.viewInsetsOf(context).bottom + RvmSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamSheetHeader(
              title: 'Finish the meeting',
              onClose: () => Navigator.pop(context)),
          const SizedBox(height: RvmSpacing.sm),
          TextField(
            controller: _topics,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Topics covered',
              hintText: widget.items
                  .map((item) => item.topic)
                  .whereType<String>()
                  .toSet()
                  .join(', '),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          TextField(
            controller: _remark,
            onChanged: (_) => setState(() {}),
            minLines: 1,
            maxLines: 3,
            decoration:
                const InputDecoration(labelText: 'Private remark'),
          ),
          const SizedBox(height: RvmSpacing.sm),
          TextField(
            controller: _actions,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Action items (one per line)'),
          ),
          const SizedBox(height: RvmSpacing.md),
          Row(
            children: [
              Expanded(
                child: TeamOutlineButton(
                  label: 'Cancel',
                  block: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamFadeButton(
                  label: 'Finish',
                  block: true,
                  onPressed: _ready
                      ? () => Navigator.pop(
                            context,
                            _FinishValues(
                              topics: _topics.text
                                  .split(',')
                                  .map((topic) => topic.trim())
                                  .where((topic) => topic.isNotEmpty)
                                  .toList(),
                              remark: _remark.text.trim(),
                              actionItems: _actions.text
                                  .split('\n')
                                  .map((line) => line.trim())
                                  .where((line) => line.isNotEmpty)
                                  .toList(),
                            ),
                          )
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
