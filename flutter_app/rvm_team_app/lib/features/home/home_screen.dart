import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../my_team/colleague_profile_sheet.dart';
import '../shell/open_modules.dart';
import '../shell/tile_registry.dart';
import '../work/wfh_sheet.dart';
import '../../domain/attendance_models.dart';
import '../../domain/ess_models.dart';
import '../../domain/models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../attendance/bloc/punch_bloc.dart';

/// The Home tab, hand-drawn in rvm-ds@1 (team_app #156; kit team.home):
/// the dark hero with the logo, the one bell, the avatar, the name, the
/// role pill and the centre; then the cards of [homeCardRegistry] in its
/// order, on the white work area 20 from the edges and 16 apart. A pull
/// reloads every card's data ([HomeRefresh]).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeRefresh _refresh = HomeRefresh();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<TeamAuthBloc, TeamAuthState>(
      builder: (context, auth) {
        // Sign-out clears the token before the router has swapped this screen
        // for the login form. Do not build the cards in that frame: each card
        // creates a blóc, so building them would fire requests with no session
        // and draw 401s after the person has already signed out.
        if (auth.status != TeamAuthStatus.authenticated) {
          return const SizedBox.shrink();
        }
        final identity = auth.identity;
        final viewer = TeamViewer(
          role: identity?.role ?? AppRole.unknown,
          attendance: identity?.attendance == true,
          modules: openTeamModules(),
        );
        final cards = homeCardsFor(viewer);
        return Scaffold(
          backgroundColor: p.bg,
          body: Column(
            children: [
              const OfflineBanner(),
              Expanded(
                child: NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    TeamCollapsingHeader(
                      contentHeight: _HomeHero.contentHeight,
                      title: (identity?.username?.trim().isNotEmpty == true
                          ? identity!.username!.trim()
                          : 'Home'),
                      // C01 + C02: one bell for the expanded hero and the
                      // collapsed bar. The kit's bell has no dot: the old
                      // one was always on, with no unread count behind it.
                      pinnedActions: [
                        TeamHeaderAction(
                          icon: Icons.notifications_none_rounded,
                          tooltip: 'Notifications',
                          onPressed: () => context.push('/notifications'),
                        ),
                      ],
                      expanded: _HomeHero(identity: identity),
                    ),
                  ],
                  body: _HomeRefreshScope(
                    refresh: _refresh,
                    child: RefreshIndicator(
                      onRefresh: _refresh.run,
                      child: ListView(
                        // A pull works even when the cards are shorter than
                        // the screen (few cards on a tall phone).
                        physics: const AlwaysScrollableScrollPhysics(),
                        // `.body{padding:var(--space-5);gap:var(--space-4)}`.
                        padding: const EdgeInsets.all(RvmSpacing.s5),
                        // The cards come from the Home registry
                        // (homeCardRegistry), which holds who sees each one.
                        // Each is kept alive once built (_KeptAlive).
                        children: [
                          for (var i = 0; i < cards.length; i++)
                            _KeptAlive(
                              key: ValueKey(cards[i]),
                              child: Padding(
                                // The interviews card often has nothing to
                                // show; it brings its own gap when it shows.
                                padding: EdgeInsets.only(
                                    top:
                                        i > 0 && cards[i] != HomeCard.interviews
                                            ? RvmSpacing.md
                                            : 0),
                                child: _homeCard(cards[i], viewer.perms),
                              ),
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
      },
    );
  }
}

/// Keeps a Home card, and the data it has loaded, for the life of Home. The
/// list builds its cards lazily, near the screen; without this a card
/// scrolled past the screen and the list's cache was disposed (its bloc
/// closed) and made again on the way back, asking the server again: a
/// second attendance call and GPS fix, the counts gone grey and back
/// (#156 review). The old Home held every card in one column, so none was
/// ever disposed.
class _KeptAlive extends StatefulWidget {
  const _KeptAlive({super.key, required this.child});
  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

Widget _homeCard(HomeCard card, TeamPermissions perms) => switch (card) {
      HomeCard.crm => const _CrmCard(),
      HomeCard.schedule => const _ScheduleCard(),
      HomeCard.offThisWeek => _OffThisWeekCard(),
      HomeCard.faculty => _FacultyCard(),
      HomeCard.hod => _HodCard(),
      HomeCard.priorityTasks => _PrioritySummaryCard(),
      HomeCard.interviews => _InterviewsCard(perms: perms),
      HomeCard.quickActions => _QuickActions(perms: perms),
      HomeCard.workFromHome => _WorkFromHomeCard(),
      HomeCard.announcements => _AnnouncementsSection(),
    };

// ── pull to refresh ───────────────────────────────────────────────────────

/// Home's pull-to-refresh (team_app #156: "Give Home's empty pull-to-refresh
/// a real refresh"; build plan section 4). Every card that shows server
/// data registers how to reload it while it is on screen; a pull reloads
/// them all at once and ends when every one has answered, or after
/// [timeout], so the indicator never spins on a request that hangs.
class HomeRefresh {
  final Map<Object, Future<void> Function()> _reloads = {};

  /// The longest a pull waits for the cards (each request has its own
  /// timeout as well; the cards keep loading past this).
  static const timeout = Duration(seconds: 20);

  /// How many cards a pull reloads now.
  int get length => _reloads.length;

  void _add(Object owner, Future<void> Function() reload) =>
      _reloads[owner] = reload;

  void _remove(Object owner) => _reloads.remove(owner);

  /// Reloads every registered card; completes when all have answered.
  Future<void> run() async {
    final answers = [
      for (final reload in _reloads.values.toList())
        Future<void>.sync(reload).catchError((Object _) {}),
    ];
    if (answers.isEmpty) return;
    await Future.wait(answers).timeout(timeout, onTimeout: () => const []);
  }
}

class _HomeRefreshScope extends InheritedWidget {
  const _HomeRefreshScope({required this.refresh, required super.child});

  final HomeRefresh refresh;

  static HomeRefresh? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HomeRefreshScope>()?.refresh;

  @override
  bool updateShouldNotify(_HomeRefreshScope oldWidget) =>
      oldWidget.refresh != refresh;
}

/// Puts [reload] on Home's pull-to-refresh while [child] is on screen.
class _ReloadsWithHome extends StatefulWidget {
  const _ReloadsWithHome({required this.reload, required this.child});

  /// Reloads the card's data, given the card's context; completes when the
  /// data has answered.
  final Future<void> Function(BuildContext context) reload;
  final Widget child;

  @override
  State<_ReloadsWithHome> createState() => _ReloadsWithHomeState();
}

class _ReloadsWithHomeState extends State<_ReloadsWithHome> {
  HomeRefresh? _refresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final refresh = _HomeRefreshScope.maybeOf(context);
    if (refresh == _refresh) return;
    _refresh?._remove(this);
    _refresh = refresh;
    refresh?._add(
        this, () => mounted ? widget.reload(context) : Future<void>.value());
  }

  @override
  void dispose() {
    _refresh?._remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Sends [reload] to [bloc] and completes when its state has [answered]
/// (or at once when the bloc is closed and answers nothing).
Future<void> _reloadBloc<S>(StateStreamable<S> bloc,
    {required void Function() reload, required bool Function(S) answered}) {
  final done =
      bloc.stream.firstWhere(answered).then<void>((_) {}, onError: (_) {});
  try {
    reload();
  } catch (_) {
    return Future.value();
  }
  return done;
}

/// A [LoadBloc] card's reload: `LoadRefreshed`, done when it is no longer
/// loading.
Future<void> _reloadLoad<T>(LoadBloc<T> bloc) => _reloadBloc(bloc,
    reload: () => bloc.add(const LoadRefreshed()),
    answered: (s) => s.status != LoadStatus.loading);

/// The schedule card's reload: the day and the distance, as on opening.
Future<void> _reloadPunch(PunchBloc bloc) => _reloadBloc(bloc,
    reload: () => bloc.add(const PunchLoadRequested(withDistance: true)),
    answered: (s) => s.status != LoadStatus.loading);

/// Whether a card's data is still on its way with nothing to show yet: its
/// skeleton then stands in for it.
bool _waiting(LoadStatus status, Object? data) =>
    data == null &&
    (status == LoadStatus.initial || status == LoadStatus.loading);

/// A card's text while its data is on its way: grey skeleton lines
/// (components.html `.sk`), [widths] of the width, pulsing while a request
/// is out ([pulse]); before the first request they stand still.
class _SkeletonLines extends StatelessWidget {
  const _SkeletonLines(
      {required this.widths, required this.pulse, this.height = 16});

  final List<double> widths;
  final bool pulse;
  final double height;

  @override
  Widget build(BuildContext context) {
    final lines = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widths.length; i++) ...[
          if (i > 0) const SizedBox(height: RvmSpacing.sm),
          TeamSkeleton.line(widthFactor: widths[i], height: height),
        ],
      ],
    );
    return pulse ? TeamSkeletonPulse(child: lines) : lines;
  }
}

// ── the hero ──────────────────────────────────────────────────────────────

/// team.home's hero (design.html `.hero`, 16 / 20 / 24 padding, rows 16
/// apart, bottom corners 26): the logo (72) top left and the bell's slot
/// top right (the header pins the one bell there), then the two-initial
/// avatar, the name as the h2, and the role pill with the centre in
/// shell-muted. The role stays in capitals (sales_role_issue50_test pins
/// "SALES EXECUTIVE"; the kit's sentence case waits on the designer).
class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.identity});
  final StaffIdentity? identity;

  /// Its height below the status bar at normal text: 16, the logo row (the
  /// bell's 48), 16, the name over the pill (26 + 24), 24. It grows past
  /// this when the text does (TeamCollapsingHeader measures it).
  static const contentHeight = RvmSpacing.md +
      RvmSize.tapMin +
      RvmSpacing.md +
      26 +
      TeamPill.height +
      RvmSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = identity?.username ?? 'Welcome';
    final role = appRoleLabel(identity?.role ?? AppRole.unknown).toUpperCase();
    final location = identity?.locationName;
    return TeamSummaryBlock(
      safeTop: true,
      padding: const EdgeInsets.fromLTRB(
          RvmSpacing.s5, RvmSpacing.md, RvmSpacing.s5, RvmSpacing.lg),
      children: [
        const Row(
          children: [
            TeamBrandMark(),
            Spacer(),
            SizedBox.square(dimension: RvmSize.tapMin),
          ],
        ),
        Row(
          children: [
            TeamAvatar(name: name.trim(), size: 48, twoInitials: true),
            // `.hstack{gap:var(--space-2)}`.
            const SizedBox(width: RvmSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TeamFitText(name,
                      style: RvmType.h2.copyWith(color: p.onShell)),
                  Wrap(
                    spacing: RvmSpacing.sm,
                    runSpacing: RvmSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TeamHeaderPill(label: role),
                      if (location != null && location.isNotEmpty)
                        Text(location,
                            style:
                                RvmType.caption.copyWith(color: p.shellMuted)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Sales CRM ─────────────────────────────────────────────────────────────

/// C03: the inverse card, full width: a 44 px tile in the orange fade with
/// the phone, the h3 and its line, the chevron (design.html `.card.inverse`).
class _CrmCard extends StatelessWidget {
  const _CrmCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      variant: TeamCardVariant.inverse,
      onTap: () => context.push('/crm'),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: p.primaryGradient,
              borderRadius: BorderRadius.circular(RvmRadius.md),
            ),
            child: Icon(Icons.call_outlined,
                size: RvmSize.iconMd, color: p.onPrimary),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamFitText('Sales CRM',
                    style: RvmType.h3.copyWith(color: p.onInverse)),
                TeamFitText('Start calling, follow-ups and your leads',
                    style: RvmType.bodySm.copyWith(color: p.onInverse)),
              ],
            ),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Icon(Icons.chevron_right_rounded,
              size: RvmSize.iconMd, color: p.onInverse),
        ],
      ),
    );
  }
}

// ── today's schedule ──────────────────────────────────────────────────────

/// The schedule card (design.html `[data-region=schedule]`): the caption and
/// the shift with the duty pill (the yellow good-news pill while on duty),
/// the sign-in time with "View logs" (C04), the punch button (C05) and the
/// distance with its refresh (C06).
class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) =>
          getIt<PunchBloc>()..add(const PunchLoadRequested(withDistance: true)),
      child: _ReloadsWithHome(
        reload: (context) => _reloadPunch(context.read<PunchBloc>()),
        child: BlocConsumer<PunchBloc, PunchState>(
          listenWhen: (a, b) => a.message != b.message,
          listener: (context, state) {
            final message = state.message;
            if (message != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(message)));
            }
          },
          builder: (context, state) {
            final data = state.data;
            if (state.failure == null && _waiting(state.status, data)) {
              return _ScheduleSkeleton(
                  pulse: state.status == LoadStatus.loading);
            }
            final today = data?.today;
            final shift = data?.shift;
            final onDuty = today?.punchedIn ?? false;
            final punches = today?.punches ?? const <AttendancePunch>[];
            final lastPunch = punches.isEmpty ? null : punches.last;
            final sessionStart = _sessionStart(today);
            final shiftText = (shift?.start != null && shift?.end != null)
                ? '${_prettyTime(shift?.start ?? '')} – ${_prettyTime(shift?.end ?? '')}'
                : 'Shift not set';
            final logged = sessionStart ?? today?.firstIn;
            return TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The caption and shift, the pill at the end; under them
                  // when large text leaves no room beside.
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: RvmSpacing.sm,
                    runSpacing: RvmSpacing.sm,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Today's schedule",
                              style:
                                  RvmType.caption.copyWith(color: p.textMuted)),
                          Text(shiftText,
                              style: RvmType.body.copyWith(
                                  fontWeight: FontWeight.w700, color: p.text)),
                        ],
                      ),
                      TeamPill(
                        label: onDuty ? 'On Duty' : 'Off Duty',
                        tone: onDuty
                            ? TeamPillTone.success
                            : TeamPillTone.neutral,
                      ),
                    ],
                  ),
                  // `.hstack.between{margin:var(--space-3) 0}`.
                  const SizedBox(height: RvmSpacing.s3),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: RvmSpacing.sm,
                    children: [
                      Text(
                        logged == null
                            ? 'Not punched in yet'
                            : 'Logged in at ${TimeOfDay.fromDateTime(logged.toLocal()).format(context)}',
                        style: RvmType.bodySm.copyWith(color: p.textMuted),
                      ),
                      TeamTextButton(
                        label: 'View logs',
                        size: TeamButtonSize.sm,
                        onPressed: () => context.push('/me/attendance'),
                      ),
                    ],
                  ),
                  const SizedBox(height: RvmSpacing.s3),
                  HomePunchButton(
                    onDuty: onDuty,
                    busy: state.punching,
                    lastPunchAt: lastPunch?.at,
                    onDutySince: sessionStart,
                    onPressed: state.punching
                        ? null
                        : () {
                            final reason = _homePunchBlock(data);
                            if (reason != null) {
                              final messenger = ScaffoldMessenger.of(context);
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(
                                  content: Text(reason),
                                  action: data?.mustSetPassword == true
                                      ? SnackBarAction(
                                          label: 'Set password',
                                          onPressed: () =>
                                              context.push('/me/punch'),
                                        )
                                      : null,
                                ));
                              return;
                            }
                            context
                                .read<PunchBloc>()
                                .add(PunchRequested(onDuty ? 'out' : 'in'));
                          },
                  ),
                  const SizedBox(height: RvmSpacing.sm),
                  _DistanceNote(
                    state: state,
                    onRefresh: () {
                      final bloc = context.read<PunchBloc>();
                      if (state.data == null) {
                        bloc.add(const PunchLoadRequested(withDistance: true));
                      } else {
                        bloc.add(const PunchDistanceRequested());
                      }
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The schedule card while the day loads: its lines, pill and button as
/// grey blocks in the card's own places, so nothing jumps when the day
/// arrives.
class _ScheduleSkeleton extends StatelessWidget {
  const _ScheduleSkeleton({required this.pulse});
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    const blocks = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TeamSkeleton.line(widthFactor: 0.45, height: 12),
                  SizedBox(height: 6),
                  TeamSkeleton.line(widthFactor: 0.7),
                ],
              ),
            ),
            SizedBox(width: RvmSpacing.sm),
            TeamSkeleton.pill(width: 72, height: TeamPill.height),
          ],
        ),
        SizedBox(height: 28),
        TeamSkeleton.line(widthFactor: 0.5, height: 12),
        SizedBox(height: 28),
        TeamSkeleton.pill(),
        SizedBox(height: RvmSpacing.md),
        TeamSkeleton.line(widthFactor: 0.65, height: 12),
      ],
    );
    return TeamCard(
        child: pulse ? const TeamSkeletonPulse(child: blocks) : blocks);
  }
}

