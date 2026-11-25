import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../bloc/team_auth_bloc.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/helpdesk_bloc.dart';
import 'raise_ticket_sheet.dart';

/// Phase 2B: raise a ticket, follow its thread, and (for agents) work the queue.
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit team.helpdesk):
/// the shell app bar "Helpdesk" with its back arrow, then the white work
/// area in the kit's order: the old header's line ("Raise a ticket and
/// follow its thread") in the muted body, one card of rows with "Refresh"
/// first (C02, the refresh icon box) and the tickets under it (C04: the ref
/// and subject, the category, who has it, overdue in crimson, the status as
/// a pill under the words), then "Team queue" as a row in its own card
/// (C01; not for an attendance-only sign-in, as before), and "Raise a
/// ticket" as the screen's one fade (C06; it was the floating button). The
/// fade stays pinned under the list, so it is always in reach, as the
/// floating button was. A failed first load is the kit's error state with
/// Retry (C03); none yet, the empty state. A pull reloads and waits.
class HelpdeskScreen extends StatelessWidget {
  const HelpdeskScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<HelpdeskBloc>()..add(const HelpdeskLoadRequested()),
      child: const _HelpdeskView(),
    );
  }
}

class _HelpdeskView extends StatelessWidget {
  const _HelpdeskView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The team queue is a portal screen (the ESS role guard refuses an
    // attendance-only punch token), so it is not offered to that session.
    final attendance = context.select<TeamAuthBloc, bool>(
        (b) => b.state.identity?.attendance == true);
    return BlocConsumer<HelpdeskBloc, HelpdeskState>(
      listenWhen: (a, b) =>
          a.actionFailure != b.actionFailure || a.actionNonce != b.actionNonce,
      listener: (context, state) {
        final msg = state.actionFailure?.message;
        if (msg != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(msg)));
        } else if (state.actionNonce > 0) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Ticket sent.')));
        }
      },
      builder: (context, state) => Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Helpdesk')),
        body: Column(
          children: [
            Expanded(child: _body(context, state, attendance: attendance)),
            // C06: the one fade, under the list.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, RvmSpacing.s3),
                child: TeamFadeButton(
                  label: 'Raise a ticket',
                  icon: Icons.add,
                  block: true,
                  onPressed: () => showRaiseTicketSheet(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, HelpdeskState state,
      {required bool attendance}) {
    final p = context.palette;
    final bloc = context.read<HelpdeskBloc>();
    void refresh() => bloc.add(const HelpdeskRefreshed());
    final Widget tickets;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && state.tickets.isEmpty)) {
      tickets = const AppLoading(label: 'Loading your tickets…');
    } else if (state.status == LoadStatus.failure && state.tickets.isEmpty) {
      // C03.
      tickets = AppError(
        message: state.failure?.message ?? 'Could not load your tickets.',
        onRetry: refresh,
      );
    } else {
      tickets = TeamListCard(rows: [
        // C02.
        TeamListRow(
            icon: Icons.refresh_rounded, title: 'Refresh', onTap: refresh),
        // C04.
        for (final t in state.tickets) _TicketRow(ticket: t),
      ]);
    }
    return RefreshIndicator(
      onRefresh: () => teamRefresh<HelpdeskState>(bloc,
          reload: refresh, answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text('Raise a ticket and follow its thread',
              style: RvmType.body.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.md),
          tickets,
          if (state.tickets.isEmpty &&
              (state.status == LoadStatus.empty ||
                  state.status == LoadStatus.success))
            const AppEmpty(
                icon: Icons.support_agent,
                message:
                    'No tickets yet.\nRaise one and it goes to the right team.'),
          if (!attendance) ...[
            const SizedBox(height: RvmSpacing.md),
            // C01.
            TeamListCard(rows: [
              TeamListRow(
                title: 'Team queue',
                onTap: () => context.push('/helpdesk/queue'),
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// One ticket as a kit row (team.helpdesk C04): the ref and subject, the
/// category, who has it and "overdue" (crimson), the status as a pill under
/// the words; it opens the thread.
class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.ticket});
  final HelpdeskTicket ticket;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (label, tone) = helpdeskStatusLook(ticket.status);
    final line = [
      ticket.category.name,
      if (ticket.assignee != null) 'with ${ticket.assignee!.fullName}',
    ].where((s) => s.isNotEmpty).join(' · ');
    return TeamListRow(
      title: '${ticket.ref} · ${ticket.subject}',
      onTap: () => context.push('/helpdesk/ticket/${ticket.id}'),
      subtitleWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (line.isNotEmpty || ticket.overdue)
            Text.rich(
              TextSpan(children: [
                TextSpan(text: line),
                if (ticket.overdue) ...[
                  if (line.isNotEmpty) const TextSpan(text: ' · '),
                  TextSpan(text: 'overdue', style: TextStyle(color: p.danger)),
                ],
              ]),
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          const SizedBox(height: RvmSpacing.xs),
          TeamPill(label: label, tone: tone),
        ],
      ),
    );
  }
}

/// A ticket status as the pill shows it: its words and its kit pill.
///
/// The states are told apart by the pill's fill, not by a text colour:
/// since rvm-ds@1 good and warning text are the text colour (build plan
/// 2.2; colour meanings still to confirm, plan section 10 question 1), so
/// Open, In progress and Resolved had become one colour. Open needs the
/// team (the orange tint), in progress and on hold wait (the yellow
/// outline), resolved and closed are done (the yellow tint, good news).
(String, TeamPillTone) helpdeskStatusLook(String status) => switch (status) {
      'open' => ('Open', TeamPillTone.orange),
      'in_progress' => ('In progress', TeamPillTone.warning),
      'on_hold' => ('On hold', TeamPillTone.warning),
      'resolved' => ('Resolved', TeamPillTone.success),
      'closed' => ('Closed', TeamPillTone.success),
      'withdrawn' => ('Withdrawn', TeamPillTone.neutral),
      _ => (status, TeamPillTone.neutral),
    };
