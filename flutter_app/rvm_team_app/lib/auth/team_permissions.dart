import 'package:domain/domain.dart';

import '../domain/ess_models.dart';
import '../router/module_routes.dart';

/// What a role may see and do in Team RVM, limited to what the Scheduler
/// backend actually serves today. Encoded from `Scheduler_Backend`:
///
/// - Priority tasks (the Inbox) are for the admin-level roles, minus the CEO:
///   in `config/reportingPolicy.js` the CEO only sets tasks and
///   `TASK_ASSIGNEE_ROLES` leaves the CEO out, so nobody can assign one to
///   them and the Inbox is hidden. A sales login is not admin-level, and its
///   workspace fence (`config/salesFence.js`) admits no `/api/priority-tasks`
///   route, so it has no Inbox either.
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

  /// The Scheduler's task participants (`config/reportingPolicy.js`,
  /// `TASK_ASSIGNEE_ROLES`): every staff role except the CEO. The CEO only
  /// sets tasks, so nobody can assign one to them. A sales login is left out
  /// too: the role is an assignee, but its workspace fence
  /// (`config/salesFence.js`) admits no `/api/priority-tasks` route.
  ///
  /// The legacy role strings are not in `config/roles.js`, so the Scheduler
  /// knows no task rule for them and they are left out as well.
  static bool _canBeSetATask(AppRole r) => switch (r) {
        AppRole.admin ||
        AppRole.faculty ||
        AppRole.superAdmin ||
        AppRole.accountsAdmin ||
        AppRole.hoo ||
        AppRole.hod ||
        AppRole.adminManager ||
        AppRole.hr ||
        AppRole.hrExecutive ||
        AppRole.hodPlacement =>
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
      canSeePriorityTasks: _canBeSetATask(role),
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
//   HR Executive                       tasks (the complaints desk refuses it)
//   Head of Placement                  placement, tasks
//   Placement team (team_scopes row)   placement, tasks, from the server list
//   Marketing and editors              social, tasks (attendance-only too)
//   Appointed community moderator      moderation, plus their own role's modules
//   CEO, Super Admin                   everything except moderation and social
//                                      (unless appointed a moderator)
//
// Social is only the content team's (RVM App Plan 7.2: Marketing and editors;
// 6.1 gives the CEO scorecards, targets and settings, not social). A CEO or
// super admin is not on the social team, so showing them the tab only led to
// the server's 403 MODULE_DENIED.
//
// The Sales CRM is the one exception (#161): the server's own CRM switch and
// level decide, so every role that the Scheduler opens `crm` for gets it (the
// Team Lead, Branch Manager and Sales Head are not all AppRole.salesExecutive).

const Set<TeamModule> _everythingButModerationAndSocial = {
  TeamModule.fees,
  TeamModule.ops,
  TeamModule.desk,
  TeamModule.placement,
  TeamModule.scorecards,
  TeamModule.tasks,
  TeamModule.complaints,
};

const Set<TeamModule> _contentTeamModules = {
  TeamModule.social,
  TeamModule.tasks,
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

// The Scheduler's COMPLAINT_ROLES is admin_manager, hoo, super_admin, ceo and
// hr; the HR Executive is deliberately outside it, so it gets Tasks only.
const Set<TeamModule> _hrModules = {
  TeamModule.complaints,
  TeamModule.tasks,
};

const Set<TeamModule> _hrExecutiveModules = {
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

/// The Sales CRM is for the sales executive login and for the CEO and Super
/// Admin, whose row is "everything except Moderation" (issue 1's table). The
/// Scheduler's own `config/teamModules.js` names the same three roles. No other
/// role gets the CRM, even if a stale `team_scopes`/`crm_scopes` row or the
/// server's feature list names it.
bool canUseCrmForRole(AppRole role) => switch (role) {
      AppRole.salesExecutive || AppRole.ceo || AppRole.superAdmin => true,
      _ => false,
    };

/// The modules issue 1 gives [role], or null when the table does not name it
/// (a teaching role, a plain admin, an unknown login). Those keep whatever the
/// Scheduler's own switches open, as before.
Set<TeamModule>? prescribedTeamModules(AppRole role) => switch (role) {
      AppRole.ceo || AppRole.superAdmin => _everythingButModerationAndSocial,
      AppRole.adminManager || AppRole.hoo => _adminManagerModules,
      AppRole.salesExecutive => _salesModules,
      // The social media login: Marketing (full access) and the editors. The
      // `social_role` split (marketing vs editor) is read from `/social/me`.
      AppRole.contentTeam => _contentTeamModules,
      AppRole.hr => _hrModules,
      AppRole.hrExecutive => _hrExecutiveModules,
      // The placement team is `hod_placement`, or any login with a
      // `team_scopes` placement row (config/teamModules.js + lib/appModules.js).
      // The legacy placement role strings are not in `config/roles.js`, so they
      // keep the Scheduler's answer instead of a table row of their own.
      AppRole.hodPlacement => _placementModules,
      _ => null,
    };

/// The modules [role] may use. [granted] is the Scheduler's own list
/// (`GET /api/me/features`); a role the table names ignores it except for
/// Moderation (only an appointed moderator has it) and the CRM (the server's
/// switch **and** a CRM role, [canUseCrmForRole]). A sign-in the table does not
/// name (a teaching role, say) keeps its server-granted modules, but never the
/// CRM without the role rule.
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
    // The CRM needs both: a CRM role (sales executive, CEO or Super Admin,
    // issue 1's table and the Scheduler's `config/teamModules.js`) and the
    // Scheduler's own switch (`granted`). The server's list alone must never
    // open it for faculty or any other role.
    if (!attendance &&
        canUseCrmForRole(role) &&
        granted.contains(TeamModule.crm))
      TeamModule.crm,
  };
  // An unnamed role's base is the Scheduler's list, which may carry a stale CRM
  // grant (an old team_scopes or crm_scopes row). The role rule wins.
  if (!canUseCrmForRole(role)) modules.remove(TeamModule.crm);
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
bool roleBlockedLocation(String location, AppRole role) {
  final perms = TeamPermissions.forRole(role);
  // The teaching screens are only offered to faculty and HOD (the app's
  // `canSeeFacultyWork`), and every `/work/batch/:id/...` screen is one of
  // them: a mark, an online roster, a remark.
  if (location == '/work/batches' ||
      location == '/work/my-day' ||
      location == '/work/indicators' ||
      location == '/work/week' ||
      location == '/work/tickets' ||
      location == '/work/raise-ticket' ||
      location.startsWith('/work/ticket/') ||
      location.startsWith('/work/shoot/') ||
      location.startsWith('/work/batch/')) {
    return !perms.canSeeFacultyWork;
  }
  // The whole Sales CRM, including a deep link or a notification: only the
  // roles the CEO's table gives it, never a server grant alone.
  if (location == '/crm' || location.startsWith('/crm/')) {
    return !canUseCrmForRole(role);
  }
  return switch (location) {
    '/scorecards/branches' => !canSeeBranchScorecards(role),
    '/scorecards/ceo' => !canSeeCeoScorecard(role),
    '/scorecards/targets' => !canSeeTargets(role),
    '/ops/fees-report' => !canSeeFeeFigures(role),
    '/security/phones' => !canApprovePhones(role),
    '/security/alerts' => !canSeeSecurityAlerts(role),
    // Faculty Development: FD_ROLES in config/facultyDevPolicy.js.
    '/work/hod' => !perms.canSeeHodWork,
    // The leaders' overview: LEADER_ROLES in the ESS policy/leaders.js.
    '/leaders' => role != AppRole.ceo && role != AppRole.superAdmin,
    // Every role may read its interview panel list; a sales login may not
    // reach the Scheduler route at all (its workspace fence).
    '/work/interviews' => !perms.canSeeInterviews,
    _ => false,
  };
}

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
