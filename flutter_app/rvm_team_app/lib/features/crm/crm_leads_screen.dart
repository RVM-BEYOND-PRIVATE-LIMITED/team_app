import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_shared.dart';

/// `/crm/leads` — the five buckets with counts, each with View and Start
/// calling (team_app #51, item 5). A search sends the exact number in a
/// request body, never in a URL.
///
/// rvm-ds@1 template pass (team_app #156, plan step 18; kit team.crm_leads):
/// the app bar "My Leads", then the work area in the kit's order: the
/// bucket chips (C03), "Start calling · [bucket]" as the outline button
/// (C04), the bucket's leads as rows in one card (C05, [CrmLeadTile]), then
/// "Find by number" (C01) and "Refresh" (C02) as outline buttons. The kit
/// moves those two from the app bar into the work area, after the list. The
/// whole work area scrolls, and a pull reloads it and waits for the leads.
/// The screen has no orange fade: none of its actions is drawn as one.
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
          appBar: AppBar(title: const Text('My Leads')),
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
            // Rows of 48 px tap targets that touch: the pills
            // sit 12 apart (the kit draws 8, which 48 px targets
            // around 36 px chips cannot keep).
            runSpacing: 0,
            children: [
              for (final bucket in CrmBucket.values)
                ChoiceChip(
                  selected: state.bucket == bucket,
                  onSelected: (_) => context
                      .read<CrmLeadsBloc>()
                      .add(CrmLeadsBucketSelected(bucket)),
                  label: TeamFitText('${bucket.label} (${state.count(bucket)})',
                      oneLine: true),
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          // C04: outline-lg, full width.
          TeamOutlineButton(
            label: 'Start calling · ${state.bucket.label}',
            icon: Icons.play_arrow_rounded,
            block: true,
            onPressed: () => _startBucket(context, state.bucket),
          ),
          const SizedBox(height: RvmSpacing.md),
          // C05: the leads as rows in one card.
          if (leads.isEmpty)
            AppEmpty(
                message: 'No leads in ${state.bucket.label.toLowerCase()}.',
                icon: Icons.people_outline)
          else
            TeamListCard(rows: [
              for (final lead in leads)
                CrmLeadTile(
                  lead: lead,
                  onTap: () => context.push('/crm/lead/${lead.id}'),
                  onCall: () =>
                      startCrmCall(context, leadId: lead.id, lead: lead),
                ),
            ]),
          const SizedBox(height: RvmSpacing.md),
          // C01 and C02 (`.hstack`): side by side, or stacked when a label
          // would not fit its half on one line.
          _ButtonPair(buttons: [
            (
              label: 'Find by number',
              icon: Icons.search_rounded,
              onPressed: () => _lookup(context),
            ),
            (
              label: 'Refresh',
              icon: Icons.refresh_rounded,
              onPressed: () =>
                  context.read<CrmLeadsBloc>().add(const CrmLeadsRefreshed()),
            ),
          ]),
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

  Future<void> _startBucket(BuildContext context, CrmBucket bucket) async {
    try {
      final next = await crmRepository().next(bucket: bucket);
      if (!context.mounted) return;
      final lead = next.lead;
      if (lead == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No lead is waiting in ${bucket.label}.')));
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

  Future<void> _lookup(BuildContext context) async {
    final phone = await showTeamDialog<String>(
      context: context,
      builder: (_) => const _LookupDialog(),
    );
    if (phone == null || !context.mounted) return;
    try {
      final result = await crmRepository().lookup(phone,
          idempotencyKey: 'lookup-${DateTime.now().microsecondsSinceEpoch}');
      if (!context.mounted) return;
      final lead = result.lead;
      if (lead == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No lead has that number.')));
        return;
      }
      if (result.ownerName != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('That lead belongs to ${result.ownerName}.')));
      }
      context.push('/crm/lead/${lead.id}');
    } on Failure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}

/// One button of a [_ButtonPair].
typedef _PairButton = ({
  String label,
  IconData icon,
  VoidCallback onPressed,
});

/// Two outline buttons (kit `.hstack`): side by side in equal halves 8
/// apart with the kit's 8 px sides (`.hstack>.btn{flex:1 1 0;min-width:0;
/// padding:0 var(--space-2)}`, [teamButtonPairedPadding]) when each label
/// fits its half on one line, as on the kit's 390 px phone; otherwise one
/// under the other, 12 apart (`.stack`), full-width pills with the standard
/// sides, so a label is never broken into lines inside its pill (a 320 px
/// phone, large text).
class _ButtonPair extends StatelessWidget {
  const _ButtonPair({required this.buttons});

  final List<_PairButton> buttons;

  Widget _button(_PairButton b, {double? horizontalPadding}) =>
      TeamOutlineButton(
        label: b.label,
        icon: b.icon,
        block: true,
        horizontalPadding: horizontalPadding,
        onPressed: b.onPressed,
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final half = (box.maxWidth - RvmSpacing.sm) / 2;
      final sideBySide = buttons.every((b) =>
          teamButtonOneLineWidth(context, b.label,
              icon: b.icon, horizontalPadding: teamButtonPairedPadding) <=
          half);
      if (!sideBySide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(height: RvmSpacing.s3),
              _button(buttons[i]),
            ],
          ],
        );
      }
      return Row(
        children: [
          for (var i = 0; i < buttons.length; i++) ...[
            if (i > 0) const SizedBox(width: RvmSpacing.sm),
            Expanded(
              child: _button(buttons[i],
                  horizontalPadding: teamButtonPairedPadding),
            ),
          ],
        ],
      );
    });
  }
}

/// "Find by exact number": the number, given back trimmed on Find (nothing
/// on Cancel, nor while it is shorter than ten). The dialog owns its
/// field's controller and lets it go only once the dialog is gone, after
/// its closing fade.
///
/// The title and the field scroll between the pinned actions
/// (`scrollable`): the field takes the focus as the dialog opens, so the
/// keyboard is up, and on a 320 x 568 phone the dialog overflowed by 23 px
/// at text x1.5 and by 252 px at x3 (#156 review).
class _LookupDialog extends StatefulWidget {
  const _LookupDialog();

  @override
  State<_LookupDialog> createState() => _LookupDialogState();
}

class _LookupDialogState extends State<_LookupDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('Find by exact number'),
        content: TeamField(
          label: 'Full phone number',
          child: TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.phone,
            maxLength: 16,
            buildCounter: TeamField.limitCounter,
            decoration: const InputDecoration(hintText: '10 digits'),
          ),
        ),
        actions: [
          TeamDialogActions(
            confirmLabel: 'Find',
            onConfirm: () {
              final value = _controller.text.trim();
              if (value.length < 10) return;
              Navigator.of(context).pop(value);
            },
          ),
        ],
      );
}
