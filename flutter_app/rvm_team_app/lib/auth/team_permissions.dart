import 'package:domain/domain.dart';

import '../domain/ess_models.dart';
import '../router/module_routes.dart';

/// What a role may see and do in Team RVM, limited to what the Scheduler
/// backend actually serves today. Encoded from `Scheduler_Backend`:
///
/// - Priority tasks read = `requireRole(admin)` → admin, super_admin,
///   admin_manager, hoo, ceo (admin's inheritors). NOT hr, faculty, hod.
/// - Faculty work (batches + student attendance) = `hasRole(faculty)`; a HOD
///   inherits faculty. The `GET /api/batches` reply is filtered server-side to
///   the caller's own batches for faculty.
/// - Interviews = open to any authenticated caller (the reply is empty unless
///   the caller is on a panel).
/// - Sales Executive = fenced to its own workspace (`SALES_WORKSPACE_PATHS` in
///   `middleware/auth.js`: `/api/sales-dialer`, `/api/me`,
///   `/api/users/change-password`, `/api/hr/my-attendance`). Everything else
///   answers 403 `SALES_WORKSPACE_ONLY`, so the priority-task Inbox, interviews
///   and branch announcements are hidden for it (team_app #50, item 4).
class TeamPermissions {
  const TeamPermissions({
    required this.role,
    required this.canSeePriorityTasks,
    required this.canSeeFacultyWork,
    required this.canSeeInterviews,
    required this.canSeeHodWork,
    required this.canWriteHod,
    required this.canSeeInbox,
    required this.canSeeAnnouncements,
  });

  final AppRole role;
  final bool canSeePriorityTasks;
  final bool canSeeFacultyWork;
  final bool canSeeInterviews;

  /// Faculty Development (`/api/hod/*`) — HOD, HoO, super admin, CEO.
  final bool canSeeHodWork;

  /// May fill Faculty Development sheets (risk logs, comments, verdicts) —
  /// FD_WRITE_ROLES = HOD, super admin, CEO. The HoO only oversees.
  final bool canWriteHod;

  /// The Inbox tab: priority tasks, or a teaching role's batch attendance.
  /// Both are Scheduler reads outside the sales workspace.
  final bool canSeeInbox;

  /// Branch announcements (Scheduler `GET /api/announcements`) on Home.
  final bool canSeeAnnouncements;

  static bool _adminLevel(AppRole r) => switch (r) {
        AppRole.admin ||
        AppRole.superAdmin ||
        AppRole.adminManager ||
        AppRole.hoo ||
        AppRole.ceo ||
        AppRole.accountsAdmin =>
          true,
        _ => false,
      };

  factory TeamPermissions.forRole(AppRole role) {
    final faculty = role == AppRole.faculty || role == AppRole.hod;
    final hod = role == AppRole.hod ||
        role == AppRole.hoo ||
        role == AppRole.superAdmin ||
        role == AppRole.ceo;
    final hodWrite = role == AppRole.hod ||
        role == AppRole.superAdmin ||
        role == AppRole.ceo;
    final salesOnly = role == AppRole.salesExecutive;
    return TeamPermissions(
      role: role,
      canSeePriorityTasks: _adminLevel(role),
      canSeeFacultyWork: faculty,
      canSeeInterviews: !salesOnly,
      canSeeHodWork: hod,
      canWriteHod: hodWrite,
      canSeeInbox: !salesOnly,
      canSeeAnnouncements: !salesOnly,
    );
  }
}

// ── Staff modules by role (issue 1) ───────────────────────────────────────
//
// The owner's table: which modules each kind of staff sign-in may see. The
// server switch still protects every module route; this is the app's side of
// the same rule, so a role never sees a tile or tab the rules do not give it.
//
//   Admin Manager, Head of Operations  fees, ops, desk, scorecards, complaints,
//                                      tasks
//   Sales executive                    tasks
//   HR                                 complaints, tasks
//   Head of Placement / placement team placement, tasks
//   Marketing and editors              social, tasks (attendance-only too)
//   Appointed community moderator      moderation, plus their own role's modules
//   CEO, Super Admin                   everything except moderation (unless
//                                      appointed a moderator)
//
// The Sales CRM is the one exception (#161): the server's own CRM switch and
// level decide, so every role that the Scheduler opens `crm` for gets it (the
// Team Lead, Branch Manager and Sales Head are not all AppRole.salesExecutive).

const Set<TeamModule> _everythingButModeration = {
  TeamModule.fees,
  TeamModule.ops,
  TeamModule.desk,
  TeamModule.placement,
  TeamModule.scorecards,
  TeamModule.tasks,
  TeamModule.social,
  TeamModule.complaints,
};

const Set<TeamModule> _adminManagerModules = {
  TeamModule.fees,
  TeamModule.ops,
  TeamModule.desk,
  TeamModule.scorecards,
  TeamModule.complaints,
  TeamModule.tasks,
};

const Set<TeamModule> _salesModules = {
  TeamModule.tasks,
};

const Set<TeamModule> _hrModules = {
  TeamModule.complaints,
  TeamModule.tasks,
};

const Set<TeamModule> _placementModules = {
  TeamModule.placement,
  TeamModule.tasks,
};

const Set<TeamModule> _attendanceModules = {
  TeamModule.social,
  TeamModule.tasks,
};

/// The modules issue 1 gives [role], or null when the table does not name it
/// (a teaching role, a plain admin, an unknown login). Those keep whatever the
/// Scheduler's own switches open, as before.
Set<TeamModule>? prescribedTeamModules(AppRole role) => switch (role) {
      AppRole.ceo || AppRole.superAdmin => _everythingButModeration,
      AppRole.adminManager || AppRole.hoo => _adminManagerModules,
      AppRole.salesExecutive => _salesModules,
      AppRole.hr || AppRole.hrExecutive => _hrModules,
      AppRole.hodPlacement ||
      AppRole.placementHead ||
      AppRole.placementExecutive =>
        _placementModules,
      _ => null,
    };

