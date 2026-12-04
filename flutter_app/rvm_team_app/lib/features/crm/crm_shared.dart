import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/crm_repository.dart';
import '../../domain/crm_models.dart';
import '../../platform/call_launcher.dart';
import '../../widgets/blocked_state.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_refresh.dart';

/// The CRM's repository, or null where the app's graph is not wired (a widget
/// test or a screen pumped on its own). Production always registers it.
CrmRepository? crmRepositoryOrNull() {
  final getIt = GetIt.instance;
  return getIt.isRegistered<CrmRepository>() ? getIt<CrmRepository>() : null;
}

/// The CRM repository in production. A screen built without the app's graph
/// (a widget test) asks [crmRepositoryOrNull] instead and shows a quiet error.
CrmRepository crmRepository() {
  final repository = crmRepositoryOrNull();
  if (repository == null) {
    throw StateError('The Sales CRM repository is not registered.');
  }
  return repository;
}

/// The one bus that tells an open CRM screen a saved call changed its numbers,
/// or null where the graph is not wired (a widget test). See [CrmRefreshBus].
CrmRefreshBus? crmRefreshBusOrNull() {
  final getIt = GetIt.instance;
  return getIt.isRegistered<CrmRefreshBus>() ? getIt<CrmRefreshBus>() : null;
}

/// The exact words a `403 PERFORMANCE_RESTRICTED` shows (#161). The
/// Performance screens (#163) show this and leave the screen; the hub never
/// offers the entry unless `/crm/module` lists `performance`.
const crmPerformanceRestrictedMessage =
    'Performance is only for the sales lead the CEO has named.';

/// True for the refusal the Performance screens map to
/// [crmPerformanceRestrictedMessage].
bool isCrmPerformanceRestricted(Failure? failure) =>
    failure is ForbiddenFailure && failure.code == 'PERFORMANCE_RESTRICTED';

/// The blocked screen for a CRM refusal, or a normal error with a retry.
Widget crmFailure(
  Failure? failure, {
  required VoidCallback onRetry,
}) {
  final blocked = blockedReasonFor(failure);
  if (blocked != null) {
    return BlockedState(
      reason: blocked,
      message: failure?.message,
      actionLabel: 'Try again',
      onAction: onRetry,
    );
  }
  return AppError(
    message: failure?.message ?? 'The CRM could not be loaded.',
    onRetry: onRetry,
  );
}

/// "Find by exact number" (pack 01 team.crm_home N01 / team.crm_leads C01):
/// opens the number dialog and, when the exact number matches a lead, opens
/// that lead. The number travels in a request body only; the lookup is logged
/// by the server. Nothing happens on Cancel or while the number is shorter
/// than ten digits.
Future<void> findCrmLeadByNumber(BuildContext context) async {
  final phone = await showTeamDialog<String>(
    context: context,
    builder: (_) => const CrmLookupDialog(),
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
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('That lead belongs to ${result.ownerName}.')));
    }
    context.push('/crm/lead/${lead.id}');
  } on Failure catch (failure) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(failure.message)));
  }
}

/// The masked number the way the CRM shows it: JetBrains Mono, one step above
/// the caption and in the full text colour, so it reads at a glance without
/// ever showing the real number. [onShell] is for the dark summary block.
TextStyle crmPhoneStyle(BuildContext context, {bool onShell = false}) {
  final p = context.palette;
  return RvmType.mono.copyWith(
    fontSize: 14,
    height: 20 / 14,
    color: onShell ? p.onShell : p.text,
    fontWeight: FontWeight.w700,
  );
}

/// The call-screen context (`POST /crm/leads/:id/call` reply) handed to the
/// form after the dialer opens. It is kept by call id and taken once; a form
/// restored after an app kill simply has no context.
abstract final class CrmCallContextStore {
  static final Map<int, CrmCallContext> _byCall = {};

  static void put(int callId, CrmCallContext? context) {
    if (context != null) _byCall[callId] = context;
  }

  static CrmCallContext? take(int callId) => _byCall.remove(callId);
}

