import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/hr_tools_bloc.dart';

/// HR's 1B tools: data requests (A8), mocked-location reports (B14) and
/// registered phones (B8). The backend gates each by role; the caller only
/// reaches this screen when its capabilities say HR.
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit team.hr_tools):
/// the shell app bar "HR tools" with its back arrow, the six desks as kit
/// chips (C02 to C04 among them; the ones a role cannot use stay hidden),
/// the three queues as the kit's segmented tabs (C05), each queue's rows as
/// kit rows in one card (C06 to C10: the personal-details button, the
/// location report, the registered phone with its Reset), and "Refresh" as
/// the outline pill at the end (C01). A failed first load is the kit's error
/// state; nothing to review, the empty state. The resolve and reset dialogs
/// own their fields (the #6dfeda0 pattern).
class HrToolsScreen extends StatelessWidget {
  const HrToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<HrToolsBloc>()..add(const HrToolsLoadRequested()),
      child: BlocProvider(
        // This route is pushed outside the shell; bring the same menu so the
        // chips and queues a role cannot use are never offered (the backend
        // answers 403 for them).
        create: (_) => getIt<CapabilitiesBloc>()..add(const LoadRequested()),
        child: const _HrToolsView(),
      ),
    );
  }
}

class _HrToolsView extends StatelessWidget {
  const _HrToolsView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final caps = context.watch<CapabilitiesBloc>().state.data;
    // Attendance queues and request limits need ATTENDANCE_OVERRIDE_ROLES.
    final canAttendance = caps?.approvalsAnyRequest == true;
    // The Wall desk needs an announcer or a moderator; an HR Executive has
    // neither, so the chip used to open a 403 screen.
    final canWall = caps?.wallModerate == true || caps?.wallAnnounce == true;
    final queues = [
      HrQueue.dataRequests,
      if (canAttendance) ...[HrQueue.reports, HrQueue.devices],
    ];
    final desks = <Widget>[
      if (canAttendance)
        ActionChip(
            label: const Text('Request limits'),
            onPressed: () => context.push('/hr/request-limits')),
      if (canAttendance)
        ActionChip(
            label: const Text('WFH allowances'),
            onPressed: () => context.push('/hr/wfh-allowances')),
      // Leave approvers: retired (#43). HR edits the approver mapping in the
      // Scheduler.
      ActionChip(
          label: const Text('Profile changes'),
          onPressed: () => context.push('/hr/change-requests')),
      ActionChip(
          label: const Text('Documents desk'),
          onPressed: () => context.push('/hr/documents')),
      ActionChip(
          label: const Text('Bank read'),
          onPressed: () => context.push('/hr/bank')),
      if (canWall)
        ActionChip(
            label: const Text('Wall desk'),
            onPressed: () => context.push('/wall/moderation')),
    ];
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('HR tools')),
      body: BlocConsumer<HrToolsBloc, HrToolsState>(
        listenWhen: (a, b) =>
            a.actionNonce != b.actionNonce ||
            a.actionFailure != b.actionFailure,
        listener: (context, state) {
          if (state.actionFailure != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  SnackBar(content: Text(state.actionFailure!.message)));
          } else if (state.actionNonce > 0) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(content: Text('Done.')));
          }
        },
        builder: (context, state) {
          final visible = switch (state.queue) {
            HrQueue.dataRequests => state.dataRequests.isNotEmpty,
            HrQueue.reports => state.reports.isNotEmpty,
            HrQueue.devices => state.devices.isNotEmpty,
          };
          final Widget content;
          if (state.status == LoadStatus.initial ||
              (state.status == LoadStatus.loading && !visible)) {
            content = const AppLoading(label: 'Loading the queue…');
          } else if (state.status == LoadStatus.failure && !visible) {
            content = AppError(
              message: state.failure?.message ?? 'Could not load this queue.',
              onRetry: () => context
                  .read<HrToolsBloc>()
                  .add(const HrToolsRefreshed()),
            );
          } else if (state.status == LoadStatus.empty) {
            content = const AppEmpty(message: 'Nothing to review here.');
          } else {
            content = _list(context, state);
          }
          // The kit's `.body` scrolls: the desks, the queues and the rows in
          // one scroll, so a 320 px phone at text x3 never overflows.
          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, 0),
                // The desks as kit chips.
                child: Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.sm,
                  children: desks,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, 0),
                child: TeamSegmentedTabs(
                  labels: [for (final q in queues) _queueLabel(q)],
                  selectedIndex: queues
                      .indexOf(state.queue)
                      .clamp(0, queues.length - 1),
                  onChanged: (i) => context
                      .read<HrToolsBloc>()
                      .add(HrQueueSelected(queues[i])),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(RvmSpacing.s5),
                child: content,
              ),
            ],
          );
        },
      ),
    );
  }

  static String _queueLabel(HrQueue queue) => switch (queue) {
        HrQueue.dataRequests => 'Requests',
        HrQueue.reports => 'Locations',
        HrQueue.devices => 'Phones',
      };

  Widget _list(BuildContext context, HrToolsState state) {
    void refresh() =>
        context.read<HrToolsBloc>().add(const HrToolsRefreshed());
    final rows = switch (state.queue) {
      HrQueue.dataRequests => [
          for (final r in state.dataRequests) _dataRow(context, r),
        ],
      HrQueue.reports => [
          for (final r in state.reports) _reportRow(context, r),
        ],
      HrQueue.devices => [
          for (final d in state.devices) _deviceRow(context, d),
        ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TeamListCard(rows: rows),
        const SizedBox(height: RvmSpacing.md),
        // C01.
        TeamOutlineButton(
          label: 'Refresh',
          icon: Icons.refresh_rounded,
          block: true,
          onPressed: refresh,
        ),
      ],
    );
  }

  Widget _dataRow(BuildContext context, EssDataRequest r) {
    final p = context.palette;
    return TeamListRow(
      icon: Icons.description_outlined,
      title: '${r.kindLabel} · ${r.employee?.fullName ?? 'Unknown'}',
      // The status sits under the words: a pill in the trailing slot at text
      // x3 is too wide for a 320 px row beside the personal-details button.
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.details,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
            if (!r.isOpen) ...[
              const SizedBox(height: RvmSpacing.xs),
              TeamPill(
                label: r.status.toUpperCase(),
                tone: r.status == 'rejected'
                    ? TeamPillTone.danger
                    : TeamPillTone.success,
                dense: true,
              ),
            ],
          ],
        ),
      ),
      onTap: r.isOpen ? () => _resolve(context, r) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // C08: the personal details button.
          IconButton(
            tooltip: 'Personal details',
            onPressed: r.employee == null
                ? null
                : () => _openPersonal(context, r.employee),
            icon: const Icon(Icons.badge_outlined),
          ),
          if (r.isOpen)
            Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
        ],
      ),
    );
  }

  Widget _reportRow(BuildContext context, MockLocationReport r) {
    return TeamListRow(
      icon: Icons.my_location_outlined,
      title: r.employee?.fullName ?? 'Unknown',
      subtitle: [
        if (r.reportedAt != null)
          MaterialLocalizations.of(context)
              .formatMediumDate(r.reportedAt!.toLocal()),
        if (r.latitude != null && r.longitude != null)
          '${r.latitude!.toStringAsFixed(4)}, ${r.longitude!.toStringAsFixed(4)}',
        if (r.branch?.name != null) r.branch!.name,
      ].join(' · '),
      onTap: () => _openPersonal(context, r.employee),
    );
  }

  Widget _deviceRow(BuildContext context, RegisteredPhone d) {
    final p = context.palette;
    return TeamListRow(
      icon: d.isActive
          ? Icons.smartphone
          : Icons.phonelink_erase_outlined,
      title: d.employee?.fullName ?? 'Unknown',
      // The Reset action sits under the words: a text button in the trailing
      // slot at text x3 is too wide for a 320 px row.
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                d.status,
                if (d.branch?.name != null) d.branch!.name,
                if (d.lastSeenAt != null)
                  'seen ${MaterialLocalizations.of(context).formatMediumDate(d.lastSeenAt!.toLocal())}',
              ].join(' · '),
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
            if (d.isActive)
              TeamTextButton(
                label: 'Reset',
                size: TeamButtonSize.sm,
                onPressed: () => _reset(context, d),
              ),
          ],
        ),
      ),
      onTap: () => _openPersonal(context, d.employee),
    );
  }

  void _openPersonal(BuildContext context, EmployeeCard? employee) {
    if (employee == null) return;
    context.push('/hr/employee/${employee.id}/personal',
        extra: employee.fullName);
  }

  Future<void> _resolve(BuildContext context, EssDataRequest r) async {
    final bloc = context.read<HrToolsBloc>();
    final result = await showTeamDialog<({String status, String note})>(
      context: context,
      builder: (_) => _ResolveDataRequestDialog(
        kindLabel: r.kindLabel,
        details: r.details,
      ),
    );
    if (result == null || !context.mounted) return;
    if (result.status == 'rejected' && result.note.length < 3) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content:
                Text('A rejection needs a reason (at least 3 characters).')));
      return;
    }
    bloc.add(HrResolveDataRequestRequested(
        id: r.id, status: result.status, note: result.note));
  }

  Future<void> _reset(BuildContext context, RegisteredPhone d) async {
    final employeeId = d.employee?.id;
    if (employeeId == null) return;
    final bloc = context.read<HrToolsBloc>();
    final result = await showTeamDialog<({bool ok, String reason})>(
      context: context,
      builder: (_) => _ResetPhoneDialog(
          name: d.employee?.fullName ?? 'this employee'),
    );
    if (result == null || result.ok != true || !context.mounted) return;
    if (result.reason.length < 3) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('A reason is required (at least 3 characters).')));
      return;
    }
    bloc.add(HrResetDevicesRequested(
        employeeIds: [employeeId], reason: result.reason));
  }
}

