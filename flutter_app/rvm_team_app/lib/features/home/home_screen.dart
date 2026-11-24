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

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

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
          backgroundColor: p.canvas,
          body: Column(
            children: [
              const OfflineBanner(),
              Expanded(
                child: NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    TeamCollapsingHeader(
                      contentHeight: 144,
                      title: (identity?.username?.trim().isNotEmpty == true
                          ? identity!.username!.trim()
                          : 'Home'),
                      actions: [
                        TeamHeaderAction(
                          icon: Icons.notifications_none_rounded,
                          tooltip: 'Notifications',
                          badge: true,
                          onPressed: () => context.push('/notifications'),
                        ),
                      ],
                      expanded: _HomeHeader(identity: identity),
                    ),
                  ],
                  body: RefreshIndicator(
                    color: p.primary,
                    onRefresh: () async {},
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(RvmSpacing.md,
                              RvmSpacing.md, RvmSpacing.md, RvmSpacing.lg),
                          // The cards come from the Home registry
                          // (homeCardRegistry), which holds who sees each one.
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < cards.length; i++) ...[
                                if (i > 0)
                                  const SizedBox(height: RvmSpacing.md),
                                _homeCard(cards[i], viewer.perms),
                              ],
                            ],
                          ),
                        ),
                      ],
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

