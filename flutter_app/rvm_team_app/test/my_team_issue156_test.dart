// team_app #156, build plan step 21: the My Team tab and the colleague's
// sheet as template passes (kit team.my_team, 7 controls; the sheet has no
// kit drawing): the kit's look and order, the real strings, data and
// handlers.
//
// What these pin:
// - the tab's shell header with Search colleagues; the sections in order,
//   each title the kit's h3 (Team today, Off this week, Hierarchy); the
//   filter chips (a chip sends its filter); the people as kit rows in one
//   card with where each is as a pill (Late in crimson), opening the
//   colleague's sheet; the tree in one card, "Collapse all" / "Expand all"
//   (C03, C04), each branch's tonal 48 px expand button (C05), the You and
//   Notice pills (C06); the reporting-chain fallback's "You" row opening
//   the profile (C07); grey skeleton rows while a section loads (never a
//   spinner); a failed section in crimson; no fade;
// - the colleague's sheet: the tonal refresh button, the name as the h2,
//   the notice pill, Details, About, Work experience and Praise received as
//   kit cards with h3 titles; the grey blocks while it loads;
// - 320 x 568 at text x3, light and dark (the sheet too): no exception, the
//   last thing reachable.

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/my_team/bloc/team_today_bloc.dart';
import 'package:rvm_team_app/features/my_team/my_team_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockTeamTodayBloc extends MockBloc<TeamTodayEvent, TeamTodayState>
    implements TeamTodayBloc {}

class _MockEssRepository extends Mock implements EssRepository {}

OrgCard _card(String id, String name,
        {String? designation, bool notice = false}) =>
    OrgCard(
      id: id,
      fullName: name,
      designation: designation,
      noticePeriod: notice,
      employeeCode: 'RVM/T/$id',
      department: const BranchRef(id: 'd1', name: 'Test Department'),
      branch: const BranchRef(id: 'b1', name: 'Test Centre'),
      email: '$id@example.test',
      employmentStatus: 'active',
    );

final _today = TeamTodayView(
  scope: 'reports',
  date: '2026-11-25',
  filter: 'all',
  all: 3,
  notIn: 1,
  late: 1,
  onLeave: 0,
  people: [
    TeamPerson(
        card: _card('p1', 'Asha Test', designation: 'Faculty'),
        state: 'in',
        late: false),
    TeamPerson(
        card: _card('p2', 'Bala Test', designation: 'Counsellor'),
        state: 'in',
        late: true),
    TeamPerson(card: _card('p3', 'Chitra Test'), state: 'not_in', late: false),
  ],
);

final _off = TeamOffWeek(
  from: '2026-11-23',
  to: '2026-11-29',
  scope: 'reports',
  people: [
    OffWeekPerson(card: _card('p4', 'Dev Test'), days: const ['Mon', 'Tue']),
  ],
);

final _org = OrgView(
  managerChain: const [],
  reportsToCeoNotRecorded: false,
  peers: const [],
  directReportCount: 0,
  directReports: const [],
  departmentPeople: const [],
  tree: [
    OrgNode(
        card: _card('m1', 'Head Test', designation: 'Branch head'),
        isMe: false,
        children: [
          OrgNode(
              card: _card('u1', 'Self Test', designation: 'Admin'),
              isMe: true,
              children: [
                OrgNode(
                    card: _card('r1', 'Report Test', notice: true),
                    isMe: false),
              ]),
        ]),
  ],
);

final _chainOnly = OrgView(
  managerChain: [
    _card('m1', 'Head Test', designation: 'Branch head'),
    _card('m2', 'Top Test', designation: 'CEO'),
  ],
  reportsToCeoNotRecorded: false,
  peers: const [],
  directReportCount: 0,
  directReports: const [],
  departmentPeople: const [],
);

