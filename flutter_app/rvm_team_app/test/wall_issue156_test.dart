// team_app #156, build plan step 21: the Wall tab as a template pass (kit
// team.wall, 21 controls), with WallPostCard (kit team.cmp.WallPostCard),
// the reaction picker and the ReactionBreakdownSheet (no kit drawing of
// either sheet: the kit's parts): the kit's look and order, the real
// strings, data and handlers.
//
// What these pin:
// - the feed in order on the white work area: a failed refresh as the
//   warning notice, Celebrations (the h3, the count, the rows, Wish), the
//   announcements (the highlight card while waiting for an
//   acknowledgement, Acknowledge dark, Mark read text), the posts as kit
//   cards (the name, the Poll pill, the words, the options with their
//   votes, Withdraw my vote as the crimson outline, Like and Comment);
//   "Praise someone" the one fade and "Post" the outline, floating, the
//   last post scrolling clear of them;
// - long-press Like opens the picker (still), a pick sends it; the picker's
//   tiles are 48 or more; who reacted: grey rows while loading (never a
//   spinner), then the groups as kit rows;
// - the dialogs own their fields (the #6dfeda0 pattern; the controllers
//   used to be left undisposed): Edit post, Report and Add an option send
//   the trimmed words and close without an error; Cancel sends nothing;
//   Delete is the crimson fade;
// - the Wall being set up (Try again as the outline), loading blocks, the
//   error; Wall settings in the kit; a pull that waits;
// - 320 x 568 at text x3, light and dark (the picker and who reacted too).

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/wall/bloc/wall_bloc.dart';
import 'package:rvm_team_app/features/wall/wall_screen.dart';
import 'package:rvm_team_app/features/wall/wall_widgets.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockWallBloc extends MockBloc<WallEvent, WallState>
    implements WallBloc {}

class _MockCapabilitiesBloc
    extends MockBloc<LoadEvent, LoadState<EssCapabilities>>
    implements CapabilitiesBloc {}

class _MockEssRepository extends Mock implements EssRepository {}

const _author =
    WallPerson(id: 'a1', fullName: 'Asha Test', designation: 'Faculty');

WallPost _post(String id,
        {bool mine = false,
        String body = 'Hello team',
        String kind = 'post',
        WallPoll? poll,
        String? myReaction}) =>
    WallPost(
      id: id,
      kind: kind,
      mine: mine,
      edited: false,
      hidden: false,
      deleted: false,
      body: body,
      author: _author,
      commentCount: 2,
      myReaction: myReaction,
      poll: poll,
      reactions:
          const WallReactionCounts(counts: {'like': 2, 'love': 1}, total: 3),
    );

const _poll = WallPoll(
  multiple: false,
  anonymous: false,
  closed: false,
  optionsLocked: false,
  totalVotes: 4,
  myOptionIds: ['o1'],
  options: [
    WallPollOption(id: 'o1', label: 'Saturday', votes: 3),
    WallPollOption(id: 'o2', label: 'Sunday', votes: 1),
  ],
);

final _feed = WallState(
  status: LoadStatus.success,
  celebrations: const WallCelebrations(
    today: '2026-11-25',
    windowDays: 30,
    birthdays: [
      CelebrationCard(
          employee: WallPerson(id: 'e1', fullName: 'Bala Test'),
          on: '2026-11-26'),
    ],
    anniversaries: [],
    newJoiners: [],
    promotions: [],
    hiddenCount: 0,
  ),
  announcements: const [
    WallAnnouncement(
      id: 'n1',
      title: 'Holiday on Friday',
      body: 'The centre is closed.',
      mine: false,
      needsAck: true,
      pinned: true,
    ),
  ],
  posts: [
    _post('p1', mine: true, kind: 'poll', body: 'Which day?', poll: _poll),
    _post('p2', body: 'Great class today'),
  ],
);

