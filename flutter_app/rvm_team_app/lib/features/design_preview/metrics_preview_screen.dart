import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/team_permissions.dart';
import '../../bloc/connectivity_bloc.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../bloc/team_modules_bloc.dart';
import '../../data/repositories/crm_repository.dart';
import '../../data/repositories/hod_repository.dart';
import '../../data/repositories/my_attendance_repository.dart';
import '../../data/repositories/team_stage2_repository.dart';
import '../../domain/attendance_models.dart';
import '../../domain/ess_models.dart';
import '../../domain/models.dart';
import '../../domain/quiz_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../features/crm/bloc/crm_blocs.dart';
import '../../features/my_team/bloc/team_today_bloc.dart';
import '../../features/scorecards/score_state.dart';
import '../../injection.dart';
import '../../router/module_routes.dart';
import '../../widgets/metric_kit.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart' hide TeamMetricTile;

/// `/dev/metrics` — the #157 metric components on real data (team_app #157,
/// build plan M3). Debug builds only: the router registers it behind
/// `!kReleaseMode`, and Me shows the way in from its Developer section.
///
/// It does not add an API. Each section reads a repository or bloc the app
/// already has:
///
/// - the punch month from `GET /api/hr/my-attendance`, tallied from `days[]`
///   as `punch_screen.dart` does, with the previous month requested once for
///   the "vs last month" line;
/// - My Team today from the ESS `GET /team/today` (no previous value exists,
///   so no change line);
/// - the CRM dialer's counts from `GET /api/crm/dialer/home` (no change line);
/// - the HOD KPIs from `GET /api/hod/overview`, a ring only where the server
///   says `available`, with last month's KPIs requested once for its change
///   lines;
/// - the approvals counts from the existing approvals summary (no change
///   line);
/// - the scorecard grid from `GET /api/team/scorecards/me` and the
///   leaderboard from `GET /api/crm/quiz/results`, in the server's own order.
///
/// A sign-in without a surface shows that section's empty state; a real
/// failure shows the kit error with Retry. Nothing here is used by another
/// screen until the CEO approves #157.
class MetricsPreviewScreen extends StatelessWidget {
  const MetricsPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final identity = context.watch<TeamAuthBloc>().state.identity;
    final role = identity?.role ?? AppRole.unknown;
    final attendanceOnly = identity?.attendance == true;
    final modules = context.watch<TeamModulesBloc>().state.modules.open;
    final accessible = accessibleTeamModules(
      role: role,
      attendance: attendanceOnly,
      granted: modules,
    );
    final perms = TeamPermissions.forRole(role);
    final window = _MonthWindow(DateTime.now());

    final access = _Access(
      punch: true,
      teamToday: !attendanceOnly,
      crm: !attendanceOnly && accessible.contains(TeamModule.crm),
      hod: !attendanceOnly && perms.canSeeHodWork,
      approvals: !attendanceOnly,
      scorecards: !attendanceOnly &&
          accessible.contains(TeamModule.scorecards),
      quiz: !attendanceOnly && accessible.contains(TeamModule.crm),
    );

