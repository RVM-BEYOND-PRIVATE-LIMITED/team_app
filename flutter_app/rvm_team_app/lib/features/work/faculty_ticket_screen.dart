import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

/// One faculty ticket: an attendance correction, a tagged complaint, or a lab
/// repair. The id alone is enough because the list carries every kind.
class FacultyTicketScreen extends StatefulWidget {
  const FacultyTicketScreen({super.key, required this.ticketId});
  final String ticketId;

  @override
  State<FacultyTicketScreen> createState() => _FacultyTicketScreenState();
}

class _FacultyTicketScreenState extends State<FacultyTicketScreen> {
  bool _loading = true;
  bool _busy = false;
  Failure? _failure;
  String? _error;
  FacultyTicketsReply? _list;
  FacultyRepair? _repair;
  final _reply = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final repo = facultyRepository();
      final list = await repo.tickets(tab: 'corrections');
      FacultyRepair? repair;
      FacultyCorrection? correction;
      FacultyTaggedTicket? tagged;
      for (final c in list.corrections) {
        if (c.id == widget.ticketId) correction = c;
      }
      for (final t in list.tagged) {
        if (t.id == widget.ticketId) tagged = t;
      }
      for (final r in list.repairs) {
        if (r.id == widget.ticketId) repair = r;
      }
      if (repair == null && correction == null && tagged == null) {
        repair = await repo.repair(widget.ticketId);
      } else if (repair != null) {
        repair = await repo.repair(widget.ticketId);
      }
      if (!mounted) return;
      setState(() {
        _list = list;
        _repair = repair;
        _loading = false;
        _failure = null;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  FacultyCorrection? get _correction {
    for (final c in _list?.corrections ?? const <FacultyCorrection>[]) {
      if (c.id == widget.ticketId) return c;
    }
    return null;
  }

  FacultyTaggedTicket? get _tagged {
    for (final t in _list?.tagged ?? const <FacultyTaggedTicket>[]) {
      if (t.id == widget.ticketId) return t;
    }
    return null;
  }

  Future<void> _decide(bool approve) async {
    final correction = _correction;
    if (correction == null || _busy) return;
    final note = _note.text.trim();
    if (!approve && note.isEmpty) {
      setState(() => _error = 'A rejection needs a note for the student.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await facultyRepository().decideCorrection(
        correction.id,
        approve: approve,
        note: note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(approve ? 'Correction approved.' : 'Correction rejected.')));
      setState(() {
        _busy = false;
        _list = null;
      });
      await _load();
    } on Failure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _replyTagged() async {
    final tagged = _tagged;
    if (tagged == null || _busy) return;
    final text = _reply.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Write your reply first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await facultyRepository().replyTagged(tagged.id, message: text);
      if (!mounted) return;
      _reply.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Reply sent.')));
    } on Failure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _repairAction({required bool close}) async {
    final repair = _repair;
    if (repair == null || _busy) return;
    final text = _note.text.trim();
    if (!close && text.isEmpty) {
      setState(() => _error = 'Add a note first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (close) {
        await facultyRepository().closeRepair(repair.id);
      } else {
        await facultyRepository().updateRepair(repair.id, note: text);
      }
      if (!mounted) return;
      _note.clear();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(close
                ? 'Repair closed.'
                : 'Update added. The Admin Manager sees it.')));
    } on Failure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _repair != null
        ? 'Lab repair'
        : _correction != null
            ? 'Correction'
            : 'Ticket';
    return TeamScaffold(
      header: TeamPageHeader(
        title: title,
        subtitle: Text(widget.ticketId),
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const AppLoading(label: 'Loading the ticket');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final correction = _correction;
    final tagged = _tagged;
    final repair = _repair;
    if (correction == null && tagged == null && repair == null) {
      return const AppEmpty(
        message: 'This ticket is not one of yours.',
        icon: Icons.confirmation_number_outlined,
      );
    }
    if (correction != null) return _correctionBody(context, correction);
    if (tagged != null) return _taggedBody(context, tagged);
    return _repairBody(context, repair!);
  }

  Widget _correctionBody(BuildContext context, FacultyCorrection c) {
    final p = context.palette;
    final open = c.open;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Attendance correction',
                  style: RvmType.caption.copyWith(color: p.textMuted)),
            ),
            TeamPill(
              label: c.status,
              tone: open ? TeamPillTone.info : TeamPillTone.success,
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(c.studentName ?? 'Student', style: RvmType.h2.copyWith(color: p.text)),
        Text(
          [
            if ((c.admissionNumber ?? '').isNotEmpty) c.admissionNumber!,
            if ((c.batchName ?? '').isNotEmpty) c.batchName!,
            c.sessionDate,
          ].join(' · '),
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
        if (c.overdue) ...[
          const SizedBox(height: RvmSpacing.sm),
          const TeamNotice(
            icon: Icons.priority_high_rounded,
            tone: TeamPillTone.warning,
            text: 'This correction is overdue. Decide it now or it moves to the Admin Manager.',
          ),
        ],
        const SizedBox(height: RvmSpacing.md),
        TeamCard(
          child: Text(c.reason, style: RvmType.body.copyWith(color: p.text)),
        ),
        if ((c.decisionNote ?? '').isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Decision note',
                    style: RvmType.caption.copyWith(color: p.textMuted)),
                Text(c.decisionNote!, style: RvmType.bodySm.copyWith(color: p.text)),
              ],
            ),
          ),
        ],
        if (open) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'Note for the student',
            child: TextField(
              controller: _note,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  hintText: 'Why approved or rejected?'),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TeamOutlineButton(
                  label: 'Reject',
                  icon: Icons.close_rounded,
                  size: TeamButtonSize.md,
                  onPressed: _busy ? null : () => _decide(false),
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamDarkButton(
                  label: 'Approve',
                  icon: Icons.check_rounded,
                  size: TeamButtonSize.md,
                  busy: _busy,
                  onPressed: _busy ? null : () => _decide(true),
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
        ],
      ],
    );
  }

  Widget _taggedBody(BuildContext context, FacultyTaggedTicket t) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Tagged complaint',
                  style: RvmType.caption.copyWith(color: p.textMuted)),
            ),
            TeamPill(
              label: t.status,
              tone: t.open ? TeamPillTone.info : TeamPillTone.success,
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(t.title, style: RvmType.h2.copyWith(color: p.text)),
        if (t.summary.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamCard(child: Text(t.summary, style: RvmType.body.copyWith(color: p.text))),
        ],
        if (t.open) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'Your reply to the Admin Manager',
            child: TextField(
              controller: _reply,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Write your reply'),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          TeamDarkButton(
            label: 'Send reply',
            icon: Icons.send_outlined,
            block: true,
            busy: _busy,
            onPressed: _busy ? null : _replyTagged,
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
        ],
        const SizedBox(height: RvmSpacing.md),
        Text(
          'Student names stay hidden on complaints. The Admin Manager answers the student.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  Widget _repairBody(BuildContext context, FacultyRepair r) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Lab repair',
                  style: RvmType.caption.copyWith(color: p.textMuted)),
            ),
            TeamPill(
              label: r.status,
              tone: r.open ? TeamPillTone.info : TeamPillTone.success,
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(r.assetLabel ?? r.problemKind.replaceAll('_', ' '),
            style: RvmType.h2.copyWith(color: p.text)),
        Text(
          [
            r.problemKind.replaceAll('_', ' '),
            r.impact.replaceAll('_', ' '),
            if ((r.infraTicketId ?? '').isNotEmpty) 'AM told',
          ].join(' · '),
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.md),
        TeamCard(child: Text(r.description, style: RvmType.body.copyWith(color: p.text))),
        if ((r.photoUrl ?? '').isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Photo'),
          const SizedBox(height: RvmSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(RvmRadius.lg),
            child: Image.network(
              r.photoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => TeamCard(
                child: Text('The photo could not be loaded.',
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ),
            ),
          ),
        ],
        if (r.updates.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Updates'),
          const SizedBox(height: RvmSpacing.xs),
          for (final u in r.updates) ...[
            TeamCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (u.addedAt != null)
                    Text(facultyTimeStamp(u.addedAt),
                        style: RvmType.caption.copyWith(color: p.textMuted)),
                  Text(u.note, style: RvmType.bodySm.copyWith(color: p.text)),
                ],
              ),
            ),
            const SizedBox(height: RvmSpacing.xs),
          ],
        ],
        if (r.open) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'Add an update',
            child: TextField(
              controller: _note,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'What changed?'),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TeamOutlineButton(
                  label: 'Add update',
                  icon: Icons.add_comment_outlined,
                  size: TeamButtonSize.md,
                  busy: _busy,
                  onPressed: _busy ? null : () => _repairAction(close: false),
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamDarkButton(
                  label: 'Machine working again',
                  size: TeamButtonSize.md,
                  onPressed: _busy ? null : () => _repairAction(close: true),
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
        ],
      ],
    );
  }
}
