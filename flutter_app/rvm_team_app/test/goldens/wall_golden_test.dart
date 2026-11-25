// team_app #156, build plan step 21: the Wall tab (kit team.wall, a template
// pass: the kit's look and order, the real strings and handlers), its posts
// (team.cmp.WallPostCard), the reaction picker and who reacted (no kit
// drawing of either sheet: the kit's parts, "needs design").
//
// - wall: the tab's shell header (the logo, Wall desk, Settings, Refresh),
//   Celebrations (the h3, the count, a row with Wish), an announcement
//   waiting for its acknowledgement (the highlight card, Acknowledge dark),
//   a poll post (the Poll pill, the options with their votes, your vote's
//   check, Withdraw my vote, Add option and Close poll) and a post with
//   its reactions, Like and Comment; Praise someone (the one fade) and Post
//   floating; on a 320 x 1500 phone;
// - wall_picker: long-press Like's sheet, "Applaud" the current reaction;
// - wall_who_reacted: who reacted, a group as kit rows.
//
// No post carries a time (its "5m" would change with the clock).

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/wall/bloc/wall_bloc.dart';
import 'package:rvm_team_app/features/wall/wall_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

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
        required String body,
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
      reactions: const WallReactionCounts(
          counts: {'like': 2, 'love': 1, 'clap': 1}, total: 4),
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
      body: 'The centre is closed on Friday for the festival.',
      mine: false,
      needsAck: true,
      pinned: true,
    ),
  ],
  posts: [
    _post('p1',
        mine: true,
        kind: 'poll',
        body: 'Which day suits the workshop?',
        poll: const WallPoll(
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
        )),
    _post('p2', body: 'Great class today, thank you all.', myReaction: 'clap'),
  ],
);

void main() {
  setUp(() async {
    await getIt.reset();
    final wall = _MockWallBloc();
    when(() => wall.state).thenReturn(_feed);
    getIt.registerFactory<WallBloc>(() => wall);
    final ess = _MockEssRepository();
    when(() => ess.postReactions(any())).thenAnswer((_) async => const [
          WallReactionGroup(reaction: 'like', count: 2, people: [
            WallPerson(
                id: 'u1', fullName: 'Chitra Test', employeeCode: 'RVM/1'),
            WallPerson(id: 'u2', fullName: 'Dev Test', employeeCode: 'RVM/2'),
          ]),
          WallReactionGroup(reaction: 'love', count: 1, people: [
            WallPerson(id: 'u3', fullName: 'Esha Test'),
          ]),
        ]);
    getIt.registerSingleton<EssRepository>(ess);
  });
  tearDown(() => getIt.reset());

  Widget wrap(Widget app) {
    final caps = _MockCapabilitiesBloc();
    when(() => caps.state).thenReturn(const LoadState<EssCapabilities>());
    return BlocProvider<CapabilitiesBloc>.value(value: caps, child: app);
  }

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('wall $theme', (tester) async {
      await expectScreenGolden(tester, 'wall',
          size: const Size(320, 1500),
          screen: const WallScreen(),
          dark: dark,
          wrap: wrap);
    });

    testWidgets('wall_picker $theme', (tester) async {
      await expectScreenGolden(tester, 'wall_picker',
          size: const Size(320, 1500),
          screen: const WallScreen(),
          dark: dark,
          wrap: wrap, before: (tester) async {
        await tester.longPress(find.text('Applaud'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
      });
    });

    testWidgets('wall_who_reacted $theme', (tester) async {
      await expectScreenGolden(tester, 'wall_who_reacted',
          size: const Size(320, 1500),
          screen: const WallScreen(),
          dark: dark,
          wrap: wrap, before: (tester) async {
        await tester.tap(find.text('4').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
      });
    });
  }
}
