import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_quiz_screen.dart';
import 'crm_shared.dart';

/// `/crm` — the dialer's home (team_app #51, item 3): Start, Break, today's
/// counts, Auto-dial and Add lead. A call left open is shown first, so a form
/// lost to an app kill can be finished.
///
/// Hand-drawn in rvm-ds@1 (team_app #156, plan step 15; kit team.crm_home):
/// the app bar, then the summary block with the three counts and "Start
/// calling" (the one fade), then the work area: the open call as the
/// highlight card, the list card (Auto-dial, Add a lead, Follow-up
/// calendar, My Leads), the break button and the masking note. The same
/// screen is the "CRM" tab: there the app bar has no back arrow (the tab
/// cannot pop) and the shell's tab bar stays under it.
class CrmHomeScreen extends StatelessWidget {
  const CrmHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = crmRepositoryOrNull();
    if (repository == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sales CRM')),
        body: const AppEmpty(
            message: 'The Sales CRM is not available in this build.',
            icon: Icons.support_agent_outlined),
      );
    }
    return BlocProvider(
      create: (_) => CrmHomeBloc(repository)..add(const CrmHomeLoadRequested()),
      child: const _CrmHomeView(),
    );
  }
}

class _CrmHomeView extends StatefulWidget {
  const _CrmHomeView();

  @override
  State<_CrmHomeView> createState() => _CrmHomeViewState();
}

class _CrmHomeViewState extends State<_CrmHomeView> {
  bool _openedOpenCall = false;

  /// The longest a pull waits for the counts.
  static const _refreshTimeout = Duration(seconds: 20);