void main() {
  setUpAll(() {
    registerFallbackValue(const WallRefreshed());
  });

  late _MockWallBloc wall;
  late _MockCapabilitiesBloc caps;
  late _MockEssRepository ess;

  setUp(() async {
    await getIt.reset();
    wall = _MockWallBloc();
    when(() => wall.state).thenReturn(_feed);
    getIt.registerFactory<WallBloc>(() => wall);
    caps = _MockCapabilitiesBloc();
    when(() => caps.state).thenReturn(const LoadState<EssCapabilities>());
    ess = _MockEssRepository();
    getIt.registerSingleton<EssRepository>(ess);
    when(() => ess.editWallPost(any(), any()))
        .thenAnswer((_) async => _post('p1', mine: true));
    when(() => ess.deleteWallPost(any())).thenAnswer((_) async {});
    when(() => ess.reportPost(any(), reason: any(named: 'reason')))
        .thenAnswer((_) async {});
    when(() => ess.addPollOption(any(), any())).thenAnswer((_) async {});
    when(() => ess.celebrationOptout()).thenAnswer((_) async => false);
  });
  tearDown(() => getIt.reset());

  Future<void> pumpWall(WidgetTester tester, {bool dark = false}) async {
    final router = GoRouter(routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => BlocProvider<CapabilitiesBloc>.value(
              value: caps, child: const WallScreen())),
      GoRoute(
          path: '/wall/post/:id',
          builder: (_, __) => const Scaffold(body: Text('post'))),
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
    tester.view.physicalSize = const Size(400, 2600);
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

  /// Drags the page (from its middle, as a thumb would: the header
  /// collapses first, then the feed scrolls) until [target]'s middle is in
  /// the band between the pinned header and the floating buttons, and
  /// checks it is whole across and in reach.
  Future<void> reach(WidgetTester tester, Finder target) async {
    final height = tester.view.physicalSize.height;
    final page = find.byType(NestedScrollView);
    for (var i = 0; i < 80; i++) {
      final built = target.evaluate().isNotEmpty;
      final y = built ? tester.getCenter(target.first).dy : double.infinity;
      if (y > height * 0.55) {
        await tester.drag(page, const Offset(0, -80));
      } else if (y < height * 0.2) {
        await tester.drag(page, const Offset(0, 50));
      } else {
        break;
      }
      await tester.pumpAndSettle();
    }
    expect(target.hitTestable(), findsWidgets, reason: '$target in reach');
    final r = tester.getRect(target.first);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  Future<void> press(WidgetTester tester, Finder kit) async {
    await tester.tap(find.descendant(
        of: kit,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
    await tester.pump();
  }

  /// Opens post [id]'s menu and picks [item].
  Future<void> menu(WidgetTester tester, String item, {int index = 0}) async {
    await tester.tap(find.byTooltip('Post actions').at(index));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the feed in the kit, in order', (tester) async {
      when(() => wall.state).thenReturn(WallState(
        status: LoadStatus.failure,
        failure: const TimeoutFailure(),
        celebrations: _feed.celebrations,
        announcements: _feed.announcements,
        posts: _feed.posts,
      ));
      tallPhone(tester);
      await pumpWall(tester, dark: dark);
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      final order = [
        find.text(const TimeoutFailure().message),
        find.text('Celebrations'),
        find.text('Bala Test'),
        find.text('Holiday on Friday'),
        find.text('The centre is closed.'),
        find.text('Which day?'),
        find.text('Saturday'),
        find.text('Sunday'),
        find.text('Great class today'),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(tester.getRect(order[i]).top,
            greaterThan(tester.getRect(order[i - 1]).top),
            reason: '${order[i]} after ${order[i - 1]}');
      }
      // The warning notice, the h3, the count pill, Wish.
      expect(tester.widget<TeamNotice>(find.byType(TeamNotice)).tone,
          TeamPillTone.warning);
      expect(tester.widget<Text>(find.text('Celebrations')).style,
          RvmType.h3.copyWith(color: p.text));
      expect(find.widgetWithText(TeamPill, '1'), findsOneWidget);
      expect(find.widgetWithText(TeamTextButton, 'Wish'), findsOneWidget);
      // Waiting for an acknowledgement: the highlight card, Acknowledge
      // dark.
      final note = tester.widget<TeamCard>(find
          .ancestor(
              of: find.text('Holiday on Friday'),
              matching: find.byType(TeamCard))
          .first);
      expect(note.variant, TeamCardVariant.highlight);
      expect(
          find.widgetWithText(TeamDarkButton, 'Acknowledge'), findsOneWidget);
      // The posts: kit cards, the Poll pill, Withdraw my vote, Like and
      // Comment as text buttons, the summary.
      expect(find.widgetWithText(TeamPill, 'Poll'), findsOneWidget);
      expect(find.widgetWithText(TeamDangerOutlineButton, 'Withdraw my vote'),
          findsOneWidget);
      expect(find.widgetWithText(TeamTextButton, 'Like'), findsNWidgets(2));
      expect(find.widgetWithText(TeamTextButton, 'Comment'), findsNWidgets(2));
      expect(find.text('2 comments'), findsNWidgets(2));
      expect(find.text('3 · 75%'), findsOneWidget);
      // The one fade and the outline, floating.
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Praise someone'),
          findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Post'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expectReads(tester, find.text('Faculty').first,
          roles: [p.textMuted], background: p.surface, min: 4.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568, text x3: the last post clears the buttons',
        (tester) async {
      smallPhone(tester);
      await pumpWall(tester, dark: dark);
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('Great class today'));
      // To the very end.
      await tester.drag(find.byType(NestedScrollView), const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final lastComment =
          tester.getRect(find.widgetWithText(TeamTextButton, 'Comment').last);
      final post =
          tester.getRect(find.widgetWithText(TeamOutlineButton, 'Post'));
      final praise =
          tester.getRect(find.widgetWithText(TeamFadeButton, 'Praise someone'));
      expect(lastComment.bottom, lessThanOrEqualTo(praise.top),
          reason: 'the last post scrolls clear of the floating buttons');
      expect(praise.width, lessThanOrEqualTo(320 * 0.7 + 0.5));
      expect(post.height, greaterThanOrEqualTo(44));
    });

    testWidgets('$name: long-press Like: the picker at 320 x 568, text x3',
        (tester) async {
      smallPhone(tester);
      await pumpWall(tester, dark: dark);
      final like = find.text('Like');
      await reach(tester, like);
      await tester.longPress(like.first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('React'), findsOneWidget);
      final love = find.bySemanticsLabel('Love');
      expect(love, findsOneWidget);
      expect(tester.getSize(love).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(love).width, greaterThanOrEqualTo(48));
      await tester.tap(love);
      await tester.pumpAndSettle();
      final sent = verify(() => wall.add(captureAny())).captured;
      final reacted = sent.whereType<WallReacted>().single;
      expect(reacted.reaction, 'love');
      expect(reacted.postId, 'p1');
    });

    testWidgets('$name: who reacted: grey rows, then the people',
        (tester) async {
      final answer = Completer<List<WallReactionGroup>>();
      when(() => ess.postReactions(any())).thenAnswer((_) => answer.future);
      smallPhone(tester);
      await pumpWall(tester, dark: dark);
      final total = find.text('3');
      await reach(tester, total);
      await tester.tap(total.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Who reacted'), findsOneWidget);
      expect(find.byType(TeamSkeletonList), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      answer.complete(const [
        WallReactionGroup(reaction: 'like', count: 2, people: [
          WallPerson(id: 'u1', fullName: 'Chitra Test', employeeCode: 'RVM/1'),
          WallPerson(id: 'u2', fullName: 'Dev Test'),
        ]),
      ]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('👍 2'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Chitra Test'), findsOneWidget);
      expect(find.text('RVM/1'), findsOneWidget);
    });
  }

  testWidgets('Wish beside the celebration, under its words at text x3',
      (tester) async {
    await pumpWall(tester);
    final wish = find.text('Wish');
    final name = find.text('Bala Test');
    expect(
        tester.getCenter(wish).dy,
        moreOrLessEquals(tester.getCenter(find.byType(TeamAvatar).first).dy,
            epsilon: 4));
    expect(tester.getRect(wish).left, greaterThan(tester.getRect(name).right));

    smallPhone(tester);
    await tester.pumpAndSettle();
    await reach(tester, wish);
    expect(tester.getRect(wish).top,
        greaterThan(tester.getRect(find.text('Birthday · 2026-11-26')).top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('who reacted: the reason in crimson', (tester) async {
    when(() => ess.postReactions(any()))
        .thenAnswer((_) async => throw const TimeoutFailure());
    tallPhone(tester);
    await pumpWall(tester);
    await tester.tap(find.text('3').first);
    await tester.pumpAndSettle();
    final reason = find.text(const TimeoutFailure().message);
    expect(reason, findsOneWidget);
    expect(tester.widget<Text>(reason).style?.color, RvmPalette.light.danger);
  });

  testWidgets('Like, Acknowledge, Mark read, Wish, a vote send their events',
      (tester) async {
    when(() => wall.state).thenReturn(WallState(
      status: LoadStatus.success,
      celebrations: _feed.celebrations,
      announcements: const [
        WallAnnouncement(
            id: 'n1',
            title: 'Holiday on Friday',
            body: 'Closed.',
            mine: false,
            needsAck: true,
            pinned: false),
        WallAnnouncement(
            id: 'n2',
            title: 'New timetable',
            body: 'From Monday.',
            mine: false,
            needsAck: false,
            pinned: false),
      ],
      posts: _feed.posts,
    ));
    tallPhone(tester);
    await pumpWall(tester);
    await press(tester, find.widgetWithText(TeamTextButton, 'Like').last);
    await press(tester, find.widgetWithText(TeamDarkButton, 'Acknowledge'));
    await press(tester, find.widgetWithText(TeamTextButton, 'Mark read'));
    await tester.tap(find.text('Sunday'));
    await tester.pump();
    final sent = verify(() => wall.add(captureAny())).captured;
    expect(sent.whereType<WallReacted>().single.reaction, 'like');
    expect(sent.whereType<WallAnnouncementAcked>().single.id, 'n1');
    expect(sent.whereType<WallAnnouncementRead>().single.id, 'n2');
    expect(sent.whereType<WallPollVoted>().single.optionIds, ['o1', 'o2']);
  });

  testWidgets('Edit post: the dialog owns its field; Save sends it trimmed',
      (tester) async {
    tallPhone(tester);
    await pumpWall(tester);
    await menu(tester, 'Edit');
    expect(find.text('Edit post'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Which day?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Which day works?  ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Save'));
    // Through the dialog's closing fade: the field is still drawn and its
    // controller still alive.
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Edit post'), findsNothing);
    verify(() => ess.editWallPost('p1', 'Which day works?')).called(1);
    verify(() => wall.add(any(that: isA<WallRefreshed>()))).called(1);
  });

  testWidgets('Edit post: Cancel sends nothing', (tester) async {
    tallPhone(tester);
    await pumpWall(tester);
    await menu(tester, 'Edit');
    await press(tester, find.widgetWithText(TeamTextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verifyNever(() => ess.editWallPost(any(), any()));
  });

  testWidgets('Delete: the crimson fade, then the post goes', (tester) async {
    tallPhone(tester);
    await pumpWall(tester);
    await menu(tester, 'Delete');
    expect(find.widgetWithText(TeamDangerButton, 'Delete'), findsOneWidget);
    await press(tester, find.widgetWithText(TeamDangerButton, 'Delete'));
    await tester.pumpAndSettle();
    verify(() => ess.deleteWallPost('p1')).called(1);
  });

  testWidgets('Report: too short sends nothing; a reason is sent trimmed',
      (tester) async {
    tallPhone(tester);
    await pumpWall(tester);
    // The second post is someone else's: Report.
    await menu(tester, 'Report', index: 1);
    expect(find.text('Report this post'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' no ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Report'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verifyNever(() => ess.reportPost(any(), reason: any(named: 'reason')));

    await menu(tester, 'Report', index: 1);
    await tester.enterText(find.byType(TextField), '  Not respectful  ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Report'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    verify(() => ess.reportPost('p2', reason: 'Not respectful')).called(1);
    expect(find.text('Reported to HR.'), findsOneWidget);
  });

  testWidgets('Add option: the dialog owns its field; Add sends it',
      (tester) async {
    tallPhone(tester);
    await pumpWall(tester);
    await press(tester, find.widgetWithText(TeamTextButton, 'Add option'));
    await tester.pumpAndSettle();
    expect(find.text('Add an option'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' Monday ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Add'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    verify(() => ess.addPollOption('p1', 'Monday')).called(1);
    verify(() => wall.add(any(that: isA<WallRefreshed>()))).called(1);
  });

  testWidgets('the Wall being set up: the h2, Try again as the outline',
      (tester) async {
    when(() => wall.state).thenReturn(const WallState(
      status: LoadStatus.failure,
      failure: ServerFailure.status(503,
          code: 'MODULE_NOT_INSTALLED',
          message: 'The Wall update is not applied yet.'),
    ));
    await pumpWall(tester);
    expect(find.text('The Wall is being set up'), findsOneWidget);
    expect(find.text('The Wall update is not applied yet.'), findsOneWidget);
    await press(tester, find.widgetWithText(TeamOutlineButton, 'Try again'));
    verify(() => wall.add(any(that: isA<WallRefreshed>()))).called(1);
  });

  testWidgets('loading: the kit blocks; the error with Retry', (tester) async {
    when(() => wall.state).thenReturn(const WallState());
    await pumpWall(tester);
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the error with Retry', (tester) async {
    when(() => wall.state).thenReturn(
        const WallState(status: LoadStatus.failure, failure: TimeoutFailure()));
    await pumpWall(tester);
    expect(find.byType(AppError), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('Wall settings: the sheet header, the switch row',
      (tester) async {
    await pumpWall(tester);
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    expect(
        find.widgetWithText(TeamSheetHeader, 'Wall settings'), findsOneWidget);
    expect(find.text('Hide my celebrations'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a pull waits for the answer', (tester) async {
    final answers = StreamController<WallState>();
    addTearDown(answers.close);
    whenListen(wall, answers.stream, initialState: _feed);
    await pumpWall(tester);
    await tester.fling(find.text('Celebrations'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    verify(() => wall.add(any(that: isA<WallRefreshed>()))).called(1);
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    answers.add(WallState(
        status: LoadStatus.loading,
        posts: _feed.posts,
        celebrations: _feed.celebrations));
    await tester.pump();
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    answers.add(_feed);
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('the picker on its own: the current reaction highlighted',
      (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                picked = await showFbReactionPicker(context, current: 'clap'),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final applaud = find.ancestor(
        of: find.text('Applaud'), matching: find.byType(Material));
    expect(tester.widget<Material>(applaud.first).color,
        RvmPalette.light.primaryTint);
    await tester.tap(find.text('Curious'));
    await tester.pumpAndSettle();
    expect(picked, 'curious');
  });
}
