import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/crm_performance_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_performance_shared.dart';
import 'crm_refresh.dart';
import 'crm_shared.dart';

/// The two cards the CRM home shows under the dialer block (team_app #159):
/// the caller's own scores and the small combined leaderboard, with one
/// This week / Last week / This month toggle for both. The numbers refresh
/// when the home is shown, every 60 seconds while it is in front, and at once
/// when a call form is saved (through [CrmRefreshBus]); a failed refresh keeps
/// the last numbers. A card the server has hidden
/// (`installed: false`, `on_roster: false`, `scores: null`, a `404`) is not
/// drawn, and no verdict, pass mark or pass/fail colour is ever shown.
class CrmPerformanceCards extends StatefulWidget {
  const CrmPerformanceCards({super.key});

  @override
  State<CrmPerformanceCards> createState() => _CrmPerformanceCardsState();
}

class _CrmPerformanceCardsState extends State<CrmPerformanceCards>
    with CrmRefreshTimerMixin {
  int _period = 0;
  bool _loaded = false;
  CrmPerformanceMe? _me;
  CrmPerformanceLeaderboard? _leaderboard;

  /// A saved call reloads the scores at once, even while the home is covered
  /// by the call form and its 60-second timer is paused.
  CrmRefreshBus? _refreshBus;
  int _seenRevision = 0;

  @override
  Duration get refreshInterval => const Duration(seconds: 60);

  @override
  void initState() {
    super.initState();
    _refreshBus = crmRefreshBusOrNull();
    _seenRevision = _refreshBus?.revision ?? 0;
    _refreshBus?.addListener(_onCallSaved);
    _load();
  }

  @override
  void dispose() {
    _refreshBus?.removeListener(_onCallSaved);
    super.dispose();
  }

  void _onCallSaved() {
    final bus = _refreshBus;
    if (!mounted || bus == null || bus.revision == _seenRevision) return;
    _seenRevision = bus.revision;
    _load(silent: true);
  }

  @override
  void onRefreshTick() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) {
      if (mounted && !_loaded) setState(() => _loaded = true);
      return;
    }
    final period = crmPeriodWires[_period];
    CrmPerformanceMe? me;
    CrmPerformanceLeaderboard? board;
    // The call is inside the try too, so a test's unstubbed repository (which
    // throws before it returns a Future) hides the cards instead of failing
    // the whole CRM home.
    try {
      me = await repo.performanceMe(period: period);
    } catch (_) {
      me = null;
    }
    try {
      board = await repo.performanceLeaderboard(period: period);
    } catch (_) {
      board = null;
    }
    if (!mounted) return;
    setState(() {
      _loaded = true;
      if (me != null) _me = me;
      if (board != null) _leaderboard = board;
    });
  }

  Future<void> _select(int index) async {
    if (index == _period) return;
    setState(() {
      _period = index;
      _me = null;
      _leaderboard = null;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final board = _leaderboard;
    // A local non-null value, so every reader (including an IDE that does not
    // promote through a boolean) sees the null check directly.
    final myScores = me != null && me.visible ? me : null;
    final leaderboard = board != null && board.visible ? board : null;
    final leaderboardMe = leaderboard?.me;
    if (_loaded && myScores == null && leaderboard == null) {
      return const SizedBox.shrink();
    }
    if (!_loaded) {
      return const Padding(
        padding: EdgeInsets.only(bottom: RvmSpacing.md),
        child: TeamSkeleton.card(),
      );
    }
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TeamSegmentedTabs(
          labels: crmPeriodLabels,
          selectedIndex: _period,
          onChanged: _select,
        ),
        const SizedBox(height: RvmSpacing.sm),
        if (myScores != null)
          Padding(
            padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
            child: TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('My scores',
                            style: RvmType.h3.copyWith(color: p.text)),
                      ),
                      if (myScores.period.from != null &&
                          myScores.period.to != null)
                        CrmPerfNote(
                          text: '${crmShortDate(myScores.period.from)} – '
                              '${crmShortDate(myScores.period.to)}',
                        ),
                    ],
                  ),
                  const SizedBox(height: RvmSpacing.sm),
                  CrmScoreRow(
                      label: 'Quiz',
                      pct: myScores.quiz?.pct,
                      n: myScores.quiz?.n),
                  CrmScoreRow(
                      label: 'One-on-one',
                      pct: myScores.oneOnOne?.pct,
                      n: myScores.oneOnOne?.n),
                  CrmScoreRow(
                      label: 'Calling',
                      pct: myScores.calling?.pct,
                      n: myScores.calling?.n),
                  Divider(color: p.border, height: RvmSpacing.lg),
                  CrmScoreRow(
                      label: 'Combined',
                      pct: myScores.combined?.pct,
                      n: myScores.combined?.n),
                ],
              ),
            ),
          ),
        if (leaderboard != null)
          Padding(
            padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
            child: TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Leaderboard',
                      style: RvmType.h3.copyWith(color: p.text)),
                  const SizedBox(height: RvmSpacing.sm),
                  if (leaderboard.rows.isEmpty)
                    const CrmPerfNote(text: 'No one is ranked yet.')
                  else
                    for (final row in leaderboard.rows.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                row.rank?.toString() ?? crmPerfNoValue,
                                style:
                                    RvmType.label.copyWith(color: p.textMuted),
                              ),
                            ),
                            Expanded(
                              child: Text(row.name,
                                  style: RvmType.body.copyWith(color: p.text)),
                            ),
                            Text(crmPct(row.pct),
                                style: RvmType.label.copyWith(color: p.text)),
                          ],
                        ),
                      ),
                  Divider(color: p.border, height: RvmSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: Text('You',
                            style: RvmType.body.copyWith(
                                fontWeight: FontWeight.w700, color: p.text)),
                      ),
                      Text(
                        leaderboardMe != null && leaderboardMe.ranked
                            ? 'Rank ${leaderboardMe.rank} · '
                                '${crmPct(leaderboardMe.pct)}'
                            : 'Not ranked yet',
                        style: RvmType.bodySm.copyWith(color: p.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// `/crm/training` — the caller's weekly one-on-one and training schedule
/// (team_app #159). Numbers and times only: no notes, trainer remarks or
/// scores. A 7 / 30 day toggle; a meeting link opens in the browser. The
/// router wraps this screen in the existing [SecureScope].
class CrmMyScheduleScreen extends StatefulWidget {
  const CrmMyScheduleScreen({super.key});

  @override
  State<CrmMyScheduleScreen> createState() => _CrmMyScheduleScreenState();
}

class _CrmMyScheduleScreenState extends State<CrmMyScheduleScreen> {
  int _days = 7;
  bool _loading = true;
  Failure? _failure;
  CrmMySchedule? _schedule;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) {
      setState(() {
        _loading = false;
        _failure = const UnknownFailure(
            'The Sales CRM is not available in this build.');
      });
      return;
    }
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final schedule = await repo.mySchedule(days: _days);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _schedule = schedule;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Future<void> _select(int index) async {
    final days = index == 0 ? 7 : 30;
    if (days == _days) return;
    setState(() => _days = days);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('My schedule'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            disabledColor: context.palette.shellMuted,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading && _schedule == null) {
      return const AppLoading(label: 'Loading your schedule…');
    }
    final failure = _failure;
    if (failure != null) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    final schedule = _schedule;
    if (schedule == null) {
      return const SizedBox.shrink();
    }
    if (!schedule.installed) {
      return const AppEmpty(
          message: crmPerfNotSetUp, icon: Icons.event_repeat_outlined);
    }
    if (!schedule.onRoster) {
      return const AppEmpty(
          message: 'You are not on the performance roster yet.',
          icon: Icons.event_repeat_outlined);
    }
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.md),
      children: [
        TeamSegmentedTabs(
          labels: const ['7 days', '30 days'],
          selectedIndex: _days == 7 ? 0 : 1,
          onChanged: _select,
        ),
        const SizedBox(height: RvmSpacing.md),
        _section(
          title: 'Weekly one-on-one',
          child: schedule.weeklySlot == null
              ? const CrmPerfNote(text: 'No weekly slot yet.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line('Day', schedule.weeklySlot!.weekdayName),
                    _line('Time', schedule.weeklySlot!.time),
                    _line('Length', crmMinutes(schedule.weeklySlot!.minutes)),
                    _line('Mode', crmModeLabel(schedule.weeklySlot!.mode)),
                  ],
                ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _section(
          title: 'Next one-on-one',
          child: schedule.nextOneOnOne == null
              ? const CrmPerfNote(text: 'Nothing booked yet.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _line('When', _nextWhen(schedule.nextOneOnOne!)),
                    _line('Length', crmMinutes(schedule.nextOneOnOne!.minutes)),
                    _line('Mode', crmModeLabel(schedule.nextOneOnOne!.mode)),
                    if (schedule.nextOneOnOne!.link != null)
                      _linkRow(schedule.nextOneOnOne!.link!),
                  ],
                ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        _section(
          title: 'Upcoming training',
          child: schedule.sessions.isEmpty
              ? const CrmPerfNote(text: 'No training is scheduled.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < schedule.sessions.length; i++) ...[
                      if (i > 0)
                        Divider(
                            color: context.palette.border,
                            height: RvmSpacing.lg),
                      _session(schedule.sessions[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _section({required String title, required Widget child}) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          child,
        ],
      ),
    );
  }

  Widget _line(String label, String? value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child:
                Text(label, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ),
          Expanded(
            child: Text(value ?? crmPerfNoValue,
                style: RvmType.body.copyWith(color: p.text)),
          ),
        ],
      ),
    );
  }

  String _nextWhen(CrmNextOneOnOne next) => crmDateTime(next.at);

  Widget _linkRow(String link) {
    final p = context.palette;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => launchUrl(
          Uri.tryParse(link) ?? Uri(),
          mode: LaunchMode.externalApplication,
        ),
        icon: const Icon(Icons.open_in_new_rounded, size: 18),
        label: Text('Join online',
            style: RvmType.bodySm.copyWith(color: p.primary)),
      ),
    );
  }

  Widget _session(CrmTrainingSession session) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(session.topic,
            style: RvmType.body
                .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: RvmSpacing.xs),
        Text(
          [
            crmDateTime(session.at),
            crmModeLabel(session.mode),
            if (session.place != null) session.place!,
          ].where((part) => part != crmPerfNoValue).join(' · '),
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
        if (session.link != null) _linkRow(session.link!),
      ],
    );
  }
}
