import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app_crash.dart';
import '../../auth/team_permissions.dart';
import '../../bloc/crm_module_bloc.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../bloc/team_modules_bloc.dart';
import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../widgets/secure_scope.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_status_bar.dart';
import '../../widgets/team_tab_bar.dart';
import '../feedback/feedback_visibility.dart';
import '../security/sensitive_gate.dart';
import '../../router/module_routes.dart';
import '../stage2/stage2_shared.dart';
import 'open_modules.dart';
import 'tab_registry.dart';
import 'team_tab_scope.dart';

/// The five Keka-style tabs: Home · Inbox · Wall · My Team · Me, from the tab
/// registry ([teamTabRegistry], team_app #50).
///
/// The shell checks the ESS capabilities BEFORE it builds any tab. A login that
/// is not linked to an `hr_employees` record (an HR account that has no employee
/// record yet) gets one clear explanation, not a Home screen whose five cards
/// each throw the same 403. The check itself is non-throwing, so it cannot stop
/// the debugger on an expected `NOT_LINKED`.
///
/// Once the capabilities are in, the shell asks which staff modules are open
/// ([TeamModulesBloc], team_app #50 item 5), and asks again when the app comes
/// back to the foreground. The answer only opens module routes; the shell
/// itself looks the same with or without it.
///
/// In rvm-ds@1 (team_app #156, plan step 17): the tabs sit on the floating
/// dark [TeamTabBar]; while it checks access the shell shows the logo and
/// the kit's grey blocks, never a spinner; the access error and the device
/// gate are the kit's centred state on the work area.
class TeamShell extends StatefulWidget {
  const TeamShell({super.key});

  @override
  State<TeamShell> createState() => _TeamShellState();
}

class _TeamShellState extends State<TeamShell> {
  int _index = 0;

  /// Tabs whose screen has been opened at least once. Everything in an
  /// [IndexedStack] is built, so opening all five at launch would fire every
  /// tab's network calls before the person ever sees them.
  final Set<String> _opened = {'home'};

  late final CapabilitiesBloc _caps = getIt<CapabilitiesBloc>();
  Future<TeamAccess?>? _access;
  bool _loading = true;
  Failure? _failure;

