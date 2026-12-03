import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/auth/team_permissions.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/shell/tab_registry.dart';
import 'package:rvm_team_app/features/shell/tile_registry.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/router/module_routes.dart';

/// team_app #50, item 6: the tab, Home-card and Me-tile registries draw
/// exactly what the hand-written shell, Home and Me drew before, for every role
/// and both kinds of sign-in. The only change is the sales role (item 4).
EssCapabilities _caps({
  List<String> tabs = const ['home', 'inbox', 'wall', 'team', 'me'],
  List<String> hrScope = const [],
  bool anyRequest = false,
  bool feedbackReview = false,
  bool wfh = true,
}) =>
    EssCapabilities(
      tabs: tabs,
      sectionTime: true,
      sectionHelpdesk: true,
      sectionDocuments: true,
      sectionProfile: true,
      sectionWork: false,
      hasReports: false,
      directReports: 0,
      approvalsOwnReports: false,
      approvalsAnyRequest: anyRequest,
      approvalRequestTypes: const [],
      hrScope: hrScope,
      wallPost: true,
      wallAnnounce: false,
      wallModerate: false,
      pushEnabled: true,
      integrityRequired: false,
      feedbackReview: feedbackReview,
      requestTypes: wfh
          ? const [
              LeaveBalanceType(
                  type: 'wfh',
                  offered: true,
                  unit: 'count',
                  phase: 1,
                  used: 0,
                  pending: 0)
            ]
          : const [],
    );

final _capsCases = <EssCapabilities>[
  _caps(),
  _caps(tabs: const []),
  _caps(tabs: const ['home', 'me']),
  _caps(tabs: const ['inbox']),
  _caps(hrScope: const ['documents']),
  _caps(anyRequest: true),
];

// ── The shell, Home and Me as they were written before the registries ───────

Set<TeamModule> _accessible(AppRole role, bool attendance) =>
    accessibleTeamModules(
        role: role, attendance: attendance, granted: const {});

List<(String, IconData)> _tabsBefore(
    AppRole role, bool attendance, EssCapabilities caps) {
  const all = ['home', 'inbox', 'wall', 'team', 'me'];
  final teaching = TeamPermissions.forRole(role).canSeeFacultyWork;
  final allowed = caps.tabs.isEmpty ? all : caps.tabs;
  final modules = _accessible(role, attendance);
  final entries = [
    if (allowed.contains('home')) ('Home', Icons.home_outlined),
    if (modules.contains(TeamModule.crm)) ('CRM', Icons.support_agent_outlined),
    if (!attendance &&
        allowed.contains('inbox') &&
        (teaching || TeamPermissions.forRole(role).canSeePriorityTasks))
      (
        teaching ? 'Attendance' : 'Inbox',
        teaching ? Icons.fact_check_outlined : Icons.inbox_outlined
      ),
    if (modules.contains(TeamModule.tasks))
      ('Tasks', Icons.event_note_outlined),
    if (modules.contains(TeamModule.social))
      ('Social', Icons.photo_camera_back_outlined),
    if (allowed.contains('wall')) ('Wall', Icons.forum_outlined),
    if (allowed.contains('team')) ('My Team', Icons.groups_outlined),
    if (allowed.contains('me')) ('Me', Icons.person_outline_rounded),
  ];
  return entries.isEmpty ? [('Home', Icons.home_outlined)] : entries;
}

List<HomeCard> _homeBefore(
    AppRole role, bool attendance, EssCapabilities caps) {
  final perms = TeamPermissions.forRole(role);
  final modules = _accessible(role, attendance);
  return [
    if (modules.contains(TeamModule.crm)) HomeCard.crm,
    HomeCard.schedule,
    HomeCard.offThisWeek,
    if (perms.canSeeFacultyWork) HomeCard.faculty,
    if (perms.canSeeHodWork) HomeCard.hod,
    if (!attendance && perms.canSeePriorityTasks) HomeCard.priorityTasks,
    if (!attendance) ...[
      HomeCard.interviews,
      HomeCard.quickActions,
      // WFH follows the server's per-employee offer (KP, 22 Oct).
      if (caps.wfhOffered) HomeCard.workFromHome,
      HomeCard.announcements,
    ] else
      HomeCard.quickActions,
  ];
}

