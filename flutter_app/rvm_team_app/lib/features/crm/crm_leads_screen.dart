import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_module_access.dart';
import 'crm_reassign.dart';
import 'crm_shared.dart';

/// The pack's bucket wording (Pack 01 team.crm_leads C03). The enum keeps the
/// server's own labels for the other screens; here the five buckets read as
/// the pack draws them.
String crmBucketLabel(CrmBucket bucket) => switch (bucket) {
      CrmBucket.all => 'All',
      CrmBucket.uncontacted => 'Uncontacted',
      CrmBucket.inProgress => 'In progress',
      CrmBucket.followUp => 'Follow-up',
      CrmBucket.notConnected => 'Not connected',
    };

/// `/crm/leads` — the caller's own leads in five buckets (Pack 01
/// team.crm_leads).
///
/// The app bar carries Find by number (C01), Filters (N01) and Refresh (C02).
/// The work area: the bucket chips with their counts (C03), "Start calling ·
/// [bucket]" as the dark pill (C04), the "N leads · …" caption, and the leads
/// as grey cards (C05) with the name, masked number, stage, tag, follow-up and
/// attempts, the latest remark and the big orange circular Call button (N02).
/// The bucket chips filter this list; the Filters action opens the full
/// filter screen (status, stage, tag, follow-up, campaign, source, dates,
/// attempts, owner and saved filters), which uses the server's filter
/// grammar and shows its matching leads.
class CrmLeadsScreen extends StatelessWidget {
  const CrmLeadsScreen({super.key, this.initialBucket = CrmBucket.all});

  final CrmBucket initialBucket;

  @override
  Widget build(BuildContext context) {
    final bloc = CrmLeadsBloc(crmRepository())
      ..add(const CrmLeadsLoadRequested())
      ..add(CrmLeadsBucketSelected(initialBucket));
    return BlocProvider(
      create: (_) => bloc,
      child: const _CrmLeadsView(),
    );
  }
}

class _CrmLeadsView extends StatelessWidget {
  const _CrmLeadsView();

