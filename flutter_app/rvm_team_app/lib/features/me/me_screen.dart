import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app_crash.dart';
import '../../app_version.dart';
import '../../auth/team_permissions.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../domain/ess_models.dart';
import '../../domain/models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../theme/theme_cubit.dart';
import 'appearance_sheet.dart';
import '../shell/open_modules.dart';
import '../shell/tile_registry.dart';

/// The Me tab: the signed-in person, Appearance, their pages by section,
/// and Sign out.
///
/// rvm-ds@1 template pass (team_app #156, plan step 21; kit team.me, 7
/// controls): the tab's collapsing shell header with the logo and Refresh
/// (C03, C04), then the white work area: the person (photo or initials, the
/// name as the h2, the role pill, the HR record's lines or the email and
/// phone in the muted caption); the Appearance row while the dark theme is
/// open to the account (it stays on Me: kit question Q5); each section's
/// title as the h3 over its pages as rows in one card (C01, C06); then
/// "Sign out" as the crimson outline pill (C02, C07) and the build line. No
/// fade: Me has no single main action. The loading blocks and the error
/// with Retry (C05) are the kit's.
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = context.watch<TeamAuthBloc>().state;
    // Same as Home: do not create the Me blóc/gate after sign-out, while the
    // router is still on its way to the login form.
    if (auth.status != TeamAuthStatus.authenticated) {
      return const SizedBox.shrink();
    }
    if (auth.identity?.attendance == true) {
      return _AttendanceMe(auth: auth);
    }
    return BlocProvider(
      create: (_) => getIt<MeBloc>()..add(const LoadRequested()),
      child: BlocBuilder<MeBloc, LoadState<TeamProfile>>(
        builder: (context, state) {
          final name = state.data?.username.trim();
          final title = (name != null && name.isNotEmpty)
              ? name
              : (auth.identity?.username?.trim().isNotEmpty == true
                  ? auth.identity!.username!.trim()
                  : 'Me');
          return Scaffold(
            backgroundColor: p.bg,
            body: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                TeamCollapsingHeader(
                  contentHeight: 124,
                  title: title,
                  actions: [
                    Builder(
                      builder: (context) => TeamHeaderAction(
                        icon: Icons.refresh_rounded,
                        tooltip: 'Refresh',
                        onPressed: () =>
                            context.read<MeBloc>().add(const LoadRefreshed()),
                      ),
                    ),
                  ],
                  expanded: TeamPageHeader(
                    title: title,
                    eyebrow: 'My account',
                    subtitle: const TeamFitText('Your Profile'),
                    actions: [
                      const TeamBrandMark(),
                      Builder(
                        builder: (context) => TeamHeaderAction(
                          icon: Icons.refresh_rounded,
                          tooltip: 'Refresh',
                          onPressed: () =>
                              context.read<MeBloc>().add(const LoadRefreshed()),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              body: switch (state.status) {
                LoadStatus.loading || LoadStatus.initial => const AppLoading(),
                LoadStatus.failure => AppError(
                    message: state.failure?.message ??
                        'Could not load your profile.',
                    onRetry: () =>
                        context.read<MeBloc>().add(const LoadRefreshed()),
                  ),
                _ => _MeBody(profile: state.data),
              },
            ),
          );
        },
      ),
    );
  }
}

/// Me for an attendance-only sign-in. The Scheduler `/me` profile is not
/// available to a punch token, so the header uses the name from the attendance
/// login and only the ESS-backed tiles are shown. This keeps the Me tab useful
/// without a 401 from the Scheduler.
class _AttendanceMe extends StatelessWidget {
  const _AttendanceMe({required this.auth});
  final TeamAuthState auth;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The Scheduler /me is refused to a punch token, so the header comes from
    // the ESS's own GET /me (full name, code, designation, branch) — issue #13.
    return BlocProvider(
      create: (_) => getIt<LoadBloc<EssMe>>()..add(const LoadRequested()),
      child: BlocBuilder<LoadBloc<EssMe>, LoadState<EssMe>>(
        builder: (context, state) {
          final employee = state.data?.employee;
          final fallback = employee?.fullName ??
              (auth.attendanceName?.trim().isNotEmpty == true
                  ? auth.attendanceName!.trim()
                  : null);
          final profile = TeamProfile(
            id: employee?.id ?? auth.identity?.userId ?? '',
            username: fallback ?? 'My account',
            role: 'attendance',
          );
          final title = (fallback != null && fallback.trim().isNotEmpty)
              ? fallback.trim()
              : 'Me';
          return Scaffold(
            backgroundColor: p.bg,
            body: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                TeamCollapsingHeader(
                  contentHeight: 124,
                  title: title,
                  expanded: TeamPageHeader(
                    title: title,
                    eyebrow: 'My account',
                    subtitle: const TeamFitText('Your Profile'),
                    actions: [const TeamBrandMark()],
                  ),
                ),
              ],
              body: _MeBody(
                profile: profile,
                attendanceOnly: true,
                attendanceEmployee: employee,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MeBody extends StatelessWidget {
  const _MeBody(
      {this.profile, this.attendanceOnly = false, this.attendanceEmployee});
  final TeamProfile? profile;
  final bool attendanceOnly;

  /// The HR record behind an attendance-only sign-in, for the header.
  final EssEmployee? attendanceEmployee;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final auth = context.watch<TeamAuthBloc>().state;
    final caps = context.watch<CapabilitiesBloc>().state.data;
    final themeState = _maybeThemeState(context);
    // The sections and tiles come from the Me registry (meSectionRegistry),
    // which holds who sees each tile.
    final sections = meSectionsFor(TeamViewer(
      role: auth.identity?.role ?? AppRole.unknown,
      attendance: attendanceOnly,
      caps: caps,
      modules: openTeamModules(),
    ));
    final profileData = profile;
    return ListView(
      // `.body{padding:var(--space-5);gap:var(--space-4)}`.
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        _ProfileHeader(profile: profileData, employee: attendanceEmployee),
        // Appearance stays on Me (kit question Q5), while the dark theme
        // is open to the account.
        if (themeState?.open == true) ...[
          const SizedBox(height: RvmSpacing.lg),
          const _Section(
            title: 'Appearance',
            children: [_AppearanceTile()],
          ),
        ],
        for (final section in sections) ...[
          const SizedBox(height: RvmSpacing.lg),
          _Section(
            title: section.title,
            children: [
              for (final tile in section.tiles)
                TeamListRow(
                    icon: tile.icon,
                    title: tile.title,
                    subtitle: tile.subtitle,
                    onTap: () => context.push(tile.route)),
            ],
          ),
        ],
        if (kDebugMode && !attendanceOnly) ...[
          const SizedBox(height: RvmSpacing.lg),
          _Section(
            title: 'Developer',
            children: [
              TeamListRow(
                icon: Icons.speed_rounded,
                title: 'Metric components',
                subtitle: 'Design preview (#157, debug only)',
                onTap: () => context.push('/dev/metrics'),
              ),
              TeamListRow(
                icon: Icons.warning_amber_rounded,
                title: 'Send test crash',
                subtitle: 'Fatal test report to Crashlytics',
                onTap: () => _sendTestCrash(context),
              ),
            ],
          ),
        ],
        const SizedBox(height: RvmSpacing.lg),
        // C02, C07: the kit's danger-outline-lg. It asks first: signing out
        // cannot be undone without the User ID and password.
        TeamDangerOutlineButton(
          label: 'Sign out',
          icon: Icons.logout,
          block: true,
          onPressed: () => _confirmSignOut(context),
        ),
        const SizedBox(height: RvmSpacing.md),
        // Which build is actually on the phone. Cable installs used to pick up
        // a stale APK and there was no way to tell the difference; this line
        // makes it obvious (issues 22/23).
        Center(
          child: Text(
            'Team RVM v$appVersion',
            textAlign: TextAlign.center,
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final ok = await showTeamDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
            'You will need your User ID and password to sign in again.'),
        actions: [
          TeamDialogActions(
            confirmLabel: 'Sign out',
            destructive: true,
            onCancel: () => Navigator.pop(dialogContext, false),
            onConfirm: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    context.read<TeamAuthBloc>().add(const TeamSignedOut());
  }

  Future<void> _sendTestCrash(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final sent = await CrashReporter.testCrash();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(sent
            ? 'Test crash sent. Check Firebase Crashlytics.'
            : 'Crashlytics is not enabled in this build.'),
      ));
  }
}

/// The person, on the white work area (team.me design.html: the name as
/// the h2, the lines under it as captions): the photo or the initials (the
/// work area's avatar, surface-2), the name, the role as a grey pill (in
/// upper case, as tests pin it), then the HR record's designation and code
/// line for an attendance-only sign-in, or the email and phone.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({this.profile, this.employee});
  final TeamProfile? profile;

  /// Set for an attendance-only sign-in: its HR record carries the code,
  /// designation, department and branch the header shows.
  final EssEmployee? employee;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = employee?.fullName ?? profile?.username ?? '—';
    final url = profile?.photoUrl;
    final line = RvmType.bodySm.copyWith(color: p.textMuted);
    final codes = employee == null
        ? ''
        : [
            if (employee!.employeeCode != null) employee!.employeeCode!,
            if (employee!.department != null) employee!.department!.name,
            if (employee!.branch != null) employee!.branch!.name,
          ].join(' · ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamAvatar(name: name, photoUrl: url, size: 56),
        const SizedBox(width: RvmSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TeamFitText(name, style: RvmType.h2.copyWith(color: p.text)),
              const SizedBox(height: RvmSpacing.xs),
              TeamPill(
                  label: (employee != null
                          ? 'ATTENDANCE'
                          : appRoleLabelFromWire(profile?.role))
                      .toUpperCase()),
              if (employee?.designation != null) ...[
                const SizedBox(height: RvmSpacing.xs),
                TeamFitText(employee!.designation!, style: line),
              ],
              if (codes.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(codes,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: line),
              ],
              if (employee == null && profile?.email != null) ...[
                const SizedBox(height: RvmSpacing.xs),
                // Whole at large text: an address too long for the width
                // shrinks (to its 100 % size at most) instead of being cut.
                TeamFitText(profile!.email!, style: line),
              ],
              if (employee == null && profile?.phoneNumber != null)
                TeamFitText(profile!.phoneNumber!, style: line),
            ],
          ),
        ),
      ],
    );
  }
}

/// A section: its title as the h3 (components.html `.sect`; in upper case,
/// as the role tests pin it), then its rows in one card (`list`
/// rows-in-card).
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: TeamSectionHeader(title: title.toUpperCase()),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamListCard(rows: children),
      ],
    );
  }
}

ThemeState? _maybeThemeState(BuildContext context) {
  try {
    return context.watch<ThemeCubit>().state;
  } catch (_) {
    // Widget tests and embedded previews may not mount the app-level cubit.
    return null;
  }
}

class _AppearanceTile extends StatelessWidget {
  const _AppearanceTile();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ThemeCubit>().state;
    final suffix = state.pendingSave ? ' · will sync when online' : '';
    return TeamListRow(
      icon: Icons.brightness_6_outlined,
      title: 'Appearance',
      subtitle: '${state.choice.label}$suffix',
      onTap: () => showAppearanceSheet(context),
    );
  }
}
