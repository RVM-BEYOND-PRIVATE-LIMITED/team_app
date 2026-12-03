import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app_feedback.dart';
import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/wall_bloc.dart';
import 'create_post_sheet.dart';
import 'praise_sheet.dart';
import 'wall_widgets.dart';

/// Phase 2A: the Wall — feed, celebrations, announcements, praise, polls and reactions.
///
/// rvm-ds@1 template pass (team_app #156, plan step 21; kit team.wall, 21
/// controls): the tab's collapsing shell header with the logo, Wall desk,
/// Settings and Refresh (C01-C12), then the white work area (20 round, 16
/// between blocks): a refresh that failed as the warning notice, the
/// celebrations (C15, C16), up to three announcements (C17, C18) and the
/// posts as kit cards (C19). "Praise someone" is the screen's one fade
/// (C20) and "Post" the outline pill (C21), floating at the bottom as
/// before. The loading blocks, the error with Retry (C14), the Wall being
/// set up (C13, Try again as the outline pill) and the quiet Wall are the
/// kit states. A pull waits for the answer.
class WallScreen extends StatelessWidget {
  const WallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<WallBloc>()..add(const WallLoadRequested()),
      child: const _WallView(),
    );
  }
}

class _WallView extends StatelessWidget {
  const _WallView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WallBloc, WallState>(
      listenWhen: (a, b) => a.actionFailure != b.actionFailure,
      listener: (context, state) {
        final msg = state.actionFailure?.message;
        if (msg != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(msg)));
        }
      },
      builder: (context, state) {
        List<Widget> headerActions() => [
              Builder(
                builder: (context) {
                  final caps = context.watch<CapabilitiesBloc>().state.data;
                  if (caps == null ||
                      (!caps.wallModerate && !caps.wallAnnounce)) {
                    return const SizedBox.shrink();
                  }
                  return TeamHeaderAction(
                    icon: Icons.shield_outlined,
                    tooltip: 'Wall desk',
                    onPressed: () => context.push('/wall/moderation'),
                  );
                },
              ),
              Builder(
                builder: (context) => TeamHeaderAction(
                  icon: Icons.tune_rounded,
                  tooltip: 'Settings',
                  onPressed: () => showTeamSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (_) => const _WallSettingsSheet(),
                  ),
                ),
              ),
              Builder(
                builder: (context) => TeamHeaderAction(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onPressed: () =>
                      context.read<WallBloc>().add(const WallRefreshed()),
                ),
              ),
            ];
        return PhotoLinkRefresher(
          onRefresh: () => context.read<WallBloc>().add(const WallRefreshed()),
          child: Scaffold(
            body: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                TeamCollapsingHeader(
                  // The logo and the actions sit on their own row above the
                  // title (they leave the title too little room beside
                  // it): 143 high at text x1 on every phone width.
                  contentHeight: 143,
                  title: 'Wall',
                  actions: headerActions(),
                  expanded: TeamPageHeader(
                    title: 'Wall',
                    subtitle: const TeamFitText(
                        'Company feed, praise and announcements'),
                    actions: [const TeamBrandMark(), ...headerActions()],
                  ),
                ),
              ],
              body: _body(context, state),
            ),
            // C20, C21: the kit's primary-lg and outline-lg, floating as
            // the old buttons did so they stay in reach down the feed.
            floatingActionButton: const _WallActions(),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, WallState state) {
    final hasFeed = state.posts.isNotEmpty ||
        state.announcements.isNotEmpty ||
        state.celebrations != null;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && !hasFeed)) {
      return const AppLoading();
    }
    if (state.status == LoadStatus.failure && !hasFeed) {
      final failure = state.failure;
      if (failure?.code == 'MODULE_NOT_INSTALLED') {
        return _WallSetupPending(
          message: failure!.message,
          onRetry: () => context.read<WallBloc>().add(const WallRefreshed()),
        );
      }
      return AppError(
        message: failure?.message ?? 'Could not load the Wall.',
        onRetry: () => context.read<WallBloc>().add(const WallRefreshed()),
      );
    }
    // A refresh (pull, a vote, a new praise) must NOT replace the scrolled
    // ListView with a spinner: doing that disposes the ScrollPosition during a
    // frame and Flutter reports "Build scheduled during frame" while scrolling.
    final bloc = context.read<WallBloc>();
    return RefreshIndicator(
      onRefresh: () => teamRefresh(bloc,
          reload: () => bloc.add(const WallRefreshed()),
          answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // `.body{padding:var(--space-5)}`, and room under the last post
        // for the floating Praise someone and Post.
        padding: EdgeInsets.fromLTRB(RvmSpacing.s5, RvmSpacing.s5,
            RvmSpacing.s5, _WallActions.reserve(context)),
        children: [
          if (state.status == LoadStatus.failure && state.failure != null) ...[
            TeamNotice(
              icon: Icons.cloud_off_rounded,
              tone: TeamPillTone.warning,
              text: state.failure!.message,
            ),
            const SizedBox(height: RvmSpacing.md),
          ],
          if (state.celebrations != null && !state.celebrations!.isEmpty) ...[
            CelebrationsCard(celebrations: state.celebrations!),
            const SizedBox(height: RvmSpacing.md),
          ],
          for (final a in state.announcements.take(3)) ...[
            AnnouncementCard(announcement: a),
            const SizedBox(height: RvmSpacing.md),
          ],
          if (state.posts.isEmpty)
            const AppEmpty(
                icon: Icons.forum_outlined,
                message: 'The Wall is quiet. Start the first post.')
          else
            for (final p in state.posts) ...[
              WallPostCard(
                post: p,
                onReact: (reaction) => context
                    .read<WallBloc>()
                    .add(WallReacted(postId: p.id, reaction: reaction)),
                onOpen: () => context.push('/wall/post/${p.id}'),
                onEdit: p.mine ? () => _editPost(context, p) : null,
                onDelete: p.mine ? () => _deletePost(context, p) : null,
                onReport: p.mine ? null : () => _reportPost(context, p),
                onWhoReacted: (p.reactions?.total ?? 0) > 0
                    ? () => _whoReacted(context, p.id)
                    : null,
                onPollChanged: () =>
                    context.read<WallBloc>().add(const WallRefreshed()),
              ),
              const SizedBox(height: RvmSpacing.md),
            ],
        ],
      ),
    );
  }
}