/// A bounded, human message for the cases where a punch cannot be sent. The
/// Home button never navigates: the person stays on Home and sees the reason.
String? _homePunchBlock(MyAttendance? data) {
  if (data == null) {
    return 'Attendance is still loading. Try again in a moment.';
  }
  if (!data.linked) {
    return data.message ??
        'Your login is not linked to an employee record yet.';
  }
  if (data.mustSetPassword) {
    return 'Set your attendance password before you punch.';
  }
  final device = data.device;
  if (device != null && device.thisPhone != 'own' && !device.canRegister) {
    return switch (device.thisPhone) {
      'other' =>
        'This phone is registered to another employee. Punch from your own phone.',
      'revoked' =>
        'HR has reset this phone. Punch from your new phone, or ask HR to reset it again.',
      _ =>
        'Your attendance is registered to a different phone. Ask HR to reset your phone.',
    };
  }
  return null;
}

/// A distance with a no-break space before its unit, so a narrow line
/// never leaves the unit on its own ("±8" / "m").
String _distanceText(double meters) {
  if (meters < 1000) return '${meters.round()}\u00A0m';
  return '${(meters / 1000).toStringAsFixed(1)}\u00A0km';
}

/// The Home card's distance line (C06): how far this phone is from the
/// branch geofence centre and whether that is inside the allowed radius,
/// as design.html draws it: the line in body-sm 700 (crimson when outside),
/// its detail in the muted caption, and the kit's tonal refresh button (48,
/// `.iconbtn.tonal`), which turns into a small spinner while it measures.
class _DistanceNote extends StatelessWidget {
  const _DistanceNote({required this.state, required this.onRefresh});

