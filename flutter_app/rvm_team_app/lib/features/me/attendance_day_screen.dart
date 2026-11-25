import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/attendance_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/attendance_day_bloc.dart';

/// B1: today, from the server's clock — status, timings and HR's remark — plus
/// B14: report a location the phone refused to punch with.
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit
/// team.attendance_day): the dark app bar with Refresh (C01), then the day
/// card, the status rows, the notes, the attendance log and the outline
/// "Report a location problem" (C02). The screen has no main action, so no
/// orange fade; the log's spinner is the kit's skeleton.
class AttendanceDayScreen extends StatelessWidget {
  const AttendanceDayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<AttendanceDayBloc>()..add(const AttendanceDayLoadRequested()),
      child: const _AttendanceDayView(),
    );
  }
}

class _AttendanceDayView extends StatelessWidget {
  const _AttendanceDayView();

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'My day',
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => context
              .read<AttendanceDayBloc>()
              .add(const AttendanceDayRefreshed()),
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: BlocConsumer<AttendanceDayBloc, AttendanceDayState>(
        listenWhen: (a, b) =>
            a.reportedNonce != b.reportedNonce ||
            a.reportFailure != b.reportFailure,
        listener: (context, state) {
          if (state.reportFailure != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  SnackBar(content: Text(state.reportFailure!.message)));
          } else if (state.reportedNonce > 0) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(const SnackBar(content: Text('Reported to HR.')));
          }
        },
        builder: (context, state) {
          switch (state.status) {
            case LoadStatus.initial:
            case LoadStatus.loading:
              if (state.day == null) {
                return const AppLoading(label: 'Loading your day');
              }
              return _body(context, state);
            case LoadStatus.failure:
              if (state.day == null) {
                return AppError(
                  message: state.failure?.message ?? 'Could not load today.',
                  onRetry: () => context
                      .read<AttendanceDayBloc>()
                      .add(const AttendanceDayRefreshed()),
                );
              }
              return _body(context, state);
            case LoadStatus.empty:
            case LoadStatus.success:
              return _body(context, state);
          }
        },
      ),
    );
  }

  Widget _body(BuildContext context, AttendanceDayState state) {
    final day = state.day;
    final stored = day?.day;
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        _TodayHeader(date: day?.date, serverNow: day?.serverNow),
        const SizedBox(height: RvmSpacing.md),
        TeamCard(
          child: Column(
            children: [
              TeamInfoRow(label: 'Status', value: _statusLabel(stored?.status)),
              _RowDivider(),
              TeamInfoRow(
                  label: 'First in', value: _time(context, stored?.firstIn)),
              _RowDivider(),
              TeamInfoRow(
                  label: 'Last out', value: _time(context, stored?.lastOut)),
              _RowDivider(),
              TeamInfoRow(
                  label: 'Worked', value: _minutes(stored?.workedMinutes)),
              if ((stored?.lateMinutes ?? 0) > 0) ...[
                _RowDivider(),
                TeamInfoRow(
                    label: 'Late by', value: _minutes(stored?.lateMinutes)),
              ],
              if (stored?.leaveType != null) ...[
                _RowDivider(),
                TeamInfoRow(
                    label: 'Leave', value: stored!.leaveType!.toUpperCase()),
              ],
            ],
          ),
        ),
        if (day?.note != null && day!.note!.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          _NoteCard(title: 'Day note', body: day.note!),
        ],
        if (day?.hrRemark != null) ...[
          const SizedBox(height: RvmSpacing.md),
          _NoteCard(title: 'HR remark', body: day!.hrRemark!.remarks),
        ],
        if (day != null && day.myRemarks.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          _NoteCard(
              title: 'My remarks',
              body: day.myRemarks.map((r) => r.remarks).join('\n')),
        ],
        const SizedBox(height: RvmSpacing.lg),
        const TeamSectionHeader(
          title: 'Attendance log',
          caption: 'This month and last month',
        ),
        const SizedBox(height: RvmSpacing.sm),
        if (state.logsLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: RvmSpacing.sm),
            child: AppLoading(label: 'Loading the attendance log'),
          )
        else ...[
          if (state.logFailure != null)
            Padding(
              padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
              child: Text(
                state.logFailure!.message,
                style: RvmType.caption.copyWith(color: p.danger),
              ),
            ),
          _MonthLog(
            month: state.currentMonth?.month ?? _monthKey(DateTime.now()),
            attendance: state.currentMonth,
            initiallyExpanded: true,
          ),
          const SizedBox(height: RvmSpacing.sm),
          _MonthLog(
            month: state.previousMonth?.month ??
                _monthKey(
                    DateTime(DateTime.now().year, DateTime.now().month - 1)),
            attendance: state.previousMonth,
            initiallyExpanded: false,
          ),
        ],
        const SizedBox(height: RvmSpacing.lg),
        TeamOutlineButton(
          label: state.reporting ? 'Reporting…' : 'Report a location problem',
          icon: Icons.my_location_outlined,
          block: true,
          onPressed: state.reporting ? null : () => _report(context),
        ),
        const SizedBox(height: RvmSpacing.sm),
        Text(
          'Use this when the phone refuses to punch because the location looks mocked. '
          'HR sees the report.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  Future<void> _report(BuildContext context) async {
    final bloc = context.read<AttendanceDayBloc>();
    final ok = await showTeamDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report a location problem'),
        content: const Text(
            'Send HR a report that the location was refused on this phone?'),
        actions: [
          TeamDialogActions(
            confirmLabel: 'Report',
            onConfirm: () => Navigator.pop(ctx, true),
            onCancel: () => Navigator.pop(ctx, false),
          ),
        ],
      ),
    );
    if (ok == true) {
      bloc.add(const MockLocationReportSubmitted(provider: 'device'));
    }
  }

  static String _statusLabel(String? status) => switch (status) {
        'present' => 'Present',
        'absent' => 'Absent',
        'half_day' => 'Half day',
        'leave' => 'On leave',
        'week_off' => 'Week off',
        'holiday' => 'Holiday',
        _ => 'Nothing recorded yet',
      };

  static String _time(BuildContext context, DateTime? dt) =>
      dt == null ? '—' : TimeOfDay.fromDateTime(dt.toLocal()).format(context);

  static String _minutes(int? m) {
    if (m == null) return '—';
    final h = m ~/ 60;
    final min = m % 60;
    return h > 0 ? '${h}h ${min}m' : '${min}m';
  }
}

