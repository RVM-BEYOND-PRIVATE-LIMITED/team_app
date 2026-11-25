import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/ess_repository.dart';
import '../../data/repositories/leave_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/approvals_bloc.dart';

/// D1/H6: the approvals Inbox — a manager's own reports, or HR-wide. Backend: `/api/ess/approvals`.
class ApprovalsScreen extends StatelessWidget {
  const ApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<ApprovalsBloc>()..add(const ApprovalsLoadRequested()),
      child: const _ApprovalsView(),
    );
  }
}

/// team.approvals as a template pass (kit team.approvals): the dark app bar
/// with Refresh; the subtitle, the My Requests / Team Approvals switch, the
/// status filters and the sync counts in the white work area, then the
/// decisions as cards. Each pending card offers Reject (the crimson
/// outline) and Approve (the dark pill): with several pending cards a fade
/// on each would repeat the screen's one main action, so the fade stays for
/// a screen with a single main action (build plan rule 1).
class _ApprovalsView extends StatelessWidget {
  const _ApprovalsView();

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Approvals',
      actions: [
        TeamHeaderAction(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: () =>
              context.read<ApprovalsBloc>().add(const ApprovalsRefreshed()),
        ),
      ],
      body: BlocConsumer<ApprovalsBloc, ApprovalsState>(
        listenWhen: (a, b) =>
            a.decidedNonce != b.decidedNonce ||
            a.actionFailure != b.actionFailure,
        listener: (context, state) {
          final msg = state.actionFailure?.message;
          if (msg != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(msg)));
          } else if (state.decidedNonce > 0) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                  content: Text(state.lastOutcome == 'advanced'
                      ? 'Approved and sent on to the 2nd approver.'
                      : 'Decision saved.')));
          }
        },
        builder: (context, state) => _body(context, state),
      ),
    );
  }

  Widget _body(BuildContext context, ApprovalsState state) {
    final p = context.palette;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && state.inbox == null)) {
      return const AppLoading(label: 'Loading approvals');
    }
    if (state.status == LoadStatus.failure && state.inbox == null) {
      return AppError(
        message: state.failure?.message ?? 'Could not load approvals.',
        onRetry: () =>
            context.read<ApprovalsBloc>().add(const ApprovalsRefreshed()),
      );
    }
    final inbox = state.inbox;
    final bloc = context.read<ApprovalsBloc>();
    return RefreshIndicator(
      onRefresh: () => teamRefresh(bloc,
          reload: () => bloc.add(const ApprovalsRefreshed()),
          answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text('Review and decide team requests',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.s3),
          TeamSegmentedTabs(
            labels: const ['My Requests', 'Team Approvals'],
            selectedIndex: 1,
            onChanged: (i) {
              if (i != 0) return;
              // Opened from a push (`go`), there is nothing to pop back to.
              context.canPop() ? context.pop() : context.go('/requests');
            },
          ),
          if (state.partialFailure != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            TeamNotice(
              icon: Icons.cloud_off_rounded,
              tone: TeamPillTone.danger,
              text:
                  'Some approvals could not load: ${state.partialFailure!.message}',
            ),
          ],
          const SizedBox(height: RvmSpacing.s3),
          _FilterRow(
            selected: state.filter,
            inbox: inbox,
            // Issue #11: the ESS now fences a manager's status query to their
            // own reports, so every approver may see approved/rejected/all.
            showAllStatuses: true,
            onSelected: (f) => bloc.add(ApprovalsFiltered(f)),
          ),
          if (inbox != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            _SyncCounts(inbox: inbox),
          ],
          const SizedBox(height: RvmSpacing.md),
          if (inbox == null || inbox.requests.isEmpty)
            const AppEmpty(
                icon: Icons.task_alt, message: 'Nothing to decide here.')
          else
            for (final request in inbox.requests) ...[
              _ApprovalCard(request: request),
              const SizedBox(height: RvmSpacing.s3),
            ],
        ],
      ),
    );
  }
}

