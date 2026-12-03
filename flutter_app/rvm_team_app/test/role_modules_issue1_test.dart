import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/auth/team_permissions.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/shell/tab_registry.dart';
import 'package:rvm_team_app/features/shell/tile_registry.dart';
import 'package:rvm_team_app/router/module_routes.dart';

/// Issue 1: the owner's table of who sees which staff module.
const _caps = EssCapabilities(
  tabs: ['home', 'inbox', 'wall', 'team', 'me'],
  sectionTime: true,
  sectionHelpdesk: true,
  sectionDocuments: true,
  sectionProfile: true,
  sectionWork: false,
  hasReports: false,
  directReports: 0,
  approvalsOwnReports: false,
  approvalsAnyRequest: false,
  approvalRequestTypes: [],
  hrScope: [],
  wallPost: true,
  wallAnnounce: false,
  wallModerate: false,
  pushEnabled: true,
  integrityRequired: false,
);

const _everyoneButModerationAndSocial = {
  TeamModule.fees,
  TeamModule.ops,
  TeamModule.desk,
  TeamModule.placement,
  TeamModule.scorecards,
  TeamModule.tasks,
  TeamModule.complaints,
};

Set<TeamModule> modulesFor(AppRole role,
        {bool attendance = false, Set<TeamModule> granted = const {}}) =>
    accessibleTeamModules(role: role, attendance: attendance, granted: granted);

const _moduleTileIds = {
  'tasks',
  'social',
  'ops',
  'fees',
  'scorecards',
  'desk',
  'placement',
  'complaints',
  'moderation',
  'crm',
};

List<String> workTilesFor(AppRole role,
        {bool attendance = false, Set<TeamModule> granted = const {}}) =>
    [
      for (final section in meSectionsFor(TeamViewer(
          role: role, attendance: attendance, caps: _caps, modules: granted)))
        if (section.title == 'Work')
          for (final tile in section.tiles)
            if (_moduleTileIds.contains(tile.id)) tile.id,
    ];

