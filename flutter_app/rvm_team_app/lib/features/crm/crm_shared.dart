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

/// Starts a call from the app: the server opens the call and returns the
/// number once; the phone's dialer opens with it. Then the disposition form is
/// shown, even after the app is killed (the server keeps the open call).
Future<void> startCrmCall(
  BuildContext context, {
  required int leadId,
  String origin = 'dialer',
  bool autoDial = false,
}) async {
  final repo = crmRepository();
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  try {
    final started = await repo.startCall(leadId, origin: origin);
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
  } on Failure catch (failure) {
    messenger.showSnackBar(SnackBar(content: Text(failure.message)));
  }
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

/// One lead (rvm-ds@1, team_app #156 step 18; kit team.crm_leads C05): a kit
/// list row (components.html `.row`) for a [TeamListCard], drawn as the kit
/// draws it, without an icon box: the name in Inter 15/700, the masked
/// number and stage, then the next follow-up, both in body-sm muted (`.row
/// .s`); an overdue follow-up is crimson and 700 (kit `.bad`). Only the
/// masked number is ever shown.
///
/// No avatar, as drawn (design.html and preview-phone.png), although the
/// kit's own team.crm_leads/meta.json lists `team.cmp.TeamAvatar` in
/// `uses_components`. The two sources disagree; every template pass whose
/// meta lists TeamAvatar (approvals, hr_wfh_allowances, me, profile) draws
/// none either, so the list looks carried over from the inventory, where
/// this row had a 40 px initial avatar. Needs design: the drawn look stays
/// until the designer answers (#156 review).
///
/// The row opens the lead ([onTap]); [onCall] is its own 48 px icon button
/// at the end, in the text colour (the orange is 2.5:1 on the card, under
/// the 3:1 an icon needs). The two stay apart for screen readers: the row
/// is one button with its words, Call another.
class CrmLeadTile extends StatelessWidget {
  const CrmLeadTile({
    super.key,
    required this.lead,
    this.onTap,
    this.onCall,
  });

  final CrmLeadSummary lead;
  final VoidCallback? onTap;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final overdue = lead.overdue;
    final sub = RvmType.bodySm.copyWith(color: p.textMuted);
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamFitText(lead.name,
            style: RvmType.body
                .copyWith(fontWeight: FontWeight.w700, color: p.text)),
        TeamFitText('${lead.phoneMasked} · ${lead.stageName}', style: sub),
        if (lead.nextFollowupAt != null)
          TeamFitText(
            'Follow-up ${crmWhen(lead.nextFollowupAt!)}',
            style: overdue
                ? sub.copyWith(color: p.danger, fontWeight: FontWeight.w700)
                : sub,
          ),
      ],
    );
    final row = ConstrainedBox(
      // `.row{min-height:56px;padding:var(--space-2) 0}`.
      constraints: const BoxConstraints(minHeight: TeamListRow.minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: words,
      ),
    );
    return Row(
      children: [
        Expanded(
          child: onTap == null
              ? row
              : MergeSemantics(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(RvmRadius.md),
                      child: row,
                    ),
                  ),
                ),
        ),
        if (onCall != null) ...[
          // `.row{gap:var(--space-3)}`.
          const SizedBox(width: RvmSpacing.s3),
          IconButton(
            tooltip: 'Call',
            onPressed: onCall,
            icon: const Icon(Icons.call_outlined, size: 22),
          ),
        ],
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