/// Starts a call from the app: the server opens the call and returns the
/// number once; the phone's dialer opens with it. Then the disposition form is
/// shown, even after the app is killed (the server keeps the open call).
///
/// One tap: the lead's context is already shown on the form ([CrmLeadContextCard]),
/// so no confirmation stands between the Call button and the dialer. The other
/// arguments are kept for the screens that already hold the lead; auto-dial
/// (a saved call asking for the next one) is the same one step.
Future<void> startCrmCall(
  BuildContext context, {
  required int leadId,
  CrmLeadSummary? lead,
  String? altPhoneMasked,
  Map<String, String>? properties,
  bool whatsappOptOut = false,
  String origin = 'dialer',
  bool autoDial = false,
}) async {
  final repo = crmRepository();
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  try {
    final started = await repo.startCall(leadId, origin: origin);
    if (started.dispositionPending) {
      if (!context.mounted) return;
      final opened =
          await finishOpenCrmCall(context, repo: repo, origin: origin);
      if (!opened) {
        messenger.showSnackBar(const SnackBar(
            content: Text("Finish the open call's form first.")));
      }
      return;
    }
    CrmCallContextStore.put(started.callId, started.context);
    final number = started.phone;
    if (number == null || number.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content: Text('The call opened but the number was not returned.')));
      return;
    }
    final result = await GetIt.instance<CallLauncher>().dialNumber(number);
    if (result is CallLaunchFailure) {
      messenger.showSnackBar(SnackBar(content: Text(result.message)));
    }
    router.push('/crm/lead/$leadId/dispose?callId=${started.callId}'
        '&origin=$origin${autoDial ? '&autoDial=1' : ''}');
  } on BadResponseFailure catch (failure) {
    // A call is still open: the server refuses to start another until its form
    // is saved (`409 DISPOSITION_PENDING`). Send the caller back to that form
    // instead of showing the server's refusal as a dead end.
    if (failure.code == 'DISPOSITION_PENDING') {
      if (!context.mounted) return;
      final opened = await finishOpenCrmCall(context, repo: repo, origin: origin);
      if (!opened) {
        messenger.showSnackBar(const SnackBar(
            content: Text("Finish the open call's form first.")));
      }
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(failure.message)));
  } on Failure catch (failure) {
    messenger.showSnackBar(SnackBar(content: Text(failure.message)));
  }
}

/// Starts a call, unless a call is already open: then it opens that call's
/// form instead. The home knows the open call, so a queue card never has to
/// wait for the server's `409 DISPOSITION_PENDING`.
void startCrmCallOrFinishOpen(
  BuildContext context, {
  required int leadId,
  CrmLeadSummary? lead,
  CrmOpenCall? openCall,
  String origin = 'dialer',
}) {
  if (openCall != null) {
    context.push('/crm/lead/${openCall.leadId}/dispose'
        '?callId=${openCall.callId}&origin=dialer');
    return;
  }
  startCrmCall(context, leadId: leadId, lead: lead, origin: origin);
}

/// Opens the call the server says is still open (its answer to
/// `DISPOSITION_PENDING`). Returns false when the home has no open call, so the
/// caller can say what to do instead. The server refuses a new call until the
/// open one's form is saved, so every "call" button goes through this.
Future<bool> finishOpenCrmCall(
  BuildContext context, {
  CrmRepository? repo,
  String origin = 'dialer',
}) async {
  final repository = repo ?? crmRepository();
  CrmOpenCall? open;
  try {
    open = (await repository.home()).openCall;
  } on Failure {
    open = null;
  } catch (_) {
    open = null;
  }
  if (!context.mounted) return open != null;
  if (open == null) return false;
  GoRouter.of(context).push('/crm/lead/${open.leadId}/dispose'
      '?callId=${open.callId}&origin=$origin');
  return true;
}

/// Picks up a Call started on the web: fetches the number once and opens the
/// dialer, then the form. A stale hand-off never opens the dialer.
Future<void> openWebCrmCall(
  BuildContext context, {
  required int callId,
  required int leadId,
}) async {
  final repo = crmRepository();
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  try {
    final number = await repo.dial(callId);
    final result = await GetIt.instance<CallLauncher>().dialNumber(number);
    if (result is CallLaunchFailure) {
      messenger.showSnackBar(SnackBar(content: Text(result.message)));
      return;
    }
    router.pushReplacement(
        '/crm/lead/$leadId/dispose?callId=$callId&origin=callback');
  } on Failure catch (failure) {
    messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    router.go('/crm');
  }
}

