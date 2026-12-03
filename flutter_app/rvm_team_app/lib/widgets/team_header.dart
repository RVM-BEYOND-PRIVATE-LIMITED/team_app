import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'team_buttons.dart';
import 'team_fit_text.dart';

/// The Team header chrome on rvm-ds@1 (team_app #156; build plan section 3
/// "Shell header and summary block" and step 9): the near-black shell for
/// the summary block and the app bar, everything on it in on-shell /
/// shell-muted, never the work area's colours (the #156 dark-mode bug).
///
/// - [TeamSummaryBlock]: components.html `.hero`;
/// - [TeamPageHeader]: a summary block with the title row, under the status
///   bar;
/// - [TeamCollapsingHeader]: the page header that collapses into the compact
///   app bar as the page scrolls (components.html `.appbar`
///   root-with-logo);
/// - [TeamHeaderAction], [TeamHeaderPill], [TeamHeaderBack],
///   [TeamBrandMark], [TeamStatRow].

// ── the summary block ─────────────────────────────────────────────────────

/// The summary block (components.html `.hero`; README "The summary block
/// under the app bar has rounded bottom corners (26)"): the flat shell,
/// padding 8 / 20 / 24, its rows 16 apart, bottom corners 26.
///
/// Its content is on the shell ([TeamOnShell]): kit buttons take their
/// on-shell look, icon and text buttons draw on-shell, and taps ripple on
/// the shell. With [safeTop] it also sits under the status bar (light
/// status icons) and pads past it, as at the top of a tab screen; under an
/// app bar (CRM home) it does not.
class TeamSummaryBlock extends StatelessWidget {
  const TeamSummaryBlock({
    super.key,
    required this.children,
    this.padding = defaultPadding,
    this.gap = RvmSpacing.md,
    this.safeTop = false,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double gap;
  final bool safeTop;

  /// `.hero{padding:var(--space-2) var(--space-5) var(--space-6)}`.
  static const defaultPadding = EdgeInsets.fromLTRB(
      RvmSpacing.s5, RvmSpacing.sm, RvmSpacing.s5, RvmSpacing.lg);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget block = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.shell,
        borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(RvmRadius.summary)),
      ),
      // A see-through Material, so the ink of a tap on the block (a stat,
      // a header action) paints over the shell instead of under it.
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: safeTop,
          bottom: false,
          child: Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: gap,
              children: children,
            ),
          ),
        ),
      ),
    );
    block = TeamOnShell(child: block);
    if (!safeTop) return block;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: block,
    );
  }
}

/// One number in a [TeamStatRow]: [value] over its [label], crimson on the
/// shell ([RvmPalette.dangerOnShell]) when [danger] (components.html
/// `.hero .bad`), a button when [onTap] is set.
@immutable
class TeamStat {
  const TeamStat({
    required this.value,
    required this.label,
    this.onTap,
    this.danger = false,
  });

  final String value;
  final String label;
  final VoidCallback? onTap;
  final bool danger;
}

/// The summary block's numbers (components.html `.stats`): equal cells
/// split by shell-border lines, each an Outfit 30/34 number over a 12/600
/// shell-muted label. When a number or label is too wide for its cell
/// (large text, a long count), every number of the row is drawn at one
/// smaller size, the largest at which all of them fit, and every label
/// likewise, so the cells keep lining up (#156 review: each cell used to
/// shrink on its own, "14" stayed large while "27" and "Callbacks"
/// shrank). The numbers keep as much of a large text size as fits: they
/// are not held down to the labels' size. Never a broken word.
class TeamStatRow extends StatelessWidget {
  const TeamStatRow({super.key, required this.stats});