class _SyncCounts extends StatelessWidget {
  const _SyncCounts({required this.inbox});
  final ApprovalInbox inbox;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget count(String label, String value) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: RvmType.caption
                    .copyWith(color: p.textMuted, letterSpacing: 0.4)),
            Text(value,
                style: RvmType.caption.copyWith(
                    color: p.text, fontWeight: FontWeight.w700)),
          ],
        );
    return Wrap(
      spacing: RvmSpacing.md,
      runSpacing: RvmSpacing.sm,
      children: [
        count('ATTENDANCE', '${inbox.attendance} REGULARIZATION'),
        count('LEAVE', '${inbox.leave} REQUEST'),
      ],
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow(
      {required this.selected,
      required this.onSelected,
      required this.showAllStatuses,
      this.inbox});
  final String selected;
  final ApprovalInbox? inbox;
  final ValueChanged<String> onSelected;

  /// Issue #11: every approver may ask for any status; the server limits the
  /// query to the caller's own reports. Kept as a flag so the row stays easy
  /// to reuse on a screen that must remain pending-only.
  final bool showAllStatuses;

  @override
  Widget build(BuildContext context) {
    final pending = inbox?.total;
    final items = <(String, String, String?)>[
      ('pending', 'Pending', pending == null ? null : '$pending'),
      if (showAllStatuses) ...[
        (
          'approved',
          'Approved',
          selected == 'approved' && inbox != null
              ? '${inbox!.requests.length}'
              : null
        ),
        (
          'rejected',
          'Rejected',
          selected == 'rejected' && inbox != null
              ? '${inbox!.requests.length}'
              : null
        ),
        ('all', 'All', null),
      ],
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(right: RvmSpacing.sm),
              child: _FilterPill(
                label: item.$2,
                count: item.$3,
                selected: selected == item.$1,
                onTap: () => onSelected(item.$1),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill(
      {required this.label,
      required this.selected,
      required this.onTap,
      this.count});
  final String label;
  final String? count;
  final bool selected;
  final VoidCallback onTap;

  /// `.chip{height:var(--size-control-sm)}`.
  static const height = 36.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = StadiumBorder(
        side: BorderSide(color: selected ? p.inverse : p.border));
    final words = count == null ? label : '$label ($count)';
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.inverse : p.bg,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: RvmSpacing.s3, vertical: RvmSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Icons.check_rounded,
                        size: 14, color: p.onInverse),
                    const SizedBox(width: RvmSpacing.xs),
                  ],
                  Text(words,
                      style: RvmType.buttonSm
                          .copyWith(color: selected ? p.onInverse : p.text)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.request});
  final EssRequest request;

  /// ESS rows (work from home): the older two-round flow.
  bool get _managerStage =>
      !request.isSchedulerLeave &&
      request.requiresFinalApproval &&
      request.stage == 'manager';

  bool get _finalStage =>
      !request.isSchedulerLeave &&
      request.requiresFinalApproval &&
      request.stage == 'final' &&
      request.status == 'pending';

  /// A teaching leave's 1st approver chooses the substitute and the class
  /// timing before approving (the Scheduler answers COVERAGE_REQUIRED without).
  bool get _needsCoverage => request.isSchedulerLeave
      ? request.stage == 'manager' && request.isTeaching
      : _managerStage && request.isTeaching;

  /// "Approve & send on" when a 2nd approver still has to decide (#43).
  String get _approveLabel {
    if (request.isSchedulerLeave) {
      return request.approvalSendsOn ? 'Approve & send on' : 'Approve';
    }
    return _managerStage
        ? 'Approve & send to Super Admin'
        : _finalStage
            ? 'Final approval'
            : 'Approve';
  }

  /// Scheduler leave: where it is in its approvals, named from HR's mapping.
  String? get _leaveStageLabel {
    if (!request.isSchedulerLeave || !request.isPending) return null;
    if (!request.secondApprovalNeeded) return null;
    if (request.stage == 'manager') {
      final next = request.finalApproverIsHrPool
          ? 'HR'
          : request.finalApproverName?.trim();
      return next == null || next.isEmpty
          ? '1st of 2 approvals'
          : '1st of 2 approvals · then $next';
    }
    return '2nd approval';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ctx = request.context;
    final employee = request.employee?.fullName ?? 'Employee';
    final isLeave = request.family == 'leave';
    final date = isLeave ? request.dateLabel : _prettyDate(request.day);
    final typeChip = _typeChip(request);
    final category = isLeave
        ? '${request.daysLabel}${request.isHalfDay ? ' · ${request.portionLabel}' : ''}'
        : 'Regularization';
    final contextLine = ctx == null
        ? null
        : [
            if (ctx.typeThisMonth > 0 && ctx.monthLimit != null)
              '${ctx.typeThisMonth} of ${ctx.monthLimit} ${isLeave ? 'this month' : 'late excuses used this month'}',
            if (ctx.othersOffCount > 0) '${ctx.othersOffCount} others off',
          ].where((s) => s.isNotEmpty).join(' · ');

    final leave = context.select<ApprovalsBloc, LeaveOverview?>(
        (b) => b.state.leave);
    // Nobody approves their own leave (#43): an HR-pool member can see their
    // own leave waiting on "HR"; another approver decides it.
    final ownLeave = request.isSchedulerLeave &&
        leave?.employeeId != null &&
        request.employee?.id == leave!.employeeId;
    final canCancel = request.isSchedulerLeave
        ? (leave?.canManage ?? false)
        : true;

    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The person and the date: under the words, so a long name or a
          // pill never squeezes the other out at text x3 (the kit's drawn
          // approvals row carries no avatar).
          TeamFitText(employee,
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: 2),
          TeamFitText(
            [
              if (request.employee?.employeeCode != null)
                request.employee!.employeeCode!,
              if (isLeave) 'Leave' else 'Attendance'
            ].join(' • '),
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TeamPill(label: date, tone: TeamPillTone.neutral, dense: true),
              TeamPill(
                label: typeChip.$2,
                icon: typeChip.$1,
                tone: TeamPillTone.neutral,
              ),
              if (category.isNotEmpty)
                Text(category,
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
            ],
          ),
          if (request.isSchedulerLeave &&
              (request.waitingLabel != null ||
                  request.lateNotice ||
                  _leaveStageLabel != null)) ...[
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                if (request.waitingLabel != null)
                  TeamPill(
                      label: request.waitingLabel!,
                      tone: (request.waitingDays ?? 0) >= 2
                          ? TeamPillTone.warning
                          : TeamPillTone.neutral,
                      dense: true),
                if (request.lateNotice)
                  const TeamPill(
                      label: 'Late notice',
                      tone: TeamPillTone.danger,
                      dense: true),
                if (_leaveStageLabel != null)
                  TeamPill(
                      label: _leaveStageLabel!,
                      tone: TeamPillTone.neutral,
                      dense: true),
              ],
            ),
          ] else if (!request.isSchedulerLeave &&
              request.requiresFinalApproval) ...[
            const SizedBox(height: RvmSpacing.sm),
            TeamPill(
                label: request.stage == 'final'
                    ? 'Super Admin final approval'
                    : request.adminManagerName == null
                        ? 'Admin Manager stage'
                        : 'Admin Manager · ${request.adminManagerName}',
                tone: request.stage == 'final'
                    ? TeamPillTone.warning
                    : TeamPillTone.neutral,
                dense: true),
          ],
          if (request.routingNoteLabel != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(request.routingNoteLabel!,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          if (request.coverageLabel != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text('Coverage: ${request.coverageLabel}',
                style: RvmType.bodySm.copyWith(
                    color: p.textMuted, fontWeight: FontWeight.w600)),
          ],
          if (request.managerRemark != null &&
              request.managerRemark!.trim().isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(
                request.isSchedulerLeave
                    ? '1st approver’s remark: ${request.managerRemark!.trim()}'
                    : 'Admin Manager’s remark: ${request.managerRemark!.trim()}',
                style: RvmType.bodySm.copyWith(
                    color: p.text, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: RvmSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(RvmSpacing.s3),
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(RvmRadius.md),
            ),
            child: Text('“${request.reason.trim()}”',
                style: RvmType.bodySm.copyWith(
                    fontStyle: FontStyle.italic, color: p.textMuted)),
          ),
          if (request.decisionNote != null &&
              request.decisionNote!.trim().isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text('Final remark: ${request.decisionNote!.trim()}',
                style: RvmType.bodySm.copyWith(
                    color: p.text, fontWeight: FontWeight.w600)),
          ],
          if (contextLine != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(contextLine,
                style: RvmType.caption.copyWith(color: p.textMuted)),
          ],
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              if (request.isSchedulerLeave)
                TeamTextButton(
                  label: 'Who else is off',
                  icon: Icons.arrow_forward_rounded,
                  size: TeamButtonSize.sm,
                  onPressed: () => _showWhosOff(context),
                ),
              TeamTextButton(
                label: 'Approval chain',
                icon: Icons.arrow_forward_rounded,
                size: TeamButtonSize.sm,
                onPressed: () => _showChain(context),
              ),
            ],
          ),
          if (request.status == 'pending') ...[
            const SizedBox(height: RvmSpacing.sm),
            Divider(height: 1, color: p.border),
            const SizedBox(height: RvmSpacing.s3),
            // Switched off on 12 Nov 2026 (#44): a pending one can only be
            // rejected; the server refuses an approval anyway.
            if (ownLeave) ...[
              const TeamNotice(
                icon: Icons.person_off_outlined,
                tone: TeamPillTone.neutral,
                text:
                    'This is your own leave. Nobody approves their own leave, so another approver decides it.',
              ),
            ] else ...[
              if (request.isSwitchedOffType) ...[
                const TeamNotice(
                  icon: Icons.block_rounded,
                  tone: TeamPillTone.warning,
                  text:
                      'Excuse-late and short leave requests are switched off. Reject this one with a short note.',
                ),
                const SizedBox(height: RvmSpacing.s3),
                TeamDangerOutlineButton(
                  label: 'Reject',
                  size: TeamButtonSize.md,
                  block: true,
                  onPressed: () => _reject(context),
                ),
              ] else
                TeamButtonPair(
                  labels: [
                    (label: 'Reject', icon: null),
                    (label: _approveLabel, icon: null),
                  ],
                  size: TeamButtonSize.md,
                  builder: (paired) => [
                    TeamDangerOutlineButton(
                      label: 'Reject',
                      size: TeamButtonSize.md,
                      onPressed: () => _reject(context),
                    ),
                    TeamDarkButton(
                      label: _approveLabel,
                      size: TeamButtonSize.md,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: () => _approve(context),
                    ),
                  ],
                ),
            ],
          ] else
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: RvmSpacing.xs,
                children: [
                  if (request.status == 'approved' && canCancel)
                    TeamTextButton(
                      label: 'Cancel (HR)',
                      size: TeamButtonSize.sm,
                      onPressed: () => _cancel(context),
                    ),
                  // Archive is an ESS action; Scheduler leave has none.
                  if (!request.isSchedulerLeave)
                    TeamTextButton(
                      label: 'Archive',
                      size: TeamButtonSize.sm,
                      onPressed: () => context.read<ApprovalsBloc>().add(
                          ApprovalArchived(
                              family: request.family, id: request.id)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  (IconData, String) _typeChip(EssRequest r) {
    final late = r.context?.late?.lateMinutes;
    final leaveDetail = r.isHalfDay ? r.portionLabel : r.daysLabel;
    return switch (r.type) {
      'cl' => (Icons.calendar_today_rounded, 'Casual Leave ($leaveDetail)'),
      'lwp' => (Icons.event_busy_rounded, 'Leave Without Pay ($leaveDetail)'),
      'excuse_late' => (
          Icons.access_time_rounded,
          late == null ? 'Late Punch In' : 'Late Punch In ($late mins late)'
        ),
      'fix_a_day' => (Icons.build_circle_outlined, 'Fix a Day'),
      'on_duty' => (Icons.work_outline_rounded, 'On Duty'),
      _ => (Icons.event_note_outlined, r.typeLabel),
    };
  }

  String _prettyDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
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
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// "Who else is off" on this leave's dates, in the same branch and
  /// approver team (`/leave/whos-off`, #43).
  Future<void> _showWhosOff(BuildContext context) {
    final p = context.palette;
    return showTeamSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.7),
          child: FutureBuilder<LeaveWhosOff>(
            future: getIt<LeaveRepository>().whosOff(request.id),
            builder: (context, snap) {
              Widget body;
              if (snap.connectionState != ConnectionState.done) {
                body = const Padding(
                    padding: EdgeInsets.all(RvmSpacing.lg),
                    child: AppLoading(label: 'Loading who else is off'));
              } else if (snap.hasError) {
                final error = snap.error;
                body = Padding(
                  padding: const EdgeInsets.all(RvmSpacing.md),
                  child: Text(
                      error is Failure
                          ? error.message
                          : 'Could not load who else is off.',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                );
              } else {
                final off = snap.data?.off ?? const <LeaveOffEntry>[];
                body = off.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(RvmSpacing.md),
                        child: Text('Nobody else is off on these dates.',
                            style:
                                RvmType.bodySm.copyWith(color: p.textMuted)),
                      )
                    : SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                              RvmSpacing.md, 0, RvmSpacing.md, RvmSpacing.md),
                          child: TeamListCard(rows: [
                          for (final o in off)
                            TeamListRow(
                              title: o.name,
                              subtitleWidget: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TeamFitText(o.dateLabel,
                                      style: RvmType.bodySm
                                          .copyWith(color: p.textMuted)),
                                  const SizedBox(height: RvmSpacing.xs),
                                  TeamPill(
                                      label: o.status == 'approved'
                                          ? 'Approved'
                                          : 'Pending',
                                      tone: o.status == 'approved'
                                          ? TeamPillTone.success
                                          : TeamPillTone.warning,
                                      dense: true),
                                ],
                              ),
                            ),
                          ]),
                        ),
                      );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        RvmSpacing.md, 0, RvmSpacing.md, RvmSpacing.sm),
                    child: TeamSheetHeader(
                      title: 'Who else is off · ${request.dateLabel}',
                      icon: Icons.event_busy_rounded,
                      onClose: () => Navigator.of(sheetContext).pop(),
                    ),
                  ),
                  Flexible(child: body),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// A Scheduler leave's chain, from its own fields: the Scheduler has no
  /// chain endpoint, and the approvers come from HR's mapping (#43).
  void _showLeaveChain(BuildContext context) {
    String who(String? name, bool hrPool) =>
        hrPool ? 'HR' : ((name == null || name.trim().isEmpty) ? '—' : name);
    // One approval: the Scheduler names that approver in `final_approver_*`.
    // Two: the 1st is `admin_manager_*`, the 2nd `final_approver_*`.
    final last = who(request.finalApproverName, request.finalApproverIsHrPool);
    final steps = <(String, String)>[
      if (request.secondApprovalNeeded) ...[
        ('1st approver', who(request.adminManagerName, request.approverIsHrPool)),
        ('2nd approver', last),
      ] else
        ('Approver', last),
    ];
    showTeamDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Approval chain'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, name) in steps)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.circle_outlined, size: 18),
                  title: Text(name),
                  subtitle: Text(label),
                ),
              if (request.waitingSummary != null)
                Text(request.waitingSummary!,
                    style: Theme.of(dialogContext).textTheme.bodySmall),
              if (request.routingNoteLabel != null)
                Text(request.routingNoteLabel!,
                    style: Theme.of(dialogContext).textTheme.bodySmall),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'))
        ],
      ),
    );
  }

  Future<void> _showChain(BuildContext context) async {
    final p = context.palette;
    if (request.isSchedulerLeave) {
      _showLeaveChain(context);
      return;
    }
    try {
      final chain = await getIt<EssRepository>()
          .approvalChain(request.family, request.id);
      if (!context.mounted) return;
      showTeamDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Approval chain'),
          content: SizedBox(
            width: 360,
            child: chain.chain.isEmpty
                ? Text(chain.hrFallback
                    ? 'No Admin Manager at this branch: HR gives the first-stage decision.'
                    : 'No chain recorded.')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final e in chain.chain)
                        ListTile(
                          dense: true,
                          leading: Icon(
                              e.mayDecide
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                              color: e.mayDecide ? p.success : null),
                          title: Text(e.employee.fullName),
                          subtitle: e.skipped == null
                              ? null
                              : Text('skipped: ${e.skipped}'),
                        ),
                      if (chain.hrFallback)
                        const ListTile(
                            dense: true,
                            title: Text('HR first-stage fallback')),
                    ],
                  ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'))
          ],
        ),
      );
    } on Failure catch (f) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final reason = await showTeamDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(
        title: 'Cancel this approved request',
        hintText: 'Reason (at least 3 characters)',
        cancelLabel: 'Back',
        confirmLabel: 'Cancel request',
        destructive: true,
        // The Scheduler takes 3 to 200 characters for a leave (#43).
        maxLength: request.isSchedulerLeave ? 200 : null,
      ),
    );
    if (reason == null || reason.length < 3 || !context.mounted) return;
    try {
      if (request.isSchedulerLeave) {
        await getIt<LeaveRepository>().cancel(request.id, reason);
      } else {
        await getIt<EssRepository>()
            .cancelRequest(request.family, request.id, reason);
      }
      if (context.mounted) {
        context.read<ApprovalsBloc>().add(const ApprovalsRefreshed());
      }
    } on Failure catch (f) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  /// Approve at the current round. A teaching leave's 1st approver first
  /// chooses the substitute and the class timing; every round may carry a
  /// remark the employee and the next approver read.
  Future<void> _approve(BuildContext context) async {
    if (request.isSwitchedOffType) return; // #44: reject or withdraw only.
    if (_needsCoverage) {
      final coverage = await _askCoverage(context);
      if (coverage == null || !context.mounted) return;
      context.read<ApprovalsBloc>().add(ApprovalDecided(
            family: request.family,
            id: request.id,
            decision: 'approve',
            note: coverage.note.isEmpty ? null : coverage.note,
            substituteFacultyId: coverage.facultyId,
            classTiming: coverage.timing,
          ));
      return;
    }

    final note = await showTeamDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(
        title: request.isSchedulerLeave
            ? (request.approvalSendsOn
                ? 'Approve and send on'
                : 'Approve this leave')
            : _managerStage
                ? 'Approve and send to Super Admin'
                : _finalStage
                    ? 'Super Admin final approval'
                    : 'Approve this request',
        labelText: request.isSchedulerLeave
            ? 'Your remark (optional)'
            : _managerStage
                ? 'Admin Manager’s remark (optional)'
                : _finalStage
                    ? 'Super Admin final remark (optional)'
                    : 'Remark (optional)',
        hintText: 'Anything the employee should know',
        confirmLabel: request.isSchedulerLeave
            ? _approveLabel
            : _managerStage
                ? 'Send to Super Admin'
                : _finalStage
                    ? 'Approve leave'
                    : 'Approve',
      ),
    );
    if (note == null || !context.mounted) return;
    context.read<ApprovalsBloc>().add(ApprovalDecided(
        family: request.family,
        id: request.id,
        decision: 'approve',
        note: note.isEmpty ? null : note));
  }

  /// The 1st approver's coverage choice for a teaching leave. The substitute
  /// list comes from the request's own branch (Scheduler `/leave/faculty`).
  Future<_CoverageChoice?> _askCoverage(BuildContext context) async {
    List<LeaveFacultyOption> faculty;
    try {
      faculty = request.isSchedulerLeave
          ? await getIt<LeaveRepository>().faculty(requestId: request.id)
          : await getIt<EssRepository>().leaveFaculty(requestId: request.id);
    } on Failure catch (f) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
      return null;
    }
    if (!context.mounted) return null;
    if (faculty.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('No active faculty can cover this branch.')));
      return null;
    }

    return showTeamDialog<_CoverageChoice>(
      context: context,
      builder: (_) => _CoverageDialog(
        faculty: faculty,
        initialId: faculty.first.id,
        remarkLabel: request.isSchedulerLeave
            ? 'Your remark (optional)'
            : 'Admin Manager’s remark (optional)',
        confirmLabel:
            request.isSchedulerLeave ? _approveLabel : 'Send to Super Admin',
      ),
    );
  }

  Future<void> _reject(BuildContext context) async {
    final note = await showTeamDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(
        title: 'Reason to reject',
        hintText: 'At least 3 characters',
        confirmLabel: 'Reject',
        destructive: true,
      ),
    );
    if (note == null || !context.mounted) return;
    if (note.length < 3) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Please give a reason.')));
      return;
    }
    context.read<ApprovalsBloc>().add(ApprovalDecided(
        family: request.family,
        id: request.id,
        decision: 'reject',
        note: note));
  }

}


