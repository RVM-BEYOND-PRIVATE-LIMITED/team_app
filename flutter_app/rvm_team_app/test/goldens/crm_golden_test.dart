// team_app #156, build plan steps 15 and 16: the hand-drawn CRM screens.
//
// - crm_home: the app bar, the summary block with the three counts and
//   "Start calling", the highlight card (here the quiz of the day: an open
//   call's card looks the same but opens its form at once), the list card,
//   the break and the note, at 320 wide, light and dark.
//
// Fixed data; [brackets] stand for data, as in the kit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_home_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

void main() {
  late _MockCrmRepository crm;

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.homeSafe()).thenAnswer((_) async => (
          data: const CrmHome(
            followupsDueToday: 14,
            missed: 3,
            callbacksWaiting: 27,
            openCall: null,
            onBreak: false,
            autoDial: true,
          ),
          failure: null,
        ));
    when(() => crm.quizCurrentSafe()).thenAnswer((_) async => (
          data: const QuizCurrent(round: QuizRound(id: 1, status: 'delivered')),
          failure: null,
        ));
    when(() => crm.me()).thenAnswer((_) async => const CrmMe(
          userId: 'u',
          name: '[Caller]',
          level: 'team_leader',
          capabilities: {},
          allCampaigns: false,
          onBreak: false,
          openCallId: null,
        ));
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    testWidgets('crm_home, ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(
        tester,
        'crm_home',
        dark: dark,
        size: const Size(320, 1100),
        screen: const CrmHomeScreen(),
      );
    });
  }
}