  final List<TeamStat> stats;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final numbers = _sharedScaler(
            context, constraints.maxWidth, (stat) => stat.value, RvmType.stat);
        final labels = _sharedScaler(context, constraints.maxWidth,
            (stat) => stat.label, RvmType.caption);
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < stats.length; i++)
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: i == stats.length - 1
                          ? null
                          : Border(right: BorderSide(color: p.shellBorder)),
                    ),
                    child: _StatCell(
                        stat: stats[i],
                        first: i == 0,
                        numberScaler: numbers,
                        labelScaler: labels),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// The user's text scale, or a smaller one shared by every cell when one
  /// cell's [text] in [style] would not fit its cell at the user's.
  TextScaler _sharedScaler(BuildContext context, double width,
      String Function(TeamStat stat) text, TextStyle style) {
    final scaler = MediaQuery.textScalerOf(context);
    if (!width.isFinite || stats.isEmpty) return scaler;
    final direction = Directionality.of(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final cell = width / stats.length;
    var factor = 1.0;
    for (var i = 0; i < stats.length; i++) {
      final room = cell - _StatCell.paddingOf(first: i == 0).horizontal;
      final need = measure(text(stats[i]), style);
      if (room > 0 && need > room) factor = math.min(factor, room / need);
    }
    return factor >= 1 ? scaler : _ShrunkTextScaler(scaler, factor);
  }
}

/// [base] times [factor]: a stat row line's shared, smaller text scale.
@immutable
class _ShrunkTextScaler extends TextScaler {
  const _ShrunkTextScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  // TextScaler still declares the deprecated getter; it must be answered.
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) =>
      other is _ShrunkTextScaler &&
      other.base == base &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.stat,
    required this.first,
    required this.numberScaler,
    required this.labelScaler,
  });

  final TeamStat stat;
  final bool first;
  final TextScaler numberScaler;
  final TextScaler labelScaler;

  /// `.stat{padding:0 var(--space-3)}`, `.stat:first-child{padding-left:0}`.
  static EdgeInsets paddingOf({required bool first}) =>
      EdgeInsets.only(left: first ? 0 : RvmSpacing.s3, right: RvmSpacing.s3);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cell = Padding(
      padding: paddingOf(first: first),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // One line each, at the row's shared text scales. The FittedBox
          // only takes up a rounding remainder (letter spacing does not
          // scale with the text), so the cells stay alike.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              stat.value,
              maxLines: 1,
              softWrap: false,
              textScaler: numberScaler,
              style: RvmType.stat
                  .copyWith(color: stat.danger ? p.dangerOnShell : p.onShell),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(stat.label,
                maxLines: 1,
                softWrap: false,
                textScaler: labelScaler,
                style: RvmType.caption.copyWith(color: p.shellMuted)),
          ),
        ],
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: stat.onTap != null,
        child: InkWell(
          onTap: stat.onTap,
          borderRadius: BorderRadius.circular(RvmRadius.md),
          splashColor: p.onShell.withValues(alpha: 0.12),
          highlightColor: p.onShell.withValues(alpha: 0.08),
          child: cell,
        ),
      ),
    );
  }
}

// ── the page header ───────────────────────────────────────────────────────

/// The one header every bottom-tab screen wears, so Home · Inbox · Wall · Me ·
/// My Team read as a single, finished app instead of five separate screens.
///
/// A [TeamSummaryBlock] under the status bar: the flat shell (which follows
/// dark mode) full-bleed behind it, light status icons, rounded bottom
/// corners (26). Callers pass a [title] (h2, Outfit 22/26, on-shell) and,
/// optionally, an [eyebrow] above it and a [subtitle] below it (both
/// shell-muted), a [leading] avatar or icon (a back button when the route
/// can pop), trailing [actions] and a [footer] row (a role pill, a location,
/// the on-dark segmented tabs).
class TeamPageHeader extends StatelessWidget {
  const TeamPageHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.leading,
    this.actions = const <Widget>[],
    this.footer,
    this.titleTrailing,
    this.padding = TeamSummaryBlock.defaultPadding,
  });

  final String title;
  final String? eyebrow;
  final Widget? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? footer;
  final Widget? titleTrailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final effectiveLeading = leading ??
        (canPop
            ? TeamHeaderBack(onPressed: () => Navigator.of(context).maybePop())
            : null);
    final titleBlock = Row(
      children: [
        if (effectiveLeading != null) ...[
          effectiveLeading,
          // `.hstack{gap:var(--space-2)}`.
          const SizedBox(width: RvmSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RvmType.caption.copyWith(color: p.shellMuted),
                ),
                const SizedBox(height: RvmSpacing.xs),
              ],
              Row(
                children: [
                  // Whole words at large text: the title wraps between
                  // words, and a word too long for the room shrinks (to its
                  // 100 % size at most), instead of an ellipsis ("In…",
                  // "My…" on the tabs at 320 px and text x3).
                  Flexible(
                    child: TeamFitText(
                      title,
                      style: RvmType.h2.copyWith(color: p.onShell),
                    ),
                  ),
                  if (titleTrailing != null) ...[
                    const SizedBox(width: RvmSpacing.sm),
                    titleTrailing!,
                  ],
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                DefaultTextStyle.merge(
                  style: RvmType.bodySm.copyWith(color: p.shellMuted),
                  child: subtitle!,
                ),
              ],
            ],
          ),
        ),
      ],
    );
    // The logo (a TeamBrandMark among the actions) leads the actions; when
    // the row is too tight for the title it moves to its own row on top
    // with the actions, as team.home draws it (_TitleActionsRow).
    final brand = actions.whereType<TeamBrandMark>().firstOrNull;
    final others = [
      for (final a in actions)
        if (!identical(a, brand)) a
    ];
    final titleRow = _TitleActionsRow(
      tight: _Tight.stack,
      title: titleBlock,
      brand: brand,
      actions: _actionsRow(others),
    );
    return TeamSummaryBlock(
      safeTop: true,
      padding: padding,
      children: [titleRow, if (footer != null) footer!],
    );
  }
}

