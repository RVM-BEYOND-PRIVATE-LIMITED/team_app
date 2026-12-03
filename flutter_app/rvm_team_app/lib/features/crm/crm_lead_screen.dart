import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_module_access.dart';
import 'crm_reassign.dart';
import 'crm_shared.dart';

/// `/crm/lead/:id` — the lead and its timeline (team_app #51, item 7).
///
/// Hand-drawn in rvm-ds@1 (team_app #156, plan step 16; kit
/// team.crm_lead): the app bar "Lead" with Refresh (C01); the summary block
/// with the lead (two-initial avatar, the name as the h1, the masked number
/// and source in mono), its pills (the stage as the light pill first), the
/// follow-up (danger-on-shell when overdue), the last remark and "Call"
/// (C02, the one fade); then the actions in a two-column grid (C03 Finish
/// form, N01 WhatsApp, C04 Add reference, C05 Transfer to me, and Reassign
/// for a lead the caller may move), the details
/// as list rows and the timeline with mono times.
///
/// N01: the WhatsApp button the app already has (a template the server
/// sends), restyled as the kit's WhatsApp fade. The number is never shown:
/// the caller picks a template and the server sends it. Opening a WhatsApp
/// chat instead would need a masked link from the backend (kit Q-WA).
class CrmLeadScreen extends StatelessWidget {
  const CrmLeadScreen({super.key, required this.leadId});

  final int leadId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CrmLeadBloc(crmRepository(), leadId)
        ..add(const CrmLeadLoadRequested()),
      child: const _CrmLeadView(),
    );
  }
}

class _CrmLeadView extends StatelessWidget {
  const _CrmLeadView();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<CrmLeadBloc, CrmLeadState>(
      listenWhen: (a, b) => a.message != b.message || a.failure != b.failure,
      listener: (context, state) {
        final message = state.message;
        if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final lead = state.lead;
        return Scaffold(
          backgroundColor: p.bg,
          appBar: AppBar(
            title: const Text('Lead'),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () =>
                    context.read<CrmLeadBloc>().add(const CrmLeadRefreshed()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          // Before the first answer (the bloc's first frame) and while it
          // loads: the kit's grey blocks, never a spinner.
          body: lead == null && state.failure == null && !_answered(state)
              ? const AppLoading(label: 'Loading the lead…')
              : state.failure != null && lead == null
                  ? crmFailure(state.failure,
                      onRetry: () => context
                          .read<CrmLeadBloc>()
                          .add(const CrmLeadRefreshed()))
                  : lead == null
                      ? const AppEmpty(
                          message: 'This lead is not available.',
                          icon: Icons.person_off_outlined)
                      : _LeadBody(lead: lead, state: state),
        );
      },
    );
  }

  /// Whether the lead has been asked for and answered (with no lead: the
  /// empty state), as opposed to not asked yet or still loading.
  static bool _answered(CrmLeadState state) =>
      !state.loading && state != const CrmLeadState();
}

class _LeadBody extends StatelessWidget {
  const _LeadBody({required this.lead, required this.state});

  final CrmLeadDetail lead;
  final CrmLeadState state;

