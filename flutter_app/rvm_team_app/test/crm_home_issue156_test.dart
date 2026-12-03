// team_app #156, build plan step 15: the hand-drawn CRM home (kit
// team.crm_home).
//
// What these pin: the summary block under the app bar with the three
// counts (each opening its bucket, the missed number in danger-on-shell)
// and "Start calling" as the screen's one fade; the open call as the
// highlight card; the list card, the break button whose label follows the
// break, Auto-dial; no "On shift" pill (the CRM home has no shift data);
// the loading blocks under the app bar and the error; a pull that waits
// for the counts; no back arrow as the CRM tab and one when pushed; a saved
// call reloading the counts at once; and a 320 x 568 phone at text x3, light
// and dark, with the keyboard up.
//
// Added by the #156 review: the summary block fixed under the app bar
// while it fits (it stays put when the work area scrolls on a 390 x 844
// phone; it scrolls with the page at 320 x 3 with the keyboard up), each
// request sent once while it takes its place; "Start calling" asking for
// the next lead and opening its call (or saying none is waiting); and no
// missed calls drawn in on-shell, not the danger colour.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_home_screen.dart';
import 'package:rvm_team_app/features/crm/crm_refresh.dart';
import 'package:rvm_team_app/features/crm/crm_shared.dart';
import 'package:rvm_team_app/features/shell/team_tab_scope.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

CrmHome _home(
        {CrmOpenCall? openCall,
        bool onBreak = false,
        int missed = 3,
        List<CrmLeadSummary> queue = const []}) =>
    CrmHome(
      followupsDueToday: 14,
      missed: missed,
      callbacksWaiting: 27,
      openCall: openCall,
      onBreak: onBreak,
      autoDial: false,
      queue: queue,
    );

/// The lead the dialer hands out next.
final _nextLead = CrmLeadDetail.tryParse({
  'id': 501,
  'name': 'Test Lead',
  'phone_masked': '98XXXXXX41',
  'stage': {'id': 3, 'name': 'New', 'kind': 'new'},
  'status': 'open',
  'attempts': 0,
})!;

/// The summary block holds "Start calling" inside the scrolling page.
Finder _blockInPage() => find.descendant(
    of: find.byType(ListView), matching: find.text('Start calling'));

const _module = CrmModule(
  enabled: true,
  level: 'team_leader',
  winbackVisible: true,
  winbackCanManage: false,
  tabs: ['quiz_me', 'quiz_results'],
  defaultTab: 'dialer',
);

/// The CRM routes the screen opens, as plain pages saying where they are.
GoRouter _router({String initial = '/crm', bool asTab = false}) => GoRouter(
      initialLocation: initial,
      routes: [
        GoRoute(
            path: '/home',
            builder: (_, __) => Scaffold(
                  body: TextButton(
                      onPressed: () {}, child: const Text('home body')),
                )),
        GoRoute(
          path: '/crm',
          // As the shell holds a tab: the screen as a Scaffold's body, the
          // tab bar under it.
          builder: (context, __) => asTab
              ? Scaffold(
                  body: TeamTabScope(
                    // The shell's tab switcher: its back returns to Home.
                    selectTab: (_) => GoRouter.of(context).go('/home'),
                    child: const CrmHomeScreen(),
                  ),
                  bottomNavigationBar:
                      const SizedBox(height: 62, child: Text('the tab bar')),
                )
              : const CrmHomeScreen(),
        ),
        GoRoute(
            path: '/crm/lead/:id/dispose',
            // Keyed by the whole location, so a test can read the query.
            builder: (_, s) => Text('dispose ${s.pathParameters['id']}',
                key: ValueKey(s.uri.toString()))),
        GoRoute(
            path: '/crm/leads',
            builder: (_, s) => Text('leads ${s.uri.query}')),
        GoRoute(path: '/crm/add', builder: (_, __) => const Text('add')),
        GoRoute(
            path: '/crm/calendar', builder: (_, __) => const Text('calendar')),
        GoRoute(path: '/crm/quiz/me', builder: (_, __) => const Text('quiz')),
      ],
    );