  /// Back in the foreground: ask for the modules again.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onShow: () {
      _askModules(const TeamModulesRefreshRequested());
      _askCrmModule(const CrmModuleRefreshRequested());
    });
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _caps.close();
    publishFeedbackFlag(feedbackSendEnabled, false);
    super.dispose();
  }

  /// Sends [event] to the modules bloc. It is asked only after the
  /// capabilities check has succeeded, so a sign-in the ESS refuses (a login
  /// with no employee record, which gets the access error instead of the
  /// tabs) never asks at all. Asking at the same moment would be safe: both
  /// clients share one `SessionRotator`, whose renewal runs once at a time
  /// for every request that needs it.
  ///
  /// Nothing is asked for an attendance-only sign-in (the Scheduler refuses
  /// its punch token on every route but the punch path, so nothing could
  /// open), nor where no modules bloc is registered: then nothing is open,
  /// which is how the app was before modules.
  void _askModules(TeamModulesEvent event) {
    if (!mounted || !getIt.isRegistered<TeamModulesBloc>()) return;
    final auth = context.read<TeamAuthBloc>().state;
    if (auth.status != TeamAuthStatus.authenticated ||
        auth.identity?.attendance == true) {
      return;
    }
    getIt<TeamModulesBloc>().add(event);
  }

  /// Asks for the CRM tabs too (#161): after sign-in here, and again on
  /// foreground. Same rule as the modules: never for an attendance-only
  /// sign-in, and only when the graph has the bloc.
  void _askCrmModule(CrmModuleEvent event) {
    if (!mounted || !getIt.isRegistered<CrmModuleBloc>()) return;
    final auth = context.read<TeamAuthBloc>().state;
    if (auth.status != TeamAuthStatus.authenticated ||
        auth.identity?.attendance == true) {
      return;
    }
    // No CRM request, and no stale CRM state, for a role the CEO's table does
    // not give the Sales CRM: the entries are hidden before this anyway, and
    // there is nothing useful to ask.
    if (!canUseCrmForRole(auth.identity?.role ?? AppRole.unknown)) {
      getIt<CrmModuleBloc>().add(const CrmModuleCleared());
      return;
    }
    getIt<CrmModuleBloc>().add(event);
  }

  Future<void> _load() async {
    publishFeedbackFlag(feedbackShellBlocked, true);
    publishFeedbackFlag(feedbackSendEnabled, false);
    if (mounted) {
      setState(() {
        _loading = true;
        _failure = null;
      });
    }
    try {
      final result = await getIt<EssRepository>().capabilitiesSafe();
      if (!mounted) return;
      if (result.data != null) {
        _caps.add(LoadSucceeded(result.data!));
        publishFeedbackFlag(feedbackSendEnabled, result.data!.feedbackSend);
        setState(() => _loading = false);
        publishFeedbackFlag(feedbackShellBlocked, false);
        _askModules(const TeamModulesLoadRequested());
        _askCrmModule(const CrmModuleLoadRequested());
        return;
      }
      setState(() {
        _loading = false;
        _failure = result.failure ?? const UnknownFailure();
      });
    } catch (e) {
      // capabilitiesSafe itself never throws, but a DI or state error here
      // must still land on the retry screen, never a dead loader.
      CrashReporter.record(e, null, reason: 'shell:capabilities');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure =
            const UnknownFailure('Could not check your access. Try again.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      // The access check, the error and the device gate below have no app
      // bar or header: each asks for the work area's status bar icons, or
      // the splash's light ones stay on (#156 review).
      return const _ShellLoading();
    }
    final caps = _caps.state.data;
    if (_failure != null || caps == null) {
      return _AccessError(
        failure: _failure ?? const UnknownFailure(),
        onRetry: _load,
      );
    }
    return BlocProvider.value(
      value: _caps,
      child: Builder(builder: (context) => _tabs(context, caps)),
    );
  }

  /// The whole-app gate read without throwing: a device HR has not approved,
  /// a replaced session or an outside-shift refusal must not become an
  /// uncaught exception while the shell is still deciding what to show.
  Future<TeamAccess?> _loadAccess() async {
    final repo = stage2RepositoryOrNull();
    if (repo == null) return null;
    final result = await repo.accessSafe();
    // A 401 here is a sign-in that has ended, not "this phone" (a 403) or
    // "signed in elsewhere" (a 200 with flags). The read is soft so it never
    // stops the debugger mid-build; signing out is the clean way back instead
    // of a Home whose every Scheduler read would 401.
    final failure = result.failure;
    if (result.data == null &&
        (failure is UnauthorizedFailure || failure?.statusCode == 401)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<TeamAuthBloc>().add(TeamSessionExpired(failure?.message));
      });
    }
    return result.data;
  }

  Widget _tabs(BuildContext context, EssCapabilities caps) {
    Widget withModules() {
      if (!getIt.isRegistered<TeamModulesBloc>()) {
        return _tabsBody(context, caps, openTeamModules());
      }
      return BlocBuilder<TeamModulesBloc, TeamModulesState>(
        bloc: getIt<TeamModulesBloc>(),
        buildWhen: (a, b) => a.modules != b.modules,
        builder: (context, _) => _tabsBody(context, caps, openTeamModules()),
      );
    }

    // The CRM tab and every CRM control are gated by `/crm/module` and
    // `/crm/me`. The tabs read those answers from GetIt, so the shell must
    // rebuild when the answers arrive or change; otherwise a role that may not
    // use the CRM could keep a stale tab (or a CRM user would never get it).
    if (!getIt.isRegistered<CrmModuleBloc>()) return withModules();
    return BlocBuilder<CrmModuleBloc, CrmModuleState>(
      bloc: getIt<CrmModuleBloc>(),
      buildWhen: (a, b) =>
          a.entriesAllowed != b.entriesAllowed || a.me != b.me,
      builder: (context, _) => withModules(),
    );
  }

  Widget _tabsBody(
      BuildContext context, EssCapabilities caps, Set<TeamModule> modules) {
    final p = context.palette;
    final auth = context.watch<TeamAuthBloc>().state;
    if (auth.status != TeamAuthStatus.authenticated) {
      return const SizedBox.shrink();
    }
    final identity = auth.identity;
    final tabs = teamTabsFor(TeamViewer(
      role: identity?.role ?? AppRole.unknown,
      attendance: identity?.attendance == true,
      caps: caps,
      modules: modules,
    ));
    final index = _index.clamp(0, tabs.length - 1);
    final open = {..._opened, tabs[index].id};
    void selectTab(String id) {
      final i = tabs.indexWhere((tab) => tab.id == id);
      if (i < 0 || !mounted) return;
      setState(() {
        _index = i;
        _opened.add(tabs[i].id);
      });
    }

    final shell = Scaffold(
      backgroundColor: p.bg,
      body: IndexedStack(
        index: index,
        children: [
          for (var i = 0; i < tabs.length; i++)
            open.contains(tabs[i].id)
                ? shellTabBody(tabs[i], selected: i == index)
                : const SizedBox.shrink(),
        ],
      ),
      // The floating bar in the Scaffold's bottom slot: every tab's body
      // ends at its top edge, so nothing is ever hidden under it.
      bottomNavigationBar: TeamTabBar(
        items: [
          for (final tab in tabs)
            TeamTabItem(
                label: tab.label,
                icon: tab.icon,
                selectedIcon: tab.selectedIcon),
        ],
        selectedIndex: index,
        onSelected: (i) => selectTab(tabs[i].id),
      ),
    );
    return _GlobalAccessGate(
      future: _access ??= _loadAccess(),
      child: TeamTabScope(
        selectTab: selectTab,
        child: PopScope(
          // The shell is the app's root route: Android back on any tab but
          // Home returns to Home instead of closing the whole app.
          canPop: index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (index != 0) selectTab('home');
          },
          child: shell,
        ),
      ),
    );
  }
}