List<(String, List<(String, String, String)>)> _meBefore(
    AppRole role, bool attendance, EssCapabilities caps) {
  final perms = TeamPermissions.forRole(role);
  final modules = _accessible(role, attendance);
  return [
    (
      'Me',
      const [
        ('Punch in / out', 'Geofenced punch, remarks', '/me/punch'),
        (
          'My day',
          'Today from the server’s clock, HR’s remark',
          '/me/attendance'
        ),
        ('Work profile', 'Summary, job and timeline', '/me/profile'),
        ('Personal details', 'Blood group, emergency contact', '/me/personal'),
        ('Documents', 'Upload and track verification', '/me/documents'),
        ('Bank details', 'Saved with your consent', '/me/bank'),
        ('ID card', 'Your employee card and verify link', '/me/id-card'),
        (
          'Profile changes',
          'Ask HR to correct your record',
          '/me/change-requests'
        ),
        ('Data requests', 'Correct or delete your data', '/me/data-requests'),
      ]
    ),
    if (!attendance)
      (
        'Work',
        [
          if (!attendance && modules.contains(TeamModule.tasks))
            ('My Tasks', 'Shoots you are tagged on', '/tasks'),
          if (perms.canSeeFacultyWork) ...[
            ('My batches', 'Mark student attendance', '/work/batches'),
            (
              'My day (faculty)',
              'Today\'s sessions and indicators',
              '/work/my-day'
            ),
            (
              'My indicators',
              'Attendance health across my sessions',
              '/work/indicators'
            ),
          ],
          if (role == AppRole.ceo || role == AppRole.superAdmin)
            (
              'Leaders overview',
              'Headcount, attendance and the approval queue',
              '/leaders'
            ),
          if (perms.canSeeHodWork)
            (
              'Faculty Development',
              'To-do, risk logs, verdicts, comments',
              '/work/hod'
            ),
          (
            'Interviews',
            'Your next rounds as a panel member',
            '/work/interviews'
          ),
          if (caps.canSeeHrTools)
            ('HR tools', 'Requests, location reports, phones', '/hr/tools'),
        ]
      ),
    (
      'Account',
      [
        (
          'Account & security',
          attendance
              ? 'Password; email and phone via HR'
              : 'Password, email, phone, two-factor',
          '/account/security'
        ),
        ('Signed-in devices', 'Sign out other phones', '/me/sessions'),
        if (!attendance)
          (
            'Security activity',
            'Recent sign-ins and changes',
            '/account/security-events'
          ),
      ]
    ),
    (
      'Support',
      const [
        ('Helpdesk', 'Raise a ticket and follow its thread', '/helpdesk'),
      ]
    ),
  ];
}

List<(String, IconData)> _tabsNow(TeamViewer viewer) =>
    [for (final t in teamTabsFor(viewer)) (t.label, t.icon)];

List<(String, List<(String, String, String)>)> _meNow(TeamViewer viewer) => [
      for (final s in meSectionsFor(viewer))
        (s.title, [for (final t in s.tiles) (t.title, t.subtitle, t.route)]),
    ];

/// Records compare their fields with `==`, which is identity for a list, so
/// the sections are flattened into lists that `expect` compares item by item.
List<List<Object>> _flat(
        List<(String, List<(String, String, String)>)> sections) =>
    [
      for (final (title, tiles) in sections) [title, ...tiles],
    ];

