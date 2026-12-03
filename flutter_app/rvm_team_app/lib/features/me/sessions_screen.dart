import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'bloc/sessions_bloc.dart';

/// A3: the phones this account is still signed in on ("sign out everywhere",
/// one device at a time).
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<SessionsBloc>()..add(const SessionsLoadRequested()),
      child: const _SessionsView(),
    );
  }
}

/// team.sessions as a template pass (kit team.sessions): the dark app bar
/// with Refresh, then each kept sign-in as a kit card (the device, when it
/// was last used and when it expires; "Current" as the good-news pill), the
/// others with the crimson outline "Sign out" under their words. No main
/// action, so no fade.
class _SessionsView extends StatelessWidget {
  const _SessionsView();

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Signed-in devices',
      actions: [
        TeamHeaderAction(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: () =>
              context.read<SessionsBloc>().add(const SessionsRefreshed()),
        ),
      ],
      body: BlocConsumer<SessionsBloc, SessionsState>(
        listenWhen: (a, b) => a.endFailure != b.endFailure,
        listener: (context, state) {
          if (state.endFailure != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  SnackBar(content: Text(state.endFailure!.message)));
          }
        },
        builder: (context, state) {
          switch (state.status) {
            case LoadStatus.initial:
            case LoadStatus.loading:
              if (state.sessions.isEmpty) {
                return const AppLoading(label: 'Loading your sign-ins');
              }
              return _list(context, state);
            case LoadStatus.failure:
              if (state.sessions.isEmpty) {
                return AppError(
                  message:
                      state.failure?.message ?? 'Could not load your sign-ins.',
                  onRetry: () => context
                      .read<SessionsBloc>()
                      .add(const SessionsRefreshed()),
                );
              }
              return _list(context, state);
            case LoadStatus.empty:
              return const AppEmpty(
                  icon: Icons.devices_other_outlined,
                  message: 'No kept sign-ins.');
            case LoadStatus.success:
              return _list(context, state);
          }
        },
      ),
    );
  }

  Widget _list(BuildContext context, SessionsState state) {
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        for (final s in state.sessions) ...[
          _SessionCard(
            session: s,
            ending: state.endingId == s.id,
            onEnd: () => context
                .read<SessionsBloc>()
                .add(SessionEndRequested(s.id)),
          ),
          const SizedBox(height: RvmSpacing.s3),
        ],
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard(
      {required this.session, required this.ending, required this.onEnd});
  final TeamSession session;
  final bool ending;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final subtitle = [
      if (session.current) 'This phone',
      if (session.lastUsedAt != null)
        'Last used ${MaterialLocalizations.of(context).formatMediumDate(session.lastUsedAt!.toLocal())}',
      if (session.expiresAt != null)
        'Expires ${MaterialLocalizations.of(context).formatMediumDate(session.expiresAt!.toLocal())}',
    ].join(' · ');
    return TeamCard(
      tight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamListRow(
            title: session.deviceLabel?.isNotEmpty == true
                ? session.deviceLabel!
                : 'Unknown device',
            subtitleWidget: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle.isNotEmpty)
                  TeamFitText(subtitle,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                if (session.current) ...[
                  const SizedBox(height: RvmSpacing.xs),
                  const TeamPill(
                      label: 'Current', tone: TeamPillTone.success),
                ],
              ],
            ),
          ),
          if (!session.current) ...[
            const SizedBox(height: RvmSpacing.xs),
            Padding(
              padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
              child: TeamDangerOutlineButton(
                label: 'Sign out',
                size: TeamButtonSize.lg,
                block: true,
                busy: ending,
                onPressed: ending ? null : onEnd,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
