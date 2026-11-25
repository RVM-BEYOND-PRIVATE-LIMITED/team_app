import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'mention_picker.dart';
import 'wall_widgets.dart';

/// One Wall post with its comments and one level of replies (F1/F2).
///
/// rvm-ds@1 template pass (team_app #156, plan step 25; kit team.wall_post,
/// 19 controls): the shell header with the back button, then the white work
/// area: the post as the Wall's kit card (C02 and its reactions, comments,
/// report and share handlers, kept), "Comments (N)" as the h3, each comment
/// as a kit card with its reactions (C06-C16), then the composer at the
/// bottom: the reply field (C17), Mention (C18) as the outline icon button
/// and Send (C19) as the filled icon button. The loading blocks, the error
/// with Retry (C01) and the empty comments line are the kit's. No fade: the
/// send is the composer's one orange action.
class WallPostScreen extends StatefulWidget {
  const WallPostScreen({super.key, required this.postId});
  final String postId;

  @override
  State<WallPostScreen> createState() => _WallPostScreenState();
}

class _WallPostScreenState extends State<WallPostScreen> {
  final _comment = TextEditingController();
  bool _loading = true;
  bool _sending = false;
  Failure? _failure;
  WallPostDetail? _detail;
  String? _replyTo;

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
      final detail = await getIt<EssRepository>().wallPost(widget.postId);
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

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await getIt<EssRepository>().addWallComment(
          postId: widget.postId, body: text, parentId: _replyTo);
      _comment.clear();
      _replyTo = null;
      await _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _react(String? reaction) async {
    try {
      final repo = getIt<EssRepository>();
      if (reaction == null) {
        await repo.unreactToPost(widget.postId);
      } else {
        final current = _detail?.post.myReaction;
        if (current == reaction) {
          await repo.unreactToPost(widget.postId);
        } else {
          await repo.reactToPost(widget.postId, reaction);
        }
      }
      await _load();
    } on Failure {
      // Best effort.
    }
  }

  Future<void> _reactComment(WallComment comment, String? reaction) async {
    try {
      final repo = getIt<EssRepository>();
      if (reaction == null || comment.myReaction == reaction) {
        await repo.unreactToComment(comment.id);
      } else {
        await repo.reactToComment(comment.id, reaction);
      }
      await _load();
    } on Failure catch (f) {
      if (mounted) _snack(f.message);
    }
  }