/// The CRM's highlight card (kit `.card.note`: the orange tint, "something
/// needs the user"; team.crm_home C01): a 40 px icon box in the dark
/// pill's colours, the [title] in 700 over its [subtitle] in body-sm, the
/// chevron. The open call's "Finish this call" and the quiz of the day.
class CrmNoteCard extends StatelessWidget {
  const CrmNoteCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      variant: TeamCardVariant.highlight,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.inverse,
              borderRadius: BorderRadius.circular(RvmRadius.md),
            ),
            child: Icon(icon, size: RvmSize.iconMd, color: p.onInverse),
          ),
          // `.hstack{gap:var(--space-2)}`.
          const SizedBox(width: RvmSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamFitText(title,
                    style: RvmType.body
                        .copyWith(fontWeight: FontWeight.w700, color: p.text)),
                TeamFitText(subtitle,
                    style: RvmType.bodySm.copyWith(color: p.text)),
              ],
            ),
          ),
          const SizedBox(width: RvmSpacing.sm),
          Icon(Icons.chevron_right_rounded,
              size: RvmSize.iconMd, color: p.text),
        ],
      ),
    );
  }
}

/// The big orange circular Call button on a lead card (pack 01
/// team.crm_leads N02, team.crm_home N04): the kit's primary fade in a disc,
/// 48 px so it keeps the app's minimum tap target, with a dark phone icon.
/// It is its own button for screen readers; the card's words open the lead.
class CrmCallCircleButton extends StatelessWidget {
  const CrmCallCircleButton({
    super.key,
    this.onPressed,
    this.leadName,
  });

  final VoidCallback? onPressed;
  final String? leadName;

  static const size = 48.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: leadName == null ? 'Call' : 'Call $leadName',
      child: Tooltip(
        message: 'Call',
        child: SizedBox(
          width: size,
          height: size,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: p.primaryGradient,
                shape: BoxShape.circle,
              ),
              child: InkWell(
                onTap: onPressed,
                customBorder: const CircleBorder(),
                child: Icon(Icons.call_rounded,
                    size: 22, color: p.onPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One lead card (pack 01 team.crm_leads C05): a soft grey card with the
/// name over the masked number and stage, the tag pill, the follow-up and
/// attempts row (the follow-up in danger when overdue), the latest remark
/// and the big orange circular Call button. Only the masked number is ever
/// shown. The words open the lead ([onTap]); [onCall] calls it straight
/// from the list without opening it; [onReassign] (My Leads, KP 3 Dec 2026)
/// adds "Reassign" under them.
class CrmLeadTile extends StatelessWidget {
  const CrmLeadTile({
    super.key,
    required this.lead,
    this.onTap,
    this.onCall,
    this.onReassign,
  });

  final CrmLeadSummary lead;
  final VoidCallback? onTap;
  final VoidCallback? onCall;
  final VoidCallback? onReassign;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final overdue = lead.overdue;
    final sub = RvmType.bodySm.copyWith(color: p.textMuted);
    final phoneLine = RvmType.bodySm
        .copyWith(color: p.text, fontWeight: FontWeight.w600);
    final remark = lead.latestRemark?.trim();
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lead.name,
            style: RvmType.body
                .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: RvmSpacing.xs),
        Wrap(
          spacing: RvmSpacing.sm,
          runSpacing: RvmSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('${lead.phoneMasked} · ${lead.stageName}', style: phoneLine),
            if (lead.tagName != null && lead.tagName!.isNotEmpty)
              TeamPill(label: lead.tagName!, tone: TeamPillTone.orange),
          ],
        ),
        if (lead.nextFollowupAt != null || lead.attempts > 0) ...[
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (lead.nextFollowupAt != null)
                TeamPill(
                  label: overdue
                      ? 'Overdue · ${crmWhen(lead.nextFollowupAt!)}'
                      : 'Follow-up ${crmWhen(lead.nextFollowupAt!)}',
                  tone: overdue ? TeamPillTone.danger : TeamPillTone.neutral,
                ),
              if (lead.attempts > 0)
                Text('${lead.attempts} attempts', style: sub),
            ],
          ),
        ],
        if (remark != null && remark.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(remark,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: sub),
        ],
      ],
    );
    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: onTap == null
              ? words
              : MergeSemantics(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(RvmRadius.md),
                      child: words,
                    ),
                  ),
                ),
        ),
        if (onCall != null) ...[
          const SizedBox(width: RvmSpacing.sm),
          CrmCallCircleButton(onPressed: onCall, leadName: lead.name),
        ],
      ],
    );
    if (onReassign == null) return TeamCard(child: body);
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          body,
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TeamTextButton(
              label: 'Reassign',
              icon: Icons.person_add_alt_1_outlined,
              size: TeamButtonSize.sm,
              onPressed: onReassign,
            ),
          ),
        ],
      ),
    );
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
class CrmLookupDialog extends StatefulWidget {
  const CrmLookupDialog({super.key});

