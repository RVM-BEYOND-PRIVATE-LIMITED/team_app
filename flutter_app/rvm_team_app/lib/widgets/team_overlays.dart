import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'team_kit.dart';

/// The rvm-ds@1 sheets and dialogs (team_app #156; build plan section 3 and
/// step 11). The kit draws neither (no `sheet` or `dialog` section in
/// components.html): their look comes from the tokens and the theme
/// (core_ui app_theme.dart `bottomSheetTheme`, `dialogTheme`), their motion
/// from README "Motion" ("Bottom sheets: 320 ms"). Flagged "needs design".

/// Flutter's own default for a sheet that is not scroll-controlled
/// (material/bottom_sheet.dart `_defaultScrollControlDisabledMaxHeightRatio`,
/// private there).
const double _sheetMaxHeightRatio = 9.0 / 16.0;

/// Opens a modal bottom sheet the rvm-ds@1 way: [showModalBottomSheet] with
/// the same arguments, opening and closing in 320 ms (README "Bottom sheets:
/// 320 ms"; [RvmMotion.sheet]), and at once under reduce motion.
///
/// Every argument passes straight through, [isDismissible] and [enableDrag]
/// among them, so a sheet that closes by its own button only
/// (`isDismissible: false, enableDrag: false`, e.g. Appearance) keeps doing
/// so. Flutter shows the theme's drag handle only on a sheet that drags
/// (bottom_sheet.dart: `showDragHandle ?? (enableDrag && theme)`), so a
/// button-only sheet shows none: no handle promises a gesture the sheet
/// refuses.
///
/// The sheet's curve is Flutter's own: the 3.35.7 modal sheet eases with
/// `Easing.legacyDecelerate` (cubic-bezier(0, 0, .2, 1)) whatever
/// [AnimationStyle.curve] says. It is an ease-out like the kit's
/// cubic-bezier(.2, .8, .2, 1).
Future<T?> showTeamSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  String? barrierLabel,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = false,
  double scrollControlDisabledMaxHeightRatio = _sheetMaxHeightRatio,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  bool? requestFocus,
}) =>
    showModalBottomSheet<T>(
      context: context,
      builder: builder,
      backgroundColor: backgroundColor,
      barrierLabel: barrierLabel,
      elevation: elevation,
      shape: shape,
      clipBehavior: clipBehavior,
      constraints: constraints,
      barrierColor: barrierColor,
      isScrollControlled: isScrollControlled,
      scrollControlDisabledMaxHeightRatio: scrollControlDisabledMaxHeightRatio,
      useRootNavigator: useRootNavigator,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      useSafeArea: useSafeArea,
      routeSettings: routeSettings,
      transitionAnimationController: transitionAnimationController,
      anchorPoint: anchorPoint,
      sheetAnimationStyle: RvmMotion.sheet(context),
      requestFocus: requestFocus,
    );

/// Opens a dialog the rvm-ds@1 way: [showDialog] with the same arguments,
/// fading in and out in 200 ms on the kit easing ([RvmMotion.dialog]), at
/// once under reduce motion. Its look is the theme's (`dialogTheme`); its
/// actions are [TeamDialogActions].
Future<T?> showTeamDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
  bool fullscreenDialog = false,
  bool? requestFocus,
}) =>
    showDialog<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      barrierLabel: barrierLabel,
      useSafeArea: useSafeArea,
      useRootNavigator: useRootNavigator,
      routeSettings: routeSettings,
      anchorPoint: anchorPoint,
      traversalEdgeBehavior: traversalEdgeBehavior,
      fullscreenDialog: fullscreenDialog,
      requestFocus: requestFocus,
      animationStyle: RvmMotion.dialog(context),
    );

/// A dialog's actions in kit buttons, for `AlertDialog(actions: [...])`:
/// the text button that backs out ([TeamTextButton]) and the confirming
/// pill: the dark pill ([TeamDarkButton]), or the crimson fade
/// ([TeamDangerButton]) when the action deletes, removes or cannot be undone
/// ([destructive]; README "danger (crimson): errors, missed, delete"). Both
/// are the kit's secondary size (`btn-md`, 44; README "44 secondary") and
/// scale on press like every kit button.
///
/// Side by side at the dialog's end; when they do not fit (a narrow phone,
/// large text) they stack, the confirming one last, nearest the thumb.
///
/// [cancelLabel] defaults to the platform's "Cancel"
/// ([MaterialLocalizations.cancelButtonLabel]); [onCancel] defaults to
/// closing the dialog. No kit drawing: flagged "needs design".
class TeamDialogActions extends StatelessWidget {
  const TeamDialogActions({
    super.key,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel,
    this.onCancel,
    this.destructive = false,
    this.busy = false,
  });

  final String confirmLabel;

  /// Null shows the confirming button disabled (e.g. a form not yet valid).
  final VoidCallback? onConfirm;
  final String? cancelLabel;
  final VoidCallback? onCancel;
  final bool destructive;

  /// Shows the confirming button's spinner and disables both.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final cancel = TeamTextButton(
      label: cancelLabel ?? MaterialLocalizations.of(context).cancelButtonLabel,
      size: TeamButtonSize.md,
      onPressed: busy ? null : (onCancel ?? () => Navigator.of(context).pop()),
    );
    final confirm = destructive
        ? TeamDangerButton(
            label: confirmLabel,
            size: TeamButtonSize.md,
            busy: busy,
            onPressed: onConfirm,
          )
        : TeamDarkButton(
            label: confirmLabel,
            size: TeamButtonSize.md,
            busy: busy,
            onPressed: onConfirm,
          );
    return OverflowBar(
      alignment: MainAxisAlignment.end,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: RvmSpacing.sm,
      overflowSpacing: RvmSpacing.sm,
      children: [cancel, confirm],
    );
  }
}
