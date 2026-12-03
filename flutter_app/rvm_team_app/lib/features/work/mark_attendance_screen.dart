import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/ess_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import 'bloc/mark_attendance_bloc.dart';
import 'faculty_shared.dart';

String _batchTitle(String? name) {
  final trimmed = name?.trim() ?? '';
  if (trimmed.isEmpty) return 'Attendance';
  return trimmed.replaceAll('_', ' ');
}

Future<void> _pullToRefresh(BuildContext context) async {
  final done = Completer<String?>();
  context.read<MarkAttendanceBloc>().add(MarkRosterRefreshed(done: done));
  final error = await done.future;
  if (error == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(error)));
}

enum _Filter { all, absent, hold, online }

class MarkAttendanceScreen extends StatelessWidget {
  const MarkAttendanceScreen(
      {super.key,
      required this.batchId,
      this.batchName,
      this.date,
      this.clock});
  final String batchId;
  final String? batchName;
  final DateTime? date;

  /// The device clock unless a test passes one (keeps the goldens stable
  /// across days).
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final day = date ?? (clock ?? DateTime.now)();
    return BlocProvider(
      create: (_) => getIt<MarkAttendanceBloc>(param1: batchId, param2: day)
        ..add(const MarkRosterRequested()),
      child: _MarkView(
          batchId: batchId,
          batchName: batchName,
          date: day,
          clock: clock ?? DateTime.now),
    );
  }
}

class _MarkView extends StatefulWidget {
  const _MarkView(
      {required this.batchId,
      required this.batchName,
      required this.date,
      required this.clock});
  final String batchId;
  final String? batchName;
  final DateTime date;
  final DateTime Function() clock;

  @override
  State<_MarkView> createState() => _MarkViewState();
}

class _MarkViewState extends State<_MarkView> {
  _Filter _filter = _Filter.all;
  int _onlineCount = 0;
  bool _hybrid = false;

  bool get _isPast => facultyDayOnly(widget.date).isBefore(
      facultyDayOnly(widget.clock()));

  @override
  void initState() {
    super.initState();
    _loadOnline();
  }

  Future<void> _loadOnline() async {
    final repo = stage2RepositoryOrNull();
    if (repo == null) return;
    try {
      final classes = await repo.onlineClassesForBatch(widget.batchId);
      if (classes.isEmpty || !mounted) return;
      final today = facultyIso(widget.clock());
      OnlineClass? picked;
      for (final c in classes) {
        if (c.classDate == facultyIso(widget.date) || c.classDate == today) {
          picked = c;
          break;
        }
      }
      picked ??= classes.first;
      final prefill = await repo.onlineAttendance(picked.id);
      if (!mounted) return;
      setState(() {
        _hybrid = true;
        _onlineCount = prefill.students.length;
      });
    } catch (_) {
      // No Meet data for this batch.
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<MarkAttendanceBloc, MarkAttendanceState>(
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
        builder: (context) => BlocBuilder<MarkAttendanceBloc, MarkAttendanceState>(
        builder: (context, state) {
          return TeamScaffold(
            header: TeamPageHeader(
              title: 'Attendance',
              subtitle: Text(
                  '${_batchTitle(widget.batchName)} · ${facultyShortDate(widget.date)}'),
              actions: [
                if (state.canEdit)
                  TeamHeaderAction(
                    icon: Icons.done_all,
                    tooltip: 'All present',
                    onPressed: () => context
                        .read<MarkAttendanceBloc>()
                        .add(const MarkAllPresent()),
                  ),
                if (_hybrid)
                  TeamHeaderAction(
                    icon: Icons.video_camera_front_outlined,
                    tooltip: 'Read Meet list again',
                    onPressed: () async {
                      await context.push(
                          '/work/batch/${widget.batchId}/online-attendance'
                          '${widget.batchName == null ? '' : '?name=${Uri.encodeQueryComponent(widget.batchName!)}'}');
                      await _loadOnline();
                    },
                  ),
              ],
            ),
            body: _body(context, state),
          );
        },
      ),
      ),
    );
  }

