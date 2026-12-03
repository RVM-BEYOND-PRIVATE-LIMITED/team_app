import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

class MyBatchesScreen extends StatefulWidget {
  const MyBatchesScreen({super.key});

  @override
  State<MyBatchesScreen> createState() => _MyBatchesScreenState();
}

enum _Sort { startTime, code, attendance }

class _MyBatchesScreenState extends State<MyBatchesScreen> {
  static const _statuses = ['active', 'upcoming', 'completed'];
  String _status = 'active';
  _Sort _sort = _Sort.startTime;
  final _search = TextEditingController();
  bool _loading = true;
  Failure? _failure;
  FacultyBatchList? _reply;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final reply = await facultyRepository().batches();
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failure = const UnknownFailure(
            'Could not load your batches. Please try again.');
        _loading = false;
      });
    }
  }

  Map<String, int> _counts(FacultyBatchList? reply) => {
        for (final s in _statuses) s: reply?.counts[s] ?? 0,
      };

  List<FacultyBatchSummary> _filtered(List<FacultyBatchSummary> all) {
    final q = _search.text.trim().toLowerCase();
    final shown = all.where((b) {
      if ((b.status).toLowerCase() != _status) return false;
      if (q.isEmpty) return true;
      return b.name.toLowerCase().contains(q) ||
          b.courseShortCodes.any((c) => c.toLowerCase().contains(q)) ||
          b.courses.any((c) =>
              c.name.toLowerCase().contains(q) ||
              (c.shortName ?? '').toLowerCase().contains(q));
    }).toList();
    switch (_sort) {
      case _Sort.startTime:
        shown.sort((a, b) => (a.startTime ?? '').compareTo(b.startTime ?? ''));
      case _Sort.code:
        shown.sort((a, b) => a.id.compareTo(b.id));
      case _Sort.attendance:
        shown.sort((a, b) {
          final av = a.attendancePct;
          final bv = b.attendancePct;
          if (av == null && bv == null) return 0;
          if (av == null) return 1;
          if (bv == null) return -1;
          return av.compareTo(bv);
        });
    }
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'My batches',
        actions: [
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

  Widget _body() {
    if (_loading) return const AppLoading(label: 'Loading your batches');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final reply = _reply;
    final batches = reply?.batches ?? const <FacultyBatchSummary>[];
    final counts = _counts(reply);
    final shown = _filtered(batches);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
            RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, RvmSpacing.lg),
        children: [
          FacultySearchField(
            controller: _search,
            hint: 'Search batch or course',
            onChanged: () => setState(() {}),
            trailing: PopupMenuButton<_Sort>(
              tooltip: 'Sort',
              icon: Icon(Icons.tune_rounded,
                  size: RvmSize.iconSm, color: context.palette.text),
              onSelected: (s) => setState(() => _sort = s),
              itemBuilder: (_) => [
                _sortItem(context, _Sort.startTime, 'Start time'),
                _sortItem(context, _Sort.code, 'Batch code'),
                _sortItem(
                    context, _Sort.attendance, 'Attendance (lowest first)'),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in _statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: RvmSpacing.sm),
                    child: _StatusChip(
                      label: _statusLabel(s),
                      count: counts[s] ?? 0,
                      selected: _status == s,
                      onTap: () => setState(() => _status = s),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.all(RvmSpacing.s3),
              child: AppEmpty(
                message:
                    'No batch matches.\nYou see only your own batches and the ones you cover.',
                icon: Icons.filter_list_off_outlined,
              ),
            )
          else
            for (final b in shown) ...[
              _BatchCard(batch: b),
              const SizedBox(height: RvmSpacing.s3),
            ],
        ],
      ),
    );
  }

  PopupMenuItem<_Sort> _sortItem(
          BuildContext context, _Sort value, String label) =>
      PopupMenuItem(
        value: value,
        child: Row(
          children: [
            Icon(
              _sort == value
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              size: 16,
              color: _sort == value
                  ? context.palette.text
                  : context.palette.textMuted,
            ),
            const SizedBox(width: 8),
            Text(label,
                style: RvmType.bodySm.copyWith(color: context.palette.text)),
          ],
        ),
      );

  static String _statusLabel(String s) => switch (s) {
        'active' => 'Active',
        'upcoming' => 'Upcoming',
        _ => 'Completed',
      };
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.shell : p.bg,
          borderRadius: BorderRadius.circular(RvmRadius.full),
          border: Border.all(color: selected ? p.shell : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: RvmType.caption.copyWith(
                color: selected ? p.onShell : p.text,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected ? p.shellSurface2 : p.surface2,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: RvmType.caption.copyWith(
                  fontWeight: FontWeight.w800,
                  color: selected ? p.shellMuted : p.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({required this.batch});
  final FacultyBatchSummary batch;

  String get _code {
    final hex = batch.id.replaceAll('-', '');
    if (hex.isEmpty) return '';
    return 'F-${hex.substring(0, hex.length < 4 ? hex.length : 4).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = batch.status.toLowerCase();
    final upcoming = facultyIsUpcoming(status);
    final days = batch.daysOfWeek.isEmpty
        ? ''
        : batch.daysOfWeek
            .map((d) => d.length <= 3 ? d : d.substring(0, 3))
            .join(', ');
    final time = facultyTimeRange(batch.startTime, batch.endTime);
    final shorts = batch.courseShortCodes.where((s) => s.isNotEmpty).toList();
    final progress = _progress();
    return TeamCard(
      onTap: () => context.push('/work/batch/${batch.id}', extra: batch.name),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.star_rounded, size: 13, color: p.text),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  (shorts.isNotEmpty ? shorts.join(' · ') : batch.name)
                      .toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RvmType.caption.copyWith(
                    letterSpacing: 0.5,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _StatusBadge(status: status),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(_code,
                  style: RvmType.caption
                      .copyWith(fontSize: 9.5, color: p.textMuted)),
              if (batch.covered)
                const TeamPill(
                    label: 'Covering',
                    tone: TeamPillTone.orange,
                    dense: true),
              if (batch.feeHoldCount > 0)
                TeamPill(
                    label: '${batch.feeHoldCount} fee hold',
                    tone: TeamPillTone.warning,
                    dense: true),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            batch.name.replaceAll('_', ' '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: RvmType.h3.copyWith(fontSize: 16, color: p.text),
          ),
          const SizedBox(height: 6),
          Text(
            upcoming
                ? 'Starts ${_day(batch.startDate)}'
                : [
                    if (days.isNotEmpty) days,
                    if (time.isNotEmpty) time,
                    '${batch.students} students',
                  ].join(' · '),
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          if ((batch.room ?? '').isNotEmpty ||
              (batch.locationName ?? '').isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              [
                if ((batch.room ?? '').isNotEmpty) batch.room!,
                if ((batch.locationName ?? '').isNotEmpty)
                  batch.locationName!,
              ].join(' · '),
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          ],
          const SizedBox(height: 8),
          if (upcoming)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${batch.students} of ${batch.rosterCount} joined',
                    style: RvmType.bodySm.copyWith(color: p.text),
                  ),
                ),
                _TextLink(
                  label: 'Open batch',
                  onTap: () => context
                      .push('/work/batch/${batch.id}', extra: batch.name),
                ),
              ],
            )
          else
            Wrap(
              spacing: RvmSpacing.md,
              runSpacing: RvmSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 5,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      batch.attendancePct == null
                          ? '—'
                          : '${batch.attendancePct!.round()}%',
                      style: RvmType.h3.copyWith(
                        fontSize: 20,
                        color: batch.attendancePct == null
                            ? p.textMuted
                            : (batch.attendancePct! >= 80
                                ? p.text
                                : (batch.attendancePct! >= 65
                                    ? p.text
                                    : p.danger)),
                      ),
                    ),
                    Text('Attendance',
                        style: RvmType.caption.copyWith(color: p.textMuted)),
                  ],
                ),
                Text(
                  progress,
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: p.border),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              _TextLink(
                label: 'Attendance log',
                onTap: () => context.push(
                    '/work/batch/${batch.id}?tab=log',
                    extra: batch.name),
              ),
              _TextLink(
                label: 'Modules',
                onTap: () => context.push(
                    '/work/batch/${batch.id}?tab=tests',
                    extra: batch.name),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _progress() {
    final courses = batch.courses;
    if (courses.isEmpty) return 'Module progress not in reply';
    final total = courses.fold<int>(0, (n, c) => n + c.modulesTotal);
    final tested = courses.fold<int>(0, (n, c) => n + c.modulesTested);
    if (total == 0) return 'Modules not set';
    final next = courses
        .map((c) => c.nextTestModule)
        .firstWhere((n) => (n ?? '').isNotEmpty, orElse: () => null);
    final pct = ((tested / total) * 100).round();
    return [
      '$tested of $total modules tested · $pct%',
      if ((next ?? '').isNotEmpty) 'next $next',
    ].join(' · ');
  }

  static String _day(String? value) {
    if (value == null || value.isEmpty) return '—';
    final text = value.length >= 10 ? value.substring(0, 10) : value;
    final parts = text.split('-');
    if (parts.length != 3) return text;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return text;
    return facultyDayMonth(DateTime(y, m, d));
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (label, fg, bg) = switch (status) {
      'completed' => ('COMPLETED', p.textMuted, p.surface2),
      'upcoming' => ('UPCOMING', p.text, p.primaryTint),
      _ => ('ACTIVE', p.text, p.surface2),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RvmRadius.full),
      ),
      child: Text(label,
          style: RvmType.caption.copyWith(
              fontSize: 8.5,
              letterSpacing: 0.4,
              fontWeight: FontWeight.w800,
              color: fg)),
    );
  }
}

class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Text(
          label,
          softWrap: true,
          style: RvmType.label.copyWith(
            color: p.text,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}
