import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/requests_bloc.dart';
import 'raise_request_sheet.dart';

/// C1–C5: my requests (on duty, fix a day, CL, leave without pay; excuse-late and short leave
/// were switched off on 12 Nov 2026 and only show as history), the month's
/// balances, raise and withdraw. Backend: `/attendance-requests`, `/leave-requests`,
/// `/leave/balances` (Phase 1C).
class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<RequestsBloc>()..add(const RequestsLoadRequested()),
      child: BlocProvider(
        // This route is pushed outside the shell, so it brings its own copy of
        // the menu. The Team Approvals tab is only shown to somebody the server
        // will actually let decide: the Inbox otherwise opens on a 403.
        create: (_) => getIt<CapabilitiesBloc>()..add(const LoadRequested()),
        child: const _RequestsView(),
      ),
    );
  }
}

/// team.requests as a template pass (kit team.requests): the dark app bar
/// with Refresh, then the subtitle, the My Requests / Team Approvals switch,
/// the one fade (New Request), the month's balances, the History link and
/// each request as a kit card. Withdrawing stays on the card.
class _RequestsView extends StatelessWidget {
  const _RequestsView();

  @override
  Widget build(BuildContext context) {
    final caps = context.watch<CapabilitiesBloc>().state.data;
    // Leave approvers come from HR's approver mapping too (#43).
    final leaveApprover = context
        .select<RequestsBloc, bool>((b) => b.state.leave?.canApprove ?? false);
    final canApprove = caps?.approvalsOwnReports == true ||
        caps?.approvalsAnyRequest == true ||
        leaveApprover;
    return TeamScaffold(
      title: 'Time & Leave',
      actions: [
        TeamHeaderAction(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: () =>
              context.read<RequestsBloc>().add(const RequestsRefreshed()),
        ),
      ],
      body: Column(
        children: [
          Expanded(
            // Two listeners, not one: clearing a failure while retrying must
            // not look like a success (the old single listener did that when
            // createdNonce was already above zero from an earlier request).
            child: BlocListener<RequestsBloc, RequestsState>(
              listenWhen: (a, b) => a.submitFailure != b.submitFailure,
              listener: (context, state) {
                final msg = state.submitFailure?.message;
                if (msg != null) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(msg)));
                }
              },
              child: BlocListener<RequestsBloc, RequestsState>(
                listenWhen: (a, b) => a.createdNonce != b.createdNonce,
                listener: (context, state) {
                  if (state.createdNonce == 0) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(const SnackBar(
                        content: Text('Request sent to your approver.')));
                },
                child: BlocBuilder<RequestsBloc, RequestsState>(
                  builder: (context, state) =>
                      _body(context, state, canApprove),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
      BuildContext context, RequestsState state, bool canApprove) {
    final p = context.palette;
    final hasContent = state.requests.isNotEmpty || state.balances != null;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && !hasContent)) {
      return const AppLoading(label: 'Loading your requests');
    }
    if (state.status == LoadStatus.failure && !hasContent) {
      return AppError(
        message: state.failure?.message ?? 'Could not load your requests.',
        onRetry: () =>
            context.read<RequestsBloc>().add(const RequestsRefreshed()),
      );
    }
    final active = state.requests.where((r) => r.isPending).length;
    final bloc = context.read<RequestsBloc>();
    return RefreshIndicator(
      onRefresh: () => teamRefresh(bloc,
          reload: () => bloc.add(const RequestsRefreshed()),
          answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text('Attendance fixes, leaves & duty records',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.s3),
          TeamSegmentedTabs(
            labels: canApprove
                ? const ['My Requests', 'Team Approvals']
                : const ['My Requests'],
            selectedIndex: 0,
            onChanged: (i) {
              if (i == 1 && canApprove) context.push('/approvals');
            },
          ),
          // One host down shows what the other returned, with the reason.
          if (state.leaveFailure != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            TeamNotice(
              icon: Icons.cloud_off_rounded,
              tone: TeamPillTone.danger,
              text: 'Leave could not load: ${state.leaveFailure!.message}',
            ),
          ],
          if (state.essFailure != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            TeamNotice(
              icon: Icons.cloud_off_rounded,
              tone: TeamPillTone.danger,
              text:
                  'Attendance requests could not load: ${state.essFailure!.message}',
            ),
          ],
          const SizedBox(height: RvmSpacing.md),
          // The screen's one main action.
          TeamFadeButton(
            label: 'New Request',
            icon: Icons.add_rounded,
            block: true,
            onPressed: () => showRaiseRequestSheet(context),
          ),
          const SizedBox(height: RvmSpacing.lg),
          if (state.balances != null)
            _QuotaCard(
                balances: state.balances!, lastMonthCl: state.lastMonthCl),
          const SizedBox(height: RvmSpacing.lg),
          TeamSectionHeader(
            title: 'My Requests',
            count: active > 0 ? '$active Active' : null,
            trailing: TeamTextButton(
              label: 'History',
              size: TeamButtonSize.sm,
              onPressed: () => _history(context, state.requests),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (state.requests.isEmpty)
            TeamCard(
              child: Column(
                children: [
                  TeamIconBadge(
                      icon: Icons.event_note_outlined,
                      color: p.textMuted),
                  const SizedBox(height: RvmSpacing.sm),
                  Text('No requests yet.',
                      style: RvmType.label.copyWith(color: p.text)),
                  const SizedBox(height: 2),
                  Text('Raise a request and it will appear here.',
                      textAlign: TextAlign.center,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
              ),
            )
          else
            for (final r in state.requests) ...[
              _RequestCard(request: r),
              const SizedBox(height: RvmSpacing.s3),
            ],
        ],
      ),
    );
  }

  void _history(BuildContext context, List<EssRequest> requests) {
    showTeamSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
          children: [
            TeamSheetHeader(
              title: 'Request history',
              icon: Icons.history_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 12),
            for (final r in requests)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _RequestCard(request: r, compact: true),
              ),
          ],
        ),
      ),
    );
  }
}

// ── quota ─────────────────────────────────────────────────────────────────

class _QuotaCard extends StatelessWidget {
  const _QuotaCard({required this.balances, this.lastMonthCl});
  final LeaveBalances balances;