  /// The longest a pull waits for the lead.
  static const _refreshTimeout = Duration(seconds: 20);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final summary = lead.summary;
    final source = [summary.phoneMasked, summary.campaignName]
        .where((v) => v.isNotEmpty)
        .join(' · ');
    final remark = summary.latestRemark;
    return RefreshIndicator(
      onRefresh: () async {
        final bloc = context.read<CrmLeadBloc>();
        final answered = bloc.stream
            .firstWhere((s) => !s.loading)
            .then<void>((_) {}, onError: (_) {});
        bloc.add(const CrmLeadRefreshed());
        await answered.timeout(_refreshTimeout, onTimeout: () {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // The summary block (design.html `.hero`), scrolling with the page.
          TeamSummaryBlock(
            children: [
              Row(
                children: [
                  TeamAvatar(name: summary.name, size: 48, twoInitials: true),
                  // `.hstack{gap:var(--space-2)}`.
                  const SizedBox(width: RvmSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TeamFitText(summary.name,
                            style: RvmType.h1.copyWith(color: p.onShell)),
                        if (source.isNotEmpty)
                          // The masked number only, never the real one, but in
                          // the full on-shell colour so it reads at a glance.
                          Text(source, style: crmPhoneStyle(context, onShell: true)),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: RvmSpacing.sm,
                runSpacing: RvmSpacing.sm,
                children: [
                  TeamHeaderPill(label: summary.stageName, strong: true),
                  if (summary.tagName != null)
                    TeamHeaderPill(label: summary.tagName!),
                  if (summary.ownerName != null)
                    TeamHeaderPill(label: 'Owner: ${summary.ownerName}'),
                  if (lead.whatsappOptOut)
                    const TeamHeaderPill(label: 'WhatsApp opted out'),
                  if (summary.attempts > 0)
                    TeamHeaderPill(label: '${summary.attempts} attempts'),
                ],
              ),
              if (summary.nextFollowupAt != null)
                Row(
                  children: [
                    // The words say "due"; the icon says overdue apart
                    // from the colour.
                    Icon(
                      summary.overdue ? Icons.error_outline : Icons.schedule,
                      size: RvmSize.iconSm,
                      color: summary.overdue ? p.dangerOnShell : p.shellMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Follow-up ${crmWhen(summary.nextFollowupAt!)}',
                        style: RvmType.bodySm.copyWith(
                          color:
                              summary.overdue ? p.dangerOnShell : p.shellMuted,
                          fontWeight: summary.overdue
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              if (remark != null && remark.isNotEmpty)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text('“$remark”',
                          style: RvmType.bodySm.copyWith(
                              color: p.shellMuted,
                              fontStyle: FontStyle.italic)),
                    ),
                    IconButton(
                      tooltip: 'Copy remark',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _copyRemark(context, remark),
                      icon: Icon(Icons.copy_rounded,
                          size: RvmSize.iconSm, color: p.shellMuted),
                    ),
                    if (crmMayEditLead(summary))
                      IconButton(
                        tooltip: 'Edit remark',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _editRemark(context, remark),
                        icon: Icon(Icons.edit_outlined,
                            size: RvmSize.iconSm, color: p.onShell),
                      ),
                  ],
                ),
              TeamFadeButton(
                label: 'Call',
                icon: Icons.call_outlined,
                size: TeamButtonSize.xl,
                block: true,
                onPressed: summary.stageKind.isFinal
                    ? null
                    : () => startCrmCall(context,
                        leadId: lead.id,
                        lead: lead.summary,
                        altPhoneMasked: lead.altPhoneMasked,
                        properties: lead.properties,
                        whatsappOptOut: lead.whatsappOptOut),
              ),
            ],
          ),
          Padding(
            // `.body{padding:var(--space-5);gap:var(--space-4)}`.
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ActionGrid(buttons: [
                  if (lead.openCallId != null)
                    (
                      label: 'Finish form',
                      icon: Icons.edit_outlined,
                      whatsapp: false,
                      onPressed: () =>
                          context.push('/crm/lead/${lead.id}/dispose'
                              '?callId=${lead.openCallId}&origin=dialer'),
                    ),
                  if (state.templates.isNotEmpty && !lead.whatsappOptOut)
                    (
                      label: 'WhatsApp',
                      icon: Icons.chat_bubble_outline_rounded,
                      whatsapp: true,
                      onPressed: state.busy
                          ? null
                          : () => _whatsapp(context, state.templates),
                    ),
                  // The kit draws these two without an icon.
                  (
                    label: 'Add reference',
                    icon: null,
                    whatsapp: false,
                    onPressed:
                        state.busy ? null : () => _addReference(context, lead),
                  ),
                  // Team Leader and above only: a caller gets
                  // CRM_LEVEL_REQUIRED from the server.
                  if (crmCanSelfTransfer())
                    (
                      label: 'Transfer to me',
                      icon: null,
                      whatsapp: false,
                      onPressed: state.busy
                          ? null
                          : () => _transfer(context, summary.ownerName),
                    ),
                  // KP, 3 Dec 2026: anyone may give a lead they own to
                  // someone else; Team Leader and above any lead in reach
                  // (the web's rule; the server refuses the rest).
                  if (crmMayEditLead(summary))
                    (
                      label: 'Reassign',
                      icon: null,
                      whatsapp: false,
                      onPressed:
                          state.busy ? null : () => _reassign(context, lead),
                    ),
                ]),
                if (lead.properties.values.any((v) => v.trim().isNotEmpty)) ...[
                  const SizedBox(height: RvmSpacing.md),
                  const TeamSectionHeader(title: 'Details'),
                  const SizedBox(height: RvmSpacing.md),
                  TeamListCard(rows: [
                    for (final entry in lead.properties.entries)
                      if (entry.value.trim().isNotEmpty)
                        TeamListRow(title: entry.key, subtitle: entry.value),
                  ]),
                ],
                const SizedBox(height: RvmSpacing.md),
                TeamSectionHeader(
                    title: 'Timeline', count: '${state.timeline.length}'),
                const SizedBox(height: RvmSpacing.md),
                if (state.timeline.isEmpty)
                  Text('No activity yet.',
                      style: RvmType.bodySm.copyWith(color: p.textMuted))
                else
                  // `.stack{gap:var(--space-3)}`: each event in body-sm 700
                  // over its time and who, in mono.
                  for (var i = 0; i < state.timeline.length; i++) ...[
                    if (i > 0) const SizedBox(height: RvmSpacing.s3),
                    _TimelineEvent(event: state.timeline[i]),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyRemark(BuildContext context, String remark) async {
    await Clipboard.setData(ClipboardData(text: remark));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Remark copied.')));
  }

  Future<void> _editRemark(BuildContext context, String current) async {
    final edited = await showTeamDialog<String>(
      context: context,
      builder: (_) => _RemarkDialog(initial: current),
    );
    if (edited == null || !context.mounted) return;
    context.read<CrmLeadBloc>().add(CrmLeadRemarkUpdated(edited));
  }

  Future<void> _transfer(BuildContext context, String? owner) async {
    final ok = await showTeamDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Transfer to me?'),
        content: Text(owner == null
            ? 'This lead will become yours.'
            : 'This lead belongs to $owner. It will become yours.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Transfer')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.read<CrmLeadBloc>().add(const CrmLeadTransferRequested());
    }
  }

  /// Reassign: once the lead moves, a Team Leader and above stay on it (it
  /// reloads with its new owner); anyone else leaves it, as it is no longer
  /// theirs, and the screen they came from is told (true) so it reloads.
  Future<void> _reassign(BuildContext context, CrmLeadDetail lead) async {
    final bloc = context.read<CrmLeadBloc>();
    final router = GoRouter.maybeOf(context);
    final navigator = Navigator.of(context);
    final choice = await reassignCrmLead(context,
        leadId: lead.id,
        ownerId: lead.summary.ownerId ?? crmMeOrNull()?.userId);
    if (choice == null) return;
    if (choice.moved != true || crmCanReallot()) {
      bloc.add(const CrmLeadRefreshed());
    } else if (router != null && router.canPop()) {
      router.pop(true);
    } else if (navigator.canPop()) {
      navigator.pop(true);
    } else {
      router?.go('/crm/leads');
    }
  }

  Future<void> _addReference(BuildContext context, CrmLeadDetail lead) async {
    final reference = await showTeamDialog<({String name, String phone})>(
      context: context,
      builder: (_) => const _ReferenceDialog(),
    );
    if (reference != null && context.mounted) {
      context.read<CrmLeadBloc>().add(
          CrmLeadReferenceAdded(name: reference.name, phone: reference.phone));
    }
  }

  Future<void> _whatsapp(
      BuildContext context, List<CrmWaTemplate> templates) async {
    final chosen = await showTeamDialog<CrmWaTemplate>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('WhatsApp template'),
        children: [
          for (final template in templates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(template),
              child: ListTile(
                title: Text(template.name),
                subtitle: Text(template.preview ?? template.language),
              ),
            ),
        ],
      ),
    );
    if (chosen != null && context.mounted) {
      context.read<CrmLeadBloc>().add(CrmLeadWhatsappSent(chosen.id));
    }
  }
}

/// "Add a reference": a friend's name and phone, given back trimmed on Add
/// (nothing on Cancel). The dialog owns its fields' controllers and lets
/// them go only once it is gone: they used to be disposed as soon as the
/// dialog answered, while its closing transition still drew the fields ("A
/// TextEditingController was used after being disposed", found by the
/// #156 review's press test).
class _ReferenceDialog extends StatefulWidget {
  const _ReferenceDialog();

  @override
  State<_ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends State<_ReferenceDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add a reference'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Friend’s name')),
            const SizedBox(height: 10),
            TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 16,
                decoration: const InputDecoration(labelText: 'Phone number')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(context)
                  .pop((name: _name.text.trim(), phone: _phone.text.trim())),
              child: const Text('Add')),
        ],
      );
}

/// "Edit remark": the lead panel's latest remark, changeable in place. The
/// server writes it to `latest_remark` and adds a timeline row; a caller may
/// edit only their own lead (`403 CRM_NOT_YOUR_LEAD` otherwise).
class _RemarkDialog extends StatefulWidget {
  const _RemarkDialog({required this.initial});

