import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';

/// Recent security activity for this account (`GET /api/me/security-events`).
class SecurityEventsScreen extends StatelessWidget {
  const SecurityEventsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<SecurityEventsBloc>()..add(const LoadRequested()),
      child: const _SecurityEventsView(),
    );
  }
}

/// team.security_events as a template pass (kit team.security_events): the
/// dark app bar, then the events as kit rows in one soft grey card. No
/// action, so no fade.
class _SecurityEventsView extends StatelessWidget {
  const _SecurityEventsView();

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Security activity',
      body: BlocBuilder<SecurityEventsBloc, LoadState<List<SecurityEvent>>>(
        builder: (context, state) {
          final data = state.data;
          final bloc = context.read<SecurityEventsBloc>();
          Widget list() => RefreshIndicator(
                onRefresh: () => teamRefresh(bloc,
                    reload: () => bloc.add(const LoadRefreshed()),
                    answered: (s) => s.status != LoadStatus.loading),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  children: [
                    TeamListCard(rows: [
                      for (final e in data!) _EventRow(event: e),
                    ]),
                  ],
                ),
              );
          if (state.status == LoadStatus.initial ||
              state.status == LoadStatus.loading) {
            return data == null || data.isEmpty
                ? const AppLoading(label: 'Loading security activity')
                : list();
          }
          if (state.status == LoadStatus.failure) {
            return data == null || data.isEmpty
                ? AppError(
                    message: state.failure?.message ??
                        'Could not load security activity.',
                    onRetry: () => bloc.add(const LoadRefreshed()),
                  )
                : list();
          }
          if (state.status == LoadStatus.empty ||
              data == null ||
              data.isEmpty) {
            return const AppEmpty(
                message: 'No security activity recorded yet.',
                icon: Icons.history);
          }
          return list();
        },
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});

  final SecurityEvent event;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (event.ip != null) event.ip!,
      if (event.createdAt != null)
        MaterialLocalizations.of(context)
            .formatShortDate(event.createdAt!.toLocal()),
    ].join(' · ');
    // The event names come from the server with underscores ("password_changed").
    return TeamListRow(
      title: event.event.replaceAll('_', ' '),
      subtitle: subtitle.isEmpty ? null : subtitle,
    );
  }
}