/// The kit card's 1 px line between rows.
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, color: context.palette.border);
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({this.date, this.serverNow});
  final String? date;
  final DateTime? serverNow;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Row(
        children: [
          TeamIconBadge(icon: Icons.today_outlined, color: p.text),
          const SizedBox(width: RvmSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(date ?? 'Today',
                    style: RvmType.h3.copyWith(color: p.text)),
                if (serverNow != null)
                  Text(
                      'Server time ${TimeOfDay.fromDateTime(serverNow!.toLocal()).format(context)}',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: RvmType.label.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.xs),
          Text(body, style: RvmType.body.copyWith(color: p.text)),
        ],
      ),
    );
  }
}

String _monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

String _monthLabel(String key) {
  final parts = key.split('-');
  if (parts.length < 2) return key;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) return key;
  const names = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  ];
  return '${names[month - 1]} $year';
}

String _dayLabel(String value) {
  final d = DateTime.tryParse(value);
  if (d == null) return value;
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${d.day} ${_monthLabel('${d.year}-${d.month.toString().padLeft(2, '0')}').split(' ').first} · ${weekdays[d.weekday - 1]}';
}

String _logStatus(String status, String? leaveType) => switch (status) {
      'present' => leaveType == null ? 'Present' : leaveType.toUpperCase(),
      'absent' => 'Absent',
      'half_day' => 'Half day',
      'leave' => leaveType == null ? 'On leave' : leaveType.toUpperCase(),
      'week_off' => 'Week off',
      'holiday' => 'Holiday',
      _ => status.replaceAll('_', ' '),
    };

TeamPillTone _logTone(String status) {
  if (status == 'present') return TeamPillTone.success;
  if (status == 'absent') return TeamPillTone.danger;
  if (status == 'half_day' || status == 'leave') return TeamPillTone.warning;
  return TeamPillTone.neutral;
}

class _MonthLog extends StatelessWidget {
  const _MonthLog({
    required this.month,
    required this.attendance,
    required this.initiallyExpanded,
  });

  final String month;
  final MyAttendance? attendance;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final days = [...?attendance?.days]..sort((a, b) => b.day.compareTo(a.day));
    final present = days.where((d) => d.status == 'present').length;
    final absent = days.where((d) => d.status == 'absent').length;
    final leave =
        days.where((d) => d.status == 'leave' || d.status == 'half_day').length;

    return TeamCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: RvmSpacing.md),
        childrenPadding: const EdgeInsets.fromLTRB(
            RvmSpacing.md, 0, RvmSpacing.md, RvmSpacing.sm),
        title: Text(_monthLabel(month),
            style: RvmType.body
                .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        subtitle: days.isEmpty
            ? Text('No attendance recorded yet',
                style: RvmType.bodySm.copyWith(color: p.textMuted))
            : Text('$present present · $absent absent · $leave leave',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
        children: [
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('No days recorded for this month.',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
            )
          else
            for (final day in days) _LogDay(day: day),
        ],
      ),
    );
  }
}

class _LogDay extends StatelessWidget {
  const _LogDay({required this.day});
  final AttendanceMonthDay day;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = _logTone(day.status);
    final parsed = DateTime.tryParse(day.day);
    final times = [
      if (day.firstIn != null)
        'In ${TimeOfDay.fromDateTime(day.firstIn!.toLocal()).format(context)}',
      if (day.lastOut != null)
        'Out ${TimeOfDay.fromDateTime(day.lastOut!.toLocal()).format(context)}',
    ].join(' · ');
    final worked = _minutes(day.workedMinutes);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.surface2,
              borderRadius: BorderRadius.circular(RvmRadius.md),
            ),
            child: Text(
              parsed == null ? '—' : '${parsed.day}',
              style: RvmType.body
                  .copyWith(color: p.text, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: RvmSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_dayLabel(day.day),
                    style: RvmType.bodySm
                        .copyWith(fontWeight: FontWeight.w600, color: p.text)),
                const SizedBox(height: 2),
                Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (times.isNotEmpty)
                      Text(times,
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    if (worked != '—')
                      Text('Worked $worked',
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    TeamPill(
                      label: _logStatus(day.status, day.leaveType),
                      tone: tone,
                      dense: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _minutes(int? m) {
    if (m == null) return '—';
    final h = m ~/ 60;
    final min = m % 60;
    return h > 0 ? '${h}h ${min}m' : '${min}m';
  }
}
