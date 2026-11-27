import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'team_buttons.dart';
import 'team_fit_text.dart';

// The kit buttons (TeamPrimaryButton among them) live in team_buttons.dart,
// the loading skeletons in team_skeleton.dart and the sheet and dialog
// helpers in team_overlays.dart; every screen that imports the kit gets
// them from here, and TeamFitText.
export 'team_buttons.dart';
export 'team_fit_text.dart';
export 'team_overlays.dart';
export 'team_skeleton.dart';

/// Shared building blocks of the Team RVM app on rvm-ds@1 (team_app #156;
/// kit components.html): white work area, soft grey cards with no border,
/// pills, icon boxes and the segmented tabs. Every colour comes from
/// `context.palette`; every screen uses these so the app reads as one
/// product.

// ── remote photos ─────────────────────────────────────────────────────────

/// A remote photo that can never crash the screen (issues 13 / 22).
///
/// `Image.network` / `NetworkImage` run inside Flutter's image pipeline, which
/// rethrows the socket error before it reaches `errorBuilder`. On a device
/// whose DNS hiccups for the storage host (a Supabase signed link), the
/// debugger stops on `SocketException: Failed host lookup …` and the framework
/// reports an image error — on the Work profile screen that looks like a crash.
///
/// Here the request is an ordinary `HttpClient` call inside try/catch: DNS,
/// TLS, timeout, an empty body or a non-200 every one of them simply means
/// "show the fallback". Nothing is ever thrown, so no debugger stop and no
/// framework error is possible.
class SafePhoto extends StatefulWidget {
  const SafePhoto({
    super.key,
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheKey,
  });

  final String url;
  final Widget fallback;
  final BoxFit fit;
  final double? width;
  final double? height;

  /// The person + stored-photo stamp. Two signed URLs for the same stored photo share
  /// this key, so refreshing a 5-minute link does not download the same bytes again.
  final String? cacheKey;

  @override
  State<SafePhoto> createState() => _SafePhotoState();
}

class _SafePhotoState extends State<SafePhoto> {
  /// Small in-memory cache so scrolling the Wall does not refetch avatars.
  static final Map<String, Uint8List> _cache = {};
  static const _maxCache = 60;
  static DateTime? _lastNetworkCheck;
  static bool _lastNetwork = true;

  Uint8List? _bytes;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SafePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      setState(() => _bytes = null);
      _load();
    }
  }

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  Future<void> _load() async {
    final url = widget.url;
    final token = ++_token;
    if (url.isEmpty) return;
    final key = widget.cacheKey ?? url;
    final cached = _cache[key];
    if (cached != null) {
      if (mounted && token == _token) setState(() => _bytes = cached);
      return;
    }
    // The ESS now sends the profile photo as a data URI, so the phone never
    // resolves or calls the storage host (issue13's first-install crash).
    if (url.startsWith('data:')) {
      final comma = url.indexOf(',');
      if (comma > 0) {
        try {
          final bytes = base64Decode(url.substring(comma + 1));
          if (bytes.isNotEmpty) {
            if (_cache.length >= _maxCache) _cache.remove(_cache.keys.first);
            _cache[key] = bytes;
            if (mounted && token == _token) setState(() => _bytes = bytes);
          }
        } catch (_) {
          // A malformed data URI keeps the fallback.
        }
      }
      return;
    }
    // A signed Supabase storage link is not fetched: the live photo host is
    // the one whose DNS lookup fails on staff phones ("Failed host lookup:
    // '….supabase.co'", OS error 7, the #22 Wall praise crash). Resolving it
    // throws inside dart:io even when the exception is caught, so the
    // debugger still stops and the log shows the crash. The initial is shown
    // instead; the ESS's own photo path sends a data URI, which is decoded
    // above without touching the host.
    if (_isSignedStorageUrl(url)) return;
    final bytes = await _fetchGuarded(url);
    if (bytes == null) return;
    if (_cache.length >= _maxCache) _cache.remove(_cache.keys.first);
    _cache[key] = bytes;
    if (mounted && token == _token) setState(() => _bytes = bytes);
  }

  /// True for the Supabase storage hosts the ESS signs photo links on. Their
  /// DNS lookup is what fails on the staff phones; a URL on one is never
  /// resolved here.
  static bool _isSignedStorageUrl(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    if (host.isEmpty) return false;
    return host == 'supabase.co' ||
        host.endsWith('.supabase.co') ||
        host == 'supabase.in' ||
        host.endsWith('.supabase.in');
  }

  /// Fetches the bytes and can NEVER let an error escape (issues 22/23).
  ///
  /// Three separate dart:io behaviours had to be removed, each of which turned
  /// a failing DNS lookup into an UNCAUGHT async error (the debugger then
  /// stops on `_NativeSocket.staggeredLookup` and the app freezes):
  ///   1. `request.close().timeout()` — abandoned the lookup future;
  ///   2. `client.close(force: true)` — aborted the in-flight lookup;
  ///   3. `HttpClient.connectionTimeout` — aborts the connect internally and
  ///      abandons the lookup the same way. So there is no timeout at all:
  ///      a hung lookup just never completes, and the fallback stays on screen
  ///      (nothing in the UI waits for it).
  /// On top of that the whole fetch runs in its own guarded zone, so even an
  /// internal dart:io future error with no listener lands in the handler below
  /// instead of the root zone / debugger.
  /// A fresh install can open a screen before the phone has a usable network,
  /// and a DNS failure for the photo host then looks like an app crash in the
  /// debugger (issue13). Skip the request while the interface is down and keep
  /// the initial; cached for a few seconds so a list of avatars is cheap.
  static Future<bool> _hasNetwork() async {
    final now = DateTime.now();
    final checked = _lastNetworkCheck;
    if (checked != null &&
        now.difference(checked) < const Duration(seconds: 5)) {
      return _lastNetwork;
    }
    try {
      final result = await Connectivity().checkConnectivity();
      _lastNetwork =
          result.isNotEmpty && result.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      // The plugin is an optimisation; a failure means "try the request".
      _lastNetwork = true;
    }
    _lastNetworkCheck = now;
    return _lastNetwork;
  }

  static Future<Uint8List?> _fetchGuarded(String url) {
    final done = Completer<Uint8List?>();
    void finish(Uint8List? value) {
      if (!done.isCompleted) done.complete(value);
    }

    runZonedGuarded(() async {
      HttpClient? client;
      try {
        if (!await _hasNetwork()) return;
        client = HttpClient();
        final request = await client.getUrl(Uri.parse(url));
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok) return;
        final builder = BytesBuilder(copy: false);
        await for (final chunk in response) {
          builder.add(chunk);
        }
        final bytes = builder.takeBytes();
        if (bytes.isNotEmpty) finish(bytes);
      } catch (_) {
        // Offline, NXDOMAIN, TLS, a bad URL: the fallback is the answer.
      } finally {
        finish(null);
        client?.close();
      }
    }, (_, __) {
      // An async error that escaped dart:io; swallow it and settle the future.
      finish(null);
    });

    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    // While loading (or after any failure) the fallback is shown at once, so
    // the avatar is never an empty circle.
    if (bytes == null) return widget.fallback;
    return Image.memory(
      bytes,
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => widget.fallback,
    );
  }
}

