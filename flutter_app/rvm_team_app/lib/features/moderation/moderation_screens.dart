import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/moderation` — reported posts, hide/restore/warn (#58 items 8–10).
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit team.moderation):
/// the shell app bar "Moderation", each report as a kit card (the group, the
/// hidden / visible pill, the post's words, the report count, then Restore
/// when hidden, Keep hidden and Warn as the kit's text buttons), and
/// "Moderation log" and "Refresh" as the kit's outline pills after them (they
/// were app-bar icons). No main action, so no fade. The log and the reason
/// dialog have no kit drawing, so they keep their words and fields and are
/// flagged "needs design".
class ModerationScreen extends StatefulWidget {
  const ModerationScreen({super.key});
  @override
  State<ModerationScreen> createState() => _ModerationScreenState();
}

class _ModerationScreenState extends State<ModerationScreen> {
  Future<List<ModerationReport>>? _future;
  final List<String> _log = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().moderationReports();
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Moderation')),
      body: FutureBuilder<List<ModerationReport>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading reports…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final rows = snapshot.data ?? const [];
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              if (rows.isEmpty)
                stage2Empty('No reported post.')
              else
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const SizedBox(height: RvmSpacing.s3),
                  _report(rows[i]),
                ],
              const SizedBox(height: RvmSpacing.md),
              TeamOutlineButton(
                label: 'Moderation log',
                icon: Icons.history,
                block: true,
                onPressed: _showLog,
              ),
              const SizedBox(height: RvmSpacing.s3),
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

  Widget _report(ModerationReport r) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(r.group, style: RvmType.h3.copyWith(color: p.text)),
              TeamPill(
                  label: r.hidden ? 'Hidden' : 'Visible',
                  tone: r.hidden ? TeamPillTone.danger : TeamPillTone.neutral,
                  dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(r.postText, maxLines: 4, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text('${r.reports} reports',
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              if (r.hidden)
                TeamTextButton(
                    label: 'Restore', onPressed: () => _restore(r)),
              TeamTextButton(label: 'Keep hidden', onPressed: () => _hide(r)),
              TeamTextButton(label: 'Warn', onPressed: () => _warn(r)),
            ],
          ),
        ],
      ),
    );
  }

  void _showLog() => showTeamSheet<void>(
        context: context,
        builder: (_) => ListView(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          children: [
            Text('Moderation log', style: Theme.of(context).textTheme.titleLarge),
            for (final line in _log.reversed)
              ListTile(dense: true, title: Text(line)),
            if (_log.isEmpty) const Text('No action in this session.'),
          ],
        ),
      );

  Future<void> _hide(ModerationReport r) async {
    final reason = await _reason(context, 'Why keep it hidden?');
    if (reason == null) return;
    try {
      await stage2Repository().hidePost(r.postId, reason,
          key: 'hide-${DateTime.now().microsecondsSinceEpoch}');
      _add('Hidden ${r.postId} · $reason');
    } on Failure catch (failure) {
      _snack(failure.message);
    }
  }

  Future<void> _restore(ModerationReport r) async {
    try {
      await stage2Repository().restorePost(r.postId,
          note: 'Restored from the Team app',
          key: 'restore-${DateTime.now().microsecondsSinceEpoch}');
      _add('Restored ${r.postId}');
    } on Failure catch (failure) {
      _snack(failure.message);
    }
  }

  Future<void> _warn(ModerationReport r) async {
    final reason = await _reason(context, 'Why warn the author?');
    if (reason == null) return;
    try {
      await stage2Repository().warnMember(r.id,
          reason: reason,
          postId: r.postId,
          key: 'warn-${DateTime.now().microsecondsSinceEpoch}');
      _add('Warned the author of ${r.postId} · $reason');
    } on Failure catch (failure) {
      _snack(failure.message);
    }
  }

  void _add(String line) {
    if (!mounted) return;
    setState(() => _log.add(line));
    _snack(line);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _reason(BuildContext context, String title) async {
    final out = await showTeamDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(title: title),
    );
    return out != null && out.length >= 3 ? out : null;
  }
}

/// A moderator's reason, at least three letters. Its field lives here, in its
/// own StatefulWidget, so the dialog's closing fade never draws a disposed
/// controller (the #6dfeda0 pattern, team_app #156 review of step 30). It
/// gives back the trimmed words, or nothing on Cancel.
class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title});
  final String title;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
            controller: _reason,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Reason (required)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(_reason.text.trim()),
              child: const Text('Save')),
        ],
      );
}
