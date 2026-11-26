import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Publish a feedback-visibility flag without marking a listening widget dirty
/// in the middle of a build.
///
/// The shell mounts while the router is building its route, and its first load
/// (or its dispose on sign-out) publishes these flags. The overlay that listens
/// to them lives above the router, so a plain assignment there throws
/// "setState() or markNeedsBuild() called during build". Defer to after the
/// frame only while the framework is building; everywhere else keep the value
/// immediate.
void publishFeedbackFlag(ValueNotifier<bool> flag, bool value) {
  if (flag.value == value) return;
  if (SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks) {
    SchedulerBinding.instance.addPostFrameCallback((_) => flag.value = value);
    return;
  }
  flag.value = value;
}

/// True while a popup route (a dialog or a modal bottom sheet) is on screen.
/// The floating Feedback tab hides behind such a route (#153).
final ValueNotifier<bool> feedbackModalOpen = ValueNotifier<bool>(false);

/// True while the app shell is loading or showing its access error (#153).
final ValueNotifier<bool> feedbackShellBlocked = ValueNotifier<bool>(false);

/// True while VersionGate is forcing an update (#153).
final ValueNotifier<bool> feedbackVersionBlocked = ValueNotifier<bool>(false);

/// True once the ESS capabilities allow this person to send feedback (#153).
/// Set by the shell, which owns the capabilities answer; the overlay lives
/// above the router and cannot read the shell's `CapabilitiesBloc`.
final ValueNotifier<bool> feedbackSendEnabled = ValueNotifier<bool>(false);

/// Tracks popup routes so the floating tab never sits over a dialog or sheet.
class FeedbackModalObserver extends NavigatorObserver {
  int _open = 0;

  void _changed(int delta) {
    _open = (_open + delta).clamp(0, 1 << 30);
    feedbackModalOpen.value = _open > 0;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (route is PopupRoute) _changed(1);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (route is PopupRoute) _changed(-1);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    if (route is PopupRoute) _changed(-1);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute is PopupRoute) _changed(-1);
    if (newRoute is PopupRoute) _changed(1);
  }
}

final feedbackModalObserver = FeedbackModalObserver();