  /// Last month's casual leave row: its covers are explained under the tiles.
  final ({String month, LeaveBalanceType cl})? lastMonthCl;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final offered = balances.types.where((t) => t.offered).toList();
    // Excuse-late and short leave were switched off on 12 Nov 2026 (#44), so
    // they have no allowance to show.
    final cl = _find(offered, const ['leave_cl']);
    final fix = _find(offered, const ['fix_a_day']);
    final onDuty = _find(balances.types, const ['on_duty']);
    final lwp = _find(balances.types, const ['leave_lwp']);
    final month = _prettyMonth(balances.month);

    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Monthly Quota',
                  style: RvmType.h3.copyWith(color: p.text)),
              Text(month,
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
              const TeamPill(
                  label: 'Auto-renews next month',
                  tone: TeamPillTone.neutral,
                  dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          if (offered.isEmpty)
            Text('No request types are available to your login.',
                style: RvmType.bodySm.copyWith(color: p.textMuted))
          else ...[
            LayoutBuilder(builder: (context, box) {
              // The two quota tiles sit side by side while each keeps its
              // words; at large text (or a narrow card) they stack.
              final pair = box.maxWidth >= 300 &&
                  MediaQuery.textScalerOf(context).scale(1) <= 1.4;
              final tiles = [
                _quotaTile(context, cl, 'Casual Leave'),
                _quotaTile(context, fix, 'Fix a Day', available: true),
              ];
              if (!pair) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < tiles.length; i++) ...[
                      if (i > 0) const SizedBox(height: RvmSpacing.s3),
                      tiles[i],
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: tiles[0]),
                  const SizedBox(width: RvmSpacing.sm),
                  Expanded(child: tiles[1]),
                ],
              );
            }),
            // CL that covered days cut for lateness, short hours or absence
            // when a month closed (HRMS plan, Upgrade 1): part of that month's
            // "used". Covers exist only for a closed month, so last month's
            // are named here too.
            for (final line in [
              if (cl != null && cl.covered > 0) _clCoverLine(cl),
              if (lastMonthCl != null && lastMonthCl!.cl.covered > 0)
                'In ${_monthName(lastMonthCl!.month)}, '
                    '${_clCoverLine(lastMonthCl!.cl)}',
            ]) ...[
              const SizedBox(height: RvmSpacing.sm),
              Text(line,
                  style: RvmType.caption.copyWith(color: p.textMuted)),
            ],
            const SizedBox(height: RvmSpacing.md),
            Wrap(
              spacing: RvmSpacing.md,
              runSpacing: RvmSpacing.sm,
              children: [
                _secondaryUsage(context, 'On Duty', onDuty?.used ?? 0),
                _secondaryUsage(
                    context, 'Without Pay', lwp?.used ?? 0),
              ],
            ),
          ],
        ],
      ),
    );
  }

  LeaveBalanceType? _find(List<LeaveBalanceType> types, List<String> keys) {
    for (final t in types) {
      if (keys.contains(t.type)) return t;
    }
    return null;
  }

  Widget _quotaTile(
    BuildContext context,
    LeaveBalanceType? t,
    String title, {
    bool available = false,
  }) {
    final p = context.palette;
    final allowed = t?.allowed;
    final remaining =
        t?.remaining ?? (allowed == null ? null : allowed - (t?.used ?? 0));
    final used = t?.used ?? 0;
    final progress =
        (allowed == null || allowed == 0) ? 0.0 : ((remaining ?? 0) / allowed);
    final value = _n(remaining ?? allowed ?? used);
    final suffix = available
        ? '/ ${_n(allowed)} available'
        : '/ ${_n(allowed)} ${allowed == 1 ? 'day' : 'days'} left';
    return Container(
      padding: const EdgeInsets.all(RvmSpacing.s3),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(RvmRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title,
                  style: RvmType.bodySm
                      .copyWith(color: p.text, fontWeight: FontWeight.w700)),
              if (available)
                Text('/ ${allowed ?? '—'}',
                    style: RvmType.caption.copyWith(color: p.textMuted)),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(value,
                  style: RvmType.h3.copyWith(
                    color: used > 0 && remaining == 0 ? p.danger : p.text,
                  )),
              Text(suffix,
                  style: RvmType.caption.copyWith(color: p.textMuted)),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          TeamProgressBar(value: progress),
        ],
      ),
    );
  }

  Widget _secondaryUsage(BuildContext context, String label, num used) {
    final p = context.palette;
    // One Text.rich, so the pair wraps between words at large text instead of
    // a Row of two unbending Texts overflowing the card.
    return Text.rich(TextSpan(children: [
      TextSpan(
          text: '$label: ',
          style: RvmType.caption.copyWith(color: p.textMuted)),
      TextSpan(
          text: '${_n(used)} used',
          style: RvmType.caption
              .copyWith(color: p.text, fontWeight: FontWeight.w700)),
    ]));
  }

  String _prettyMonth(String value) {
    final date = DateTime.tryParse('$value-01');
    if (date == null) return value;
    return '${_monthName(value)} ${date.year}';
  }
}

