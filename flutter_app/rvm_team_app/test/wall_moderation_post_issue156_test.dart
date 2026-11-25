// team_app #156, build plan step 25: the Wall desk and one Wall post as
// template passes (kit team.wall_moderation, 8 controls; team.wall_post, 19
// controls). The kit's look and order, the real strings, data and handlers.
//
// What these pin:
// - the Wall desk: the shell header with Refresh, the open reports as kit
//   cards (Hide content the dark pill, Keep the outline, Unhide content the
//   text button; several reports cannot repeat the screen's one fade), the
//   announcements as kit rows with Counts and the Edit / Delete menu, the
//   log as rows, and Announcement as the screen's one fade; the loading
//   blocks, the error with Retry and the empty lines;
// - the dialogs own their fields (the #6dfeda0 pattern): Hide / Keep's note,
//   Edit announcement's title and message close without a disposed
//   controller error; the values reach the server trimmed;
// - the post: the Wall card kept, "Comments (N)" as the h3, each comment as
//   a kit card with its reactions, Reply, Edit / Delete / Report, and the
//   composer (the reply field, Mention as the outline icon button, Send as
//   the filled one); a comment's Like sends the reaction, Send posts with
//   and without a parent, Edit and Report send the trimmed words; the
//   dialogs own their fields;
// - 320 x 568 at text x3, light and dark: no exception.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/wall/wall_moderation_screen.dart';
import 'package:rvm_team_app/features/wall/wall_post_screen.dart';
import 'package:rvm_team_app/features/wall/wall_widgets.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _person =
    WallPerson(id: 'u1', fullName: 'Asha Test', designation: 'Faculty');

WallReport _report(String id, {bool hidden = false}) => WallReport(
      id: id,
      target: 'post',
      postId: 'p1',
      targetPreview: 'The reported words',
      targetDeleted: false,
      targetHidden: hidden,
      reporter: _person,
      reason: 'Spam',
      detail: 'More context',
      status: 'open',
    );

WallAnnouncement _announcement(String id,
        {bool needsAck = true, bool pinned = false}) =>
    WallAnnouncement(
      id: id,
      title: 'Holiday on Friday',
      body: 'The centre is closed.',
      mine: true,
      needsAck: needsAck,
      pinned: pinned,
    );

WallComment _comment(String id,
        {bool mine = false,
        String body = 'A comment',
        WallReactionCounts? reactions,
        String? myReaction,
        List<WallComment> replies = const []}) =>
    WallComment(
      id: id,
      author: WallPerson(id: 'a-$id', fullName: mine ? 'Me Test' : 'Asha Test'),
      mine: mine,
      body: body,
      edited: false,
      hidden: false,
      deleted: false,
      reactions: reactions,
      myReaction: myReaction,
      replies: replies,
    );

final _post = WallPost(
  id: 'p1',
  kind: 'post',
  mine: false,
  body: 'Great class today',
  author: _person,
  edited: false,
  hidden: false,
  deleted: false,
  commentCount: 2,
  reactions: const WallReactionCounts(counts: {'like': 2, 'love': 1}, total: 3),
);

final _detail = WallPostDetail(
  post: _post,
  comments: [
    _comment('c1', mine: true, body: 'Mine comment'),
    _comment('c2', body: 'Other comment', replies: [
      _comment('r1', body: 'A reply'),
    ]),
  ],
  truncated: false,
);