/// What a teaching leave's 1st approver records: who covers the class, when.
class _CoverageChoice {
  const _CoverageChoice(
      {required this.facultyId, required this.timing, required this.note});
  final String facultyId;
  final String timing;
  final String note;
}

/// A reason asked for in a dialog ("Reason to reject", "Cancel this approved
/// request"). It owns its field's controller and lets it go only once the
/// dialog is gone: a controller made beside `showTeamDialog` used to be
/// disposed as soon as the dialog answered, while its closing transition
/// still drew the field (the pattern fixed for the CRM lead in 6dfeda0).
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.hintText,
    required this.confirmLabel,
    this.cancelLabel = 'Cancel',
    this.destructive = false,
    this.maxLength,
  });

  final String title;
  final String hintText;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final int? maxLength;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: TeamFitText(widget.title),
        content: TextField(
          controller: _controller,
          minLines: 2,
          maxLines: 4,
          maxLength: widget.maxLength,
          decoration: InputDecoration(hintText: widget.hintText),
        ),
        actions: [
          TeamDialogActions(
            cancelLabel: widget.cancelLabel,
            confirmLabel: widget.confirmLabel,
            destructive: widget.destructive,
            onConfirm: () =>
                Navigator.of(context).pop(_controller.text.trim()),
          ),
        ],
      );
}

