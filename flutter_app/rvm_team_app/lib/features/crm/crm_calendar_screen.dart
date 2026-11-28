import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_shared.dart';

/// `/crm/calendar` — this week's follow-ups, grouped by day, overdue in red
/// (team_app #51, item 6). The server sends only the caller's own follow-ups.
///
/// rvm-ds@1 template pass (team_app #156, plan step 18; kit
/// team.crm_calendar): the app bar "Follow-ups", then the work area: the
/// Day / Week switch as the kit's segmented tabs (added after the design's
/// inventory, "needs design"), each day as a heading with its count and its
/// follow-ups as rows in one card (C02: the icon box, the name, the time,
/// masked number and stage; an overdue one in crimson with the alert icon),
/// then "Refresh" as the outline button (C01), which the kit moves from the
/// app bar into the work area. The work area scrolls and pulls to refresh,
/// which waits for the follow-ups.
class CrmCalendarScreen extends StatelessWidget {
  const CrmCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CrmCalendarBloc(crmRepository())
        ..add(const CrmCalendarLoadRequested()),
      child: const _CrmCalendarView(),
    );
  }
}

class _CrmCalendarView extends StatefulWidget {
  const _CrmCalendarView();

  @override
  State<_CrmCalendarView> createState() => _CrmCalendarViewState();
}

class _CrmCalendarViewState extends State<_CrmCalendarView> {
  String _kind = 'upcoming';

  /// The longest a pull waits for the follow-ups.
  static const _refreshTimeout = Duration(seconds: 20);

  /// The Day / Upcoming switch's values, in its order.
  static const _kinds = ['day', 'upcoming'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Follow-ups')),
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
          final refresh = TeamOutlineButton(
            label: 'Refresh',
            icon: Icons.refresh_rounded,
            block: true,
            onPressed: () => context
                .read<CrmCalendarBloc>()
                .add(const CrmCalendarRefreshed()),
          );
          final List<Widget> children;
          if (state.followups.isEmpty) {
            children = [
              const AppEmpty(
                  message: 'No follow-ups coming up.',
                  icon: Icons.event_available_outlined),
              const SizedBox(height: RvmSpacing.md),
              refresh,
            ];
          } else {
            final groups = <DateTime, List<CrmFollowup>>{};
            for (final followup in state.followups) {
              final at = followup.at;
              if (at == null) continue;
              final day = DateTime(at.year, at.month, at.day);
              groups.putIfAbsent(day, () => []).add(followup);
            }
            final days = groups.keys.toList()..sort();
            final now = DateTime.now();
            final shown = days.where((day) =>
                _kind != 'day' ||
                day.year == now.year &&
                    day.month == now.month &&
                    day.day == now.day);
            children = [
              TeamSegmentedTabs(
                labels: const ['Day', 'Upcoming'],
                selectedIndex: _kinds.indexOf(_kind),
                onChanged: (i) => setState(() => _kind = _kinds[i]),
              ),
              for (final day in shown) ...[
                const SizedBox(height: RvmSpacing.md),
                _DayHeading(
                  title: '${_weekday(day)} · ${crmDay(day)}',
                  count: '${groups[day]!.length}',
                ),
                const SizedBox(height: RvmSpacing.s3),
                TeamListCard(rows: [
                  for (final followup
                      in groups[day]!
                        ..sort((a, b) => (a.at ?? day).compareTo(b.at ?? day)))
                    _FollowupRow(
                      followup: followup,
                      onTap: () => context.push('/crm/lead/${followup.leadId}'),
                    ),
                ]),
              ],
              const SizedBox(height: RvmSpacing.md),
              refresh,
            ];
          }
          return RefreshIndicator(
            onRefresh: () => _refresh(context),
            child: ListView(
              // A pull works however short the page is.
              physics: const AlwaysScrollableScrollPhysics(),
              // `.body{padding:var(--space-5);gap:var(--space-4)}`.
              padding: const EdgeInsets.all(RvmSpacing.s5),
              children: children,
            ),
          );
        },
      ),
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

  static String _weekday(DateTime day) => switch (day.weekday) {
        DateTime.monday => 'Monday',
        DateTime.tuesday => 'Tuesday',
        DateTime.wednesday => 'Wednesday',
        DateTime.thursday => 'Thursday',
        DateTime.friday => 'Friday',
        DateTime.saturday => 'Saturday',
        _ => 'Sunday',
      };
}

/// A day's heading: the kit's section heading (`.sect`, the h3 with its
/// count pill, as [TeamSectionHeader] draws it), whose day and date wrap
/// between words at large text instead of being cut to "Monda…".
class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.title, required this.count});

  final String title;
  final String count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Flexible(
          child: TeamFitText(title, style: RvmType.h3.copyWith(color: p.text)),
        ),
        const SizedBox(width: RvmSpacing.sm),
        TeamPill(label: count, tone: TeamPillTone.neutral),
      ],
    );
  }
}

/// One follow-up (kit team.crm_calendar C02, a `.row` in the day's card):
/// the icon box with the clock, or the alert icon in crimson when it is
/// overdue; the name in Inter 15/700; the time, masked number and stage in
/// body-sm, muted, or crimson when overdue (kit `.bad`); the chevron. The
/// icon tells overdue apart without the colour.
class _FollowupRow extends StatelessWidget {
  const _FollowupRow({required this.followup, required this.onTap});

  final CrmFollowup followup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final overdue = followup.overdue;
    return TeamListRow(
      leading: TeamIconBadge(
        icon: overdue ? Icons.error_outline : Icons.schedule,
        color: overdue ? p.danger : p.text,
      ),
      title: followup.name,
      subtitleWidget: TeamFitText(
        '${followup.at == null ? '' : crmTime(followup.at!)} · '
        '${followup.phoneMasked} · ${followup.stage}',
        style: RvmType.bodySm.copyWith(
          color: overdue ? p.danger : p.text,
          fontWeight: overdue ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      onTap: onTap,
    );
  }
}