// ── layout ────────────────────────────────────────────────────────────────

/// A page with the standard ivory canvas. Pass [header] for the ironwood
/// banner used by top-level tabs, or [title] for the compact centered app bar
/// used by pushed screens.
class TeamScaffold extends StatelessWidget {
  const TeamScaffold({
    super.key,
    this.header,
    this.title,
    this.actions,
    this.leading,
    this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget? header;
  final String? title;
  final List<Widget>? actions;
  final Widget? leading;
  final Widget? body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      backgroundColor: p.canvas,
      appBar: header != null
          ? null
          : AppBar(
              title: title == null ? null : Text(title!),
              leading: leading,
              actions: actions,
            ),
      body: header == null
          ? body
          : Column(
              children: [
                header!,
                Expanded(child: body ?? const SizedBox.shrink()),
              ],
            ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}

/// The kit card variants (components.html `card`; README "Cards").
enum TeamCardVariant {
  /// `.card`: the soft grey surface, the default.
  surface,

  /// `.card.note`: the orange tint, "something needs the user" (README
  /// "Colours", primary-tint).
  highlight,

  /// `.card.good`: the yellow tint, good news only (paid, placed, on shift).
  goodNews,

  /// `.card.inverse`: the dark fill with on-secondary words (light in dark
  /// mode), e.g. Home's Sales CRM card.
  inverse,
}

/// A kit card (components.html `.card`; README "Cards: radius 18, soft grey,
/// no border, no shadow"): radius 18, padding 16, or 8 / 16 when [tight]
/// (`.card.tight`, a card of list rows).
///
/// [variant] picks the fill. [color] still overrides it and [borderColor]
/// still draws a 1 px edge for the callers that mark a state with one (CRM
/// home, marks, the outcome sheet); the kit card itself has neither. The
/// fill is a [Material], so a tap ripples on it (theme_lock_test.dart reads
/// its colour).
///
/// On the shell (a TeamShellScope: the summary block, the headers) the
/// surface card is the kit's `.hero .card`: shell-surface with on-shell
/// words and icons (`.hero{color:var(--color-on-shell)}`).
class TeamCard extends StatelessWidget {
  const TeamCard({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = RvmRadius.card,
    this.variant = TeamCardVariant.surface,
    this.tight = false,
  });

  final Widget? child;

  /// Defaults to 16 all round, or 8 / 16 when [tight].
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final TeamCardVariant variant;
  final bool tight;

  /// `.card` padding.
  static const padded = EdgeInsets.all(RvmSpacing.md);

  /// `.card.tight` padding.
  static const tightPadding =
      EdgeInsets.symmetric(horizontal: RvmSpacing.md, vertical: RvmSpacing.sm);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onShell = TeamShellScope.of(context) &&
        variant == TeamCardVariant.surface &&
        color == null;
    final fill = color ??
        switch (variant) {
          TeamCardVariant.surface => onShell ? p.shellSurface : p.surface,
          TeamCardVariant.highlight => p.primaryTint,
          TeamCardVariant.goodNews => p.accentTint,
          TeamCardVariant.inverse => p.inverse,
        };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor == null
          ? BorderSide.none
          : BorderSide(color: borderColor!),
    );
    Widget content = Padding(
        padding: padding ?? (tight ? tightPadding : padded), child: child);
    if (variant == TeamCardVariant.inverse && color == null) {
      content = _Recoloured(color: p.onInverse, child: content);
    } else if (onShell) {
      content = _Recoloured(color: p.onShell, child: content);
    }
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: fill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, customBorder: shape, child: content),
      ),
    );
  }
}

/// Words and icons on a dark card take [color]: on-secondary on the
/// inverse card (`.card.inverse{color:var(--color-on-secondary)}`),
/// on-shell on the shell card (`.hero .card`). The text theme, the default
/// text style and the icon theme below are re-coloured, so a child styled
/// from the theme reads on the dark fill.
class _Recoloured extends StatelessWidget {
  const _Recoloured({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(bodyColor: color, displayColor: color),
        iconTheme: theme.iconTheme.copyWith(color: color),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: color),
        child: IconTheme.merge(
          data: IconThemeData(color: color),
          child: child,
        ),
      ),
    );
  }
}

