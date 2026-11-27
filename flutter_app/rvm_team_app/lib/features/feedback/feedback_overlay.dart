import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app_crash.dart';
import '../../app_feedback.dart';
import '../../bloc/team_auth_bloc.dart';
import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/team_kit.dart';
import 'feedback_visibility.dart';

/// The one floating Feedback control (#153), docked to the left edge at
/// mid-height and draggable vertically. It is not a FAB, so it stays clear of
/// the shell's bottom bar, the stacked Wall FABs, composers and save bars.
class FeedbackOverlay extends StatefulWidget {
  const FeedbackOverlay({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  @override
  State<FeedbackOverlay> createState() => _FeedbackOverlayState();
}

class _FeedbackOverlayState extends State<FeedbackOverlay> {
  static double? _savedTop;
  double? _top;

  /// True from the tap that starts opening the sheet until it closes. It
  /// stops a second tap (a fast double tap, or a tap just as the sheet
  /// starts) from opening a second sheet or touching a navigator that is
  /// mid-transition.
  bool _opening = false;

  static const _hiddenRoutes = {
    '/splash',
    '/login',
    '/forgot',
    '/feedback',
  };

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<TeamAuthBloc>().state;
    // The capabilities answer belongs to the shell below the router, so the
    // shell publishes the one flag this overlay needs (see feedback_visibility).
    return ListenableBuilder(
      listenable: Listenable.merge([
        feedbackSendEnabled,
        feedbackModalOpen,
        feedbackShellBlocked,
        feedbackVersionBlocked,
      ]),
      builder: (context, _) {
        final path = widget.router.routerDelegate.currentConfiguration.uri.path;
        final visible = auth.status == TeamAuthStatus.authenticated &&
            feedbackSendEnabled.value &&
            !_hiddenRoutes.contains(path) &&
            !feedbackModalOpen.value &&
            !feedbackShellBlocked.value &&
            !feedbackVersionBlocked.value;
        if (!visible) return widget.child;

        final size = MediaQuery.sizeOf(context);
        _top ??= _savedTop ?? (size.height * 0.42);
        final top = (_top ?? 0).clamp(80.0, size.height - 150);

        return Stack(
          children: [
            widget.child,
            Positioned(
              left: 0,
              top: top,
              child: _FeedbackTab(
                onTap: _opening ? null : _open,
                onDrag: (delta) {
                  setState(() {
                    _top = (top + delta).clamp(80.0, size.height - 150);
                    _savedTop = _top;
                  });
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _open() async {
    if (_opening || !mounted) return;
    // The tab is built in MaterialApp.router's builder (main.dart), above
    // the router's Navigator, so a sheet opened from the tab's context
    // finds no Navigator ("Navigator operation requested with a context
    // that does not include a Navigator", found by the #156 tab test). The
    // sheet goes on the router's own navigator, which carries the app's
    // theme.
    //
    // The Overlay's context is used, not the Navigator's key's context: it
    // is always a descendant of the Navigator, so Navigator.of() cannot
    // reach a null state in a release build (the null check crash reported
    // from a tap on this tab). A router with no navigator (a disposed app,
    // or a tap during teardown) simply does nothing.
    final navigator = widget.router.routerDelegate.navigatorKey.currentState;
    final sheetContext = navigator?.overlay?.context;
    if (sheetContext == null) return;
    _opening = true;
    try {
      await showTeamSheet<void>(
        context: sheetContext,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => FeedbackSheet(router: widget.router),
      );
    } catch (error, stack) {
      // The tab must never take the app down. A route or navigator that is
      // gone mid-transition is reported to Crashlytics and the tab returns
      // to its normal state.
      await CrashReporter.record(error, stack, reason: 'feedback:open');
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      } else {
        _opening = false;
      }
    }
  }
}

/// The Feedback tab (rvm-ds@1, team_app #156; no kit drawing, "needs
/// design"): a flat orange tab docked to the left edge, round on its free
/// side (`radius.full`), with the dark on-primary icon (6.90:1), lifted by
/// the kit's `shadow.md`.
///
/// Its fill is an open question for the designer (build plan section 10):
/// the kit has no style for a flat orange button (README rule 3 gives the
/// fade to orange buttons and lists flat primary only for icons, the active
/// tab, links on dark and the logo), the fade is each screen's one main
/// action (README rule 1) and this tab floats over every screen, and the
/// dark pill would be the kit's secondary button. Until the answer, it
/// stays the plan's flat orange tab (build plan section 4: "primary pill
/// tab with onPrimary icon, 48 tap").
///
/// The tab is drawn 48 wide and 64 high, and that is all it takes to touch
/// (README "Minimum tap target in the apps: 48"): no unseen strip beside it
/// catches the taps and drags meant for the screen. It still drags up and
/// down; a tap scales it to 0.97 like every kit button (none under reduce
/// motion), with no ripple. Focus draws a 2 px ring in the icon's colour,
/// as a focused fade button does.
class _FeedbackTab extends StatefulWidget {
  const _FeedbackTab({required this.onTap, required this.onDrag});

  /// Null while the sheet is opening, so a second tap does nothing.
  final VoidCallback? onTap;
  final ValueChanged<double> onDrag;

  /// The drawn tab, which is also its touch area.
  static const Size size = Size(RvmSize.tapMin, 64);

  @override
  State<_FeedbackTab> createState() => _FeedbackTabState();
}

class _FeedbackTabState extends State<_FeedbackTab> {
  final WidgetStatesController _states = WidgetStatesController();

  static const _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.horizontal(
      right: Radius.circular(RvmRadius.full),
    ),
  );

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Send feedback',
      child: GestureDetector(
        onVerticalDragUpdate: (details) => widget.onDrag(details.delta.dy),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            statesController: _states,
            splashFactory: NoSplash.splashFactory,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            child: TeamPressScale(
              statesController: _states,
              child: ValueListenableBuilder<Set<WidgetState>>(
                valueListenable: _states,
                builder: (context, states, icon) => Container(
                  width: _FeedbackTab.size.width,
                  height: _FeedbackTab.size.height,
                  decoration: ShapeDecoration(
                    color: p.primary,
                    shape: _shape,
                    shadows: RvmShadow.md,
                  ),
                  foregroundDecoration: states.contains(WidgetState.focused)
                      ? ShapeDecoration(
                          shape: _shape.copyWith(
                              side: BorderSide(color: p.onPrimary, width: 2)),
                        )
                      : null,
                  child: icon,
                ),
                child: Icon(
                  Icons.feedback_outlined,
                  size: RvmSize.iconMd,
                  color: p.onPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The feedback sheet: kind, message and one optional screenshot.
class FeedbackSheet extends StatefulWidget {
  const FeedbackSheet({super.key, required this.router});

  final GoRouter router;

  @override
  State<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends State<FeedbackSheet> {
  final _message = TextEditingController();
  AppFeedbackKind _kind = AppFeedbackKind.bug;
  AppFeedbackContext _context = const AppFeedbackContext();
  Uint8List? _screenshot;
  String _screenshotType = 'image/png';
  bool _busy = false;
  bool _picking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadContext() async {
    AppFeedbackContext context = AppFeedbackContext(
      screen: widget.router.routerDelegate.currentConfiguration.uri.toString(),
      platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
    );
    try {
      final pkg = await PackageInfo.fromPlatform();
      context = AppFeedbackContext(
        screen: context.screen,
        appVersion: pkg.version,
        buildNumber: pkg.buildNumber,
        platform: context.platform,
        osVersion: context.osVersion,
        deviceModel: context.deviceModel,
      );
    } catch (_) {}
    try {
      final device = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final info = await device.androidInfo;
        context = AppFeedbackContext(
          screen: context.screen,
          appVersion: context.appVersion,
          buildNumber: context.buildNumber,
          platform: context.platform,
          osVersion: '${info.version.release} (SDK ${info.version.sdkInt})',
          deviceModel: info.model,
        );
      }
    } catch (_) {}
    if (mounted) setState(() => _context = context);
  }

  Future<void> _pickScreenshot() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      final file = result?.files.single;
      final bytes = file?.bytes;
      if (bytes == null) return;
      final shrunk = await _shrink(bytes);
      if (!mounted) return;
      if (shrunk == null) {
        setState(
            () => _error = 'That image is too large. Choose a smaller one.');
        return;
      }
      setState(() {
        _screenshot = shrunk;
        _screenshotType = 'image/png';
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'The image could not be read.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Downscales a picked image until its PNG is at most 2 MB.
  Future<Uint8List?> _shrink(Uint8List bytes) async {
    for (final width in [1440, 1280, 1024, 800, 640]) {
      try {
        final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        frame.image.dispose();
        codec.dispose();
        if (data != null && data.lengthInBytes <= 2 * 1024 * 1024) {
          return data.buffer.asUint8List();
        }
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Future<void> _send() async {
    final message = _message.text.trim();
    if (message.length < 5) {
      setState(() => _error = 'Write at least 5 characters.');
      return;
    }
    if (message.length > 2000) {
      setState(() => _error = 'Keep it to 2,000 characters or fewer.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await getIt<EssRepository>().sendFeedback(
        kind: _kind,
        message: message,
        context: _context,
        screenshotBytes: _screenshot,
        contentType: _screenshotType,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showAppMessage('Thank you. Your feedback was sent.');
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.code == 'MODULE_NOT_INSTALLED'
            ? "Feedback isn't switched on yet."
            : failure.message;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not send. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final error = _error;
    return Padding(
      padding: EdgeInsets.only(
        left: RvmSpacing.lg,
        right: RvmSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + RvmSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeamSheetHeader(
              title: 'Send feedback',
              icon: Icons.feedback_outlined,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: RvmSpacing.md),
            TeamSegmentedTabs(
              labels: const ['Bug', 'Suggestion', 'Other'],
              selectedIndex: _kind.index,
              onChanged: (i) =>
                  setState(() => _kind = AppFeedbackKind.values[i]),
            ),
            const SizedBox(height: RvmSpacing.md),
            TextField(
              controller: _message,
              minLines: 4,
              maxLines: 8,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'What happened?',
                hintText: 'Tell us what went wrong or what would help.',
                alignLabelWithHint: true,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: RvmSpacing.sm),
            // The kit's outline and text buttons, which size themselves: the
            // theme's outlined button has an unbounded minimum width
            // (Size.fromHeight), so in a Row it threw "BoxConstraints forces
            // an infinite width" and the sheet never laid out (found with the
            // tab's #156 test). A Wrap lets both fit a 320 px phone at large
            // text.
            Wrap(
              spacing: RvmSpacing.sm,
              runSpacing: RvmSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TeamOutlineButton(
                  size: TeamButtonSize.md,
                  onPressed: _picking ? null : _pickScreenshot,
                  icon: _screenshot == null
                      ? Icons.add_photo_alternate_outlined
                      : Icons.check_circle_outline,
                  label: _picking
                      ? 'Reading…'
                      : _screenshot == null
                          ? 'Add a screenshot'
                          : 'Screenshot added',
                ),
                if (_screenshot != null)
                  TeamTextButton(
                    size: TeamButtonSize.md,
                    onPressed: () => setState(() => _screenshot = null),
                    label: 'Remove',
                  ),
              ],
            ),
            if (_context.summary.isNotEmpty) ...[
              const SizedBox(height: RvmSpacing.sm),
              Text(
                _context.summary,
                style: text.bodySmall?.copyWith(color: p.muted),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: RvmSpacing.sm),
              Text(error, style: text.bodyMedium?.copyWith(color: p.danger)),
            ],
            const SizedBox(height: RvmSpacing.md),
            TeamPrimaryButton(
              label: 'Send',
              icon: Icons.send_rounded,
              busy: _busy,
              onPressed: _busy ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}