// ── the collapsing header ─────────────────────────────────────────────────

/// A pinned page header for the bottom tabs. It shows the full [expanded]
/// header (a [TeamPageHeader]) at rest and collapses into the compact app
/// bar (components.html `.appbar` root-with-logo: the logo, the title,
/// the actions) as the page scrolls: the expanded header fades out over the
/// first 70 % of the scroll range, the bar fades in over the last 65 %, and
/// the block's rounded corners straighten into the bar's square ones.
///
/// [contentHeight] is the expanded header's height below the status bar.
/// When the header needs more (large text, a long footer) it grows to its
/// real height from the next frame instead of clipping it.
///
/// [pinnedActions] are drawn once for both states (team.home C01 + C02:
/// "one control for the collapsed and expanded header"): at rest they sit
/// [pinnedInset] from the top right of the expanded header (below the
/// status bar), and as the header collapses they glide into the compact
/// bar's action slot while their summary-block ring fades out. They are
/// never faded or hidden, so the control stays where the finger expects
/// it. The expanded header keeps their place free (team.home's hero leaves
/// a 48 px slot); the compact bar keeps a gap of their width.
class TeamCollapsingHeader extends StatefulWidget {
  const TeamCollapsingHeader({
    super.key,
    required this.expanded,
    required this.title,
    this.actions = const <Widget>[],
    this.pinnedActions = const <Widget>[],
    this.pinnedInset = defaultPinnedInset,
    this.contentHeight = 124,
    this.showBrandMark = true,
  });

  final Widget expanded;
  final String title;
  final List<Widget> actions;

  /// 48 px actions (a [TeamHeaderAction]) drawn once for both states.
  final List<Widget> pinnedActions;

  /// Where [pinnedActions] sit in the expanded header: from its top (below
  /// the status bar) and its right edge.
  final EdgeInsets pinnedInset;

  /// team.home's hero: the bell in the first row, under the hero's 16 px
  /// top padding and inside its 20 px side.
  static const defaultPinnedInset =
      EdgeInsets.only(top: RvmSpacing.md, right: RvmSpacing.s5);

  /// Whether the compact bar shows the rvm logo before the title.
  final bool showBrandMark;

  /// The expanded header's height below the status bar.
  final double contentHeight;

  @override
  State<TeamCollapsingHeader> createState() => _TeamCollapsingHeaderState();
}

class _TeamCollapsingHeaderState extends State<TeamCollapsingHeader> {
  /// The expanded header's measured height, when it is taller than declared.
  double? _grown;
  double _declared = 0;

  void _measured(double height) {
    final grown = height > _declared + 0.5 ? height : null;
    if (grown == _grown ||
        (grown != null && _grown != null && (grown - _grown!).abs() < 0.5)) {
      return;
    }
    // Measured during layout: apply it from the next frame.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _grown = grown);
    });
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    _declared = top + widget.contentHeight;
    final minExtent = top + RvmSize.appBar;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _TeamCollapsingHeaderDelegate(
        expanded: widget.expanded,
        title: widget.title,
        actions: widget.actions,
        pinnedActions: widget.pinnedActions,
        pinnedInset: widget.pinnedInset,
        showBrandMark: widget.showBrandMark,
        topPadding: top,
        maxExtent: math.max(minExtent, _grown ?? _declared),
        minExtent: minExtent,
        onMeasured: _measured,
      ),
    );
  }
}