/// Section heading (components.html `.sect`): an h3 title (Outfit 18/22
/// 600), an optional leading dot, count pill and muted caption, and a
/// trailing action such as a text-sm button ("History"). The title wraps
/// between words at large text instead of being cut.
class TeamSectionHeader extends StatelessWidget {
  const TeamSectionHeader({
    super.key,
    required this.title,
    this.caption,
    this.count,
    this.trailing,
    this.padding = EdgeInsets.zero,
    this.dotColor,
    this.titleStyle,
  });

  final String title;
  final String? caption;
  final String? count;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final Color? dotColor;

  /// Overrides the kit h3 title so narrow headers can keep the whole title
  /// visible next to a trailing action.
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      // The title group and the trailing action share a line when they fit
      // (`.sect{justify-content:space-between}`); when they do not (large
      // text, a long title) the action moves under the title instead of
      // squeezing it to nothing.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: RvmSpacing.sm,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (dotColor != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: RvmSpacing.sm),
            ],
            // Whole words at large text: the title wraps between words,
            // and a word too long for the width shrinks (to its 100 % size
            // at most), instead of an ellipsis cutting it ("Celebra…" on
            // the Wall at 320 px and text x3).
            Flexible(
              child: TeamFitText(title,
                  style: titleStyle ?? RvmType.h3.copyWith(color: p.text)),
            ),
            if (count != null) ...[
              const SizedBox(width: RvmSpacing.sm),
              TeamPill(label: count!, tone: TeamPillTone.neutral),
            ],
            if (caption != null) ...[
              const SizedBox(width: RvmSpacing.sm),
              Flexible(
                child: Text(caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: p.textMuted)),
              ),
            ],
          ]),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ── pills & badges ────────────────────────────────────────────────────────

/// A pill's meaning (#156 "Colour meanings"; kit components.html `pill`;
/// build plan 3 "Pills").
enum TeamPillTone {
  /// `.pill`: surface-2 with text-coloured words.
  neutral,

  /// The old clay accent: the orange tint with text-coloured words (never
  /// orange words, README rule 2).
  clay,

  /// The orange tint with text-coloured words.
  orange,

  /// Good news (`.pill.good`): the yellow tint, dark words.
  success,

  /// Warning: dark words with a yellow outline (#156 "Colour meanings").
  warning,

  /// Bad (`.pill.badp`): crimson on its tint.
  danger,

  /// Information: the kit's grey (`info`) on surface-2.
  info,

  /// The kit's inverse pill (components.html `.pill.inv`): the dark
  /// button's fill and words, light in dark mode.
  dark,

  /// On the shell (`.hero .pill`): shell-surface-2 with on-shell words.
  onDark,

  /// The shell's own pill, the same in both themes: shell fill, on-shell
  /// words. For a light thumb on the shell (the selected on-dark segment).
  shell
}

/// A kit pill (components.html `.pill`): 24 high, 9 px sides, Inter 12/700,
/// fully rounded; [dense] is a smaller 20 high pill for counts and tight
/// cells (not a kit size). The fill and words follow [tone].
///
/// On the shell (a TeamShellScope) the neutral pill is the kit's `.hero
/// .pill` (shell-surface-2, on-shell words, as [TeamPillTone.onDark]) and
/// the good-news pill `.hero .pill.good` (the yellow with dark words).
class TeamPill extends StatelessWidget {
  const TeamPill({
    super.key,
    required this.label,
    this.tone = TeamPillTone.neutral,
    this.icon,
    this.dot = false,
    this.dense = false,
  });

  final String label;
  final TeamPillTone tone;
  final IconData? icon;
  final bool dot;
  final bool dense;

  /// `.pill{height:24px}`.
  static const height = 24.0;

  /// The [dense] pill's height.
  static const denseHeight = 20.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onShell = TeamShellScope.of(context);
    // (fill, words, edge). The edge is the fill (no visible border) except
    // for warning's yellow outline.
    final (bg, fg, edge) = switch (tone) {
      TeamPillTone.neutral when onShell => (
          p.shellSurface2,
          p.onShell,
          p.shellSurface2
        ),
      TeamPillTone.success when onShell => (p.accent, p.onAccent, p.accent),
      TeamPillTone.neutral => (p.surface2, p.text, p.surface2),
      TeamPillTone.clay => (p.primaryTint, p.text, p.primaryTint),
      TeamPillTone.orange => (p.primaryTint, p.text, p.primaryTint),
      TeamPillTone.success => (p.successSoft, p.success, p.successSoft),
      TeamPillTone.warning => (p.bg, p.text, p.accent),
      TeamPillTone.danger => (p.dangerTint, p.danger, p.dangerTint),
      TeamPillTone.info => (p.surface2, p.info, p.surface2),
      TeamPillTone.dark => (p.inverse, p.onInverse, p.inverse),
      TeamPillTone.onDark => (p.shellSurface2, p.onShell, p.shellSurface2),
      TeamPillTone.shell => (p.shell, p.onShell, p.shell),
    };
    final textStyle =
        (dense ? RvmType.pill.copyWith(fontSize: 11) : RvmType.pill)
            .copyWith(color: fg);
    return Container(
      constraints: BoxConstraints(minHeight: dense ? denseHeight : height),
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RvmRadius.full),
        border: Border.all(
            color: edge, width: tone == TeamPillTone.warning ? 1.5 : 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 13, color: fg),
            const SizedBox(width: 4),
          ],
          // Whole words before anything else: with too little room (a
          // narrow cell at large text) the label shrinks until its longest
          // word fits (to the 100 % size at most) and wraps between words
          // instead of overflowing or breaking one ("SALES EX/ECUTIVE").
          // With unbounded room (a FittedBox) it is one line.
          Flexible(child: TeamFitText(label, style: textStyle)),
        ],
      ),
    );
  }
}

