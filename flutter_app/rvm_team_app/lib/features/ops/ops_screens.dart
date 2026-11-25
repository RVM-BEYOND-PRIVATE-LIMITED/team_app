import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/team_stage2_models.dart';
import '../../platform/call_launcher.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/ops` — the Admin Manager's pending counts and branch health (#53).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit team.ops_home):
/// the app bar "Operations", then the work area in the kit's order: the
/// pending counts as rows in one card under "Pending" (each count at its
/// row's end in the kit's h3; "Not available yet" under one that does not
/// open), the branch health as kit cards under "Branch health" (the
/// branch's name, then each figure as a label and value row, the numbers in
/// JetBrains Mono so they line up), the money card for the Head of
/// Operations only (as before), then "Refresh" as the outline pill (C01; it
/// was an icon in the app bar). No fade. A pull reloads and waits.
class OpsHomeScreen extends StatefulWidget {
  const OpsHomeScreen({super.key});
  @override
  State<OpsHomeScreen> createState() => _OpsHomeScreenState();
}

class _OpsHomeScreenState extends State<OpsHomeScreen> {
  Future<(List<PendingCount>, BranchHealth, BranchHealthMoney?)>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Object?>? _load() {
    setState(() {
      _future = _loadAll();
    });
    return _future;
  }

  Future<(List<PendingCount>, BranchHealth, BranchHealthMoney?)>
      _loadAll() async {
    final repo = stage2Repository();
    final role =
        context.read<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown;
    final counts = await repo.pendingCounts();
    final health = await repo.branchHealth();
    BranchHealthMoney? money;
    // An Admin Manager sees counts only, never a rupee figure (RVM App Plan
    // 6.3/6.4): do not even ask the money route for that role.
    if (canSeeFeeFigures(role)) {
      try {
        money = await repo.branchHealthMoney();
      } catch (_) {
        money = null;
      }
    }
    return (counts, health, money);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Operations')),
      body:
          FutureBuilder<(List<PendingCount>, BranchHealth, BranchHealthMoney?)>(
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final List<Widget> content;
          if (loading && !snapshot.hasData) {
            content = [const AppLoading(label: 'Loading counts…')];
          } else if (snapshot.hasError) {
            content = [
              stage2Failure(
                  snapshot.error is Failure ? snapshot.error as Failure : null,
                  onRetry: _load),
            ];
          } else {
            final (counts, health, money) = snapshot.data!;
            content = [
              Stage2Section(title: 'Pending', children: [
                if (counts.isNotEmpty)
                  TeamListCard(rows: [
                    for (final count in counts)
                      TeamListRow(
                        title: count.label,
                        subtitle: count.available ? null : 'Not available yet',
                        onTap: count.available ? () => _open(count) : null,
                        trailing:
                            Stage2Count(count.count, opens: count.available),
                      ),
                  ]),
              ]),
              const SizedBox(height: RvmSpacing.lg),
              Stage2Section(title: 'Branch health', children: [
                for (final branch in health.branches) _BranchCard(branch),
                if (money != null) _MoneyCard(money),
              ]),
            ];
          }
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                ...content,
                stage2Gap,
                TeamOutlineButton(
                  label: 'Refresh',
                  icon: Icons.refresh_rounded,
                  block: true,
                  busy: loading && snapshot.hasData,
                  onPressed: _load,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _open(PendingCount count) {
    switch (count.list) {
      case 'fees_followups':
        context.push('/fees');
      case 'absent_streaks':
        context.push('/ops/absent');
      case 'complaints':
        context.push('/complaints');
      case 'phone_changes':
        context.push('/desk/phone-changes');
      case 'view_requests':
        context.push('/desk/views');
      case 'link_requests':
        context.push('/desk/link');
      case 'fee_plan_pending':
        context.push('/desk/fee-plan');
      case 'placement_verifications':
        context.push('/placement');
      default:
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${count.label} opens on the Scheduler web.')));
    }
  }
}

/// One branch's health: a kit card with the branch's name (Inter 15/700)
/// and each figure as a label and value row (the value in JetBrains Mono,
/// "—" when the server sent none).
class _BranchCard extends StatelessWidget {
  const _BranchCard(this.branch);

  final BranchHealthRow branch;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget stat(String label, Object? value) =>
        TeamInfoRow(label: label, value: '${value ?? '—'}', mono: true);
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText(branch.name,
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          stat('Admissions', branch.admissions),
          stat('Allotted', branch.joining?.allotted),
          stat('Joined', branch.joining?.joined),
          stat(
              'Attendance',
              branch.attendancePct == null
                  ? null
                  : '${branch.attendancePct!.toStringAsFixed(1)}%'),
          stat('Dropouts', branch.dropouts),
          stat('Overdue', branch.overdueTotal),
          stat('Overdue 1–30', branch.overdue1to30),
          stat('Overdue 31–60', branch.overdue31to60),
          stat('Overdue 60+', branch.overdueOver60),
        ],
      ),
    );
  }
}

/// The Head of Operations' money: a kit card with its title, each branch's
/// line and the total collected (700).
class _MoneyCard extends StatelessWidget {
  const _MoneyCard(this.money);

  final BranchHealthMoney money;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText('Money (Head of Operations)',
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          for (final b in money.branches)
            Padding(
              padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
              child: Text(
                  '${b.name}: billed ${RvmMoney.fromPaise(b.billedPaise)}, '
                  'collected ${RvmMoney.fromPaise(b.collectedPaise)}, '
                  'outstanding ${RvmMoney.fromPaise(b.outstandingPaise)}',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
            ),
          Text('Total collected ${RvmMoney.fromPaise(money.totalCollected)}',
              style: RvmType.bodySm
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        ],
      ),
    );
  }
}

