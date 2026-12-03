import 'package:flutter/foundation.dart';

/// Tells the open Sales CRM screens that the server's numbers changed
/// (team_app, KP's call-form review).
///
/// Saving a call form changes the home counts (due today, missed, callbacks),
/// the bucket counts and the caller's performance scores. `router.go('/crm')`
/// keeps the home route alive, so its bloc would keep the numbers it loaded
/// before the call. [CrmHomeScreen] and the performance cards listen to this
/// bus and reload at once; a screen that is not mounted when the call is saved
/// loads fresh numbers the next time it opens.
///
/// One bus for the app, registered in `injection.dart`. Widgets read it through
/// `crmRefreshBusOrNull()`, so a screen pumped without the app's graph (a
/// widget test) simply does not listen.
class CrmRefreshBus extends ChangeNotifier {
  int _revision = 0;

  /// How many times a saved call asked the CRM to reload. A listener keeps the
  /// last revision it acted on, so one event never reloads a screen twice.
  int get revision => _revision;

  /// A call was saved: the counts and scores on the server are new.
  void callSaved() {
    _revision++;
    notifyListeners();
  }

  /// A lead was given to someone else (Reassign): the counts are new.
  void leadMoved() {
    _revision++;
    notifyListeners();
  }
}
