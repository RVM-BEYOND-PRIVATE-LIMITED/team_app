// team_app #156, build plan step 17: the shell.
//
// The floating tab bar (components.html `tab-bar`): the dark bar 62 high,
// 12 in from the sides and 4 above the bottom, rounded ends; the open tab
// in orange (its selected icon, the label at 800) on a capsule that slides
// in 200 ms (at once under reduce motion); a press scales a tab to 0.97;
// 48 px targets; six tabs on a 320 px phone at text x1 and x3 keep every
// label whole. The shell: the access check as the logo and grey blocks,
// never a spinner; the access error with "Try again" as the fade and "Sign
// out" as the danger outline; the device gate in the kit's state; nothing
// of a tab ever under the bar; and the CRM tab without a back arrow.
//
// Added by the #156 review: the kit's 22 px icons, and the open icon
// crossfading to its selected form with the colours (at once under reduce
// motion) instead of swapping in one frame. The labels' 10 px floor and
// the 48 px targets with the real role tab sets are checked in the real
// fonts (real_fonts/tab_bar_fit_issue156_test).

import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/app_feedback.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/feedback/feedback_overlay.dart';
import 'package:rvm_team_app/features/feedback/feedback_visibility.dart';
import 'package:rvm_team_app/features/shell/team_shell.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';
import 'package:rvm_team_app/widgets/team_tab_bar.dart';

import 'support/home_fixture.dart';

class _MockEssRepository extends Mock implements EssRepository {}

class _MockStage2Repository extends Mock implements TeamStage2Repository {}

class _MockCrmRepository extends Mock implements CrmRepository {}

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

const _sixTabs = [
  TeamTabItem(
      label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
  TeamTabItem(
      label: 'CRM',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  TeamTabItem(
      label: 'Tasks',
      icon: Icons.event_note_outlined,
      selectedIcon: Icons.event_note),
  TeamTabItem(
      label: 'Wall', icon: Icons.forum_outlined, selectedIcon: Icons.forum),
  TeamTabItem(
      label: 'My Team',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups),
  TeamTabItem(
      label: 'Me',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded),
];

/// A screen with the bar under a body, the open tab kept in state.
class _BarHost extends StatefulWidget {
  const _BarHost({required this.items});
  final List<TeamTabItem> items;

  @override
  State<_BarHost> createState() => _BarHostState();
}

class _BarHostState extends State<_BarHost> {
  int index = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Text('body $index')),
        bottomNavigationBar: TeamTabBar(
          items: widget.items,
          selectedIndex: index,
          onSelected: (i) => setState(() => index = i),
        ),
      );
}