/// `/ops/absent` — absent on the last three marked classes (#53 item 4).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.absent_streaks, no controls): the app bar, then the students as
/// rows in one card (the name, the admission and batch, "Last absent" in
/// the muted line). A pull reloads.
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.bg,
      appBar: AppBar(title: const Text('Absent three in a row')),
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
          final rows = snapshot.data ?? const [];
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                if (rows.isEmpty)
                  stage2Empty('Nobody is on three absences in a row.')
                else
                  TeamListCard(rows: [
                    for (final s in rows)
                      TeamListRow(
                        title: s.studentName,
                        subtitleWidget: Stage2RowLines(lines: [
                          '${s.admissionNumber}${s.batchName == null ? '' : ' · ${s.batchName}'}',
                          'Last absent ${s.lastAbsent ?? '—'}',
                        ]),
                      ),
                  ]),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// `/fees` — the amount-free fees follow-up dialer (#53 items 5–10).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit team.fees_list):
/// the app bar "Fees follow-ups", then the kit's order: Today / Overdue /
/// Upcoming as the sliding segmented tabs (C03), the students as rows in
/// one card (C04: the name, the admission and course, the days overdue and
/// the masked number, crimson when overdue, the last remark), then "Give a
/// colleague access" (C01) and "Refresh" (C02) as outline pills (both were
/// app-bar icons). No fade. A pull reloads and waits for the answer.
class FeesListScreen extends StatefulWidget {
  const FeesListScreen({super.key});
  @override
  State<FeesListScreen> createState() => _FeesListScreenState();
}

class _FeesListScreenState extends State<FeesListScreen> {
  static const _tabs = ['today', 'overdue', 'upcoming'];
  static const _labels = ['Today', 'Overdue', 'Upcoming'];

  String _tab = 'today';
  Future<FeeList>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<FeeList>? _load() {
    setState(() {
      _future = stage2Repository().fees(tab: _tab);
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Fees follow-ups')),
      // A new tab is a new list (its own FutureBuilder): the old tab's rows
      // never show under the new tab; a reload keeps them until the answer.
      body: FutureBuilder<FeeList>(
        key: ValueKey(_tab),
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final Widget content;
          if (loading && !snapshot.hasData) {
            content = const AppLoading(label: 'Loading follow-ups…');
          } else if (snapshot.hasError) {
            content = stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          } else {
            final list = snapshot.data!;
            content = list.rows.isEmpty
                ? stage2Empty('No students in $_tab.')
                : TeamListCard(rows: [
                    for (final row in list.rows)
                      TeamListRow(
                        title: row.studentName,
                        onTap: () =>
                            context.push('/fees/${row.admissionId}').then((_) {
                          _load();
                        }),
                        subtitleWidget: Stage2RowLines(
                          lines: [
                            '${row.admissionNumber} · ${row.courses ?? 'Course'}'
                                '${row.batchName == null ? '' : ' · ${row.batchName}'}',
                            '${row.daysOverdue} days overdue · ${row.phoneMasked ?? 'number masked'}',
                            if (row.lastRemark != null) '“${row.lastRemark}”',
                          ],
                          danger: {if (row.daysOverdue > 0) 1},
                        ),
                      ),
                  ]);
          }
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                // C03.
                TeamSegmentedTabs(
                  labels: _labels,
                  selectedIndex: _tabs.indexOf(_tab),
                  onChanged: (i) {
                    if (_tabs[i] == _tab) return;
                    _tab = _tabs[i];
                    _load();
                  },
                ),
                stage2Gap,
                content,
                stage2Gap,
                // C01, C02.
                TeamOutlineButton(
                  label: 'Give a colleague access',
                  icon: Icons.group_add_outlined,
                  block: true,
                  onPressed: _share,
                ),
                const SizedBox(height: RvmSpacing.s3),
                TeamOutlineButton(
                  label: 'Refresh',
                  icon: Icons.refresh_rounded,
                  block: true,
                  busy: loading && snapshot.hasData,
                  onPressed: _load,
                ),
              ],
            ),
          );
        },
      ),
    );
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