// ── request card ──────────────────────────────────────────────────────────

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, this.compact = false});
  final EssRequest request;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (label, tone) = switch (request.status) {
      'approved' => ('Approved', TeamPillTone.success),
      'rejected' => ('Rejected', TeamPillTone.danger),
      'withdrawn' => ('Withdrawn', TeamPillTone.neutral),
      'cancelled' => ('Cancelled', TeamPillTone.neutral),
      _ => ('Pending Review', TeamPillTone.warning),
    };
    final submitted = request.createdAt == null
        ? null
        : 'Submitted ${_monthDay(request.createdAt!)}';
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TeamIconBadge(
                  icon: _typeIcon(request.type), size: 36, iconSize: 17),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.typeLabel,
                        style: RvmType.body
                            .copyWith(fontWeight: FontWeight.w700, color: p.text)),
                    const SizedBox(height: 1),
                    TeamFitText(_typeSubtitle(request),
                        style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    const SizedBox(height: RvmSpacing.xs),
                    TeamPill(label: label, tone: tone, dense: true),
                  ],
                ),
              ),
            ],
          ),
          if (!compact && request.reason.trim().isNotEmpty) ...[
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
          ],
          if (!compact &&
              (request.waitingSummary != null ||
                  request.isRecordedByHr ||
                  request.writtenAsLabel != null)) ...[
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                // Who it waits on now, from HR's approver mapping (#43).
                if (request.waitingSummary != null)
                  TeamPill(
                      label: request.waitingSummary!,
                      tone: TeamPillTone.warning,
                      dense: true),
                if (request.isRecordedByHr)
                  const TeamPill(
                      label: 'Recorded by HR',
                      tone: TeamPillTone.info,
                      dense: true),
                if (request.writtenAsLabel != null)
                  TeamPill(
                      label: request.writtenAsLabel!,
                      tone: TeamPillTone.success,
                      dense: true),
              ],
            ),
          ],
          if (!compact && request.routingNoteLabel != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(request.routingNoteLabel!,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          if (!compact &&
              request.managerRemark != null &&
              request.managerRemark!.trim().isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'Approver’s remark: ${request.managerRemark!.trim()}',
              style: RvmType.bodySm.copyWith(
                  color: p.text, fontWeight: FontWeight.w600),
            ),
          ],
          if (!compact && request.coverageLabel != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'Coverage: ${request.coverageLabel}',
              style: RvmType.bodySm.copyWith(
                  color: p.textMuted, fontWeight: FontWeight.w600),
            ),
          ],
          if (!compact &&
              request.decisionNote != null &&
              request.decisionNote!.trim().isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'Final remark: ${request.decisionNote!.trim()}',
              style: RvmType.bodySm.copyWith(
                  color: p.text, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              if (submitted != null)
                Text(submitted,
                    style: RvmType.caption.copyWith(color: p.textMuted)),
              if (request.isPending)
                TeamTextButton(
                  label: 'Withdraw',
                  icon: Icons.undo_rounded,
                  size: TeamButtonSize.sm,
                  onPressed: () => context.read<RequestsBloc>().add(
                      RequestWithdrawRequested(
                          family: request.family, id: request.id)),
                )
              else
                Text(_decisionText(request),
                    style: RvmType.caption.copyWith(color: p.textMuted)),
            ],
          ),
        ],
      ),
    );
  }

  IconData _typeIcon(String type) => switch (type) {
        'cl' || 'leave_cl' => Icons.calendar_today_rounded,
        'lwp' || 'leave_lwp' => Icons.event_busy_rounded,
        'excuse_late' => Icons.access_time_rounded,
        'fix_a_day' => Icons.build_circle_outlined,
        'on_duty' => Icons.work_outline_rounded,
        _ => Icons.event_note_outlined,
      };

  String _typeSubtitle(EssRequest r) {
    final parts = <String>[];
    if (r.place != null && r.place!.isNotEmpty) parts.add(r.place!);
    if (r.isLeave) {
      parts.add(r.dateLabel);
      if (r.isHalfDay) parts.add(r.portionLabel.toLowerCase());
      parts.add(r.daysLabel);
    } else {
      parts.add(_prettyDate(r.day));
    }
    if (r.context?.othersOffCount != null && r.context!.othersOffCount > 0) {
      parts.add('${r.context!.othersOffCount} others off');
    }
    return parts.join(' • ');
  }

  String _decisionText(EssRequest r) {
    if (r.decidedByName != null) return 'by ${r.decidedByName}';
    return '';
  }

  String _prettyDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return _monthDay(date);
  }

  String _monthDay(DateTime date) {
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
}

