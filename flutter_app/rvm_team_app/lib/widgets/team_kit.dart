import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

/// Shared building blocks for the Team RVM design language: warm ivory canvas,
/// white cards with hairline sand borders, pill badges, soft icon tiles and
/// segmented controls. Every screen uses these so the app reads as one product.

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
    final bytes = await _fetchGuarded(url);
    if (bytes == null) return;
    if (_cache.length >= _maxCache) _cache.remove(_cache.keys.first);
    _cache[key] = bytes;
    if (mounted && token == _token) setState(() => _bytes = bytes);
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

/// A white card with the reference's 18px radius and hairline sand border.
class TeamCard extends StatelessWidget {
  const TeamCard({
    super.key,
    this.child,
    this.padding = const EdgeInsets.all(RvmSpacing.md),
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = RvmRadii.lg,
  });

  final Widget? child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(padding: padding, child: child);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: color ?? theme.cardColor,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: borderColor ?? theme.dividerColor),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Section heading: an optional leading dot, a title, an optional count badge,
/// a muted caption and a trailing action/link.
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

  /// Overrides the default 15px title style so narrow headers can keep the
  /// whole title visible next to a trailing action.
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: RvmSpacing.sm),
          ],
          Flexible(
            child: Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: titleStyle ??
                    text.titleMedium
                        ?.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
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
                  style: text.bodySmall?.copyWith(color: p.muted)),
            ),
          ],
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

// ── pills & badges ────────────────────────────────────────────────────────

enum TeamPillTone {
  neutral,
  clay,
  orange,
  success,
  warning,
  danger,
  info,

  /// The kit's inverse pill (components.html `.pill.inv`): the dark
  /// button's fill and words, light in dark mode.
  dark,

  /// On the shell: a translucent on-shell fill with on-shell words.
  onDark,

  /// The shell's own pill, the same in both themes: shell fill, on-shell
  /// words. For a light thumb on the shell (the selected on-dark segment).
  shell
}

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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg, border) = switch (tone) {
      TeamPillTone.neutral => (p.card, p.muted, p.line),
      // The kit's colour meanings (build plan 2.2 and 3, "Pills"): good is
      // the yellow tint with dark text, warning dark text with a yellow
      // outline, bad crimson on its tint, info grey, orange the primary
      // tint with dark text (never orange text). The full pill restyle is
      // build plan step 8.
      TeamPillTone.clay => (p.cardElevated, p.text, p.cardElevated),
      TeamPillTone.orange => (p.primaryTint, p.text, p.primaryTint),
      TeamPillTone.success => (p.successSoft, p.success, p.successSoft),
      TeamPillTone.warning => (p.warningSoft, p.warning, p.accent),
      TeamPillTone.danger => (p.dangerSoft, p.danger, p.dangerSoft),
      TeamPillTone.info => (p.infoSoft, p.info, p.infoSoft),
      TeamPillTone.dark => (p.inverse, p.onInverse, p.inverse),
      TeamPillTone.onDark => (
          Colors.white.withValues(alpha: 0.13),
          p.onShell,
          Colors.white.withValues(alpha: 0.10)
        ),
      TeamPillTone.shell => (p.shell, p.onShell, p.shell),
    };
    final textStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontSize: dense ? 9.5 : 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        );
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 7 : 9,
        vertical: dense ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          if (icon != null) ...[
            Icon(icon, size: dense ? 10 : 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(label, style: textStyle),
        ],
      ),
    );
  }
}

/// Soft rounded-square icon tile used in cards, quick actions and sheets.
class TeamIconBadge extends StatelessWidget {
  const TeamIconBadge({
    super.key,
    required this.icon,
    this.color,
    this.background,
    this.size = 40,
    this.iconSize = 19,
    this.radius = 12,
  });

  final IconData icon;
  final Color? color;
  final Color? background;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? context.palette.cardElevated,
        borderRadius: BorderRadius.circular(radius),
      ),
      child:
          Icon(icon, size: iconSize, color: color ?? context.palette.primary),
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

/// Initials avatar with the reference's warm gradient ring treatment.
class TeamAvatar extends StatelessWidget {
  const TeamAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.photoCacheKey,
    this.size = 44,
    this.background,
    this.foreground = RvmColors.white,
    this.rounded = false,
    this.radius = 14,
  });

  final String name;
  final String? photoUrl;

  /// The person + stored-photo stamp; see [SafePhoto.cacheKey].
  final String? photoCacheKey;
  final double size;
  final Color? background;
  final Color foreground;
  final bool rounded;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
    final url = photoUrl;
    final hasPhoto = url != null && url.isNotEmpty;
    final fallback = Text(
      initial,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: foreground,
            fontSize: size * 0.38,
            fontWeight: FontWeight.w700,
          ),
    );
    // One image path for every shape: SafePhoto. It swallows DNS/TLS/timeout
    // failures (issue13's Supabase host on issue22's profile screen) so the
    // fallback initial is always shown and nothing reaches the framework.
    if (!hasPhoto) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: rounded ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: rounded ? BorderRadius.circular(radius) : null,
          color: background ?? const Color(0xFFC67B5C),
        ),
        clipBehavior: rounded ? Clip.antiAlias : Clip.none,
        alignment: Alignment.center,
        child: fallback,
      );
    }
    final image = SafePhoto(
      url: url,
      fallback: fallback,
      width: size,
      height: size,
      cacheKey: photoCacheKey,
    );
    if (rounded) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          color: background ?? const Color(0xFFC67B5C),
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: image,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background ?? const Color(0xFFC67B5C),
      ),
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      child: ClipOval(child: image),
    );
  }
}