  final PunchState state;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = state.data;
    final branch = data?.branch;
    final radius = state.allowedRadiusMeters ?? branch?.radiusM;
    final configured = branch != null &&
        branch.configured &&
        branch.latitude != null &&
        branch.longitude != null &&
        radius != null;

    var danger = false;
    final String title;
    final String? subtitle;
    final bool loading = state.distanceLoading;

    if (data == null) {
      final failure = state.failure;
      title =
          failure?.message ?? 'Checking your location after attendance loads…';
      subtitle = failure == null ? null : 'Tap refresh to try again.';
    } else if (!configured) {
      title = 'Office geofence is not set up.';
      subtitle = 'Ask HR to set the branch location.';
    } else if (loading) {
      title = 'Checking your distance from ${branch.name}…';
      subtitle = null;
    } else if (state.distanceError != null) {
      title = state.distanceError!;
      subtitle = 'Tap the refresh button to try again.';
    } else if (state.distanceMeters == null) {
      title = 'Distance not measured yet.';
      subtitle = 'Tap refresh to check.';
    } else {
      final distance = state.distanceMeters!;
      final inside = distance <= radius;
      danger = !inside;
      title =
          '${inside ? 'Inside' : 'Outside'} the office geofence — ${_distanceText(distance)} away';
      subtitle = '${branch.name} · allowed radius ${_distanceText(radius)}'
          '${state.accuracyMeters == null ? '' : ' · GPS ±${state.accuracyMeters!.round()}\u00A0m'}';
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: RvmType.bodySm.copyWith(
                      fontWeight: FontWeight.w700,
                      color: danger ? p.danger : p.text)),
              if (subtitle != null)
                Text(subtitle,
                    style: RvmType.caption.copyWith(color: p.textMuted)),
            ],
          ),
        ),
        const SizedBox(width: RvmSpacing.sm),
        IconButton(
          tooltip: 'Refresh distance',
          onPressed: onRefresh,
          style: IconButton.styleFrom(
            backgroundColor: p.surface,
            foregroundColor: p.text,
            fixedSize: const Size.square(RvmSize.tapMin),
            minimumSize: const Size.square(RvmSize.tapMin),
          ),
          icon: loading
              ? SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: p.textMuted))
              : const Icon(Icons.refresh_rounded, size: 22),
        ),
      ],
    );
  }
}

