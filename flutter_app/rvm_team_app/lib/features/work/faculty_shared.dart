import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../data/datasources/team_faculty_remote_data_source.dart';
import '../../data/repositories/team_faculty_repository.dart';
import '../../domain/team_faculty_models.dart';
import '../../injection.dart';

String facultyIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime facultyDayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool facultySameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

const facultyMonthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

const facultyWeekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const facultyWeekdayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];

String facultyShortDay(DateTime d) =>
    '${facultyWeekdayShort[d.weekday - 1]} ${d.day}';

String facultyShortDate(DateTime d) =>
    '${facultyShortDay(d)} ${facultyMonthShort[d.month - 1]}';

String facultyLongDate(DateTime d) =>
    '${facultyWeekdayShort[d.weekday - 1]} ${d.day} '
    '${facultyMonthShort[d.month - 1]}';

String facultyDayMonth(DateTime d) =>
    '${d.day} ${facultyMonthShort[d.month - 1]}';

DateTime facultyMondayOf(DateTime d) {
  final day = facultyDayOnly(d);
  return day.subtract(Duration(days: day.weekday - 1));
}

List<DateTime> facultyWeekDays(DateTime anchor, {bool saturdayOnly = false}) {
  final monday = facultyMondayOf(anchor);
  return [
    for (var i = 0; i < (saturdayOnly ? 6 : 7); i++)
      monday.add(Duration(days: i)),
  ];
}

String facultyTime(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return '';
  final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(text);
  if (match == null) return text;
  return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
}

String facultyTimeRange(String? start, String? end) {
  final a = facultyTime(start);
  final b = facultyTime(end);
  if (a.isEmpty) return '';
  return b.isEmpty ? a : '$a to $b';
}

DateTime? facultyAt(DateTime day, String? time) {
  final text = facultyTime(time);
  if (text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  return DateTime(day.year, day.month, day.day, h, m);
}

String facultyInitials(String? name) {
  final parts = (name ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

String facultyStatusLabel(String? status) {
  final s = (status ?? 'active').toLowerCase();
  return switch (s) {
    'upcoming' => 'Upcoming',
    'completed' => 'Completed',
    _ => 'Active',
  };
}

String facultyShortStatus(String? status) {
  final s = (status ?? 'active').toLowerCase();
  return switch (s) {
    'upcoming' => 'UPCOMING',
    'completed' => 'COMPLETED',
    _ => 'ACTIVE',
  };
}

bool facultyIsCompleted(String? status) =>
    (status ?? '').toLowerCase() == 'completed';

bool facultyIsUpcoming(String? status) =>
    (status ?? '').toLowerCase() == 'upcoming';

class FacultyAvatar extends StatelessWidget {
  const FacultyAvatar({super.key, required this.name, this.size = 38});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface2,
        shape: BoxShape.circle,
      ),
      child: Text(
        facultyInitials(name),
        style: RvmType.caption.copyWith(
          color: p.text,
          fontWeight: FontWeight.w800,
          fontSize: (size * 0.34).clamp(10, 15),
        ),
      ),
    );
  }
}

