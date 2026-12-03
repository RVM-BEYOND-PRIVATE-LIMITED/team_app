import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_shared.dart';

/// `/crm/calendar` — the counsellor's follow-ups (Pack 01 team.crm_calendar).
///
/// The dark app bar "Follow-ups" and its Refresh (C01), then the pack's dark
/// header: the Day / Week tabs (N01) and a seven-day strip (N02) whose dots
/// show each day's follow-ups (orange) and any missed one (crimson). The work
/// area under it lists the selected day, missed first in crimson, or the whole
/// loaded range grouped by day in Week. A follow-up opens its lead (C02). The
/// only data is the Scheduler's follow-ups for the caller, so no count or dot
/// is drawn that the server did not send.
class CrmCalendarScreen extends StatelessWidget {
  const CrmCalendarScreen({super.key, this.clock});

  /// The device clock unless a test passes one (keeps the goldens stable
  /// across days).
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CrmCalendarBloc(crmRepository())
        ..add(const CrmCalendarLoadRequested()),
      child: _CrmCalendarView(clock: clock ?? DateTime.now),
    );
  }
}

class _CrmCalendarView extends StatefulWidget {
  const _CrmCalendarView({required this.clock});

  final DateTime Function() clock;

  @override
  State<_CrmCalendarView> createState() => _CrmCalendarViewState();
}

class _CrmCalendarViewState extends State<_CrmCalendarView> {
  /// `day` or `week`, in the tab order.
  String _view = 'day';
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    _selected = _dayOf(widget.clock());
  }

  /// The longest a pull waits for the follow-ups.
  static const _refreshTimeout = Duration(seconds: 20);

  static DateTime _dayOf(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _weekday(DateTime day) => switch (day.weekday) {
        DateTime.monday => 'Monday',
        DateTime.tuesday => 'Tuesday',
        DateTime.wednesday => 'Wednesday',
        DateTime.thursday => 'Thursday',
        DateTime.friday => 'Friday',
        DateTime.saturday => 'Saturday',
        _ => 'Sunday',
      };

  static String _shortWeekday(DateTime day) => switch (day.weekday) {
        DateTime.monday => 'Mon',
        DateTime.tuesday => 'Tue',
        DateTime.wednesday => 'Wed',
        DateTime.thursday => 'Thu',
        DateTime.friday => 'Fri',
        DateTime.saturday => 'Sat',
        _ => 'Sun',
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Follow-ups'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => context
                .read<CrmCalendarBloc>()
                .add(const CrmCalendarRefreshed()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: BlocBuilder<CrmCalendarBloc, CrmCalendarState>(
        builder: (context, state) {
          // Before the first answer and while it loads: the kit's grey
          // blocks, never "No follow-ups" before the server has said so.
          if (!state.answered || state.loading && state.followups.isEmpty) {
            return const AppLoading(label: 'Loading follow-ups…');
          }
          if (state.failure != null && state.followups.isEmpty) {
            return crmFailure(state.failure,
                onRetry: () => context
                    .read<CrmCalendarBloc>()
                    .add(const CrmCalendarRefreshed()));
          }
          final groups = <DateTime, List<CrmFollowup>>{};
          for (final followup in state.followups) {
            final at = followup.at;
            if (at == null) continue;
            groups.putIfAbsent(_dayOf(at), () => []).add(followup);
          }
          for (final list in groups.values) {
            list.sort((a, b) => (a.at ?? _selected).compareTo(b.at ?? _selected));
          }
          return RefreshIndicator(
            onRefresh: () => _refresh(context),
            child: ListView(
              // A pull works however short the page is.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                TeamSummaryBlock(children: [
                  TeamSegmentedTabs(
                    labels: const ['Day', 'Week'],
                    selectedIndex: _view == 'day' ? 0 : 1,
                    onDark: true,
                    onChanged: (i) =>
                        setState(() => _view = i == 0 ? 'day' : 'week'),
                  ),
                  _WeekStrip(
                    selected: _selected,
                    groups: groups,
                    onPick: (day) => setState(() {
                      _selected = day;
                      _view = 'day';
                    }),
                  ),
                ]),
                Padding(
                  // `.body{padding:var(--space-5);gap:var(--space-4)}`.
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.followups.isEmpty)
                        const AppEmpty(
                            message: 'No follow-ups coming up.',
                            icon: Icons.event_available_outlined)
                      else if (_view == 'day')
                        _day(context, groups[_selected] ?? const [])
                      else
                        _week(context, groups),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _day(BuildContext context, List<CrmFollowup> followups) {
    if (followups.isEmpty) {
      return AppEmpty(
          message: 'No follow-ups on ${_weekday(_selected)}.',
          icon: Icons.event_available_outlined);
    }
    final missed = [for (final f in followups) if (f.overdue) f];
    final later = [for (final f in followups) if (!f.overdue) f];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (missed.isNotEmpty) ...[
          TeamSectionHeader(
            title: 'Missed',
            caption: '${missed.length} · call these first',
          ),
          const SizedBox(height: RvmSpacing.s3),
          _FollowupCard(followups: missed, missed: true),
          const SizedBox(height: RvmSpacing.md),
        ],
        if (later.isNotEmpty) ...[
          TeamSectionHeader(
            title: _selected == _dayOf(widget.clock())
                ? 'Later today'
                : _weekday(_selected),
            caption: '${later.length} left',
          ),
          const SizedBox(height: RvmSpacing.s3),
          _FollowupCard(followups: later, missed: false),
        ],
      ],
    );
  }

  Widget _week(BuildContext context, Map<DateTime, List<CrmFollowup>> groups) {
    final days = groups.keys.toList()..sort();
    if (days.isEmpty) {
      return const AppEmpty(
          message: 'No follow-ups coming up.',
          icon: Icons.event_available_outlined);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(
            title: '${_weekday(days[i])} · ${crmDay(days[i])}',
            count: '${groups[days[i]]!.length}',
          ),
          const SizedBox(height: RvmSpacing.s3),
          _FollowupCard(followups: groups[days[i]]!, missed: false),
        ],
      ],
    );
  }

  /// A pull: reload, and end when the follow-ups have answered.
  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<CrmCalendarBloc>();
    final answered = bloc.stream
        .firstWhere((s) => !s.loading)
        .then<void>((_) {}, onError: (_) {});
    bloc.add(const CrmCalendarRefreshed());
    await answered.timeout(_refreshTimeout, onTimeout: () {});
  }
}