/// The Home tab's one-tap punch, exactly as KP described it:
///
///   Punch In -> three grey minutes -> Punch Out -> three grey minutes
///   -> Punch In again, and so on through the day.
///
/// In rvm-ds@1 (#156 "Punch button in the new look"): punch in is the
/// orange fade with the kit's glow (`glow-primary`), the one main action;
/// on duty it is the dark pill (`.btn-dark`) with the live clock; the
/// cooldown is the grey disabled pill (`.btn[disabled]`) with its
/// countdown. The words are today's ("Punch Out", the clock as its own
/// text, home_punch_timer_test); the kit's "Punch out · 3h 12m" wording
/// waits on the designer.
///
/// Motion: a change of state pulses the button (1 -> 1.045 -> 1 in 640 ms)
/// while the fill crossfades and the glow fades in or out over 320 ms on
/// the kit easing; a press scales it to 0.97 (TeamPressScale). Under reduce
/// motion it changes at once and does not pulse or scale. The clock ticks
/// every second.
class HomePunchButton extends StatefulWidget {
  const HomePunchButton({
    super.key,
    required this.onDuty,
    required this.busy,
    required this.lastPunchAt,
    required this.onDutySince,
    required this.onPressed,
  });

  final bool onDuty;
  final bool busy;
  final DateTime? lastPunchAt;
  final DateTime? onDutySince;
  final VoidCallback? onPressed;

  @override
  State<HomePunchButton> createState() => _HomePunchButtonState();
}