/// The optional remark an approver leaves on a decision. It owns its field's
/// controller (see [_ReasonDialog]).
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.title,
    required this.labelText,
    required this.hintText,
    required this.confirmLabel,
  });

  final String title;
  final String labelText;
  final String hintText;
  final String confirmLabel;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: TeamFitText(widget.title),
        content: TextField(
          controller: _controller,
          minLines: 2,
          maxLines: 4,
          maxLength: 1000,
          decoration: InputDecoration(
            labelText: widget.labelText,
            alignLabelWithHint: true,
            hintText: widget.hintText,
          ),
        ),
        actions: [
          TeamDialogActions(
            cancelLabel: 'Back',
            confirmLabel: widget.confirmLabel,
            onConfirm: () =>
                Navigator.of(context).pop(_controller.text.trim()),
          ),
        ],
      );
}

/// The 1st approver's cover for a teaching leave: who substitutes, when the
/// class runs, and an optional remark. It owns both fields' controllers and
/// the chosen faculty (see [_ReasonDialog]).
class _CoverageDialog extends StatefulWidget {
  const _CoverageDialog({
    required this.faculty,
    required this.initialId,
    required this.remarkLabel,
    required this.confirmLabel,
  });

  final List<LeaveFacultyOption> faculty;
  final String initialId;
  final String remarkLabel;
  final String confirmLabel;