/// The kit's icon box (components.html `.row .ic`): 40 square, radius 12,
/// surface-2, a 20 px icon in the text colour.
class TeamIconBadge extends StatelessWidget {
  const TeamIconBadge({
    super.key,
    required this.icon,
    this.color,
    this.background,
    this.size = 40,
    this.iconSize = RvmSize.iconMd,
    this.radius = RvmRadius.md,
  });

  final IconData icon;
  final Color? color;
  final Color? background;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The text colour, not the orange: an orange icon is 2.3:1 on
    // surface-2, under the 3:1 an icon needs (WCAG 1.4.11).
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? p.surface2,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: iconSize, color: color ?? p.text),
    );
  }
}

/// Refreshes a screen's person lists before their 300-second photo links expire
/// (issue #139, R2). The avatar cache keyed by person + `photo_updated_at` then
/// reuses the bytes, so the refresh does not redownload the same photo.
class PhotoLinkRefresher extends StatefulWidget {
  const PhotoLinkRefresher({
    super.key,
    required this.onRefresh,
    required this.child,
    this.interval = const Duration(minutes: 4),
  });

  final VoidCallback onRefresh;
  final Widget child;
  final Duration interval;

  @override
  State<PhotoLinkRefresher> createState() => _PhotoLinkRefresherState();
}

class _PhotoLinkRefresherState extends State<PhotoLinkRefresher> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted) widget.onRefresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// An avatar (components.html `.avatar`): the person's photo, or their
/// initials in Inter 800 on a disc.
///
/// On the shell (a TeamShellScope: the Team headers and summary block) the
/// disc is the kit's `.avatar`, on-shell with shell-coloured letters, the
/// same in both themes. The kit draws avatars only there; on the work area
/// that disc would vanish (on-shell is 1.0:1 on the grey card), so it takes
/// the work area's icon-box look instead (`.row .ic`: surface-2 with
/// text-coloured letters).
///
/// One initial by default; [twoInitials] shows the first letters of the
/// first and last words ("Rohit Kumar" -> "RK"), as the hand-drawn screens
/// do. The default stays one initial because tests pin it
/// (avatar_issue22_test.dart "R", profile_issue13_test.dart "T"); the
/// screens that are drawn with two opt in.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.photoCacheKey,
    this.size = 44,
    this.background,
    this.foreground,
    this.rounded = false,
    this.radius = 14,
    this.twoInitials = false,
  });

  final String name;
  final String? photoUrl;

  /// The person + stored-photo stamp; see [SafePhoto.cacheKey].
  final String? photoCacheKey;
  final double size;

  /// Defaults to the on-shell disc on the shell, surface-2 elsewhere.
  final Color? background;

  /// Defaults to shell-coloured letters on the shell, text elsewhere.
  final Color? foreground;
  final bool rounded;
  final double radius;
  final bool twoInitials;

  /// The letters [TeamAvatar] shows for [name]: the first character
  /// (grapheme, so a Hindi name keeps its whole first letter) of the first
  /// word, and with [two] also of the last word when there are two or more.
  static String initialsOf(String name, {bool two = false}) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    String first(String word) => word.characters.first.toUpperCase();
    if (!two || words.length < 2) return first(words.first);
    return first(words.first) + first(words.last);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final initials = initialsOf(name, two: twoInitials);
    final url = photoUrl;
    final hasPhoto = url != null && url.isNotEmpty;
    final onShell = TeamShellScope.of(context);
    final fill = background ?? (onShell ? p.onShell : p.surface2);
    final letters = foreground ?? (onShell ? p.shell : p.text);
    // `.avatar`: Inter 800 at the body size on a 48 disc (15 / 48); one
    // letter keeps the old, larger share of the disc. The disc does not
    // grow with the text size, so large text scales the letters down to
    // fit inside it instead of cutting them off.
    final fallback = Padding(
      padding: EdgeInsets.all(size * 0.14),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          initials,
          maxLines: 1,
          style: RvmType.body.copyWith(
            color: letters,
            fontSize: size * (initials.characters.length > 1 ? 15 / 48 : 0.38),
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
    // One image path for every shape: SafePhoto. It swallows DNS/TLS/timeout
    // failures (issue13's Supabase host on issue22's profile screen) so the
    // fallback initial is always shown and nothing reaches the framework.
    final child = hasPhoto
        ? SafePhoto(
            url: url,
            fallback: fallback,
            width: size,
            height: size,
            cacheKey: photoCacheKey,
          )
        : fallback;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: rounded ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: rounded ? BorderRadius.circular(radius) : null,
        color: fill,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: child,
    );
  }
}

// ── controls ──────────────────────────────────────────────────────────────