void main() {
  group('the tab bar', () {
    Future<void> pumpBar(
      WidgetTester tester, {
      List<TeamTabItem> items = _sixTabs,
      bool dark = false,
      Size size = const Size(390, 844),
      double text = 1,
      bool reduced = false,
      double bottomInset = 0,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = FakeViewPadding(bottom: bottomInset);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: _BarHost(items: items),
      ));
      await tester.pumpAndSettle();
    }

    Rect bar(WidgetTester tester) => tester.getRect(find
        .descendant(
            of: find.byType(TeamTabBar), matching: find.byType(DecoratedBox))
        .first);

    double indicatorX(WidgetTester tester) =>
        tester.getCenter(find.byKey(TeamTabBar.indicatorKey)).dx;

    testWidgets('the floating dark bar: 62 high, 12 in, 4 up, rounded ends',
        (tester) async {
      await pumpBar(tester, bottomInset: 20);
      final rect = bar(tester);
      expect(rect.left, 12);
      expect(rect.right, 390 - 12);
      expect(rect.height, 62);
      // 4 above the phone's own bottom inset.
      expect(844 - rect.bottom, 20 + 4);
      final shape = tester
          .widget<DecoratedBox>(find
              .descendant(
                  of: find.byType(TeamTabBar),
                  matching: find.byType(DecoratedBox))
              .first)
          .decoration as ShapeDecoration;
      expect(shape.color, RvmPalette.light.shell);
      expect((shape.shape as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(RvmRadius.xl));
      // The body ends at the bar: nothing of it sits under the bar.
      expect(tester.getRect(find.byType(Center).first).bottom,
          lessThanOrEqualTo(rect.top));
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: the open tab in orange, the rest muted',
          (tester) async {
        await pumpBar(tester, dark: dark);
        final home = tester.widget<Text>(find.text('Home'));
        expect(home.style!.color, p.primary);
        expect(home.style!.fontWeight, FontWeight.w800);
        final wall = tester.widget<Text>(find.text('Wall'));
        expect(wall.style!.color, p.shellMuted);
        expect(wall.style!.fontWeight, FontWeight.w600);
        // The open tab shows its selected icon.
        expect(find.byIcon(Icons.home), findsOneWidget);
        expect(find.byIcon(Icons.home_outlined), findsNothing);
        expect(find.byIcon(Icons.forum_outlined), findsOneWidget);
        expect(tester.widget<Icon>(find.byIcon(Icons.home)).color, p.primary);
        // The capsule is the shell's raised grey.
        final capsule = tester
            .widget<DecoratedBox>(find.byKey(TeamTabBar.indicatorKey))
            .decoration as ShapeDecoration;
        expect(capsule.color, p.shellSurface2);
      });
    }

    testWidgets('the capsule slides to the tapped tab in 200 ms',
        (tester) async {
      await pumpBar(tester);
      final homeX = tester.getCenter(find.text('Home')).dx;
      final teamX = tester.getCenter(find.text('My Team')).dx;
      expect(indicatorX(tester), closeTo(homeX, 1));

      await tester.tap(find.text('My Team'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // On its way.
      expect(indicatorX(tester), inExclusiveRange(homeX + 1, teamX - 1));
      expect(find.text('body 4'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 120));
      expect(indicatorX(tester), closeTo(teamX, 1));
      final team = tester.widget<Text>(find.text('My Team'));
      expect(team.style!.color, RvmPalette.light.primary);
    });

    testWidgets('reduce motion: the capsule and the colours move at once',
        (tester) async {
      await pumpBar(tester, reduced: true);
      await tester.tap(find.text('Wall'));
      await tester.pump();
      expect(indicatorX(tester),
          closeTo(tester.getCenter(find.text('Wall')).dx, 1));
      expect(tester.widget<Text>(find.text('Wall')).style!.color,
          RvmPalette.light.primary);
    });

    testWidgets("the icons are the kit's 22 px", (tester) async {
      await pumpBar(tester);
      for (final icon in [Icons.home, Icons.forum_outlined]) {
        expect(
            tester.widget<Icon>(find.byIcon(icon)).size, TeamTabBar.iconSize);
        expect(tester.getSize(find.byIcon(icon)), const Size.square(22));
      }
    });

    testWidgets('the icons crossfade with the colours in 200 ms',
        (tester) async {
      await pumpBar(tester);
      await tester.tap(find.text('Wall'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // On the way: both of Wall's icons, the outline fading out as the
      // filled one fades in, and Home's the other way.
      for (final (closed, open) in [
        (Icons.forum_outlined, Icons.forum),
        (Icons.home_outlined, Icons.home),
      ]) {
        final fading = tester.widget<Icon>(find.byIcon(closed)).color!.a;
        final showing = tester.widget<Icon>(find.byIcon(open)).color!.a;
        expect(fading, inExclusiveRange(0, 1));
        expect(showing, inExclusiveRange(0, 1));
        expect(fading + showing, closeTo(1, 0.001));
      }
      await tester.pump(const Duration(milliseconds: 120));
      // At rest: one icon each.
      expect(find.byIcon(Icons.forum), findsOneWidget);
      expect(find.byIcon(Icons.forum_outlined), findsNothing);
      expect(tester.widget<Icon>(find.byIcon(Icons.forum)).color,
          RvmPalette.light.primary);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
      expect(find.byIcon(Icons.home), findsNothing);
    });

    testWidgets('reduce motion: the icon changes at once', (tester) async {
      await pumpBar(tester, reduced: true);
      await tester.tap(find.text('Wall'));
      await tester.pump();
      expect(find.byIcon(Icons.forum), findsOneWidget);
      expect(find.byIcon(Icons.forum_outlined), findsNothing);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    });

    testWidgets('a press scales the tab to 0.97; not under reduce motion',
        (tester) async {
      double scaleOf(String label) => tester
          .widget<AnimatedScale>(find.ancestor(
              of: find.text(label), matching: find.byType(AnimatedScale)))
          .scale;
      await pumpBar(tester);
      final press =
          await tester.startGesture(tester.getCenter(find.text('Tasks')));
      await tester.pump();
      expect(scaleOf('Tasks'), RvmMotion.pressScale);
      await press.up();
      await tester.pumpAndSettle();
      expect(scaleOf('Tasks'), 1);

      await pumpBar(tester, reduced: true);
      final still =
          await tester.startGesture(tester.getCenter(find.text('Wall')));
      await tester.pump();
      expect(scaleOf('Wall'), 1);
      await still.up();
      await tester.pumpAndSettle();
    });

    testWidgets('every tab is a 48 px target and says which it is',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBar(tester, size: const Size(320, 568));
      for (final item in _sixTabs) {
        final tab = find.ancestor(
            of: find.text(item.label), matching: find.byType(GestureDetector));
        final size = tester.getSize(tab.first);
        expect(size.width, greaterThanOrEqualTo(RvmSize.tapMin),
            reason: item.label);
        expect(size.height, greaterThanOrEqualTo(RvmSize.tapMin),
            reason: item.label);
      }
      expect(
          tester.getSemantics(find.bySemanticsLabel(RegExp('^Home'))),
          matchesSemantics(
            label: 'Home\nTab 1 of 6',
            isButton: true,
            isSelected: true,
            hasSelectedState: true,
            hasTapAction: true,
            hasFocusAction: true,
            isFocusable: true,
          ));
      semantics.dispose();
    });

    for (final dark in [false, true]) {
      for (final text in [1.0, 3.0]) {
        testWidgets(
            '${dark ? 'dark' : 'light'}: six tabs at 320 px, text x${text.round()}',
            (tester) async {
          await pumpBar(tester,
              dark: dark, size: const Size(320, 568), text: text);
          expect(tester.takeException(), isNull);
          final sizes = {
            for (final item in _sixTabs)
              tester.widget<Text>(find.text(item.label)).style!.fontSize,
          };
          // One size for every label, never above 1.3 x 11.
          expect(sizes, hasLength(1));
          expect(sizes.single!,
              lessThanOrEqualTo(TeamTabBar.labelFontSize * 1.3 + 0.01));
          // Each label inside its own tab.
          for (final item in _sixTabs) {
            final label = tester.getRect(find.text(item.label));
            final tab = tester.getRect(find
                .ancestor(
                    of: find.text(item.label),
                    matching: find.byType(GestureDetector))
                .first);
            expect(label.left, greaterThanOrEqualTo(tab.left),
                reason: item.label);
            expect(label.right, lessThanOrEqualTo(tab.right),
                reason: item.label);
          }
          await tester.tap(find.text('Me'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('body 5'), findsOneWidget);
        });
      }
    }
  });

  group('the shell', () {
    late HomeFixture home;
    late _MockEssRepository ess;

    setUpAll(() => registerFallbackValue(const TeamSignedOut()));

    setUp(() async {
      home = HomeFixture();
      await home.setUp();
      ess = _MockEssRepository();
      when(() => ess.capabilitiesSafe())
          .thenAnswer((_) async => (data: _caps, failure: null));
      getIt
        ..registerSingleton<EssRepository>(ess)
        ..registerFactory<CapabilitiesBloc>(
            () => LoadBloc<EssCapabilities>(() async => _caps));
    });

    tearDown(() => home.tearDown());

    Future<void> pumpShell(
      WidgetTester tester, {
      AppRole role = AppRole.ceo,
      bool dark = false,
      Size size = const Size(390, 844),
      double text = 1,
      double keyboard = 0,
      bool settle = true,
    }) async {
      home.signIn(role);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(home.wrap(MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: const TeamShell(),
      )));
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    testWidgets(
        'mounting the shell does not mark the feedback overlay dirty '
        'mid-build', (tester) async {
      // Regression: after sign-in the shell mounts during the router's build
      // and its first load published the feedback flags. The overlay listens
      // above the router, so the plain ValueNotifier writes threw
      // "setState() or markNeedsBuild() called during build".
      feedbackSendEnabled.value = true;
      addTearDown(() => feedbackSendEnabled.value = false);
      home.signIn(AppRole.ceo);
      final router = GoRouter(
        navigatorKey: rootNavigatorKey,
        routes: [GoRoute(path: '/', builder: (_, __) => const TeamShell())],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(home.wrap(MaterialApp.router(
        theme: RvmTheme.light(),
        routerConfig: router,
        builder: (context, child) =>
            FeedbackOverlay(router: router, child: child!),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Checking your access…'), findsNothing);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: checking access is the logo and grey '
          'blocks, never a spinner', (tester) async {
        when(() => ess.capabilitiesSafe()).thenAnswer((_) =>
            Completer<({EssCapabilities? data, Failure? failure})>().future);
        await pumpShell(tester, dark: dark, settle: false);
        expect(find.text('Checking your access…'), findsOneWidget);
        expect(tester.getSize(find.byType(RvmLogo)).width, RvmLogo.loading);
        expect(find.byType(AppLoading), findsOneWidget);
        expect(find.byType(TeamSkeleton), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(TeamTabBar), findsNothing);
      });
    }

    testWidgets('checking access on a 320 px phone at text x3: it fits',
        (tester) async {
      when(() => ess.capabilitiesSafe()).thenAnswer((_) =>
          Completer<({EssCapabilities? data, Failure? failure})>().future);
      await pumpShell(tester,
          size: const Size(320, 568), text: 3, keyboard: 300, settle: false);
      expect(tester.takeException(), isNull);
      expect(find.text('Checking your access…'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: the access error: Try again is the '
          'fade, Sign out the danger outline', (tester) async {
        when(() => ess.capabilitiesSafe()).thenAnswer((_) async =>
            (data: null, failure: const ForbiddenFailure('Not linked yet.')));
        // Wide, so the test font's em-wide letters fit side by side.
        await pumpShell(tester, dark: dark, size: const Size(1080, 1200));
        expect(find.text('Team RVM'), findsOneWidget);
        expect(find.text('Not linked yet.'), findsOneWidget);
        final retry = find.widgetWithText(TeamFadeButton, 'Try again');
        final signOut =
            find.widgetWithText(TeamDangerOutlineButton, 'Sign out');
        expect(retry, findsOneWidget);
        expect(signOut, findsOneWidget);
        // Side by side, the fade first.
        expect(tester.getCenter(retry).dy,
            closeTo(tester.getCenter(signOut).dy, 1));
        expect(
            tester.getCenter(retry).dx, lessThan(tester.getCenter(signOut).dx));

        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        verify(() => ess.capabilitiesSafe()).called(2);
        await tester.tap(find.text('Sign out'));
        await tester.pump();
        verify(() => home.auth.add(const TeamSignedOut())).called(1);
      });
    }

    testWidgets('the access error at 320 px, text x3, keyboard up',
        (tester) async {
      when(() => ess.capabilitiesSafe()).thenAnswer((_) async =>
          (data: null, failure: const ForbiddenFailure('Not linked yet.')));
      await pumpShell(tester,
          size: const Size(320, 568), text: 3, keyboard: 300);
      expect(tester.takeException(), isNull);
      // Stacked: the fade over the outline, both reachable by scrolling.
      final retry = find.widgetWithText(TeamFadeButton, 'Try again');
      final signOut = find.widgetWithText(TeamDangerOutlineButton, 'Sign out');
      expect(tester.getRect(signOut).top,
          greaterThan(tester.getRect(retry).bottom));
      await tester.scrollUntilVisible(find.text('Sign out'), 100,
          scrollable: find.byType(Scrollable).first);
      expect(tester.takeException(), isNull);
    });

    for (final (pending, title) in [
      (true, 'This phone is waiting for HR'),
      (false, 'Signed in on another phone'),
    ]) {
      testWidgets('the device gate: $title', (tester) async {
        final stage2 = _MockStage2Repository();
        when(() => stage2.accessSafe()).thenAnswer((_) async => (
              data: TeamAccess(
                employeeName: 'Test',
                punchedIn: true,
                onShift: true,
                shiftStart: null,
                shiftEnd: null,
                deviceStatus: pending ? 'pending' : 'bound',
                devicePending: pending,
                sessionLive: pending,
                sessionSuperseded: !pending,
                idleMinutes: 0,
                modules: const {},
                now: null,
              ),
              failure: null,
            ));
        getIt.registerSingleton<TeamStage2Repository>(stage2);
        await pumpShell(tester);
        expect(find.text(title), findsOneWidget);
        expect(find.byIcon(pending ? Icons.phone_android : Icons.devices_other),
            findsOneWidget);
        expect(find.byType(TeamTabBar), findsNothing);
        // The label: the press scale's Transform is not on the hit path.
        await tester.tap(find.text('Sign out'));
        await tester.pump();
        verify(() => home.auth.add(const TeamSignedOut())).called(1);
      });
    }

    testWidgets('nothing of Home is ever under the bar', (tester) async {
      await pumpShell(tester, size: const Size(390, 844));
      final bar = tester.getRect(find
          .descendant(
              of: find.byType(TeamTabBar), matching: find.byType(DecoratedBox))
          .first);
      // Home's list ends where the bar's slot begins.
      final list = tester.getRect(find.byType(NestedScrollView));
      expect(list.bottom, lessThanOrEqualTo(bar.top));
      // Down to the last card: it shows whole, above the bar.
      for (var i = 0; i < 30; i++) {
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -300),
            warnIfMissed: false);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('History')).bottom,
          lessThanOrEqualTo(bar.top));
      expect(tester.takeException(), isNull);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: the shell at 320 px, text x3, '
          'keyboard up', (tester) async {
        // An admin manager can be given priority tasks, so the Inbox is on
        // screen (the CEO's is gone: nobody assigns the CEO a task).
        await pumpShell(tester,
            role: AppRole.adminManager,
            dark: dark,
            size: const Size(320, 568),
            text: 3,
            keyboard: 300);
        expect(tester.takeException(), isNull);
        expect(find.byType(TeamTabBar), findsOneWidget);
        for (final label in ['Home', 'Inbox', 'Wall', 'My Team', 'Me']) {
          expect(find.text(label), findsWidgets, reason: label);
        }
      });
    }

    testWidgets('the CRM tab: no back arrow, the bar stays', (tester) async {
      final crm = _MockCrmRepository();
      when(() => crm.homeSafe()).thenAnswer((_) async => (
            data: const CrmHome(
                followupsDueToday: 1,
                missed: 0,
                callbacksWaiting: 2,
                openCall: null,
                onBreak: false,
                autoDial: false),
            failure: null,
          ));
      when(() => crm.quizCurrentSafe())
          .thenAnswer((_) async => (data: const QuizCurrent(), failure: null));
      when(() => crm.me()).thenAnswer((_) async => const CrmMe(
            userId: 'u',
            name: 'Test',
            level: 'counsellor',
            capabilities: {},
            allCampaigns: false,
            onBreak: false,
            openCallId: null,
          ));
      getIt.registerSingleton<CrmRepository>(crm);
      await pumpShell(tester, role: AppRole.salesExecutive);

      await tester.tap(find.descendant(
          of: find.byType(TeamTabBar), matching: find.text('CRM')));
      await tester.pumpAndSettle();
      expect(find.text('Start calling'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(TeamTabBar), findsOneWidget);
      final open = tester.widget<Text>(find.descendant(
          of: find.byType(TeamTabBar), matching: find.text('CRM')));
      expect(open.style!.color, RvmPalette.light.primary);
    });
  });
}