void main() {
  setUp(() async {
    await getIt.reset();
    // Strict CRM: the registry shows the CRM only after /crm/module answers it
    // is open, and only for a CRM role. These tests give that answer.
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

  // The roles issue 1 does not name keep whatever the server grants; with no
  // grants that is the UI before the module registries.
  final rolesBefore = AppRole.values
      .where((r) => prescribedTeamModules(r) == null)
      .where((r) => r != AppRole.salesExecutive)
      .toList();

  group('the registries keep today\'s UI for every role issue 1 does not name',
      () {
    test('tabs', () {
      for (final role in rolesBefore) {
        for (final attendance in [false, true]) {
          for (final caps in _capsCases) {
            final viewer =
                TeamViewer(role: role, attendance: attendance, caps: caps);
            expect(_tabsNow(viewer), _tabsBefore(role, attendance, caps),
                reason: '$role attendance=$attendance tabs=${caps.tabs}');
          }
        }
      }
    });

    test('Home cards', () {
      for (final role in rolesBefore) {
        for (final attendance in [false, true]) {
          final caps = _caps();
          expect(
              homeCardsFor(
                  TeamViewer(role: role, attendance: attendance, caps: caps)),
              _homeBefore(role, attendance, caps),
              reason: '$role attendance=$attendance');
        }
      }
    });

    test('Me sections and tiles', () {
      for (final role in rolesBefore) {
        for (final attendance in [false, true]) {
          for (final caps in _capsCases) {
            final viewer =
                TeamViewer(role: role, attendance: attendance, caps: caps);
            expect(
                _flat(_meNow(viewer)), _flat(_meBefore(role, attendance, caps)),
                reason: '$role attendance=$attendance caps=${caps.hrScope}');
          }
        }
      }
    });

    test('a teaching role keeps its Attendance tab and its selected icon', () {
      final tabs =
          teamTabsFor(TeamViewer(role: AppRole.faculty, caps: _caps()));
      final inbox = tabs.singleWhere((t) => t.id == 'inbox');
      expect(inbox.label, 'Attendance');
      expect(inbox.selectedIcon, Icons.fact_check_rounded);
      expect([for (final t in tabs) t.id],
          ['home', 'inbox', 'tasks', 'wall', 'team', 'me']);
    });

    test('an attendance-only sign-in has no Inbox but gets Social and Tasks',
        () {
      final tabs = teamTabsFor(
          TeamViewer(role: AppRole.unknown, attendance: true, caps: _caps()));
      expect([for (final t in tabs) t.label],
          ['Home', 'Tasks', 'Social', 'Wall', 'My Team', 'Me']);
    });

    test('nothing else allowed still leaves the everyone Tasks tab', () {
      final tabs = teamTabsFor(
          TeamViewer(role: AppRole.admin, caps: _caps(tabs: const ['crm'])));
      expect([for (final t in tabs) t.id], ['tasks']);
    });
  });

  group('the sales role (item 4)', () {
    test('has no Inbox tab and gets CRM and Tasks', () {
      for (final caps
          in _capsCases.where((c) => c.tabs.isEmpty || c.tabs.length == 5)) {
        final tabs = teamTabsFor(TeamViewer(
            role: AppRole.salesExecutive,
            caps: caps,
            modules: const {TeamModule.crm}));
        expect([for (final t in tabs) t.label],
            ['Home', 'CRM', 'Tasks', 'Wall', 'My Team', 'Me']);
      }
    });

    test('Home has the CRM but no Interviews card or announcements', () {
      expect(
          homeCardsFor(TeamViewer(
              role: AppRole.salesExecutive, modules: const {TeamModule.crm})),
          [
            HomeCard.crm,
            HomeCard.schedule,
            HomeCard.offThisWeek,
            HomeCard.quickActions,
          ]);
    });

    test('the WFH card follows the server offer, whatever the role', () {
      // Only the employees HR enabled see it (KP, 22 Oct): sales is not one.
      final viewer = TeamViewer(role: AppRole.admin, caps: _caps(wfh: false));
      expect(homeCardsFor(viewer), isNot(contains(HomeCard.workFromHome)));
      final offered = TeamViewer(role: AppRole.admin, caps: _caps(wfh: true));
      expect(homeCardsFor(offered), contains(HomeCard.workFromHome));
    });

    test('Me has a Work section with CRM and Tasks, and no Interviews', () {
      final sections = meSectionsFor(TeamViewer(
          role: AppRole.salesExecutive,
          caps: _caps(),
          modules: const {TeamModule.crm}));
      expect([for (final s in sections) s.title],
          ['Me', 'Work', 'Account', 'Support']);
      final tiles = [for (final s in sections) ...s.tiles.map((t) => t.id)];
      expect(tiles, containsAll(['tasks', 'crm']));
      expect(tiles, isNot(contains('interviews')));
      expect(tiles, contains('security-events'));
    });

    test('App feedback appears only when the server says review is allowed',
        () {
      List<String> ids(bool review) => [
            for (final s in meSectionsFor(TeamViewer(
                role: AppRole.superAdmin, caps: _caps(feedbackReview: review))))
              for (final t in s.tiles) t.id,
          ];
      expect(ids(false), isNot(contains('app-feedback')));
      expect(ids(true), contains('app-feedback'));
    });

    test('Work also shows HR tools when the ESS gives them', () {
      final sections = meSectionsFor(TeamViewer(
          role: AppRole.salesExecutive,
          caps: _caps(hrScope: const ['documents']),
          modules: const {TeamModule.crm}));
      final work = sections.singleWhere((s) => s.title == 'Work');
      expect([for (final t in work.tiles) t.id], ['tasks', 'crm', 'hr-tools']);
    });

    test('every other role keeps Interviews and announcements', () {
      for (final role in rolesBefore) {
        final perms = TeamPermissions.forRole(role);
        expect(perms.canSeeInterviews, isTrue, reason: '$role');
        expect(perms.canSeeInbox, isTrue, reason: '$role');
        expect(perms.canSeeAnnouncements, isTrue, reason: '$role');
      }
      final sales = TeamPermissions.forRole(AppRole.salesExecutive);
      expect(sales.canSeeInterviews, isFalse);
      expect(sales.canSeeInbox, isFalse);
      expect(sales.canSeeAnnouncements, isFalse);
      expect(sales.canSeePriorityTasks, isFalse);
      expect(sales.canSeeFacultyWork, isFalse);
      expect(sales.canSeeHodWork, isFalse);
    });
  });

  test('App feedback appears only when the server says review is allowed', () {
    List<String> ids(bool review) => [
          for (final s in meSectionsFor(TeamViewer(
              role: AppRole.superAdmin, caps: _caps(feedbackReview: review))))
            for (final t in s.tiles) t.id,
        ];
    expect(ids(false), isNot(contains('app-feedback')));
    expect(ids(true), contains('app-feedback'));
  });
}