class _CrmCard extends StatelessWidget {
  const _CrmCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      onTap: () => context.push('/crm'),
      child: Row(
        children: [
          TeamIconBadge(
            icon: Icons.support_agent,
            color: p.primary,
            background: p.primary.withValues(alpha: 0.12),
            size: 42,
          ),
          const SizedBox(width: RvmSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sales CRM',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('Start calling, follow-ups and your leads',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 11.5, color: p.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.identity});
  final StaffIdentity? identity;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = identity?.username ?? 'Welcome';
    final trimmed = name.trim();
    final role = appRoleLabel(identity?.role ?? AppRole.unknown).toUpperCase();
    final location = identity?.locationName;

    return TeamPageHeader(
      eyebrow: _greeting(DateTime.now().hour),
      title: name,
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          TeamAvatar(name: trimmed, size: 48, rounded: true),
          Positioned(
            right: 0,
            bottom: 1,
            child: Container(
              width: 11,
              height: 11,
              // Yellow, not green: green is WhatsApp-only and yellow is the
              // kit's good news (README "Colours"; to confirm, build plan
              // section 10, question 7). The ring is the shell behind it.
              decoration: BoxDecoration(
                color: p.accent,
                shape: BoxShape.circle,
                border: Border.all(color: p.shell, width: 2),
              ),
            ),
          ),
        ],
      ),
      actions: [
        const TeamBrandMark(),
        TeamHeaderAction(
          icon: Icons.notifications_none_rounded,
          tooltip: 'Notifications',
          badge: true,
          onPressed: () => context.push('/notifications'),
        ),
      ],
      footer: Row(
        children: [
          TeamHeaderPill(label: role),
          if (location != null && location.isNotEmpty) ...[
            const SizedBox(width: RvmSpacing.sm),
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on_outlined,
                      size: 12, color: p.shellMuted),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            color: p.shellMuted,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _greeting(int hour) {
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

// ── today's schedule ──────────────────────────────────────────────────────

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) =>
          getIt<PunchBloc>()..add(const PunchLoadRequested(withDistance: true)),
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
              children: [
                Row(
                  children: [
                    TeamIconBadge(
                      icon: Icons.schedule_rounded,
                      color: p.success,
                      background: p.successSoft,
                      size: 38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('TODAY\'S SCHEDULE',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontSize: 9.5,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w600,
                                    color: p.muted,
                                  )),
                          const SizedBox(height: 2),
                          Text(shiftText,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  )),
                        ],
                      ),
                    ),
                    TeamPill(
                      label: onDuty ? 'On Duty' : 'Off Duty',
                      tone:
                          onDuty ? TeamPillTone.success : TeamPillTone.neutral,
                      dot: true,
                    ),
                  ],
                ),
                const Divider(height: 25),
                Row(
                  children: [
                    Icon(Icons.schedule_outlined, size: 14, color: p.subtle),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        logged == null
                            ? 'Not punched in yet'
                            : 'Logged in at ${TimeOfDay.fromDateTime(logged.toLocal()).format(context)}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              color: p.muted,
                            ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/me/attendance'),
                      child: Text('View logs',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontSize: 11.5,
                                    color: p.text,
                                    fontWeight: FontWeight.w600,
                                  )),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 8),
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
    );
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

String _distanceText(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

/// The Home card's distance line: how far this phone is from the branch
/// geofence centre and whether that is inside the allowed radius.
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

    final Color color;
    final IconData icon;
    final String title;
    final String? subtitle;
    final bool loading = state.distanceLoading;

    if (data == null) {
      final failure = state.failure;
      color = failure == null ? p.muted : p.warning;
      icon = failure == null
          ? Icons.location_searching_rounded
          : Icons.cloud_off_rounded;
      title =
          failure?.message ?? 'Checking your location after attendance loads…';
      subtitle = failure == null ? null : 'Tap refresh to try again.';
    } else if (!configured) {
      color = p.warning;
      icon = Icons.location_off_rounded;
      title = 'Office geofence is not set up.';
      subtitle = 'Ask HR to set the branch location.';
    } else if (loading) {
      color = p.info;
      icon = Icons.my_location_rounded;
      title = 'Checking your distance from ${branch.name}…';
      subtitle = null;
    } else if (state.distanceError != null) {
      color = p.warning;
      icon = Icons.location_disabled_rounded;
      title = state.distanceError!;
      subtitle = 'Tap the refresh button to try again.';
    } else if (state.distanceMeters == null) {
      color = p.muted;
      icon = Icons.location_searching_rounded;
      title = 'Distance not measured yet.';
      subtitle = 'Tap refresh to check.';
    } else {
      final distance = state.distanceMeters!;
      final inside = distance <= radius;
      color = inside ? p.success : p.danger;
      icon = inside ? Icons.check_circle_rounded : Icons.location_off_rounded;
      title =
          '${inside ? 'Inside' : 'Outside'} the office geofence — ${_distanceText(distance)} away';
      subtitle = '${branch.name} · allowed radius ${_distanceText(radius)}'
          '${state.accuracyMeters == null ? '' : ' · GPS ±${state.accuracyMeters!.round()} m'}';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(RvmRadii.sm),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          loading
              ? SizedBox(
                  width: 15,
                  height: 15,
                  child:
                      CircularProgressIndicator(strokeWidth: 2, color: color))
              : Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        )),
                if (subtitle != null)
                  Text(subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 9,
                            color: p.muted,
                          )),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh distance',
            onPressed: onRefresh,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            color: p.subtle,
          ),
        ],
      ),
    );
  }
}