/// The kit's segmented tabs (components.html `tabs`): a pill track on the
/// soft grey with 4 px padding, equal tabs 40 high in Inter 14/700, and a
/// selected thumb on the white work area with the small shadow (`.tab.is-on`)
/// that SLIDES to the tapped tab (#156 "the sliding selected tab") in
/// 200 ms on the kit easing; under reduce motion it moves at once.
///
/// [onDark] is the variant for the shell (Requests and Approvals headers):
/// the track is shell-surface, the thumb on-shell with shell words, the
/// other tabs shell-muted. [expand] false sizes every tab to the widest
/// label instead of filling the width (the kit's tabs are equal,
/// `flex:1 1 0`).
///
/// Large text: when a label does not fit its tab at the user's text size,
/// every tab is drawn at one smaller size, the largest at which the widest
/// label fits, but never below the kit's 14 px; only past that is a label
/// ellipsized. So a label always shows letters (at 320 px and text x3 the
/// Feedback list's four labels drew nothing, #156 review), the tabs stay
/// alike, and each tab keeps a 40 px height and its whole slot as its tap
/// target.
class TeamSegmentedTabs extends StatelessWidget {
  const TeamSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.counts,
    this.onDark = false,
    this.expand = true,
  });

  final List<String> labels;
  final List<String>? counts;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool onDark;
  final bool expand;

  /// The sliding thumb's key, for tests.
  static const thumbKey = ValueKey('team-segmented-thumb');

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    final p = context.palette;
    final n = labels.length;
    final selected = selectedIndex.clamp(0, n - 1);
    final track = onDark ? p.shellSurface : p.surface;
    final thumb = onDark ? p.onShell : p.bg;
    final selectedText = onDark ? p.shell : p.text;
    // `.tab` words are the text colour whether selected or not; on the
    // shell the others are shell-muted.
    final otherText = onDark ? p.shellMuted : p.text;
    final duration = RvmMotion.of(context, RvmMotion.base);

    Widget segment(int i) {
      final on = i == selected;
      final count =
          counts != null && i < counts!.length && counts![i].isNotEmpty
              ? counts![i]
              : null;
      return Semantics(
        button: true,
        selected: on,
        inMutuallyExclusiveGroup: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: RvmSpacing.sm, vertical: RvmSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // The label keeps most of the room when a tab is tight
                  // and the count scales down.
                  Flexible(
                    flex: 3,
                    child: AnimatedDefaultTextStyle(
                      duration: duration,
                      curve: RvmMotion.curve,
                      style: RvmType.buttonMd
                          .copyWith(color: on ? selectedText : otherText),
                      child: Text(labels[i],
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  if (count != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: TeamPill(
                          label: count,
                          tone: onDark
                              ? (on ? TeamPillTone.shell : TeamPillTone.onDark)
                              : (on ? TeamPillTone.clay : TeamPillTone.neutral),
                          dense: true,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    // The thumb is a sibling under the row of tabs, a 1/n wide box that
    // AnimatedAlign slides from tab to tab.
    Widget body = Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            duration: duration,
            curve: RvmMotion.curve,
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * selected / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                key: thumbKey,
                decoration: BoxDecoration(
                  color: thumb,
                  borderRadius: BorderRadius.circular(RvmRadius.full),
                  boxShadow: onDark ? null : RvmShadow.sm,
                ),
              ),
            ),
          ),
        ),
        _EqualTabs(
          minScale: TeamFitBox.floorFor(context, RvmType.buttonMd.fontSize!),
          minHeight: 40,
          children: [for (var i = 0; i < n; i++) segment(i)],
        ),
      ],
    );
    if (!expand) body = IntrinsicWidth(child: body);
    return Container(
      padding: const EdgeInsets.all(RvmSpacing.xs),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(RvmRadius.full),
      ),
      child: body,
    );
  }
}

/// The row of segmented tabs: equal slots filling the width, every tab
/// drawn at one shared scale. The scale is 1 when every tab fits its slot;
/// otherwise the largest that fits the widest tab, but not below
/// [minScale] (the kit's 14 px under the user's text size). A tab is laid
/// out at its slot's width divided by the scale and at least [minHeight]
/// divided by it, so on screen it fills its slot and stays [minHeight]
/// high. It answers intrinsic sizes (the Security Center dialog measures
/// its content).
class _EqualTabs extends MultiChildRenderObjectWidget {
  const _EqualTabs({
    required this.minScale,
    required this.minHeight,
    required super.children,
  });

  final double minScale;
  final double minHeight;

  @override
  _RenderEqualTabs createRenderObject(BuildContext context) =>
      _RenderEqualTabs(minScale: minScale, minHeight: minHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderEqualTabs renderObject) {
    renderObject
      ..minScale = minScale
      ..minHeight = minHeight;
  }
}

class _EqualTabsParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualTabs extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _EqualTabsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EqualTabsParentData> {
  _RenderEqualTabs({required double minScale, required double minHeight})
      : _minScale = minScale,
        _minHeight = minHeight;

  double get minScale => _minScale;
  double _minScale;
  set minScale(double value) {
    if (value == _minScale) return;
    _minScale = value;
    markNeedsLayout();
  }

