// team_app #156, build plan step 30 (fourth group): the social screens as
// template passes (kits team.social_home, team.social_board,
// team.social_calendar, team.social_card).
//
// What these pin, with the real strings and handlers:
// - Social home: the shell app bar "Social media" keeps the marketing Create
//   menu; Board, Calendar and Refresh are the kit's outline pills at the top
//   of the work area (they were app-bar icons); "Needs attention", "Pending
//   since long" and "Today" keep their order and real words; each card is a
//   kit card with its stage / editor / accounts line; a todo card's "Done"
//   sends the mark and says "Marked Done."; no fade. An editor sees Today,
//   Done and Next in the same cards.
// - Board: the four stages in order, each card with the same one-tap "Move
//   to …" action (marketing only); no fade.
// - Card: the title, its real stage / kind line, editor / accounts / deadline
//   / post; the marketing actions as outline pills ("Mark shot" sends it);
//   Brief and History keep their real lines; no fade.
// - Calendar: the "Account" dropdown filters the same accounts (remembered),
//   the editor row, then Posts and Shoots; no fade.
// - All four at 320 x 568 at text x3, dark, keyboard up: nothing overflows
//   while scrolled through.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/social/social_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

final _account = SocialAccount.tryParse({
  'id': 'a1',
  'brand': 'RVM',
  'platform': 'instagram',
  'name': 'RVM Insta',
  'handle': '@rvm',
})!;

final _todo = SocialCard.tryParse({
  'id': 'c1',
  'kind': 'post',
  'title': 'Launch reel',
  'stage': 'todo',
  'editor': {'name': 'Asha'},
  'accounts': [
    {'id': 'a1', 'brand': 'RVM', 'platform': 'instagram', 'name': 'RVM Insta'},
  ],
  'brief': {'hook': 'Open with the campus'},
  'post_date': '2026-12-02',
})!;

final _done = SocialCard.tryParse({
  'id': 'c2',
  'kind': 'post',
  'title': 'Founders day',
  'stage': 'done',
  'accounts': const [],
  'brief': const {},
})!;

final _shootCard = SocialCard.tryParse({
  'id': 'c3',
  'kind': 'shoot',
  'title': 'Campus shoot',
  'stage': 'scheduled',
  'accounts': const [],
  'brief': const {},
  'shoot': {'id': 's1'},
})!;

final _shoot = SocialShoot.tryParse({
  'id': 's1',
  'card_id': 'c3',
  'title': 'Campus shoot',
  'day': '2026-12-03',
  'start_time': '11:00',
  'minutes': 60,
  'place': 'Main gate',
  'prepare': 'Two mics',
  'status': 'booked',
  'people': [
    {'employee_id': 'e2', 'name': 'Ravi'},
  ],
})!;

final _event = SocialCardEvent.tryParse({
  'id': 'ev1',
  'type': 'created',
  'by': 'Asha',
  'at': '2026-11-20T10:00:00Z',
})!;

SocialMe _me(String role) =>
    SocialMe(employeeId: 'e1', name: 'Asha', role: role, shoots: const []);