void main() {
  late _MockCrmRepository crm;

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.homeSafe())
        .thenAnswer((_) async => (data: _home(), failure: null));
    when(() => crm.quizCurrentSafe())
        .thenAnswer((_) async => (data: const QuizCurrent(), failure: null));
    when(() => crm.setBreak(any())).thenAnswer(
        (invocation) async => invocation.positionalArguments.first as bool);
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  Future<GoRouter> pump(
    WidgetTester tester, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    String initial = '/crm',
    bool asTab = false,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // Registered in the test body: the load answer runs in the test's zone.
    if (!getIt.isRegistered<CrmModuleBloc>()) {
      getIt
          .registerSingleton<CrmModuleBloc>(CrmModuleBloc(() async => _module));
    }
    final router = _router(initial: initial, asTab: asTab);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      routerConfig: router,
    ));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    return router;
  }

  for (final dark in [false, true]) {
    final p = dark ? RvmPalette.dark : RvmPalette.light;
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the summary block holds the counts and Start calling',
        (tester) async {
      await pump(tester, dark: dark);
      expect(tester.takeException(), isNull);

      final block = find.byType(TeamSummaryBlock);
      for (final text in [
        '14',
        '3',
        '27',
        'Due today',
        'Missed',
        'Callbacks'
      ]) {
        expect(find.descendant(of: block, matching: find.text(text)),
            findsOneWidget,
            reason: text);
      }
      // The missed number in danger-on-shell; the others on-shell.
      expect(drawnColor(tester, find.text('3')), p.dangerOnShell);
      expect(drawnColor(tester, find.text('14')), p.onShell);
      // "Start calling" is the one fade, in the summary block.
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(
          find.descendant(
              of: block,
              matching: find.widgetWithText(TeamFadeButton, 'Start calling')),
          findsOneWidget);
      // The pack's shift pill is real: a home that loaded is on shift, and
      // the break is the one shift state the home sends.
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.text('On shift')),
          findsOneWidget);
      // The list card, and the break inside the summary block, in the pack's
      // order.
      final order = [
        'Take a break',
        'Auto-dial',
        'Add a lead',
        'Follow-up calendar',
        'My leads',
      ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
      expect(order, [...order]..sort());
      expect(find.textContaining('Numbers stay masked'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Take a break'),
          findsOneWidget);
    });
  }

  testWidgets('a saved call reloads the home counts at once', (tester) async {
    final bus = CrmRefreshBus();
    getIt.registerSingleton<CrmRefreshBus>(bus);
    await pump(tester);

    bus.callSaved();
    await tester.pumpAndSettle();
    // The initial load and the reload the saved call asked for.
    verify(() => crm.homeSafe()).called(2);
  });

  testWidgets('each count opens its bucket', (tester) async {
    final router = await pump(tester);
    for (final (count, query) in [
      ('14', 'bucket=follow_up'),
      ('3', 'bucket=follow_up'),
      ('27', 'bucket=uncontacted'),
    ]) {
      await tester.tap(find.text(count));
      await tester.pumpAndSettle();
      expect(find.text('leads $query'), findsOneWidget, reason: count);
      router.pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('as the CRM tab: no back arrow, the tab bar stays',
      (tester) async {
    await pump(tester, asTab: true);
    expect(find.text('Sales CRM'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('the tab bar'), findsOneWidget);
  });

  testWidgets('pushed from Home: the back arrow', (tester) async {
    final router = await pump(tester, initial: '/home');
    router.push('/crm');
    await tester.pumpAndSettle();
    expect(find.text('Sales CRM'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('as the CRM tab: the system back returns Home, not exit',
      (tester) async {
    await pump(tester, asTab: true);
    expect(find.text('Sales CRM'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('a bare /crm (go without a stack): back returns Home',
      (tester) async {
    await pump(tester);
    expect(find.text('Sales CRM'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('an open call: its form opens, then the highlight card leads',
      (tester) async {
    when(() => crm.homeSafe()).thenAnswer((_) async => (
          data: _home(
              openCall: const CrmOpenCall(
                  callId: 9001,
                  leadId: 501,
                  leadName: 'Test Lead',
                  startedAt: null)),
          failure: null,
        ));
    final router = await pump(tester);
    // As before: the form left open opens by itself, once.
    expect(find.text('dispose 501'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    final card = find.ancestor(
        of: find.text('Finish this call'), matching: find.byType(TeamCard));
    expect(tester.widget<TeamCard>(card).variant, TeamCardVariant.highlight);
    expect(find.descendant(of: card, matching: find.text('Test Lead')),
        findsOneWidget);
    expect(find.byType(CrmNoteCard), findsOneWidget);
    // It leads the work area: above the list card.
    expect(tester.getTopLeft(find.text('Finish this call')).dy,
        lessThan(tester.getTopLeft(find.text('Auto-dial')).dy));
    await tester.tap(find.text('Finish this call'));
    await tester.pumpAndSettle();
    expect(find.text('dispose 501'), findsOneWidget);
  });

  testWidgets('the queue call button finishes the open call, not another',
      (tester) async {
    when(() => crm.homeSafe()).thenAnswer((_) async => (
          data: _home(
              openCall: const CrmOpenCall(
                  callId: 9001,
                  leadId: 501,
                  leadName: 'Test Lead',
                  startedAt: null),
              queue: [_nextLead.summary]),
          failure: null,
        ));
    final router = await pump(tester);
    // The open form opens by itself once; go back to the CRM home.
    expect(find.text('dispose 501'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CrmCallCircleButton).last);
    await tester.pumpAndSettle();
    // It goes to the call already open, never starts a second.
    expect(find.text('dispose 501'), findsOneWidget);
    verifyNever(() => crm.startCall(any(), origin: any(named: 'origin')));
  });

  testWidgets('the break: its label follows it; Auto-dial switches',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Take a break'));
    await tester.pumpAndSettle();
    verify(() => crm.setBreak(true)).called(1);
    expect(find.text('End break'), findsOneWidget);
    expect(find.text('You are on a break.'), findsOneWidget);

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.tap(find.text('Auto-dial'));
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('loading: the app bar over grey blocks, then the counts',
      (tester) async {
    final reply = Completer<({CrmHome? data, Failure? failure})>();
    when(() => crm.homeSafe()).thenAnswer((_) => reply.future);
    await pump(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sales CRM'), findsOneWidget);
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    reply.complete((data: _home(), failure: null));
    await tester.pumpAndSettle();
    expect(find.byType(AppLoading), findsNothing);
    expect(find.text('Due today'), findsOneWidget);
  });

  testWidgets('a failed load: the app bar over the error', (tester) async {
    when(() => crm.homeSafe()).thenAnswer((_) async =>
        (data: null, failure: const ServerFailure('The CRM is resting.')));
    await pump(tester);
    expect(find.text('Sales CRM'), findsOneWidget);
    expect(find.byType(AppError), findsOneWidget);
    expect(find.text('The CRM is resting.'), findsOneWidget);
  });

  testWidgets('a pull reloads the counts and waits for them', (tester) async {
    await pump(tester);
    final reply = Completer<({CrmHome? data, Failure? failure})>();
    when(() => crm.homeSafe()).thenAnswer((_) => reply.future);
    await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    reply.complete((data: _home(), failure: null));
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    verify(() => crm.homeSafe()).called(2);
  });

  group('the summary block', () {
    testWidgets('a 390 x 844 phone: fixed under the app bar, over the work',
        (tester) async {
      await pump(tester, size: const Size(390, 844));
      // Outside the scrolling work area, which begins under it.
      expect(find.text('Start calling'), findsOneWidget);
      expect(_blockInPage(), findsNothing);
      final block = tester.getRect(find.byType(TeamSummaryBlock));
      expect(block.top, tester.getRect(find.byType(AppBar)).bottom);
      expect(tester.getRect(find.byType(ListView)).top, block.bottom);
    });

    testWidgets('a 390 x 844 phone: Start calling stays put on a scroll',
        (tester) async {
      // Large text and the quiz of the day: a work area taller than the
      // room under the block, which still fits its 40 %.
      when(() => crm.quizCurrentSafe()).thenAnswer((_) async => (
            data:
                const QuizCurrent(round: QuizRound(id: 1, status: 'delivered')),
            failure: null,
          ));
      await pump(tester, size: const Size(390, 844), text: 1.3);
      expect(_blockInPage(), findsNothing);
      final start = tester.getRect(find.text('Start calling'));
      final note = tester.getRect(find.textContaining('Numbers stay masked'));

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      // The work area moved; the block and its main action did not.
      expect(tester.getRect(find.textContaining('Numbers stay masked')).top,
          lessThan(note.top));
      expect(tester.getRect(find.text('Start calling')), start);
      expect(tester.takeException(), isNull);
    });

    testWidgets('taking its place asks the server nothing again',
        (tester) async {
      await pump(tester, size: const Size(390, 844));
      expect(_blockInPage(), findsNothing);
      verify(() => crm.homeSafe()).called(1);
      verify(() => crm.quizCurrentSafe()).called(1);
    });
  });

  group('Start calling', () {
    late List<Uri> dialled;

    setUp(() {
      dialled = [];
      getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
        dialled.add(uri);
        return true;
      }));
    });

    testWidgets('asks for the next lead and opens its call', (tester) async {
      when(() => crm.next(bucket: null, autoDial: false)).thenAnswer(
          (_) async => CrmNextLead(lead: _nextLead, reason: 'assigned'));
      when(() => crm.startCall(501, origin: 'dialer')).thenAnswer((_) async =>
          const CrmStartedCall(
              callId: 77,
              leadId: 501,
              startedAt: null,
              mode: 'dial',
              phone: '0000000000'));
      await pump(tester, size: const Size(390, 844));
      await tester.tap(find.text('Start calling'));
      await tester.pumpAndSettle();
      // One tap: no confirmation dialog stands between the next lead and the
      // dialer.
      expect(find.text('Call this lead?'), findsNothing);

      verify(() => crm.next(bucket: null, autoDial: false)).called(1);
      verify(() => crm.startCall(501, origin: 'dialer')).called(1);
      // The dialer opened with the number, then the call's form.
      expect(dialled, [Uri(scheme: 'tel', path: '0000000000')]);
      expect(find.text('dispose 501'), findsOneWidget);
      expect(
          find.byKey(
              const ValueKey('/crm/lead/501/dispose?callId=77&origin=dialer')),
          findsOneWidget);
    });

    testWidgets('with no lead waiting it says so', (tester) async {
      when(() => crm.next(bucket: null, autoDial: false)).thenAnswer(
          (_) async => const CrmNextLead(lead: null, reason: 'empty'));
      await pump(tester, size: const Size(390, 844));
      await tester.tap(find.text('Start calling'));
      await tester.pumpAndSettle();
      expect(
          find.text('No lead is waiting for you right now.'), findsOneWidget);
      verifyNever(() => crm.startCall(any(), origin: any(named: 'origin')));
      expect(dialled, isEmpty);
    });
  });

  for (final dark in [false, true]) {
    final p = dark ? RvmPalette.dark : RvmPalette.light;
    testWidgets('${dark ? 'dark' : 'light'}: no missed calls, no danger',
        (tester) async {
      when(() => crm.homeSafe())
          .thenAnswer((_) async => (data: _home(missed: 0), failure: null));
      await pump(tester, dark: dark);
      final missed = find.descendant(
          of: find.byType(TeamSummaryBlock), matching: find.text('0'));
      // Missed and New leads are both 0 in this fixture.
      expect(missed, findsNWidgets(2));
      for (final zero in missed.evaluate()) {
        expect((zero.widget as Text).style?.color, p.onShell);
      }
      expect(drawnColor(tester, find.text('14')), p.onShell);
    });
  }

  for (final dark in [false, true]) {
    testWidgets(
        '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the keyboard up',
        (tester) async {
      await pump(tester,
          dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
      expect(tester.takeException(), isNull);
      // The block would take more than 40 % of the body: it scrolls with
      // the page, so the rest stays reachable.
      expect(_blockInPage(), findsOneWidget);
      for (var i = 0; i < 40; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -150),
            warnIfMissed: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('Numbers stay masked'), findsOneWidget);
    });
  }
}
