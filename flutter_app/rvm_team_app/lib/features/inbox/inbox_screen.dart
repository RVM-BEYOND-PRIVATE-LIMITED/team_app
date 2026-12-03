import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:domain/domain.dart';

import '../../app_feedback.dart';
import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/task_action_bloc.dart';
import 'faculty_attendance_inbox.dart';

/// The Inbox tab: priority tasks set for the signed-in person (a teaching
/// role gets [FacultyAttendanceInbox] instead).
///
/// rvm-ds@1 template pass (team_app #156, plan step 21; kit team.inbox):
/// the tab's collapsing shell header with the logo and Refresh (C07, C08),
/// then the white work area: the summary as a kit row (outstanding, unread
/// and the new / all-read pill) and the tasks as rows in one card (C10: the
/// title, crossed out when done, where and who set it, Overdue or the
/// priority as a pill), each opening its sheet. The loading blocks, the
/// error with Retry (C09) and the empty state are the kit's. No fade: the
/// tab has no single main action. A pull waits for the answer.
class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final role =
        context.watch<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown;
    if (TeamPermissions.forRole(role).canSeeFacultyWork) {
      return const FacultyAttendanceInbox();
    }
    return BlocProvider(
      create: (_) => getIt<InboxBloc>()..add(const LoadRequested()),
      child: Scaffold(
        backgroundColor: p.bg,
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            TeamCollapsingHeader(
              contentHeight: 124,
              title: 'Inbox',
              actions: [
                Builder(
                  builder: (context) => TeamHeaderAction(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Refresh',
                    onPressed: () =>
                        context.read<InboxBloc>().add(const LoadRefreshed()),
                  ),
                ),
              ],
              expanded: TeamPageHeader(
                title: 'Inbox',
                eyebrow: 'Priority tasks',
                subtitle: const TeamFitText('Priority tasks assigned to you'),
                actions: [
                  const TeamBrandMark(),
                  Builder(
                    builder: (context) => TeamHeaderAction(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Refresh',
                      onPressed: () =>
                          context.read<InboxBloc>().add(const LoadRefreshed()),
                    ),
                  ),
                ],
              ),
            ),
          ],
          body: BlocBuilder<InboxBloc, LoadState<PriorityInbox>>(
            builder: (context, state) {
              final inbox = state.data;
              if (state.status == LoadStatus.initial ||
                  (state.status == LoadStatus.loading && inbox == null)) {
                return const AppLoading(label: 'Loading your tasks');
              }
              if (state.status == LoadStatus.failure && inbox == null) {
                return AppError(
                    message:
                        state.failure?.message ?? 'Could not load your inbox.',
                    onRetry: () =>
                        context.read<InboxBloc>().add(const LoadRefreshed()));
              }
              if (inbox == null) {
                return const AppEmpty(
                    message:
                        'Nothing has landed on you yet. Priority tasks set by the CEO, HoO or super admin appear here.',
                    icon: Icons.inbox_outlined);
              }
              return _Inbox(inbox: inbox);
            },
          ),
        ),
      ),
    );
  }
}

class _Inbox extends StatelessWidget {
  const _Inbox({required this.inbox});
  final PriorityInbox inbox;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<InboxBloc>();
    return RefreshIndicator(
      onRefresh: () => teamRefresh(bloc,
          reload: () => bloc.add(const LoadRefreshed()),
          answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // `.body{padding:var(--space-5);gap:var(--space-4)}`.
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamListCard(rows: [
            TeamListRow(
              icon: Icons.flag_outlined,
              title: '${inbox.outstanding} outstanding',
              subtitleWidget: _Lines(
                line: '${inbox.unread} unread · assigned to you',
                pills: [
                  inbox.unread > 0
                      // Something needs the person: the highlight tint.
                      ? TeamPill(
                          label: '${inbox.unread} new',
                          tone: TeamPillTone.orange)
                      : const TeamPill(
                          label: 'All read', tone: TeamPillTone.success),
                ],
              ),
            ),
          ]),
          const SizedBox(height: RvmSpacing.md),
          if (inbox.tasks.isEmpty)
            const AppEmpty(message: 'No tasks right now.')
          else
            TeamListCard(rows: [
              for (final t in inbox.tasks) _TaskRow(task: t),
            ]),
        ],
      ),
    );
  }
}

/// A row's second line and its pills under it (the pills sit under the
/// words, not at the row's end, so at large text on a 320 px phone the
/// title keeps the row's width and nothing overflows).
class _Lines extends StatelessWidget {
  const _Lines({this.line, required this.pills});
  final String? line;
  final List<Widget> pills;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line != null && line!.isNotEmpty)
          TeamFitText(line!,
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
        if (pills.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: pills,
          ),
        ],
      ],
    );
  }
}

