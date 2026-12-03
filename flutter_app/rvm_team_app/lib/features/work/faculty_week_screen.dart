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

class FacultyWeekScreen extends StatefulWidget {
  const FacultyWeekScreen({super.key});

  @override
  State<FacultyWeekScreen> createState() => _FacultyWeekScreenState();
}

class _FacultyWeekScreenState extends State<FacultyWeekScreen> {
  int _week = 0;
  bool _loading = true;
  Failure? _failure;
  FacultyWeekReply? _reply;
  Map<String, FacultyWeekDay> _days = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime get _anchor => DateTime.now().add(Duration(days: _week * 7));

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final monday = facultyMondayOf(_anchor);
      final reply = await facultyRepository().week(
        from: facultyIso(monday),
        to: facultyIso(monday.add(const Duration(days: 5))),
      );
      if (!mounted) return;
      setState(() {
        _reply = reply;
        _days = {for (final d in reply.days) d.date: d};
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
    final monday = facultyMondayOf(_anchor);
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'Timetable',
        subtitle: Text(
            '${facultyShortDate(monday)} to ${facultyShortDate(monday.add(const Duration(days: 5)))}'),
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
    if (_loading) return const AppLoading(label: 'Loading the week');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final reply = _reply;
    final days = reply == null
        ? facultyWeekDays(_anchor, saturdayOnly: true)
        : [
            for (final d in reply.days)
              if (tryParseCalendarDay(d.date) case final parsed?) parsed,
          ];
    final shown = days.isEmpty
        ? facultyWeekDays(_anchor, saturdayOnly: true)
        : days;
    final times = _times(shown);
    final classes = reply == null
        ? 0
        : reply.days.fold<int>(0, (n, d) => n + d.sessions.length);
    final covering = reply == null
        ? 0
        : reply.days.fold<int>(
            0, (n, d) => n + d.sessions.where((s) => s.covered).length);
    final shoots = reply == null
        ? 0
        : reply.days.fold<int>(0, (n, d) => n + d.shoots.length);
    final freeSlots = reply == null
        ? 0
        : reply.days.fold<int>(0, (n, d) => n + d.freeSlots.length);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamSegmentedTabs(
            labels: const ['This week', 'Next week'],
            selectedIndex: _week,
            onChanged: (i) {
              setState(() => _week = i);
              _load();
            },
          ),
          const SizedBox(height: RvmSpacing.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 48 + shown.length * 56.0,
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 48),
                      for (final d in shown)
                        SizedBox(
                          width: 56,
                          child: Column(
                            children: [
                              Text(
                                facultyWeekdayShort[d.weekday - 1],
                                style: RvmType.caption.copyWith(
                                    color: p.textMuted, fontSize: 10),
                              ),
                              Text(
                                '${d.day}',
                                style: RvmType.h3.copyWith(
                                    color: p.text, fontSize: 16),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  for (final time in times)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 48,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(time,
                                  style: RvmType.mono.copyWith(
                                      color: p.textMuted, fontSize: 10)),
                            ),
                          ),
                          for (final d in shown)
                            SizedBox(
                              width: 56,
                              child: _cell(context, d, time),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.s3,
            runSpacing: RvmSpacing.xs,
            children: [
              _legend(context, 'Own batch', p.surface),
              _legend(context, 'Covering', p.primaryTint),
              _legend(context, 'Shoot', p.inverse),
              _legend(context, 'Free', p.bg, border: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                        child:
                            FacultyStatTile(value: '$classes', label: 'Classes')),
                    Expanded(
                        child: FacultyStatTile(
                            value: '$covering', label: 'Covering')),
                    Expanded(
                        child: FacultyStatTile(
                            value: '$shoots', label: 'Shoots')),
                    Expanded(
                        child: FacultyStatTile(
                            value: '$freeSlots', label: 'Free')),
                  ],
                ),
                const SizedBox(height: RvmSpacing.sm),
                Text(
                  'Free slots come from the Scheduler when your employee record '
                  'is linked; a day with approved leave shows Off.',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamDarkButton(
            label: 'Back to today',
            icon: Icons.today_outlined,
            block: true,
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/work/my-day');
              }
            },
          ),
        ],
      ),
    );
  }

  List<String> _times(List<DateTime> days) {
    final set = <String>{};
    for (final d in days) {
      final day = _days[facultyIso(d)];
      if (day == null) continue;
      for (final s in day.sessions) {
        final t = facultyTime(s.startTime);
        if (t.isNotEmpty) set.add(t);
      }
      for (final s in day.shoots) {
        final t = facultyTime(s.startTime);
        if (t.isNotEmpty) set.add(t);
      }
      for (final f in day.freeSlots) {
        final t = facultyTime(f.startTime);
        if (t.isNotEmpty) set.add(t);
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  Widget _cell(BuildContext context, DateTime date, String time) {
    final p = context.palette;
    final iso = facultyIso(date);
    final day = _days[iso];
    if (day != null && day.off) {
      return _box(context, label: 'Off', fill: p.surface2, muted: true);
    }
    FacultyDaySession? session;
    for (final s in day?.sessions ?? const <FacultyDaySession>[]) {
      if (facultyTime(s.startTime) == time) {
        session = s;
        break;
      }
    }
    FacultyShoot? shoot;
    for (final s in day?.shoots ?? const <FacultyShoot>[]) {
      if (facultyTime(s.startTime) == time) {
        shoot = s;
        break;
      }
    }
    final free = day?.freeSlots.where((f) => facultyTime(f.startTime) == time);
    if (session != null) {
      final covering = session.covered;
      return Padding(
        padding: const EdgeInsets.all(1.5),
        child: InkWell(
          onTap: () =>
              context.push('/work/batch/${session!.id}', extra: session.name),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: covering ? p.primaryTint : p.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _shortCode(session.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RvmType.caption.copyWith(
                      color: p.text, fontSize: 10, fontWeight: FontWeight.w800),
                ),
                Text(
                  covering
                      ? ((session.originalFacultyName ??
                                  session.coveringFacultyName ??
                                  '')
                              .isEmpty
                          ? 'Cover'
                          : 'Cover · ${session.originalFacultyName ?? session.coveringFacultyName}')
                      : (session.room ?? session.locationName ?? 'Class'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RvmType.caption
                      .copyWith(color: p.textMuted, fontSize: 8.5),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (shoot != null) {
      return Padding(
        padding: const EdgeInsets.all(1.5),
        child: InkWell(
          onTap: () => context.push('/work/shoot/${shoot!.id}'),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: p.inverse,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Shoot',
                    style: RvmType.caption.copyWith(
                        color: p.onInverse,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
                Text(
                  shoot.place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RvmType.caption
                      .copyWith(color: p.shellMuted, fontSize: 8.5),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (free != null && free.isNotEmpty) {
      return _box(
        context,
        label: 'Free ${facultyTime(free.first.startTime)}-${facultyTime(free.first.endTime)}',
        fill: p.bg,
        muted: true,
        border: true,
      );
    }
    return _box(context, label: 'Free', fill: p.bg, muted: true, border: true);
  }

  Widget _box(BuildContext context,
      {required String label,
      required Color fill,
      required bool muted,
      bool border = false}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(1.5),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          border: border ? Border.all(color: p.border) : null,
        ),
        child: Text(label,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: RvmType.caption.copyWith(
                color: muted ? p.textMuted : p.text, fontSize: 9)),
      ),
    );
  }

  String _shortCode(String name) {
    final clean = name.replaceAll('_', ' ').trim();
    if (clean.isEmpty) return 'Class';
    final first = clean.split(RegExp(r'\s+')).first;
    return first.length <= 5
        ? first.toUpperCase()
        : first.substring(0, 5).toUpperCase();
  }

  Widget _legend(BuildContext context, String label, Color fill,
      {bool border = false}) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: border ? Border.all(color: p.border) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }
}