class _TeamCollapsingHeaderDelegate extends SliverPersistentHeaderDelegate {
  _TeamCollapsingHeaderDelegate({
    required this.expanded,
    required this.title,
    required this.actions,
    required this.pinnedActions,
    required this.pinnedInset,
    required this.showBrandMark,
    required this.topPadding,
    required this.maxExtent,
    required this.minExtent,
    required this.onMeasured,
  });

  final Widget expanded;
  final String title;
  final List<Widget> actions;
  final List<Widget> pinnedActions;
  final EdgeInsets pinnedInset;
  final bool showBrandMark;
  final double topPadding;
  final ValueChanged<double> onMeasured;
  @override
  final double maxExtent;
  @override
  final double minExtent;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final range = maxExtent - minExtent;
    final t = range <= 0 ? 1.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    final current = (maxExtent - shrinkOffset).clamp(minExtent, maxExtent);
    final expandedOpacity = (1 - t * 1.4).clamp(0.0, 1.0);
    final compactOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    final p = context.palette;
    // The pinned actions: a gap of their width in the compact bar, and the
    // actions themselves on top, gliding from the expanded header's slot
    // (pinnedInset) to the bar's (centred in its 56, 12 from the right).
    final pinnedWidth = pinnedActions.isEmpty
        ? 0.0
        : pinnedActions.length * RvmSize.tapMin +
            (pinnedActions.length - 1) * RvmSpacing.sm;
    final barActions = pinnedActions.isEmpty
        ? actions
        : [
            ...actions,
            SizedBox(width: pinnedWidth, height: RvmSize.tapMin),
          ];
    final pinnedTop = topPadding +
        _lerp(pinnedInset.top, (RvmSize.appBar - RvmSize.tapMin) / 2, t);
    final pinnedRight = _lerp(pinnedInset.right, RvmSpacing.s3, t);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light
          .copyWith(statusBarColor: Colors.transparent),
      child: SizedBox(
        height: current,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: p.shell,
                    // The summary block's 26 straighten into the app bar.
                    borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(RvmRadius.summary * (1 - t))),
                  ),
                ),
              ),
              if (expandedOpacity > 0.01)
                Positioned(
                  left: 0,
                  right: 0,
                  top: -shrinkOffset,
                  height: maxExtent,
                  child: IgnorePointer(
                    ignoring: expandedOpacity < 0.9,
                    child: Opacity(
                      opacity: expandedOpacity,
                      // Laid out at its own height, so a header taller than
                      // the extent is measured (and grows the extent next
                      // frame) instead of overflowing.
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minHeight: 0,
                        maxHeight: double.infinity,
                        child: TeamMeasureHeight(
                            onHeight: onMeasured, child: expanded),
                      ),
                    ),
                  ),
                ),
              if (compactOpacity > 0.01)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: minExtent,
                  child: IgnorePointer(
                    ignoring: compactOpacity < 0.2,
                    child: Opacity(
                      opacity: compactOpacity,
                      child: _CompactHeaderBar(
                        title: title,
                        actions: barActions,
                        showBrandMark: showBrandMark,
                        topPadding: topPadding,
                      ),
                    ),
                  ),
                ),
              if (pinnedActions.isNotEmpty)
                Positioned(
                  top: pinnedTop,
                  right: pinnedRight,
                  height: RvmSize.tapMin,
                  child: _HeaderRing(
                    strength: 1 - t,
                    child: TeamOnShell(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: RvmSpacing.sm,
                        children: pinnedActions,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRebuild(covariant _TeamCollapsingHeaderDelegate old) =>
      old.expanded != expanded ||
      old.title != title ||
      old.actions != actions ||
      old.pinnedActions != pinnedActions ||
      old.pinnedInset != pinnedInset ||
      old.showBrandMark != showBrandMark ||
      old.topPadding != topPadding ||
      old.maxExtent != maxExtent ||
      old.minExtent != minExtent ||
      old.onMeasured != onMeasured;
}

/// Reports its child's laid-out height, on every layout, to [onHeight].
/// The height is known only during layout: a widget that rebuilds from it
/// applies it from the next frame (TeamCollapsingHeader's grown hero, the
/// CRM home's fixed summary block).
class TeamMeasureHeight extends SingleChildRenderObjectWidget {
  const TeamMeasureHeight(
      {super.key, required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderTeamMeasureHeight(onHeight);

  @override
  void updateRenderObject(
          BuildContext context, RenderTeamMeasureHeight renderObject) =>
      renderObject.onHeight = onHeight;
}

/// [TeamMeasureHeight]'s render object.
class RenderTeamMeasureHeight extends RenderProxyBox {
  RenderTeamMeasureHeight(this.onHeight);

  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}

/// The collapsed bar (components.html `.appbar` root-with-logo): 56 high,
/// 16 / 12 sides, the rvm logo (60 wide) then the title in Inter 17/22 700
/// on-shell, then the actions, plain (the hero's ring is for the summary
/// block).
class _CompactHeaderBar extends StatelessWidget {
  const _CompactHeaderBar({
    required this.title,
    required this.actions,
    required this.showBrandMark,
    required this.topPadding,
  });

  final String title;
  final List<Widget> actions;
  final bool showBrandMark;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bar = Padding(
      padding: EdgeInsets.only(
          top: topPadding, left: RvmSpacing.md, right: RvmSpacing.s3),
      child: SizedBox(
        height: RvmSize.appBar,
        // The logo, the title, then the actions. When they do not leave the
        // title room, the logo goes first, then the actions shrink: they
        // never overflow the bar (#156 review: four actions did at 320).
        child: _TitleActionsRow(
          tight: _Tight.dropBrand,
          brand: showBrandMark
              ? const TeamBrandMark(width: RvmLogo.compact)
              : null,
          // The bar is 56 high: its title grows with the text size up to
          // 1.5 times (the expanded header shows the title whole).
          title: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: RvmType.appBarTitle.copyWith(color: p.onShell),
            ),
          ),
          actions: _actionsRow(actions),
        ),
      ),
    );
    return _AppBarScope(child: TeamOnShell(child: bar));
  }
}

/// Marks the compact app bar, where [TeamHeaderAction]s are plain icon
/// buttons (components.html app-bar `.iconbtn`) instead of the summary
/// block's ringed ones (team.home's bell).
class _AppBarScope extends InheritedWidget {
  const _AppBarScope({required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AppBarScope>() != null;

  @override
  bool updateShouldNotify(_AppBarScope oldWidget) => false;
}

/// How strongly a [TeamHeaderAction] below draws its summary-block ring, 1
/// (the hero's ring) to 0 (the app bar's plain button): a pinned action of
/// [TeamCollapsingHeader] loses its ring as the header collapses.
class _HeaderRing extends InheritedWidget {
  const _HeaderRing({required this.strength, required super.child});

  final double strength;

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HeaderRing>()?.strength;

  @override
  bool updateShouldNotify(_HeaderRing oldWidget) =>
      oldWidget.strength != strength;
}

// ── the title row ─────────────────────────────────────────────────────────

/// The header actions in a row, 8 apart, shrinking (never overflowing) when
/// the row gives them less than their width; null when there are none.
Widget? _actionsRow(List<Widget> actions) => actions.isEmpty
    ? null
    : FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: RvmSpacing.sm,
          children: actions,
        ),
      );

enum _HeaderSlot { title, brand, actions }

/// How a [_TitleActionsRow] gives way when it is too tight for its title.
enum _Tight {
  /// The page header: the logo and the actions move to a row of their own
  /// above the title (team.home's hero: the logo top left, the bell top
  /// right, then the name), and the title gets the whole width.
  stack,

  /// The compact app bar (one line, 56 high): the logo goes first, then the
  /// actions shrink.
  dropBrand,
}

/// A title with the logo and the actions beside it, as the page header and
/// the compact bar draw it, that never squeezes the title to nothing
/// (#156 review: on the Wall tab at 320 px, the 72 px logo and three 48 px
/// actions left the title 32 px and "Wall" drew no letter).
///
/// The title has room when it gets its whole natural width, or at least
/// half the row and its longest word ([_Tight.stack]) / a quarter of the
/// row ([_Tight.dropBrand]).
/// It answers intrinsic and dry layout.
class _TitleActionsRow
    extends SlottedMultiChildRenderObjectWidget<_HeaderSlot, RenderBox> {
  const _TitleActionsRow({
    required this.tight,
    required this.title,
    this.brand,
    this.actions,
  });

  final _Tight tight;
  final Widget title;
  final Widget? brand;
  final Widget? actions;

  @override
  Iterable<_HeaderSlot> get slots => _HeaderSlot.values;

  @override
  Widget? childForSlot(_HeaderSlot slot) => switch (slot) {
        _HeaderSlot.title => title,
        _HeaderSlot.brand => brand,
        _HeaderSlot.actions => actions,
      };

  @override
  _RenderTitleActionsRow createRenderObject(BuildContext context) =>
      _RenderTitleActionsRow(tight: tight);

  @override
  void updateRenderObject(
      BuildContext context, _RenderTitleActionsRow renderObject) {
    renderObject.tight = tight;
  }
}

/// Where [_RenderTitleActionsRow] puts its children.
typedef _Placement = ({
  Size size,
  Offset title,
  Offset? brand,
  Offset? actions,
  bool brandShown,
});

class _RenderTitleActionsRow extends RenderBox
    with SlottedContainerRenderObjectMixin<_HeaderSlot, RenderBox> {
  _RenderTitleActionsRow({required _Tight tight}) : _tight = tight;

  _Tight get tight => _tight;
  _Tight _tight;
  set tight(_Tight value) {
    if (value == _tight) return;
    _tight = value;
    markNeedsLayout();
  }

  /// Between the title, the logo and the actions (`.hstack` gap).
  static const _gap = RvmSpacing.sm;

  /// After the app bar's logo: `.appbar .logo{margin-right:var(--space-2)}`
  /// plus the gap.
  static const _brandGap = RvmSpacing.md;

  /// Between the stacked rows: the summary block's row gap.
  static const _runGap = RvmSpacing.md;

  RenderBox? get _title => childForSlot(_HeaderSlot.title);
  RenderBox? get _brand => childForSlot(_HeaderSlot.brand);
  RenderBox? get _actions => childForSlot(_HeaderSlot.actions);

  /// Whether the last layout showed the logo.
  bool _brandShown = true;

  static double _natural(RenderBox? box) =>
      box?.getMaxIntrinsicWidth(double.infinity) ?? 0;

  _Placement _place(BoxConstraints c, ChildLayouter layoutChild) {
    final title = _title;
    final brand = _brand;
    final actions = _actions;
    final width = c.hasBoundedWidth ? c.maxWidth : _inlineWidth();
    final titleNatural = _natural(title);
    final brandWidth = _natural(brand);
    final actionsWidth = _natural(actions);
    BoxConstraints loose(double maxWidth) =>
        BoxConstraints(maxWidth: math.max(0, maxWidth), maxHeight: c.maxHeight);
    BoxConstraints tightWidth(double w) => BoxConstraints(
        minWidth: math.max(0, w),
        maxWidth: math.max(0, w),
        maxHeight: c.maxHeight);
    Size lay(RenderBox? box, BoxConstraints constraints) =>
        box == null ? Size.zero : layoutChild(box, constraints);
    double centre(double height, Size child) => (height - child.height) / 2;

    if (_tight == _Tight.stack) {
      final room = width -
          (brand == null ? 0 : _gap + brandWidth) -
          (actions == null ? 0 : _gap + actionsWidth);
      // Beside the logo and actions while the title gets its natural
      // width or half the row, and never less than its longest word (at
      // large text "Inbox" alone is wider than half a 320 px row: then the
      // title goes under them, with the whole width).
      final titleMin = title?.getMinIntrinsicWidth(double.infinity) ?? 0;
      final inline = (brand == null && actions == null) ||
          (room >= math.min(titleNatural, width * 0.5) && room >= titleMin);
      if (inline) {
        final t = lay(title, tightWidth(room));
        final b = lay(brand, loose(brandWidth));
        final a = lay(actions, loose(actionsWidth));
        final size = c.constrain(
            Size(width, [t.height, b.height, a.height].reduce(math.max)));
        return (
          size: size,
          title: Offset(0, centre(size.height, t)),
          brand: Offset(room + _gap, centre(size.height, b)),
          actions: Offset(width - a.width, centre(size.height, a)),
          brandShown: true,
        );
      }
      // Stacked: the logo and the actions on top, the title under them.
      final b = lay(brand, loose(width));
      final a =
          lay(actions, loose(width - (brand == null ? 0 : b.width + _gap)));
      final top = math.max(b.height, a.height);
      final t = lay(title, tightWidth(width));
      final size = c.constrain(Size(width, top + _runGap + t.height));
      return (
        size: size,
        title: Offset(0, top + _runGap),
        brand: Offset(0, centre(top, b)),
        actions: Offset(width - a.width, centre(top, a)),
        brandShown: true,
      );
    }

    // The app bar: logo, title, actions on one line.
    final minTitle = math.min(titleNatural, width * 0.25);
    final actionsSpace = actions == null ? 0.0 : _gap + actionsWidth;
    final brandShown = brand != null &&
        width - brandWidth - _brandGap - actionsSpace >= minTitle;
    final lead = brandShown ? brandWidth + _brandGap : 0.0;
    // The actions shrink only if the title still has no room without the
    // logo.
    final a = lay(
        actions,
        loose(width - lead - minTitle - _gap < actionsWidth
            ? width - lead - minTitle - _gap
            : actionsWidth));
    final b = lay(brand, loose(brandWidth));
    final room = width - lead - (actions == null ? 0 : _gap + a.width);
    final t = lay(title, tightWidth(room));
    final size = c.constrain(Size(width,
        [t.height, a.height, if (brandShown) b.height].reduce(math.max)));
    return (
      size: size,
      title: Offset(lead, centre(size.height, t)),
      brand: Offset(0, centre(size.height, b)),
      actions: Offset(width - a.width, centre(size.height, a)),
      brandShown: brandShown,
    );
  }

  double _inlineWidth() {
    final brand = _brand, actions = _actions;
    return _natural(_title) +
        (brand == null
            ? 0
            : _natural(brand) + (_tight == _Tight.stack ? _gap : _brandGap)) +
        (actions == null ? 0 : _gap + _natural(actions));
  }

  @override
  void performLayout() {
    if (_title == null) {
      size = constraints.smallest;
      return;
    }
    final placed = _place(constraints, ChildLayoutHelper.layoutChild);
    size = placed.size;
    _brandShown = placed.brandShown;
    void put(RenderBox? box, Offset? at) {
      if (box != null && at != null) {
        (box.parentData! as BoxParentData).offset = at;
      }
    }

    put(_title, placed.title);
    put(_brand, placed.brand);
    put(_actions, placed.actions);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _title == null
      ? constraints.smallest
      : _place(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  double computeMaxIntrinsicWidth(double height) => _inlineWidth();

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
      _title?.getMinIntrinsicWidth(height) ?? 0,
      _tight == _Tight.stack ? _natural(_brand) : 0);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _title == null ? 0 : getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final title = _title;
    if (title == null) return null;
    final b = title.getDistanceToActualBaseline(baseline);
    return b == null
        ? null
        : b + (title.parentData! as BoxParentData).offset.dy;
  }

  Iterable<RenderBox> get _shown => [
        if (_title != null) _title!,
        if (_brand != null && _brandShown) _brand!,
        if (_actions != null) _actions!,
      ];

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(
          child, offset + (child.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _shown.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    _shown.forEach(visitor);
  }
}

// ── on the shell ──────────────────────────────────────────────────────────

/// Puts [child] on the shell: plain icons, [IconButton]s and [TextButton]s
/// inside it draw in on-shell (shell-muted when disabled) instead of the app
/// theme's text colour.
///
/// The theme gives every IconButton and TextButton on the work area the
/// text colour (components.html `.iconbtn`, `.btn-text`), which in light
/// mode is the shell's own near-black: 1.03:1, invisible. An [AppBar]
/// re-themes its own actions; [TeamSummaryBlock] (so [TeamPageHeader]) and
/// the compact bar of [TeamCollapsingHeader] wrap their content in this, so
/// a header action written as a plain IconButton (e.g. the ticket's
/// "Assign") reads (team_app #156 review). The button themes merge over the
/// app's, so sizes and shapes stay. It also puts up a [TeamShellScope], so
/// the kit's dark and outline buttons and the avatar inside take their
/// on-shell look (components.html `.hero .btn-dark`, `.hero .btn-outline`,
/// `.avatar`).
class TeamOnShell extends StatelessWidget {
  const TeamOnShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconTheme.merge(
      data: IconThemeData(color: p.onShell),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            foregroundColor: p.onShell,
            disabledForegroundColor: p.shellMuted,
          ).merge(IconButtonTheme.of(context).style),
        ),
        child: TextButtonTheme(
          data: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: p.onShell,
              iconColor: p.onShell,
              disabledForegroundColor: p.shellMuted,
              disabledIconColor: p.shellMuted,
            ).merge(TextButtonTheme.of(context).style),
          ),
          child: TeamShellScope(child: child),
        ),
      ),
    );
  }
}