// ── controls ──────────────────────────────────────────────────────────────

/// Pill segmented control. Light by default; set [onDark] for the header
/// variant used on Time & Leave.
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final track = onDark ? Colors.white.withValues(alpha: 0.13) : p.card;
    final selected = onDark ? p.onShell : p.cardElevated;
    final selectedText = onDark ? p.shell : p.text;
    final unselectedText = onDark ? p.shellMuted : p.muted;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
            color: onDark ? Colors.white.withValues(alpha: 0.08) : p.line),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Flexible(
              flex: expand ? 1 : 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: i == selectedIndex ? selected : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium?.copyWith(
                          color: i == selectedIndex
                              ? selectedText
                              : unselectedText,
                          fontWeight: i == selectedIndex
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                      if (counts != null &&
                          i < counts!.length &&
                          counts![i].isNotEmpty) ...[
                        const SizedBox(width: 5),
                        TeamPill(
                          label: counts![i],
                          tone: onDark
                              ? (i == selectedIndex
                                  ? TeamPillTone.shell
                                  : TeamPillTone.onDark)
                              : (i == selectedIndex
                                  ? TeamPillTone.clay
                                  : TeamPillTone.neutral),
                          dense: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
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
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        color: color ?? context.palette.primary,
        backgroundColor: p.sand,
      ),
    );
  }
}

// ── rows and notices ──────────────────────────────────────────────────────

/// A soft notice block (device status, warnings, hints).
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
    final (bg, fg) = switch (tone) {
      TeamPillTone.warning => (p.warningSoft, p.warning),
      TeamPillTone.danger => (p.dangerSoft, p.danger),
      TeamPillTone.success => (p.successSoft, p.success),
      TeamPillTone.info => (p.infoSoft, p.info),
      // The kit's highlight card colour ("something needs the user"), which
      // follows dark mode; the old warm literals stayed light in dark mode,
      // under light text.
      TeamPillTone.orange => (p.primaryTint, p.primary),
      _ => (p.primaryTint, p.primary),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(RvmRadii.md),
        border: Border.all(color: fg.withValues(alpha: 0.14)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(title!,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: p.ink)),
                  const SizedBox(height: 2),
                ],
                Text(text,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: p.muted, height: 1.4)),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Label/value row used inside detail cards.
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child: Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: p.muted))),
          const SizedBox(width: RvmSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: valueColor ?? p.ink,
                    fontWeight: FontWeight.w600,
                    fontFeatures:
                        mono ? const [FontFeature.tabularFigures()] : null,
                    letterSpacing: mono ? 0.4 : null,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single metric tile: large value, unit and uppercase caption.
class TeamMetricTile extends StatelessWidget {
  const TeamMetricTile({
    super.key,
    required this.value,
    required this.label,
    this.tone,
    this.soft,
    this.unit,
    this.onTap,
  });

  final String value;
  final String label;
  final Color? tone;
  final Color? soft;
  final String? unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final toneColor = tone ?? p.text;
    final softColor = soft ?? p.cardElevated;
    return Material(
      color: softColor,
      borderRadius: BorderRadius.circular(RvmRadii.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RvmRadii.md),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(RvmRadii.md),
            border: Border.all(color: toneColor.withValues(alpha: 0.10)),
          ),
          child: Column(
            children: [
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(color: toneColor, fontSize: 20),
                  children: [
                    TextSpan(text: value),
                    if (unit != null)
                      TextSpan(
                        text: ' $unit',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: p.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 8.5,
                      letterSpacing: 0.5,
                      color: p.muted,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The large full-width pill button used for primary actions (Punch in, Save).
class TeamPrimaryButton extends StatelessWidget {
  const TeamPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.color,
    this.height = 54,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final double height;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fill = color ?? p.primary;
    final enabled = onPressed != null && !busy;
    // The content colour follows the fill, from the kit pairs: dark
    // on-primary on the orange (6.9:1; white would be 2.6:1), on-inverse on
    // the dark pill, and on any other fill a caller passes the light or dark
    // one of those that reads on it. Disabled is the kit's surface-2 with
    // text-muted (components.html `.btn[disabled]`), from the theme.
    final content = !enabled
        ? p.textMuted
        : fill == p.primary
            ? p.onPrimary
            : fill == p.inverse
                ? p.onInverse
                : _readableOn(fill, p.onShell, p.onPrimary);
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
            backgroundColor: fill, foregroundColor: content),
        child: busy
            // Busy disables the button, so the spinner sits on the theme's
            // disabled fill and takes its muted colour.
            ? SizedBox(
                width: 20,
                height: 20,
                child:
                    CircularProgressIndicator(strokeWidth: 2, color: content))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: content.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 15, color: content),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(label,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1)),
                ],
              ),
      ),
    );
  }
}

/// Whichever of [light] and [dark] has the higher WCAG contrast on [fill].
Color _readableOn(Color fill, Color light, Color dark) {
  double ratio(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (la > lb ? la + 0.05 : lb + 0.05) /
        (la > lb ? lb + 0.05 : la + 0.05);
  }

  return ratio(light, fill) >= ratio(dark, fill) ? light : dark;
}

/// A bottom-sheet body with the reference's title row and close button.
class TeamSheetHeader extends StatelessWidget {
  const TeamSheetHeader(
      {super.key, required this.title, this.icon, this.onClose, this.trailing});
  final String title;
  final IconData? icon;
  final VoidCallback? onClose;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (icon != null) ...[
          TeamIconBadge(icon: icon!, size: 34, iconSize: 17),
          const SizedBox(width: 10),
        ],
        Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        if (trailing != null) trailing!,
        if (onClose != null)
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 20),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}