class _HomePunchButtonState extends State<HomePunchButton>
    with SingleTickerProviderStateMixin {
  static const _cooldown = Duration(minutes: 3);

  late final AnimationController _pulse;
  late final Animation<double> _scale;
  final WidgetStatesController _states = WidgetStatesController();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 640));
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.045)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.045, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 58,
      ),
    ]).animate(_pulse);
    _syncTicker();
  }

  @override
  void didUpdateWidget(HomePunchButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lastPunchAt != widget.lastPunchAt ||
        oldWidget.onDuty != widget.onDuty ||
        oldWidget.onDutySince != widget.onDutySince) {
      _syncTicker();
    }
    if ((oldWidget.lastPunchAt != widget.lastPunchAt ||
            oldWidget.onDuty != widget.onDuty) &&
        !RvmMotion.reduced(context)) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulse.dispose();
    _states.dispose();
    super.dispose();
  }

  Duration get _remaining {
    final at = widget.lastPunchAt;
    if (at == null) return Duration.zero;
    final left = at.add(_cooldown).difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// How long the current session has been on duty, counting from its own
  /// punch-in. The button carries this clock so Home has one fewer widget.
  Duration get _onDutyElapsed {
    final start = widget.onDutySince;
    if (start == null) return Duration.zero;
    final elapsed = DateTime.now().difference(start);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  bool get _needsTicker =>
      _remaining > Duration.zero ||
      (widget.onDuty && widget.onDutySince != null);

  void _syncTicker() {
    if (_needsTicker) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (!_needsTicker) {
          _ticker?.cancel();
          _ticker = null;
        }
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  String _clock(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduced = RvmMotion.reduced(context);
    final remaining = _remaining;
    final cooling = remaining > Duration.zero;
    final nextIsOut = widget.onDuty;
    final showDutyClock = widget.onDuty && widget.onDutySince != null;
    // Punch in: the fade (its flat fill under it is the fade's start, so an
    // antialiased edge is a colour the words were checked on, 8.92:1). On
    // duty: the dark pill. Cooling down: the grey.
    final fade = !cooling && !nextIsOut;
    final (flat, content) = cooling
        ? (p.surface2, p.textMuted)
        : (nextIsOut ? (p.inverse, p.onInverse) : (p.primaryFrom, p.onPrimary));
    final label = cooling
        ? '${nextIsOut ? 'Punch Out' : 'Punch In'} in ${_clock(remaining)}'
        : (nextIsOut ? 'Punch Out' : 'Punch In');
    final icon = cooling
        ? Icons.timer_outlined
        : (nextIsOut ? Icons.schedule_rounded : Icons.login_rounded);
    final enabled = !cooling && !widget.busy;
    final change = RvmMotion.of(context, RvmMotion.slow);
    // The kit's button words; figures of one width, so the ticking clock
    // does not shift the label.
    final words = RvmType.buttonLg.copyWith(
        color: content, fontFeatures: const [FontFeature.tabularFigures()]);

    final Widget face = widget.busy
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: content))
        : AnimatedSwitcher(
            duration: RvmMotion.of(context, RvmMotion.base),
            switchInCurve: RvmMotion.curve,
            switchOutCurve: RvmMotion.curve,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
                child: child,
              ),
            ),
            // One line that shrinks to fit (a narrow phone at large text);
            // the icon grows with the words, so it shrinks with them too.
            child: FittedBox(
              key: ValueKey('$cooling-$nextIsOut'),
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: MediaQuery.textScalerOf(context).scale(18),
                      color: content),
                  const SizedBox(width: RvmSpacing.sm),
                  Text(label, style: words),
                  if (showDutyClock) ...[
                    const SizedBox(width: 6),
                    ExcludeSemantics(child: Text('·', style: words)),
                    const SizedBox(width: 6),
                    Text(_durationText(_onDutyElapsed), style: words),
                  ],
                ],
              ),
            ),
          );

    final button = FilledButton(
      statesController: _states,
      onPressed: enabled ? widget.onPressed : null,
      clipBehavior: Clip.antiAlias,
      style: FilledButton.styleFrom(
        // The fill is painted by _PunchFill under the words.
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: content,
        disabledForegroundColor: content,
        elevation: 0,
        minimumSize: const Size.fromHeight(RvmSize.controlLg),
        padding: const EdgeInsets.symmetric(
            horizontal: RvmSpacing.s5, vertical: RvmSpacing.sm),
        textStyle: RvmType.buttonLg,
        shape: const StadiumBorder(),
        // The fade has no ripple and no pressed wash (README "No ripple on
        // the fade buttons"); a keyboard focus draws a 2 px ring in the
        // words' colour instead. The dark and grey pills keep Material's.
        splashFactory: fade ? NoSplash.splashFactory : null,
        overlayColor: fade ? Colors.transparent : null,
        backgroundBuilder: (context, states, child) => _PunchFill(
          flat: flat,
          fade: fade,
          duration: change,
          ring: fade && states.contains(WidgetState.focused) ? content : null,
          child: child!,
        ),
      ),
      child: face,
    );

    return ScaleTransition(
      scale: reduced ? const AlwaysStoppedAnimation<double>(1) : _scale,
      child: TeamPressScale(
        statesController: _states,
        child: AnimatedContainer(
          duration: change,
          curve: RvmMotion.curve,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(RvmRadius.full),
            // The glow comes and goes with the fade (README rule 3: black,
            // white and grey buttons are flat).
            boxShadow: fade ? RvmShadow.glowPrimary : const <BoxShadow>[],
          ),
          child: button,
        ),
      ),
    );
  }
}

/// The punch button's fill under its words: the flat colour of its state
/// (crossfading to the next one), the orange fade over it while the button
/// is Punch In (fading in and out), and the focus ring on the fade.
class _PunchFill extends StatelessWidget {
  const _PunchFill({
    required this.flat,
    required this.fade,
    required this.duration,
    required this.ring,
    required this.child,
  });

  final Color flat;
  final bool fade;
  final Duration duration;
  final Color? ring;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      // The button's own constraints reach the words, so they stay centred.
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: AnimatedContainer(
              duration: duration, curve: RvmMotion.curve, color: flat),
        ),
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: fade ? 1 : 0,
            duration: duration,
            curve: RvmMotion.curve,
            child: DecoratedBox(
                decoration: BoxDecoration(gradient: p.primaryGradient)),
          ),
        ),
        child,
        if (ring != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                    shape: StadiumBorder(
                        side: BorderSide(color: ring!, width: 2))),
              ),
            ),
          ),
      ],
    );
  }
}

