import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';

/// Phase 2D, H5: the leaders' overview — counts only (headcount, today's states, off this week,
/// the approval queue). Backend: `GET /api/ess/leaders/overview` (CEO, super admins).
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit team.leaders):
/// the shell app bar "Leaders" with its back arrow, "Organisation at a
/// glance" in the muted line, "Refresh" as the first row of a kit card
/// (C01), the five counts as the kit's stat tiles, and "Approval queue" as a
/// card with the real sentence and, when the server sends it, the oldest
/// wait as a warning pill (yellow outline, not yellow words). A failed first
/// load is the kit's error state with Retry (C02). No main action, so no
/// fade. The numbers are the ones the screen already shows.
class LeadersScreen extends StatelessWidget {
  const LeadersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<LoadBloc<LeadersOverview>>()..add(const LoadRequested()),
      child: const _LeadersView(),
    );
  }
}

class _LeadersView extends StatelessWidget {
  const _LeadersView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Leaders')),
      body: BlocBuilder<LoadBloc<LeadersOverview>,
          LoadState<LeadersOverview>>(
        builder: (context, state) {
          if (state.status == LoadStatus.initial ||
              (state.status == LoadStatus.loading && state.data == null)) {
            return const AppLoading(label: 'Loading the overview…');
          }
          if (state.status == LoadStatus.failure && state.data == null) {
            return AppError(
              message: state.failure?.message ?? 'Could not load the overview.',
              onRetry: () => context
                  .read<LoadBloc<LeadersOverview>>()
                  .add(const LoadRefreshed()),
            );
          }
          final o = state.data!;
          final bloc = context.read<LoadBloc<LeadersOverview>>();
          void reload() => bloc.add(const LoadRefreshed());
          return RefreshIndicator(
            onRefresh: () => teamRefresh<LoadState<LeadersOverview>>(
              bloc,
              reload: reload,
              answered: (s) => s.status != LoadStatus.loading,
            ),
            child: ListView(
              padding: const EdgeInsets.all(RvmSpacing.s5),
              children: [
                Text(
                  'Organisation at a glance',
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
                const SizedBox(height: RvmSpacing.md),
                // C01.
                TeamListCard(rows: [
                  TeamListRow(
                    icon: Icons.refresh_rounded,
                    title: 'Refresh',
                    onTap: reload,
                  ),
                ]),
                const SizedBox(height: RvmSpacing.md),
                _metric('Headcount', '${o.headcount}'),
                _metric('In today', '${o.inCount + o.doneCount}'),
                _metric('Not in', '${o.notIn}'),
                _metric('On leave', '${o.onLeave}'),
                _metric('Off this week', '${o.offThisWeek}'),
                const SizedBox(height: RvmSpacing.md),
                TeamCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Approval queue',
                          style: RvmType.h3.copyWith(color: p.text)),
                      const SizedBox(height: RvmSpacing.sm),
                      Text(
                        '${o.pendingTotal} pending · '
                        '${o.pendingAttendance} attendance · '
                        '${o.pendingLeave} leave',
                        style: RvmType.bodySm.copyWith(color: p.textMuted),
                      ),
                      if (o.oldestDays != null) ...[
                        const SizedBox(height: RvmSpacing.sm),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TeamPill(
                            label:
                                'Oldest waiting ${o.oldestDays} day${o.oldestDays == 1 ? '' : 's'}',
                            tone: TeamPillTone.warning,
                          ),
                        ),
                      ],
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

  Widget _metric(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
        child: TeamMetricTile(value: value, label: label),
      );
}