    return MultiBlocProvider(
      providers: [
        BlocProvider<_CurrentPunchMonth>(
          create: (_) => _CurrentPunchMonth(() => getIt<MyAttendanceRepository>()
              .myAttendance(month: window.current))
            ..add(const LoadRequested()),
        ),
        BlocProvider<_PreviousPunchMonth>(
          create: (_) => _PreviousPunchMonth(() => getIt<MyAttendanceRepository>()
              .myAttendance(month: window.previous))
            ..add(const LoadRequested()),
        ),
        if (access.teamToday)
          BlocProvider<TeamTodayBloc>(
            create: (_) =>
                getIt<TeamTodayBloc>()..add(const TeamTodayLoadRequested()),
          ),
        if (access.crm)
          BlocProvider<CrmHomeBloc>(
            create: (_) =>
                CrmHomeBloc(getIt<CrmRepository>())..add(const CrmHomeLoadRequested()),
          ),
        if (access.hod) ...[
          BlocProvider<_CurrentHod>(
            create: (_) => _CurrentHod(() =>
                getIt<HodRepository>().overview(month: window.current))
              ..add(const LoadRequested()),
          ),
          BlocProvider<_PreviousHod>(
            create: (_) => _PreviousHod(() =>
                getIt<HodRepository>().overview(month: window.previous))
              ..add(const LoadRequested()),
          ),
        ],
        if (access.approvals)
          BlocProvider<ApprovalsSummaryBloc>(
            create: (_) =>
                getIt<ApprovalsSummaryBloc>()..add(const LoadRequested()),
          ),
        if (access.scorecards)
          BlocProvider<LoadBloc<Scorecard>>(
            create: (_) => LoadBloc<Scorecard>(
                () => getIt<TeamStage2Repository>().myScorecard())
              ..add(const LoadRequested()),
          ),
        if (access.quiz)
          BlocProvider<LoadBloc<QuizResults>>(
            create: (_) => LoadBloc<QuizResults>(
                () => getIt<CrmRepository>().quizResults(
                      from: window.monthStart,
                      to: window.today,
                    ))
              ..add(const LoadRequested()),
          ),
      ],
      child: _MetricsBody(window: window, access: access),
    );
  }
}

/// What the signed-in person may see. A false entry shows the empty state
/// and makes no request.
class _Access {
  const _Access({
    required this.punch,
    required this.teamToday,
    required this.crm,
    required this.hod,
    required this.approvals,
    required this.scorecards,
    required this.quiz,
  });

  final bool punch;
  final bool teamToday;
  final bool crm;
  final bool hod;
  final bool approvals;
  final bool scorecards;
  final bool quiz;
}

class _MetricsBody extends StatelessWidget {
  const _MetricsBody({required this.window, required this.access});

  final _MonthWindow window;
  final _Access access;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Metric components')),
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.md),
        children: [
          TeamCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.science_outlined, color: p.text, size: 22),
                const SizedBox(width: RvmSpacing.s3),
                Expanded(
                  child: Text(
                    'Design preview (#157). These components are built and '
                    'waiting for the CEO’s approval; no other screen uses '
                    'them yet. Every number below is the server’s.',
                    style: RvmType.bodySm.copyWith(color: p.text),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.lg),
          _Section(
            title: 'Punch month',
            note: 'GET /api/hr/my-attendance; days[] tallied like Punch. '
                'The change line is real: the previous month is requested '
                'once. No cooldown threshold exists yet, so its chip never '
                'turns red.',
            child: _PunchSection(window: window, enabled: access.punch),
          ),
          _Section(
            title: 'My Team today',
            note: 'ESS GET /team/today. There is no previous-period value, '
                'so the tiles have no change line.',
            child: access.teamToday
                ? const _TeamTodaySection()
                : const _Denied(
                    'My Team today is not open to an attendance-only sign-in.'),
          ),
          _Section(
            title: 'CRM today',
            note: 'GET /api/crm/dialer/home. Current values only; no change '
                'line.',
            child: access.crm
                ? const _CrmSection()
                : const _Denied('The CRM is not open to this sign-in.'),
          ),
          _Section(
            title: 'HOD KPIs',
            note: 'GET /api/hod/overview, a ring only where the server says '
                'available. Last month is requested once for the change '
                'lines; the app sets no threshold.',
            child: access.hod
                ? _HodSection(window: window)
                : const _Denied(
                    'Faculty Development is not open to this sign-in.'),
          ),
          _Section(
            title: 'Approvals',
            note: 'The existing approvals summary (ESS inbox plus the '
                'Scheduler leave queue). Current counts only; no change '
                'line.',
            child: access.approvals
                ? const _ApprovalsSection()
                : const _Denied(
                    'Approvals are not open to an attendance-only sign-in.'),
          ),
          _Section(
            title: 'Scorecard grid',
            note: 'GET /api/team/scorecards/me, rows as the server sends '
                'them, states from the server (never worked out here).',
            child: access.scorecards
                ? const _ScorecardSection()
                : const _Denied(
                    'Scorecards are not open to this sign-in.'),
          ),
          _Section(
            title: 'Leaderboard',
            note: 'GET /api/crm/quiz/results, the server’s order (the app '
                'never re-sorts). Accuracy over this month.',
            child: access.quiz
                ? _LeaderboardSection(window: window)
                : const _Denied('The quiz is not open to this sign-in.'),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(
            'Motion: the count is 600 ms, the ring 700 ms, the bar 600 ms, '
            'on the kit easing; they play on first view and on a change, '
            'never on a rebuild, and jump to the end under reduce motion.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.note,
    required this.child,
  });

  final String title;
  final String note;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: RvmSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: 2),
          Text(note, style: RvmType.caption.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.s3),
          child,
        ],
      ),
    );
  }
}

