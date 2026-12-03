import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/crm_models.dart';
import '../../widgets/team_kit.dart';
import 'crm_shared.dart';

// Reassign (KP, 3 Dec 2026: "everyone can reassign to everyone"; "this
// reassign is for my lead only"): every level may give a lead it owns to
// anyone who works leads; Team Lead and up may move any lead in reach. The
// server holds the rule (`POST /crm/leads/:id/reassign`, `403
// CRM_NOT_YOUR_LEAD` otherwise), audits each move and tells the new owner.
//
// The app offers it in three places, as the web does: the call form ("Save
// and reassign…", the result first), the lead screen and each card in My
// Leads.

/// Whom the lead goes to and why, as the dialog gives it back.
class CrmReassignChoice {
  const CrmReassignChoice({
    required this.toUserId,
    required this.toName,
    required this.remark,
    this.moved,
  });

  final String toUserId;
  final String toName;
  final String remark;

  /// When the dialog moved the lead itself ([CrmReassignDialog.leadId]):
  /// true when the owner changed, false when the lead was already theirs.
  /// Null when it only chose (the call form moves the lead after saving).
  final bool? moved;
}

/// Gives lead [leadId] to someone else now: the dialog, then the outcome in
/// a snack bar. Null when the caller cancelled. [ownerId] (the lead's owner
/// now) is left out of the list.
Future<CrmReassignChoice?> reassignCrmLead(
  BuildContext context, {
  required int leadId,
  String? ownerId,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showTeamDialog<CrmReassignChoice>(
    context: context,
    barrierDismissible: false,
    builder: (_) => CrmReassignDialog(exclude: ownerId, leadId: leadId),
  );
  if (choice == null) return null;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Text(choice.moved == false
            ? 'The lead was already with ${choice.toName}.'
            : 'The lead is now with ${choice.toName}.')));
  // The home counts are new on the server.
  if (choice.moved == true) crmRefreshBusOrNull()?.leadMoved();
  return choice;
}

/// "Reassign this lead": whom it goes to and why. The people are everyone
/// who can work leads (`GET /crm/reassign/people`), without [exclude] (the
/// lead's owner now); the reason (3 to 300 letters) stays on the lead's
/// history. Closes by its buttons only.
///
/// With [leadId] the dialog moves the lead itself and stays open on a
/// refusal, saying why; without it, it only gives back the choice (the call
/// form saves the result first, then moves the lead).
class CrmReassignDialog extends StatefulWidget {
  const CrmReassignDialog({
    super.key,
    this.exclude,
    this.leadId,
    this.confirmLabel = 'Reassign',
    this.note = 'The lead goes to them with its follow-up, and they are '
        'told.',
  });

  /// The lead's owner now, left out of the list.
  final String? exclude;

  /// The lead to move on confirm; null only chooses.
  final int? leadId;

  final String confirmLabel;

  /// The line under the fields.
  final String note;

  @override
  State<CrmReassignDialog> createState() => _CrmReassignDialogState();
}

class _CrmReassignDialogState extends State<CrmReassignDialog> {
  final _remark = TextEditingController();
  List<CrmReassignPerson>? _people;
  String? _loadError;
  String? _sendError;
  String? _to;
  bool _sending = false;

  /// One key for this dialog's move, so a retry after a lost answer is not
  /// a second move.
  final String _key = IdempotencyInterceptor.newKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final people = await crmRepository().reassignPeople();
      if (!mounted) return;
      final owner = widget.exclude?.toLowerCase();
      setState(() => _people = [
            for (final person in people)
              if (person.userId.toLowerCase() != owner) person,
          ]);
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() => _loadError = failure.message);
    }
  }

  bool get _ready =>
      !_sending && _to != null && _remark.text.trim().length >= 3;

  Future<void> _confirm() async {
    final to = _to!;
    final name = _people!.firstWhere((person) => person.userId == to).name;
    final remark = _remark.text.trim();
    final leadId = widget.leadId;
    if (leadId == null) {
      Navigator.of(context)
          .pop(CrmReassignChoice(toUserId: to, toName: name, remark: remark));
      return;
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final moved = await crmRepository()
          .reassign(leadId, to, remark, idempotencyKey: _key);
      if (!mounted) return;
      Navigator.of(context).pop(CrmReassignChoice(
          toUserId: to, toName: name, remark: remark, moved: moved));
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sendError = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final people = _people;
    return AlertDialog(
      scrollable: true,
      title: const Text('Reassign this lead'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loadError != null) ...[
            Text(_loadError!, style: RvmType.bodySm.copyWith(color: p.danger)),
            const SizedBox(height: RvmSpacing.sm),
            TeamOutlineButton(label: 'Try again', onPressed: _load),
          ] else if (people == null)
            Text('Loading the people…',
                style: RvmType.bodySm.copyWith(color: p.textMuted))
          else
            TeamField(
              label: 'Give the lead to',
              child: DropdownButtonFormField<String>(
                initialValue: _to,
                isExpanded: true,
                icon: TeamField.dropdownIcon,
                decoration: TeamField.dropdownDecoration,
                style: RvmType.body.copyWith(color: p.text),
                iconEnabledColor: p.textMuted,
                borderRadius: BorderRadius.circular(RvmRadius.md),
                hint: const Text('Choose'),
                items: [
                  for (final person in people)
                    DropdownMenuItem(
                        value: person.userId,
                        child: Text('${person.name} · ${person.levelLabel}',
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _sending ? null : (id) => setState(() => _to = id),
              ),
            ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Why is it moving? (required)',
            child: TextField(
              controller: _remark,
              enabled: !_sending,
              minLines: 2,
              maxLines: 4,
              maxLength: 300,
              buildCounter: TeamField.limitCounter,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(widget.note,
              style: RvmType.caption.copyWith(color: p.textMuted)),
          if (_sendError != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(_sendError!,
                style: RvmType.caption.copyWith(color: p.danger)),
          ],
        ],
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: widget.confirmLabel,
          busy: _sending,
          onConfirm: _ready ? _confirm : null,
        ),
      ],
    );
  }
}
