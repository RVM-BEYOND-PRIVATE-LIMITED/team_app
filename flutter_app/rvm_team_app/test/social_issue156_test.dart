// team_app #167 / Pack 02: the social screens and the role split.
//
// Marketing: home (dark stat block, New card, Needs attention, Today, quick
// links), board (search, filter, stage tabs with counts, editor chips, swipe
// right), card (dark header, brief, parent shoot, history, move back),
// calendar (week strip + list, account by brand, editor chips), the kitty,
// pending since long and shoots. An editor: My cards, Overdue / Today / Next,
// Brief and Mark done. A tagged person sees the shoots under My Tasks >
// Shoots (pinned in my_tasks_issue156_test).
//
// No performance number may be drawn.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/social/social_gate.dart';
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

SocialCard _card(
  String id,
  String title, {
  String stage = 'todo',
  String? editorId,
  String? editorName,
  String? postDate,
  String? doneAt,
  String? deadline,
  String kind = 'post',
}) =>
    SocialCard.tryParse({
      'id': id,
      'kind': kind,
      'title': title,
      'stage': stage,
      if (editorId != null)
        'editor': {'employee_id': editorId, 'name': editorName ?? 'Editor'},
      'accounts': [
        {
          'id': 'a1',
          'brand': 'RVM',
          'platform': 'instagram',
          'name': 'RVM Insta'
        }
      ],
      'brief': {
        'hook': 'Open with the campus',
        'reference': 'https://drive.example/brief',
        'notes': 'Shoot the new lab',
      },
      'deadline': deadline,
      'post_date': postDate,
      'done_at': doneAt,
    })!;

final _todo = _card('c1', 'Launch reel',
    editorId: 'e1', editorName: 'Asha', postDate: '2026-12-02');
final _done = _card('c2', 'Founders day',
    stage: 'done',
    editorId: 'e2',
    editorName: 'Ravi',
    doneAt: '2026-11-01T10:00:00Z');
final _scheduled = _card('c3', 'Campus tour',
    stage: 'scheduled',
    editorId: 'e1',
    editorName: 'Asha',
    postDate: '2026-12-03T19:00:00Z');
final _live = _card('c4', 'Batch launch',
    stage: 'live', editorId: 'e2', editorName: 'Ravi');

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
  'progress': {'cuts': 4, 'live': 2},
})!;

final _shootCard = SocialCard.tryParse({
  'id': 'c3',
  'kind': 'shoot',
  'title': 'Campus shoot',
  'stage': 'scheduled',
  'editor': {'employee_id': 'e1', 'name': 'Asha'},
  'accounts': [
    {'id': 'a1', 'brand': 'RVM', 'platform': 'instagram', 'name': 'RVM Insta'}
  ],
  'brief': {},
  'post_date': '2026-12-03T19:00:00Z',
  'shoot': {
    'id': 's1',
    'card_id': 'c3',
    'day': '2026-12-03',
    'start_time': '11:00',
    'minutes': 60,
    'place': 'Main gate',
    'prepare': 'Two mics',
    'status': 'booked',
    'people': [
      {'employee_id': 'e2', 'name': 'Ravi'},
    ],
    'progress': {'cuts': 4, 'live': 2},
  },
})!;

final _cut = SocialCard.tryParse({
  'id': 'cut1',
  'kind': 'cut',
  'title': 'Cut one',
  'stage': 'todo',
  'parent_shoot': 'c3',
  'editor': {'employee_id': 'e1', 'name': 'Asha'},
  'accounts': const [],
  'brief': {'notes': 'Use the lab shot'},
})!;

final _event = SocialCardEvent.tryParse({
  'id': 'ev1',
  'type': 'created',
  'by': 'Asha',
  'at': '2026-11-20T10:00:00Z',
})!;

SocialMe _me(String role) =>
    SocialMe(employeeId: 'e1', name: 'Asha', role: role, shoots: const []);

SocialHome _marketingHome() => SocialHome(
      role: 'marketing',
      stuck: [_todo],
      kitty: [_done],
      todayPosts: [_scheduled],
      todayShoots: [_shoot],
    );