/// The Home tab's one-tap punch, exactly as KP described it:
///
///   green Punch In -> three grey minutes -> red Punch Out -> three grey minutes
///   -> green Punch In again, and so on through the day.
///
/// The button also carries a small scale/glow pulse when the action changes.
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
    if (oldWidget.lastPunchAt != widget.lastPunchAt) {
      _pulse.forward(from: 0);
    } else if (oldWidget.onDuty != widget.onDuty) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulse.dispose();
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
    final remaining = _remaining;
    final cooling = remaining > Duration.zero;
    final nextIsOut = widget.onDuty;
    final showDutyClock = widget.onDuty && widget.onDutySince != null;
    // rvm-ds@1 colours (#156 "Punch button in the new look"): punch in is
    // the orange with dark text, on duty the dark pill, the cooldown grey.
    // The pill shape, the fade and the glow come with the Home pass (build
    // plan step 14); the strings and the clock stay as they are.
    final (color, content) = cooling
        ? (p.surface2, p.textMuted)
        : (nextIsOut ? (p.inverse, p.onInverse) : (p.primary, p.onPrimary));
    final label = cooling
        ? '${nextIsOut ? 'Punch Out' : 'Punch In'} in ${_clock(remaining)}'
        : (nextIsOut ? 'Punch Out' : 'Punch In');
    final icon = cooling
        ? Icons.timer_outlined
        : (nextIsOut ? Icons.logout_rounded : Icons.login_rounded);
    final enabled = !cooling && !widget.busy;

    return ScaleTransition(
      scale: _scale,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        height: 46,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(RvmRadii.md),
          // The glow stays on punch in; the dark pill and the grey are flat
          // (kit README rule 3: black, white and grey buttons are flat).
          boxShadow: cooling || nextIsOut
              ? const []
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.30),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(RvmRadii.md),
          child: InkWell(
            onTap: enabled ? widget.onPressed : null,
            borderRadius: BorderRadius.circular(RvmRadii.md),
            child: Center(
              child: widget.busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: content))
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.92, end: 1)
                              .animate(animation),
                          child: child,
                        ),
                      ),
                      child: FittedBox(
                        key: ValueKey('$cooling-$nextIsOut'),
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, size: 17, color: content),
                            const SizedBox(width: 8),
                            Text(label,
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: content)),
                            if (showDutyClock) ...[
                              const SizedBox(width: 9),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: content.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                      color: content.withValues(alpha: 0.24)),
                                ),
                                child: Text(
                                  _durationText(_onDutyElapsed),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: content,
                                    letterSpacing: 0.2,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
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

class _OffThisWeekCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<LoadBloc<TeamOffWeek>>()..add(const LoadRequested()),
      child: BlocBuilder<LoadBloc<TeamOffWeek>, LoadState<TeamOffWeek>>(
        builder: (context, state) {
          final data = state.data;
          final count = data?.people.length;
          final body = switch (state.status) {
            LoadStatus.loading || LoadStatus.initial => const SizedBox(
                height: 34,
                child:
                    Center(child: CircularProgressIndicator(strokeWidth: 2))),
            LoadStatus.failure => const SizedBox.shrink(),
            _ => _OffThisWeekInner(people: data?.people ?? const []),
          };
          return TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamSectionHeader(
                  title: 'Off this week',
                  trailing: Text(
                    count == null ? 'Team' : 'Team($count)',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 11),
                  ),
                ),
                const SizedBox(height: 10),
                body,
              ],
            ),
          );
        },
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
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: p.cardElevated,
          borderRadius: BorderRadius.circular(RvmRadii.md),
          border: Border.all(color: p.sand),
        ),
        child: Text(
          'Nobody is off this week. Full team present!',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                height: 1.35,
                color: p.muted,
              ),
        ),
      );
    }

    final sorted = [...people]..sort((a, b) =>
        a.card.fullName.toLowerCase().compareTo(b.card.fullName.toLowerCase()));
    return Column(
      children: [
        for (var i = 0; i < sorted.length; i++) ...[
          if (i > 0) Divider(height: 18, thickness: 1, color: p.line),
          _OffWeekRow(person: sorted[i]),
        ],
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
    return InkWell(
      onTap: () => showColleagueProfile(context, card),
      borderRadius: BorderRadius.circular(RvmRadii.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TeamAvatar(
              name: card.fullName,
              photoUrl: card.photoUrl,
              photoCacheKey: card.photoCacheKey,
              size: 36,
            ),
            const SizedBox(width: 10),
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
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontSize: 12.5),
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
                  if (role.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                            color: p.muted,
                          ),
                    ),
                  ],
                  if (place.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                            color: p.muted,
                          ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.event_outlined, size: 13, color: p.primary),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _offDaysLabel(person.days),
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.text,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Padding(
              padding: EdgeInsets.only(top: 8),
              child:
                  Icon(Icons.chevron_right_rounded, size: 18, color: p.subtle),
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

class _FacultyCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TeamSectionHeader(
            title: "Today's classes",
            trailing: TextButton(
              onPressed: () => context.push('/work/batches'),
              style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28), padding: EdgeInsets.zero),
              child: const Text('My batches', style: TextStyle(fontSize: 11.5)),
            ),
          ),
          const SizedBox(height: 6),
          Text('Open your batches to mark today’s student attendance.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => context.push('/work/indicators'),
            icon: const Icon(Icons.insights_outlined, size: 17),
            label: const Text('Student attendance health'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(40)),
          ),
        ],
      ),
    );
  }
}