  /// The longest a pull waits for the leads.
  static const _refreshTimeout = Duration(seconds: 20);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<CrmLeadsBloc, CrmLeadsState>(
      builder: (context, state) {
        final Widget body;
        if (state.byBucket.isEmpty && state.failure == null) {
          // Before the first answer and while it loads: the kit's grey
          // blocks, never "No leads" before the server has said so.
          body = const AppLoading(label: 'Loading your leads…');
        } else if (state.failure != null && state.byBucket.isEmpty) {
          body = crmFailure(state.failure,
              onRetry: () =>
                  context.read<CrmLeadsBloc>().add(const CrmLeadsRefreshed()));
        } else {
          body = _leads(context, state);
        }
        return Scaffold(
          backgroundColor: p.bg,
          appBar: AppBar(
            title: const Text('My leads'),
            actions: [
              IconButton(
                tooltip: 'Find by number',
                onPressed: () => findCrmLeadByNumber(context),
                icon: const Icon(Icons.search_rounded),
              ),
              IconButton(
                tooltip: 'Filters',
                onPressed: () => context.push('/crm/filters'),
                icon: const Icon(Icons.filter_alt_outlined),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => context
                    .read<CrmLeadsBloc>()
                    .add(const CrmLeadsRefreshed()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: body,
        );
      },
    );
  }

  Widget _leads(BuildContext context, CrmLeadsState state) {
    final leads = state.leads;
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: ListView(
        // A pull works however short the page is.
        physics: const AlwaysScrollableScrollPhysics(),
        // `.body{padding:var(--space-5);gap:var(--space-4)}`.
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          // C03: the buckets (`.chips`: wrapping, 8 apart; the selected one
          // is the dark chip).
          Wrap(
            spacing: RvmSpacing.sm,
            // Rows of 48 px tap targets that touch: the pills sit 12 apart
            // (the kit draws 8, which 48 px targets around 36 px chips cannot
            // keep).
            runSpacing: 0,
            children: [
              for (final bucket in CrmBucket.values)
                ChoiceChip(
                  selected: state.bucket == bucket,
                  onSelected: (_) => context
                      .read<CrmLeadsBloc>()
                      .add(CrmLeadsBucketSelected(bucket)),
                  label: TeamFitText(
                      '${crmBucketLabel(bucket)} ${state.count(bucket)}',
                      oneLine: true),
                ),
            ],
          ),
          // The full filter screen (campaign, follow-up, stage, tag, source,
          // dates, attempts, owner and saved filters) is one tap away from the
          // Filters action in the app bar.
          const SizedBox(height: RvmSpacing.md),
          // C04: the dark pill, full width.
          TeamDarkButton(
            label: 'Start calling · ${crmBucketLabel(state.bucket)}',
            icon: Icons.play_arrow_rounded,
            block: true,
            onPressed: () => _startBucket(context, state.bucket),
          ),
          const SizedBox(height: RvmSpacing.sm),
          // KP, 4 Dec 2026: the whole bucket's count, not only what loaded.
          Text(
            '${crmCountLine(leads.length, state.count(state.bucket))} · '
            '${crmBucketLabel(state.bucket)}',
            style: RvmType.caption.copyWith(color: context.palette.textMuted),
          ),
          const SizedBox(height: RvmSpacing.s3),
          // C05: each lead as its own grey card.
          if (leads.isEmpty)
            AppEmpty(
                message: 'No leads in '
                    '${crmBucketLabel(state.bucket).toLowerCase()}.',
                icon: Icons.people_outline)
          else
            for (var i = 0; i < leads.length; i++) ...[
              if (i > 0) const SizedBox(height: RvmSpacing.s3),
              CrmLeadTile(
                lead: leads[i],
                onTap: () => _openLead(context, leads[i].id),
                onCall: () => startCrmCall(context,
                    leadId: leads[i].id, lead: leads[i]),
                // KP, 3 Dec 2026: every level may give its own leads to
                // someone else, as the web's My Leads does.
                onReassign: () => _reassign(context, leads[i]),
              ),
            ],
        ],
      ),
    );
  }

  /// A pull: reload, and end when the leads have answered.
  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<CrmLeadsBloc>();
    final answered = bloc.stream
        .firstWhere((s) => !s.loading)
        .then<void>((_) {}, onError: (_) {});
    bloc.add(const CrmLeadsRefreshed());
    await answered.timeout(_refreshTimeout, onTimeout: () {});
  }

  /// Opens the lead; the list reloads when the lead was given to someone
  /// else there (the lead screen answers true).
  Future<void> _openLead(BuildContext context, int leadId) async {
    final bloc = context.read<CrmLeadsBloc>();
    final moved = await context.push<bool>('/crm/lead/$leadId');
    if (moved == true) bloc.add(const CrmLeadsRefreshed());
  }

  /// Reassign on a card: the lead leaves this list once it moves.
  Future<void> _reassign(BuildContext context, CrmLeadSummary lead) async {
    final bloc = context.read<CrmLeadsBloc>();
    final choice = await reassignCrmLead(context,
        leadId: lead.id, ownerId: lead.ownerId ?? crmMeOrNull()?.userId);
    if (choice?.moved == true) bloc.add(const CrmLeadsRefreshed());
  }

  Future<void> _startBucket(BuildContext context, CrmBucket bucket) async {
    try {
      final next = await crmRepository().next(bucket: bucket);
      if (!context.mounted) return;
      if (next.reason == 'disposition_pending') {
        final opened = await finishOpenCrmCall(context);
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Finish the open call's form first.")));
        }
        return;
      }
      final lead = next.lead;
      if (lead == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('No lead is waiting in ${crmBucketLabel(bucket)}.')));
        return;
      }
      await startCrmCall(context,
          leadId: lead.id,
          lead: lead.summary,
          altPhoneMasked: lead.altPhoneMasked,
          properties: lead.properties,
          whatsappOptOut: lead.whatsappOptOut);
    } on Failure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

}