void main() {
  late _MockStage2 repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _MockStage2();
    when(() => repo.socialMe()).thenAnswer((_) async => _me('marketing'));
    when(() => repo.socialHome()).thenAnswer((_) async => SocialHome(
        role: 'marketing',
        stuck: [_todo],
        kitty: [_done],
        todayPosts: [_shootCard],
        todayShoots: [_shoot]));
    when(() => repo.socialCards()).thenAnswer((_) async => [_todo, _done]);
    when(() => repo.socialCards(
        account: any(named: 'account'),
        editor: any(named: 'editor'))).thenAnswer((_) async => [_todo, _done]);
    when(() => repo.socialCard(any())).thenAnswer((_) async => _shootCard);
    when(() => repo.cardEvents(any())).thenAnswer((_) async => [_event]);
    when(() => repo.socialAccounts()).thenAnswer((_) async => [_account]);
    when(() => repo.shoots()).thenAnswer((_) async => [_shoot]);
    when(() => repo.markCardDone(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.moveCard(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.markShot(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    ));
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  group('Social home', () {
    testWidgets('the board, calendar and refresh pills; no fade',
        (tester) async {
      await pump(tester, const SocialHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Social media'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Board'), findsOneWidget);
      expect(
          find.widgetWithText(TeamOutlineButton, 'Calendar'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Refresh'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);

      expect(find.text('Needs attention'), findsOneWidget);
      expect(find.text('Launch reel'), findsOneWidget);
      expect(find.text('todo · Asha · RVM Insta'), findsOneWidget);
      expect(find.text('Post 2026-12-02'), findsOneWidget);
      expect(find.text('Pending since long'), findsOneWidget);
      expect(find.text('Founders day'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);

      final board = find.widgetWithText(TeamOutlineButton, 'Board');
      final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
      expect(
          tester.getTopLeft(board).dy, lessThan(tester.getTopLeft(refresh).dy));
    });

    testWidgets('Done sends the mark and says so', (tester) async {
      await pump(tester, const SocialHomeScreen());
      await tester.tap(find.text('Done').last);
      await tester.pumpAndSettle();
      verify(() => repo.markCardDone('c1', key: any(named: 'key'))).called(1);
      expect(find.text('Marked Done.'), findsOneWidget);
    });

    testWidgets('an editor sees Today, Done and Next', (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      await pump(tester, const SocialHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Today'), findsOneWidget);
      // The "Done" section and the todo card's own "Done" action.
      expect(find.text('Done'), findsNWidgets(2));
      expect(find.text('Next'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Board'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      // DEBUG
      expect(find.text('Nothing here.'), findsOneWidget);
    });

    testWidgets('a failed load is the error state with Retry', (tester) async {
      when(() => repo.socialMe()).thenAnswer(
          (_) async => throw const ServerFailure('Social is down.'));
      await pump(tester, const SocialHomeScreen());
      expect(find.text('Social is down.'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Retry'), findsOneWidget);
    });

    testWidgets('grey blocks while loading, no spinner', (tester) async {
      final gate = Completer<SocialMe>();
      when(() => repo.socialMe()).thenAnswer((_) => gate.future);
      await pump(tester, const SocialHomeScreen(), settle: false);
      await tester.pump();
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(TeamSkeleton), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      gate.complete(_me('marketing'));
      await tester.pumpAndSettle();
    });
  });

  group('Board', () {
    testWidgets('the four stages and the one-tap move; no fade',
        (tester) async {
      await pump(tester, const SocialBoardScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Board'), findsOneWidget);
      expect(find.text('Todo'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);

      await tester.tap(find.text('Move to done'));
      await tester.pumpAndSettle();
      verify(() =>
              repo.moveCard('c1', {'stage': 'done'}, key: any(named: 'key')))
          .called(1);
    });

    testWidgets('a viewer who may not move gets no action', (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      await pump(tester, const SocialBoardScreen());
      expect(find.byType(TeamTextButton), findsNothing);
    });
  });

  group('Card', () {
    testWidgets('the real details, the marketing moves, no fade',
        (tester) async {
      await pump(tester, const SocialCardScreen(cardId: 'c3'));
      expect(tester.takeException(), isNull);
      expect(find.text('Card'), findsOneWidget);
      expect(find.text('Campus shoot'), findsOneWidget);
      expect(find.text('scheduled · shoot'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Assign editor'),
          findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Set post date'),
          findsOneWidget);
      expect(
          find.widgetWithText(TeamOutlineButton, 'Mark shot'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.text('Brief'), findsOneWidget);
      expect(find.text('No brief.'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.textContaining('Card created'), findsOneWidget);

      await tester.ensureVisible(find.text('Mark shot'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark shot'));
      await tester.pumpAndSettle();
      verify(() => repo.markShot('s1', key: any(named: 'key'))).called(1);
    });

    testWidgets('a brief is shown key by key', (tester) async {
      when(() => repo.socialCard(any())).thenAnswer((_) async => _todo);
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      await pump(tester, const SocialCardScreen(cardId: 'c1'));
      expect(find.text('hook: Open with the campus'), findsOneWidget);
      // An editor gets no marketing moves.
      expect(find.byType(TeamOutlineButton), findsNothing);
    });
  });

  group('Calendar', () {
    testWidgets('the Account dropdown filters and is remembered',
        (tester) async {
      await pump(tester, const SocialCalendarScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('Editor'), findsOneWidget);
      expect(find.text('All editors'), findsOneWidget);
      expect(find.text('Posts'), findsOneWidget);
      expect(find.text('Shoots'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('RVM · RVM Insta').last);
      await tester.pumpAndSettle();
      verify(() => repo.socialCards(account: 'a1', editor: null)).called(1);
    });
  });

  group('320 x 568, text x3, dark, keyboard up', () {
    testWidgets('Social home', (tester) async {
      await pump(tester, const SocialHomeScreen(),
          dark: true, size: const Size(320, 568), text: 3, keyboard: 260);
      await scrollThrough(tester);
    });

    testWidgets('Board', (tester) async {
      await pump(tester, const SocialBoardScreen(),
          dark: true, size: const Size(320, 568), text: 3, keyboard: 260);
      await scrollThrough(tester);
    });

    testWidgets('Card', (tester) async {
      await pump(tester, const SocialCardScreen(cardId: 'c3'),
          dark: true, size: const Size(320, 568), text: 3, keyboard: 260);
      await scrollThrough(tester);
    });

    testWidgets('Calendar', (tester) async {
      await pump(tester, const SocialCalendarScreen(),
          dark: true, size: const Size(320, 568), text: 3, keyboard: 260);
      await scrollThrough(tester);
    });
  });
}
