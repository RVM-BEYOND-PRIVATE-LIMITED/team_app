import 'dart:async';
import 'dart:math' as math;

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/attendance_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/punch_bloc.dart';
import 'punch_button.dart';

/// The geofenced self punch (Scheduler path): today, the month, this phone
/// and the rules.
///
/// rvm-ds@1 template pass (team_app #156, plan step 19; kit team.punch): the
/// app bar "Attendance & Punch" with its back arrow, then the white work
/// area in the kit's order, 20 from the edges and 16 apart:
/// - the status card: the live clock in JetBrains Mono with "IST · SERVER
///   SYNCED" and the status pill, the day's headline (the h2), the shift
///   and branch, the punch button in the three looks Home's has (the green
///   fade to punch in, the crimson fade with the on-duty clock to punch out,
///   the grey with the cooldown countdown; C06, #156), then, on a phone that
///   may not punch, the reason and "Report this phone to HR" (C07), and the
///   phone and geofence statuses as kit pills;
/// - the device notice;
/// - "Add remark" and "Report GPS Issue" as rows in one card (C08, C09);
/// - the month: its name, "View full log" as a row (C10), the four tiles
///   (C11 to C14, no count-up until #157 is approved) and the days as rows;
/// - today's punches as rows, the rules caption, and "Refresh" as the
///   outline button (C02), which the kit moves from the app bar into the
///   work area (also under the empty states and the password form).
/// The page also pulls to refresh, waiting for the answer.
///
/// [clock] is the device clock unless a test passes one (the live clock and
/// the month's name read it).
class PunchScreen extends StatelessWidget {
  const PunchScreen({super.key, this.clock});

  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<PunchBloc>()..add(const PunchLoadRequested()),
      child: _PunchView(clock: clock ?? DateTime.now),
    );
  }
}

class _PunchView extends StatelessWidget {
  const _PunchView({required this.clock});

  final DateTime Function() clock;