/// "Give a colleague access": the colleagues the list is shared with, each
/// with Stop, and the staff user id to add. It gives back the id typed
/// (trimmed) on "Give access", and after a Stop (as before: a Stop that
/// worked closes the dialog, and an id typed is added too); nothing on
/// Close.
///
/// It owns its field's controller and lets it go only once it is gone,
/// after its closing fade: the screen used to dispose it as soon as the
/// dialog answered, while the closing transition still drew the field (the
/// #6dfeda0 pattern, ops_screens.dart:404). It pops through its own
/// context (it popped through the screen's), and a Stop that fails says
/// why in crimson instead of failing silently.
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
          for (final s in widget.shares.mine)
            TeamListRow(
              title: s.name,
              trailing: TeamTextButton(
                label: 'Stop',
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
          cancelLabel: 'Close',
          confirmLabel: 'Give access',
          onConfirm: _busy
              ? null
              : () => Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
  }
}

/// `/fees/:id` — one student: history, call and outcome (#53 items 6–9).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.fee_detail): the app bar "Student follow-up", then "Call the
/// student" as the screen's one fade (C01) and "Save an outcome" as the
/// outline pill (C02), side by side as the kit draws them (stacked when a
/// label would not fit its half), then the history under its h3 with the
/// count, as rows in one card (the call and its outcome, the remark, when,
/// who and the next follow-up). A pull reloads.
class FeeDetailScreen extends StatefulWidget {
  const FeeDetailScreen({super.key, required this.admissionId});
  final String admissionId;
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
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Student follow-up')),
      body: FutureBuilder<List<FeeHistoryRow>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the history…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final history = snapshot.data ?? const [];
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                // C01, C02 (`.hstack`).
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
                const SizedBox(height: RvmSpacing.lg),
                TeamSectionHeader(title: 'History', count: '${history.length}'),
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
              ],
            ),
          );
        },
      ),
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
      builder: (_) => const _FeeOutcomeSheet(),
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

/// The fee detail's outcome sheet (no kit drawing: the kit's parts, "needs
/// design"): the title as the sheet's h3, Answered / No Answer as the
/// sliding segmented tabs, the remark under its label above the box, the
/// next follow-up as the outline pill (the date picker), the check's
/// message in crimson, then "Save" as the dark pill (the fade stays the
/// screen's "Call the student"). It scrolls with the keyboard up.
class _FeeOutcomeSheet extends StatefulWidget {
  const _FeeOutcomeSheet();
  @override
  State<_FeeOutcomeSheet> createState() => _FeeOutcomeSheetState();
}

class _FeeOutcomeSheetState extends State<_FeeOutcomeSheet> {
  static const _statuses = ['Answered', 'No Answer'];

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
              const TeamSheetHeader(title: 'Outcome'),
              const SizedBox(height: RvmSpacing.s3),
              TeamSegmentedTabs(
                labels: _statuses,
                selectedIndex: _statuses.indexOf(_draft.status),
                onChanged: (i) => setState(
                    () => _draft = _draft.copyWith(status: _statuses[i])),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Remark',
                child: TextField(
                  controller: _remark,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamOutlineButton(
                label: _draft.nextDate == null
                    ? 'Next follow-up (tomorrow or later)'
                    : 'Next follow-up: ${stage2Date(_draft.nextDate)}',
                icon: Icons.event_outlined,
                block: true,
                onPressed: _pickDate,
              ),
              if (_error != null) ...[
                const SizedBox(height: RvmSpacing.sm),
                Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamDarkButton(
                label: 'Save',
                block: true,
                onPressed: () {
                  final draft = _draft.copyWith(remark: _remark.text);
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

  Future<void> _pickDate() async {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final date = await pickStage2Date(context, _draft.nextDate ?? tomorrow,
        first: DateTime(tomorrow.year, tomorrow.month, tomorrow.day));
    if (date != null && mounted) {
      setState(() => _draft = _draft.copyWith(nextDate: date));
    }
  }
}