  final String initial;

  @override
  State<_RemarkDialog> createState() => _RemarkDialogState();
}

class _RemarkDialogState extends State<_RemarkDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('Edit remark'),
        content: TeamField(
          label: 'Remark',
          child: TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            maxLength: 2000,
            buildCounter: TeamField.limitCounter,
          ),
        ),
        actions: [
          TeamDialogActions(
            confirmLabel: 'Save',
            onConfirm: () {
              final value = _controller.text.trim();
              if (value.isEmpty) return;
              Navigator.of(context).pop(value);
            },
          ),
        ],
      );
}

/// One action of [_ActionGrid].
typedef _GridAction = ({
  String label,
  IconData? icon,
  bool whatsapp,
  VoidCallback? onPressed,
});

/// The lead's actions (design.html `.grid2`): md buttons in two equal
/// columns 12 apart, each row as tall as its tallest, the last one alone
/// in the left column when the count is odd. There are one to five
/// (Finish form only while a form is open, WhatsApp only with templates
/// and no opt-out, Transfer to me for Team Leader and above, Reassign for a
/// lead the caller may move). When a label would not fit its column on one line (a
/// 320 px phone, large text) they stack in one column instead.
class _ActionGrid extends StatelessWidget {
  const _ActionGrid({required this.buttons});

