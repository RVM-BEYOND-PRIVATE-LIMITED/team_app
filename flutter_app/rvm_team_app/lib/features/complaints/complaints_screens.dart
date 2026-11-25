import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/complaints` — the Admin Manager's queue and the HoO's escalated list (#58).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.complaints): the app bar "Complaints", then the work area in the
/// kit's order: the filter chips (C02; the selected one dark), the
/// complaints as rows in one card (C03: the category, the student line, the
/// reply and resolve times, crimson when the reply is overdue, Reopened and
/// Past 48h as pills under the words), then "Refresh" as the outline pill
/// (C01; the kit moves it out of the app bar). No fade: the screen has no
/// single main action. A pull reloads and waits for the answer; the rows
/// stay while a reload runs, and a new filter shows the grey blocks.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key});
  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  static const _filters = ['open', 'overdue', 'resolved', 'all'];

  String _filter = 'open';
  Future<List<ComplaintRow>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<ComplaintRow>>? _load() {
    setState(() {
      _future = stage2Repository().complaints(filter: _filter);
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Complaints')),
      // A new filter is a new list: its own FutureBuilder, so the old
      // filter's rows never show under the new chip. A reload of the same
      // filter keeps its rows until the answer.
      body: FutureBuilder<List<ComplaintRow>>(
        key: ValueKey(_filter),
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final Widget content;
          if (loading && !snapshot.hasData) {
            content = const AppLoading(label: 'Loading complaints…');
          } else if (snapshot.hasError) {
            content = stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          } else {
            final rows = snapshot.data ?? const <ComplaintRow>[];
            content = rows.isEmpty
                ? stage2Empty('No complaints in $_filter.')
                : TeamListCard(rows: [
                    for (final c in rows) _ComplaintRow(c, onReturn: _load),
                  ]);
          }
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                // C02: the filters (`.chips`, wrapping, 8 apart; rows of 48
                // px targets that touch).
                Wrap(
                  spacing: RvmSpacing.sm,
                  children: [
                    for (final f in _filters)
                      ChoiceChip(
                        selected: _filter == f,
                        label: TeamFitText(f[0].toUpperCase() + f.substring(1),
                            oneLine: true),
                        onSelected: (_) {
                          if (_filter == f) return;
                          _filter = f;
                          _load();
                        },
                      ),
                  ],
                ),
                stage2Gap,
                content,
                stage2Gap,
                // C01: Refresh, outline-lg, full width.
                TeamOutlineButton(
                  label: 'Refresh',
                  icon: Icons.refresh_rounded,
                  block: true,
                  // Busy while a reload runs over the rows (the grey blocks
                  // say it on the first load).
                  busy: loading && snapshot.hasData,
                  onPressed: _load,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One complaint as a kit row (team.complaints C03), opening its thread and
/// reloading the list on the way back.
class _ComplaintRow extends StatelessWidget {
  const _ComplaintRow(this.c, {required this.onReturn});

  final ComplaintRow c;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) => TeamListRow(
        title: c.category,
        onTap: () =>
            context.push('/complaints/${c.id}').then((_) => onReturn()),
        subtitleWidget: Stage2RowLines(
          lines: [
            '${c.studentName} · ${c.course} · ${c.batch}',
            '${c.status} · reply ${stage2DateTime(c.replyDue)}'
                '${c.overdueReply ? ' (overdue)' : ''}'
                ' · resolve ${stage2DateTime(c.resolveDue)}',
          ],
          danger: {if (c.overdueReply) 1},
          pills: [
            if (c.reopened) const TeamPill(label: 'Reopened'),
            if (c.overdueResolve)
              const TeamPill(label: 'Past 48h', tone: TeamPillTone.danger),
          ],
        ),
      );
}

/// `/complaints/:id` — the thread, reply and resolve (#58 item 3).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.complaint_thread): the app bar "Complaint", then one scrolling work
/// area in the kit's order: the category as the h2 with Reopened, the
/// student line, the due times in the caption, the description, the
/// messages as rows in one card (the author in upper case, the words, the
/// time), then the reply box (C02, the text area with its hint), the send
/// button (C03, the kit's 48 px tonal icon button) and "Resolve" as the
/// outline pill (C01; it was an icon in the app bar). No fade. With the
/// keyboard up the box scrolls into view instead of squeezing the thread.
class ComplaintThreadScreen extends StatefulWidget {
  const ComplaintThreadScreen({super.key, required this.id});
  final String id;
  @override
  State<ComplaintThreadScreen> createState() => _ComplaintThreadScreenState();
}

class _ComplaintThreadScreenState extends State<ComplaintThreadScreen> {
  Future<ComplaintThread>? _future;
  final _reply = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<ComplaintThread>? _load() {
    setState(() {
      _future = stage2Repository().complaint(widget.id);
    });
    return _future;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Complaint')),
      body: FutureBuilder<ComplaintThread>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const AppLoading(label: 'Loading the complaint…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final thread = snapshot.data!;
          final c = thread.complaint;
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                TeamFitText(c.category,
                    style: Theme.of(context).textTheme.headlineSmall),
                if (c.reopened) ...[
                  const SizedBox(height: RvmSpacing.sm),
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TeamPill(label: 'Reopened'),
                  ),
                ],
                const SizedBox(height: RvmSpacing.sm),
                TeamFitText('${c.studentName} · ${c.course} · ${c.batch}',
                    style: RvmType.body.copyWith(color: p.textMuted)),
                const SizedBox(height: RvmSpacing.xs),
                TeamFitText(
                    'Reply due ${stage2DateTime(c.replyDue)}'
                    ' · Resolve due ${stage2DateTime(c.resolveDue)}',
                    style: RvmType.caption.copyWith(color: p.textMuted)),
                if (thread.description.isNotEmpty) ...[
                  const SizedBox(height: RvmSpacing.s3),
                  Text(thread.description,
                      style: RvmType.body.copyWith(color: p.text)),
                ],
                if (thread.messages.isNotEmpty) ...[
                  stage2Gap,
                  TeamListCard(rows: [
                    for (final m in thread.messages) _MessageRow(m),
                  ]),
                ],
                stage2Gap,
                if (_error != null) ...[
                  Text(_error!,
                      style: RvmType.bodySm.copyWith(color: p.danger)),
                  const SizedBox(height: RvmSpacing.sm),
                ],
                // C02: the reply, the kit's text area (its hint as the kit
                // draws it, no label).
                TextField(
                  controller: _reply,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration:
                      const InputDecoration(hintText: 'Reply to the student'),
                ),
                const SizedBox(height: RvmSpacing.s3),
                // C03: send, the kit's tonal icon button (48, soft grey).
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                    tooltip: 'Send',
                    onPressed: _busy ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: p.surface,
                      foregroundColor: p.text,
                      disabledBackgroundColor: p.surface2,
                      disabledForegroundColor: p.textMuted,
                      minimumSize: const Size.square(RvmSize.tapMin),
                    ),
                    icon: const Icon(Icons.send_rounded, size: RvmSize.iconMd),
                  ),
                ),
                const SizedBox(height: RvmSpacing.s3),
                // C01: Resolve, outline-lg, full width.
                TeamOutlineButton(
                  label: 'Resolve',
                  icon: Icons.task_alt_rounded,
                  block: true,
                  onPressed: _busy ? null : _resolve,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _send() async {
    if (_reply.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await stage2Repository().replyComplaint(widget.id, _reply.text.trim(),
          key: 'complaint-reply-${DateTime.now().microsecondsSinceEpoch}');
      _reply.clear();
      _load();
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve() async {
    final note = await showTeamDialog<String>(
      context: context,
      builder: (_) => const Stage2NoteDialog(
        title: 'Resolve with a note',
        label: 'What was done?',
        confirmLabel: 'Resolve',
      ),
    );
    if (note == null || note.length < 3) return;
    try {
      await stage2Repository().setComplaintStatus(widget.id,
          status: 'resolved',
          note: note,
          key: 'complaint-resolve-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Complaint resolved.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }
}

/// One message of the thread as a kit row: the author in upper case (the
/// caption), the words, the time (the muted caption).
class _MessageRow extends StatelessWidget {
  const _MessageRow(this.m);

  final ComplaintMessage m;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TeamListRow.minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TeamFitText(m.author.toUpperCase(),
                style: RvmType.caption.copyWith(color: p.textMuted)),
            const SizedBox(height: 2),
            Text(m.body, style: RvmType.body.copyWith(color: p.text)),
            const SizedBox(height: 2),
            TeamFitText(stage2DateTime(m.createdAt),
                style: RvmType.caption.copyWith(color: p.textMuted)),
          ],
        ),
      ),
    );
  }
}