  @override
  State<_CoverageDialog> createState() => _CoverageDialogState();
}

class _CoverageDialogState extends State<_CoverageDialog> {
  final _timing = TextEditingController();
  final _remark = TextEditingController();
  late String _selectedId = widget.initialId;
  String? _error;

  @override
  void dispose() {
    _timing.dispose();
    _remark.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _timing.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Give the class timing.');
      return;
    }
    if (value.length > 200) {
      setState(() => _error = 'Keep the timing under 200 characters.');
      return;
    }
    Navigator.of(context).pop(_CoverageChoice(
      facultyId: _selectedId,
      timing: value,
      note: _remark.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      scrollable: true,
      title: const TeamFitText('Coverage for teaching leave'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _selectedId,
            decoration: const InputDecoration(labelText: 'Substitute faculty'),
            items: [
              for (final f in widget.faculty)
                DropdownMenuItem(value: f.id, child: Text(f.name)),
            ],
            onChanged: (value) =>
                setState(() => _selectedId = value ?? _selectedId),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TextField(
            controller: _timing,
            decoration: const InputDecoration(
                labelText: 'Class timing',
                hintText: 'For example, 10:00–11:30'),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TextField(
            controller: _remark,
            minLines: 2,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(
                labelText: widget.remarkLabel, alignLabelWithHint: true),
          ),
          if (_error != null)
            Text(_error!,
                style: RvmType.caption.copyWith(color: p.danger)),
        ],
      ),
      actions: [
        TeamDialogActions(
          cancelLabel: 'Back',
          confirmLabel: widget.confirmLabel,
          onConfirm: _submit,
        ),
      ],
    );
  }
}