  double get minHeight => _minHeight;
  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  /// The scale the tabs are drawn at.
  double _scale = 1;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EqualTabsParentData) {
      child.parentData = _EqualTabsParentData();
    }
  }

  /// The widest tab's natural width.
  double _widest() {
    var widest = 0.0;
    var child = firstChild;
    while (child != null) {
      widest = math.max(widest, child.getMaxIntrinsicWidth(double.infinity));
      child = childAfter(child);
    }
    return widest;
  }

  double _scaleFor(double slot) {
    final widest = _widest();
    if (widest <= slot || widest <= 0) return 1;
    return math.max(_minScale, slot / widest);
  }

  double _width(BoxConstraints c) =>
      c.hasBoundedWidth ? c.maxWidth : childCount * _widest();

  BoxConstraints _inner(double slot, double s) => BoxConstraints(
      minWidth: slot / s, maxWidth: slot / s, minHeight: _minHeight / s);

  @override
  void performLayout() {
    final n = childCount;
    if (n == 0) {
      _scale = 1;
      size = constraints.smallest;
      return;
    }
    final width = _width(constraints);
    final slot = width / n;
    _scale = _scaleFor(slot);
    final inner = _inner(slot, _scale);
    var tallest = 0.0;
    var child = firstChild;
    while (child != null) {
      child.layout(inner, parentUsesSize: true);
      tallest = math.max(tallest, child.size.height);
      child = childAfter(child);
    }
    size = constraints.constrain(Size(width, tallest * _scale));
    var i = 0;
    child = firstChild;
    while (child != null) {
      (child.parentData! as _EqualTabsParentData).offset =
          Offset(slot * i++, (size.height - child.size.height * _scale) / 2);
      child = childAfter(child);
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final n = childCount;
    if (n == 0) return constraints.smallest;
    final width = _width(constraints);
    final slot = width / n;
    final s = _scaleFor(slot);
    final inner = _inner(slot, s);
    var tallest = 0.0;
    var child = firstChild;
    while (child != null) {
      tallest = math.max(tallest, child.getDryLayout(inner).height);
      child = childAfter(child);
    }
    return constraints.constrain(Size(width, tallest * s));
  }

  @override
  double computeMaxIntrinsicWidth(double height) => childCount * _widest();

  @override
  double computeMinIntrinsicWidth(double height) =>
      childCount * _widest() * _minScale;

  double _height(double width) {
    final n = childCount;
    if (n == 0) return 0;
    final slot = width.isFinite ? width / n : _widest();
    final s = _scaleFor(slot);
    var tallest = _minHeight / s;
    var child = firstChild;
    while (child != null) {
      tallest = math.max(tallest, child.getMaxIntrinsicHeight(slot / s));
      child = childAfter(child);
    }
    return tallest * s;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _height(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final child = firstChild;
    if (child == null) return null;
    final b = child.getDistanceToActualBaseline(baseline);
    if (b == null) return null;
    return (child.parentData! as _EqualTabsParentData).offset.dy + b * _scale;
  }

  Matrix4 _transformOf(RenderBox child) {
    final offset = (child.parentData! as _EqualTabsParentData).offset;
    return Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..multiply(Matrix4.diagonal3Values(_scale, _scale, 1));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    var child = firstChild;
    while (child != null) {
      final at = (child.parentData! as _EqualTabsParentData).offset;
      if (_scale == 1) {
        context.paintChild(child, offset + at);
      } else {
        final box = child;
        context.pushTransform(
          needsCompositing,
          offset + at,
          Matrix4.diagonal3Values(_scale, _scale, 1),
          (context, offset) => context.paintChild(box, offset),
        );
      }
      child = childAfter(child);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    var child = lastChild;
    while (child != null) {
      final box = child;
      final hit = result.addWithPaintTransform(
        transform: _transformOf(box),
        position: position,
        hitTest: (result, position) => box.hitTest(result, position: position),
      );
      if (hit) return true;
      child = childBefore(child);
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transformOf(child));
  }
}

/// A labelled field block used by the push screens: a tiny uppercase label
/// above the value or input.
class TeamFieldLabel extends StatelessWidget {
  const TeamFieldLabel(this.label, {super.key, this.trailing});
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: p.muted,
                  fontSize: 10.5,
                  letterSpacing: 0.7,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// A kit field (components.html `field`: text, dropdown, date, text-area):
/// the [label] above the box in Inter 13/16 700, the text colour, 6 px over
/// it (`.field{gap:6px}`, `.field>span`), and [child] under it, the
/// TextField or dropdown the theme draws as the kit's `.input` (56 high,
/// radius 16, the soft grey with a 1 px border). [child] has no label of its
/// own: [label] names it for screen readers too, on the field's own node,
/// so a button inside the field (the remark's microphone) keeps its own
/// node. A hint, a helper or an error line stays on the child's decoration.
///
/// The label wraps between words at large text, shrinking a word too long
/// for the width (to its 100 % size at most) instead of breaking it.
class TeamField extends StatelessWidget {
  const TeamField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  /// `.field{gap:6px}`: between the label and the box.
  static const labelGap = 6.0;

  /// The kit's chevron in a dropdown box (`.input` svg "M5 9l7 7 7-7", 18
  /// px).
  static const dropdownIcon = Icon(Icons.expand_more_rounded, size: 18);

  /// A dropdown's decoration: the theme's box with 16 above and below
  /// instead of 17, so it is 56 high like the text boxes (Material's dense
  /// dropdown button is 24 high where a line of body text is 22).
  static const dropdownDecoration = InputDecoration(
      contentPadding: EdgeInsets.symmetric(
          horizontal: RvmSpacing.md, vertical: RvmSpacing.md));

  /// From this share of a field's `maxLength` on, [limitCounter] shows.
  static const nearLimit = 0.9;

  /// A field's `buildCounter`: no counter while the words are well inside
  /// the field's `maxLength` (the kit's `.input` draws none), then, from
  /// nine tenths of it ([nearLimit]), the kit's caption in the muted
  /// colour under the box, "1800/2000", so a full field never stops the
  /// typing without a word (#156 review: with the counter hidden, the
  /// remark stopped at 2000 letters and the script answers at 300
  /// silently). Screen readers hear what is left, "200 characters
  /// remaining" (Material's words), read out as it changes while the field
  /// has the focus. The limit itself is the field's, as before.
  static Widget? limitCounter(
    BuildContext context, {
    required int currentLength,
    required int? maxLength,
    required bool isFocused,
  }) {
    final max = maxLength;
    if (max == null || max <= 0 || currentLength < (max * nearLimit).ceil()) {
      return null;
    }
    return Text(
      '$currentLength/$max',
      semanticsLabel: MaterialLocalizations.of(context)
          .remainingTextFieldCharacterCount(max - currentLength),
      style: RvmType.caption.copyWith(color: context.palette.textMuted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child:
              TeamFitText(label, style: RvmType.label.copyWith(color: p.text)),
        ),
        const SizedBox(height: labelGap),
        Semantics(label: label, child: child),
      ],
    );
  }
}

/// A thin progress bar: a text-coloured fill on the surface-2 track, fully
/// rounded. A new [value] slides the fill there in 200 ms on the kit easing
/// (at once under reduce motion); the first build shows the value as it is
/// (a fill-in on first view is #157's metric work, waiting on the CEO).
///
/// The default fill is the text colour, not the orange: the orange is
/// 2.30:1 on the surface-2 track, under the 3:1 a graphic needs (WCAG
/// 1.4.11; #156 review), the same reason the icon box lost its orange
/// icon. The kit has no progress bar; whether the orange should stay here
/// is a question for the designer. [color] still sets the fill.
class TeamProgressBar extends StatelessWidget {
  const TeamProgressBar(
      {super.key, required this.value, this.color, this.height = 5});
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ClipRRect(
      borderRadius: BorderRadius.circular(RvmRadius.full),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0, 1).toDouble()),
        duration: RvmMotion.of(context, RvmMotion.base),
        curve: RvmMotion.curve,
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          color: color ?? p.text,
          backgroundColor: p.surface2,
        ),
      ),
    );
  }
}