/// The seven-day strip (pack 01 team.crm_calendar N02): Monday to Sunday of
/// the selected day's week, each day a tap target with its short weekday,
/// number and up to four dots (orange; the missed ones crimson). The selected
/// day is the light pill with dark words.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.selected,
    required this.groups,
    required this.onPick,
  });

  final DateTime selected;
  final Map<DateTime, List<CrmFollowup>> groups;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final start =
        selected.subtract(Duration(days: selected.weekday - DateTime.monday));
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: RvmSpacing.xs),
          Expanded(
            child: _DayCell(
              day: start.add(Duration(days: i)),
              selected: start.add(Duration(days: i)) == selected,
              followups: groups[start.add(Duration(days: i))] ?? const [],
              onTap: onPick,
            ),
          ),
        ],
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.followups,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final List<CrmFollowup> followups;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = selected ? p.shell : p.onShell;
    final muted = selected ? p.shellMuted : p.shellMuted;
    final missed = followups.any((f) => f.overdue);
    final dots = followups.length > 4 ? 4 : followups.length;
    return Semantics(
      button: true,
      selected: selected,
      label: '${_CrmCalendarViewState._shortWeekday(day)} ${day.day}, '
          '${followups.length} follow-ups${missed ? ', missed' : ''}',
      child: Material(
        color: selected ? p.onShell : p.shellSurface,
        borderRadius: BorderRadius.circular(RvmRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(day),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_CrmCalendarViewState._shortWeekday(day),
                    style: RvmType.caption.copyWith(color: muted)),
                const SizedBox(height: 2),
                Text('${day.day}',
                    style: RvmType.body
                        .copyWith(fontWeight: FontWeight.w700, color: fg)),
                const SizedBox(height: RvmSpacing.xs),
                SizedBox(
                  height: 6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < dots; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: missed
                                  ? (selected ? p.danger : p.dangerOnShell)
                                  : p.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One day's follow-ups as rows in one card: the time in mono (crimson when
/// overdue), the name, the stage and tag, and the chevron.
class _FollowupCard extends StatelessWidget {
  const _FollowupCard({required this.followups, required this.missed});

  final List<CrmFollowup> followups;
  final bool missed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamListCard(rows: [
      for (final followup in followups)
        TeamListRow(
          leading: SizedBox(
            width: 58,
            child: Text(
              followup.at == null ? '' : crmTime(followup.at!),
              style: RvmType.mono.copyWith(
                color: followup.overdue ? p.danger : p.text,
                fontWeight:
                    followup.overdue ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          title: followup.name,
          subtitleWidget: TeamFitText(
            [followup.stage, if (followup.tag != null) followup.tag!]
                .where((value) => value.isNotEmpty)
                .join(' · '),
            style: RvmType.bodySm.copyWith(
              color: followup.overdue ? p.danger : p.textMuted,
              fontWeight:
                  followup.overdue ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          onTap: () => context.push('/crm/lead/${followup.leadId}'),
        ),
    ]);
  }
}
