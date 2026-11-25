import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';

/// One ticket with its thread (G2/G5).
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit team.ticket):
/// the shell app bar with the ticket's ref (its back arrow), then one
/// scrolling white work area in the kit's order: the subject as the h2
/// (the old header's category line is in the next one), the category,
/// status and priority, who has it, the infra register line, "Overdue by"
/// in crimson, the description, the actions as pills (Claim the dark one,
/// the rest outline), "Thread" as the h3 over the messages as rows in one
/// card, then, while the ticket is open, the message box (C03, the kit's
/// text area with its hint) and the send button (C04, the 48 px tonal icon
/// button, named "Send"), and "Assign" as the outline pill (C01; it was an
/// app-bar icon). A failed load is the kit's error state with Retry (C02).
/// No fade: the screen has no single main action.
class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key, required this.ticketId});
  final String ticketId;

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  final _comment = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  Failure? _failure;
  HelpdeskTicketDetail? _detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final detail = await getIt<EssRepository>().ticket(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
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

  Future<void> _act(String action, {Map<String, dynamic>? data}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await getIt<EssRepository>()
          .ticketAction(widget.ticketId, action, data: data);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _comment_() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await getIt<EssRepository>()
          .addTicketComment(id: widget.ticketId, body: text);
      _comment.clear();
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() async {
    final result = await showTeamDialog<({String reason, int? rating})>(
      context: context,
      builder: (_) => const _CloseDialog(),
    );
    if (result == null || !mounted) return;
    await _act('close', data: {
      'closing_reason': result.reason,
      if (result.rating != null) 'rating': result.rating,
    });
  }

  Future<void> _assign() async {
    final person = await showTeamDialog<OrgCard>(
        context: context, builder: (_) => const _AssignDialog());
    if (person == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await getIt<EssRepository>()
          .assignTicket(id: widget.ticketId, employeeId: person.id);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final ticket = _detail?.ticket;
    return Scaffold(
      backgroundColor: context.palette.bg,
      appBar: AppBar(title: Text(ticket == null ? 'Ticket' : ticket.ref)),
      body: _body(),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading the ticket…');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final detail = _detail!;
    final t = detail.ticket;
    final muted = RvmType.bodySm.copyWith(color: p.textMuted);
    Widget action(String label, VoidCallback run, {bool dark = false}) {
      final onPressed = _busy ? null : run;
      return dark
          ? TeamDarkButton(
              label: label, size: TeamButtonSize.md, onPressed: onPressed)
          : TeamOutlineButton(
              label: label, size: TeamButtonSize.md, onPressed: onPressed);
    }

    final actions = [
      if (t.isOpen && t.assignee == null)
        action('Claim', () => _act('claim'), dark: true),
      if (t.isOpen)
        action('In progress',
            () => _act('status', data: {'status': 'in_progress'})),
      if (t.isOpen)
        action('Resolved', () => _act('status', data: {'status': 'resolved'})),
      if (t.status == 'resolved') action('Reopen', () => _act('reopen')),
      if (t.status == 'open' && t.mine)
        action('Withdraw', () => _act('withdraw')),
      if (t.mine || t.status == 'resolved') action('Close', _close),
    ];
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        TeamFitText(t.subject,
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: RvmSpacing.xs),
        Text(
            '${t.category.name} · ${t.status.replaceAll('_', ' ')} · ${t.priority ?? ''}',
            style: RvmType.body.copyWith(color: p.text)),
        if (t.assignee != null)
          Text('With ${t.assignee!.fullName}', style: muted),
        if (t.infra != null)
          Text(
            'Infra register'
            '${t.infra!.ticketNo != null ? ' #${t.infra!.ticketNo}' : ''}'
            ' · ${t.infra!.status}'
            '${t.infra!.closedOn != null ? ' since ${t.infra!.closedOn!.toLocal().toString().split(' ').first}' : ''}',
            style: muted,
          ),
        if (t.overdue)
          Text('Overdue by ${t.overdueMinutes} working minutes',
              style: RvmType.bodySm.copyWith(color: p.danger)),
        if (t.body != null) ...[
          const SizedBox(height: RvmSpacing.s3),
          Text(t.body!, style: RvmType.body.copyWith(color: p.text)),
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.s3),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: actions,
          ),
        ],
        const SizedBox(height: RvmSpacing.lg),
        Text('Thread', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: RvmSpacing.sm),
        if (detail.messages.isNotEmpty)
          TeamListCard(rows: [
            for (final m in detail.messages) _MessageRow(message: m),
          ]),
        if (t.isOpen) ...[
          const SizedBox(height: RvmSpacing.md),
          // C03.
          TextField(
            controller: _comment,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Write a message…'),
          ),
          const SizedBox(height: RvmSpacing.s3),
          // C04: the kit's tonal icon button.
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton(
              tooltip: 'Send',
              onPressed: _busy ? null : _comment_,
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
        ],
        const SizedBox(height: RvmSpacing.md),
        // C01.
        TeamOutlineButton(
          label: 'Assign',
          icon: Icons.person_add_alt,
          block: true,
          onPressed: _busy ? null : _assign,
        ),
      ],
    );
  }
}

