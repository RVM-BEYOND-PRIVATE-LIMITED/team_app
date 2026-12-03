import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../date_parse.dart';
import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';
import 'student_attendance_detail_screen.dart';

class BatchDetailScreen extends StatefulWidget {
  const BatchDetailScreen({
    super.key,
    required this.batchId,
    this.batchName,
    this.initialTab = 0,
    this.clock,
  });
  final String batchId;
  final String? batchName;
  final int initialTab;
  final DateTime Function()? clock;

  @override
  State<BatchDetailScreen> createState() => _BatchDetailScreenState();
}

class _BatchDetailScreenState extends State<BatchDetailScreen> {
  DateTime Function() get _now => widget.clock ?? DateTime.now;
  bool _loading = true;
  Failure? _failure;
  FacultyBatchDetail? _batch;
  FacultyRoster? _roster;
  FacultyTestsReply? _tests;
  FacultyRosterHistory? _history;
  FacultyAttendanceLog? _log;
  int _tab = 0;
  bool _feeHoldOnly = false;
  bool _reopening = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 2);
    _load();
  }

  String get _name =>
      _batch?.name.replaceAll('_', ' ') ??
      (widget.batchName?.replaceAll('_', ' ') ?? 'Batch');

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final repo = facultyRepository();
      final today = facultyIso(_now());
      final batch = await repo.batch(widget.batchId);
      final results = await Future.wait<Object?>([
        repo.roster(widget.batchId, date: today),
        repo.tests(widget.batchId),
        repo.rosterHistory(widget.batchId, limit: 10),
        repo.attendanceLog(widget.batchId, limit: 10),
      ]);
      if (!mounted) return;
      setState(() {
        _batch = batch;
        _roster = results[0] as FacultyRoster;
        _tests = results[1] as FacultyTestsReply;
        _history = results[2] as FacultyRosterHistory;
        _log = results[3] as FacultyAttendanceLog;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failure = const UnknownFailure(
            'Could not load this batch. Please try again.');
        _loading = false;
      });
    }
  }

  Future<void> _reopen() async {
    if (_reopening) return;
    setState(() {
      _reopening = true;
      _error = null;
    });
    try {
      await facultyRepository()
          .reopenAttendance(widget.batchId, facultyIso(_now()));
      await _load();
    } on Failure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not reopen the day. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _reopening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: _name,
        subtitle: Text(
          _batch == null
              ? 'Batch'
              : [
                  if (_batch!.courses.isNotEmpty)
                    _batch!.courses
                        .map((c) => c.shortName ?? c.name)
                        .join(' · '),
                  facultyStatusLabel(_batch!.status),
                ].join(' · '),
        ),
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
    if (_loading) return const AppLoading(label: 'Loading the batch');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final p = context.palette;
    final batch = _batch!;
    final roster = _roster;
    final hold = batch.feeHoldCount;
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
                  value: '${batch.joinedCount}',
                  label: 'Students',
                ),
              ),
              Expanded(
                child: FacultyStatTile(
                  value: batch.attendancePct == null
                      ? '—'
                      : '${batch.attendancePct!.round()}%',
                  label: 'Attendance',
                ),
              ),
              Expanded(
                child: FacultyStatTile(
                  value: _testAverage(batch) ?? '—',
                  label: 'Test avg',
                ),
              ),
              Expanded(
                child: FacultyStatTile(
                  value: '$hold',
                  label: 'Fee hold',
                  danger: hold > 0,
                  onTap: () => setState(() {
                    _tab = 0;
                    _feeHoldOnly = !_feeHoldOnly;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(
            [
              facultyTimeRange(batch.startTime, batch.endTime),
              if (batch.daysOfWeek.isNotEmpty) batch.daysOfWeek.join(', '),
              if ((batch.room ?? '').isNotEmpty) batch.room!,
              if ((batch.locationName ?? '').isNotEmpty) batch.locationName!,
            ].where((s) => s.isNotEmpty).join(' · '),
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (roster != null && roster.markedAt != null)
            Text(
              'Attendance saved ${facultyTimeStamp(roster.markedAt)}'
              '${roster.markedBy == null ? '' : ' · ${_shortId(roster.markedBy!)}'}',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
          if (_error != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
          ],
          const SizedBox(height: RvmSpacing.md),
          if (facultyIsCompleted(batch.status))
            const TeamNotice(
              icon: Icons.lock_outline_rounded,
              tone: TeamPillTone.info,
              text:
                  'This batch is completed. Marks and attendance are read-only now.',
            )
          else
            Column(
              children: [
                TeamOutlineButton(
                  label: 'Mark attendance',
                  icon: Icons.fact_check_outlined,
                  size: TeamButtonSize.md,
                  block: true,
                  onPressed: () => context.push(
                      '/work/batch/${widget.batchId}/mark',
                      extra: batch.name),
                ),
                const SizedBox(height: RvmSpacing.sm),
                TeamOutlineButton(
                  label: 'Enter test marks',
                  icon: Icons.grade_outlined,
                  size: TeamButtonSize.md,
                  block: true,
                  onPressed: () => context.push(
                      '/work/batch/${widget.batchId}/marks',
                      extra: batch.name),
                ),
              ],
            ),
          const SizedBox(height: RvmSpacing.md),
          TeamSegmentedTabs(
            labels: const ['Students', 'Tests', 'Log'],
            selectedIndex: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: RvmSpacing.md),
          if (_tab == 0) _students(context),
          if (_tab == 1) _testsTab(context),
          if (_tab == 2) _logTab(context),
        ],
      ),
    );
  }

  String? _testAverage(FacultyBatchDetail batch) {
    final tests = _tests?.tests ?? const <FacultyTestRow>[];
    final scored = tests.where((t) => t.averagePct != null).toList();
    if (scored.isEmpty) return null;
    final avg = scored.fold<double>(0, (n, t) => n + t.averagePct!) /
        scored.length;
    return '${avg.round()}%';
  }

  Widget _students(BuildContext context) {
    final p = context.palette;
    final roster = _roster;
    if (roster == null) {
      return const AppEmpty(message: 'This batch has no roster for today.');
    }
    final dots = {
      for (final s in _history?.students ?? const <FacultyHistoryStudent>[])
        s.id: s.dots,
    };
    final rows = roster.students
        .where((s) => !_feeHoldOnly || s.feeHold)
        .toList()
      ..sort((a, b) => (a.fullName ?? '').compareTo(b.fullName ?? ''));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${rows.length} students · A to Z',
                style: RvmType.bodySm.copyWith(color: p.textMuted),
              ),
            ),
            if (_feeHoldOnly)
              TeamTextButton(
                label: 'Clear filter',
                size: TeamButtonSize.sm,
                onPressed: () => setState(() => _feeHoldOnly = false),
              ),
          ],
        ),
        const SizedBox(height: RvmSpacing.xs),
        if (roster.canReopen)
          Padding(
            padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
            child: TeamOutlineButton(
              label: 'Reopen today\'s attendance',
              icon: Icons.lock_open_rounded,
              block: true,
              busy: _reopening,
              onPressed: _reopening ? null : _reopen,
            ),
          ),
        for (final s in rows) ...[
          _StudentRow(
            student: s,
            dots: dots[s.id] ?? s.lastClasses,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => StudentAttendanceDetailScreen(
                studentId: s.id,
                studentName: s.fullName,
                batchId: widget.batchId,
              ),
            )),
          ),
          const SizedBox(height: RvmSpacing.sm),
        ],
        if (rows.isEmpty)
          AppEmpty(
            message: _feeHoldOnly
                ? 'No student is on fee hold.'
                : 'No students are linked to this batch.',
            icon: Icons.people_outline,
          ),
      ],
    );
  }

  Widget _testsTab(BuildContext context) {
    final p = context.palette;
    final tests = _tests?.tests ?? const <FacultyTestRow>[];
    final modules = _tests?.modules ?? const <FacultyModuleCourse>[];
    final due = _tests?.dueTests ?? const <FacultyTestDue>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (modules.isNotEmpty) ...[
          TeamSectionHeader(title: 'Syllabus'),
          const SizedBox(height: RvmSpacing.xs),
          for (final course in modules) ...[
            _ModuleList(course: course),
            const SizedBox(height: RvmSpacing.sm),
          ],
        ],
        if (due.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.xs),
          for (final d in due)
            Padding(
              padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
              child: Text(
                'Test due: ${d.moduleName} · ${d.courseName}',
                style: RvmType.bodySm.copyWith(
                    color: p.text, fontWeight: FontWeight.w600),
              ),
            ),
        ],
        const SizedBox(height: RvmSpacing.md),
        TeamSectionHeader(title: 'Entered tests', count: '${tests.length}'),
        const SizedBox(height: RvmSpacing.xs),
        if (tests.isEmpty)
          const AppEmpty(
            message: 'No module tests entered for this batch yet.',
            icon: Icons.grade_outlined,
          )
        else
          for (final test in tests) ...[
            _TestCard(test: test),
            const SizedBox(height: RvmSpacing.sm),
          ],
        Text(
          'A test stays editable for ${_tests?.marksEditHours ?? 48} hours after it is entered.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  Widget _logTab(BuildContext context) {
    final p = context.palette;
    final log = _log;
    if (log == null || log.days.isEmpty) {
      return const AppEmpty(
        message: 'No attendance days recorded yet.',
        icon: Icons.event_note_outlined,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in log.days) ...[
          TeamCard(
            onTap: d.canEdit
                ? () {
                    // The log's day may be a full timestamp. Pass the mark
                    // screen a plain YYYY-MM-DD, never the raw value (a `+`
                    // offset in a query decodes as a space and loses the day).
                    final day = DateTime.tryParse(d.date);
                    final query = day == null ? '' : '?date=${facultyIso(day)}';
                    context.push('/work/batch/${widget.batchId}/mark$query',
                        extra: _batch?.name ?? widget.batchName);
                  }
                : null,
            child: Row(
              children: [
                SizedBox(
                  width: 54,
                  child: Text(
                    _shortDay(d.date),
                    style: RvmType.caption.copyWith(color: p.textMuted),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${d.present} present · ${d.absent} absent',
                        style: RvmType.bodySm.copyWith(
                            color: p.text, fontWeight: FontWeight.w600),
                      ),
                      if (d.markedAt != null)
                        Text(
                          'Saved ${facultyTimeStamp(d.markedAt)}'
                          '${d.markedBy == null ? '' : ' · ${_shortId(d.markedBy!)}'}',
                          style: RvmType.caption.copyWith(color: p.textMuted),
                        ),
                    ],
                  ),
                ),
                TeamPill(
                  label: d.canEdit ? 'Can edit' : 'Marked',
                  tone:
                      d.canEdit ? TeamPillTone.info : TeamPillTone.success,
                  dense: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
        ],
        Text(
          'Only today can be reopened by you. A past day goes through a student correction.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  static String _shortDay(String iso) {
    final date = tryParseCalendarDay(iso);
    return date == null ? iso : facultyShortDay(date);
  }

  static String _shortId(String id) =>
      id.length <= 8 ? id : '${id.substring(0, 8)}…';
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.dots,
    required this.onTap,
  });
  final FacultyRosterStudent student;
  final List<FacultyDot> dots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = student.fullName ?? 'Student';
    return TeamCard(
      onTap: onTap,
      child: Row(
        children: [
          FacultyAvatar(name: name),
          const SizedBox(width: RvmSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: RvmType.body
                      .copyWith(fontWeight: FontWeight.w700, color: p.text),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if ((student.admissionNumber ?? '').isNotEmpty)
                      student.admissionNumber!,
                    if (student.attendancePct != null)
                      '${student.attendancePct!.round()}%',
                  ].join(' · '),
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
                if (dots.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  FacultyDots10(values: facultyDots(dots)),
                ],
              ],
            ),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.end,
            children: [
              if (student.feeHold)
                const TeamPill(
                    label: 'Fee hold',
                    tone: TeamPillTone.warning,
                    dense: true),
              if (!student.feeHold && student.isMarked)
                TeamPill(
                    label: student.isPresent ? 'Present' : 'Absent',
                    tone: student.isPresent
                        ? TeamPillTone.success
                        : TeamPillTone.danger,
                    dense: true),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: p.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModuleList extends StatelessWidget {
  const _ModuleList({required this.course});
  final FacultyModuleCourse course;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            course.shortName ?? course.courseName,
            style: RvmType.body.copyWith(
                fontWeight: FontWeight.w700, color: p.text),
          ),
          if (course.currentModule != null)
            Text('Current: ${course.currentModule}',
                style: RvmType.caption.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.xs),
          for (final module in course.modules)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: Text(
                      '${module.moduleNo}',
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      module.name,
                      style: RvmType.bodySm.copyWith(color: p.text),
                    ),
                  ),
                  _ModulePill(module: module),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ModulePill extends StatelessWidget {
  const _ModulePill({required this.module});
  final FacultyModule module;

  @override
  Widget build(BuildContext context) {
    final label = switch (module.status) {
      'completed' => 'Completed',
      'in_progress' => 'In progress',
      _ => 'Not started',
    };
    final tone = switch (module.status) {
      'completed' => TeamPillTone.success,
      'in_progress' => TeamPillTone.info,
      _ => TeamPillTone.neutral,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (module.nextUntested) ...[
          const TeamPill(
              label: 'Next test', tone: TeamPillTone.orange, dense: true),
          const SizedBox(width: 4),
        ],
        TeamPill(label: label, tone: tone, dense: true),
      ],
    );
  }
}

class _TestCard extends StatelessWidget {
  const _TestCard({required this.test});
  final FacultyTestRow test;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final max = test.maxMarks;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  test.moduleName.isEmpty ? 'Module test' : test.moduleName,
                  style: RvmType.body
                      .copyWith(fontWeight: FontWeight.w700, color: p.text),
                ),
              ),
              if (test.averagePct != null)
                TeamPill(
                  label: '${test.averagePct!.round()}%',
                  tone: TeamPillTone.info,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Max $max · ${_shortDate(test.testDate)}'
            '${test.enteredByName == null ? '' : ' · ${test.enteredByName}'}'
            '${test.enteredAt == null ? '' : ' · ${facultyTimeStamp(test.enteredAt)}'}',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              TeamPill(
                label: test.readOnly ? 'Read only' : 'Editable',
                tone: test.readOnly
                    ? TeamPillTone.danger
                    : TeamPillTone.success,
                dense: true,
              ),
              if (test.editUntil != null)
                TeamPill(
                  label: test.editable
                      ? 'Until ${facultyTimeStamp(test.editUntil)}'
                      : 'Window closed',
                  tone: TeamPillTone.neutral,
                  dense: true,
                ),
              if (test.pastModule)
                const TeamPill(
                    label: 'Past module',
                    tone: TeamPillTone.warning,
                    dense: true),
              if ((test.readOnlyReason ?? '').isNotEmpty)
                TeamPill(
                  label: test.readOnlyReason!.replaceAll('_', ' '),
                  tone: TeamPillTone.neutral,
                  dense: true,
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _shortDate(String raw) {
    final date = tryParseCalendarDay(raw);
    return date == null ? raw : facultyShortDate(date);
  }
}
