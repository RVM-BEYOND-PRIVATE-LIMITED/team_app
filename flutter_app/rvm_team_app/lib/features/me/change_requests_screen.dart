import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../app_feedback.dart';
import '../../app_validators.dart';
import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';

/// Phase 2C, E3: ask HR to correct date of birth, address or legal name. HR applies it in the
/// Scheduler; the request is the paper trail.
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit
/// team.change_requests): the dark header with Refresh (C01), "New request"
/// as the screen's one orange fade (C03), and each request as a soft card
/// with its status pill. The states come from the kit (C02). The real
/// strings, data and handlers are unchanged.
class ChangeRequestsScreen extends StatefulWidget {
  const ChangeRequestsScreen({super.key});

  @override
  State<ChangeRequestsScreen> createState() => _ChangeRequestsScreenState();
}

class _ChangeRequestsScreenState extends State<ChangeRequestsScreen> {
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
      final list = await getIt<EssRepository>().myChangeRequests();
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

  Future<void> _create() async {
    final created = await showTeamDialog<ChangeRequest>(
      context: context,
      builder: (_) => const _NewChangeDialog(),
    );
    if (created != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          TeamPageHeader(
            title: 'Profile changes',
            subtitle: const Text('Ask HR to correct your record'),
            actions: [
              TeamHeaderAction(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onPressed: _load)
            ],
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _newRequestButton() => TeamFadeButton(
        label: 'New request',
        icon: Icons.add_rounded,
        block: true,
        onPressed: _create,
      );

  Widget _body() {
    if (_loading && _requests.isEmpty) {
      return const AppLoading(label: 'Loading your profile change requests');
    }
    if (_failure != null && _requests.isEmpty) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    if (_requests.isEmpty) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5, 0),
            child: _newRequestButton(),
          ),
          const Expanded(
            child: AppEmpty(
                icon: Icons.edit_note, message: 'No change requests yet.'),
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          _newRequestButton(),
          const SizedBox(height: RvmSpacing.md),
          for (final r in _requests) ...[
            _ChangeRequestCard(request: r),
            const SizedBox(height: RvmSpacing.md),
          ],
        ],
      ),
    );
  }
}

/// One request as a kit card: the field with its status pill, the change, the
/// reason, and HR's answer when it has one.
class _ChangeRequestCard extends StatelessWidget {
  const _ChangeRequestCard({required this.request});

  final ChangeRequest request;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: TeamFitText(request.fieldLabel,
                      style: RvmType.h3.copyWith(color: p.text)),
                ),
              ]),
              TeamPill(
                  label: request.status, tone: _statusTone(request.status)),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (request.oldValue != null && request.oldValue!.isNotEmpty)
            Text('From: ${request.oldValue}',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          Text('To: ${request.newValue}',
              style: RvmType.body.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Text(request.reason,
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (request.decisionNote != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Container(
              padding: const EdgeInsets.all(RvmSpacing.sm),
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(RvmRadius.sm),
              ),
              child: Text(
                'HR: ${request.decisionNote}${request.decidedByName != null ? ' — ${request.decidedByName}' : ''}',
                style: RvmType.bodySm.copyWith(color: p.text),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Good news is the yellow fill, bad is the crimson tint, and anything
  /// still waiting is the warning (dark words, a yellow outline).
  static TeamPillTone _statusTone(String status) => switch (status) {
        'approved' || 'done' => TeamPillTone.success,
        'rejected' => TeamPillTone.danger,
        _ => TeamPillTone.warning,
      };
}

class _NewChangeDialog extends StatefulWidget {
  const _NewChangeDialog();

  @override
  State<_NewChangeDialog> createState() => _NewChangeDialogState();
}

/// The fields' controllers belong to the dialog and are let go only once it
/// is gone, not when it answers (the #156 review's disposed-controller bug,
/// commit 6dfeda0).
class _NewChangeDialogState extends State<_NewChangeDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _reason = TextEditingController();
  String _field = 'date_of_birth';
  bool _saving = false;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    var newValue = _new.text.trim();
    if (_field == 'date_of_birth') {
      if (!isValidDob(newValue)) {
        showAppMessage('Pick your date of birth from the calendar.');
        return;
      }
    } else if (newValue.isEmpty) {
      showAppMessage('Enter the correct value.');
      return;
    }
    if (reason.length < 5) {
      showAppMessage('Give a reason (at least 5 characters).');
      return;
    }
    setState(() => _saving = true);
    try {
      final created = await getIt<EssRepository>().createChangeRequest(
        field: _field,
        oldValue: _old.text.trim().isEmpty ? null : _old.text.trim(),
        newValue: newValue,
        reason: reason,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppMessage(f.message);
    }
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = isValidIsoDate(_new.text.trim())
        ? (DateTime.tryParse(_new.text.trim()) ??
            DateTime(now.year - 25, now.month, now.day))
        : DateTime(now.year - 25, now.month, now.day);
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? DateTime(now.year - 18) : initial,
      firstDate: DateTime(now.year - 100),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) setState(() => _new.text = toIsoDate(picked));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Request a change'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamField(
              label: 'Field',
              child: DropdownButtonFormField<String>(
                initialValue: _field,
                decoration: const InputDecoration(),
                items: const [
                  DropdownMenuItem(
                      value: 'date_of_birth', child: Text('Date of birth')),
                  DropdownMenuItem(value: 'address', child: Text('Address')),
                  DropdownMenuItem(
                      value: 'legal_name', child: Text('Legal name')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _field = v);
                },
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Current value (optional)',
              child: TextField(
                  controller: _old, decoration: const InputDecoration()),
            ),
            const SizedBox(height: RvmSpacing.s3),
            if (_field == 'date_of_birth')
              TeamField(
                label: 'Correct date of birth',
                child: TextField(
                  controller: _new,
                  readOnly: true,
                  onTap: _pickDob,
                  decoration: const InputDecoration(
                    hintText: 'Pick from the calendar',
                    prefixIcon: Icon(Icons.cake_outlined),
                  ),
                ),
              )
            else
              TeamField(
                label: 'Correct value',
                child: TextField(
                    controller: _new, decoration: const InputDecoration()),
              ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Reason',
              child: TextField(
                  controller: _reason,
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration()),
            ),
          ],
        ),
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Send',
          busy: _saving,
          onConfirm: _saving ? null : _submit,
        ),
      ],
    );
  }
}