  /// The longest a pull waits for the day.
  static const _refreshTimeout = Duration(seconds: 20);

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Attendance & Punch',
      leading: const BackButton(),
      body: BlocConsumer<PunchBloc, PunchState>(
        listenWhen: (a, b) =>
            a.message != b.message || a.remarksNonce != b.remarksNonce,
        listener: (context, state) {
          if (state.message != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.message!)));
          }
        },
        builder: (context, state) {
          final data = state.data;
          if (state.status == LoadStatus.initial ||
              (state.status == LoadStatus.loading && data == null)) {
            return const AppLoading(label: 'Getting your location...');
          }
          if (state.status == LoadStatus.failure && data == null) {
            return AppError(
              message: state.failure?.message ?? 'Could not load attendance.',
              onRetry: () =>
                  context.read<PunchBloc>().add(const PunchRefreshed()),
            );
          }
          if (data == null) {
            return _page(
                context, [const AppEmpty(message: 'Nothing to show.')]);
          }
          if (!data.linked) {
            return _page(context, [
              AppEmpty(
                  message: data.message ??
                      'Your login is not linked to an employee record yet.'),
            ]);
          }
          if (data.mustSetPassword) {
            return _page(context, [_SetPasswordCard(name: data.employeeName)]);
          }
          return _page(context, _body(context, state, data));
        },
      ),
    );
  }

  /// A state's page: [children] on the work area (`.body{padding:
  /// var(--space-5);gap:var(--space-4)}`), "Refresh" last (C02), pulling to
  /// refresh however short the page is.
  Widget _page(BuildContext context, List<Widget> children) {
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          ...children,
          const SizedBox(height: RvmSpacing.md),
          TeamOutlineButton(
            label: 'Refresh',
            icon: Icons.refresh_rounded,
            block: true,
            onPressed: () =>
                context.read<PunchBloc>().add(const PunchRefreshed()),
          ),
        ],
      ),
    );
  }

  /// A pull: reload the day, and end when it has answered.
  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<PunchBloc>();
    final answered = bloc.stream
        .firstWhere((s) => s.status != LoadStatus.loading)
        .then<void>((_) {}, onError: (_) {});
    bloc.add(const PunchRefreshed());
    await answered.timeout(_refreshTimeout, onTimeout: () {});
  }

  List<Widget> _body(
      BuildContext context, PunchState state, MyAttendance data) {
    final today = data.today;
    final device = data.device;
    final monthDays = data.days;
    const gap = SizedBox(height: RvmSpacing.md);

    return [
      _StatusCard(
        data: data,
        punching: state.punching,
        clock: clock,
        onReportDevice: () => _reportGps(context, data),
      ),
      if (device != null) ...[
        gap,
        _DeviceCard(device: device),
      ],
      gap,
      TeamListCard(rows: [
        TeamListRow(
          icon: Icons.edit_note_rounded,
          title: 'Add remark',
          onTap: today == null ? null : () => _remark(context, today),
        ),
        TeamListRow(
          icon: Icons.my_location_rounded,
          title: 'Report GPS Issue',
          onTap: () => _reportGps(context, data),
        ),
      ]),
      gap,
      _MonthOverview(days: monthDays, clock: clock),
      gap,
      _DayList(days: monthDays),
      if (today != null && today.punches.isNotEmpty) ...[
        gap,
        const TeamSectionHeader(title: 'Today\'s punches'),
        const SizedBox(height: RvmSpacing.s3),
        TeamListCard(rows: [
          for (final punch in today.punches) _PunchRow(punch: punch),
        ]),
      ],
      gap,
      Text(
        'Attendance is verified against the office geofence.\nTimes shown are from the server clock.',
        textAlign: TextAlign.center,
        style: RvmType.caption.copyWith(color: context.palette.textMuted),
      ),
    ];
  }

  Future<void> _remark(BuildContext context, PunchToday today) async {
    final existing = context.read<PunchBloc>().state.data?.myRemarks ??
        const <AttendanceRemark>[];
    final mine = existing.where((r) => r.day == today.day);
    final bloc = context.read<PunchBloc>();
    final remark = await showTeamDialog<String>(
      context: context,
      builder: (_) =>
          _RemarkDialog(initial: mine.isEmpty ? '' : mine.first.remarks),
    );
    if (remark != null) bloc.add(PunchRemarkRequested(remark));
  }

  Future<void> _reportGps(BuildContext context, MyAttendance data) async {
    final bloc = context.read<PunchBloc>();
    final text = await showTeamSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _GpsIssueSheet(
        branch: data.branch?.name,
        device: data.device,
      ),
    );
    if (text != null) {
      bloc.add(PunchRemarkRequested(
        text.isEmpty ? 'GPS issue reported from the app.' : 'GPS issue: $text',
      ));
    }
  }
}

// ── status ────────────────────────────────────────────────────────────────