  @override
  State<CrmLookupDialog> createState() => _CrmLookupDialogState();
}

class _CrmLookupDialogState extends State<CrmLookupDialog> {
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

/// The lead's context — who the caller is talking to and what the lead is
/// about — as the web CRM's lead panel shows it, at the top of the disposition
/// form, so the caller never dials blind.
///
/// The name, masked number and alternate, campaign and source, the stage and
/// tag, the owner, the queue status, the attempts, the next follow-up and the
/// last contact, the latest remark, and every filled custom field (when the
/// screen holds the full detail). The number stays masked, as everywhere in
/// the CRM; the real one only goes to the dialer from `startCrmCall`.
///
/// [stageName] and [statusLabel] let the call form show the stage its caller
/// has just picked, instead of the one the lead had when the form opened;
/// without them the lead's own values are used.
class CrmLeadContextCard extends StatelessWidget {
  const CrmLeadContextCard({
    super.key,
    required this.summary,
    this.altPhoneMasked,
    this.properties,
    this.whatsappOptOut = false,
    this.card = true,
    this.stageName,
    this.statusLabel,
  });

  final CrmLeadSummary summary;
  final String? altPhoneMasked;
  final Map<String, String>? properties;
  final bool whatsappOptOut;

  /// True draws the kit card (the disposition form); false is the bare
  /// column a dialog's content already sits on.
  final bool card;

  /// The stage to show when the caller has moved the form's Stage dropdown.
  final String? stageName;

