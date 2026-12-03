import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

enum _HealthFilter { all, under75, streak, low }

TeamPillTone attendanceHealthTone(double? pct) {
  if (pct == null) return TeamPillTone.neutral;
  if (pct >= 80) return TeamPillTone.success;
  if (pct >= 65) return TeamPillTone.warning;
  return TeamPillTone.danger;
}

String _filterKey(_HealthFilter filter) => switch (filter) {
      _HealthFilter.all => 'all',
      _HealthFilter.under75 => 'under_75',
      _HealthFilter.streak => 'streak',
      _HealthFilter.low => 'low_score',
    };

class FacultyIndicatorsScreen extends StatefulWidget {
  const FacultyIndicatorsScreen({super.key});

  @override
  State<FacultyIndicatorsScreen> createState() =>
      _FacultyIndicatorsScreenState();
}

class _FacultyIndicatorsScreenState extends State<FacultyIndicatorsScreen> {
  bool _loading = true;
  bool _busy = false;
  Failure? _failure;
  FacultyHealthReply? _reply;
  _HealthFilter _filter = _HealthFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final reply = await facultyRepository()
          .studentsHealth(filter: _filterKey(_filter));
      if (!mounted) return;
      setState(() {
        _reply = reply;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  Future<void> _select(_HealthFilter filter) async {
    setState(() => _filter = filter);
    await _load();
  }

  Future<void> _flag(FacultyHealthStudent student) async {
    final reason = student.reasons.contains('under_75')
        ? 'under_75'
        : student.reasons.contains('absent_streak')
            ? 'absent_streak'
            : student.reasons.contains('low_score')
                ? 'low_score'
                : 'manual';
    final note = TextEditingController();
    final send = await showTeamDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Flag ${student.name ?? 'this student'}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The Admin Manager is told now. The reason is '
              '${reason.replaceAll('_', ' ')}.',
              style: RvmType.bodySm,
            ),
            const SizedBox(height: RvmSpacing.sm),
            TeamField(
              label: 'Note (optional)',
              child: TextField(
                controller: note,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'What should the AM know?'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Flag to AM'),
          ),
        ],
      ),
    );
    if (send != true) return;
    setState(() => _busy = true);
    try {
      final reply = await facultyRepository().flagStudent(
        student.id,
        reason: reason,
        note: note.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(reply.amTold
                ? 'Flagged. The Admin Manager has been told.'
                : 'Flagged. The Admin Manager list has it.')));
      await _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'Student health',
        subtitle: const Text('Students to watch'),
        actions: [
          TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _busy ? null : _load,
          ),
        ],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading student health');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final reply = _reply!;
    final students = reply.students;
    final thresholds = reply.thresholds;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Row(
            children: [
              Expanded(
                child: FacultyStatTile(
                    value: '${reply.counts['under_75'] ?? 0}',
                    label: 'Under ${thresholds.attendanceUnderPct}%',
                    danger: (reply.counts['under_75'] ?? 0) > 0),
              ),
              Expanded(
                child: FacultyStatTile(
                    value: '${reply.counts['streak'] ?? 0}',
                    label: 'Streak ${thresholds.absentStreak}+'),
              ),
              Expanded(
                child: FacultyStatTile(
                    value: '${reply.counts['low_score'] ?? 0}',
                    label: 'Low score',
                    danger: (reply.counts['low_score'] ?? 0) > 0),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              _chip(context, 'All', _HealthFilter.all, reply.counts['all']),
              _chip(context, 'Under 75', _HealthFilter.under75,
                  reply.counts['under_75']),
              _chip(context, 'Streak', _HealthFilter.streak,
                  reply.counts['streak']),
              _chip(context, 'Low score', _HealthFilter.low,
                  reply.counts['low_score']),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          if (students.isEmpty)
            const AppEmpty(
              message:
                  'No student matches this filter.\nEveryone is on track.',
              icon: Icons.verified_outlined,
            )
          else
            for (final student in students) ...[
              _HealthCard(
                student: student,
                busy: _busy,
                onFlag: () => _flag(student),
              ),
              const SizedBox(height: RvmSpacing.xs),
            ],
          const SizedBox(height: RvmSpacing.md),
          Text(
            'Under ${thresholds.attendanceUnderPct}% is present rows over marked rows. '
            'A streak is ${thresholds.absentStreak} classes missed in a row. '
            'Low score is below ${thresholds.lowScorePct}%.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, _HealthFilter value,
      int? count) {
    final p = context.palette;
    final on = _filter == value;
    return InkWell(
      onTap: () => _select(value),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: on ? p.inverse : p.bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: on ? p.inverse : p.border),
        ),
        child: Text(
          count == null ? label : '$label $count',
          style: RvmType.caption.copyWith(
            color: on ? p.onInverse : p.text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({
    required this.student,
    required this.busy,
    required this.onFlag,
  });
  final FacultyHealthStudent student;
  final bool busy;
  final VoidCallback onFlag;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = student.name ?? 'Student';
    return TeamCard(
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
                        if (student.batchNames.isNotEmpty)
                          student.batchNames.join(', '),
                      ].join(' · '),
                      style: RvmType.bodySm.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              if (student.amTold)
                const TeamPill(
                    label: 'AM told',
                    tone: TeamPillTone.success,
                    dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (student.attendancePct != null)
                TeamPill(
                  label: '${student.attendancePct!.round()}% attendance',
                  tone: attendanceHealthTone(student.attendancePct),
                  dense: true,
                ),
              if (student.absentStreak > 0)
                TeamPill(
                    label: '${student.absentStreak} absent in a row',
                    tone: TeamPillTone.warning,
                    dense: true),
              if (student.lowScorePct != null)
                TeamPill(
                    label: 'Low ${student.lowScorePct!.round()}%',
                    tone: TeamPillTone.danger,
                    dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              if (!student.amTold)
                TeamOutlineButton(
                  label: 'Flag to AM',
                  icon: Icons.flag_outlined,
                  size: TeamButtonSize.sm,
                  onPressed: busy ? null : onFlag,
                )
              else
                Text(
                  'Already flagged',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