/// The status card (a kit card): the live clock and the status pill, the
/// day's headline, the shift, the punch button, the reason a phone may not
/// punch with "Report this phone to HR", and the phone and geofence pills.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.data,
    required this.punching,
    required this.clock,
    required this.onReportDevice,
  });

  final MyAttendance data;
  final bool punching;
  final DateTime Function() clock;
  final VoidCallback onReportDevice;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = data.today;
    final shift = data.shift;
    final branch = data.branch;
    final device = data.device;
    final isIn = today?.punchedIn ?? false;
    final done = today?.done ?? false;
    final shiftText = (shift?.start != null && shift?.end != null)
        ? 'Shift: ${shift!.start} – ${shift.end}'
        : (shift?.name ?? 'Shift not set');
    final branchText = branch?.name != null ? ' · ${branch!.name}' : '';
    final allowed =
        device == null || device.thisPhone == 'own' || device.canRegister;
    final blockReason = _deviceBlockReason(device);
    final phoneVerified = device?.thisPhone == 'own';
    final phoneWillRegister = device?.canRegister ?? false;
    final punches = today?.punches ?? const <AttendancePunch>[];

    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The clock first, as the kit orders it, the status pill at the
          // end of its line; under the clock when large text leaves no room.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.s3,
            children: [
              _LiveClock(clock: clock),
              TeamPill(
                label: isIn
                    ? 'Clocked In'
                    : (done ? 'Clocked Out' : 'Awaiting Clock-In'),
                // On shift is good news (the yellow); waiting for the first
                // punch is the warning outline; a closed day is information.
                tone: isIn
                    ? TeamPillTone.success
                    : (done ? TeamPillTone.neutral : TeamPillTone.warning),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.s3),
          // Whole words at large text ("Punched in", not "Punche / d in").
          TeamFitText(
            isIn ? 'Punched in' : (done ? 'Done for today' : 'Not punched in'),
            style: RvmType.h2.copyWith(color: p.text),
          ),
          const SizedBox(height: RvmSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The icon grows with the words beside it.
              Icon(Icons.schedule_rounded,
                  size: MediaQuery.textScalerOf(context).scale(RvmSize.iconSm),
                  color: p.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text('$shiftText$branchText',
                    style: RvmType.caption.copyWith(color: p.textMuted)),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          PunchButton(
            onDuty: isIn,
            busy: punching,
            lastPunchAt: punches.isEmpty ? null : punches.last.at,
            cooldownLeft: punchCooldownLeft(today),
            onDutySince: punchSessionStart(today),
            punchInLabel: 'Punch In Now',
            punchOutLabel: 'Punch Out Now',
            hold: done
                ? const PunchHold.done('Punched out for today')
                : (allowed
                    ? null
                    : const PunchHold.unavailable('Punch unavailable')),
            onPressed: (punching || done)
                ? null
                : () {
                    if (!allowed) {
                      _showDeviceBlock(context, blockReason);
                      return;
                    }
                    _punch(context, isIn ? 'out' : 'in');
                  },
          ),
          if (!allowed && blockReason != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            TeamNotice(
              icon: Icons.phonelink_erase_rounded,
              tone: TeamPillTone.danger,
              text: blockReason,
            ),
            const SizedBox(height: RvmSpacing.xs),
            Center(
              child: TeamTextButton(
                label: 'Report this phone to HR',
                onPressed: onReportDevice,
              ),
            ),
          ],
          const SizedBox(height: RvmSpacing.s3),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              TeamPill(
                icon: phoneVerified || phoneWillRegister
                    ? Icons.verified_rounded
                    : Icons.error_outline_rounded,
                label: phoneVerified
                    ? 'Verified Phone'
                    : (phoneWillRegister
                        ? 'Phone will be registered'
                        : 'Phone not verified'),
                tone: phoneVerified || phoneWillRegister
                    ? TeamPillTone.neutral
                    : TeamPillTone.danger,
              ),
              TeamPill(
                icon: Icons.location_on_rounded,
                label: branch?.configured == true
                    ? 'Office geofence active'
                    : 'Geofence not set up',
                tone: branch?.configured == true
                    ? TeamPillTone.neutral
                    : TeamPillTone.warning,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _punch(BuildContext context, String kind) {
    context.read<PunchBloc>().add(PunchRequested(kind));
  }

  /// Why this phone may not punch, with "Report to HR" (the way from the
  /// punch button to the report). The icon, title and reason scroll and the
  /// actions stay in view, so a narrow phone at large text still reaches
  /// them; the title wraps between words ("unavailable" whole at x3, #156
  /// review).
  void _showDeviceBlock(BuildContext context, String? reason) {
    final p = context.palette;
    showTeamDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        icon: Icon(Icons.phone_android_rounded, color: p.danger),
        title: const TeamFitText('Punch unavailable on this phone'),
        content: Text(reason ??
            'This phone is not the one registered for your attendance. Ask HR to reset it.'),
        actions: [
          TeamDialogActions(
            cancelLabel: 'Close',
            confirmLabel: 'Report to HR',
            onConfirm: () {
              Navigator.of(dialogContext).pop();
              onReportDevice();
            },
          ),
        ],
      ),
    );
  }
}

/// The live clock (kit team.punch `[clock]`, the h2's size) in JetBrains
/// Mono, whose figures are all one width, so the seconds tick without the
/// line moving; "IST · SERVER SYNCED" in the caption under it. It owns its
/// timer so only this text rebuilds every second; the punch button and the
/// rest of the card stay stable, so a tap can never be lost to a rebuild.
class _LiveClock extends StatefulWidget {
  const _LiveClock({required this.clock});

  final DateTime Function() clock;

  /// JetBrains Mono 700 at the h2's 22/26.
  static final digits = RvmType.mono
      .copyWith(fontSize: RvmType.h2.fontSize, height: RvmType.h2.height);

  @override
  State<_LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<_LiveClock> {
  Timer? _timer;
  late DateTime _now = widget.clock();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = widget.clock());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final clock =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}:${_now.second.toString().padLeft(2, '0')}';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Always one line: at large text on a narrow phone the time
        // shrinks (to its 100 % size at most) instead of breaking at a
        // colon.
        TeamFitText(clock,
            oneLine: true, style: _LiveClock.digits.copyWith(color: p.text)),
        Text('IST · SERVER SYNCED',
            style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }
}