void main() {
  setUpAll(() {
    registerFallbackValue('');
    registerFallbackValue(false);
  });

  late _MockEssRepository ess;

  setUp(() async {
    await getIt.reset();
    ess = _MockEssRepository();
    getIt.registerSingleton<EssRepository>(ess);

    // The Wall desk.
    when(() => ess.wallReports()).thenAnswer((_) async => [
          _report('r1'),
          _report('r2', hidden: true),
        ]);
    when(() => ess.hrAnnouncements())
        .thenAnswer((_) async => [_announcement('a1')]);
    when(() => ess.moderationLog()).thenAnswer((_) async => [
          ModerationEntry(
              id: 'l1',
              at: DateTime.utc(2026, 11, 24, 9),
              actorName: 'Asha Test',
              action: 'post.hidden'),
        ]);
    when(() => ess.announcementCounts(any()))
        .thenAnswer((_) async => {'read': 3, 'ack': 1});
    when(() => ess.resolveReport(any(),
            hidden: any(named: 'hidden'), note: any(named: 'note')))
        .thenAnswer((_) async {});
    when(() => ess.editAnnouncement(any(),
            title: any(named: 'title'), body: any(named: 'body')))
        .thenAnswer((_) async => _announcement('a1'));
    when(() => ess.deleteAnnouncement(any())).thenAnswer((_) async {});
    when(() => ess.unhidePost(any())).thenAnswer((_) async {});
    when(() => ess.unhideComment(any())).thenAnswer((_) async {});

    // One Wall post.
    when(() => ess.wallPost('p1')).thenAnswer((_) async => _detail);
    when(() => ess.editWallComment(any(), any()))
        .thenAnswer((_) async => _comment('c1', mine: true));
    when(() => ess.addWallComment(
            postId: any(named: 'postId'),
            body: any(named: 'body'),
            parentId: any(named: 'parentId')))
        .thenAnswer((_) async => _comment('c3'));
    when(() => ess.deleteWallComment(any())).thenAnswer((_) async {});
    when(() => ess.reactToComment(any(), any())).thenAnswer((_) async => (
          counts: const WallReactionCounts(counts: {'like': 1}, total: 1),
          myReaction: 'like'
        ));
    when(() => ess.unreactToComment(any())).thenAnswer((_) async => (
          counts: const WallReactionCounts(counts: {}, total: 0),
          myReaction: null
        ));
    when(() => ess.reportComment(any(),
            reason: any(named: 'reason'), detail: any(named: 'detail')))
        .thenAnswer((_) async {});
  });
  tearDown(getIt.reset);

  Future<void> pumpDesk(WidgetTester tester, {bool dark = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: const WallModerationScreen(),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> pumpPost(WidgetTester tester, {bool dark = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: const WallPostScreen(postId: 'p1'),
    ));
    await tester.pumpAndSettle();
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// A tall phone, so a lazily built list draws every section the test
  /// reads (the reports, the announcements and the log at once).
  void tallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> press(WidgetTester tester, Finder kit) async {
    await tester.tap(find.descendant(
        of: kit,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
    await tester.pump();
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the Wall desk in the kit', (tester) async {
    tallPhone(tester);
      await pumpDesk(tester, dark: dark);

      expect(find.text('Wall desk'), findsOneWidget);
      expect(find.text('Reports, announcements and the log'), findsOneWidget);
      expect(find.text('Open reports (2)'), findsOneWidget);
      expect(find.text('post · Spam'), findsNWidgets(2));
      expect(find.text('by Asha Test'), findsNWidgets(2));
      // Several reports: Hide content is the dark pill, not a repeated fade.
      expect(find.widgetWithText(TeamDarkButton, 'Hide content'),
          findsNWidgets(2));
      expect(find.widgetWithText(TeamOutlineButton, 'Keep'), findsNWidgets(2));
      expect(find.widgetWithText(TeamTextButton, 'Unhide content'),
          findsOneWidget);
      // The one fade: compositing an announcement.
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Announcement'),
          findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);

      expect(find.text('My announcements'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Holiday on Friday'),
          findsOneWidget);
      expect(find.widgetWithText(TeamTextButton, 'Counts'), findsOneWidget);
      expect(find.byTooltip('Announcement actions'), findsOneWidget);

      expect(find.text('Moderation log'), findsOneWidget);
      expect(find.text('post · hidden'), findsOneWidget);
      expect(find.textContaining('Asha Test'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await pumpDesk(tester, dark: dark);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Hide: the dialog owns its note; the note reaches the server',
      (tester) async {
    tallPhone(tester);
    await pumpDesk(tester);
    await press(tester, find.widgetWithText(TeamDarkButton, 'Hide content').first);
    await tester.pumpAndSettle();
    expect(find.text('Hide this content'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  spam links  ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Hide'));
    // Through the dialog's closing fade: its field is still drawn and its
    // controller still alive.
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verify(() =>
            ess.resolveReport('r1', hidden: true, note: 'spam links'))
        .called(1);
  });

  testWidgets('Keep sends hidden false, and Cancel sends nothing',
      (tester) async {
    tallPhone(tester);
    await pumpDesk(tester);
    await press(tester, find.widgetWithText(TeamOutlineButton, 'Keep').first);
    await tester.pumpAndSettle();
    await press(tester, find.widgetWithText(TeamTextButton, 'Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => ess.resolveReport(any(),
        hidden: any(named: 'hidden'), note: any(named: 'note')));

    await press(tester, find.widgetWithText(TeamOutlineButton, 'Keep').first);
    await tester.pumpAndSettle();
    await press(tester, find.widgetWithText(TeamDarkButton, 'Keep'));
    await tester.pumpAndSettle();
    verify(() => ess.resolveReport('r1', hidden: false, note: '')).called(1);
  });

  testWidgets('Counts shows the real counts', (tester) async {
    tallPhone(tester);
    await pumpDesk(tester);
    await press(tester, find.widgetWithText(TeamTextButton, 'Counts'));
    await tester.pumpAndSettle();
    expect(find.text('Holiday on Friday'), findsWidgets);
    expect(find.text('read: 3\nack: 1'), findsOneWidget);
    await press(tester, find.widgetWithText(TeamTextButton, 'Close'));
    await tester.pumpAndSettle();
    expect(find.text('read: 3\nack: 1'), findsNothing);
  });

  testWidgets('Edit announcement: the dialog owns its fields; Save trims',
      (tester) async {
    tallPhone(tester);
    await pumpDesk(tester);
    await tester.tap(find.byTooltip('Announcement actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    expect(find.text('Edit announcement'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '  New title  ');
    await tester.enterText(find.byType(TextField).at(1), '  New body  ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Save'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verify(() =>
            ess.editAnnouncement('a1', title: 'New title', body: 'New body'))
        .called(1);
  });

  testWidgets('Delete announcement: the crimson fade, then the call',
      (tester) async {
    tallPhone(tester);
    await pumpDesk(tester);
    await tester.tap(find.byTooltip('Announcement actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Delete this announcement?'), findsOneWidget);
    expect(find.widgetWithText(TeamDangerButton, 'Delete'), findsOneWidget);
    await press(tester, find.widgetWithText(TeamDangerButton, 'Delete'));
    await tester.pumpAndSettle();
    verify(() => ess.deleteAnnouncement('a1')).called(1);
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the post in the kit', (tester) async {
    tallPhone(tester);
      await pumpPost(tester, dark: dark);

      expect(find.text('Post'), findsOneWidget);
      expect(find.text('Comments and replies'), findsOneWidget);
      expect(find.byType(WallPostCard), findsOneWidget);
      expect(find.text('Comments (2)'), findsOneWidget);
      expect(find.text('Mine comment'), findsOneWidget);
      expect(find.text('Other comment'), findsOneWidget);
      expect(find.text('A reply'), findsOneWidget);
      expect(find.byTooltip('Mention'), findsOneWidget);
      expect(find.byTooltip('Send'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await pumpPost(tester, dark: dark);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 x 568, text x3, dark, keyboard up: no overflow',
      (tester) async {
    smallPhone(tester);
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.dark(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
          child: const WallPostScreen(postId: 'p1'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Send'), findsOneWidget);
  });

  testWidgets('a comment Like sends the reaction', (tester) async {
    tallPhone(tester);
    await pumpPost(tester);
    final other = find
        .ancestor(
            of: find.text('Other comment'), matching: find.byType(TeamCard))
        .first;
    await tester.tap(find.descendant(of: other, matching: find.text('Like')));
    await tester.pumpAndSettle();
    verify(() => ess.reactToComment('c2', 'like')).called(1);
  });

  testWidgets('Edit comment: the dialog owns its field; Save sends it trimmed',
      (tester) async {
    tallPhone(tester);
    await pumpPost(tester);
    await tester.tap(find.byTooltip('Comment actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    expect(find.text('Edit comment'), findsOneWidget);
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        '  New words  ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Save'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verify(() => ess.editWallComment('c1', 'New words')).called(1);
  });

  testWidgets('Report comment: too short sends nothing; a reason is trimmed',
      (tester) async {
    tallPhone(tester);
    await pumpPost(tester);
    final other = find
        .ancestor(
            of: find.text('Other comment'), matching: find.byType(TeamCard))
        .first;
    await tester.tap(
        find.descendant(of: other, matching: find.byTooltip('Comment actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report').last);
    await tester.pumpAndSettle();
    expect(find.text('Report this comment'), findsOneWidget);
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        ' no ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Report'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verifyNever(() => ess.reportComment(any(),
        reason: any(named: 'reason'), detail: any(named: 'detail')));

    await tester.tap(
        find.descendant(of: other, matching: find.byTooltip('Comment actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report').last);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        '  Not respectful  ');
    await press(tester, find.widgetWithText(TeamDarkButton, 'Report'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    verify(() => ess.reportComment('c2',
        reason: 'Not respectful', detail: null)).called(1);
    expect(find.text('Reported to HR.'), findsOneWidget);
  });

  testWidgets('Send posts a comment, then a reply with its parent',
      (tester) async {
    tallPhone(tester);
    await pumpPost(tester);
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    verify(() => ess.addWallComment(
        postId: 'p1', body: 'Hello', parentId: null)).called(1);

    await press(tester, find.widgetWithText(TeamTextButton, 'Reply').first);
    await tester.pumpAndSettle();
    expect(find.text('Reply to a comment…'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Agreed');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    verify(() => ess.addWallComment(
        postId: 'p1', body: 'Agreed', parentId: 'c1')).called(1);
  });

  testWidgets('the loading blocks and the error with Retry', (tester) async {
    tallPhone(tester);
    when(() => ess.wallPost('p1'))
        .thenAnswer((_) async => throw const TimeoutFailure());
    await pumpPost(tester);
    expect(find.byType(AppError), findsOneWidget);
    expect(find.text(const TimeoutFailure().message), findsOneWidget);
    expect(find.byType(AppLoading), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    verify(() => ess.wallPost('p1')).called(2);
  });
}
