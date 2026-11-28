import 'package:flutter/widgets.dart';

/// Lets a tab's own screen ask the shell to switch tabs.
///
/// The shell keeps its selected tab in state under one `/home` route, so a tab
/// body has no Navigator entry to pop. The CRM home's back button uses this to
/// return to Home instead of letting Android close the app. It is null outside
/// the shell (a pushed route or a widget test pumped on its own).
///
/// Not to be confused with the kit's `TeamShellScope` (widgets/team_kit.dart),
/// which only tells a control whether it is drawn on the shell.
class TeamTabScope extends InheritedWidget {
  const TeamTabScope({
    super.key,
    required this.selectTab,
    required super.child,
  });

  /// Selects the shell tab with [id]. An unknown id changes nothing.
  final void Function(String id) selectTab;

  static TeamTabScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TeamTabScope>();

  @override
  bool updateShouldNotify(TeamTabScope oldWidget) => false;
}