/// "Close the ticket": the reason and an optional rating. No kit drawing
/// of a dialog ("needs design"): the theme's dialog, the reason in the
/// kit's text area, the five stars as 48 px icon buttons in the text
/// colour (named "Rating 1" to "Rating 5" for screen readers; they had no
/// name), and [TeamDialogActions]. It
/// owns its controller (already so before #156).
class _CloseDialog extends StatefulWidget {
  const _CloseDialog();

  @override
  State<_CloseDialog> createState() => _CloseDialogState();
}

class _CloseDialogState extends State<_CloseDialog> {
  final _reason = TextEditingController();
  int? _rating;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      scrollable: true,
      title: const Text('Close the ticket'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _reason,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                hintText: 'Reason (at least 3 characters)'),
          ),
          const SizedBox(height: RvmSpacing.s3),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () =>
                      setState(() => _rating = _rating == i ? null : i),
                  style: IconButton.styleFrom(
                      minimumSize: const Size.square(RvmSize.tapMin)),
                  icon: Icon(
                      i <= (_rating ?? 0)
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      semanticLabel: 'Rating $i',
                      color: p.text),
                ),
            ],
          ),
          Text('Optional rating',
              style: RvmType.caption.copyWith(color: p.textMuted)),
        ],
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Close',
          onConfirm: () {
            final reason = _reason.text.trim();
            if (reason.length < 3) return;
            Navigator.pop(context, (reason: reason, rating: _rating));
          },
        ),
      ],
    );
  }
}

/// "Assign ticket": a colleague searched by name (300 ms after the typing
/// stops), each found as a kit row with initials, tapped to assign. No kit
/// drawing of a dialog ("needs design"): grey skeleton lines while the
/// search runs (it was a spinner), the theme's dialog and the kit's text
/// button to back out. It owns its controller (already so before #156).
class _AssignDialog extends StatefulWidget {
  const _AssignDialog();

  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<_AssignDialog> {
  final _query = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  List<OrgCard> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce =
        Timer(const Duration(milliseconds: 300), () => _run(value.trim()));
  }

  Future<void> _run(String q) async {
    if (q.isEmpty) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _loading = true);
    try {
      final page = await getIt<EssRepository>().directory(query: q);
      if (!mounted) return;
      setState(() {
        _results = page.people;
        _loading = false;
      });
    } on Failure {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Assign ticket'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _query,
              autofocus: true,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search a colleague'),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: RvmSpacing.s3),
                child: TeamSkeletonPulse(
                  child: Column(
                    children: [
                      TeamSkeleton.line(widthFactor: 0.8),
                      SizedBox(height: RvmSpacing.s3),
                      TeamSkeleton.line(widthFactor: 0.55),
                    ],
                  ),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in _results.take(8))
                    TeamListRow(
                      leading: TeamAvatar(name: p.fullName, size: 40),
                      title: p.fullName,
                      subtitle: p.designation ?? p.employeeCode ?? '',
                      onTap: () => Navigator.pop(context, p),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TeamTextButton(
          label: MaterialLocalizations.of(context).cancelButtonLabel,
          size: TeamButtonSize.md,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

/// One message of the thread as a kit row: the author (or the event, in
/// the muted colour) over the words.
class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message});
  final HelpdeskMessage message;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final event = message.kind == 'event';
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TeamListRow.minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TeamFitText(
                event
                    ? _eventLabel(message.event)
                    : (message.author?.fullName ?? 'Someone'),
                style: event
                    ? RvmType.bodySm.copyWith(color: p.textMuted)
                    : RvmType.label.copyWith(color: p.text)),
            if (message.body != null) ...[
              const SizedBox(height: 2),
              Text(message.body!, style: RvmType.body.copyWith(color: p.text)),
            ],
          ],
        ),
      ),
    );
  }

  static String _eventLabel(String? event) => switch (event) {
        'opened' => 'Ticket opened',
        'claimed' => 'Ticket claimed',
        'status_changed' => 'Status changed',
        'closed' => 'Ticket closed',
        'reopened' => 'Ticket reopened',
        'withdrawn' => 'Ticket withdrawn',
        'assigned' => 'Ticket assigned',
        _ => (event ?? 'Update').replaceAll('_', ' '),
      };
}