/// "½ day of CL covered a late half day on 3 Nov: adjusted against CL, paid
/// in full." The Scheduler's CL covers (HRMS plan, Upgrade 1), worded as its
/// web leave card words them.
String _clCoverLine(LeaveBalanceType cl) {
  const kinds = {
    'late_half_day': 'a late half day',
    'short_hours': 'a short-hours half day',
    'absent': 'an absent day',
  };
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
  final parts = <String>[];
  for (final d in cl.coverDays) {
    final date = DateTime.tryParse(d.day);
    final when =
        date == null ? '' : ' on ${date.day} ${months[date.month - 1]}';
    parts.add('${kinds[d.kind] ?? 'a cut day'}$when');
  }
  final days = parts.isEmpty
      ? 'cut days'
      : parts.length == 1
          ? parts.first
          : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
  return '${_halfDays(cl.covered)} of CL covered $days: '
      'adjusted against CL, paid in full.';
}

/// 'November' for '2026-11' (the quota's title and last month's covers); the
/// text itself when it is not a month.
String _monthName(String month) {
  const names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  ];
  final date = DateTime.tryParse('$month-01');
  return date == null ? month : names[date.month - 1];
}

/// '½ day', '1 day', '1½ days'.
String _halfDays(num value) {
  final whole = value.floor();
  final half = value - whole >= 0.5;
  final text = half ? (whole == 0 ? '½' : '$whole½') : '$whole';
  return '$text ${value <= 1 ? 'day' : 'days'}';
}

/// '1', '0.5', '2.5': balances can be half days now.
String _n(num? value) {
  if (value == null) return '—';
  return value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
