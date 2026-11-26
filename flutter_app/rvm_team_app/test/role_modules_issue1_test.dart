import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/auth/team_permissions.dart';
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

const _everyoneButModeration = {
  TeamModule.fees,
  TeamModule.ops,
  TeamModule.desk,
  TeamModule.placement,
  TeamModule.scorecards,
  TeamModule.tasks,
  TeamModule.social,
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
      // The CRM is the server's switch (#161), not the role table.
      expect(modulesFor(AppRole.salesExecutive), {TeamModule.tasks});
      expect(workTilesFor(AppRole.salesExecutive), ['tasks']);
      expect(modulesFor(AppRole.salesExecutive, granted: {TeamModule.crm}),
          {TeamModule.crm, TeamModule.tasks});
      expect(workTilesFor(AppRole.salesExecutive, granted: {TeamModule.crm}),
          ['tasks', 'crm']);
    });

    test('HR', () {
      for (final role in [AppRole.hr, AppRole.hrExecutive]) {
        expect(modulesFor(role), {TeamModule.complaints, TeamModule.tasks});
        expect(workTilesFor(role), ['tasks', 'complaints']);
      }
    });

    test('Head of Placement and the placement team', () {
      for (final role in [
        AppRole.hodPlacement,
        AppRole.placementHead,
        AppRole.placementExecutive,
      ]) {
        expect(modulesFor(role), {TeamModule.placement, TeamModule.tasks});
        expect(workTilesFor(role), ['tasks', 'placement']);
      }
    });

    test('Marketing and editors, including attendance-only logins', () {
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

    test('CEO and Super Admin get everything except Moderation', () {
      for (final role in [AppRole.ceo, AppRole.superAdmin]) {
        expect(modulesFor(role), _everyoneButModeration);
        expect(workTilesFor(role), [
          'tasks',
          'social',
          'ops',
          'fees',
          'scorecards',
          'desk',
          'placement',
          'complaints',
        ]);
        expect(modulesFor(role, granted: {TeamModule.crm}),
            {..._everyoneButModeration, TeamModule.crm});
      }
    });

    test('a CEO appointed a moderator gets Moderation too', () {
      expect(modulesFor(AppRole.ceo, granted: {TeamModule.moderation}),
          {..._everyoneButModeration, TeamModule.moderation});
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
      expect(tabsFor(AppRole.hr), ['home', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.hodPlacement),
          ['home', 'tasks', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.ceo),
          ['home', 'inbox', 'tasks', 'social', 'wall', 'team', 'me']);
      expect(tabsFor(AppRole.ceo, granted: {TeamModule.crm}),
          ['home', 'crm', 'inbox', 'tasks', 'social', 'wall', 'team', 'me']);
    });

    test('a role the table does not name keeps its server switches', () {
      final viewer = TeamViewer(
          role: AppRole.faculty,
          caps: _caps,
          modules: {TeamModule.tasks, TeamModule.crm});
      expect([for (final tab in teamTabsFor(viewer)) tab.id],
          ['home', 'crm', 'inbox', 'tasks', 'wall', 'team', 'me']);
      expect(viewer.canUseModule(TeamModule.crm), isTrue);
    });

    test('CRM follows the server switch for every role, never a bare role', () {
      // #161: the server's module switch (and /crm/module) decide, so a Team
      // Lead, Branch Manager or Sales Head whose AppRole is not salesExecutive
      // still gets the CRM when the Scheduler lists it.
      for (final role in AppRole.values) {
        expect(modulesFor(role, granted: {TeamModule.crm}),
            contains(TeamModule.crm),
            reason: '$role gets the CRM from the server switch');
        expect(modulesFor(role), isNot(contains(TeamModule.crm)),
            reason: '$role has no CRM without the server switch');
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