class _HodCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TeamSectionHeader(
            title: 'Faculty Development',
            trailing: TextButton(
              onPressed: () => context.push('/work/hod'),
              style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28), padding: EdgeInsets.zero),
              child: const Text('Open', style: TextStyle(fontSize: 11.5)),
            ),
          ),
          const SizedBox(height: 6),
          Text(
              'Your team to-do list, interview verdicts, risk logs and day comments.',
              style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _PrioritySummaryCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) => getIt<InboxBloc>()..add(const LoadRequested()),
      child: BlocBuilder<InboxBloc, LoadState<PriorityInbox>>(
        builder: (context, state) {
          return TeamCard(
            onTap: () => context.push('/notifications'),
            child: Row(
              children: [
                TeamIconBadge(
                  icon: Icons.flag_outlined,
                  color: p.secondary,
                  background: const Color(0xFFFCEBE2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Priority tasks',
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        switch (state.status) {
                          LoadStatus.loading ||
                          LoadStatus.initial =>
                            'Loading…',
                          LoadStatus.failure =>
                            state.failure?.message ?? 'Could not load tasks.',
                          LoadStatus.empty =>
                            'Nothing on your plate right now.',
                          LoadStatus.success =>
                            '${state.data!.outstanding} outstanding · ${state.data!.unread} unread',
                        },
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 20, color: p.subtle),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _InterviewsCard extends StatelessWidget {
  const _InterviewsCard({required this.perms});
  final TeamPermissions perms;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<InterviewsBloc>()..add(const LoadRequested()),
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
          return TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamSectionHeader(
                  title: 'Next interview (24h)',
                  trailing: TextButton(
                    onPressed: () => context.push('/work/interviews'),
                    style: TextButton.styleFrom(
                        minimumSize: const Size(0, 28),
                        padding: EdgeInsets.zero),
                    child: const Text('All', style: TextStyle(fontSize: 11.5)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(round.candidateName ?? 'Candidate',
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600)),
                if (round.position != null)
                  Text(round.position!,
                      style: Theme.of(context).textTheme.bodySmall),
                if (round.scheduledAt != null)
                  Text(
                      'At ${TimeOfDay.fromDateTime(round.scheduledAt!.toLocal()).format(context)}',
                      style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── quick actions ─────────────────────────────────────────────────────────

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
    return BlocBuilder<ApprovalsSummaryBloc, LoadState<ApprovalsSummary>>(
      bloc: _summary,
      builder: (context, state) => _actions(context, caps, state.data, role),
    );
  }

  Widget _actions(BuildContext context, EssCapabilities? caps,
      ApprovalsSummary? summary, AppRole? role) {
    final p = context.palette;
    final pending = summary?.pending ?? 0;
    // Leave approvers now come from HR's approver mapping (#43), not only from
    // reporting lines, so the Scheduler can make someone an approver too.
    final approver = caps?.approvalsOwnReports == true ||
        caps?.approvalsAnyRequest == true ||
        (summary?.canApproveLeave ?? false) ||
        pending > 0;
    final actions = <_QuickAction>[
      // The punch itself lives in the schedule card above, so this row does not
      // send anyone to the full punch screen.
      _QuickAction(Icons.today_outlined, 'My day', 'Tasks & meetings', p.info,
          p.infoSoft, '/me/attendance'),
      _QuickAction(Icons.event_note_outlined, 'Requests & leave',
          'Apply vacation', p.secondary, const Color(0xFFFCEBE2), '/requests'),
      if (approver)
        _QuickAction(Icons.fact_check_outlined, 'Approvals', 'Pending reviews',
            p.warning, p.warningSoft, '/approvals',
            badge: pending > 0 ? '$pending pending' : null),
      if (role != null && canApprovePhones(role))
        _QuickAction(Icons.phone_android, 'New phones',
            'Approve a sign-in phone', p.info, p.infoSoft, '/security/phones',
            badge: (summary?.pendingPhones ?? 0) > 0
                ? '${summary!.pendingPhones} waiting'
                : null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamSectionHeader(
          title: 'Quick actions',
          caption: 'Personal & Team',
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final a in actions)
                  SizedBox(
                      width: width,
                      child: _QuickTile(action: a, onReturn: _reloadSummary)),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuickAction {
  const _QuickAction(this.icon, this.title, this.subtitle, this.color,
      this.background, this.route,
      {this.badge});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color background;
  final String route;
  final String? badge;
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.action, this.onReturn});
  final _QuickAction action;

  /// Called after the pushed screen is popped (refreshes the Approvals count).
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      padding: const EdgeInsets.all(12),
      radius: RvmRadii.md,
      onTap: () async {
        await context.push(action.route);
        onReturn?.call();
      },
      child: SizedBox(
        height: 88,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamIconBadge(
                  icon: action.icon,
                  color: action.color,
                  background: action.background,
                  size: 34,
                  iconSize: 17,
                  radius: 10,
                ),
                const Spacer(),
                Text(action.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(action.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 10.5)),
              ],
            ),
            if (action.badge != null)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.secondary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(action.badge!,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: p.onPrimary,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                          )),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WorkFromHomeCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => showWfhSheet(context),
      child: Row(
        children: [
          TeamIconBadge(
            icon: Icons.desktop_windows_outlined,
            color: p.success,
            background: p.successSoft,
            size: 36,
            iconSize: 18,
            radius: 11,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Work from home',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontSize: 13)),
                const SizedBox(height: 1),
                Text('Request a work-from-home day',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontSize: 10.5)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 20, color: p.subtle),
        ],
      ),
    );
  }
}

// ── announcements ─────────────────────────────────────────────────────────

class _AnnouncementsSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) => getIt<HomeAnnouncementsBloc>()..add(const LoadRequested()),
      child:
          BlocBuilder<HomeAnnouncementsBloc, LoadState<List<TeamAnnouncement>>>(
        builder: (context, state) {
          return TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamSectionHeader(
                  title: 'Announcements',
                  trailing: TextButton(
                    onPressed: () => context.push('/notifications'),
                    style: TextButton.styleFrom(
                        minimumSize: const Size(0, 28),
                        padding: EdgeInsets.zero),
                    child:
                        const Text('History', style: TextStyle(fontSize: 11.5)),
                  ),
                ),
                const SizedBox(height: 10),
                switch (state.status) {
                  LoadStatus.loading || LoadStatus.initial => const SizedBox(
                      height: 40,
                      child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2))),
                  LoadStatus.failure => Text(
                      state.failure?.message ?? 'Could not load announcements.',
                      style: Theme.of(context).textTheme.bodySmall),
                  LoadStatus.empty => const _AnnouncementEmpty(),
                  LoadStatus.success => Column(
                      children: [
                        for (final a in state.data!.take(4))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: p.cardElevated,
                                borderRadius:
                                    BorderRadius.circular(RvmRadii.sm),
                                border: Border.all(color: p.sand),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.campaign_outlined,
                                      size: 16, color: p.muted),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(a.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                    color: p.ink)),
                                        Text(a.message,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(fontSize: 10.5)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                },
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AnnouncementEmpty extends StatelessWidget {
  const _AnnouncementEmpty();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: p.cardElevated,
        borderRadius: BorderRadius.circular(RvmRadii.md),
      ),
      child: Column(
        children: [
          Text('No new company announcements right now.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontSize: 11)),
          const SizedBox(height: 2),
          Text('Stay tuned for future company updates.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontSize: 9.5, color: p.subtle)),
        ],
      ),
    );
  }
}
