import 'dart:async';
import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// The one messenger every screen shares, so an error raised outside a screen's
/// own `BuildContext` (a bloc, a zone, the Flutter framework) can still reach the
/// person as a toast instead of a crash or a silent failure.
final rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// The root navigator's overlay. A toast inserted here sits ABOVE a modal
/// bottom sheet or dialog; a ScaffoldMessenger SnackBar sits below them and is
/// invisible while a form is open.
final rootNavigatorKey = GlobalKey<NavigatorState>();

String? _lastMessage;
DateTime? _lastAt;
_Toast? _toast;

/// How long a toast stays up.
const Duration _shownFor = Duration(seconds: 4);

/// Show a short, staff-readable message. Identical messages inside two seconds
/// are collapsed so one failed request cannot stack several toasts.
void showAppMessage(String message) {
  final text = message.trim();
  if (text.isEmpty) return;
  final now = DateTime.now();
  // The generic line is a last resort; one unexpected error can repeat every
  // frame. Keep it quiet for 30s instead of re-toasting it every two seconds.
  final window = text.startsWith('Something went wrong')
      ? const Duration(seconds: 30)
      : const Duration(seconds: 2);
  if (_lastMessage == text &&
      _lastAt != null &&
      now.difference(_lastAt!) < window) {
    return;
  }
  _lastMessage = text;
  _lastAt = now;

  // Inserting an OverlayEntry while the tree is being built/laid out makes
  // Flutter report "Build scheduled during frame". Defer to the end of the
  // frame when an error arrives mid-frame.
  final phase = SchedulerBinding.instance.schedulerPhase;
  if (phase == SchedulerPhase.persistentCallbacks ||
      phase == SchedulerPhase.midFrameMicrotasks) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _insertToast(text));
    WidgetsBinding.instance.scheduleFrame();
    return;
  }
  _insertToast(text);
}

void _insertToast(String text) {
  final overlay = rootNavigatorKey.currentState?.overlay;
  if (overlay == null) {
    // Startup: the navigator is not built yet; fall back to the messenger.
    final messenger = rootScaffoldMessengerKey.currentState;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
      ));
    return;
  }

  // A new message takes the old one's place: the old one leaves as the new
  // one arrives.
  _toast?.hide();
  final toast = _Toast(text);
  _toast = toast;
  toast.showOn(overlay);
}

/// One toast on the root overlay: shown, then hidden. Hiding plays its way
/// out, then takes it off the overlay (at once under reduce motion, or when
/// it is hidden before it was ever drawn).
class _Toast {
  _Toast(this.text);

  final String text;
  final GlobalKey<_ToastViewState> _view = GlobalKey();
  late final OverlayEntry _entry =
      OverlayEntry(builder: (_) => _ToastView(key: _view, toast: this));
  Timer? _timer;
  bool _inOverlay = false;
  bool _hidden = false;

  void showOn(OverlayState overlay) {
    overlay.insert(_entry);
    _inOverlay = true;
    _timer = Timer(_shownFor, hide);
  }

  void hide() {
    _timer?.cancel();
    if (_toast == this) _toast = null;
    if (_hidden) return;
    _hidden = true;
    final view = _view.currentState;
    if (view == null) {
      _remove();
    } else {
      view.leave();
    }
  }

  void _remove() {
    _timer?.cancel();
    if (!_inOverlay) return;
    _inOverlay = false;
    _entry
      ..remove()
      ..dispose();
  }
}

/// The toast (rvm-ds@1, team_app #156; build plan section 3). The kit has
/// no toast drawing ("needs design"), so it is built from the tokens like
/// the theme's snackbar: the inverse fill (`secondary`, light in dark mode)
/// with on-inverse words in body-sm (16.54:1), radius 12, the kit's
/// `shadow.md`. It slides up a little and fades in over 200 ms on the kit
/// easing (`motion.base`), and leaves the same way; under reduce motion it
/// appears and goes at once. It never takes a touch, and screen readers
/// announce it.
class _ToastView extends StatefulWidget {
  const _ToastView({super.key, required this.toast});

  final _Toast toast;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: RvmMotion.base,
  )..addStatusListener((status) {
      if (status == AnimationStatus.dismissed) widget.toast._remove();
    });
  late final Animation<double> _eased = CurvedAnimation(
    parent: _show,
    curve: RvmMotion.curve,
    reverseCurve: RvmMotion.curve.flipped,
  );
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero)
          .animate(_eased);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (RvmMotion.reduced(context)) {
      _show.value = 1;
    } else {
      _show.forward();
    }
  }

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  /// Plays the toast out; it leaves the overlay when the fade is done.
  /// Called from a timer or a new message, never during a build.
  void leave() {
    if (RvmMotion.reduced(context) || _show.value == 0) {
      widget.toast._remove();
    } else {
      _show.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final media = MediaQuery.of(context);
    // 28 above the keyboard (or the bottom), never past the status bar.
    final bottom = media.viewInsets.bottom + 28;
    final top = math.max(
        0.0,
        math.min(
            media.padding.top + RvmSpacing.sm, media.size.height - bottom));
    final toast = FadeTransition(
      opacity: _eased,
      child: SlideTransition(
        position: _slide,
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: RvmSpacing.md, vertical: RvmSpacing.s3),
              decoration: BoxDecoration(
                color: p.inverse,
                borderRadius: BorderRadius.circular(RvmRadius.md),
                boxShadow: RvmShadow.md,
              ),
              child: Text(
                widget.toast.text,
                textAlign: TextAlign.center,
                style: RvmType.bodySm.copyWith(color: p.onInverse),
              ),
            ),
          ),
        ),
      ),
    );
    return Positioned(
      left: RvmSpacing.md,
      right: RvmSpacing.md,
      top: top,
      bottom: bottom,
      child: IgnorePointer(
        // At its full size whenever it fits. A long message at large text
        // with the keyboard up would run off the top of the screen: then the
        // whole toast shrinks, evenly, until it fits.
        child: LayoutBuilder(
          builder: (context, box) => Align(
            alignment: Alignment.bottomCenter,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: SizedBox(width: box.maxWidth, child: toast),
            ),
          ),
        ),
      ),
    );
  }
}