class FacultyStatTile extends StatelessWidget {
  const FacultyStatTile({
    super.key,
    required this.value,
    required this.label,
    this.onTap,
    this.danger = false,
  });
  final String value;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RvmRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RvmType.stat.copyWith(
                color: danger ? p.danger : p.text,
                fontSize: 24,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class FacultyDarkStatRow extends StatelessWidget {
  const FacultyDarkStatRow({super.key, required this.stats});
  final List<FacultyDarkStat> stats;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < stats.length; i++)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: i == stats.length - 1
                      ? null
                      : Border(right: BorderSide(color: p.shellBorder)),
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                      left: i == 0 ? 0 : RvmSpacing.s3,
                      right: RvmSpacing.s3),
                  child: InkWell(
                    onTap: stats[i].onTap,
                    borderRadius: BorderRadius.circular(RvmRadius.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          stats[i].value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RvmType.stat.copyWith(
                            color: stats[i].danger
                                ? p.dangerOnShell
                                : p.onShell,
                            fontSize: 26,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          stats[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RvmType.caption
                              .copyWith(color: p.shellMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FacultyDarkStat {
  const FacultyDarkStat({
    required this.value,
    required this.label,
    this.onTap,
    this.danger = false,
  });
  final String value;
  final String label;
  final VoidCallback? onTap;
  final bool danger;
}

class FacultyDots10 extends StatelessWidget {
  const FacultyDots10({super.key, required this.values});
  final List<bool?> values;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shown = values.length > 10 ? values.sublist(values.length - 10) : values;
    return Wrap(
      spacing: 3,
      runSpacing: 3,
      children: [
        for (final v in shown)
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: v == null
                  ? p.surface2
                  : (v ? p.inverse : p.danger),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

class FacultyPAToggle extends StatelessWidget {
  const FacultyPAToggle({
    super.key,
    required this.present,
    required this.enabled,
    required this.onPresent,
    required this.onAbsent,
  });
  final bool present;
  final bool enabled;
  final VoidCallback onPresent;
  final VoidCallback onAbsent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(RvmRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment(
            context,
            label: 'P',
            on: present,
            activeFill: p.inverse,
            activeText: p.onInverse,
            onTap: enabled ? onPresent : null,
          ),
          const SizedBox(width: 2),
          _segment(
            context,
            label: 'A',
            on: !present,
            activeFill: p.danger,
            activeText: p.onDanger,
            onTap: enabled ? onAbsent : null,
          ),
        ],
      ),
    );
  }

  Widget _segment(
    BuildContext context, {
    required String label,
    required bool on,
    required Color activeFill,
    required Color activeText,
    required VoidCallback? onTap,
  }) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RvmRadius.full),
      child: Container(
        width: 38,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? activeFill : Colors.transparent,
          borderRadius: BorderRadius.circular(RvmRadius.full),
        ),
        child: Text(
          label,
          style: RvmType.label.copyWith(
            color: on ? activeText : p.textMuted,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class FacultySearchField extends StatelessWidget {
  const FacultySearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.trailing,
  });
  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(RvmRadius.lg),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Icon(Icons.search_rounded,
                size: RvmSize.iconSm, color: p.textMuted),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) => onChanged(),
              style: RvmType.body.copyWith(color: p.text),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: RvmType.bodySm.copyWith(color: p.textMuted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class FacultyLabelValue extends StatelessWidget {
  const FacultyLabelValue({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: RvmType.bodySm.copyWith(
                color: valueColor ?? p.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FacultyWeekDayCell extends StatelessWidget {
  const FacultyWeekDayCell({
    super.key,
    required this.day,
    required this.selected,
    required this.dots,
    required this.onTap,
  });
  final DateTime day;
  final bool selected;
  final List<bool> dots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RvmRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: selected ? p.onShell : p.shellSurface,
            borderRadius: BorderRadius.circular(RvmRadius.md),
            border: Border.all(
                color: selected ? p.onShell : p.shellBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  facultyWeekdayShort[day.weekday - 1],
                  maxLines: 1,
                  style: RvmType.caption.copyWith(
                    color: selected ? p.shell : p.shellMuted,
                    fontSize: 10,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${day.day}',
                  maxLines: 1,
                  style: RvmType.h3.copyWith(
                    color: selected ? p.shell : p.onShell,
                    fontSize: 17,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final d in dots.take(3))
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: d
                              ? (selected ? p.shell : p.onShell)
                              : p.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
    );
  }
}


enum FacultyTicketKind { correction, tagged, repair }

String facultyTicketKindLabel(FacultyTicketKind kind) => switch (kind) {
      FacultyTicketKind.correction => 'Attendance correction',
      FacultyTicketKind.tagged => 'Tagged complaint',
      FacultyTicketKind.repair => 'Lab repair',
    };

String facultyTicketTime(DateTime? value) {
  if (value == null) return '';
  final local = value.toLocal();
  return '${facultyShortDay(local)} ${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String facultyTimeStamp(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return '';
  final value = DateTime.tryParse(text);
  return value == null ? '' : facultyTicketTime(value);
}

/// The faculty screens build their Scheduler client directly (no getIt
/// registration, so the rest of the app's wiring is untouched). A test stands
/// in its own repository with [setFacultyRepositoryForTesting].
TeamFacultyRepository? _facultyRepositoryOverride;
TeamFacultyRepository? _cachedFacultyRepository;

void setFacultyRepositoryForTesting(TeamFacultyRepository? repository) {
  _facultyRepositoryOverride = repository;
}

TeamFacultyRepository? facultyRepositoryOrNull() {
  final override = _facultyRepositoryOverride;
  if (override != null) return override;
  if (_cachedFacultyRepository != null) return _cachedFacultyRepository;
  try {
    return _cachedFacultyRepository = TeamFacultyRepository(
      remote: TeamFacultyRemoteDataSource(getIt<Dio>()),
    );
  } catch (_) {
    return null;
  }
}

TeamFacultyRepository facultyRepository() {
  final repository = facultyRepositoryOrNull();
  if (repository == null) {
    // A Failure, not a StateError: every caller already has an `on Failure`
    // branch, so a sign-in that is not ready shows its screen's error state
    // (with Retry) instead of escaping as an unhandled "Something went wrong".
    throw const UnknownFailure(
        'The faculty service is not ready. Please sign in again.');
  }
  return repository;
}

/// Dots old → new for the roster widgets, from the Scheduler's own order.
List<bool?> facultyDots(List<FacultyDot> dots) =>
    [for (final d in dots) d.present];