/// One priority task (team.inbox C10), a kit row: the icon box (the flag,
/// or the check on the yellow tint when done), the title (crossed out when
/// done), where and who set it, then Overdue (crimson) or the priority
/// (urgent crimson, high the orange tint, others grey) as a pill. It opens
/// the task's sheet.
class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});
  final PriorityTask task;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = task.isDone;
    final tone = switch (task.priority) {
      'urgent' => TeamPillTone.danger,
      'high' => TeamPillTone.orange,
      _ => TeamPillTone.neutral,
    };
    return TeamListRow(
      leading: TeamIconBadge(
        icon: done ? Icons.check_rounded : Icons.flag_outlined,
        background: done ? p.accentTint : null,
      ),
      title: task.title,
      titleStyle:
          done ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
      subtitleWidget: _Lines(
        line: [
          if (task.locationName != null) task.locationName!,
          if (task.assignedByName != null) 'by ${task.assignedByName}',
        ].join(' · '),
        pills: [
          if (task.overdue)
            const TeamPill(label: 'Overdue', tone: TeamPillTone.danger)
          else
            TeamPill(label: task.priority.toUpperCase(), tone: tone),
        ],
      ),
      onTap: () => _open(context),
    );
  }

  void _open(BuildContext context) {
    // The sheet opens on its own route, where the page's InboxBloc is not an
    // ancestor — capture the refresh up front instead of reading the bloc
    // from inside the sheet.
    void refresh() => context.read<InboxBloc>().add(const LoadRefreshed());
    showTeamSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => BlocProvider(
        create: (_) => getIt<TaskActionBloc>(),
        child: _TaskSheet(task: task, onDone: refresh),
      ),
    );
  }
}

/// A task's sheet (no kit drawing: the kit's parts, "needs design"): the
/// title as the sheet's h3, where, who and when in the muted caption, the
/// notes and the progress note, then "Mark seen" (outline) and "Mark done"
/// / "Reopen" (the dark pill) side by side as the kit pairs buttons, and
/// "Mark in progress" as a text button. It scrolls when it does not fit
/// (a small phone, large text, the keyboard up).
class _TaskSheet extends StatelessWidget {
  const _TaskSheet({required this.task, required this.onDone});
  final PriorityTask task;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<TaskActionBloc, TaskActionState>(
      listener: (context, state) {
        if (state.status == WriteStatus.success) {
          onDone();
          showAppMessage('Task updated.');
          Navigator.of(context).pop();
        } else if (state.status == WriteStatus.failure && state.error != null) {
          showAppMessage(state.error!);
        }
      },
      builder: (context, state) {
        final busy = state.status == WriteStatus.submitting;
        final meta = [
          if (task.locationName != null) task.locationName!,
          if (task.assignedByName != null) 'Set by ${task.assignedByName}',
          if (task.taskDate != null) task.taskDate!,
        ].join(' · ');
        final seen = task.read ? 'Seen' : 'Mark seen';
        final status = task.isDone ? 'Reopen' : 'Mark done';
        final statusIcon = task.isDone ? Icons.replay : Icons.check;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(RvmSpacing.s5, 0, RvmSpacing.s5,
                RvmSpacing.s5 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TeamSheetHeader(title: task.title),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: RvmSpacing.xs),
                  Text(meta,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
                if (task.notes != null && task.notes!.isNotEmpty) ...[
                  const SizedBox(height: RvmSpacing.md),
                  Text(task.notes!,
                      style: RvmType.body.copyWith(color: p.text)),
                ],
                if (task.progressNote != null &&
                    task.progressNote!.isNotEmpty) ...[
                  const SizedBox(height: RvmSpacing.sm),
                  Text('Progress: ${task.progressNote}',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
                if (priorityTaskAppRoute(task) case final route?) ...[
                  const SizedBox(height: RvmSpacing.md),
                  TeamOutlineButton(
                    label: task.linkLabel ?? 'Open the linked record',
                    icon: Icons.open_in_new,
                    block: true,
                    onPressed: () => context.push(route),
                  ),
                ],
                const SizedBox(height: RvmSpacing.lg),
                TeamButtonPair(
                  labels: [
                    (label: seen, icon: Icons.done_all),
                    (label: status, icon: statusIcon),
                  ],
                  builder: (paired) => [
                    TeamOutlineButton(
                      label: seen,
                      icon: Icons.done_all,
                      block: true,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: busy ? null : () => _ack(context),
                    ),
                    TeamDarkButton(
                      label: status,
                      icon: statusIcon,
                      block: true,
                      horizontalPadding:
                          paired ? teamButtonPairedPadding : null,
                      onPressed: busy
                          ? null
                          : () => _setStatus(
                              context, task.isDone ? 'open' : 'done'),
                    ),
                  ],
                ),
                if (!task.isDone) ...[
                  const SizedBox(height: RvmSpacing.sm),
                  Center(
                    child: TeamTextButton(
                      label: 'Mark in progress',
                      onPressed: busy
                          ? null
                          : () => _setStatus(context, 'in_progress'),
                    ),
                  ),
                ],
                if (busy)
                  const Padding(
                      padding: EdgeInsets.only(top: RvmSpacing.sm),
                      child: LinearProgressIndicator()),
              ],
            ),
          ),
        );
      },
    );
  }

  void _ack(BuildContext context) =>
      context.read<TaskActionBloc>().add(TaskAcknowledged(task.id));
  void _setStatus(BuildContext context, String status) => context
      .read<TaskActionBloc>()
      .add(TaskStatusChanged(id: task.id, status: status));
}
