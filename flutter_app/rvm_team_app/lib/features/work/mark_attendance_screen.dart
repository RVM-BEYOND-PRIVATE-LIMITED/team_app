import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app_feedback.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'bloc/absent_remark_bloc.dart';
import 'bloc/mark_attendance_bloc.dart';

String _batchTitle(String? name) {
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty) return 'Mark attendance';
  return trimmed.replaceAll('_', ' ');
}

/// Pull-to-refresh: re-reads the roster in place and waits for the reply. If
/// it cannot be read, the list stays and the reason is shown.
Future<void> _pullToRefresh(BuildContext context) async {
  final done = Completer<String?>();
  context.read<MarkAttendanceBloc>().add(MarkRosterRefreshed(done: done));
  final error = await done.future;
  if (error == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(error)));
}

/// Mark one batch's student attendance for today through the ESS
/// (`GET /me/batches/{id}/roster`, `POST /me/batches/{id}/attendance`, H1).
class MarkAttendanceScreen extends StatelessWidget {
  const MarkAttendanceScreen(
      {super.key, required this.batchId, this.batchName});
  final String batchId;
  final String? batchName;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return BlocProvider(
      create: (_) => getIt<MarkAttendanceBloc>(param1: batchId, param2: today)
        ..add(const MarkRosterRequested()),
      child: BlocListener<MarkAttendanceBloc, MarkAttendanceState>(
        listenWhen: (a, b) => a.writeStatus != b.writeStatus,
        listener: (context, state) {
          if (state.writeStatus == WriteStatus.success) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  const SnackBar(content: Text('Attendance saved.')));
          } else if (state.writeStatus == WriteStatus.failure &&
              state.error != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.error!)));
          }
        },
        child: _RefreshOnReturn(
          builder: (context) => TeamScaffold(
            title: _batchTitle(batchName),
            actions: [
              TeamHeaderAction(
                icon: Icons.video_camera_front_outlined,
                tooltip: 'Online attendance',
                onPressed: () => context.push(
                    '/work/batch/$batchId/online-attendance'
                    '${batchName == null ? '' : '?name=${Uri.encodeQueryComponent(batchName!)}'}'),
              ),
              BlocBuilder<MarkAttendanceBloc, MarkAttendanceState>(
                buildWhen: (a, b) => a.canEdit != b.canEdit,
                builder: (context, state) => TeamHeaderAction(
                  icon: Icons.done_all,
                  tooltip: 'All present',
                  // A header action keeps no disabled colour of its own: shown
                  // locked, it is drawn in the shell-muted role.
                  onPressed: state.canEdit
                      ? () => context
                          .read<MarkAttendanceBloc>()
                          .add(const MarkAllPresent())
                      : null,
                ),
              ),
            ],
            body: BlocBuilder<MarkAttendanceBloc, MarkAttendanceState>(
              builder: (context, state) {
                if (state.status == LoadStatus.initial ||
                    (state.status == LoadStatus.loading &&
                        state.students.isEmpty)) {
                  return const AppLoading(label: 'Loading roster');
                }
                if (state.status == LoadStatus.failure &&
                    state.students.isEmpty) {
                  return AppError(
                    message: state.error ?? 'Could not load the roster.',
                    onRetry: () => context
                        .read<MarkAttendanceBloc>()
                        .add(const MarkRosterRequested()),
                  );
                }
                if (state.students.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => _pullToRefresh(context),
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: const AppEmpty(
                              message: 'No students are linked to this batch.',
                              icon: Icons.people_outline),
                        ),
                      ),
                    ),
                  );
                }
                return _Roster(state: state);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// A [Builder] that also re-reads the roster each time the app comes back into
/// view after it was hidden (another app, the home screen or the lock screen
/// was in front), so what changed while the faculty was away (a day saved from
/// the web, a student who joined) shows without leaving the screen. The bloc
/// keeps the marks not saved yet (#57 item 4).
///
/// It listens for `onShow`, not `onResume`: a focus change while the app stays
/// in view (the notification shade, a system dialog, split screen) is reported
/// as inactive and then resumed, and must not cost a read each time.
/// Pull-to-refresh covers those cases.
class _RefreshOnReturn extends StatefulWidget {
  const _RefreshOnReturn({required this.builder});
  final WidgetBuilder builder;

  @override
  State<_RefreshOnReturn> createState() => _RefreshOnReturnState();
}