/// "Praise someone" (the screen's one fade, C20) over "Post" (the outline
/// pill, C21), end-aligned at the bottom of the Wall like the floating
/// buttons they replace, each at the kit's secondary height (44, a 48 tap
/// target). Their labels wrap between words at large text, within
/// [maxShare] of the width so the feed still shows beside them.
class _WallActions extends StatelessWidget {
  const _WallActions();

  /// The list's bottom padding: the two buttons as tall as their labels
  /// lay out at the user's text size within [maxShare] of the width, their
  /// gap, the Scaffold's 16 px margin, and 16 px above them, so the last
  /// post scrolls clear of them.
  static double reserve(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width * maxShare;
    final scaler = MediaQuery.textScalerOf(context);
    double height(String label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: RvmType.buttonMd),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(
          maxWidth: (width - 2 * RvmSpacing.s5 - 18 - RvmSpacing.sm)
              .clamp(1, double.infinity)
              .toDouble());
      final h = painter.height + 2 * RvmSpacing.sm;
      painter.dispose();
      return h > RvmSize.controlMd ? h : RvmSize.controlMd;
    }

    return height('Praise someone') +
        height('Post') +
        RvmSpacing.sm +
        2 * RvmSpacing.md;
  }

  /// The most of the width the buttons take.
  static const maxShare = 0.7;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width * maxShare),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TeamFadeButton(
            label: 'Praise someone',
            icon: Icons.emoji_events_outlined,
            size: TeamButtonSize.md,
            onPressed: () => showPraiseSheet(context),
          ),
          const SizedBox(height: RvmSpacing.sm),
          TeamOutlineButton(
            label: 'Post',
            icon: Icons.edit_outlined,
            size: TeamButtonSize.md,
            onPressed: () => showCreatePostSheet(context),
          ),
        ],
      ),
    );
  }
}

