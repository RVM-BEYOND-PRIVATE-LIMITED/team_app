import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'states.dart';
import 'team_kit.dart';

/// Why a screen cannot be used right now (team_app #50, item 12).
enum BlockedReason {
  /// The module is switched off for everyone.
  moduleOff(
    icon: Icons.toggle_off_outlined,
    title: 'Not switched on yet',
    message: 'This part of Team RVM is switched off for now.',
  ),

  /// The module is on only for the people in its pilot.
  pilotOnly(
    icon: Icons.science_outlined,
    title: 'In pilot',
    message: 'Only the people in the pilot can use this for now.',
  ),

  /// The module works only while the person is punched in.
  notPunchedIn(
    icon: Icons.fingerprint,
    title: 'Punch in first',
    message: 'Punch in for today to use this.',
  ),

  /// The module works only inside the person's shift.
  outsideShift(
    icon: Icons.schedule_outlined,
    title: 'Outside your shift',
    message: 'The Sales CRM is open only during your shift. '
        'Tell HR if this is wrong.',
  ),

  /// This sign-in is not on the phone HR bound to the employee.
  deviceNotBound(
    icon: Icons.phone_disabled_outlined,
    title: 'This phone is not approved',
    message: 'Ask HR to approve this phone, then try again.',
  ),

  /// The lead belongs to another caller (Scheduler `CRM_NOT_YOUR_LEAD`).
  notOwner(
    icon: Icons.person_off_outlined,
    title: 'Another caller has this lead',
    message:
        'Look it up by its full number to open it, or ask the Team Leader.',
  ),

  /// This build is older than the minimum version the server accepts.
  updateRequired(
    icon: Icons.system_update_alt,
    title: 'Update required',
    message: 'This version of Team RVM is no longer supported. '
        'Please update to continue.',
  ),

  /// The server refused because too many requests came too quickly: any 429
  /// ([TooManyRequestsFailure]), e.g. the Scheduler's `RATE_LIMITED`
  /// (middleware/punchCodeLimiter.js) and `INTAKE_RATE_LIMITED`
  /// (controllers/intakeController.js), or the ESS's `RATE_LIMITED`.
  ///
  /// Its own message names no length of wait: the waits differ (fifteen
  /// minutes for `INTAKE_RATE_LIMITED`, an hour for `INTAKE_ATTEMPTS`, a
  /// lock-out's own time for `LOCKED`), and only the server's message knows
  /// which. A screen that has the failure passes its message as
  /// [BlockedState.message].
  rateLimited(
    icon: Icons.hourglass_top_outlined,
    title: 'Please wait a little',
    message: 'There were too many tries in a short time. '
        'Wait a while, then try again.',
  );

  const BlockedReason({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;
}

/// The blocked reason a failed request stands for, or null when the failure
/// is an error to show as one (team_app #50, item 12).
///
/// A module route's 404 `NOT_FOUND` ([ModuleUnavailableFailure]) is
/// [BlockedReason.moduleOff]. The server sends one body for "switched off"
/// and "not in the pilot" on purpose, so [BlockedReason.pilotOnly] is never
/// inferred from a reply. Any 429 ([TooManyRequestsFailure]), whatever its
/// code, is [BlockedReason.rateLimited]. Only the server's own message names
/// the real wait (it may be an hour), so a screen that has the failure passes
/// `failure.message` as [BlockedState.message]; the reason's own message
/// names no length of wait. Not punched in waits for its server code
/// (Scheduler_Backend#175).
BlockedReason? blockedReasonFor(Object? failure) => switch (failure) {
      ModuleUnavailableFailure() => BlockedReason.moduleOff,
      TooManyRequestsFailure() => BlockedReason.rateLimited,
      ForbiddenFailure(code: 'CRM_NOT_PUNCHED_IN') ||
      ForbiddenFailure(code: 'NOT_PUNCHED_IN') =>
        BlockedReason.notPunchedIn,
      ForbiddenFailure(code: 'CRM_OUTSIDE_SHIFT') ||
      ForbiddenFailure(code: 'OUTSIDE_SHIFT') =>
        BlockedReason.outsideShift,
      ForbiddenFailure(code: 'DEVICE_APPROVAL_PENDING') =>
        BlockedReason.pilotOnly,
      ForbiddenFailure(code: 'DEVICE_NOT_BOUND') =>
        BlockedReason.deviceNotBound,
      ForbiddenFailure(code: 'SESSION_SUPERSEDED') => BlockedReason.notOwner,
      ForbiddenFailure(code: 'CRM_NOT_YOUR_LEAD') => BlockedReason.notOwner,
      ForbiddenFailure(code: 'CRM_NO_ACCESS') ||
      ForbiddenFailure(code: 'CRM_ACCESS_DENIED') ||
      ForbiddenFailure(code: 'CRM_LEVEL_REQUIRED') =>
        BlockedReason.pilotOnly,
      _ => null,
    };

/// The one blocked screen, whatever the reason (team_app #50, item 12):
/// an icon, a title, what to do, and at most one action. It fills the space
/// it is given and scrolls rather than overflow on a small phone or with large
/// text.
///
/// rvm-ds@1 (team_app #156, build plan step 10): the kit's centred state
/// ([TeamStateFrame], components.html `.center`): the reason's icon in a
/// 64 px circle, the title as the h2 and the message in muted body-sm (the
/// team.crm_lead empty state's `h2` and `.p.muted.sm`), and the action as
/// the full-width orange fade (`team.cmp.BlockedState` C01: button
/// primary-lg, `btn btn-block btn-primary`), between the frame's 16 px
/// sides. The blocked screen stands in for the whole screen, so its action
/// is that screen's one main action (README rule 1).
class BlockedState extends StatelessWidget {
  const BlockedState({
    super.key,
    required this.reason,
    this.message,
    this.actionLabel,
    this.actionIcon = Icons.refresh,
    this.onAction,
  });

  final BlockedReason reason;

  /// Replaces the reason's own message, e.g. to name the version to update to.
  final String? message;

  /// The action's label; no label, no action.
  final String? actionLabel;
  final IconData actionIcon;

  /// Null shows the action disabled, e.g. while a check is running.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final label = actionLabel;
    return Material(
      color: p.bg,
      child: TeamStateFrame(
        icon: reason.icon,
        children: [
          TeamFitText(reason.title,
              textAlign: TextAlign.center, style: text.headlineSmall),
          TeamFitText(
            message ?? reason.message,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: p.textMuted),
          ),
          if (label != null)
            TeamFadeButton(
              label: label,
              icon: actionIcon,
              block: true,
              onPressed: onAction,
            ),
        ],
      ),
    );
  }
}
