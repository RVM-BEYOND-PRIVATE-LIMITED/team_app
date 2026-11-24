import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/connectivity_bloc.dart';
import 'team_kit.dart';

/// The rvm-ds@1 state blocks (team_app #156; kit components.html `state`
/// loading, empty and error; build plan section 3 and step 10).

/// A screen loading: grey skeleton blocks under one gentle shimmer, never a
/// spinner on a blank screen (README "Motion"; components.html `state`
/// loading; the team.crm_home and team.crm_lead loading states).
///
/// The blocks are the hand-drawn screens' loading body: a line at 55 %, a
/// card, a line at 80 %, a card, a line at 40 %, 16 apart with 20 round the
/// edge (the kit's `.body`). It shows as many of them as fit the height it
/// is given, from the top, so a short box, a sheet or a phone with the
/// keyboard up never overflows. Where its height is unbounded (inside a
/// list or a form) it is components.html's three blocks, 12 apart.
///
/// [label] names the wait for screen readers ("Loading your leads…"); the
/// kit's loading state shows no words, so it is not drawn. The shimmer
/// stands still under reduce motion and in a tab out of view (TeamShimmer).
class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.label});
  final String? label;

  /// The hand-drawn loading body, top to bottom: the width share of each
  /// line, or null for a card.
  static const List<double?> _blocks = [0.55, null, 0.8, null, 0.4];

  /// `.body{padding:var(--space-5)}`.
  static const double _edge = RvmSpacing.s5;

  @override
  Widget build(BuildContext context) {
    final skeleton = LayoutBuilder(builder: (context, box) {
      final bounded = box.hasBoundedHeight;
      // `.body` gap 16 on a screen; the `.stack` gap 12 inline.
      final gap = bounded ? RvmSpacing.md : RvmSpacing.s3;
      final shown = <Widget>[];
      var used = 2 * _edge;
      for (final share in bounded ? _blocks : _blocks.take(3)) {
        final block = share == null
            ? const TeamSkeleton.card()
            : TeamSkeleton.line(widthFactor: share);
        final height = share == null ? 88.0 : 16.0;
        final next = used + (shown.isEmpty ? 0 : gap) + height;
        if (bounded && next > box.maxHeight) break;
        if (shown.isNotEmpty) shown.add(SizedBox(height: gap));
        shown.add(block);
        used = next;
      }
      if (shown.isEmpty) return const SizedBox.shrink();
      return Align(
        alignment: AlignmentDirectional.topStart,
        child: TeamShimmer(
          child: Padding(
            padding: const EdgeInsets.all(_edge),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: shown,
            ),
          ),
        ),
      );
    });
    final name = label;
    return name == null
        ? skeleton
        : Semantics(container: true, label: name, child: skeleton);
  }
}

/// A screen that could not load: the kit's error state (components.html
/// `state` error): the icon in a 64 px circle, the REAL cause as the h3, and
/// a dark "Retry" pill (`btn-dark btn-md` with the refresh icon).
///
/// The kit's two sources disagree on the button: components.html draws the
/// dark pill, `team.cmp.AppError` C01 the orange fade (primary-lg). The
/// dark one is used (build plan section 3 default, question 3 for the
/// designer): a screen whose load failed has no main action of its own, and
/// README rule 1 keeps the one fade for that. The label stays "Retry" (the
/// control map keeps it; components.html's "Try again" is sample copy).
class AppError extends StatelessWidget {
  const AppError({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => TeamStateFrame(
        icon: Icons.warning_amber_rounded,
        children: [
          _StateTitle(message),
          if (onRetry != null)
            TeamDarkButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              size: TeamButtonSize.md,
              onPressed: onRetry,
            ),
        ],
      );
}

/// Nothing to show: the kit's empty state (components.html `state` empty):
/// the icon in a 64 px circle and the message as the h3.
class AppEmpty extends StatelessWidget {
  const AppEmpty(
      {super.key, required this.message, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      TeamStateFrame(icon: icon, children: [_StateTitle(message)]);
}

/// The bar shown while the phone is offline. It sits at the top of the
/// screen, in the status bar's place, so it is part of the shell (README
/// "The status bar ... near-black"): the shell with the warning in
/// danger-on-shell (README "On dark use danger-on-shell", 8.15:1), light
/// status bar icons over it. It opens and closes in 200 ms (none under
/// reduce motion). There is no kit drawing of it: flagged "needs design".
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocBuilder<ConnectivityBloc, ConnectivityState>(
      buildWhen: (a, b) => a.online != b.online,
      builder: (context, state) => AnimatedSize(
        duration: RvmMotion.of(context, RvmMotion.base),
        curve: RvmMotion.curve,
        alignment: Alignment.topCenter,
        child: state.online
            ? const SizedBox(width: double.infinity)
            : AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light
                    .copyWith(statusBarColor: Colors.transparent),
                child: Material(
                  color: p.shell,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: RvmSpacing.md, vertical: RvmSpacing.sm),
                      child: Row(
                        children: [
                          Icon(Icons.wifi_off_rounded,
                              size: RvmSize.iconSm, color: p.dangerOnShell),
                          const SizedBox(width: RvmSpacing.sm),
                          Expanded(
                            child: Text('No internet connection',
                                style: RvmType.label
                                    .copyWith(color: p.dangerOnShell)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// The kit's centred state (components.html `.center`): the icon in a 64 px
/// circle on the soft grey (`.center .ic`, a 26 px icon in the text colour),
/// then [children], 12 apart (`gap: var(--space-3)`), 32 above and below
/// and 16 at the sides (`padding: var(--space-8) var(--space-4)`).
///
/// Given a height (a screen body), it centres in it and scrolls when it
/// does not fit (a small phone, large text, the keyboard up); inside a list
/// it is just as tall as it needs.
class TeamStateFrame extends StatelessWidget {
  const TeamStateFrame({super.key, required this.icon, required this.children});

  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final column = Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: RvmSpacing.md, vertical: RvmSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: p.surface, shape: BoxShape.circle),
            child: Icon(icon, size: 26, color: p.text),
          ),
          for (final child in children) ...[
            const SizedBox(height: RvmSpacing.s3),
            child,
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) => box.hasBoundedHeight
          ? SingleChildScrollView(
              primary: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Center(child: column),
              ),
            )
          : Center(child: column),
    );
  }
}

/// A state's one line (`.center h3`): Outfit 18/22 600, centred, wrapping
/// between words at large text.
class _StateTitle extends StatelessWidget {
  const _StateTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => TeamFitText(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      );
}