Future<void> _editPost(BuildContext context, WallPost post) async {
  // The dialog owns its field (WallTextDialog): the controller made here
  // before used to be left undisposed.
  final text = await showTeamDialog<String>(
    context: context,
    builder: (_) => WallTextDialog(
      title: 'Edit post',
      confirmLabel: 'Save',
      initial: post.body ?? '',
      minLines: 3,
      maxLines: 8,
      maxLength: 2000,
    ),
  );
  if (text == null || text.isEmpty || !context.mounted) return;
  try {
    await getIt<EssRepository>().editWallPost(post.id, text);
    if (context.mounted) context.read<WallBloc>().add(const WallRefreshed());
  } on Failure catch (f) {
    if (context.mounted) _snack(context, f.message);
  }
}

Future<void> _deletePost(BuildContext context, WallPost post) async {
  final ok = await showTeamDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Delete this post?'),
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
  if (ok != true || !context.mounted) return;
  try {
    await getIt<EssRepository>().deleteWallPost(post.id);
    if (context.mounted) context.read<WallBloc>().add(const WallRefreshed());
  } on Failure catch (f) {
    if (context.mounted) _snack(context, f.message);
  }
}

Future<void> _reportPost(BuildContext context, WallPost post) async {
  // The dialog owns its field (WallTextDialog), as in _editPost.
  final reason = await showTeamDialog<String>(
    context: context,
    builder: (_) => const WallTextDialog(
      title: 'Report this post',
      confirmLabel: 'Report',
      hint: 'Why are you reporting it?',
      minLines: 2,
      maxLines: 4,
      maxLength: 280,
    ),
  );
  if (reason == null || reason.length < 3 || !context.mounted) return;
  try {
    await getIt<EssRepository>().reportPost(post.id, reason: reason);
    if (context.mounted) _snack(context, 'Reported to HR.');
  } on Failure catch (f) {
    if (context.mounted) _snack(context, f.message);
  }
}

void _snack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

void _whoReacted(BuildContext context, String postId) => showTeamSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => ReactionBreakdownSheet(postId: postId),
    );

/// F6: whether my birthday/anniversary shows on the Wall.
class _WallSettingsSheet extends StatefulWidget {
  const _WallSettingsSheet();

  @override
  State<_WallSettingsSheet> createState() => _WallSettingsSheetState();
}

class _WallSettingsSheetState extends State<_WallSettingsSheet> {
  bool _loading = true;
  bool _saving = false;
  bool _hidden = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final hidden = await getIt<EssRepository>().celebrationOptout();
      if (!mounted) return;
      setState(() {
        _hidden = hidden;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _error = f.message;
        _loading = false;
      });
    }
  }

  Future<void> _toggle(bool hidden) async {
    setState(() {
      _hidden = hidden;
      _saving = true;
    });
    try {
      await getIt<EssRepository>().setCelebrationOptout(hidden);
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() => _hidden = !hidden);
      showAppMessage(f.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.s5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeamSheetHeader(title: 'Wall settings'),
            const SizedBox(height: RvmSpacing.s3),
            if (_loading)
              Semantics(
                container: true,
                label: 'Loading',
                child: const TeamSkeletonList(rows: 1, icon: false),
              )
            else if (_error != null)
              Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger))
            else
              // The kit's switch row in a tight card (components.html
              // `switch`, `list` rows-in-card).
              TeamCard(
                tight: true,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _hidden,
                  onChanged: _saving ? null : _toggle,
                  title: Text('Hide my celebrations',
                      style: RvmType.body.copyWith(
                          fontWeight: FontWeight.w700, color: p.text)),
                  subtitle: Text(
                      'Your birthday and anniversary stay off the Wall and out of the feed.',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The ESS answers 503 MODULE_NOT_INSTALLED while the Wall's database update
/// has not been applied. That is a setup wait, not a network error, so it gets
/// the Wall's own card with the server's explanation and a retry.
class _WallSetupPending extends StatelessWidget {
  const _WallSetupPending({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The kit's centred state (team.wall: "The Wall is being set up" as
    // the h2, the server's words muted, C13 "Try again" as outline-lg).
    return TeamStateFrame(
      icon: Icons.construction_rounded,
      children: [
        TeamFitText('The Wall is being set up',
            textAlign: TextAlign.center,
            style: RvmType.h2.copyWith(color: p.text)),
        Text(
          message,
          textAlign: TextAlign.center,
          style: RvmType.body.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.xs),
        TeamOutlineButton(
            label: 'Try again',
            icon: Icons.refresh_rounded,
            block: true,
            onPressed: onRetry),
      ],
    );
  }
}