/// The rvm logo on the shell, in the logo orange (7.09:1 on the shell),
/// [width] wide (default the summary block's 72; the compact bar's is 60).
/// The vector [RvmLogo] from core_ui, so it never falls back to an icon.
class TeamBrandMark extends StatelessWidget {
  const TeamBrandMark({super.key, this.width = RvmLogo.hero});

  final double width;

  @override
  Widget build(BuildContext context) => RvmLogo(width: width);
}

/// An icon action on the shell — refresh, notifications. A 48 tap target
/// (README "Minimum tap target 48") with a 22 px on-shell icon,
/// shell-muted when disabled. In the summary block it wears team.home's
/// 1 px shell-border ring; in the compact app bar it is plain (app-bar
/// `.iconbtn`); pinned by a [TeamCollapsingHeader] the ring fades between
/// the two as the header collapses. [badge] adds the orange dot with a
/// shell ring.
class TeamHeaderAction extends StatelessWidget {
  const TeamHeaderAction({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.badge = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final double ring =
        _HeaderRing.of(context) ?? (_AppBarScope.of(context) ? 0 : 1);
    return SizedBox(
      width: RvmSize.tapMin,
      height: RvmSize.tapMin,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(
            tooltip: tooltip,
            onPressed: onPressed,
            // On-shell, and shell-muted when there is nothing to do (e.g.
            // "Mark all read" with nothing unread), wherever it is placed.
            style: IconButton.styleFrom(
              foregroundColor: p.onShell,
              disabledForegroundColor: p.shellMuted,
              fixedSize: const Size.square(RvmSize.tapMin),
              minimumSize: const Size.square(RvmSize.tapMin),
              padding: EdgeInsets.zero,
              iconSize: 22,
              shape: const CircleBorder(),
              side: ring <= 0
                  ? null
                  : BorderSide(
                      color: p.shellBorder
                          .withValues(alpha: p.shellBorder.a * ring)),
            ),
            icon: Icon(icon),
          ),
          if (badge)
            Positioned(
              right: 10,
              top: 10,
              child: IgnorePointer(
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: p.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.shell, width: 1.5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A pill on the shell — the signed-in role, a state (components.html
/// `.hero .pill`): 24 high, Inter 12/700, shell-surface-2 with on-shell
/// words; [good] is the yellow good-news pill with dark words (`.hero
/// .pill.good`, `.appbar .pill.good`: "On shift"); [strong] is the light
/// pill with shell words that leads a row (team.crm_lead's stage pill:
/// `background:var(--color-on-shell);color:var(--color-shell)`).
class TeamHeaderPill extends StatelessWidget {
  const TeamHeaderPill({
    super.key,
    required this.label,
    this.icon,
    this.good = false,
    this.strong = false,
  });

  final String label;
  final IconData? icon;
  final bool good;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = good
        ? (p.accent, p.onAccent)
        : strong
            ? (p.onShell, p.shell)
            : (p.shellSurface2, p.onShell);
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RvmRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          // Wraps between words; a word too long for the room at large
          // text shrinks (to its 100 % size at most) instead of breaking.
          Flexible(
            child: TeamFitText(label, style: RvmType.pill.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// The back button on the shell (components.html app-bar with-back): a 48
/// tap target with a 22 px on-shell chevron, "Back" to screen readers.
/// [TeamPageHeader] adds it when the route can pop.
class TeamHeaderBack extends StatelessWidget {
  const TeamHeaderBack({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: p.onShell,
        disabledForegroundColor: p.shellMuted,
        fixedSize: const Size.square(RvmSize.tapMin),
        minimumSize: const Size.square(RvmSize.tapMin),
        padding: EdgeInsets.zero,
        iconSize: 22,
      ),
      icon: const Icon(Icons.arrow_back_ios_new_rounded),
    );
  }
}