// ── rows and notices ──────────────────────────────────────────────────────

/// A notice block (device status, warnings, hints): a small kit card in
/// the tone's fill (no kit section of its own; the fills are the kit
/// card's: highlight, good news, the danger tint, surface), radius 16,
/// padding 12. The icon, title and words take a colour that reads on the
/// fill (orange is never small text or a thin icon on a light fill, README
/// rule 2): text-coloured, crimson for danger, on-inverse or on-shell on
/// the dark tones. Warning is the white card with the yellow outline (#156
/// "Colour meanings").
class TeamNotice extends StatelessWidget {
  const TeamNotice({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.tone = TeamPillTone.clay,
    this.title,
    this.trailing,
  });

  final String text;
  final IconData icon;
  final TeamPillTone tone;
  final String? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // (fill, edge, icon, title, words)
    final (bg, edge, ic, head, body) = switch (tone) {
      TeamPillTone.warning => (p.bg, p.accent, p.text, p.text, p.textMuted),
      TeamPillTone.danger => (
          p.dangerTint,
          null,
          p.danger,
          p.text,
          p.textMuted
        ),
      TeamPillTone.success => (p.accentTint, null, p.text, p.text, p.textMuted),
      TeamPillTone.info || TeamPillTone.neutral => (
          p.surface,
          null,
          p.textMuted,
          p.text,
          p.textMuted
        ),
      TeamPillTone.dark => (
          p.inverse,
          null,
          p.onInverse,
          p.onInverse,
          p.onInverse
        ),
      TeamPillTone.onDark || TeamPillTone.shell => (
          p.shellSurface,
          null,
          p.onShell,
          p.onShell,
          p.shellMuted
        ),
      // clay / orange: the highlight card ("something needs the user").
      TeamPillTone.clay || TeamPillTone.orange => (
          p.primaryTint,
          null,
          p.text,
          p.text,
          p.textMuted
        ),
    };
    return Container(
      padding: const EdgeInsets.all(RvmSpacing.s3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RvmRadius.lg),
        border: edge == null ? null : Border.all(color: edge, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: RvmSize.iconMd, color: ic),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!, style: RvmType.label.copyWith(color: head)),
                  const SizedBox(height: 2),
                ],
                Text(text, style: RvmType.bodySm.copyWith(color: body)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Label/value row used inside detail cards: the label in body-sm muted,
/// the value in body-sm 700 (JetBrains Mono for numbers that must line up,
/// [mono]; kit `.mono`).
class TeamInfoRow extends StatelessWidget {
  const TeamInfoRow(
      {super.key,
      required this.label,
      required this.value,
      this.valueColor,
      this.mono = false});
  final String label;
  final String value;
  final Color? valueColor;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final valueStyle = mono
        ? RvmType.mono.copyWith(fontSize: RvmType.bodySm.fontSize)
        : RvmType.bodySm.copyWith(fontWeight: FontWeight.w700);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: RvmSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Both sides wrap between words; at large text a word too long
          // for its half shrinks (to its 100 % size at most) instead of
          // breaking ("Accou/nt", "Farida/bad").
          Expanded(
              child: TeamFitText(label,
                  style: RvmType.bodySm.copyWith(color: p.textMuted))),
          const SizedBox(width: RvmSpacing.sm),
          Flexible(
            child: TeamFitText(
              value,
              textAlign: TextAlign.right,
              style: valueStyle.copyWith(color: valueColor ?? p.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// A kit list row (components.html `list` rows-in-card, `.row`): at least 56
/// high with 8 px above and below, an optional icon box ([TeamIconBadge]:
/// 40, radius 12, surface-2, a text-coloured icon), 12 px gaps, the [title]
/// in Inter 15/700 and an optional muted body-sm [subtitle] (or any
/// [subtitleWidget], e.g. a skeleton line while it loads), then [trailing]:
/// a switch, a pill, or by default the kit's muted chevron when the row
/// opens something ([onTap]).
///
/// Rows go in a [TeamListCard], which draws the 1 px border between them.
/// The title and subtitle wrap between words at large text, shrinking a
/// word too long for the room (to its 100 % size at most) instead of
/// breaking it. A tappable row is one button for screen readers.
class TeamListRow extends StatelessWidget {
  const TeamListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleStyle,
  });

  final String title;

  /// Merged over the title's Inter 15/700 (e.g. a line through a task
  /// that is done).
  final TextStyle? titleStyle;
  final String? subtitle;

  /// Shown instead of [subtitle].
  final Widget? subtitleWidget;
  final IconData? icon;

  /// Shown in the icon box's place instead of [icon]: an icon box of its
  /// own (a [TeamIconBadge] in another colour), an avatar.
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// `.row{min-height:56px}`.
  static const minHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final end = trailing ??
        (onTap == null
            ? null
            // `.row .end{color:var(--color-text-muted)}`, the 18 px chevron.
            : Icon(Icons.chevron_right_rounded, size: 18, color: p.textMuted));
    final sub = subtitleWidget ??
        (subtitle == null
            ? null
            : TeamFitText(subtitle!,
                style: RvmType.bodySm.copyWith(color: p.textMuted)));
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
        child: Row(
          children: [
            if (leading != null || icon != null) ...[
              leading ?? TeamIconBadge(icon: icon!),
              const SizedBox(width: RvmSpacing.s3),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TeamFitText(title,
                      style: RvmType.body
                          .copyWith(fontWeight: FontWeight.w700, color: p.text)
                          .merge(titleStyle)),
                  if (sub != null) sub,
                ],
              ),
            ),
            if (end != null) ...[
              const SizedBox(width: RvmSpacing.s3),
              end,
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(RvmRadius.md),
          child: row,
        ),
      ),
    );
  }
}