String? _deviceBlockReason(AttendanceDevice? device) {
  if (device == null || device.thisPhone == 'own') return null;
  return switch (device.thisPhone) {
    'other' =>
      'This phone is registered to another employee. Each person punches from their own phone.',
    'revoked' =>
      'HR has reset this phone. Punch from your new phone, or ask HR to reset it again.',
    _ => device.canRegister
        ? null
        : 'Your attendance is registered to a different phone. Ask HR to reset your phone if you have changed it.',
  };
}

/// The device notice: information (the kit's grey) while this phone is the
/// registered one, crimson when it is not.
class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.device});
  final AttendanceDevice device;

  @override
  Widget build(BuildContext context) {
    final registered = device.thisPhone == 'own';
    final text = registered
        ? 'Registered to primary profile. If switching phones, kindly submit a verification request to HR.'
        : 'This phone is not the one registered to you. Ask HR to reset it before you punch.';
    return TeamNotice(
      icon: Icons.phone_android_rounded,
      tone: registered ? TeamPillTone.info : TeamPillTone.danger,
      title: 'Device Security Status',
      text: text,
    );
  }
}

// ── month overview ────────────────────────────────────────────────────────

/// The month: its name (the h2) and "Monthly Attendance Overview" in the
/// caption, "View full log" as a row (C10), then the four tiles.
class _MonthOverview extends StatelessWidget {
  const _MonthOverview({required this.days, required this.clock});
  final List<AttendanceMonthDay> days;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    var present = 0, half = 0, absent = 0, off = 0;
    for (final d in days) {
      switch (d.status) {
        case 'present':
          present++;
        case 'half_day':
          half++;
        case 'absent':
          absent++;
        case 'week_off' || 'weekly_off' || 'holiday' || 'off':
          off++;
        default:
          break;
      }
    }
    final now = clock();
    const months = [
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
      'December',
    ];
    final title = '${months[now.month - 1]} ${now.year}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TeamFitText(title, style: RvmType.h2.copyWith(color: p.text)),
        Text('Monthly Attendance Overview',
            style: RvmType.caption.copyWith(color: p.textMuted)),
        const SizedBox(height: RvmSpacing.s3),
        TeamListCard(rows: [
          TeamListRow(
            icon: Icons.arrow_forward_rounded,
            title: 'View full log',
            onTap: () => _showMonthLog(context, days),
          ),
        ]),
        const SizedBox(height: RvmSpacing.s3),
        _MonthTiles(tiles: [
          ('Present', present, TeamPillTone.success),
          ('Half-day', half, TeamPillTone.warning),
          ('Absent', absent, TeamPillTone.danger),
          ('Off-days', off, TeamPillTone.info),
        ]),
      ],
    );
  }

  void _showMonthLog(BuildContext context, List<AttendanceMonthDay> days) {
    showTeamSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
              RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, RvmSpacing.s5),
          children: [
            TeamSheetHeader(
              title: 'Monthly log',
              icon: Icons.calendar_month_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: RvmSpacing.md),
            TeamListCard(rows: [for (final d in days) _DayRow(day: d)]),
          ],
        ),
      ),
    );
  }
}

/// The month's four tiles in as many columns as their words fit: four side
/// by side on a wide phone, two by two on a narrow one, one under the other
/// at large text; the tiles of a line are one height.
class _MonthTiles extends StatelessWidget {
  const _MonthTiles({required this.tiles});

  final List<(String, int, TeamPillTone)> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      double width(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final w = painter.width;
        painter.dispose();
        return w;
      }

