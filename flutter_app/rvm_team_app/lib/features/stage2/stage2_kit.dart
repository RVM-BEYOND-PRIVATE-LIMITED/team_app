import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';

/// The rvm-ds@1 parts the Stage 2 template passes share (team_app #156,
/// plan steps 28 to 30: complaints, the student desk, operations, the
/// moderation queue, placement, scorecards, social). Each kit screen of
/// these is a template pass (`handoff/team/team.<id>`): the shell app bar
/// with the back arrow and the title, then the white work area (20 round,
/// `.body{padding:var(--space-5);gap:var(--space-4)}`) with the screen's
/// parts in the kit's order, lists as rows in one card, and the app bar's
/// old icon actions (Refresh, Resolve, ...) as buttons in the work area.

/// `.body{padding:var(--space-5)}`.
const stage2BodyPadding = EdgeInsets.all(RvmSpacing.s5);

/// `.body{gap:var(--space-4)}`: between the blocks of a work area.
const stage2Gap = SizedBox(height: RvmSpacing.md);

/// A pull-to-refresh on a screen that loads through a Future: starts the
/// load ([reload] gives back the new Future) and ends when it has answered,
/// with data or an error, after [teamRefreshTimeout] at most (the same
/// bound as Home, My Leads and the Inbox), so the indicator stays while
/// the data is on its way.
Future<void> stage2Pull(Future<Object?>? Function() reload) async {
  final future = reload();
  if (future == null) return;
  await future
      .then<void>((_) {}, onError: (_) {})
      .timeout(teamRefreshTimeout, onTimeout: () {});
}

/// The kit's muted lines under a row's title (components.html `.row .s`,
/// body-sm in text-muted), each wrapping between words; [danger] lines in
/// crimson (bad news: overdue), then [pills] under the words, so the title
/// keeps the row's width at text x3 on a 320 px phone.
class Stage2RowLines extends StatelessWidget {
  const Stage2RowLines({
    super.key,
    this.lines = const [],
    this.danger = const {},
    this.pills = const [],
  });

  final List<String> lines;

  /// Indexes into [lines] drawn in crimson.
  final Set<int> danger;
  final List<Widget> pills;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines.length; i++)
          TeamFitText(lines[i],
              style: RvmType.bodySm.copyWith(
                  color: danger.contains(i) ? p.danger : p.textMuted)),
        if (pills.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            children: pills,
          ),
        ],
      ],
    );
  }
}

/// A queue's count at the end of its row: the kit's h3 (Outfit 18/22 600)
/// in the text colour, then the row's chevron when it opens.
class Stage2Count extends StatelessWidget {
  const Stage2Count(this.count, {super.key, this.opens = true});

  final int count;
  final bool opens;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$count', style: RvmType.h3.copyWith(color: p.text)),
        if (opens) ...[
          const SizedBox(width: RvmSpacing.xs),
          Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted),
        ],
      ],
    );
  }
}

/// A dialog that asks for one line of text (a note, a reason) and gives it
/// back trimmed on [confirmLabel], nothing on Cancel: the kit field (its
/// [label] above the 56 px box) and [TeamDialogActions].
///
/// It owns its field's controller and lets it go only once it is gone,
/// after its closing fade: the screens used to dispose the controller as
/// soon as `showTeamDialog` answered, while the closing transition still
/// drew the field ("A TextEditingController was used after being
/// disposed"; the CRM lead's Add reference, fixed in 6dfeda0). It pops
/// through its own context. The title and the field scroll between the
/// pinned actions (`scrollable`), so a 320 x 568 phone at text x3 with the
/// keyboard up does not overflow.
class Stage2NoteDialog extends StatefulWidget {
  const Stage2NoteDialog({
    super.key,
    required this.title,
    required this.label,
    required this.confirmLabel,
    this.helper,
  });

  final String title;
  final String label;
  final String confirmLabel;

  /// A line under the box (the field's helper text).
  final String? helper;

  @override
  State<Stage2NoteDialog> createState() => _Stage2NoteDialogState();
}

class _Stage2NoteDialogState extends State<Stage2NoteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: TeamField(
          label: widget.label,
          child: TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(helperText: widget.helper),
          ),
        ),
        actions: [
          TeamDialogActions(
            confirmLabel: widget.confirmLabel,
            onConfirm: () => Navigator.of(context).pop(_controller.text.trim()),
          ),
        ],
      );
}