void main() {
  setUp(() async {
    await getIt.reset();
    // /crm/module's answer, so the CRM tile is not hidden by its strict
    // pre-answer state; the role rule still decides which roles keep it.
    final bloc = CrmModuleBloc(
      () async => const CrmModule(
        enabled: true,
        level: 'team_leader',
        winbackVisible: false,
        winbackCanManage: false,
        tabs: ['leads'],
        defaultTab: 'leads',
      ),
    );
    addTearDown(bloc.close);
    getIt.registerSingleton<CrmModuleBloc>(bloc);
    bloc.add(const CrmModuleLoadRequested());
    await bloc.stream
        .firstWhere((state) => state.status == CrmModuleStatus.ready);
  });

  tearDown(() => getIt.reset());

  group('each row of the issue 1 table', () {
    test('Admin Manager and Head of Operations', () {
      for (final role in [AppRole.adminManager, AppRole.hoo]) {
        expect(modulesFor(role), {
          TeamModule.fees,
          TeamModule.ops,
          TeamModule.desk,
          TeamModule.scorecards,
          TeamModule.complaints,
          TeamModule.tasks,
        });
        expect(workTilesFor(role),
            ['tasks', 'ops', 'fees', 'scorecards', 'desk', 'complaints']);
      }
    });

    test('Sales executive', () {
      // The CRM needs the server's switch and a CRM role (issue 1: sales
      // executive, CEO and Super Admin).
      expect(modulesFor(AppRole.salesExecutive), {TeamModule.tasks});
      expect(workTilesFor(AppRole.salesExecutive), ['tasks']);
      expect(modulesFor(AppRole.salesExecutive, granted: {TeamModule.crm}),
          {TeamModule.crm, TeamModule.tasks});
      expect(workTilesFor(AppRole.salesExecutive, granted: {TeamModule.crm}),
          ['tasks', 'crm']);
    });

    test('HR, and the HR Executive without the complaints desk', () {
      // COMPLAINT_ROLES excludes hr_executive (config/reportingPolicy.js is
      // not the source here: controllers/studentDeskComplaintsController.js).
      expect(modulesFor(AppRole.hr), {TeamModule.complaints, TeamModule.tasks});
      expect(workTilesFor(AppRole.hr), ['tasks', 'complaints']);
      expect(modulesFor(AppRole.hrExecutive), {TeamModule.tasks});
      expect(workTilesFor(AppRole.hrExecutive), ['tasks']);
    });

    test('Head of Placement, and the placement team from its team scope', () {
      expect(modulesFor(AppRole.hodPlacement),
          {TeamModule.placement, TeamModule.tasks});
      expect(workTilesFor(AppRole.hodPlacement), ['tasks', 'placement']);
      // The legacy role strings are not in config/roles.js: the placement
      // team is a team_scopes membership, so the app keeps the server answer.
      for (final role in [AppRole.placementHead, AppRole.placementExecutive]) {
        expect(modulesFor(role), {TeamModule.tasks});
        expect(modulesFor(role, granted: {TeamModule.placement}),
            {TeamModule.placement, TeamModule.tasks});
      }
    });

    test('Marketing and editors, including attendance-only logins', () {
      // `content_team` is the social media login (RVM App Plan 7.2).
      expect(modulesFor(AppRole.contentTeam),
          {TeamModule.social, TeamModule.tasks});
      expect(workTilesFor(AppRole.contentTeam), ['tasks', 'social']);
      final contentTabs = teamTabsFor(
          TeamViewer(role: AppRole.contentTeam, caps: _caps));
      expect([for (final tab in contentTabs) tab.id],
          ['home', 'tasks', 'social', 'wall', 'team', 'me']);
      expect(modulesFor(AppRole.unknown, attendance: true),
          {TeamModule.social, TeamModule.tasks});
      final tabs = teamTabsFor(
          TeamViewer(role: AppRole.unknown, attendance: true, caps: _caps));
      expect([for (final tab in tabs) tab.id],
          ['home', 'tasks', 'social', 'wall', 'team', 'me']);
    });

    test('an appointed moderator gets Moderation plus their role modules', () {
      expect(modulesFor(AppRole.hr, granted: {TeamModule.moderation}),
          {TeamModule.complaints, TeamModule.tasks, TeamModule.moderation});
      expect(workTilesFor(AppRole.hr, granted: {TeamModule.moderation}),
          ['tasks', 'complaints', 'moderation']);
    });

    test('CEO and Super Admin get everything except Moderation and Social', () {
      for (final role in [AppRole.ceo, AppRole.superAdmin]) {
        expect(modulesFor(role), _everyoneButModerationAndSocial);
        expect(workTilesFor(role), [
          'tasks',
          'ops',
          'fees',
          'scorecards',
          'desk',
          'placement',
          'complaints',
        ]);
        expect(modulesFor(role, granted: {TeamModule.crm}),
            {..._everyoneButModerationAndSocial, TeamModule.crm});
        // Social is the content team's, never a super user's, even when a
        // stale feature grant names them (RVM App Plan 6.1 and 7.2).
        expect(modulesFor(role, granted: {TeamModule.social}),
            _everyoneButModerationAndSocial);
      }
    });

    test('a CEO appointed a moderator gets Moderation too', () {
      expect(modulesFor(AppRole.ceo, granted: {TeamModule.moderation}),
          {..._everyoneButModerationAndSocial, TeamModule.moderation});
    });
  });

  group('the tabs each role sees', () {
    List<String> tabsFor(AppRole role,
            {bool attendance = false, Set<TeamModule> granted = const {}}) =>
        [
          for (final tab in teamTabsFor(TeamViewer(
              role: role,
              attendance: attendance,
              caps: _caps,
              modules: granted)))
            tab.id,
        ];

    test('the module tabs follow the table and the server CRM switch', () {
      expect(tabsFor(AppRole.adminManager),
          ['home', 'inbox', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.salesExecutive),
          ['home', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.salesExecutive, granted: {TeamModule.crm}),
          ['home', 'crm', 'tasks', 'wall', 'team', 'me']);
      // HR and the placement HOD are task participants too, so their Inbox
      // is shown; the HR Executive gets no complaints desk but keeps the Inbox.
      expect(tabsFor(AppRole.hr),
          ['home', 'inbox', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.hrExecutive),
          ['home', 'inbox', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.hodPlacement),
          ['home', 'inbox', 'tasks', 'wall', 'team', 'me']);
      // The CEO sets tasks; the Scheduler refuses to assign one to the CEO
      // (`TASK_ASSIGNEE_ROLES`), so there is no Inbox to show.
      expect(tabsFor(AppRole.ceo),
          ['home', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.ceo, granted: {TeamModule.crm}),
          ['home', 'crm', 'tasks', 'wall', 'team', 'me']);
      // The social media login gets the Social tab.
      expect(tabsFor(AppRole.contentTeam),
          ['home', 'tasks', 'social', 'wall', 'team', 'me']);
    });

    test('a role the table does not name keeps its team-scope modules, never CRM', () {
      final viewer = TeamViewer(
          role: AppRole.faculty,
          caps: _caps,
          modules: {TeamModule.tasks, TeamModule.crm, TeamModule.social});
      expect([for (final tab in teamTabsFor(viewer)) tab.id],
          ['home', 'inbox', 'tasks', 'social', 'wall', 'team', 'me']);
      expect(viewer.canUseModule(TeamModule.crm), isFalse);
      expect(viewer.canUseModule(TeamModule.social), isTrue);
    });

    test('CRM needs the server switch AND a CRM role', () {
      // The Scheduler's config/teamModules.js names sales_executive, CEO and
      // Super Admin. A server grant alone never opens the CRM for another
      // role, however the grant got there (a stale scope row, say).
      for (final role in [
        AppRole.salesExecutive,
        AppRole.ceo,
        AppRole.superAdmin,
      ]) {
        expect(modulesFor(role, granted: {TeamModule.crm}),
            contains(TeamModule.crm),
            reason: '$role gets the CRM with the server switch');
        expect(modulesFor(role), isNot(contains(TeamModule.crm)),
            reason: '$role has no CRM without the server switch');
      }
      for (final role in AppRole.values.where((role) => ![
            AppRole.salesExecutive,
            AppRole.ceo,
            AppRole.superAdmin,
          ].contains(role))) {
        expect(modulesFor(role, granted: {TeamModule.crm}),
            isNot(contains(TeamModule.crm)),
            reason: '$role never gets the CRM from the server alone');
      }
      // An attendance-only punch token never gets it, even if a switch says
      // so: the Scheduler refuses it on every CRM route.
      expect(
          modulesFor(AppRole.unknown,
              attendance: true, granted: {TeamModule.crm}),
          isNot(contains(TeamModule.crm)));
    });
  });

  group('finer role rules from the plan', () {
    test('the priority-task Inbox is only for roles that can be given a task',
        () {
      // Scheduler reportingPolicy.js: TASK_ASSIGNEE_ROLES is every role but
      // the CEO's; salesFence.js keeps /api/priority-tasks from sales.
      expect(TeamPermissions.forRole(AppRole.ceo).canSeePriorityTasks, isFalse);
      expect(
          TeamPermissions.forRole(AppRole.salesExecutive).canSeePriorityTasks,
          isFalse);
      // Legacy role strings have no Scheduler task rule, so no Inbox.
      for (final role in [
        AppRole.placementHead,
        AppRole.placementExecutive,
        AppRole.adminExecutive,
        AppRole.unknown,
      ]) {
        expect(TeamPermissions.forRole(role).canSeePriorityTasks, isFalse,
            reason: '$role is not a Scheduler task role');
      }
      for (final role in [
        AppRole.admin,
        AppRole.faculty,
        AppRole.superAdmin,
        AppRole.accountsAdmin,
        AppRole.hoo,
        AppRole.hod,
        AppRole.adminManager,
        AppRole.hr,
        AppRole.hrExecutive,
        AppRole.hodPlacement,
      ]) {
        expect(TeamPermissions.forRole(role).canSeePriorityTasks, isTrue,
            reason: '$role can be given a priority task');
      }
    });

    test('WFH is offered only when the server says so for this person', () {
      // `GET /me/capabilities` -> requests.types carries `offered`; HR's
      // per-employee allowance (in practice IT) is what sets it.
      EssCapabilities caps(List<Object?> types) => EssCapabilities.fromJson({
            'requests': {'types': types},
          });
      expect(
          caps([
            {'type': 'wfh', 'offered': true, 'unit': 'count', 'phase': 1}
          ]).wfhOffered,
          isTrue);
      expect(
          caps([
            {'type': 'wfh', 'offered': false, 'unit': 'count', 'phase': 1}
          ]).wfhOffered,
          isFalse);
      expect(caps(const []).wfhOffered, isFalse);
    });

    test('rupee figures are for the HoO, CEO and Super Admin only', () {
      for (final role in [
        AppRole.adminManager,
        AppRole.hr,
        AppRole.salesExecutive,
        AppRole.hodPlacement,
      ]) {
        expect(canSeeFeeFigures(role), isFalse, reason: '$role');
      }
      for (final role in [AppRole.hoo, AppRole.ceo, AppRole.superAdmin]) {
        expect(canSeeFeeFigures(role), isTrue, reason: '$role');
      }
    });

    test('an Admin Manager gets only their own scorecard', () {
      expect(canSeeBranchScorecards(AppRole.adminManager), isFalse);
      expect(canSeeCeoScorecard(AppRole.adminManager), isFalse);
      expect(canSeeTargets(AppRole.adminManager), isFalse);
      expect(canSeeBranchScorecards(AppRole.hoo), isTrue);
      expect(canSeeCeoScorecard(AppRole.hoo), isFalse);
      expect(canSeeBranchScorecards(AppRole.ceo), isTrue);
      expect(canSeeCeoScorecard(AppRole.ceo), isTrue);
      expect(canSeeTargets(AppRole.ceo), isTrue);
    });

    test('the CRM routes refuse every role but sales, the CEO and Super Admin',
        () {
      for (final role in [
        AppRole.salesExecutive,
        AppRole.ceo,
        AppRole.superAdmin,
      ]) {
        expect(roleBlockedLocation('/crm', role), isFalse, reason: '$role');
        expect(roleBlockedLocation('/crm/leads/7', role), isFalse,
            reason: '$role');
      }
      for (final role in [
        AppRole.faculty,
        AppRole.admin,
        AppRole.adminManager,
        AppRole.hoo,
        AppRole.hr,
        AppRole.hrExecutive,
        AppRole.hod,
        AppRole.accountsAdmin,
        AppRole.hodPlacement,
        AppRole.placementHead,
        AppRole.placementExecutive,
        AppRole.adminExecutive,
        AppRole.unknown,
      ]) {
        expect(roleBlockedLocation('/crm', role), isTrue, reason: '$role');
        expect(roleBlockedLocation('/crm/leads/7', role), isTrue,
            reason: '$role');
      }
    });

    test('the scorecard routes refuse the roles the plan leaves out', () {
      expect(roleBlockedLocation('/scorecards/branches', AppRole.adminManager),
          isTrue);
      expect(roleBlockedLocation('/scorecards/branches', AppRole.hoo), isFalse);
      expect(roleBlockedLocation('/scorecards/ceo', AppRole.hoo), isTrue);
      expect(roleBlockedLocation('/scorecards/ceo', AppRole.ceo), isFalse);
      expect(roleBlockedLocation('/scorecards/targets', AppRole.hoo), isTrue);
      expect(roleBlockedLocation('/scorecards/targets', AppRole.superAdmin),
          isFalse);
    });

    test('HR gets the phone approvals and security alerts', () {
      for (final role in [
        AppRole.hr,
        AppRole.superAdmin,
        AppRole.ceo,
      ]) {
        expect(canApprovePhones(role), isTrue, reason: '$role');
        expect(canSeeSecurityAlerts(role), isTrue, reason: '$role');
      }
      // The backend's ATTENDANCE_ADMIN_ROLES excludes HR Executive.
      expect(canApprovePhones(AppRole.hrExecutive), isFalse);
      expect(canSeeSecurityAlerts(AppRole.hrExecutive), isFalse);
      expect(canApprovePhones(AppRole.adminManager), isFalse);
      expect(canApprovePhones(AppRole.hoo), isFalse);
      expect(roleBlockedLocation('/security/phones', AppRole.adminManager),
          isTrue);
      expect(roleBlockedLocation('/security/alerts', AppRole.hr), isFalse);
    });

    test('the HR Me screen shows both security tiles', () {
      final ids = {
        for (final section
            in meSectionsFor(TeamViewer(role: AppRole.hr, caps: _caps)))
          for (final tile in section.tiles) tile.id,
      };
      expect(ids, containsAll(['security-phones', 'security-alerts']));
    });

    test('Tasks is never role-locked: everyone with a shoot sees it', () {
      for (final role in [
        AppRole.faculty,
        AppRole.hod,
        AppRole.admin,
        AppRole.hr,
        AppRole.hodPlacement,
      ]) {
        expect(modulesFor(role), contains(TeamModule.tasks), reason: '$role');
      }
    });
  });
}