SocialHome _editorHome() => SocialHome(
      role: 'editor',
      stuck: const [],
      kitty: const [],
      todayPosts: const [],
      todayShoots: const [],
      overdue: [
        _card('c1', 'Overdue reel',
            editorId: 'e1',
            editorName: 'Asha',
            deadline: '2026-11-27')
      ],
      today: [
        _card('c2', 'Today reel', editorId: 'e1', editorName: 'Asha')
      ],
      next: [
        _card('c3', 'Next reel',
            editorId: 'e1', editorName: 'Asha', deadline: '2026-12-02')
      ],
    );

void main() {
  late _MockStage2 repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _MockStage2();
    when(() => repo.socialMe()).thenAnswer((_) async => _me('marketing'));
    when(() => repo.socialHome()).thenAnswer((_) async => _marketingHome());
    when(() => repo.socialCards()).thenAnswer(
        (_) async => [_todo, _done, _scheduled, _live]);
    when(() => repo.socialCards(
            stage: any(named: 'stage'),
            account: any(named: 'account'),
            editor: any(named: 'editor')))
        .thenAnswer((_) async => [_todo, _done, _scheduled, _live]);
    when(() => repo.socialCard(any())).thenAnswer((_) async => _shootCard);
    when(() => repo.cardEvents(any())).thenAnswer((_) async => [_event]);
    when(() => repo.socialAccounts()).thenAnswer((_) async => [_account]);
    when(() => repo.socialKitty())
        .thenAnswer((_) async => [_done, _scheduled]);
    when(() => repo.socialStuck())
        .thenAnswer((_) async => [_todo, _done]);
    when(() => repo.socialSearch(any()))
        .thenAnswer((_) async => [_scheduled]);
    when(() => repo.socialCalendar(
            from: any(named: 'from'),
            to: any(named: 'to'),
            account: any(named: 'account'),
            editor: any(named: 'editor')))
        .thenAnswer((_) async => (
              cards: [_todo, _scheduled],
              shoots: [_shoot],
            ));
    when(() => repo.shoots(
            from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => [_shoot]);
    when(() => repo.shoots()).thenAnswer((_) async => [_shoot]);
    when(() => repo.myShoots()).thenAnswer((_) async => [_shoot]);
    when(() => repo.markCardDone(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.moveCard(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.markShot(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.bookShoot(any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.freeSlots(
            from: any(named: 'from'),
            employeeIds: any(named: 'employeeIds'),
            minutes: any(named: 'minutes')))
        .thenAnswer((_) async => const <FreeSlot>[]);
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(getIt.reset);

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

  group('Marketing home', () {
    testWidgets('stat block, New card, Needs attention, Today and quick links',
        (tester) async {
      await pump(tester, const SocialHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Social media'), findsOneWidget);
      expect(find.text('Stuck'), findsOneWidget);
      expect(find.text('In the kitty'), findsOneWidget);
      expect(find.text('Posting today'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'New card'), findsOneWidget);
      expect(find.text('Needs attention'), findsOneWidget);
      expect(find.text('Oldest first'), findsOneWidget);
      expect(find.text('Launch reel'), findsOneWidget);
      expect(find.text('See all pending'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Campus tour'), findsOneWidget);
      expect(find.text('Campus shoot'), findsOneWidget);
      expect(find.text('The kitty'), findsOneWidget);
      expect(find.text('Shoots'), findsOneWidget);
      expect(find.text('Accounts'), findsOneWidget);
      // No performance label.
      for (final banned in [
        'Ideas',
        'Performance',
        'Website',
        'Priority',
        'Difficulty',
        'Quality',
        'Vertical',
        'Content type',
      ]) {
        expect(find.text(banned), findsNothing, reason: banned);
      }
    });

    testWidgets('the Board and Calendar actions open their screens',
        (tester) async {
      await pump(tester, const SocialHomeScreen());
      expect(find.byTooltip('Board'), findsOneWidget);
      expect(find.byTooltip('Calendar'), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsOneWidget);
    });

    testWidgets('an editor gets My cards, Overdue / Today / Next and Mark done',
        (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      when(() => repo.socialHome()).thenAnswer((_) async => _editorHome());
      await pump(tester, const SocialHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('My cards'), findsOneWidget);
      expect(find.text('Overdue'), findsWidgets);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('Next'), findsWidgets);
      expect(find.text('Brief'), findsNWidgets(2));
      expect(find.text('"Open with the campus"'), findsNWidgets(2));
      expect(find.widgetWithText(TeamFadeButton, 'Mark done'),
          findsNWidgets(2));
      expect(find.text('On shift'), findsNothing);
      expect(find.widgetWithText(TeamFadeButton, 'New card'), findsNothing);
      expect(find.text('Board'), findsNothing);
      expect(find.text('Calendar'), findsNothing);

      await tester.tap(find.widgetWithText(TeamFadeButton, 'Mark done').first);
      await tester.pumpAndSettle();
      verify(() => repo.markCardDone('c1', key: any(named: 'key'))).called(1);
      expect(find.text('Marked Done.'), findsOneWidget);
    });

    testWidgets('a failed load is the error state with Retry', (tester) async {
      when(() => repo.socialMe())
          .thenAnswer((_) async => throw const ServerFailure('Social is down.'));
      await pump(tester, const SocialHomeScreen());
      expect(find.text('Social is down.'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Retry'), findsOneWidget);
    });

    testWidgets('a 403 MODULE_DENIED is the notice, not the raw crash',
        (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => throw const ForbiddenFailure(
          'This module is not open to your role.',
          'MODULE_DENIED'));
      await pump(tester, const SocialHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('The social media team is not open to you.'),
          findsOneWidget);
      expect(find.text('This module is not open to your role.'), findsNothing);
    });

    testWidgets('a non-member sees the notice, and /social/home is not asked',
        (tester) async {
      // Regression: clicking Social as a role the backend does not put on the
      // social team used to call /social/home, which answers 403
      // MODULE_DENIED and crashed the screen with the raw failure.
      when(() => repo.socialMe()).thenAnswer((_) async => _me(''));
      await pump(tester, const SocialHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('The social media team is not open to you.'),
          findsOneWidget);
      verifyNever(() => repo.socialHome());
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
    testWidgets('stage tabs with counts, editor chips, helper and New card',
        (tester) async {
      await pump(tester, const SocialBoardScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Board'), findsOneWidget);
      expect(find.text('To do'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('All editors'), findsOneWidget);
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('Launch reel'), findsOneWidget);
      expect(find.text('Swipe a card right to move it to the next stage. '
          'Tap it for details.'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'New card'), findsOneWidget);
      expect(find.byTooltip('Search'), findsOneWidget);
      expect(find.byTooltip('Filter'), findsOneWidget);
    });

    testWidgets('swiping a To do card right moves it to Done', (tester) async {
      await pump(tester, const SocialBoardScreen());
      await tester.drag(
          find.byKey(const ValueKey('board-c1')), const Offset(400, 0));
      await tester.pumpAndSettle();
      verify(() => repo.moveCard('c1', {'stage': 'done'},
          key: any(named: 'key'))).called(1);
    });

    testWidgets('search reads /social/search and lists all stages',
        (tester) async {
      await pump(tester, const SocialBoardScreen());
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'campus');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      verify(() => repo.socialSearch('campus')).called(1);
      expect(find.textContaining('cards found, all stages'), findsOneWidget);
      expect(find.text('Campus tour'), findsOneWidget);
    });

    testWidgets('an editor filter shows only that editor', (tester) async {
      await pump(tester, const SocialBoardScreen());
      await tester.tap(find.text('Ravi'));
      await tester.pumpAndSettle();
      expect(find.text('Launch reel'), findsNothing);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Founders day'), findsOneWidget);
      expect(find.text('Launch reel'), findsNothing);
    });

    testWidgets('an editor does not get the marketing board', (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      await pump(tester, const SocialBoardScreen());
      expect(find.text('The board is for marketing.'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'New card'), findsNothing);
    });
  });

  group('Card', () {
    testWidgets('a scheduled card: dark header, post block, brief, history',
        (tester) async {
      when(() => repo.socialCard(any())).thenAnswer((_) async => _scheduled);
      await pump(tester, const SocialCardScreen(cardId: 'c3'));
      expect(tester.takeException(), isNull);
      expect(find.text('Card'), findsOneWidget);
      expect(find.text('Campus tour'), findsOneWidget);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('Single video'), findsOneWidget);
      expect(find.textContaining('Editor Asha · post'), findsOneWidget);
      expect(find.text('Post'), findsOneWidget);
      expect(find.text('Post on'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Change date'),
          findsOneWidget);
      expect(find.text('Brief'), findsOneWidget);
      expect(find.text('Hook'), findsOneWidget);
      expect(find.text('Open with the campus'), findsOneWidget);
      expect(find.text('Reference'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.textContaining('Card created'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Move back to To do'),
          findsOneWidget);
      // No duplicate/delete/edit when the API has no route for them.
      expect(find.byTooltip('Edit'), findsNothing);
      expect(find.byTooltip('More'), findsNothing);
      // Mark live has no backend shape yet (#779).
      expect(find.text('Mark live'), findsNothing);
    });

    testWidgets('a cut card shows its parent shoot row', (tester) async {
      when(() => repo.socialCard('cut1')).thenAnswer((_) async => _cut);
      when(() => repo.socialCard('c3')).thenAnswer((_) async => _shootCard);
      await pump(tester, const SocialCardScreen(cardId: 'cut1'));
      expect(find.text('Cut one'), findsOneWidget);
      expect(find.text('Cut'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Set post date'),
          findsOneWidget);
      expect(find.text('Shoot'), findsOneWidget);
      expect(find.text('Part of this shoot · 2 of 4 cuts live'), findsOneWidget);
    });

    testWidgets('a shoot card: the shoot block and Mark shot only',
        (tester) async {
      await pump(tester, const SocialCardScreen(cardId: 'c3'));
      expect(tester.takeException(), isNull);
      expect(find.text('Campus shoot'), findsOneWidget);
      expect(find.text('Shoot'), findsWidgets);
      expect(find.widgetWithText(TeamFadeButton, 'Set post date'),
          findsNothing);
      expect(find.widgetWithText(TeamOutlineButton, 'Move back to To do'),
          findsNothing);
      expect(find.widgetWithText(TeamOutlineButton, 'Mark shot'),
          findsOneWidget);
      expect(find.text('Main gate'), findsOneWidget);
      expect(find.text('Prepare: Two mics'), findsOneWidget);
      expect(find.text('With: Ravi'), findsOneWidget);
      expect(find.text('2 of 4 cuts live'), findsOneWidget);

      await tester.ensureVisible(find.text('Mark shot'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark shot'));
      await tester.pumpAndSettle();
      verify(() => repo.markShot('s1', key: any(named: 'key'))).called(1);
    });

    testWidgets('an editor gets Mark done, no marketing move', (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      when(() => repo.socialCard(any())).thenAnswer((_) async => _todo);
      await pump(tester, const SocialCardScreen(cardId: 'c1'));
      expect(find.text('Open with the campus'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Mark done'), findsOneWidget);
      expect(find.byType(TeamOutlineButton), findsNothing);
    });
  });

  group('Pending since long', () {
    testWidgets('the stats, the rows and the day pills', (tester) async {
      await pump(tester, const SocialStuckScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Pending since long'), findsOneWidget);
      expect(find.text('Past the limit'), findsOneWidget);
      expect(find.text('Oldest wait'), findsOneWidget);
      expect(find.text('Launch reel'), findsOneWidget);
      expect(find.text('Founders day'), findsOneWidget);
      expect(find.textContaining('Limits: 48 hours'), findsOneWidget);
    });
  });

  group('Shoots', () {
    testWidgets('Book a shoot on top and the real shoots below',
        (tester) async {
      await pump(tester, const SocialShootsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Shoots'), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Book a shoot'),
          findsOneWidget);
      expect(find.text('Campus shoot'), findsOneWidget);
      expect(find.text('Main gate'), findsOneWidget);
    });
  });

  group('Kitty', () {
    testWidgets('the three stats and Set / Change post date', (tester) async {
      await pump(tester, const SocialKittyScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('The kitty'), findsOneWidget);
      expect(find.text('Not live yet'), findsOneWidget);
      expect(find.text('Longest wait'), findsOneWidget);
      expect(find.text('No post date'), findsOneWidget);
      expect(find.text('Founders day'), findsOneWidget);
      expect(find.text('Campus tour'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Set post date'),
          findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Change post date'),
          findsOneWidget);
    });

    testWidgets('an empty kitty is the empty state', (tester) async {
      when(() => repo.socialKitty()).thenAnswer((_) async => const []);
      await pump(tester, const SocialKittyScreen());
      expect(find.text('The kitty is empty'), findsOneWidget);
    });
  });

  group('Calendar', () {
    testWidgets('the week strip, the account by brand and the list below',
        (tester) async {
      final todayCard = _card('today', 'Today reel',
          postDate: DateTime.now().toIso8601String());
      final todayShoot = SocialShoot.tryParse({
        'id': 'today-shoot',
        'card_id': 'today',
        'title': 'Today shoot',
        'day': DateTime.now().toIso8601String(),
        'start_time': '11:00',
        'minutes': 60,
        'place': 'Main gate',
        'status': 'booked',
        'people': const [],
        'progress': const {'cuts': 0, 'live': 0},
      })!;
      when(() => repo.socialCalendar(
              from: any(named: 'from'),
              to: any(named: 'to'),
              account: any(named: 'account'),
              editor: any(named: 'editor')))
          .thenAnswer((_) async => (
                cards: [todayCard, _scheduled],
                shoots: [todayShoot, _shoot],
              ));
      await pump(tester, const SocialCalendarScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('All accounts'), findsOneWidget);
      expect(find.text('All editors'), findsOneWidget);
      expect(find.text('Posts'), findsOneWidget);
      expect(find.text('Shoots'), findsOneWidget);
      expect(find.text('Orange dot = post · black dot = shoot'),
          findsOneWidget);

      await tester.tap(find.text('All accounts'));
      await tester.pumpAndSettle();
      expect(find.text('RVM'), findsOneWidget);
      await tester.tap(find.text('RVM Insta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      verify(() => repo.socialCalendar(
            from: any(named: 'from'),
            to: any(named: 'to'),
            account: 'a1',
            editor: null,
          )).called(1);
    });

    testWidgets('the List toggle drops the week strip', (tester) async {
      await pump(tester, const SocialCalendarScreen());
      expect(find.text('Orange dot = post · black dot = shoot'),
          findsOneWidget);
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      expect(find.text('Orange dot = post · black dot = shoot'), findsNothing);
      expect(find.text('Posts'), findsWidgets);
    });
  });

  group('Marketing-only screens', () {
    testWidgets('marketing passes the gate to the screen', (tester) async {
      await pump(
          tester,
          const SocialMarketingGate(
              title: 'Calendar', child: SocialCalendarScreen()));
      expect(tester.takeException(), isNull);
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('This screen is for marketing.'), findsNothing);
    });

    testWidgets('an editor gets a notice and the screen is not loaded',
        (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      await pump(
          tester,
          const SocialMarketingGate(
              title: 'Calendar', child: SocialCalendarScreen()));
      expect(find.text('This screen is for marketing.'), findsOneWidget);
      verifyNever(() => repo.socialCalendar(
            from: any(named: 'from'),
            to: any(named: 'to'),
            account: any(named: 'account'),
            editor: any(named: 'editor'),
          ));
    });
  });

  group('320 x 568, text x3, dark, keyboard up', () {
    testWidgets('Editor home', (tester) async {
      when(() => repo.socialMe()).thenAnswer((_) async => _me('editor'));
      when(() => repo.socialHome()).thenAnswer((_) async => _editorHome());
      await pump(tester, const SocialHomeScreen(),
          dark: true, size: const Size(320, 568), text: 3, keyboard: 260);
      await scrollThrough(tester);
    });

    for (final (name, screen) in <(String, Widget)>[
      ('Marketing home', const SocialHomeScreen()),
      ('Board', const SocialBoardScreen()),
      ('Card', const SocialCardScreen(cardId: 'c3')),
      ('Kitty', const SocialKittyScreen()),
      ('Calendar', const SocialCalendarScreen()),
      ('Pending since long', const SocialStuckScreen()),
      ('Shoots', const SocialShootsScreen()),
    ]) {
      testWidgets(name, (tester) async {
        await pump(tester, screen,
            dark: true, size: const Size(320, 568), text: 3, keyboard: 260);
        await scrollThrough(tester);
      });
    }
  });
}
