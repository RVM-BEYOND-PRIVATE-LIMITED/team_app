import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../platform/call_launcher.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/placement` — today's company follow-ups and the proof queue (#56).
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit
/// team.placement_home): the shell app bar "Placement", the company
/// follow-ups and the proof queue in the order the screen already shows
/// them, "Refresh" as the kit's outline pill after them (it was an app-bar
/// icon). The kit draws one "Call" fade; today's list can hold several
/// follow-ups, so each card's "Call" is an outline pill and the screen has
/// no fade (one fade per screen). Faults keep their real words and handlers.
class PlacementHomeScreen extends StatefulWidget {
  const PlacementHomeScreen({super.key});
  @override
  State<PlacementHomeScreen> createState() => _PlacementHomeScreenState();
}

class _PlacementHomeScreenState extends State<PlacementHomeScreen> {
  Future<(List<PlacementFollowup>, List<PlacementVerification>)>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<(List<PlacementFollowup>, List<PlacementVerification>)> _loadAll() async {
    final repo = stage2Repository();
    final follows = await repo.companyFollowups();
    final pending = await repo.verifications();
    List<PlacementVerification> flagged = const [];
    try {
      flagged = await repo.verifications(status: 'flagged');
    } on Failure {
      flagged = const [];
    }
    return (follows, [...pending, ...flagged]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Placement')),
      body: FutureBuilder<(List<PlacementFollowup>, List<PlacementVerification>)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading placement…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final (follows, tasks) = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              Stage2Section(title: 'Company follow-ups today', children: [
                if (follows.isEmpty)
                  TeamCard(child: Text('No company call today.'))
                else
                  for (final f in follows) _followUp(f),
              ]),
              const SizedBox(height: RvmSpacing.md),
              Stage2Section(title: 'Proof checks', children: [
                if (tasks.isEmpty)
                  TeamCard(child: Text('No proof is waiting.'))
                else
                  for (final t in tasks) _proof(t),
              ]),
              const SizedBox(height: RvmSpacing.md),
              TeamOutlineButton(
                label: 'Refresh',
                icon: Icons.refresh_rounded,
                block: true,
                onPressed: _load,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _followUp(PlacementFollowup f) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(f.companyName ?? 'Company',
                    style: RvmType.h3.copyWith(color: p.text)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${f.phoneMasked ?? 'masked'} · ${f.status ?? 'open'}',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (f.latestRemark != null) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text('“${f.latestRemark}”',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          const SizedBox(height: RvmSpacing.s3),
          TeamOutlineButton(
            label: 'Call',
            icon: Icons.call_outlined,
            block: true,
            onPressed: () => _call(f),
          ),
        ],
      ),
    );
  }

  Widget _proof(PlacementVerification t) {
    final p = context.palette;
    return TeamCard(
      onTap: () =>
          context.push('/placement/verify/${t.id}').then((_) => _load()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.studentName ?? 'Student',
              style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: 4),
          Text('${t.company ?? ''} · ${t.role ?? ''} · ${t.source}',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          Text(
              '${t.ageDays} days old'
              '${t.flagged ? ' · flagged' : ''}'
              '${t.hasProof ? ' · proof attached' : ''}',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
        ],
      ),
    );
  }

  Future<void> _call(PlacementFollowup f) async {
    try {
      final result = await getIt<CallLauncher>().dial(() =>
          stage2Repository().revealCompany(f.entryId,
              key: 'company-reveal-${DateTime.now().microsecondsSinceEpoch}'));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
      final outcome = await showTeamSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _CompanyOutcomeSheet(entryId: f.entryId),
      );
      if (outcome == null) return;
      await stage2Repository().recordCompanyCall(f.entryId,
          outcome: outcome['outcome'] as String,
          status: outcome['status'] as String,
          inProgressState: outcome['in_progress_state'] as String?,
          nextFollowUpOn: outcome['next_follow_up_on'] as String?,
          remark: outcome['remark'] as String?,
          key: 'company-call-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }
}

class _CompanyOutcomeSheet extends StatefulWidget {
  const _CompanyOutcomeSheet({required this.entryId});
  final String entryId;
  @override
  State<_CompanyOutcomeSheet> createState() => _CompanyOutcomeSheetState();
}

class _CompanyOutcomeSheetState extends State<_CompanyOutcomeSheet> {
  String _outcome = 'connected';
  String _status = 'in_progress';
  String _state = 'campus arranged';
  String? _next = stage2Day(DateTime.now().add(const Duration(days: 1)));
  final _remark = TextEditingController();

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20,
          MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Company call', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _outcome,
            decoration: const InputDecoration(labelText: 'Outcome'),
            items: const [
              DropdownMenuItem(value: 'connected', child: Text('Connected')),
              DropdownMenuItem(value: 'not_connected', child: Text('Not connected')),
            ],
            onChanged: (v) => setState(() => _outcome = v!),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(value: 'in_progress', child: Text('In progress')),
              DropdownMenuItem(value: 'converted', child: Text('Converted')),
              DropdownMenuItem(value: 'not_converted', child: Text('Not converted')),
            ],
            onChanged: (v) => setState(() => _status = v!),
          ),
          if (_status == 'in_progress') ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _state,
              decoration: const InputDecoration(labelText: 'In-progress state'),
              items: const [
                DropdownMenuItem(value: 'campus arranged', child: Text('Campus arranged')),
                DropdownMenuItem(value: 'walk-in arranged', child: Text('Walk-in arranged')),
                DropdownMenuItem(value: 'virtual campus arranged', child: Text('Virtual campus arranged')),
                DropdownMenuItem(value: 'no vacancy', child: Text('No vacancy')),
                DropdownMenuItem(value: 'vacancy available', child: Text('Vacancy available')),
                DropdownMenuItem(value: 'other vacancy', child: Text('Other vacancy')),
              ],
              onChanged: (v) => setState(() => _state = v!),
            ),
            OutlinedButton(
              onPressed: _pickDate,
              child: Text('Next follow-up: ${_next ?? 'pick'}'),
            ),
          ],
          TextField(
            controller: _remark,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Remark'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () {
              if (_outcome == 'connected' && _remark.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('A connected call needs a remark.')));
                return;
              }
              Navigator.of(context).pop({
                'outcome': _outcome,
                'status': _status,
                'in_progress_state': _status == 'in_progress' ? _state : null,
                'next_follow_up_on': _status == 'in_progress' ? _next : null,
                'remark': _remark.text.trim(),
              });
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final date = await pickStage2Date(context,
        DateTime.now().add(const Duration(days: 1)),
        first: DateTime.now());
    if (date != null) setState(() => _next = stage2Day(date));
  }
}

/// `/placement/verify/:id` — proof detail, calls and the decision (#56).
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit
/// team.placement_verify): the shell app bar "Proof check", the student's
/// proof as one kit card, then the kit's stacked actions — "Call student"
/// and "Call company" outline pills, "Approve" the one orange fade and
/// "Reject" the crimson-outline pill. Same handlers, same words; a failed
/// load is the kit's error state with Retry.
class PlacementVerifyScreen extends StatefulWidget {
  const PlacementVerifyScreen({super.key, required this.id});
  final String id;
  @override
  State<PlacementVerifyScreen> createState() => _PlacementVerifyScreenState();
}

class _PlacementVerifyScreenState extends State<PlacementVerifyScreen> {
  PlacementVerification? _task;
  bool _busy = false;
  String? _message;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failure = null);
    try {
      final rows = await stage2Repository().verifications(status: 'pending');
      final flagged = await stage2Repository().verifications(status: 'flagged');
      final done = await stage2Repository().verifications(status: 'done');
      final all = [...rows, ...flagged, ...done];
      if (mounted) {
        setState(() => _task = all.where((t) => t.id == widget.id).firstOrNull);
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _failure = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final task = _task;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Proof check')),
      body: _failure != null
          ? stage2Failure(_failure, onRetry: _load)
          : task == null
              ? const AppLoading(label: 'Loading the proof…')
              : _body(task),
    );
  }

  Widget _body(PlacementVerification task) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        TeamCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(task.studentName ?? 'Student',
                  style: RvmType.h2.copyWith(color: p.text)),
              const SizedBox(height: 4),
              Text('${task.company ?? ''} · ${task.role ?? ''}',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
              Text('Source: ${task.source} · ${task.ageDays} days',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
              if (task.flagged) ...[
                const SizedBox(height: RvmSpacing.xs),
                Text('Flagged: older than 14 days',
                    style: RvmType.bodySm.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.xs),
              if (task.hasProof)
                TeamTextButton(
                  label: 'Open proof',
                  icon: Icons.open_in_new,
                  onPressed: () => _openProof(task),
                )
              else
                Text('No proof from the student',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
            ],
          ),
        ),
        const SizedBox(height: RvmSpacing.md),
        TeamOutlineButton(
          label: 'Call student',
          block: true,
          onPressed:
              _busy ? null : () => _call(kind: 'student', outcome: 'confirmed'),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamOutlineButton(
          label: 'Call company',
          block: true,
          onPressed:
              _busy ? null : () => _call(kind: 'company', outcome: 'confirmed'),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamFadeButton(
          label: 'Approve',
          block: true,
          onPressed: _busy ? null : () => _decide(true),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamDangerOutlineButton(
          label: 'Reject',
          block: true,
          onPressed: _busy ? null : () => _decide(false),
        ),
        if (_message != null) ...[
          const SizedBox(height: RvmSpacing.s3),
          Text(_message!),
        ],
      ],
    );
  }

  Future<void> _openProof(PlacementVerification task) async {
    try {
      final url = task.proofUrl?.isNotEmpty == true
          ? task.proofUrl!
          : await stage2Repository().placementProofUrl(task.id);
      if (mounted) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } on Failure catch (f) {
      if (mounted) setState(() => _message = f.message);
    }
  }

  Future<void> _call({required String kind, required String outcome}) async {
    if (kind == 'company') {
      setState(() => _message =
          'Company numbers live in Campus. Call the company from the company calling list.');
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await getIt<CallLauncher>().dial(() =>
          stage2Repository().revealPlacement(widget.id,
              kind: kind,
              key: 'place-reveal-${DateTime.now().microsecondsSinceEpoch}'));
      if (mounted) setState(() => _message = result.message);
      if (result is CallDialerOpened) {
        await stage2Repository().placementCall(widget.id,
            kind: kind,
            outcome: outcome,
            key: 'place-call-${DateTime.now().microsecondsSinceEpoch}');
        if (mounted) setState(() => _message = 'Call logged.');
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _message = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(bool approve) async {
    final note = await _note(context);
    if (note == null) return;
    setState(() => _busy = true);
    try {
      final out = await stage2Repository().decidePlacement(widget.id,
          approve: approve,
          note: note,
          key: 'place-decide-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        setState(() => _message =
            'Saved. Reward: ${out['reward_created'] == true ? 'created' : out['already_rewarded'] == true ? 'already paid' : 'not created'}');
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _message = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _note(BuildContext context) async {
    final out = await showTeamDialog<String>(
      context: context,
      builder: (_) => const _NoteDialog(),
    );
    return out != null && out.length >= 3 ? out : null;
  }
}

/// The decision's note, at least three letters. Its field lives here, in its
/// own StatefulWidget, so the dialog's closing fade never draws a disposed
/// controller (the #6dfeda0 pattern, team_app #156 review of step 30). It
/// gives back the trimmed words, or nothing on Cancel.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add a note'),
        content: TextField(
            controller: _note,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Note (required)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(_note.text.trim()),
              child: const Text('Save')),
        ],
      );
}
