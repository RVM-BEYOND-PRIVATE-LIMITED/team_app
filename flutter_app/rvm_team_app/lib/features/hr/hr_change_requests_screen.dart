import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';

/// E3/E5: HR's queue of profile-change requests. Deciding records the answer only; HR applies the
/// change in the Scheduler. Backend: `GET /api/ess/hr/change-requests`, `POST .../decide`.
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit
/// team.hr_change_requests): the shell app bar "Profile changes" with its
/// back arrow, the muted "HR review queue" line, each request as a kit card
/// (the field as the h3, the status as a pill, From and To as info rows, the
/// reason, then Approve and Reject while it is pending; C03 and C04), and
/// "Refresh" as a row at the end (C01). There is no single main action on a
/// list, so Approve is the dark pill rather than a second orange fade
/// (README rule 1) and Reject the crimson outline. A failed first load is the
/// kit's error state (C02); none yet, the empty state. The decision dialog
/// owns its field (the #6dfeda0 pattern).
class HrChangeRequestsScreen extends StatefulWidget {
  const HrChangeRequestsScreen({super.key});

  @override
  State<HrChangeRequestsScreen> createState() => _HrChangeRequestsScreenState();
}

class _HrChangeRequestsScreenState extends State<HrChangeRequestsScreen> {
  bool _loading = true;
  Failure? _failure;
  List<ChangeRequest> _requests = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final list = await getIt<EssRepository>().hrChangeRequests();
      if (!mounted) return;
      setState(() {
        _requests = list;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  Future<void> _decide(ChangeRequest r, bool approve) async {
    final note = await showTeamDialog<String>(
      context: context,
      builder: (_) => _DecisionDialog(approve: approve),
    );
    if (note == null || !mounted) return;
    if (!approve && note.length < 3) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('A rejection needs a reason.')));
      return;
    }
    try {
      await getIt<EssRepository>()
          .decideChangeRequest(r.id, approve: approve, note: note);
      await _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Profile changes')),
      body: _body(),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading && _requests.isEmpty) {
      return const AppLoading(label: 'Loading profile changes…');
    }
    if (_failure != null && _requests.isEmpty) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    if (_requests.isEmpty) {
      return const AppEmpty(
          icon: Icons.edit_note, message: 'No change requests.');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text(
            'HR review queue',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.md),
          for (var i = 0; i < _requests.length; i++) ...[
            if (i > 0) const SizedBox(height: RvmSpacing.s3),
            _RequestCard(request: _requests[i], onDecide: _decide),
          ],
          const SizedBox(height: RvmSpacing.md),
          TeamListCard(rows: [
            TeamListRow(
              icon: Icons.refresh_rounded,
              title: 'Refresh',
              onTap: _load,
            ),
          ]),
        ],
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onDecide});

  final ChangeRequest request;
  final Future<void> Function(ChangeRequest, bool) onDecide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = request;
    final tone = switch (r.status) {
      'approved' => TeamPillTone.success,
      'rejected' => TeamPillTone.danger,
      _ => TeamPillTone.warning,
    };
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamFitText(r.fieldLabel, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeamPill(label: r.status, tone: tone),
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (r.oldValue != null)
            TeamInfoRow(label: 'From', value: r.oldValue!),
          TeamInfoRow(label: 'To', value: r.newValue),
          const SizedBox(height: RvmSpacing.xs),
          Text(r.reason, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (r.status == 'pending') ...[
            const SizedBox(height: RvmSpacing.md),
            // C03 / C04: the dark pill and the crimson outline.
            TeamButtonPair(
              labels: const [
                (label: 'Approve', icon: null),
                (label: 'Reject', icon: null),
              ],
              builder: (paired) => [
                TeamDarkButton(
                  label: 'Approve',
                  block: true,
                  horizontalPadding:
                      paired ? teamButtonPairedPadding : null,
                  onPressed: () => onDecide(r, true),
                ),
                TeamDangerOutlineButton(
                  label: 'Reject',
                  block: true,
                  onPressed: () => onDecide(r, false),
                ),
              ],
            ),
          ],
          if (r.decisionNote != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'HR: ${r.decisionNote}'
              '${r.decidedByName != null ? ' — ${r.decidedByName}' : ''}',
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// The approval / rejection note. Its field lives here, in its own
/// StatefulWidget, so the closing dialog's transition never draws a disposed
/// controller (team_app #156 review of 6dfeda0). It gives back the trimmed
/// note, or nothing on Cancel.
class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({required this.approve});
  final bool approve;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.approve ? 'Approve change' : 'Reject change'),
      content: TextField(
        controller: _note,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
            hintText: widget.approve ? 'Note (optional)' : 'Reason (required)'),
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: widget.approve ? 'Approve' : 'Reject',
          destructive: !widget.approve,
          onConfirm: () => Navigator.pop(context, _note.text.trim()),
        ),
      ],
    );
  }
}
