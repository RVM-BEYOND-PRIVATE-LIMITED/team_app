import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/team_auth_bloc.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_kit.dart';
import '../stage2/stage2_shared.dart';

AppRole _role(BuildContext context) =>
    context.read<TeamAuthBloc>().state.identity?.role ?? AppRole.unknown;

String complaintAge(DateTime? createdAt, {DateTime? now}) {
  if (createdAt == null) return '';
  final hours = (now ?? DateTime.now()).difference(createdAt.toLocal()).inHours;
  if (hours < 1) return 'now';
  if (hours < 48) return '$hours h';
  return '${(hours / 24).floor()} d';
}

/// `/complaints` — the Admin Manager's queue and the Head of Operations'
/// escalated list (Pack 04, team.complaints).
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key, this.initialFilter = 'open'});
  final String initialFilter;
  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  static const _filters = ['open', 'overdue', 'reopened', 'resolved'];
  static const _labels = {
    'open': 'Open',
    'overdue': 'Past 48h',
    'reopened': 'Reopened',
    'resolved': 'Resolved',
  };

  late String _filter = widget.initialFilter;
  Future<List<ComplaintRow>>? _future;
  ComplaintCounts? _serverCounts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<List<ComplaintRow>>? _load() {
    setState(() {
      _future = stage2Repository().complaints(filter: 'all');
    });
    _loadServerCounts();
    return _future;
  }

  Future<void> _loadServerCounts() async {
    try {
      final counts = await stage2Repository().complaintCounts();
      if (mounted) setState(() => _serverCounts = counts);
    } catch (_) {
      // The rows still give the counts when the counts route is off.
    }
  }

  bool _matches(ComplaintRow c) => switch (_filter) {
        'open' => c.status.toLowerCase() != 'resolved' &&
            c.status.toLowerCase() != 'closed',
        'overdue' => c.overdueResolve &&
            c.status.toLowerCase() != 'resolved' &&
            c.status.toLowerCase() != 'closed',
        'reopened' => c.reopened,
        'resolved' => c.status.toLowerCase() == 'resolved' ||
            c.status.toLowerCase() == 'closed',
        _ => true,
      };

  int _count(List<ComplaintRow> rows, String filter) {
    final server = _serverCounts;
    if (server != null) {
      return switch (filter) {
        'open' => server.open,
        'overdue' => server.overdue,
        'reopened' => server.reopened,
        'resolved' => server.resolved,
        _ => rows.length,
      };
    }
    return rows
        .where((c) => switch (filter) {
              'open' => c.status.toLowerCase() != 'resolved' &&
                  c.status.toLowerCase() != 'closed',
              'overdue' => c.overdueResolve &&
                  c.status.toLowerCase() != 'resolved' &&
                  c.status.toLowerCase() != 'closed',
              'reopened' => c.reopened,
              'resolved' => c.status.toLowerCase() == 'resolved' ||
                  c.status.toLowerCase() == 'closed',
              _ => true,
            })
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hoo = _role(context) == AppRole.hoo;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: Text(hoo ? 'Complaints · past 48 hours' : 'Complaints'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: FutureBuilder<List<ComplaintRow>>(
        future: _future,
        builder: (context, snapshot) {
          final loading = snapshot.connectionState == ConnectionState.waiting;
          if (loading && !snapshot.hasData) {
            return const AppLoading(label: 'Loading complaints…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final all = snapshot.data ?? const <ComplaintRow>[];
          final rows = all.where(_matches).toList();
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.xs,
                  children: [
                    for (final f in _filters)
                      ChoiceChip(
                        selected: _filter == f,
                        label: Text('${_labels[f]} ${_count(all, f)}'),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                  ],
                ),
                stage2Gap,
                if (hoo)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RvmSpacing.md),
                    child: Text(
                      'At 48 hours a complaint moves to you. The Admin Manager can still reply; only you or he can resolve it.',
                      style: RvmType.bodySm.copyWith(color: p.textMuted),
                    ),
                  ),
                if (rows.isEmpty)
                  stage2Empty(_filter == 'open'
                      ? 'No open complaints. New complaints from the student app arrive here with a push.'
                      : 'No complaints in ${_labels[_filter]}.')
                else
                  TeamListCard(rows: [
                    for (final c in rows) _ComplaintRow(c, onReturn: _load),
                  ]),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ComplaintRow extends StatelessWidget {
  const _ComplaintRow(this.c, {required this.onReturn});
  final ComplaintRow c;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final age = complaintAge(c.createdAt);
    final resolved = c.status.toLowerCase() == 'resolved';
    return TeamListRow(
      title: c.category,
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(
              builder: (_) => ComplaintThreadScreen(id: c.id)))
          .then((_) => onReturn()),
      subtitleWidget: Stage2RowLines(
        lines: [
          '${c.studentName} · ${c.course} · ${c.batch}'
              '${c.branchName == null ? '' : ' · ${c.branchName}'}',
          resolved
              ? 'Resolved${c.resolvedAt == null && c.closedAt == null ? '' : ' · ${stage2DateTime(c.resolvedAt ?? c.closedAt)}'}'
              : c.overdueResolve
                  ? 'Past 48 hours · with Head of Operations'
                  : c.overdueReply
                      ? 'Reply due now'
                      : 'Reply due ${stage2DateTime(c.replyDue)}',
        ],
        danger: {if (!resolved && (c.overdueReply || c.overdueResolve)) 1},
        pills: [
          if (age.isNotEmpty)
            TeamPill(
                label: age,
                tone: c.overdueReply || c.overdueResolve
                    ? TeamPillTone.danger
                    : TeamPillTone.neutral),
          if (!resolved && c.firstSeenAt != null)
            const TeamPill(label: 'Seen'),
          if (c.reopened) const TeamPill(label: 'Reopened'),
          if (c.overdueResolve && !resolved)
            const TeamPill(label: 'Past 48h', tone: TeamPillTone.danger),
          if (c.overdueReply && !resolved)
            const TeamPill(label: 'No reply', tone: TeamPillTone.warning),
        ],
      ),
      trailing: Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
    );
  }
}

/// `/complaints/:id` — the thread, reply and resolve.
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
      appBar: AppBar(
        title: const Text('Complaint'),
        actions: [
          IconButton(
              tooltip: 'Resolve',
              disabledColor: p.shellMuted,
              onPressed: _busy ? null : _resolve,
              icon: const Icon(Icons.task_alt_rounded)),
        ],
      ),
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
          final resolved = c.status.toLowerCase() == 'resolved';
          final age = complaintAge(c.createdAt);
          return RefreshIndicator(
            onRefresh: () => stage2Pull(_load),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: stage2BodyPadding,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TeamAvatar(name: c.studentName),
                    const SizedBox(width: RvmSpacing.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TeamFitText(c.category,
                              style: RvmType.h2.copyWith(color: p.text)),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: RvmSpacing.xs,
                            runSpacing: RvmSpacing.xs,
                            children: [
                              if (age.isNotEmpty)
                                TeamPill(
                                    label: resolved ? 'Resolved' : age,
                                    tone: resolved
                                        ? TeamPillTone.success
                                        : c.overdueReply || c.overdueResolve
                                            ? TeamPillTone.danger
                                            : TeamPillTone.neutral),
                              if (c.reopened) const TeamPill(label: 'Reopened'),
                              if (!resolved && c.firstSeenAt != null)
                                const TeamPill(label: 'Seen'),
                              if (c.overdueResolve && !resolved)
                                const TeamPill(
                                    label: 'With Head of Operations',
                                    tone: TeamPillTone.danger),
                            ],
                          ),
                          const SizedBox(height: 2),
                          TeamFitText(
                              '${c.studentName} · ${c.course} · ${c.batch}'
                                  '${c.branchName == null ? '' : ' · ${c.branchName}'}',
                              style:
                                  RvmType.bodySm.copyWith(color: p.textMuted)),
                          TeamFitText(
                              resolved
                                  ? 'Resolved ${stage2DateTime(c.resolvedAt ?? c.closedAt)}'
                                      '${c.reopenUntil == null ? '' : ' · reopen until ${stage2DateTime(c.reopenUntil)}'}'
                                  : 'Reply due ${stage2DateTime(c.replyDue)}'
                                      ' · Resolve due ${stage2DateTime(c.resolveDue)}',
                              style:
                                  RvmType.caption.copyWith(color: p.textMuted)),
                          if (!resolved && c.firstSeenAt != null)
                            TeamFitText(
                                'Seen ${stage2DateTime(c.firstSeenAt)}',
                                style: RvmType.caption
                                    .copyWith(color: p.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (thread.description.isNotEmpty) ...[
                  stage2Gap,
                  TeamCard(
                    child: Text(thread.description,
                        style: RvmType.body.copyWith(color: p.text)),
                  ),
                ],
                if (thread.resolutionNote != null &&
                    thread.resolutionNote!.isNotEmpty) ...[
                  stage2Gap,
                  TeamCard(
                    variant: TeamCardVariant.goodNews,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('What fixed it',
                            style: RvmType.bodySm
                                .copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(thread.resolutionNote!,
                            style: RvmType.body.copyWith(color: p.text)),
                      ],
                    ),
                  ),
                ],
                if (thread.messages.isNotEmpty) ...[
                  stage2Gap,
                  for (final m in thread.messages) _MessageBubble(m),
                ],
                if (c.overdueReply && !resolved) ...[
                  stage2Gap,
                  TeamCard(
                    variant: TeamCardVariant.highlight,
                    color: p.dangerTint,
                    child: Text(
                        'Reply due now. 24 hours have passed. At 48 hours this moves to the Head of Operations.',
                        style: RvmType.bodySm.copyWith(
                            fontWeight: FontWeight.w700, color: p.danger)),
                  ),
                ],
                stage2Gap,
                if (_error != null) ...[
                  Text(_error!,
                      style: RvmType.bodySm.copyWith(color: p.danger)),
                  const SizedBox(height: RvmSpacing.sm),
                ],
                if (!resolved) ...[
                  TextField(
                    controller: _reply,
                    minLines: 3,
                    maxLines: 5,
                    maxLength: 1000,
                    buildCounter: TeamField.limitCounter,
                    textCapitalization: TextCapitalization.sentences,
                    decoration:
                        const InputDecoration(hintText: 'Reply to the student'),
                  ),
                  const SizedBox(height: RvmSpacing.s3),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      tooltip: 'Send',
                      onPressed: _busy ? null : _send,
                      style: IconButton.styleFrom(
                        backgroundColor: p.surface,
                        foregroundColor: p.text,
                        minimumSize: const Size.square(RvmSize.tapMin),
                      ),
                      icon:
                          const Icon(Icons.send_rounded, size: RvmSize.iconMd),
                    ),
                  ),
                  stage2Gap,
                  Text(
                      'The student gets a push with no details. Resolve asks for one line on what fixed it.',
                      style: RvmType.caption.copyWith(color: p.textMuted)),
                ],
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

class _MessageBubble extends StatelessWidget {
  const _MessageBubble(this.m);
  final ComplaintMessage m;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mine = m.author.toLowerCase() != 'student';
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        margin: const EdgeInsets.only(bottom: RvmSpacing.sm),
        padding: const EdgeInsets.symmetric(
            horizontal: RvmSpacing.md, vertical: RvmSpacing.s3),
        decoration: BoxDecoration(
          color: mine ? p.inverse : p.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(16),
            bottomLeft: const Radius.circular(16),
            bottomRight: const Radius.circular(16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.body,
                style: RvmType.bodySm
                    .copyWith(color: mine ? p.onInverse : p.text)),
            const SizedBox(height: 2),
            Text('${m.author} · ${stage2DateTime(m.createdAt)}',
                style: RvmType.caption
                    .copyWith(color: mine ? p.shellMuted : p.textMuted)),
          ],
        ),
      ),
    );
  }
}