  Widget _body(BuildContext context, MarkAttendanceState state) {
    final p = context.palette;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && state.students.isEmpty)) {
      return const AppLoading(label: 'Loading roster');
    }
    if (state.status == LoadStatus.failure && state.students.isEmpty) {
      return AppError(
        message: state.error ?? 'Could not load the roster.',
        onRetry: () =>
            context.read<MarkAttendanceBloc>().add(const MarkRosterRequested()),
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
    final present =
        state.students.where((s) => state.present[s.id] == true).length;
    final hold = state.students.where((s) => s.feeHold).length;
    final absent = state.students.length - present - hold;
    final rows = state.students.where((s) {
      final isPresent = state.present[s.id] == true;
      return switch (_filter) {
        _Filter.all => true,
        _Filter.absent => !s.feeHold && !isPresent && state.marked.contains(s.id),
        _Filter.hold => s.feeHold,
        _Filter.online => _hybrid,
      };
    }).toList();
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
                if (_isPast)
                  const TeamNotice(
                    icon: Icons.lock_outline_rounded,
                    tone: TeamPillTone.info,
                    title: 'Closed',
                    text:
                        'Attendance for a past day cannot be changed here. A student who thinks it is wrong raises a correction from his app; it comes to your Tickets.',
                  )
                else if (!state.canEdit && state.alreadyMarked)
                  const TeamNotice(
                    icon: Icons.lock_outline_rounded,
                    tone: TeamPillTone.info,
                    title: 'Saved',
                    text:
                        'You can change it until 23:59 today. After that only the Admin Manager can correct it.',
                  )
                else if (_hybrid)
                  TeamNotice(
                    icon: Icons.video_camera_front_outlined,
                    tone: TeamPillTone.info,
                    text:
                        '$_onlineCount online students are filled from Meet. Under 30 minutes in the call counts as absent. Check and correct.',
                  ),
                if (_isPast || !state.canEdit) const SizedBox(height: RvmSpacing.s3),
                Row(
                  children: [
                    Expanded(
                        child: FacultyStatTile(
                            value: '$present', label: 'Present')),
                    Expanded(
                        child: FacultyStatTile(
                            value: '$absent', label: 'Absent')),
                    Expanded(
                        child: FacultyStatTile(
                            value: '$hold',
                            label: 'Fee hold',
                            danger: hold > 0)),
                  ],
                ),
                const SizedBox(height: RvmSpacing.xs),
                Text('$present of ${state.students.length} present',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
                const SizedBox(height: RvmSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip('All ${state.students.length}', _Filter.all),
                      if (_hybrid)
                        _filterChip('Online $_onlineCount', _Filter.online),
                      _filterChip('Absent $absent', _Filter.absent),
                      _filterChip('Fee hold $hold', _Filter.hold),
                    ],
                  ),
                ),
                const SizedBox(height: RvmSpacing.sm),
                for (final s in rows) ...[
                  _StudentRow(
                    student: s,
                    state: state,
                    onToggle: () => context
                        .read<MarkAttendanceBloc>()
                        .add(MarkToggled(s.id)),
                    onHold: () => _explainHold(context, s),
                    onReason: (reason) => context
                        .read<MarkAttendanceBloc>()
                        .add(MarkReasonSelected(s.id, reason)),
                  ),
                  const SizedBox(height: RvmSpacing.xs),
                ],
                if (rows.length < state.students.length)
                  Padding(
                    padding: const EdgeInsets.only(top: RvmSpacing.xs),
                    child: Text(
                      '${state.students.length - rows.length} more students under another filter.',
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                  ),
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
            color: p.bg,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: _isPast
              ? TeamOutlineButton(
                  label: 'Open tickets',
                  icon: Icons.confirmation_number_outlined,
                  block: true,
                  onPressed: () => context.push('/work/tickets'),
                )
              : TeamFadeButton(
                  label: 'Save attendance',
                  icon: Icons.save_outlined,
                  block: true,
                  busy: state.writeStatus == WriteStatus.submitting,
                  onPressed: state.canEdit &&
                          state.allMarked &&
                          state.writeStatus != WriteStatus.submitting
                      ? () => context
                          .read<MarkAttendanceBloc>()
                          .add(const MarkSubmitted())
                      : null,
                ),
        ),
      ],
    );
  }

  Widget _filterChip(String label, _Filter value) {
    final p = context.palette;
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: RvmSpacing.sm),
      child: InkWell(
        onTap: () => setState(() => _filter = value),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? p.inverse : p.bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? p.inverse : p.border),
          ),
          child: Text(
            label,
            style: RvmType.caption.copyWith(
              color: selected ? p.onInverse : p.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _explainHold(
      BuildContext context, ClassRosterStudent student) async {
    await showTeamDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('${student.fullName ?? 'This student'} is on fee hold'),
        content: const Text(
            'An instalment is more than 2 days overdue, so he cannot be marked present. '
            'The hold lifts by itself when the payment lands. You do not see the amount. '
            'Send him to the front desk if he is in class.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}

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

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.state,
    required this.onToggle,
    required this.onHold,
    required this.onReason,
  });
  final ClassRosterStudent student;
  final MarkAttendanceState state;
  final VoidCallback onToggle;
  final VoidCallback onHold;
  final ValueChanged<String?> onReason;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final present = state.present[student.id] == true;
    final reason = state.reasons[student.id];
    final canEdit = state.canEdit;
    final name = student.fullName ?? 'Student';
    return TeamCard(
      onTap: canEdit && !student.feeHold ? onToggle : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FacultyAvatar(name: name),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: RvmType.body.copyWith(
                            fontWeight: FontWeight.w700, color: p.text)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if ((student.admissionNumber ?? '').isNotEmpty)
                          student.admissionNumber!,
                        if (student.feeHold) 'fee hold',
                        if (!student.feeHold && present) 'present',
                        if (!student.feeHold && !present && state.marked.contains(student.id))
                          'absent',
                      ].join(' · '),
                      style: RvmType.bodySm.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              if (student.feeHold)
                InkWell(
                  onTap: onHold,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: p.dangerTint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_outline_rounded,
                            size: 13, color: p.danger),
                        const SizedBox(width: 4),
                        Text('Hold',
                            style: RvmType.caption
                                .copyWith(color: p.danger, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                )
              else
                FacultyPAToggle(
                  present: present,
                  enabled: canEdit,
                  onPresent: present ? () {} : onToggle,
                  onAbsent: present ? onToggle : () {},
                ),
            ],
          ),
          if (!present &&
              !student.feeHold &&
              state.marked.contains(student.id)) ...[
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                for (final label in const [
                  'Informed',
                  'Not informed',
                  'Late',
                ])
                  InkWell(
                    onTap: canEdit
                        ? () => onReason(reason == label ? null : label)
                        : null,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: reason == label ? p.inverse : p.bg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                            color: reason == label ? p.inverse : p.border),
                      ),
                      child: Text(
                        label,
                        style: RvmType.caption.copyWith(
                          color:
                              reason == label ? p.onInverse : p.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