  /// A pull: reload, and end when the counts have answered.
  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<CrmHomeBloc>();
    final answered = bloc.stream
        .firstWhere((s) => !s.loading)
        .then<void>((_) {}, onError: (_) {});
    bloc.add(const CrmHomeRefreshed());
    await answered.timeout(_refreshTimeout, onTimeout: () {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<CrmHomeBloc, CrmHomeState>(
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
        final home = state.home;
        if (home == null && state.failure == null) {
          // The kit's loading state: the app bar over grey blocks.
          return Scaffold(
            backgroundColor: p.bg,
            appBar: _bar(context),
            body: const AppLoading(label: 'Loading the CRM…'),
          );
        }
        if (state.failure != null && home == null) {
          return Scaffold(
            backgroundColor: p.bg,
            appBar: _bar(context),
            body: crmFailure(state.failure,
                onRetry: () =>
                    context.read<CrmHomeBloc>().add(const CrmHomeRefreshed())),
          );
        }
        final open = home?.openCall;
        if (open != null && !_openedOpenCall) {
          _openedOpenCall = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              context.push('/crm/lead/${open.leadId}/dispose'
                  '?callId=${open.callId}&origin=dialer');
            }
          });
        }
        final onBreak = home?.onBreak ?? false;
        final missed = home?.missed ?? 0;
        return Scaffold(
          backgroundColor: p.bg,
          appBar: _bar(context),
          body: RefreshIndicator(
            onRefresh: () => _refresh(context),
            child: ListView(
              // A pull works however short the page is.
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                // The summary block (design.html `.hero`): the counts (C02,
                // C03 with the missed number in danger-on-shell, C04) and
                // "Start calling" (C05). It scrolls with the page, so a
                // small phone at large text keeps room for the rest.
                TeamSummaryBlock(
                  children: [
                    TeamStatRow(stats: [
                      TeamStat(
                        value: '${home?.followupsDueToday ?? 0}',
                        label: 'Due today',
                        onTap: () =>
                            context.push('/crm/leads?bucket=follow_up'),
                      ),
                      TeamStat(
                        value: '$missed',
                        label: 'Missed',
                        danger: missed > 0,
                        onTap: () =>
                            context.push('/crm/leads?bucket=follow_up'),
                      ),
                      TeamStat(
                        value: '${home?.callbacksWaiting ?? 0}',
                        label: 'Callbacks',
                        onTap: () =>
                            context.push('/crm/leads?bucket=uncontacted'),
                      ),
                    ]),
                    TeamFadeButton(
                      label: 'Start calling',
                      icon: Icons.play_arrow_rounded,
                      size: TeamButtonSize.xl,
                      block: true,
                      onPressed: state.busy
                          ? null
                          : () => _startNext(context, bucket: null),
                    ),
                  ],
                ),
                Padding(
                  // `.body{padding:var(--space-5);gap:var(--space-4)}`.
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (open != null) ...[
                        _FinishCallCard(
                          open: open,
                          onTap: () =>
                              context.push('/crm/lead/${open.leadId}/dispose'
                                  '?callId=${open.callId}&origin=dialer'),
                        ),
                        const SizedBox(height: RvmSpacing.md),
                      ],
                      // Added after the design's inventory: the kit's look,
                      // flagged "needs design" (plan 5.3).
                      CrmQuizCard(hasOpenCall: open != null),
                      TeamListCard(rows: [
                        TeamListRow(
                          icon: Icons.autorenew_rounded,
                          title: 'Auto-dial',
                          subtitle:
                              'After saving a form, open the next lead at once.',
                          trailing: Switch(
                            value: state.autoDial,
                            onChanged: (on) => context
                                .read<CrmHomeBloc>()
                                .add(CrmAutoDialToggled(on)),
                          ),
                          onTap: () => context
                              .read<CrmHomeBloc>()
                              .add(CrmAutoDialToggled(!state.autoDial)),
                        ),
                        TeamListRow(
                          icon: Icons.add_rounded,
                          title: 'Add a lead',
                          subtitle: 'Walk-in, enquiry or a reference',
                          onTap: () => context.push('/crm/add'),
                        ),
                        TeamListRow(
                          icon: Icons.calendar_month_outlined,
                          title: 'Follow-up calendar',
                          onTap: () => context.push('/crm/calendar'),
                        ),
                        TeamListRow(
                          icon: Icons.people_outline,
                          title: 'My Leads',
                          onTap: () => context.push('/crm/leads'),
                        ),
                        const CrmQuizLinks(),
                      ]),
                      const SizedBox(height: RvmSpacing.md),
                      // C06: the break, outline-lg; its label follows it.
                      TeamOutlineButton(
                        label: onBreak ? 'End break' : 'Go on break',
                        icon: onBreak
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        block: true,
                        onPressed: state.busy
                            ? null
                            : () => context
                                .read<CrmHomeBloc>()
                                .add(CrmBreakToggled(!onBreak)),
                      ),
                      const SizedBox(height: RvmSpacing.md),
                      Text(
                        'Numbers stay masked until you tap Call. The server decides '
                        'who gets the next lead and when you may call.',
                        style: RvmType.caption.copyWith(color: p.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The app bar: "Sales CRM" and its actions (Refresh, My Leads, Add lead:
  /// not in the design's control map, kept, plan 5.1). The design's "On
  /// shift" pill is not drawn: the CRM home has no shift data behind it.
  AppBar _bar(BuildContext context) => AppBar(
        title: const Text('Sales CRM'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () =>
                context.read<CrmHomeBloc>().add(const CrmHomeRefreshed()),
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'My Leads',
            onPressed: () => context.push('/crm/leads'),
            icon: const Icon(Icons.people_outline),
          ),
          IconButton(
            tooltip: 'Add lead',
            onPressed: () => context.push('/crm/add'),
            icon: const Icon(Icons.person_add_alt_outlined),
          ),
        ],
      );

  Future<void> _startNext(BuildContext context, {CrmBucket? bucket}) async {
    try {
      final autoDial = context.read<CrmHomeBloc>().state.autoDial;
      final next =
          await crmRepository().next(bucket: bucket, autoDial: autoDial);
      if (!context.mounted) return;
      final lead = next.lead;
      if (lead == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No lead is waiting for you right now.')));
        return;
      }
      await startCrmCall(context,
          leadId: lead.id,
          origin: bucket == null ? 'dialer' : 'dialer',
          autoDial: autoDial);
    } catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$failure')));
    }
  }
}

/// C01 (design.html `.card.note`): the highlight card, only while a call's
/// form is still open: a 40 px dark icon box with the phone, "Finish this
/// call" over the lead's name, the chevron.
class _FinishCallCard extends StatelessWidget {
  const _FinishCallCard({required this.open, required this.onTap});

  final CrmOpenCall open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CrmNoteCard(
        icon: Icons.call_outlined,
        title: 'Finish this call',
        subtitle: open.leadName,
        onTap: onTap,
      );
}