      // The widest number or label, on one line, with the tile's sides.
      final need = tiles
              .map((t) => math.max(width('${t.$2}', TeamMetricTile.valueStyle),
                  width(t.$1.toUpperCase(), TeamMetricTile.labelStyle)))
              .reduce(math.max) +
          TeamMetricTile.padding.horizontal;
      const gap = RvmSpacing.sm;
      var columns = tiles.length;
      while (columns > 1 &&
          (box.maxWidth - (columns - 1) * gap) / columns < need) {
        columns = columns > 2 ? 2 : 1;
      }
      final cells = [
        for (final (label, count, tone) in tiles)
          TeamMetricTile(value: '$count', label: label, tone: tone),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var start = 0; start < cells.length; start += columns) ...[
            if (start > 0) const SizedBox(height: gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = start;
                      i < math.min(start + columns, cells.length);
                      i++) ...[
                    if (i > start) const SizedBox(width: gap),
                    Expanded(child: cells[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    });
  }
}

class _DayList extends StatelessWidget {
  const _DayList({required this.days});
  final List<AttendanceMonthDay> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return TeamCard(
        child: Text('No attendance recorded this month yet.',
            style: RvmType.bodySm.copyWith(color: context.palette.textMuted)),
      );
    }
    return TeamListCard(
      rows: [for (final d in days.reversed.take(12)) _DayRow(day: d)],
    );
  }
}

/// One day (a kit row): the day in Inter 15/700 with its first in and last
/// out in JetBrains Mono at the end; under them the status as a kit pill
/// with the time worked or the note, and "On Time" or "Regular shift" at
/// the end. Each line wraps at large text instead of overflowing.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});
  final AttendanceMonthDay day;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tone = switch (day.status) {
      'present' => TeamPillTone.success,
      'absent' => TeamPillTone.danger,
      'half_day' => TeamPillTone.warning,
      'holiday' => TeamPillTone.info,
      _ => TeamPillTone.neutral,
    };
    final label = _statusLabel(day.status);
    final inTime = day.firstIn == null
        ? '—'
        : TimeOfDay.fromDateTime(day.firstIn!.toLocal()).format(context);
    final outTime = day.lastOut == null
        ? '—'
        : TimeOfDay.fromDateTime(day.lastOut!.toLocal()).format(context);
    final worked = day.workedMinutes == null
        ? null
        : '${day.workedMinutes! ~/ 60}h ${(day.workedMinutes! % 60).toString().padLeft(2, '0')}m';
    final note = day.leaveType ??
        (day.lateExcused
            ? 'Late excused'
            : (day.lateMinutes != null ? 'Late ${day.lateMinutes}m' : null));
    final detail = worked ?? note;
    final shiftNote = day.status == 'present'
        ? 'On Time'
        : (day.status == 'half_day' ? 'Regular shift' : '');

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TeamListRow.minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: RvmSpacing.sm,
              children: [
                Text(_prettyDay(day.day),
                    style: RvmType.body
                        .copyWith(fontWeight: FontWeight.w700, color: p.text)),
                Text('$inTime  –  $outTime',
                    style: RvmType.mono.copyWith(color: p.text)),
              ],
            ),
            const SizedBox(height: RvmSpacing.xs),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: RvmSpacing.sm,
              runSpacing: RvmSpacing.xs,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.xs,
                  children: [
                    TeamPill(label: label, tone: tone),
                    if (detail != null)
                      Text(detail,
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                  ],
                ),
                if (shiftNote.isNotEmpty)
                  Text(shiftNote,
                      style: RvmType.caption.copyWith(
                          color:
                              day.status == 'present' ? p.text : p.textMuted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One of today's punches (a kit row): the icon box, "Punched in" or
/// "Punched out", and its time in JetBrains Mono at the end, given at most
/// about a third of a 320 px phone's row ([_endWidth]) so the row keeps its
/// words at large text: the time wraps between its words and shrinks (to
/// its 100 % size at most) there.
class _PunchRow extends StatelessWidget {
  const _PunchRow({required this.punch});
  final AttendancePunch punch;

  /// The widest the time may grow.
  static const _endWidth = 96.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isIn = punch.kind == 'in';
    return TeamListRow(
      icon: isIn ? Icons.login_rounded : Icons.logout_rounded,
      title: isIn ? 'Punched in' : 'Punched out',
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _endWidth),
        child: TeamFitText(
          punch.at == null
              ? '—'
              : TimeOfDay.fromDateTime(punch.at!.toLocal()).format(context),
          textAlign: TextAlign.end,
          style: RvmType.mono
              .copyWith(fontSize: RvmType.bodySm.fontSize, color: p.text),
        ),
      ),
    );
  }
}