class _Denied extends StatelessWidget {
  const _Denied(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => AppEmpty(
        message: message,
        icon: Icons.lock_outline_rounded,
      );
}

Widget _skeleton() => const TeamSkeletonPulse(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamSkeleton.line(widthFactor: 0.35),
          SizedBox(height: RvmSpacing.sm),
          TeamSkeleton.card(height: 72),
        ],
      ),
    );

Widget _error(Failure? failure, VoidCallback retry) => AppError(
      message: failure?.message ?? 'Could not load this section.',
      onRetry: retry,
    );

bool _deniedFailure(Failure? failure) =>
    failure is ForbiddenFailure ||
    failure is ModuleUnavailableFailure;

/// The punch month: four counts with a real "vs last month" line, the punch
/// cooldown chip and the four status chips.
class _PunchSection extends StatelessWidget {
  const _PunchSection({required this.window, required this.enabled});

  final _MonthWindow window;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return const _Denied('Punch is not open to this sign-in.');
    }
    return BlocBuilder<_CurrentPunchMonth, LoadState<MyAttendance>>(
      builder: (context, current) {
        if (current.isLoading && current.data == null) return _skeleton();
        final data = current.data;
        if (data == null) {
          if (current.status == LoadStatus.failure) {
            if (_deniedFailure(current.failure)) {
              return const _Denied('Punch is not open to this sign-in.');
            }
            return _error(
              current.failure,
              () => context
                  .read<_CurrentPunchMonth>()
                  .add(const LoadRefreshed()),
            );
          }
          return const AppEmpty(
            message: 'No attendance recorded this month yet.',
            icon: Icons.event_busy_outlined,
          );
        }
        if (!data.linked) {
          return AppEmpty(
            message: data.message ?? 'Punch is not linked for this sign-in.',
            icon: Icons.link_off_rounded,
          );
        }
        if (data.days.isEmpty) {
          return const AppEmpty(
            message: 'No attendance recorded this month yet.',
            icon: Icons.event_busy_outlined,
          );
        }
        return BlocBuilder<_PreviousPunchMonth, LoadState<MyAttendance>>(
          builder: (context, previousState) {
            final previous = previousState.data;
            final currentTally = _MonthTally.of(data.days);
            final previousTally = previous?.linked == true
                ? _MonthTally.of(previous!.days)
                : null;
            final online = context.watch<ConnectivityBloc>().state.online;
            final branch = data.branch;
            final device = data.device;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MetricGrid(tiles: [
                  TeamMetricTile(
                    value: currentTally.present,
                    label: 'Present',
                    tone: TeamPillTone.success,
                    change: previousTally == null
                        ? null
                        : TeamMetricChange(
                            previous: previousTally.present,
                            period: window.previousName,
                          ),
                  ),
                  TeamMetricTile(
                    value: currentTally.halfDay,
                    label: 'Half-day',
                    tone: TeamPillTone.warning,
                    change: previousTally == null
                        ? null
                        : TeamMetricChange(
                            previous: previousTally.halfDay,
                            period: window.previousName,
                          ),
                  ),
                  TeamMetricTile(
                    value: currentTally.absent,
                    label: 'Absent',
                    tone: TeamPillTone.danger,
                    change: previousTally == null
                        ? null
                        : TeamMetricChange(
                            previous: previousTally.absent,
                            period: window.previousName,
                          ),
                  ),
                  TeamMetricTile(
                    value: currentTally.off,
                    label: 'Off-days',
                    tone: TeamPillTone.info,
                    change: previousTally == null
                        ? null
                        : TeamMetricChange(
                            previous: previousTally.off,
                            period: window.previousName,
                          ),
                  ),
                ]),
                if (previousState.status == LoadStatus.failure) ...[
                  const SizedBox(height: RvmSpacing.sm),
                  Text(
                    'Last month could not be loaded, so there are no change '
                    'lines.',
                    style: RvmType.caption
                        .copyWith(color: context.palette.textMuted),
                  ),
                ],
                const SizedBox(height: RvmSpacing.md),
                if (data.today?.nextPunchAt != null &&
                    data.today!.nextPunchAt!.isAfter(DateTime.now()))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TeamCountdownChip(
                      until: data.today!.nextPunchAt!,
                      label: 'Next punch in',
                    ),
                  ),
                const SizedBox(height: RvmSpacing.md),
                TeamStatusChips.punch(
                  online: online,
                  thisPhone: device?.thisPhone,
                  canRegister: device?.canRegister ?? false,
                  maxAccuracyMeters: data.rules?.maxAccuracyM,
                  radiusMeters: branch?.radiusM,
                  geofenceConfigured: branch?.configured ?? false,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TeamTodaySection extends StatelessWidget {
  const _TeamTodaySection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TeamTodayBloc, TeamTodayState>(
      builder: (context, state) {
        final data = state.data;
        if (state.status == LoadStatus.loading && data == null) {
          return _skeleton();
        }
        if (data == null) {
          if (state.status == LoadStatus.failure) {
            if (_deniedFailure(state.failure)) {
              return const _Denied(
                  'My Team today is not open to this sign-in.');
            }
            return _error(
              state.failure,
              () => context
                  .read<TeamTodayBloc>()
                  .add(const TeamTodayLoadRequested()),
            );
          }
          return const AppEmpty(
            message: 'No team today for this sign-in.',
            icon: Icons.groups_outlined,
          );
        }
        if (!data.hasRoster) {
          return const AppEmpty(
            message: 'No team roster for this sign-in.',
            icon: Icons.groups_outlined,
          );
        }
        return _MetricGrid(tiles: [
          TeamMetricTile(value: data.all, label: 'All', tone: TeamPillTone.info),
          TeamMetricTile(
              value: data.notIn,
              label: 'Not in',
              tone: TeamPillTone.warning),
          TeamMetricTile(
              value: data.late,
              label: 'Late',
              tone: TeamPillTone.warning),
          TeamMetricTile(
              value: data.onLeave,
              label: 'On leave',
              tone: TeamPillTone.info),
        ]);
      },
    );
  }
}

class _CrmSection extends StatelessWidget {
  const _CrmSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CrmHomeBloc, CrmHomeState>(
      builder: (context, state) {
        final home = state.home;
        if (state.loading && home == null) return _skeleton();
        if (home == null) {
          if (state.failure != null) {
            if (_deniedFailure(state.failure)) {
              return const _Denied('The CRM is not open to this sign-in.');
            }
            return _error(
              state.failure,
              () => context.read<CrmHomeBloc>().add(const CrmHomeRefreshed()),
            );
          }
          return const AppEmpty(
            message: 'No CRM counts for this sign-in.',
            icon: Icons.phone_outlined,
          );
        }
        return _MetricGrid(tiles: [
          TeamMetricTile(
              value: home.followupsDueToday,
              label: 'Follow-ups today',
              tone: TeamPillTone.warning),
          TeamMetricTile(
              value: home.missed, label: 'Missed', tone: TeamPillTone.danger),
          TeamMetricTile(
              value: home.callbacksWaiting,
              label: 'Callbacks waiting',
              tone: TeamPillTone.info),
        ]);
      },
    );
  }
}

/// The five HOD KPIs in the server's order, each with a ring only when the
/// server marks it available. Its change line comes from the previous
/// month's overview.
class _HodSection extends StatelessWidget {
  const _HodSection({required this.window});

  final _MonthWindow window;

  static const _order = [
    ('skill_matrix_completion', 'Skill matrix'),
    ('one_on_one_coverage', 'One-on-one coverage'),
    ('interview_verdict_sla', 'Interview verdict SLA'),
    ('upskilling_target_met', 'Upskilling target met'),
    ('summary_submission', 'Summary submission'),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<_CurrentHod, LoadState<HodOverview>>(
      builder: (context, state) {
        final data = state.data;
        if (state.isLoading && data == null) return _skeleton();
        if (data == null) {
          if (state.status == LoadStatus.failure) {
            if (_deniedFailure(state.failure)) {
              return const _Denied(
                  'Faculty Development is not open to this sign-in.');
            }
            return _error(
              state.failure,
              () =>
                  context.read<_CurrentHod>().add(const LoadRefreshed()),
            );
          }
          return const AppEmpty(
            message: 'No HOD KPIs for this sign-in.',
            icon: Icons.insights_outlined,
          );
        }
        if (data.kpis.isEmpty) {
          return const AppEmpty(
            message: 'The server sent no KPIs for this month.',
            icon: Icons.insights_outlined,
          );
        }
        return BlocBuilder<_PreviousHod, LoadState<HodOverview>>(
          builder: (context, previousState) {
            final previous = previousState.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (key, label) in _order)
                  if (data.kpis[key] case final kpi?) ...[
                    _KpiCard(
                      label: label,
                      kpi: kpi,
                      previous: previous?.kpis[key],
                      previousPeriod: window.previousName,
                    ),
                    const SizedBox(height: RvmSpacing.sm),
                  ],
                if (previousState.status == LoadStatus.failure)
                  Text(
                    'Last month could not be loaded, so there are no change '
                    'lines.',
                    style: RvmType.caption
                        .copyWith(color: context.palette.textMuted),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.kpi,
    required this.previous,
    required this.previousPeriod,
  });

  final String label;
  final HodKpi kpi;
  final HodKpi? previous;
  final String previousPeriod;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fraction = kpi.fraction;
    final value = kpi.value;
    final change = _change();
    final mono = RvmType.label.copyWith(
      fontFamily: RvmType.monoFamily,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: p.text,
    );
    return TeamCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (fraction != null && value != null)
            RvmProgressRing(
              value: fraction,
              size: 64,
              strokeWidth: 7,
              state: RvmMetricState.info,
              semanticsLabel: label,
              child: RvmCountUpText(
                value,
                format: const RvmCountFormat.percent(decimals: 1),
                style: mono,
              ),
            )
          else
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: p.surface2,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.remove_rounded,
                  color: p.info, size: 22),
            ),
          const SizedBox(width: RvmSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 2),
                if (kpi.available)
                  Text(
                    '${kpi.numerator} of ${kpi.denominator}',
                    style: RvmType.caption.copyWith(color: p.textMuted),
                  )
                else
                  Text(
                    kpi.reason ?? 'Not available for this period',
                    style: RvmType.caption.copyWith(color: p.textMuted),
                  ),
                if (change != null) ...[
                  const SizedBox(height: RvmSpacing.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        switch (change.direction(value!)) {
                          > 0 => Icons.arrow_upward_rounded,
                          < 0 => Icons.arrow_downward_rounded,
                          _ => Icons.remove_rounded,
                        },
                        size: MediaQuery.textScalerOf(context).scale(14),
                        color: p.textMuted,
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          change.describe(value),
                          style: RvmType.caption.copyWith(color: p.textMuted),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  TeamMetricChange? _change() {
    final prev = previous;
    if (prev == null ||
        !prev.available ||
        !kpi.available ||
        prev.value == null ||
        kpi.value == null) {
      return null;
    }
    return TeamMetricChange(
      previous: prev.value!,
      period: previousPeriod,
      unit: ' pts',
    );
  }
}

class _ApprovalsSection extends StatelessWidget {
  const _ApprovalsSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ApprovalsSummaryBloc, LoadState<ApprovalsSummary>>(
      builder: (context, state) {
        final data = state.data;
        if (state.isLoading && data == null) return _skeleton();
        if (data == null) {
          if (state.status == LoadStatus.failure) {
            return _error(
              state.failure,
              () => context
                  .read<ApprovalsSummaryBloc>()
                  .add(const LoadRefreshed()),
            );
          }
          return const AppEmpty(
            message: 'Nothing is waiting on this sign-in.',
            icon: Icons.task_alt_rounded,
          );
        }
        if (data.pending == 0 &&
            data.pendingPhones == 0 &&
            !data.canApproveLeave) {
          return const AppEmpty(
            message: 'Nothing is waiting on this sign-in.',
            icon: Icons.task_alt_rounded,
          );
        }
        return _MetricGrid(tiles: [
          TeamMetricTile(
              value: data.pending,
              label: 'Pending',
              tone: TeamPillTone.warning),
          TeamMetricTile(
              value: data.pendingPhones,
              label: 'Phones to approve',
              tone: TeamPillTone.info),
        ]);
      },
    );
  }
}

class _ScorecardSection extends StatelessWidget {
  const _ScorecardSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadBloc<Scorecard>, LoadState<Scorecard>>(
      builder: (context, state) {
        final card = state.data;
        if (state.isLoading && card == null) return _skeleton();
        if (card == null) {
          if (state.status == LoadStatus.failure) {
            if (_deniedFailure(state.failure)) {
              return const _Denied('Scorecards are not open to this sign-in.');
            }
            return _error(
              state.failure,
              () => context
                  .read<LoadBloc<Scorecard>>()
                  .add(const LoadRefreshed()),
            );
          }
          return const AppEmpty(
            message: 'No scorecard for this sign-in.',
            icon: Icons.scoreboard_outlined,
          );
        }
        if (card.branches.isEmpty) {
          return const AppEmpty(
            message: 'The server sent no scorecard rows.',
            icon: Icons.scoreboard_outlined,
          );
        }
        return TeamScorecardGrid(
          rows: [
            for (final branch in card.branches)
              TeamScoreRow(
                name: branch.name,
                cells: [
                  for (final number in branch.numbers)
                    TeamScoreCell(
                      label: number.label,
                      value: number.available ? number.value : null,
                      format: _scoreFormat(number),
                      state: parseScoreState(number.state),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

RvmCountFormat _scoreFormat(ScoreNumber number) => switch (number.unit) {
      'paise' => const RvmCountFormat.paise(),
      'pct' => const RvmCountFormat.percent(decimals: 1),
      _ => const RvmCountFormat.integer(),
    };

class _LeaderboardSection extends StatelessWidget {
  const _LeaderboardSection({required this.window});

  final _MonthWindow window;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadBloc<QuizResults>, LoadState<QuizResults>>(
      builder: (context, state) {
        final results = state.data;
        if (state.isLoading && results == null) return _skeleton();
        if (results == null) {
          if (state.status == LoadStatus.failure) {
            if (_deniedFailure(state.failure)) {
              return const _Denied('The quiz is not open to this sign-in.');
            }
            return _error(
              state.failure,
              () => context
                  .read<LoadBloc<QuizResults>>()
                  .add(const LoadRefreshed()),
            );
          }
          return AppEmpty(
            message: 'No quiz results for ${window.monthName}.',
            icon: Icons.leaderboard_outlined,
          );
        }
        if (results.people.isEmpty) {
          return AppEmpty(
            message: 'No quiz results for ${window.monthName}.',
            icon: Icons.leaderboard_outlined,
          );
        }
        return TeamCard(
          padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.s3),
          child: Column(
            children: [
              for (final (index, person) in results.people.indexed)
                TeamLeaderboardRow(
                  rank: index + 1,
                  name: person.name,
                  value: person.accuracy,
                  fraction: (person.accuracy ?? 0) / 100,
                  format: const RvmCountFormat.percent(decimals: 1),
                  subtitle:
                      '${person.answered} answered · ${person.missed} missed',
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The four counts of a month's `days[]`, as Punch tallies them.
class _MonthTally {
  const _MonthTally({
    required this.present,
    required this.halfDay,
    required this.absent,
    required this.off,
  });

  final int present;
  final int halfDay;
  final int absent;
  final int off;

  factory _MonthTally.of(List<AttendanceMonthDay> days) {
    var present = 0, half = 0, absent = 0, off = 0;
    for (final day in days) {
      switch (day.status) {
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
    return _MonthTally(
        present: present, halfDay: half, absent: absent, off: off);
  }
}

/// The metric tiles in as many columns as fit: two on a phone at the normal
/// text size, one at large text. Each line's tiles are one height.
class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final columns = scale >= 1.6 ? 1 : 2;
    const gap = RvmSpacing.sm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < tiles.length; start += columns) ...[
          if (start > 0) const SizedBox(height: gap),
          Row(
            // Not IntrinsicHeight: the count's FittedBox/Align cannot answer
            // a dry baseline. A tile's change line makes its row taller;
            // the next row starts below it.
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = start;
                  i < start + columns && i < tiles.length;
                  i++) ...[
                if (i > start) const SizedBox(width: gap),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// The current and previous month keys, and the words for them.
class _MonthWindow {
  _MonthWindow(DateTime now)
      : current = _key(now),
        previous = _key(DateTime(now.year, now.month - 1)),
        previousName = _name(DateTime(now.year, now.month - 1)),
        monthName = _name(now),
        monthStart = _date(now.year, now.month, 1),
        today = _date(now.year, now.month, now.day);

  final String current;
  final String previous;
  final String previousName;
  final String monthName;
  final String monthStart;
  final String today;

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}';

  static String _date(int year, int month, int day) =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  static String _name(DateTime d) => const [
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
      ][d.month - 1];
}

// Distinct types for the two months, so both can be provided and read
// without one shadowing the other.
class _CurrentPunchMonth extends LoadBloc<MyAttendance> {
  // LoadBloc's fetch parameter is private, so a super parameter cannot name it.
  // ignore: use_super_parameters
  _CurrentPunchMonth(Future<MyAttendance> Function() fetch) : super(fetch);
}

class _PreviousPunchMonth extends LoadBloc<MyAttendance> {
  // LoadBloc's fetch parameter is private, so a super parameter cannot name it.
  // ignore: use_super_parameters
  _PreviousPunchMonth(Future<MyAttendance> Function() fetch) : super(fetch);
}

class _CurrentHod extends LoadBloc<HodOverview> {
  // LoadBloc's fetch parameter is private, so a super parameter cannot name it.
  // ignore: use_super_parameters
  _CurrentHod(Future<HodOverview> Function() fetch) : super(fetch);
}

class _PreviousHod extends LoadBloc<HodOverview> {
  // LoadBloc's fetch parameter is private, so a super parameter cannot name it.
  // ignore: use_super_parameters
  _PreviousHod(Future<HodOverview> Function() fetch) : super(fetch);
}