class _RefreshOnReturnState extends State<_RefreshOnReturn> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: _refresh);
  }

  void _refresh() {
    if (!mounted) return;
    context.read<MarkAttendanceBloc>().add(const MarkRosterRefreshed());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _Roster extends StatelessWidget {
  const _Roster({required this.state});
  final MarkAttendanceState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _pullToRefresh(context),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                  RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, RvmSpacing.s3),
              children: [
                if (!state.canEdit) ...[
                  const TeamNotice(
                    icon: Icons.lock_outline_rounded,
                    tone: TeamPillTone.info,
                    text:
                        'This day is already marked. The marks are locked; an absent student’s reason can still be updated.',
                  ),
                  const SizedBox(height: RvmSpacing.s3),
                ],
                Text(
                    '${state.presentCount} of ${state.students.length} present',
                    style: RvmType.body.copyWith(color: p.text)),
                const SizedBox(height: RvmSpacing.xs),
                for (final s in state.students) ...[
                  Builder(builder: (context) {
                    final present = state.present[s.id] ?? false;
                    final canRemark = s.isAbsent;
                    return TeamCard(
                      tight: true,
                      child: CheckboxListTile(
                        value: present,
                        // A fee hold disables Present, never Absent (#57 item 1).
                        onChanged: state.canEdit && (!s.feeHold || present)
                            ? (_) => context
                                .read<MarkAttendanceBloc>()
                                .add(MarkToggled(s.id))
                            : null,
                        contentPadding: EdgeInsets.zero,
                        title: Wrap(
                          spacing: RvmSpacing.sm,
                          runSpacing: RvmSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(s.fullName ?? 'Student',
                                style: RvmType.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: p.text)),
                            if (s.feeHold)
                              TeamPill(
                                  label: 'Fee hold',
                                  tone: TeamPillTone.warning,
                                  dense: true),
                          ],
                        ),
                        subtitle: Text(
                            [
                              if (s.admissionNumber != null) s.admissionNumber!,
                              if (s.feeHold)
                                'Present is off until the fee is paid',
                              if (s.isAbsent &&
                                  (s.absentReason?.isNotEmpty ?? false))
                                'reason: ${s.absentReason}',
                            ].join(' · '),
                            style: RvmType.bodySm.copyWith(color: p.textMuted)),
                        controlAffinity: ListTileControlAffinity.leading,
                        secondary: canRemark
                            ? IconButton(
                                tooltip: 'Absent reason',
                                icon: const Icon(Icons.edit_note_outlined),
                                onPressed: () => _openRemark(context, s),
                              )
                            : null,
                      ),
                    );
                  }),
                  const SizedBox(height: RvmSpacing.sm),
                ],
              ],
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
              RvmSpacing.s5,
              RvmSpacing.sm,
              RvmSpacing.s5,
              RvmSpacing.md + MediaQuery.of(context).padding.bottom),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: TeamFadeButton(
            label: 'Save attendance',
            icon: Icons.save_outlined,
            block: true,
            busy: state.writeStatus == WriteStatus.submitting,
            onPressed:
                state.canEdit && state.writeStatus != WriteStatus.submitting
                    ? () => context
                        .read<MarkAttendanceBloc>()
                        .add(const MarkSubmitted())
                    : null,
          ),
        ),
      ],
    );
  }

  Future<void> _openRemark(BuildContext context, ClassRosterStudent s) async {
    final bloc = context.read<MarkAttendanceBloc>();
    final saved = await showTeamSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => BlocProvider(
        create: (_) => getIt<AbsentRemarkBloc>(),
        child: _RemarkSheet(
          batchId: bloc.batchId,
          date: bloc.dateIso,
          student: s,
        ),
      ),
    );
    if (saved == true && context.mounted) {
      bloc.add(const MarkRosterRequested());
    }
  }
}

/// The mandatory absent reason for one student
/// (`PATCH /api/ess/me/batches/{id}/attendance/{date}/remarks`).
class _RemarkSheet extends StatefulWidget {
  const _RemarkSheet({
    required this.batchId,
    required this.date,
    required this.student,
  });

  final String batchId;
  final String date;
  final ClassRosterStudent student;

  @override
  State<_RemarkSheet> createState() => _RemarkSheetState();
}

class _RemarkSheetState extends State<_RemarkSheet> {
  final _reason = TextEditingController();
  final _followUp = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    _followUp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AbsentRemarkBloc, AbsentRemarkState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == WriteStatus.success) {
          showAppMessage('Absent reason saved.');
          Navigator.of(context).pop(true);
        } else if (state.status == WriteStatus.failure && state.error != null) {
          showAppMessage(state.error!);
        }
      },
      builder: (context, state) {
        final busy = state.status == WriteStatus.submitting;
        return Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Absent reason',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(widget.student.fullName ?? 'Student',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: RvmSpacing.md),
              TextField(
                controller: _reason,
                maxLength: 500,
                decoration:
                    const InputDecoration(labelText: 'Reason for absence'),
              ),
              const SizedBox(height: RvmSpacing.sm),
              TextField(
                controller: _followUp,
                maxLength: 1000,
                decoration: const InputDecoration(
                    labelText: 'Follow-up comment (optional)'),
              ),
              const SizedBox(height: RvmSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () {
                          final reason = _reason.text.trim();
                          if (reason.length < 3) {
                            showAppMessage(
                                'Enter a reason of at least 3 characters.');
                            return;
                          }
                          context.read<AbsentRemarkBloc>().add(
                                AbsentRemarkSubmitted(
                                  batchId: widget.batchId,
                                  date: widget.date,
                                  studentId: widget.student.id,
                                  reason: reason,
                                  followUp: _followUp.text.trim().isEmpty
                                      ? null
                                      : _followUp.text.trim(),
                                ),
                              );
                        },
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_outlined),
                  label: const Text('Save reason'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