String _statusLabel(String status) => switch (status) {
      'present' => 'Present',
      'absent' => 'Unplanned Absent',
      'half_day' => 'Half Day',
      'week_off' || 'weekly_off' => 'Weekly Off',
      'holiday' => 'Holiday',
      'leave' => 'On Leave',
      _ => status
          .replaceAll('_', ' ')
          .split(' ')
          .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' '),
    };

String _prettyDay(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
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
  return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]}';
}

// ── device warning / password ────────────────────────────────────────────

/// The first password (kit team.punch, state when-data-mustsetpassword):
/// the h2, the greeting in the muted body, the kit field with its label
/// above the box (C04), and "Set password" as the orange fade (C05): the
/// state's one main action (the spec's regions: "the main action as an
/// orange fade button"; its control map gives every button of the page the
/// outline, the punch button included, which #156 already overrides), so
/// it stands apart from the outline "Refresh" under it.
class _SetPasswordCard extends StatefulWidget {
  const _SetPasswordCard({this.name});
  final String? name;

  @override
  State<_SetPasswordCard> createState() => _SetPasswordCardState();
}

class _SetPasswordCardState extends State<_SetPasswordCard> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final busy = context.select<PunchBloc, bool>((b) => b.state.punching);
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText('Choose your attendance password',
              style: RvmType.h2.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          Text(
            widget.name == null
                ? 'You signed in with the password HR gave. Set your own before you can punch.'
                : 'Hi ${widget.name}. Set your own attendance password before you can punch.',
            style: RvmType.body.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'New attendance password',
            child: TextFormField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                helperText: 'At least 8 characters.',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                ),
              ),
              validator: (v) =>
                  (v == null || v.length < 8) ? 'At least 8 characters' : null,
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamPrimaryButton(
            label: 'Set password',
            busy: busy,
            onPressed: busy ? null : _submit,
          ),
        ],
      ),
    );
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<PunchBloc>().add(PunchSetPasswordRequested(_password.text));
  }
}

// ── remark dialog ─────────────────────────────────────────────────────────

/// "Remark for today": the day's remark, given back trimmed on Save
/// (nothing on Cancel; an empty one removes it). The dialog owns its field's
/// controller and lets it go only once it is gone, so its closing fade
/// never draws a disposed field (#156 review, the 6dfeda0 pattern).
class _RemarkDialog extends StatefulWidget {
  const _RemarkDialog({required this.initial});

  final String initial;

  @override
  State<_RemarkDialog> createState() => _RemarkDialogState();
}

class _RemarkDialogState extends State<_RemarkDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('Remark for today'),
        content: TextField(
          controller: _text,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          buildCounter: TeamField.limitCounter,
          decoration: const InputDecoration(
            hintText: 'The bus was late...',
          ),
        ),
        actions: [
          TeamDialogActions(
            cancelLabel: 'Cancel',
            confirmLabel: 'Save',
            onConfirm: () => Navigator.of(context).pop(_text.text.trim()),
          ),
        ],
      );
}

// ── GPS report sheet ──────────────────────────────────────────────────────

/// "Report GPS or Device Issue" (no kit drawing, "needs design"; built from
/// the kit's parts): the sheet header, what was detected as kit rows, the
/// reasons as the kit's check rows (components.html `list` check-rows), the
/// remark as a kit field, "Register this phone with HR" as a check row,
/// "Submit Report to HR" as the dark pill (the screen under it keeps the
/// one fade) and "Cancel". It gives back the remark, trimmed, on Submit and
/// nothing on Cancel; it owns the remark's controller (the 6dfeda0
/// pattern). It scrolls above the keyboard.
///
/// Known gap (before #156, out of this restyle): the chosen reason and the
/// register box are not sent; HR gets only "GPS issue: " and the remark.
/// Sending them needs the owner's word on the remark's wording or a backend
/// field.
class _GpsIssueSheet extends StatefulWidget {
  const _GpsIssueSheet({this.branch, this.device});
  final String? branch;
  final AttendanceDevice? device;

