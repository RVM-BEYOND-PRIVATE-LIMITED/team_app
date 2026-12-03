// team_app #156 / Pack 02: My Tasks, the Shoots tab.
//
// What these pin:
// - the notifications action, the Tasks/Shoots tabs with counts, and the
//   next shoot card with the real title, day, start time, minutes, place,
//   prepare and people;
// - the Later list and the "call marketing" note (the call button is omitted
//   until a real marketing number exists);
// - Refresh reads the shoots again, the loading skeleton, the failure with
//   Retry and the empty state;
// - 320 x 568 at text x3, light and dark: no exception.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/social/social_refresh.dart';
import 'package:rvm_team_app/features/tasks/tasks_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';

class _MockStage2Repository extends Mock implements TeamStage2Repository {}

SocialShoot _shoot(String id, {String day = '2026-11-25'}) => SocialShoot(
      id: id,
      cardId: 'c$id',
      title: 'Founder reel',
      day: day,
      startTime: '10:00',
      minutes: 45,
      place: 'Studio',
      prepare: 'Lights',
      status: 'planned',
      people: const [SocialPerson(employeeId: 'e1', name: 'Asha Test')],
      cuts: 4,
      liveCuts: 2,
    );

void main() {
  late _MockStage2Repository repo;

  setUp(() async {
    await getIt.reset();
    repo = _MockStage2Repository();
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });
  tearDown(getIt.reset);

  Widget app(Widget home, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: home,
      );

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> openShoots(WidgetTester tester) async {
    await tester.tap(find.text('Shoots'));
    await tester.pumpAndSettle();
  }

  group('my tasks', () {
    setUp(() {
      when(() => repo.myShoots()).thenAnswer((_) async => [_shoot('s1')]);
    });

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets("$name: the next shoot's real words in the good-news card",
          (tester) async {
        await tester.pumpWidget(app(const MyTasksScreen(), dark: dark));
        await tester.pumpAndSettle();
        await openShoots(tester);

        expect(find.text('My tasks'), findsOneWidget);
        expect(find.text('Next shoot'), findsOneWidget);
        expect(find.text('Founder reel'), findsOneWidget);
        expect(find.text('Wed 25 Nov'), findsOneWidget);
        expect(find.text('10:00 am · 45 min'), findsOneWidget);
        expect(find.text('Where'), findsOneWidget);
        expect(find.text('Studio'), findsOneWidget);
        expect(find.text('Prepare'), findsOneWidget);
        expect(find.text('Lights'), findsOneWidget);
        expect(find.text('With'), findsOneWidget);
        expect(find.text('Asha Test'), findsOneWidget);
        expect(find.text('2 of 4 cuts live'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568 at text x3', (tester) async {
        smallPhone(tester);
        await tester.pumpWidget(app(const MyTasksScreen(), dark: dark));
        await tester.pumpAndSettle();
        await openShoots(tester);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the notifications action is real', (tester) async {
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Notifications'), findsOneWidget);
    });

    testWidgets('a booked shoot refreshes My Tasks', (tester) async {
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      clearInteractions(repo);
      announceSocialShootBooked();
      await tester.pumpAndSettle();
      verify(() => repo.myShoots()).called(1);
    });

    testWidgets('Refresh reads the shoots again', (tester) async {
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      clearInteractions(repo);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump();

      verify(() => repo.myShoots()).called(1);
    });

    testWidgets('the next shoot, Later and no accept or decline',
        (tester) async {
      when(() => repo.myShoots()).thenAnswer((_) async => [
            _shoot('s1'),
            _shoot('s2', day: '2026-12-25'),
          ]);
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      await openShoots(tester);
      expect(find.text('Next shoot'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(find.text('Need another time? Call marketing. They will move '
          'the slot.'), findsOneWidget);
      expect(find.text('Accept'), findsNothing);
      expect(find.text('Decline'), findsNothing);
    });

    testWidgets('the empty answer is the kit empty state', (tester) async {
      when(() => repo.myShoots()).thenAnswer((_) async => const []);
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      await openShoots(tester);
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No shoots for you'), findsOneWidget);
      expect(find.text('When marketing tags you on a shoot, it shows here.'),
          findsOneWidget);
    });

    testWidgets('a failure shows the kit error and Retry reads again',
        (tester) async {
      when(() => repo.myShoots())
          .thenAnswer((_) async => throw const TimeoutFailure());
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppError), findsOneWidget);
      // Retry reads the shoots again (here the second answer succeeds).
      when(() => repo.myShoots()).thenAnswer((_) async => [_shoot('s1')]);
      clearInteractions(repo);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      verify(() => repo.myShoots()).called(1);
      await openShoots(tester);
      expect(find.text('Founder reel'), findsOneWidget);
    });

    testWidgets('a slow answer shows skeleton blocks, never a spinner',
        (tester) async {
      final answer = Completer<List<SocialShoot>>();
      when(() => repo.myShoots()).thenAnswer((_) => answer.future);
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      answer.complete(const []);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