  final List<_GridAction> buttons;

  Widget _button(_GridAction b) => b.whatsapp
      ? TeamWhatsAppButton(
          label: b.label,
          icon: b.icon,
          size: TeamButtonSize.md,
          block: true,
          onPressed: b.onPressed)
      : TeamOutlineButton(
          label: b.label,
          icon: b.icon,
          size: TeamButtonSize.md,
          block: true,
          onPressed: b.onPressed);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final half = (box.maxWidth - RvmSpacing.s3) / 2;
      final twoColumns = buttons.every((b) =>
          teamButtonOneLineWidth(context, b.label,
              icon: b.icon, size: TeamButtonSize.md) <=
          half);
      if (!twoColumns) {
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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < buttons.length; i += 2) ...[
            if (i > 0) const SizedBox(height: RvmSpacing.s3),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _button(buttons[i])),
                  const SizedBox(width: RvmSpacing.s3),
                  Expanded(
                    child: i + 1 < buttons.length
                        ? _button(buttons[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    });
  }
}

/// One timeline event (design.html Timeline `.stack`): what happened in
/// body-sm 700, then when and who in JetBrains Mono, muted.
class _TimelineEvent extends StatelessWidget {
  const _TimelineEvent({required this.event});

  final CrmTimelineEvent event;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final meta = [
      if (event.at != null) crmWhen(event.at!),
      if (event.actorName != null) event.actorName!,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(event.label,
            style: RvmType.bodySm
                .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        if (meta.isNotEmpty)
          Text(meta, style: RvmType.mono.copyWith(color: p.textMuted)),
      ],
    );
  }
}
