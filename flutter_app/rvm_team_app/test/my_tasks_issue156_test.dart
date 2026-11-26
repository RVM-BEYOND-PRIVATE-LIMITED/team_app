// team_app #156, build plan step 26: My Tasks as a template pass (kit
// team.my_tasks): the kit's look and order, the real strings, data and
// handlers.
//
// What these pin:
// - the shell header with Refresh and each shoot as a kit card (the real
//   title, day, start time, minutes, place and the prepare / people /
//   progress lines);
// - Refresh reads the shoots again;
// - the loading skeleton, the failure with Retry and the empty state;
// - 320 x 568 at text x3, light and dark: no exception.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/tasks/tasks_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2Repository extends Mock implements TeamStage2Repository {}

SocialShoot _shoot(String id) => SocialShoot(
      id: id,
      cardId: 'c$id',
      title: 'Founder reel',
      day: '2026-11-25',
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

  group('my tasks', () {
    setUp(() {
      when(() => repo.myShoots()).thenAnswer((_) async => [_shoot('s1')]);
    });

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets("$name: the shoot's real words in a kit card",
          (tester) async {
        await tester.pumpWidget(app(const MyTasksScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('My Tasks'), findsOneWidget);
        expect(find.byType(TeamCard), findsOneWidget);
        expect(find.text('Founder reel'), findsOneWidget);
        expect(find.text('2026-11-25 · 10:00 · 45 min'), findsOneWidget);
        expect(find.text('Studio'), findsOneWidget);
        expect(find.text('Prepare: Lights'), findsOneWidget);
        expect(find.text('With: Asha Test'), findsOneWidget);
        expect(find.text('2 of 4 cuts live'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568 at text x3', (tester) async {
        smallPhone(tester);
        await tester.pumpWidget(app(const MyTasksScreen(), dark: dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Refresh reads the shoots again', (tester) async {
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      clearInteractions(repo);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      await tester.pump();

      verify(() => repo.myShoots()).called(1);
    });

    testWidgets('the empty answer is the kit empty state', (tester) async {
      when(() => repo.myShoots()).thenAnswer((_) async => const []);
      await tester.pumpWidget(app(const MyTasksScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No shoots for you.'), findsOneWidget);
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
