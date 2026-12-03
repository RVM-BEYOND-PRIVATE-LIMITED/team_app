import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

class FacultyDayScreen extends StatefulWidget {
  const FacultyDayScreen({super.key, this.clock});

  /// The device clock unless a test passes one (keeps the goldens stable
  /// across days).
  final DateTime Function()? clock;

  @override
  State<FacultyDayScreen> createState() => _FacultyDayScreenState();
}

class _FacultyDayScreenState extends State<FacultyDayScreen> {
  DateTime Function() get _now => widget.clock ?? DateTime.now;
  late DateTime _date;
  bool _loading = true;
  Failure? _failure;
  FacultyDayReply? _day;
  FacultyWeekReply? _week;
  Map<String, List<bool>> _weekDots = const {};

  @override
  void initState() {
    super.initState();
    _date = facultyDayOnly(_now());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final repo = facultyRepository();
      final day = await repo.day(date: facultyIso(_date));
      final monday = facultyMondayOf(_date);
      FacultyWeekReply? week;
      try {
        week = await repo.week(
          from: facultyIso(monday),
          to: facultyIso(monday.add(const Duration(days: 6))),
        );
      } catch (_) {
        week = null;
      }
      if (!mounted) return;
      setState(() {
        _day = day;
        _week = week;
        _weekDots = _dotsFromWeek(week);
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
            'Could not load your day. Please try again.');
        _loading = false;
      });
    }
  }

  Map<String, List<bool>> _dotsFromWeek(FacultyWeekReply? week) {
    if (week == null) return const {};
    return {
      for (final day in week.days)
        day.date: [
          for (final _ in day.sessions) true,
          for (final _ in day.shoots) false,
        ],
    };
  }

  Future<void> _pickDate() async {
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _now().subtract(const Duration(days: 45)),
      lastDate: _now().add(const Duration(days: 60)),
    );
    if (picked != null) {
      setState(() => _date = facultyDayOnly(picked));
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'My day',
        subtitle: Text(facultyLongDate(_date)),
        actions: [
          TeamHeaderAction(
            icon: Icons.event_rounded,
            tooltip: 'Pick a date',
            onPressed: _pickDate,
          ),
          TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _heroCard(BuildContext context) {
    final p = context.palette;
    final day = _day!;
    final indicators = day.indicators;
    return Container(
      decoration: BoxDecoration(
        color: p.shell,
        borderRadius: BorderRadius.circular(RvmRadius.card),
      ),
      padding: const EdgeInsets.all(RvmSpacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final d in facultyWeekDays(_date))
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: FacultyWeekDayCell(
                      day: d,
                      selected: facultySameDay(d, _date),
                      dots: _weekDots[facultyIso(d)] ?? const [],
                      onTap: () {
                        setState(() => _date = facultyDayOnly(d));
                        _load();
                      },
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.s3),
          FacultyDarkStatRow(stats: [
            FacultyDarkStat(value: '${indicators.sessionsToday}', label: 'Classes'),
            FacultyDarkStat(
                value: '${indicators.totalStudents}', label: 'Students'),
            FacultyDarkStat(
              value: '${indicators.sessionsWithoutAttendance}',
              label: 'To mark',
              danger: indicators.sessionsWithoutAttendance > 0,
            ),
          ]),
        ],
      ),
    );
  }

  ({FacultyDaySession? session, bool now}) _focus() {
    final day = _day;
    if (day == null) return (session: null, now: false);
    final now = _now();
    FacultyDaySession? next;
    for (final s in day.sessions) {
      final start = facultyAt(_date, s.startTime);
      final end = facultyAt(_date, s.endTime);
      if (start != null &&
          end != null &&
          !now.isBefore(start) &&
          !now.isAfter(end)) {
        return (session: s, now: true);
      }
      if (start != null && start.isAfter(now) && next == null) next = s;
    }
    return (session: next, now: false);
  }

  bool get _onLeave {
    final iso = facultyIso(_date);
    final week = _week;
    if (week == null) return false;
    for (final day in week.days) {
      if (day.date == iso) return day.off;
    }
    return false;
  }

  String? get _coverName {
    final day = _day;
    if (day == null) return null;
    for (final s in day.sessions) {
      if (s.covered && (s.coveringFacultyName ?? '').isNotEmpty) {
        return s.coveringFacultyName;
      }
    }
    return null;
  }

  Widget _nowCard(BuildContext context) {
    final p = context.palette;
    if (_onLeave) {
      final day = _day;
      final covered = day?.sessions.where((s) => s.covered).length ?? 0;
      return TeamCard(
        color: p.inverse,
        margin: const EdgeInsets.only(bottom: RvmSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Approved leave',
                style: RvmType.caption.copyWith(
                    color: p.shellMuted, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('You are on leave today',
                style: RvmType.h3.copyWith(color: p.onInverse)),
            const SizedBox(height: 4),
            Text(
              '$covered batch${covered == 1 ? '' : 'es'} are covered. Nothing to mark.'
              '${(_coverName ?? '').isEmpty ? '' : ' Covered by $_coverName.'}',
              style: RvmType.bodySm.copyWith(color: p.shellMuted),
            ),
          ],
        ),
      );
    }
    final focus = _focus().session;
    if (focus == null) return const SizedBox.shrink();
    final isNow = _focus().now;
    return TeamCard(
      color: p.inverse,
      margin: const EdgeInsets.only(bottom: RvmSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                isNow ? 'Now' : 'Next',
                style: RvmType.caption.copyWith(
                  color: p.shellMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                facultyTimeRange(focus.startTime, focus.endTime),
                style: RvmType.mono.copyWith(
                  color: p.onInverse,
                  fontSize: 13,
                ),
              ),
              if ((focus.locationName ?? '').isNotEmpty ||
                  (focus.room ?? '').isNotEmpty)
                Text(
                  [
                    if ((focus.locationName ?? '').isNotEmpty)
                      focus.locationName!,
                    if ((focus.room ?? '').isNotEmpty) focus.room!,
                  ].join(' · '),
                  style: RvmType.bodySm.copyWith(color: p.shellMuted),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            focus.name.replaceAll('_', ' '),
            style: RvmType.h3.copyWith(color: p.onInverse),
          ),
          const SizedBox(height: 4),
          Text(
            [
              '${focus.students} students',
              if (focus.covered && (focus.coveringFacultyName ?? '').isNotEmpty)
                'Covered by ${focus.coveringFacultyName}',
              if (focus.marked) 'Marked',
            ].join(' · '),
            style: RvmType.bodySm.copyWith(color: p.shellMuted),
          ),
          const SizedBox(height: RvmSpacing.s3),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              TeamFadeButton(
                label: 'Mark attendance',
                icon: Icons.fact_check_outlined,
                size: TeamButtonSize.md,
                onPressed: () => context.push('/work/batch/${focus.id}/mark',
                    extra: focus.name),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading your day');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final day = _day!;
    final now = _now();
    final later = <FacultyDaySession>[];
    for (final s in day.sessions) {
      final start = facultyAt(_date, s.startTime);
      final end = facultyAt(_date, s.endTime);
      final running = start != null &&
          end != null &&
          !now.isBefore(start) &&
          !now.isAfter(end);
      if (!running && (start == null || !start.isBefore(now))) later.add(s);
    }
    final nextShoot = _nextShoot();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          _heroCard(context),
          const SizedBox(height: RvmSpacing.md),
          _nowCard(context),
          if (day.testsDue.isNotEmpty) ...[
            TeamSectionHeader(
                title: 'Test due', count: '${day.testsDue.length}'),
            const SizedBox(height: RvmSpacing.sm),
            for (final due in day.testsDue) ...[
              TeamCard(
                child: Row(
                  children: [
                    TeamIconBadge(
                        icon: Icons.assignment_outlined,
                        background: p.primaryTint,
                        color: p.text),
                    const SizedBox(width: RvmSpacing.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            due.moduleName,
                            style: RvmType.body.copyWith(
                                fontWeight: FontWeight.w700, color: p.text),
                          ),
                          Text(
                            [
                              if ((due.batchName ?? '').isNotEmpty) due.batchName!,
                              due.courseName,
                              if (due.moduleNo > 0) 'Module ${due.moduleNo}',
                            ].join(' · '),
                            style: RvmType.bodySm.copyWith(color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    TeamPill(
                        label: 'Due',
                        tone: TeamPillTone.orange,
                        dense: true),
                  ],
                ),
              ),
              const SizedBox(height: RvmSpacing.xs),
            ],
            const SizedBox(height: RvmSpacing.md),
          ],
          if (later.isNotEmpty) ...[
            TeamSectionHeader(title: 'Later today'),
            const SizedBox(height: RvmSpacing.sm),
            TeamListCard(rows: [
              for (final s in later)
                TeamListRow(
                  title: s.name.replaceAll('_', ' '),
                  subtitle: [
                    facultyTimeRange(s.startTime, s.endTime),
                    if ((s.locationName ?? '').isNotEmpty) s.locationName!,
                    if ((s.room ?? '').isNotEmpty) s.room!,
                    '${s.students} students',
                    if (s.covered && (s.coveringFacultyName ?? '').isNotEmpty)
                      'covered by ${s.coveringFacultyName}',
                  ].join(' · '),
                  trailing: TeamPill(
                    label: s.marked ? 'Marked' : 'Mark',
                    tone: s.marked ? TeamPillTone.success : TeamPillTone.orange,
                    dense: true,
                  ),
                  onTap: () =>
                      context.push('/work/batch/${s.id}', extra: s.name),
                ),
            ]),
            const SizedBox(height: RvmSpacing.md),
          ],
          if (nextShoot != null) ...[
            TeamSectionHeader(title: 'Coming up'),
            const SizedBox(height: RvmSpacing.sm),
            TeamCard(
              onTap: () => context.push('/work/shoot/${nextShoot.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TeamIconBadge(
                          icon: Icons.videocam_outlined,
                          background: p.primaryTint,
                          color: p.text),
                      const SizedBox(width: RvmSpacing.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Shoot · ${facultyShortDate(_parseDay(nextShoot.day) ?? _date)}',
                              style: RvmType.caption
                                  .copyWith(color: p.textMuted),
                            ),
                            Text(
                              (nextShoot.title ?? '').trim().isNotEmpty
                                  ? nextShoot.title!
                                  : 'Shoot',
                              style: RvmType.body.copyWith(
                                  fontWeight: FontWeight.w700, color: p.text),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        facultyTime(nextShoot.startTime),
                        style: RvmType.mono.copyWith(color: p.text),
                      ),
                    ],
                  ),
                  if (nextShoot.place.isNotEmpty) ...[
                    const SizedBox(height: RvmSpacing.xs),
                    Text(
                      '${nextShoot.place} · ${nextShoot.minutes} minutes',
                      style: RvmType.bodySm.copyWith(color: p.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: RvmSpacing.md),
          ],
          TeamListCard(rows: [
            TeamListRow(
              title: 'Week timetable',
              subtitle:
                  '${facultyShortDate(facultyMondayOf(_date))} to ${facultyShortDate(facultyMondayOf(_date).add(const Duration(days: 5)))}',
              icon: Icons.calendar_view_week_outlined,
              onTap: () => context.push('/work/week'),
            ),
            TeamListRow(
              title: 'Tickets',
              subtitle: day.openTickets == 0
                  ? 'Nothing waiting'
                  : '${day.openTickets} ticket${day.openTickets == 1 ? '' : 's'} waiting for you',
              icon: Icons.confirmation_number_outlined,
              trailing: day.openTickets == 0
                  ? null
                  : TeamPill(
                      label: '${day.openTickets}',
                      tone: TeamPillTone.orange,
                      dense: true),
              onTap: () => context.push('/work/tickets'),
            ),
            TeamListRow(
              title: 'Student health',
              subtitle: 'Under 75%, absent streaks and low scores',
              icon: Icons.monitor_heart_outlined,
              onTap: () => context.push('/work/indicators'),
            ),
          ]),
          const SizedBox(height: RvmSpacing.md),
        ],
      ),
    );
  }

  DateTime? _parseDay(String value) {
    final parts = value.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  FacultyShoot? _nextShoot() {
    final today = facultyIso(_now());
    final sorted = [...?_day?.shoots]
      ..sort((a, b) =>
          '${a.day} ${a.startTime}'.compareTo('${b.day} ${b.startTime}'));
    for (final s in sorted) {
      if (s.day.compareTo(today) >= 0) return s;
    }
    return null;
  }
}
