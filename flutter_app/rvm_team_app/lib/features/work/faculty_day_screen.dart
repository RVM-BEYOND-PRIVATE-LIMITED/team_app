import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// Phase 2D, H7: the faculty "my day" — today's sessions (owned or covered), the indicators card
/// and the remarks still due. Backend: `GET /api/ess/me/faculty-day`.
class FacultyDayScreen extends StatefulWidget {
  const FacultyDayScreen({super.key});

  @override
  State<FacultyDayScreen> createState() => _FacultyDayScreenState();
}

class _FacultyDayScreenState extends State<FacultyDayScreen> {
  DateTime _date = DateTime.now();
  bool _loading = true;
  Failure? _failure;
  FacultyDay? _day;
  Map<String, String> _meetLinks = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _dateIso =>
      '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final day = await getIt<EssRepository>().facultyDay(date: _dateIso);
      Map<String, String> links = const {};
      try {
        final repo = stage2RepositoryOrNull();
        if (repo != null) {
          final classes = await repo.onlineClassesToday();
          links = {
            for (final c in classes)
              if ((c.meetLink ?? '').isNotEmpty) c.batchId: c.meetLink!,
          };
        }
      } on Failure {
        links = const {};
      }
      if (!mounted) return;
      setState(() {
        _day = day;
        _meetLinks = links;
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

  Future<void> _pickDate() async {
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 62)),
      lastDate: DateTime.now().add(const Duration(days: 62)),
    );
    if (picked != null) {
      setState(() => _date = picked);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'My day',
        subtitle: Text(_dateIso),
        actions: [
          TeamHeaderAction(
              icon: Icons.event_rounded,
              tooltip: 'Pick a date',
              onPressed: _pickDate),
          TeamHeaderAction(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh',
              onPressed: _load),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading your day');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final day = _day!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Indicators', style: RvmType.h3.copyWith(color: p.text)),
                const SizedBox(height: RvmSpacing.sm),
                TeamInfoRow(
                    label: 'Sessions today', value: '${day.sessionsToday}'),
                TeamInfoRow(
                    label: 'Marked today',
                    value: '${day.markedToday} (${day.todayPercentage}%)'),
                TeamInfoRow(
                    label: 'This month',
                    value:
                        '${day.monthMarked}/${day.monthExpected} (${day.monthPercentage}%)'),
                TeamInfoRow(
                    label: 'Active students',
                    value: '${day.activeStudents}/${day.totalStudents}'),
                TeamInfoRow(
                    label: 'Sessions without attendance',
                    value: '${day.sessionsWithoutAttendance}'),
                if (day.pendingRemarks > 0)
                  TeamInfoRow(
                      label: 'Remarks still due',
                      value: '${day.pendingRemarks}'),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Sessions'),
          const SizedBox(height: RvmSpacing.sm),
          if (day.sessions.isEmpty)
            Text('No sessions on this day.',
                style: RvmType.bodySm.copyWith(color: p.textMuted))
          else
            for (final s in day.sessions) ...[
              TeamCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TeamIconBadge(
                            icon: s.marked
                                ? Icons.check_circle_rounded
                                : Icons.schedule_rounded),
                        const SizedBox(width: RvmSpacing.s3),
                        Expanded(
                          child: Text(s.name,
                              style: RvmType.body.copyWith(
                                  fontWeight: FontWeight.w700, color: p.text)),
                        ),
                      ],
                    ),
                    const SizedBox(height: RvmSpacing.xs),
                    Text(
                        [
                          if (s.startTime != null)
                            '${s.startTime}${s.endTime != null ? '–${s.endTime}' : ''}',
                          if (s.locationName != null) s.locationName!,
                          '${s.students} students',
                          if (s.covered) 'covered',
                        ].join(' · '),
                        style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    const SizedBox(height: RvmSpacing.s3),
                    Wrap(
                      spacing: RvmSpacing.sm,
                      runSpacing: RvmSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if ((_meetLinks[s.id] ?? s.meetLink ?? '').isNotEmpty)
                          TeamTextButton(
                            label: 'Join',
                            size: TeamButtonSize.md,
                            onPressed: () async {
                              final link = _meetLinks[s.id] ?? s.meetLink!;
                              await launchUrl(Uri.parse(link),
                                  mode: LaunchMode.externalApplication);
                            },
                          ),
                        TeamOutlineButton(
                          label: 'Test marks',
                          icon: Icons.grade_outlined,
                          size: TeamButtonSize.md,
                          onPressed: () => context
                              .push('/work/batch/${s.id}/marks', extra: s.name),
                        ),
                        TeamPill(
                          label: s.marked ? 'Marked' : 'Not marked',
                          tone: s.marked
                              ? TeamPillTone.success
                              : TeamPillTone.warning,
                          dense: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
            ],
        ],
      ),
    );
  }
}
