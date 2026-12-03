// team_app #156, build plan step 30 (first group): moderation as a template
// pass (kit team.moderation).
//
// What these pin, with the real strings and handlers:
// - the shell app bar "Moderation" with no icon actions; each report a kit
//   card (group, hidden / visible pill, the post's words, the report count),
//   Restore only on a hidden report, Keep hidden and Warn as text buttons,
//   then "Moderation log" and "Refresh" as the kit's outline pills after
//   them (they were app-bar icons); no fade. A failed first load is the
//   kit's error state with Retry; none reported, the empty state (with
//   Refresh still there).
// - "Keep hidden" and "Warn" ask for a reason: the dialog's field lives
//   through its closing fade (the #6dfeda0 pattern that
//   moderation_screens.dart:180 had) and gives its trimmed words to the
//   server; Cancel sends nothing; Restore sends the note and falls back to
//   the moderation log.
// - 320 x 568 at text x3, dark, keyboard up: nothing overflows while
//   scrolled through.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/moderation/moderation_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

final _visible = ModerationReport.tryParse({
  'id': 'r1',
  'post_id': 'p1',
  'post_text': 'The visible post.',
  'group_name': 'Batch A',
  'reports': 3,
  'hidden': false,
})!;

final _hidden = ModerationReport.tryParse({
  'id': 'r2',
  'post_id': 'p2',
  'post_text': 'The hidden post.',
  'group_name': 'Batch B',
  'reports': 1,
  'hidden': true,
})!;

void main() {
  late _MockStage2 repo;

  setUp(() {
    repo = _MockStage2();
    when(() => repo.moderationReports())
        .thenAnswer((_) async => [_visible, _hidden]);
    when(() => repo.hidePost(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.restorePost(any(),
        note: any(named: 'note'), key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.warnMember(any(),
        reason: any(named: 'reason'),
        postId: any(named: 'postId'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester, {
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
      home: const ModerationScreen(),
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

  /// Pumps through a dialog's closing fade, checking that nothing it still
  /// draws has been disposed.
  Future<void> throughTheFade(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  testWidgets('the kit order: reports, then the log and Refresh; no fade',
      (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Moderation'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.byType(IconButton)),
        findsNothing);
    expect(find.byType(TeamFadeButton), findsNothing);

    expect(find.text('Batch A'), findsOneWidget);
    expect(find.text('The visible post.'), findsOneWidget);
    expect(find.text('3 reports'), findsOneWidget);
    expect(find.text('Visible'), findsOneWidget);
    expect(find.text('Hidden'), findsOneWidget);

    // Restore only on the hidden report; Keep hidden and Warn on both.
    expect(find.text('Restore'), findsOneWidget);
    expect(find.text('Keep hidden'), findsNWidgets(2));
    expect(find.text('Warn'), findsNWidgets(2));
    expect(find.byType(TeamTextButton), findsNWidgets(5));

    final log = find.widgetWithText(TeamOutlineButton, 'Moderation log');
    final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
    expect(log, findsOneWidget);
    expect(refresh, findsOneWidget);
    expect(top(tester, find.text('Batch B')), lessThan(top(tester, log)));
    expect(top(tester, log), lessThan(top(tester, refresh)));
  });

  testWidgets('Warn asks why; the field outlives the fade; the words are trimmed',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Warn').first);
    await tester.pumpAndSettle();
    expect(find.text('Why warn the author?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  spam  ');
    await tester.tap(find.text('Save'));
    await throughTheFade(tester);

    verify(() => repo.warnMember('r1',
        reason: 'spam',
        postId: 'p1',
        key: any(named: 'key'))).called(1);
  });

  testWidgets('Keep hidden sends its reason; Cancel sends nothing',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Keep hidden').first);
    await tester.pumpAndSettle();
    expect(find.text('Why keep it hidden?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => repo.hidePost(any(), any(), key: any(named: 'key')));

    await tester.tap(find.text('Keep hidden').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Abuse');
    await tester.tap(find.text('Save'));
    await throughTheFade(tester);
    verify(() => repo.hidePost('p1', 'Abuse', key: any(named: 'key')))
        .called(1);
  });

  testWidgets('Restore sends the note and records it in the log',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    verify(() => repo.restorePost('p2',
        note: any(named: 'note'), key: any(named: 'key'))).called(1);

    await tester.tap(find.widgetWithText(TeamOutlineButton, 'Moderation log'),
        warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Moderation log'), findsWidgets);
    expect(find.textContaining('Restored p2'), findsWidgets);
  });

  testWidgets('Refresh reads again', (tester) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(TeamOutlineButton, 'Refresh'),
        warnIfMissed: false);
    await tester.pumpAndSettle();
    verify(() => repo.moderationReports()).called(2);
  });

  testWidgets('grey blocks before the answer; the error with Retry; empty',
      (tester) async {
    var fail = true;
    when(() => repo.moderationReports()).thenAnswer((_) async {
      if (fail) throw const ServerFailure('Reports are down.');
      return const [];
    });
    await pump(tester, settle: false);
    expect(find.byType(AppLoading), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Reports are down.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No reported post.'), findsOneWidget);
    expect(find.widgetWithText(TeamOutlineButton, 'Refresh'), findsOneWidget);
  });

  testWidgets('320 x 568 at text x3, dark, keyboard up: no overflow',
      (tester) async {
    await pump(tester,
        size: const Size(320, 568),
        text: 3,
        dark: true,
        keyboard: 300);
    expect(tester.takeException(), isNull);
    await scrollThrough(tester);
  });
}
