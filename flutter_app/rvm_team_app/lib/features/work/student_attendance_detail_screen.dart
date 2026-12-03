import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../date_parse.dart';
import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

/// Pack 05 item 23: one student's attendance, opened from the batch roster.
class StudentAttendanceDetailScreen extends StatefulWidget {
  const StudentAttendanceDetailScreen({
    super.key,
    required this.studentId,
    this.studentName,
    this.batchId,
  });
  final String studentId;
  final String? studentName;
  final String? batchId;

  @override
  State<StudentAttendanceDetailScreen> createState() =>
      _StudentAttendanceDetailScreenState();
}

class _StudentAttendanceDetailScreenState
    extends State<StudentAttendanceDetailScreen> {
  bool _loading = true;
  Failure? _failure;
  FacultyStudentAttendance? _attendance;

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
      final attendance = await facultyRepository()
          .studentAttendance(widget.studentId, batchId: widget.batchId);
      if (!mounted) return;
      setState(() {
        _attendance = attendance;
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

  @override
  Widget build(BuildContext context) {
    final name = _attendance?.name ?? widget.studentName ?? 'Student';
    return TeamScaffold(
      header: TeamPageHeader(
        title: name,
        subtitle: const Text('Attendance'),
        actions: [
          TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading attendance');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final attendance = _attendance!;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Row(
          children: [
            Expanded(
              child: FacultyStatTile(
                value: attendance.attendancePct == null
                    ? '—'
                    : '${attendance.attendancePct!.round()}%',
                label: 'Attendance',
                danger: (attendance.attendancePct ?? 100) < 75,
              ),
            ),
            Expanded(
              child: FacultyStatTile(
                value: '${attendance.lastClasses.length}',
                label: 'Last classes',
              ),
            ),
          ],
        ),
        const SizedBox(height: RvmSpacing.sm),
        if (attendance.lastClasses.isNotEmpty) ...[
          Text('Last 10 classes, oldest first',
              style: RvmType.caption.copyWith(color: p.textMuted)),
          const SizedBox(height: 4),
          FacultyDots10(values: facultyDots(attendance.lastClasses)),
        ],
        const SizedBox(height: RvmSpacing.md),
        if (attendance.batches.isNotEmpty) ...[
          TeamSectionHeader(title: 'By batch'),
          const SizedBox(height: RvmSpacing.xs),
          for (final batch in attendance.batches) ...[
            TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    batch.batchName ?? 'Batch',
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text),
                  ),
                  Text(
                    [
                      if (batch.attendancePct != null)
                        '${batch.attendancePct!.round()}%',
                      if (batch.absentStreak > 0)
                        '${batch.absentStreak} absent in a row',
                    ].join(' · '),
                    style: RvmType.bodySm.copyWith(color: p.textMuted),
                  ),
                  if (batch.lastClasses.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    FacultyDots10(values: facultyDots(batch.lastClasses)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: RvmSpacing.xs),
          ],
          const SizedBox(height: RvmSpacing.md),
        ],
        if (attendance.days.isNotEmpty) ...[
          TeamSectionHeader(title: 'Recent days'),
          const SizedBox(height: RvmSpacing.xs),
          for (final day in attendance.days) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 86,
                    child: Text(
                      _date(day.date),
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      [
                        day.state,
                        if ((day.absentReason ?? '').isNotEmpty)
                          day.absentReason!,
                      ].join(' · '),
                      style: RvmType.bodySm.copyWith(color: p.text),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  static String _date(String raw) {
    final date = tryParseCalendarDay(raw);
    return date == null ? raw : facultyShortDate(date);
  }
}