String _durationText(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// The current session begins at the latest punch-in.
DateTime? _sessionStart(PunchToday? today) {
  final punches = today?.punches ?? const <AttendancePunch>[];
  for (final punch in punches.reversed) {
    if (punch.kind == 'in') return punch.at;
  }
  return today?.firstIn;
}

String _prettyTime(String value) {
  // The API returns 24h "HH:MM"; the design shows a friendly 12h range.
  final parts = value.split(':');
  if (parts.length < 2) return value;
  final hour = int.tryParse(parts[0]);
  final minute = parts[1];
  if (hour == null) return value;
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:$minute $suffix';
}

// ── off this week ─────────────────────────────────────────────────────────

/// Who is off this week. Not on the hand-drawn Home (it came after the
/// inventory's reading); kept in its place as a kit surface card, a
/// question for the designer (build plan 5.1).
class _OffThisWeekCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) => getIt<LoadBloc<TeamOffWeek>>()..add(const LoadRequested()),
      child: _ReloadsWithHome(
        reload: (context) => _reloadLoad(context.read<LoadBloc<TeamOffWeek>>()),
        child: BlocBuilder<LoadBloc<TeamOffWeek>, LoadState<TeamOffWeek>>(
          builder: (context, state) {
            final data = state.data;
            final count = data?.people.length;
            final Widget body = _waiting(state.status, data)
                ? _SkeletonLines(
                    widths: const [0.7, 0.45],
                    pulse: state.status == LoadStatus.loading)
                : (data == null
                    ? const SizedBox.shrink()
                    : _OffThisWeekInner(people: data.people));
            return TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TeamSectionHeader(
                    title: 'Off this week',
                    trailing: Text(
                      count == null ? 'Team' : 'Team($count)',
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                  ),
                  const SizedBox(height: RvmSpacing.s3),
                  body,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OffThisWeekInner extends StatelessWidget {
  const _OffThisWeekInner({required this.people});
  final List<OffWeekPerson> people;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (people.isEmpty) {
      return Text(
        'Nobody is off this week. Full team present!',
        style: RvmType.bodySm.copyWith(color: p.textMuted),
      );
    }

    final sorted = [...people]..sort((a, b) =>
        a.card.fullName.toLowerCase().compareTo(b.card.fullName.toLowerCase()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sorted.length; i++)
          DecoratedBox(
            decoration: BoxDecoration(
              border: i == sorted.length - 1
                  ? null
                  : Border(bottom: BorderSide(color: p.border)),
            ),
            child: _OffWeekRow(person: sorted[i]),
          ),
      ],
    );
  }
}

class _OffWeekRow extends StatelessWidget {
  const _OffWeekRow({required this.person});
  final OffWeekPerson person;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final card = person.card;
    final designation = card.designation?.trim() ?? '';
    final employeeCode = card.employeeCode?.trim() ?? '';
    final role = [
      if (designation.isNotEmpty) designation,
      if (employeeCode.isNotEmpty) employeeCode,
    ].join(' · ');
    final place = {card.department?.name.trim(), card.branch?.name.trim()}
        .whereType<String>()
        .where((value) => value.isNotEmpty)
        .join(' · ');
    final dayCount = person.days.length;
    final muted = RvmType.caption.copyWith(color: p.textMuted);
    return InkWell(
      onTap: () => showColleagueProfile(context, card),
      borderRadius: BorderRadius.circular(RvmRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TeamAvatar(
              name: card.fullName,
              photoUrl: card.photoUrl,
              photoCacheKey: card.photoCacheKey,
              size: 40,
            ),
            const SizedBox(width: RvmSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          card.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RvmType.body.copyWith(
                              fontWeight: FontWeight.w700, color: p.text),
                        ),
                      ),
                      const SizedBox(width: 6),
                      TeamPill(
                        label: dayCount == 1 ? '1 day' : '$dayCount days',
                        tone: TeamPillTone.warning,
                        dense: true,
                      ),
                    ],
                  ),
                  if (role.isNotEmpty)
                    Text(role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted),
                  if (place.isNotEmpty)
                    Text(place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted),
                  const SizedBox(height: RvmSpacing.xs),
                  Row(
                    children: [
                      Icon(Icons.event_outlined,
                          size: RvmSize.iconSm, color: p.textMuted),
                      const SizedBox(width: RvmSpacing.xs),
                      Expanded(
                        child: Text(
                          _offDaysLabel(person.days),
                          style: RvmType.bodySm.copyWith(
                              fontWeight: FontWeight.w600, color: p.text),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: RvmSpacing.xs),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Icon(Icons.chevron_right_rounded,
                  size: 18, color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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
  'Dec',
];

String _offDaysLabel(List<String> days) {
  final parsed = days.map(DateTime.tryParse).whereType<DateTime>().toList()
    ..sort();
  if (parsed.isEmpty) return 'Dates not recorded';
  if (parsed.length == 1) return _offDayLabel(parsed.first);
  final contiguous = [
    for (var i = 1; i < parsed.length; i++)
      DateTime.utc(parsed[i].year, parsed[i].month, parsed[i].day)
              .difference(DateTime.utc(
                  parsed[i - 1].year, parsed[i - 1].month, parsed[i - 1].day))
              .inDays ==
          1,
  ].every((next) => next);
  if (contiguous) {
    return '${_offDayLabel(parsed.first)} – ${_offDayLabel(parsed.last)}';
  }
  return parsed.map(_offDayLabel).join(' · ');
}

String _offDayLabel(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';

// ── role work cards ───────────────────────────────────────────────────────

/// A card's title and its line (design.html `.p.strong` over `.cap`).
class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.title, this.caption});
  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamFitText(title,
            style: RvmType.body
                .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        if (caption != null)
          TeamFitText(caption!,
              style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }
}

/// The faculty card (design.html `[data-region=faculty]`): the title and
/// its line, then C07 "My batches" and C08 "Student attendance health" as
/// outline-md buttons (the real labels; the kit's "Attendance health" is
/// short for the drawing).
class _FacultyCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle(
            title: "Today's classes",
            caption: 'Open your batches to mark today’s student attendance.',
          ),
          // `margin-top: var(--space-2)`.
          const SizedBox(height: RvmSpacing.sm),
          _ButtonPair(
            first: (
              label: 'My batches',
              icon: null,
              onPressed: () => context.push('/work/batches'),
            ),
            second: (
              label: 'Student attendance health',
              icon: Icons.bar_chart_rounded,
              onPressed: () => context.push('/work/indicators'),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _PairButton = ({
  String label,
  IconData? icon,
  VoidCallback onPressed,
});

/// Two outline-md buttons side by side in equal halves, 8 apart
/// (design.html `.hstack>.btn{flex:1 1 0}`), or one over the other at the
/// full width when either label would not fit its half on one line (a
/// 320 px phone, large text; critic C.13): never a broken word or a label
/// squeezed to nothing.
class _ButtonPair extends StatelessWidget {
  const _ButtonPair({required this.first, required this.second});

  final _PairButton first;
  final _PairButton second;

  Widget _button(_PairButton b) => TeamOutlineButton(
        label: b.label,
        icon: b.icon,
        size: TeamButtonSize.md,
        block: true,
        onPressed: b.onPressed,
      );

  double _need(BuildContext context, _PairButton b) =>
      teamButtonOneLineWidth(context, b.label,
          icon: b.icon, size: TeamButtonSize.md);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final half = (box.maxWidth - RvmSpacing.sm) / 2;
      final sideBySide =
          _need(context, first) <= half && _need(context, second) <= half;
      if (sideBySide) {
        return Row(
          children: [
            Expanded(child: _button(first)),
            const SizedBox(width: RvmSpacing.sm),
            Expanded(child: _button(second)),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _button(first),
          const SizedBox(height: RvmSpacing.sm),
          _button(second),
        ],
      );
    });
  }
}

/// The HOD card (design.html `[data-region=hod]`): the title and its line,
/// C09 "Open" as the dark small pill at the end.
class _HodCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TeamCard(
      child: Row(
        children: [
          const Expanded(
            child: _CardTitle(
              title: 'Faculty Development',
              caption:
                  'Your team to-do list, interview verdicts, risk logs and day comments.',
            ),
          ),
          const SizedBox(width: RvmSpacing.sm),
          TeamDarkButton(
            label: 'Open',
            size: TeamButtonSize.sm,
            onPressed: () => context.push('/work/hod'),
          ),
        ],
      ),
    );
  }
}

/// C10: the priority tasks row in a card of rows, with the inbox counts.
class _PrioritySummaryCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<InboxBloc>()..add(const LoadRequested()),
      child: _ReloadsWithHome(
        reload: (context) => _reloadLoad(context.read<InboxBloc>()),
        child: BlocBuilder<InboxBloc, LoadState<PriorityInbox>>(
          builder: (context, state) {
            final data = state.data;
            final waiting = _waiting(state.status, data);
            return TeamListCard(rows: [
              TeamListRow(
                icon: Icons.flag_outlined,
                title: 'Priority tasks',
                subtitle: waiting
                    ? null
                    : (data != null
                        ? '${data.outstanding} outstanding · ${data.unread} unread'
                        : switch (state.status) {
                            LoadStatus.failure =>
                              state.failure?.message ?? 'Could not load tasks.',
                            LoadStatus.empty =>
                              'Nothing on your plate right now.',
                            _ => '',
                          }),
                subtitleWidget: waiting
                    ? Padding(
                        padding: const EdgeInsets.only(top: RvmSpacing.xs),
                        child: _SkeletonLines(
                            widths: const [0.45],
                            height: 12,
                            pulse: state.status == LoadStatus.loading),
                      )
                    : null,
                onTap: () => context.push('/notifications'),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// The next interview (design.html `[data-region=interviews]`): the title,
/// the candidate and when, and C11 "All" as the outline small pill. Hidden
/// while there is none.
class _InterviewsCard extends StatelessWidget {
  const _InterviewsCard({required this.perms});
  final TeamPermissions perms;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) => getIt<InterviewsBloc>()..add(const LoadRequested()),
      child: _ReloadsWithHome(
        reload: (context) => _reloadLoad(context.read<InterviewsBloc>()),
        child: BlocBuilder<InterviewsBloc, LoadState<List<InterviewRound>>>(
          builder: (context, state) {
            if (state.status == LoadStatus.failure ||
                state.status == LoadStatus.empty) {
              return const SizedBox.shrink();
            }
            final round = (state.data ?? const <InterviewRound>[]).isNotEmpty
                ? state.data!.first
                : null;
            if (round == null) return const SizedBox.shrink();
            final when = [
              if (round.position != null) round.position!,
              if (round.scheduledAt != null)
                'At ${TimeOfDay.fromDateTime(round.scheduledAt!.toLocal()).format(context)}',
            ].join(' · ');
            return Padding(
              padding: const EdgeInsets.only(top: RvmSpacing.md),
              child: TeamCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _CardTitle(title: 'Next interview (24h)'),
                          TeamFitText(round.candidateName ?? 'Candidate',
                              style: RvmType.bodySm.copyWith(
                                  fontWeight: FontWeight.w700, color: p.text)),
                          if (when.isNotEmpty)
                            TeamFitText(when,
                                style: RvmType.caption
                                    .copyWith(color: p.textMuted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: RvmSpacing.sm),
                    TeamOutlineButton(
                      label: 'All',
                      size: TeamButtonSize.sm,
                      onPressed: () => context.push('/work/interviews'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ── quick actions ─────────────────────────────────────────────────────────

/// C12: "Quick actions" as the h3 above its card (critic C.14), the tiles in
/// a 4-column grid. Only the real actions show, never the drawing's sample
/// ones.
class _QuickActions extends StatefulWidget {
  const _QuickActions({required this.perms});
  final TeamPermissions perms;

  @override
  State<_QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<_QuickActions> {
  /// What waits on this person (#45). Reloaded when they come back from
  /// Approvals or Requests, where they may have decided or filed something.
  late final ApprovalsSummaryBloc _summary = getIt<ApprovalsSummaryBloc>()
    ..add(const LoadRequested());

  @override
  void dispose() {
    _summary.close();
    super.dispose();
  }

  void _reloadSummary() => _summary.add(const LoadRefreshed());

  @override
  Widget build(BuildContext context) {
    final caps = context.watch<CapabilitiesBloc>().state.data;
    final role = context.watch<TeamAuthBloc>().state.identity?.role;
    return _ReloadsWithHome(
      reload: (_) => _reloadLoad(_summary),
      child: BlocBuilder<ApprovalsSummaryBloc, LoadState<ApprovalsSummary>>(
        bloc: _summary,
        builder: (context, state) => _actions(context, caps, state.data, role),
      ),
    );
  }

  Widget _actions(BuildContext context, EssCapabilities? caps,
      ApprovalsSummary? summary, AppRole? role) {
    final pending = summary?.pending ?? 0;
    final phones = summary?.pendingPhones ?? 0;
    // Leave approvers now come from HR's approver mapping (#43), not only from
    // reporting lines, so the Scheduler can make someone an approver too.
    final approver = caps?.approvalsOwnReports == true ||
        caps?.approvalsAnyRequest == true ||
        (summary?.canApproveLeave ?? false) ||
        pending > 0;
    final actions = <_QuickAction>[
      // The punch itself lives in the schedule card above, so this row does not
      // send anyone to the full punch screen.
      const _QuickAction(
          Icons.today_outlined, 'My day', 'Tasks & meetings', '/me/attendance'),
      const _QuickAction(Icons.event_note_outlined, 'Requests & leave',
          'Apply vacation', '/requests'),
      if (approver)
        _QuickAction(Icons.fact_check_outlined, 'Approvals', 'Pending reviews',
            '/approvals',
            count: pending, badge: pending > 0 ? '$pending pending' : null),
      if (role != null && canApprovePhones(role))
        _QuickAction(Icons.phone_android, 'New phones',
            'Approve a sign-in phone', '/security/phones',
            count: phones, badge: phones > 0 ? '$phones waiting' : null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TeamSectionHeader(
          title: 'Quick actions',
          caption: 'Personal & Team',
        ),
        // `.body{gap:var(--space-4)}`: the heading is the body's own row.
        const SizedBox(height: RvmSpacing.md),
        TeamCard(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // `.grid4{grid-template-columns:repeat(4,1fr);gap:16px 8px}`.
              final width = (constraints.maxWidth - 3 * RvmSpacing.sm) / 4;
              return Wrap(
                spacing: RvmSpacing.sm,
                runSpacing: RvmSpacing.md,
                children: [
                  for (final a in actions)
                    SizedBox(
                        width: width,
                        child: _QuickTile(action: a, onReturn: _reloadSummary)),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _QuickAction {
  const _QuickAction(this.icon, this.title, this.subtitle, this.route,
      {this.count = 0, this.badge});
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  /// What waits behind the tile; shown on its icon box when above 0.
  final int count;

  /// [count] in words ("3 pending"), for screen readers and the tooltip.
  final String? badge;
}

/// One quick action (design.html `.tile`): a 52 px icon box (radius 16,
/// surface-2) over its title in 11.5/15 600, centred. The kit's tile has no
/// second line, so the action's line ("Apply vacation") and its count in
/// words are its tooltip and what a screen reader says; the count itself
/// sits on the icon box (not in the kit's `.tile`: a question for the
/// designer, with its flat orange). A tap opens the screen and, back on
/// Home, reloads the counts.
class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.action, this.onReturn});
  final _QuickAction action;

  /// `.tile{font-size:11.5px;line-height:15px;font-weight:600}`.
  static const _tileLabelSize = 11.5;

  /// The count's figures at normal text, and the bubble's least size.
  static const _countFontSize = 11.0;
  static const _countMinSize = 22.0;

  /// How far the count grows with the phone's text size, as the tab labels
  /// do: readable at large text, never covering the 52 px icon box.
  static const _countMaxTextScale = 1.3;

  /// Called after the pushed screen is popped (refreshes the Approvals count).
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = action.count;
    // The count follows the phone's text size up to 1.3 times; its bubble
    // grows with it, so the figures keep their room.
    final countScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: _countMaxTextScale);
    final countGrowth = countScaler.scale(_countFontSize) / _countFontSize;
    final described = [
      action.title,
      action.subtitle,
      if (action.badge != null) action.badge!,
    ].join(', ');
    Future<void> open() async {
      await context.push(action.route);
      onReturn?.call();
    }

    return Tooltip(
      message: action.badge == null
          ? action.subtitle
          : '${action.subtitle} · ${action.badge}',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: described,
        onTap: open,
        excludeSemantics: true,
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(RvmRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: RvmSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: p.surface2,
                        borderRadius: BorderRadius.circular(RvmRadius.lg),
                      ),
                      child: Icon(action.icon,
                          size: RvmSize.iconMd, color: p.text),
                    ),
                    if (count > 0)
                      Positioned(
                        top: -6,
                        right: -6,
                        child: Container(
                          constraints: BoxConstraints(
                              minWidth: _countMinSize * countGrowth,
                              minHeight: _countMinSize * countGrowth),
                          padding:
                              EdgeInsets.symmetric(horizontal: 5 * countGrowth),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.primary,
                            borderRadius: BorderRadius.circular(RvmRadius.full),
                            // The card behind it, so the count stands off
                            // the icon box.
                            border: Border.all(color: p.surface, width: 2),
                          ),
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            maxLines: 1,
                            textScaler: countScaler,
                            style: RvmType.pill.copyWith(
                                fontSize: _countFontSize, color: p.onPrimary),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                // A 320 px phone gives a tile 56 px, a little less than
                // "Approvals" needs at the kit's 11.5 px: the label may
                // shrink a fifth below the kit size, so a word never breaks
                // ("Approval/s"); at large text it first gives up the text
                // scale, as every kit label does (TeamFitText).
                TeamFitBox(
                  minScale: TeamFitBox.floorFor(context, _tileLabelSize) * 0.8,
                  child: Text(
                    action.title,
                    textAlign: TextAlign.center,
                    style: RvmType.caption.copyWith(
                        fontSize: _tileLabelSize,
                        height: 15 / _tileLabelSize,
                        color: p.text),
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

/// C13: the work-from-home row in a card of rows.
class _WorkFromHomeCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TeamListCard(rows: [
      TeamListRow(
        icon: Icons.desktop_windows_outlined,
        title: 'Work from home',
        subtitle: 'Request a work-from-home day',
        onTap: () => showWfhSheet(context),
      ),
    ]);
  }
}

// ── announcements ─────────────────────────────────────────────────────────

/// The announcements card (design.html): the h3 with C14 "History" (text
/// small), then each announcement's title in 700 over its message in muted
/// body-sm, up to four, 1 px lines between them.
class _AnnouncementsSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) => getIt<HomeAnnouncementsBloc>()..add(const LoadRequested()),
      child: _ReloadsWithHome(
        reload: (context) => _reloadLoad(context.read<HomeAnnouncementsBloc>()),
        child: BlocBuilder<HomeAnnouncementsBloc,
            LoadState<List<TeamAnnouncement>>>(
          builder: (context, state) {
            final data = state.data;
            final Widget body;
            if (_waiting(state.status, data)) {
              body = _SkeletonLines(
                  widths: const [0.55, 0.9],
                  pulse: state.status == LoadStatus.loading);
            } else if (data == null) {
              body = Text(
                  state.failure?.message ?? 'Could not load announcements.',
                  style: RvmType.bodySm.copyWith(color: p.textMuted));
            } else if (data.isEmpty) {
              body = const _AnnouncementEmpty();
            } else {
              final shown = data.take(4).toList();
              body = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < shown.length; i++)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: i == shown.length - 1
                            ? null
                            : Border(bottom: BorderSide(color: p.border)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(
                            top: i == 0 ? 0 : RvmSpacing.sm,
                            bottom: i == shown.length - 1 ? 0 : RvmSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shown[i].title,
                                style: RvmType.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: p.text)),
                            Text(shown[i].message,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: RvmType.bodySm
                                    .copyWith(color: p.textMuted)),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }
            return TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TeamSectionHeader(
                    title: 'Announcements',
                    trailing: TeamTextButton(
                      label: 'History',
                      size: TeamButtonSize.sm,
                      onPressed: () => context.push('/notifications'),
                    ),
                  ),
                  body,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnnouncementEmpty extends StatelessWidget {
  const _AnnouncementEmpty();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('No new company announcements right now.',
            style: RvmType.bodySm.copyWith(color: p.text)),
        Text('Stay tuned for future company updates.',
            style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }
}