/// The resolve note. Its field lives here, in its own StatefulWidget, so the
/// closing dialog's transition never draws a disposed controller (team_app
/// #156 review of 6dfeda0). It gives back the status and the trimmed note,
/// or nothing on Cancel.
class _ResolveDataRequestDialog extends StatefulWidget {
  const _ResolveDataRequestDialog(
      {required this.kindLabel, required this.details});
  final String kindLabel;
  final String details;

  @override
  State<_ResolveDataRequestDialog> createState() =>
      _ResolveDataRequestDialogState();
}

class _ResolveDataRequestDialogState extends State<_ResolveDataRequestDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _close(String status) => Navigator.pop(
      context, (status: status, note: _note.text.trim()));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.kindLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.details),
          const SizedBox(height: RvmSpacing.md),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Note (required to reject)',
            ),
          ),
        ],
      ),
      actions: [
        OverflowBar(
          alignment: MainAxisAlignment.end,
          overflowAlignment: OverflowBarAlignment.end,
          spacing: RvmSpacing.sm,
          overflowSpacing: RvmSpacing.sm,
          children: [
            TeamTextButton(
              label: 'Cancel',
              size: TeamButtonSize.md,
              onPressed: () => Navigator.pop(context),
            ),
            TeamDangerOutlineButton(
              label: 'Reject',
              size: TeamButtonSize.md,
              onPressed: () => _close('rejected'),
            ),
            TeamDarkButton(
              label: 'Mark done',
              size: TeamButtonSize.md,
              onPressed: () => _close('done'),
            ),
          ],
        ),
      ],
    );
  }
}

/// The phone reset's reason. Its field lives here, in its own StatefulWidget,
/// so the closing dialog's transition never draws a disposed controller
/// (team_app #156 review of 6dfeda0). It gives back whether it was confirmed
/// and the trimmed reason, or nothing on Cancel.
class _ResetPhoneDialog extends StatefulWidget {
  const _ResetPhoneDialog({required this.name});
  final String name;

  @override
  State<_ResetPhoneDialog> createState() => _ResetPhoneDialogState();
}

class _ResetPhoneDialogState extends State<_ResetPhoneDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset this phone'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reset the registered phone of ${widget.name}?'),
          const SizedBox(height: RvmSpacing.md),
          TextField(
            controller: _reason,
            decoration: const InputDecoration(hintText: 'Reason'),
          ),
        ],
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Reset',
          destructive: true,
          onConfirm: () => Navigator.pop(
              context, (ok: true, reason: _reason.text.trim())),
        ),
      ],
    );
  }
}