  @override
  State<_GpsIssueSheet> createState() => _GpsIssueSheetState();
}

class _GpsIssueSheetState extends State<_GpsIssueSheet> {
  final _remark = TextEditingController();
  int _reason = 0;
  bool _registerDevice = false;

  static const _reasons = [
    'GPS Mismatch / Drift detected',
    'Wrong location shown',
    'Network timeout during punch',
    'Accuracy too low',
  ];

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rowTitle =
        RvmType.body.copyWith(fontWeight: FontWeight.w700, color: p.text);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TeamSheetHeader(
                title: 'Report GPS or Device Issue',
                icon: Icons.gps_fixed_rounded,
              ),
              const SizedBox(height: RvmSpacing.sm),
              Text(
                'Unable to punch in due to GPS drift or unregistered device? Submit a note to HR for attendance regularization.',
                style: RvmType.bodySm.copyWith(color: p.textMuted),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamListCard(rows: [
                _SheetFact(
                  icon: Icons.my_location_rounded,
                  label: 'DETECTED LOCATION',
                  value: widget.branch ?? 'Location unavailable',
                ),
                _SheetFact(
                  icon: Icons.phone_android_rounded,
                  label: 'HARDWARE PROFILE',
                  value: widget.device == null
                      ? 'Primary phone'
                      : (widget.device!.thisPhone == 'own'
                          ? 'Registered primary phone'
                          : 'Unregistered phone'),
                ),
              ]),
              const SizedBox(height: RvmSpacing.md),
              Text('ISSUE REASON',
                  style: RvmType.label.copyWith(color: p.text)),
              const SizedBox(height: TeamField.labelGap),
              TeamCard(
                tight: true,
                child: RadioGroup<int>(
                  groupValue: _reason,
                  onChanged: (i) {
                    if (i != null) setState(() => _reason = i);
                  },
                  child: Column(
                    children: [
                      for (var i = 0; i < _reasons.length; i++)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            border: i == _reasons.length - 1
                                ? null
                                : Border(bottom: BorderSide(color: p.border)),
                          ),
                          child: RadioListTile<int>(
                            value: i,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.trailing,
                            title: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: RvmSpacing.sm,
                              runSpacing: RvmSpacing.xs,
                              children: [
                                Text(_reasons[i], style: rowTitle),
                                if (i == 0)
                                  const TeamPill(
                                      label: 'Common',
                                      tone: TeamPillTone.orange),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamField(
                label: 'ADD REMARK FOR HR',
                child: TextField(
                  controller: _remark,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText:
                        'e.g. In basement office floor B2, GPS precision low.',
                  ),
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamCard(
                tight: true,
                child: CheckboxListTile(
                  value: _registerDevice,
                  onChanged: (v) =>
                      setState(() => _registerDevice = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.trailing,
                  title: Text('Register this phone with HR', style: rowTitle),
                ),
              ),
              const SizedBox(height: RvmSpacing.s5),
              TeamDarkButton(
                label: 'Submit Report to HR',
                block: true,
                onPressed: () => Navigator.of(context).pop(_remark.text.trim()),
              ),
              const SizedBox(height: RvmSpacing.xs),
              Center(
                child: TeamTextButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the sheet detected (a kit row): the icon box, the label in the
/// caption and the value under it in Inter 15/700.
class _SheetFact extends StatelessWidget {
  const _SheetFact(
      {required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TeamListRow.minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Row(
          children: [
            TeamIconBadge(icon: icon),
            const SizedBox(width: RvmSpacing.s3),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TeamFitText(label,
                      style: RvmType.caption.copyWith(color: p.textMuted)),
                  TeamFitText(value,
                      style: RvmType.body.copyWith(
                          fontWeight: FontWeight.w700, color: p.text)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