/// The kit's card of list rows (components.html `list` rows-in-card: a
/// `.card.tight`, 8 / 16 padding, each `.row` but the last with a 1 px
/// border under it). [rows] are usually [TeamListRow]s; a widget that is
/// several rows itself draws its own lines inside.
class TeamListCard extends StatelessWidget {
  const TeamListCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      tight: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++)
            i == rows.length - 1
                ? rows[i]
                : DecoratedBox(
                    decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: p.border))),
                    child: rows[i],
                  ),
        ],
      ),
    );
  }
}

/// A metric tile (no kit section of its own; built from the kit's parts,
/// team_app #156 plan step 19): a kit card (radius 18, no shadow) in the
/// fill of its [tone]'s meaning (#156 "Colour meanings": good news the
/// yellow tint, warning white with the 1.5 px yellow outline, bad the
/// crimson tint, information and the rest the soft grey), the [value] in
/// the kit's big numbers (Outfit 30/34 600, components.html `.stat b`) in
/// the text colour, crimson when bad, with an optional [unit] in the muted
/// caption, and the [label] in upper case in the caption under it (12/16
/// 600, muted). Left-aligned, as the kit's stats are.
///
/// It shows its value as it is: the count-up, JetBrains Mono digits and
/// "vs last period" are #157's metric tile, waiting on the CEO's approval.
/// [onTap] makes it a button.
class TeamMetricTile extends StatelessWidget {
  const TeamMetricTile({
    super.key,
    required this.value,
    required this.label,
    this.tone = TeamPillTone.neutral,
    this.unit,
    this.onTap,
  });

  final String value;
  final String label;

  /// The meaning, as a pill's: [TeamPillTone.success] good news,
  /// [TeamPillTone.warning], [TeamPillTone.danger] bad; the others grey.
  final TeamPillTone tone;
  final String? unit;
  final VoidCallback? onTap;

  /// The number: `.stat b`, Outfit 30/34 600.
  static final valueStyle = RvmType.stat;

  /// The label: `.cap`, Inter 12/16 600 (drawn in upper case).
  static final labelStyle = RvmType.caption;

  /// Around the number and the label.
  static const padding = EdgeInsets.all(RvmSpacing.s3);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // (fill, number, edge)
    final (fill, number, edge) = switch (tone) {
      TeamPillTone.success => (p.accentTint, p.text, null),
      TeamPillTone.warning => (p.bg, p.text, p.accent),
      TeamPillTone.danger => (p.dangerTint, p.danger, null),
      _ => (p.surface, p.text, null),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(RvmRadius.card),
      side:
          edge == null ? BorderSide.none : BorderSide(color: edge, width: 1.5),
    );
    return Material(
      color: fill,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  style: valueStyle.copyWith(color: number),
                  children: [
                    TextSpan(text: value),
                    if (unit != null)
                      TextSpan(
                        text: ' $unit',
                        style: labelStyle.copyWith(color: p.textMuted),
                      ),
                  ],
                ),
              ),
              TeamFitText(
                label.toUpperCase(),
                style: labelStyle.copyWith(color: p.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sheet's title row (rvm-ds@1, team_app #156; the kit has no sheet
/// drawing, so it is built from its parts, "needs design"): an optional
/// icon box (components.html `.row .ic`: 40, radius 12, surface-2), the
/// title as the h3 (wrapping between words at large text), an optional
/// [trailing] widget, and the close button when [onClose] is given: the
/// kit's tonal icon button (`.iconbtn.tonal`: a 48 px soft grey circle, the
/// README's 48 tap target) named for screen readers.
class TeamSheetHeader extends StatelessWidget {
  const TeamSheetHeader(
      {super.key, required this.title, this.icon, this.onClose, this.trailing});
  final String title;
  final IconData? icon;
  final VoidCallback? onClose;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        if (icon != null) ...[
          TeamIconBadge(icon: icon!),
          const SizedBox(width: RvmSpacing.s3),
        ],
        Expanded(
          child:
              TeamFitText(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (trailing != null) trailing!,
        if (onClose != null) ...[
          const SizedBox(width: RvmSpacing.sm),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
            style: IconButton.styleFrom(
              backgroundColor: p.surface,
              foregroundColor: p.text,
              minimumSize: const Size(RvmSize.tapMin, RvmSize.tapMin),
            ),
            icon: const Icon(Icons.close_rounded, size: RvmSize.iconMd),
          ),
        ],
      ],
    );
  }
}