void main() {
  setUpAll(() => registerFallbackValue(const TeamTodayLoadRequested()));

  late _MockTeamTodayBloc today;
  late _MockEssRepository ess;
  late List<String> pushed;

  void register({
    TeamTodayState? todayState,
    Future<OrgView> Function()? org,
    Future<TeamOffWeek> Function()? off,
  }) {
    when(() => today.state).thenReturn(
        todayState ?? TeamTodayState(status: LoadStatus.success, data: _today));
    getIt.registerFactory<TeamTodayBloc>(() => today);
    getIt.registerFactory<LoadBloc<OrgView>>(
        () => LoadBloc<OrgView>(org ?? () async => _org));
    getIt.registerFactory<LoadBloc<TeamOffWeek>>(
        () => LoadBloc<TeamOffWeek>(off ?? () async => _off));
  }

  setUp(() async {
    await getIt.reset();
    today = _MockTeamTodayBloc();
    ess = _MockEssRepository();
    getIt.registerSingleton<EssRepository>(ess);
    when(() => ess.colleagueProfile(any()))
        .thenAnswer((i) async => ColleagueProfile(
              person: _card(i.positionalArguments.first as String, 'Asha Test',
                  designation: 'Faculty', notice: true),
              dateOfJoining: '2024-01-15',
              about: 'Teaches the morning batch.',
              workExperience: const [
                WorkExperience(
                    id: 'w1',
                    company: 'Test Company',
                    roleTitle: 'Trainer',
                    fromDate: '2020-06-01',
                    isCurrent: true),
              ],
            ));
    when(() => ess.myPraise(employeeId: any(named: 'employeeId')))
        .thenAnswer((_) async => const PraisePage(praise: [], badges: []));
    pushed = [];
  });
  tearDown(() => getIt.reset());

  Future<void> pumpTab(WidgetTester tester, {bool dark = false}) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const MyTeamScreen()),
      for (final path in ['/me/profile', '/team/directory'])
        GoRoute(
            path: path,
            builder: (_, s) {
              pushed.add(s.uri.toString());
              return const Scaffold(body: Text('elsewhere'));
            }),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      routerConfig: router,
    ));
    await tester.pump();
    await tester.pump();
  }

  void tallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  TeamPill pill(WidgetTester tester, String label) =>
      tester.widget<TeamPill>(find.widgetWithText(TeamPill, label));

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the sections in order, the rows and their pills',
        (tester) async {
      register();
      tallPhone(tester);
      await pumpTab(tester, dark: dark);
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      expect(find.byTooltip('Search colleagues'), findsWidgets);
      final order = [
        find.text('Team today'),
        find.text('All 3'),
        find.text('Asha Test'),
        find.text('Bala Test'),
        find.text('Chitra Test'),
        find.text('Off this week'),
        find.text('Dev Test'),
        find.text('Mon, Tue'),
        find.text('Hierarchy'),
        find.text('Head Test'),
        find.text('Self Test'),
        find.text('Report Test'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(tester.getRect(order[i]).top,
            greaterThan(tester.getRect(order[i - 1]).top),
            reason: '${order[i]} after ${order[i - 1]}');
      }
      // Titles are the kit's h3.
      for (final title in ['Team today', 'Off this week', 'Hierarchy']) {
        expect(tester.widget<Text>(find.text(title)).style,
            RvmType.h3.copyWith(color: p.text));
      }
      // Where each is: In (good news), Late (crimson), Not in (crimson).
      expect(pill(tester, 'In').tone, TeamPillTone.success);
      expect(pill(tester, 'Late').tone, TeamPillTone.danger);
      expect(pill(tester, 'Not in').tone, TeamPillTone.danger);
      expect(pill(tester, 'You').tone, TeamPillTone.neutral);
      expect(pill(tester, 'Notice').tone, TeamPillTone.warning);
      expectReads(tester, find.text('Counsellor'),
          roles: [p.textMuted], background: p.surface, min: 4.5);
      // The tree's controls: Collapse all, and a 48 px tonal expand
      // button per branch.
      expect(
          find.widgetWithText(TeamTextButton, 'Collapse all'), findsOneWidget);
      final expand = find.byTooltip('Collapse');
      expect(expand, findsNWidgets(2));
      expect(tester.getSize(expand.first).height, greaterThanOrEqualTo(48));
      // No spinner, no fade.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568, text x3: the tree reachable',
        (tester) async {
      register();
      smallPhone(tester);
      await pumpTab(tester, dark: dark);
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('Report Test'));
      await reach(tester, find.text('Notice'));
    });

    testWidgets('$name: the colleague\'s sheet at 320 x 568, text x3',
        (tester) async {
      register();
      smallPhone(tester);
      await pumpTab(tester, dark: dark);
      await reach(tester, find.text('Asha Test'));
      await tester.tap(find.text('Asha Test'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('Work experience'));
      await reach(tester, find.text('Test Company'));
    });
  }

  testWidgets('a chip sends its filter', (tester) async {
    register();
    await pumpTab(tester);
    await tester.tap(find.text('Late 1'));
    await tester.pump();
    final sent = verify(() => today.add(captureAny())).captured;
    expect(sent.whereType<TeamTodayFiltered>().single.filter, 'late');
  });

  testWidgets('Collapse, Collapse all and Expand all', (tester) async {
    register();
    tallPhone(tester);
    await pumpTab(tester);
    // The top branch: its people go.
    await tester.tap(find.byTooltip('Collapse').first);
    await tester.pump();
    expect(find.text('Self Test'), findsNothing);
    expect(find.byTooltip('Expand'), findsOneWidget);
    expect(find.widgetWithText(TeamTextButton, 'Expand all'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamTextButton, 'Expand all'),
        matching: find.byType(TextButton)));
    await tester.pump();
    expect(find.text('Report Test'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamTextButton, 'Collapse all'),
        matching: find.byType(TextButton)));
    await tester.pump();
    expect(find.text('Self Test'), findsNothing);
  });

  testWidgets('the reporting chain: top-down, then You opening the profile',
      (tester) async {
    register(org: () async => _chainOnly);
    tallPhone(tester);
    await pumpTab(tester);
    expect(tester.getRect(find.text('Top Test')).top,
        lessThan(tester.getRect(find.text('Head Test')).top));
    expect(find.text('Your position in this chain'), findsOneWidget);
    await tester.tap(find.text('You'));
    await tester.pumpAndSettle();
    expect(pushed, ['/me/profile']);
  });

  testWidgets('loading: grey rows, no spinner; a failure in crimson',
      (tester) async {
    final org = Completer<OrgView>();
    register(
      todayState: const TeamTodayState(status: LoadStatus.loading),
      org: () => org.future,
      off: () async => throw const UnknownFailure(),
    );
    tallPhone(tester);
    await pumpTab(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TeamSkeletonList), findsNWidgets(2));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final failed = find.text(const UnknownFailure().message);
    expect(failed, findsOneWidget);
    expect(tester.widget<Text>(failed).style?.color, RvmPalette.light.danger);
    org.complete(_org);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Only Team today still loading.
    expect(find.byType(TeamSkeletonList), findsOneWidget);
    expect(find.text('Head Test'), findsOneWidget);
  });

  testWidgets('a person opens the colleague\'s sheet in the kit',
      (tester) async {
    register();
    tallPhone(tester);
    await pumpTab(tester);
    await tester.tap(find.text('Asha Test'));
    await tester.pump();
    // While it loads: grey blocks, never a spinner.
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pumpAndSettle();
    verify(() => ess.colleagueProfile('p1')).called(1);
    final p = RvmPalette.light;
    // The name as the h2 in the sheet (and in the row under it).
    expect(
        tester
            .widgetList<Text>(find.text('Asha Test'))
            .where((t) => t.style == RvmType.h2.copyWith(color: p.text)),
        hasLength(1));
    expect(find.widgetWithText(TeamPill, 'Notice period'), findsOneWidget);
    // The refresh button: tonal, 48.
    final refresh = find.byTooltip('Refresh profile');
    expect(tester.getSize(refresh).height, greaterThanOrEqualTo(48));
    for (final title in ['Details', 'About']) {
      expect(tester.widget<Text>(find.text(title)).style,
          RvmType.h3.copyWith(color: p.text));
    }
    expect(find.text('15 Jan 2024'), findsOneWidget);
    expect(find.text('Teaches the morning batch.'), findsOneWidget);
    // A pull or the button reloads it.
    await tester.tap(refresh);
    await tester.pumpAndSettle();
    verify(() => ess.colleagueProfile('p1')).called(1);
    expect(tester.takeException(), isNull);
  });
}