  /// The status to show for that stage; null falls back to the lead's queue
  /// status.
  final String? statusLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final phones = [
      summary.phoneMasked,
      if (altPhoneMasked != null && altPhoneMasked!.isNotEmpty)
        'Alt $altPhoneMasked',
    ].where((value) => value.isNotEmpty).join(' · ');
    final campaign = [summary.campaignName, summary.source]
        .where((value) => value.isNotEmpty)
        .join(' · ');
    final status = statusLabel ?? _statusLabel(summary.status);
    final shownStage = stageName ?? summary.stageName;
    final filled = [
      for (final entry in (properties ?? const <String, String>{}).entries)
        if (entry.value.trim().isNotEmpty) entry,
    ];
    final remark = summary.latestRemark?.trim();
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TeamAvatar(name: summary.name, size: 44, twoInitials: true),
            const SizedBox(width: RvmSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TeamFitText(summary.name,
                      style: RvmType.h3.copyWith(color: p.text)),
                  if (phones.isNotEmpty)
                    TeamFitText(phones, style: crmPhoneStyle(context)),
                  if (campaign.isNotEmpty)
                    TeamFitText(campaign,
                        style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: RvmSpacing.sm),
        Wrap(
          spacing: RvmSpacing.sm,
          runSpacing: RvmSpacing.sm,
          children: [
            TeamPill(label: shownStage, tone: TeamPillTone.dark),
            if (summary.tagName != null && summary.tagName!.isNotEmpty)
              TeamPill(label: summary.tagName!),
            if (summary.ownerName != null && summary.ownerName!.isNotEmpty)
              TeamPill(label: 'Owner: ${summary.ownerName}'),
            if (status != null) TeamPill(label: status),
            if (summary.attempts > 0)
              TeamPill(label: '${summary.attempts} attempts'),
            if (whatsappOptOut)
              const TeamPill(
                  label: 'WhatsApp opted out', tone: TeamPillTone.warning),
          ],
        ),
        if (summary.nextFollowupAt != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          _factLine(
            context,
            icon: summary.overdue ? Icons.error_outline : Icons.schedule,
            text: 'Follow-up ${crmWhen(summary.nextFollowupAt!)}',
            danger: summary.overdue,
          ),
        ],
        if (summary.lastContactAt != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          _factLine(
            context,
            icon: Icons.history_rounded,
            text: 'Last contact ${crmWhen(summary.lastContactAt!)}',
          ),
        ],
        if (remark != null && remark.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text('“$remark”',
              style: RvmType.bodySm
                  .copyWith(color: p.textMuted, fontStyle: FontStyle.italic)),
        ],
        if (filled.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          Divider(color: p.border, height: 1),
          const SizedBox(height: RvmSpacing.sm),
          for (final entry in filled)
            Padding(
              padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 108,
                    child: Text(entry.key,
                        style: RvmType.caption.copyWith(color: p.textMuted)),
                  ),
                  const SizedBox(width: RvmSpacing.sm),
                  Expanded(
                    child: Text(entry.value,
                        style: RvmType.bodySm.copyWith(color: p.text)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
    return card ? TeamCard(child: content) : content;
  }

  static String? _statusLabel(String status) {
    if (status.isEmpty) return null;
    for (final bucket in CrmBucket.values) {
      if (bucket.wire == status) return bucket.label;
    }
    return status;
  }

  Widget _factLine(
    BuildContext context, {
    required IconData icon,
    required String text,
    bool danger = false,
  }) {
    final p = context.palette;
    return Row(
      children: [
        Icon(icon,
            size: RvmSize.iconSm, color: danger ? p.danger : p.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: RvmType.bodySm.copyWith(
                color: danger ? p.danger : p.textMuted,
                fontWeight: danger ? FontWeight.w700 : FontWeight.w500,
              )),
        ),
      ],
    );
  }
}

String crmWhen(DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final time = crmTime(local);
  if (day == today) return time;
  if (day == today.subtract(const Duration(days: 1))) return 'yesterday $time';
  if (day == today.add(const Duration(days: 1))) return 'tomorrow $time';
  return '${local.day}/${local.month} $time';
}

String crmTime(DateTime value) {
  final h = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final m = value.minute.toString().padLeft(2, '0');
  return '$h:$m ${value.hour < 12 ? 'AM' : 'PM'}';
}

String crmDay(DateTime value) => '${value.day.toString().padLeft(2, '0')}/'
    '${value.month.toString().padLeft(2, '0')}/${value.year}';

Future<DateTime?> pickCrmDateTime(
    BuildContext context, DateTime initial) async {
  final date = await showRvmDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime.now().subtract(const Duration(days: 1)),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

/// The count under a list (KP, 4 Dec 2026: "total lead count should be
/// visible"): "Showing 50 of 1,248 leads" when more exist than are shown,
/// else "12 leads". `total` is the server's count (null: not counted).
String crmCountLine(int shown, int? total) {
  String word(int n) => n == 1 ? 'lead' : 'leads';
  if (total != null && total > shown) {
    return 'Showing ${crmGroupDigits(shown)} of ${crmGroupDigits(total)} '
        '${word(total)}';
  }
  return '${crmGroupDigits(shown)} ${word(shown)}';
}

/// 1248 -> "1,248", 123456 -> "1,23,456" (the Indian grouping the web shows).
String crmGroupDigits(int n) {
  final s = n.abs().toString();
  if (s.length <= 3) return n < 0 ? '-$s' : s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${n < 0 ? '-' : ''}${parts.join(',')},$last3';
}

/// One tag choice of the filter: a name and every tag id that carries it.
class CrmTagChoice {
  const CrmTagChoice(this.name, this.ids);
  final String name;
  final List<int> ids;
}

/// The tag filter's chips (KP, 4 Dec 2026, the Sales Head: "tags should show
/// tags only, not stage or status, and the same rule for every tab"): one
/// chip per tag name, A to Z, standing for that name in every stage. The
/// website's system `hot` tag on OPEN is left out, as on the web and in the
/// call form.
List<CrmTagChoice> crmTagChoices(List<CrmStage> stages) {
  final byName = <String, CrmTagChoice>{};
  for (final stage in stages) {
    for (final tag in stage.tags) {
      final name = tag.name.trim();
      if (name.isEmpty) continue;
      if (stage.kind == CrmStageKind.open && name.toLowerCase() == 'hot') {
        continue;
      }
      final key = name.toLowerCase();
      final seen = byName[key];
      if (seen == null) {
        byName[key] = CrmTagChoice(name, [tag.id]);
      } else if (!seen.ids.contains(tag.id)) {
        seen.ids.add(tag.id);
      }
    }
  }
  return byName.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