/// One bound phone and one live session for the whole app (RVM App Plan 6.6).
/// A failed check never blocks the app; the sensitive screens keep their own
/// stricter gate.
///
/// Its screen has no design of its own ("needs design", plan 5.3): the kit's
/// centred state (components.html `state`) on the work area, the phone in
/// the 64 px circle, the reason as the h3, what to do in muted body, and
/// "Sign out" as the danger-outline pill, as on the access error.
class _GlobalAccessGate extends StatelessWidget {
  const _GlobalAccessGate({required this.future, required this.child});
  final Future<TeamAccess?>? future;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pending = future;
    if (pending == null) return child;
    return FutureBuilder<TeamAccess?>(
      future: pending,
      builder: (context, snapshot) {
        final access = snapshot.data;
        if (access == null) return child;
        if (!access.devicePending &&
            access.sessionLive &&
            !access.sessionSuperseded) {
          return child;
        }
        final p = context.palette;
        return TeamWorkAreaStatusBar(
          child: Scaffold(
            backgroundColor: p.bg,
            body: SafeArea(
              child: TeamStateFrame(
                icon: access.devicePending
                    ? Icons.phone_android
                    : Icons.devices_other,
                children: [
                  TeamFitText(
                    access.devicePending
                        ? 'This phone is waiting for HR'
                        : 'Signed in on another phone',
                    textAlign: TextAlign.center,
                    style: RvmType.h3.copyWith(color: p.text),
                  ),
                  Text(
                    access.devicePending
                        ? 'HR has to approve this phone before the Team app opens here.'
                        : 'This sign-in ended when you signed in on another phone.',
                    textAlign: TextAlign.center,
                    style: RvmType.body.copyWith(color: p.textMuted),
                  ),
                  const SizedBox(height: RvmSpacing.sm),
                  TeamDangerOutlineButton(
                    label: 'Sign out',
                    onPressed: () =>
                        context.read<TeamAuthBloc>().add(const TeamSignedOut()),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A tab's body as the shell's IndexedStack holds it. A sensitive tab blocks
/// screenshots only while it is the [selected] one: the stack keeps every
/// opened tab built, and the block covers the whole window (team_app #52,
/// item 1). Every other tab is its body as it is.
Widget shellTabBody(TeamTab tab, {required bool selected}) => tab.sensitive
    ? SecureScope(enabled: selected, child: SensitiveGate(child: tab.body))
    : tab.body;

/// The shell while it checks access (kit team.team_shell, loading: grey
/// blocks pulse while data arrives, no spinner): the work area with the
/// logo at the kit's 56 px minimum (RvmLogo.loading, its clear space kept
/// on every side), the real "Checking your access…" in muted body, then the
/// kit's loading blocks in the room that is left.
class _ShellLoading extends StatelessWidget {
  const _ShellLoading();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamWorkAreaStatusBar(
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                // `.body{padding:var(--space-5)}`; AppLoading keeps the same
                // 20 at its sides, so the blocks line up under the words.
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RvmLogo(width: RvmLogo.loading),
                    const SizedBox(height: RvmSpacing.md),
                    // Two lines at most, so a large text size on a small
                    // phone still leaves the blocks their room.
                    Text(
                      'Checking your access…',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RvmType.body.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const Expanded(child: AppLoading()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the tabs when the ESS refuses the capabilities call. The
/// usual case is `NOT_LINKED`: the login exists but no employee record points
/// at it yet, so every ESS endpoint would answer the same 403.
///
/// rvm-ds@1 (kit team.team_shell, `_failure != null` state, a template
/// pass): the kit's centred state on the work area, the link in the 64 px
/// circle, "Team RVM" as the h2, the real reason in muted body, then "Try
/// again" as the orange fade (the screen's one main action) beside "Sign
/// out" as the danger-outline pill, one under the other when they do not
/// both fit.
class _AccessError extends StatelessWidget {
  const _AccessError({required this.failure, required this.onRetry});
  final Failure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamWorkAreaStatusBar(
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: TeamStateFrame(
            icon: Icons.link_off_rounded,
            children: [
              TeamFitText('Team RVM',
                  textAlign: TextAlign.center,
                  style: RvmType.h2.copyWith(color: p.text)),
              Text(
                failure.message,
                textAlign: TextAlign.center,
                style: RvmType.body.copyWith(color: p.textMuted),
              ),
              const SizedBox(height: RvmSpacing.sm),
              _AccessErrorActions(
                onRetry: onRetry,
                onSignOut: () =>
                    context.read<TeamAuthBloc>().add(const TeamSignedOut()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Try again" and "Sign out" side by side in equal halves, 8 apart (the
/// kit's `.hstack>.btn{flex:1 1 0}`), or one over the other at the full
/// width when either label would not fit its half on one line.
class _AccessErrorActions extends StatelessWidget {
  const _AccessErrorActions({required this.onRetry, required this.onSignOut});

  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final retry = TeamFadeButton(
      label: 'Try again',
      icon: Icons.refresh_rounded,
      block: true,
      onPressed: onRetry,
    );
    final signOut = TeamDangerOutlineButton(
      label: 'Sign out',
      block: true,
      onPressed: onSignOut,
    );
    return LayoutBuilder(builder: (context, box) {
      final half = (box.maxWidth - RvmSpacing.sm) / 2;
      final sideBySide = teamButtonOneLineWidth(context, 'Try again',
                  icon: Icons.refresh_rounded) <=
              half &&
          teamButtonOneLineWidth(context, 'Sign out') <= half;
      if (sideBySide) {
        return Row(
          children: [
            Expanded(child: retry),
            const SizedBox(width: RvmSpacing.sm),
            Expanded(child: signOut),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          retry,
          const SizedBox(height: RvmSpacing.sm),
          signOut,
        ],
      );
    });
  }
}