/// The modules [role] may use. [granted] is the Scheduler's own list
/// (`GET /api/me/features`); a role the table names ignores it except for
/// Moderation (only an appointed moderator has it) and the CRM (#161: the
/// server's switch and level decide, whatever the app role). A sign-in the
/// table does not name (a teaching role, say) keeps its server-granted modules.
///
/// An attendance-only sign-in has no portal role and the Scheduler refuses its
/// punch token on the modules route, so it is treated as Marketing/Editors:
/// Social and Tasks (issue 1). It never gets the CRM.
Set<TeamModule> accessibleTeamModules({
  required AppRole role,
  required bool attendance,
  required Set<TeamModule> granted,
}) {
  final base = attendance
      ? _attendanceModules
      : (prescribedTeamModules(role) ?? granted);
  final modules = {
    ...base,
    // My Tasks carries the shoots, and the plan gives shoots to everyone who
    // is tagged (RVM App Plan 6.1 and 7.5), so Tasks is never role-locked.
    TeamModule.tasks,
    // Moderation is never part of a role's own modules: only a person the
    // server appoints as a moderator gets it, in addition to their role's.
    if (granted.contains(TeamModule.moderation)) TeamModule.moderation,
    // The CRM is the server's decision (#161). A named role's table does not
    // open it by itself, and no app role may close it once the Scheduler's
    // switch lists it for the person.
    if (!attendance && granted.contains(TeamModule.crm)) TeamModule.crm,
  };
  return modules;
}

// ── Role rules that are finer than a module (RVM App Plan 6.1–6.6) ────────

/// Rupee figures in Operations and the scorecards: Admin Managers see counts
/// only; the Head of Operations, CEO and Super Admin see the money (6.3, 6.4).
bool canSeeFeeFigures(AppRole role) => switch (role) {
      AppRole.hoo || AppRole.ceo || AppRole.superAdmin => true,
      _ => false,
    };

/// Every Admin Manager's scorecard side by side (6.1, 6.4): HoO, CEO and
/// Super Admin. An Admin Manager sees only their own branch card.
bool canSeeBranchScorecards(AppRole role) => switch (role) {
      AppRole.hoo || AppRole.ceo || AppRole.superAdmin => true,
      _ => false,
    };

/// The CEO card, targets and settings (6.1, 6.4).
bool canSeeCeoScorecard(AppRole role) =>
    role == AppRole.ceo || role == AppRole.superAdmin;

bool canSeeTargets(AppRole role) =>
    role == AppRole.ceo || role == AppRole.superAdmin;

/// Attendance administration (registered phones, security alerts): mirrors
/// Scheduler_Backend `config/hrPolicy.js` ATTENDANCE_ADMIN_ROLES — HR, the CEO
/// and a super admin. HR Executive is deliberately excluded by the backend,
/// which answers 403 ATTENDANCE_OVERRIDE_DENIED; the app must not offer the
/// screen or call `/hr/attendance-admin/device-requests` for it.
bool canAdministerAttendance(AppRole? role) => switch (role) {
      AppRole.hr || AppRole.ceo || AppRole.superAdmin => true,
      _ => false,
    };

/// New-phone approvals and the security alerts (6.6), on the same backend gate.
bool canApprovePhones(AppRole role) => canAdministerAttendance(role);

bool canSeeSecurityAlerts(AppRole role) => canAdministerAttendance(role);

/// True when [location] is one of the finer role-only screens above and
/// [role] may not open it. The router sends such a location to `/home`, like a
/// module the person does not have.
bool roleBlockedLocation(String location, AppRole role) => switch (location) {
      '/scorecards/branches' => !canSeeBranchScorecards(role),
      '/scorecards/ceo' => !canSeeCeoScorecard(role),
      '/scorecards/targets' => !canSeeTargets(role),
      '/security/phones' => !canApprovePhones(role),
      '/security/alerts' => !canSeeSecurityAlerts(role),
      _ => false,
    };

/// Who is looking: what every tab, Home card and Me tile rule reads
/// (team_app #50, item 6).
class TeamViewer {
  TeamViewer({
    required this.role,
    this.attendance = false,
    this.caps,
    this.modules = const {},
  }) : perms = TeamPermissions.forRole(role);

  final AppRole role;

  /// An attendance-only sign-in: a punch token with no portal role, which the
  /// Scheduler accepts only on the punch routes.
  final bool attendance;

  /// The ESS capabilities, once they have loaded.
  final EssCapabilities? caps;

  /// The staff modules the Scheduler opened for this sign-in (team_app #50,
  /// item 6). Empty before the first answer and when nothing is open, which is
  /// how every screen looked before modules existed.
  final Set<TeamModule> modules;

  final TeamPermissions perms;

  /// The modules this viewer may actually use: the role table (issue 1) on
  /// top of the Scheduler's own switches.
  Set<TeamModule> get accessibleModules => accessibleTeamModules(
        role: role,
        attendance: attendance,
        granted: modules,
      );

  bool canUseModule(TeamModule module) => accessibleModules.contains(module);
}

/// The badges this sign-in may give. The server holds the same list and refuses
/// a reserved badge from anybody else, so hiding it here is a courtesy, not the
/// permission itself (KP, issue 24 follow-up).
List<PraiseBadge> awardablePraiseBadges(
    List<PraiseBadge> badges, AppRole role) {
  final wire = appRoleWire(role);
  return badges
      .where((badge) =>
          badge.awardedBy.isEmpty ||
          (wire != null && badge.awardedBy.contains(wire)))
      .toList(growable: false);
}