  Future<void> _editComment(WallComment comment) async {
    // The dialog owns its field (WallTextDialog): the controller made here
    // before was left undisposed.
    final text = await showTeamDialog<String>(
      context: context,
      builder: (_) => WallTextDialog(
        title: 'Edit comment',
        confirmLabel: 'Save',
        initial: comment.body ?? '',
        minLines: 2,
        maxLines: 6,
        maxLength: 1000,
      ),
    );
    if (text == null || text.isEmpty || !mounted) return;
    try {
      await getIt<EssRepository>().editWallComment(comment.id, text);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _deleteComment(WallComment comment) async {
    final ok = await showTeamDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this comment?'),
        content: const Text('This cannot be undone.'),
        actions: [
          // It cannot be undone: the crimson fade (TeamDialogActions).
          TeamDialogActions(
            confirmLabel: 'Delete',
            destructive: true,
            onCancel: () => Navigator.pop(dialogContext, false),
            onConfirm: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await getIt<EssRepository>().deleteWallComment(comment.id);
      await _load();
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  Future<void> _reportComment(WallComment comment) async {
    // The dialog owns its field (WallTextDialog), as in _editComment.
    final reason = await showTeamDialog<String>(
      context: context,
      builder: (_) => const WallTextDialog(
        title: 'Report this comment',
        confirmLabel: 'Report',
        hint: 'Why are you reporting it?',
        minLines: 2,
        maxLines: 4,
        maxLength: 280,
      ),
    );
    if (reason == null || reason.length < 3 || !mounted) return;
    try {
      await getIt<EssRepository>().reportComment(comment.id, reason: reason);
      _snack('Reported to HR.');
    } on Failure catch (f) {
      _snack(f.message);
    }
  }

  void _whoReactedComment(WallComment comment) => showTeamSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => ReactionBreakdownSheet(commentId: comment.id),
      );

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Post',
      body: Column(
        children: [
          Expanded(child: _body()),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _comment,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: _replyTo == null
                            ? 'Write a comment…'
                            : 'Reply to a comment…',
                        // One line for the hint even at text x3: a wrapped
                        // hint made the field as tall as its four lines and
                        // the composer overflowed the body with the keyboard
                        // up (320 x 568).
                        hintMaxLines: 1,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: RvmSpacing.sm),
                  // C18, the kit's outline icon button (48).
                  IconButton(
                    tooltip: 'Mention',
                    style: IconButton.styleFrom(
                      backgroundColor: p.surface,
                      foregroundColor: p.text,
                      side: BorderSide(color: p.border),
                      minimumSize: const Size.square(RvmSize.tapMin),
                      fixedSize: const Size.square(RvmSize.tapMin),
                    ),
                    onPressed: () async {
                      final tag = await pickMention(context);
                      if (tag == null || !mounted) return;
                      setState(() {
                        _comment.text = _comment.text.isEmpty
                            ? tag
                            : '${_comment.text} $tag';
                        _comment.selection = TextSelection.collapsed(
                            offset: _comment.text.length);
                      });
                    },
                    icon: const Icon(Icons.alternate_email),
                  ),
                  const SizedBox(width: RvmSpacing.sm),
                  // C19, the composer's one orange action, with dark icons
                  // (the theme's text colour is 2.37:1 on the orange in
                  // dark mode).
                  IconButton.filled(
                    tooltip: 'Send',
                    style: RvmTheme.filledIconButton(p),
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading the post');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final detail = _detail!;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // `.body{padding:var(--space-5)}`.
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        // The kit keeps the subtitle in the work area under the app bar.
        Text('Comments and replies',
            style: RvmType.bodySm.copyWith(color: p.textMuted)),
        const SizedBox(height: RvmSpacing.s3),
        WallPostCard(
          post: detail.post,
          onReact: (reaction) => _react(reaction),
          onOpen: () {},
          onWhoReacted: (detail.post.reactions?.total ?? 0) > 0
              ? () => showTeamSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (_) =>
                        ReactionBreakdownSheet(postId: widget.postId),
                  )
              : null,
          onPollChanged: _load,
        ),
        const SizedBox(height: RvmSpacing.lg),
        TeamSectionHeader(title: 'Comments (${detail.post.commentCount})'),
        const SizedBox(height: RvmSpacing.s3),
        if (detail.comments.isEmpty)
          Text('No comments yet.',
              style: RvmType.bodySm.copyWith(color: p.textMuted))
        else
          for (final c in detail.comments) ...[
            _CommentTile(
              comment: c,
              onReply: () => setState(() => _replyTo = c.id),
              onReact: (reaction) => _reactComment(c, reaction),
              onEdit: c.mine ? () => _editComment(c) : null,
              onDelete: c.mine ? () => _deleteComment(c) : null,
              onReport: c.mine ? null : () => _reportComment(c),
              onWhoReacted: (c.reactions?.total ?? 0) > 0
                  ? () => _whoReactedComment(c)
                  : null,
            ),
            for (final r in c.replies)
              Padding(
                padding: const EdgeInsets.only(
                    left: 32, top: RvmSpacing.sm),
                child: _CommentTile(
                  comment: r,
                  onReply: null,
                  onReact: (reaction) => _reactComment(r, reaction),
                  onEdit: r.mine ? () => _editComment(r) : null,
                  onDelete: r.mine ? () => _deleteComment(r) : null,
                  onReport: r.mine ? null : () => _reportComment(r),
                  onWhoReacted: (r.reactions?.total ?? 0) > 0
                      ? () => _whoReactedComment(r)
                      : null,
                ),
              ),
            const SizedBox(height: RvmSpacing.sm),
          ],
      ],
    );
  }
}

/// One comment (team.wall_post C03-C16): a kit card with the author (photo
/// or initials, the name), Reply as the text button and the Edit / Delete /
/// Report menu, the words ("Hidden by HR" when hidden) and the reactions
/// bar (long-press Like for the picker, the total opens who reacted).
class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.onReply,
    required this.onReact,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.onWhoReacted,
  });
  final WallComment comment;
  final VoidCallback? onReply;
  final ValueChanged<String?> onReact;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final VoidCallback? onWhoReacted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TeamAvatar(
                name: comment.author?.fullName ?? '?',
                photoUrl: comment.author?.photoUrl,
                photoCacheKey: comment.author?.photoCacheKey,
                size: 36,
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamFitText(comment.author?.fullName ?? 'Someone',
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text)),
              ),
              if (onReply != null)
                TeamTextButton(
                    label: 'Reply',
                    size: TeamButtonSize.sm,
                    onPressed: onReply),
              if (onEdit != null || onDelete != null || onReport != null)
                PopupMenuButton<String>(
                  tooltip: 'Comment actions',
                  icon: Icon(Icons.more_vert,
                      size: RvmSize.iconMd, color: p.text),
                  style: IconButton.styleFrom(
                      minimumSize: const Size.square(RvmSize.tapMin)),
                  onSelected: (v) {
                    if (v == 'edit') onEdit?.call();
                    if (v == 'delete') onDelete?.call();
                    if (v == 'report') onReport?.call();
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (onDelete != null)
                      const PopupMenuItem(
                          value: 'delete', child: Text('Delete')),
                    if (onReport != null)
                      const PopupMenuItem(
                          value: 'report', child: Text('Report')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          Text(comment.hidden ? 'Hidden by HR' : (comment.body ?? ''),
              style: RvmType.body.copyWith(color: p.text)),
          if (!comment.hidden) ...[
            const SizedBox(height: RvmSpacing.xs),
            FbCommentReactionBar(
              counts: comment.reactions,
              total: comment.reactions?.total ?? 0,
              myReaction: comment.myReaction,
              onReact: onReact,
              onWhoReacted: onWhoReacted,
            ),
          ],
        ],
      ),
    );
  }
}
