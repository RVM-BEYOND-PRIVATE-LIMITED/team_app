// team_app #156, build plan step 18: the CRM screens that are template
// passes, and the quiz, which has no design.
//
// - crm_leads: the app bar, the bucket chips, "Start calling · All" as the
//   outline button, the leads as rows in one card (an overdue follow-up in
//   crimson), "Find by number" and "Refresh";
// - crm_add_lead: the form stack with the labels above the fields, "Add
//   and call" as the one fade and the note;
// - crm_calendar: the Day / Week tabs, a day's heading with its count and
//   its follow-ups as rows (one overdue), "Refresh";
// - crm_disposition: "Call form" with the form timer on the app bar, the
//   lead's name, the question and its chips, the connected form and "Save
//   and finish" as the one fade;
// - crm_quiz: a question with its countdown, the options as outline pills;
//   crm_quiz_waiting: the quiz of the day before it starts, the kit's
//   centred state with "Start" as the one fade; crm_quiz_result: a right
//   answer on the good-news card, why, the section row and "Close";
//   crm_quiz_me: the three tallies, the streak and the history rows. The
//   quiz came after the design's inventory: these are the kit's parts,
//   "needs design".
//
// 320 wide, light and dark. Fixed data in local time (the same words in
// every time zone); [brackets] stand for data, as in the kit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_add_lead_screen.dart';
import 'package:rvm_team_app/features/crm/crm_calendar_screen.dart';
import 'package:rvm_team_app/features/crm/crm_disposition_screen.dart';
import 'package:rvm_team_app/features/crm/crm_leads_screen.dart';
import 'package:rvm_team_app/features/crm/crm_quiz_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

DateTime _fixedNow() => DateTime(2026, 11, 30, 10, 30);

CrmLeadSummary _lead(int id, String name,
        {String? followup, String stage = 'In progress'}) =>
    CrmLeadSummary.tryParse({
      'id': id,
      'name': name,
      'phone_masked': '98XXXXXX4$id',
      'campaign': {'id': 1, 'name': '[Source]'},
      'stage': {'id': 3, 'name': stage, 'kind': 'in_progress'},
      'status': 'follow_up',
      'next_followup_at': followup,
      'attempts': 1,
    })!;

final _setup = CrmSetup.fromJson({
  'pipeline': {'id': 1, 'name': 'Sales'},
  'stages': [
    {
      'id': 3,
      'name': 'In progress',
      'kind': 'in_progress',
      'position': 1,
      'tags': [
        {'id': 31, 'name': 'Warm'}
      ],
    },
    {'id': 4, 'name': 'Converted', 'kind': 'converted', 'position': 2},
  ],
  'moves': [
    {'from_stage_id': 3, 'to_stage_id': 4},
  ],
  'campaigns': [
    {'id': 1, 'name': '[Campaign]', 'priority': 1, 'paused': false},
  ],
  'not_connected_reasons': [
    {'code': 'busy', 'label': 'Busy', 'retries': 3, 'gap_minutes': 60},
  ],
  'followup_presets': [
    {'code': '1h', 'minutes': 60},
    {'code': '6h', 'minutes': 360},
    {'code': '1d', 'minutes': 1440},
  ],
});

void main() {
  late _MockCrmRepository crm;

  setUpAll(() => registerFallbackValue(CrmBucket.all));

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.myLeads(any())).thenAnswer((_) async => CrmLeadPage(
          leads: [
            // A fixed day long gone: overdue, the same words every run.
            _lead(1, '[Lead name]', followup: '2026-11-20T11:30:00'),
            _lead(2, '[Second lead]', followup: '2099-01-05T10:00:00'),
            _lead(3, '[Third lead]', stage: 'New'),
          ],
          next: null,
        ));
    when(() => crm.setup()).thenAnswer((_) async => _setup);
    when(() => crm.followups(from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => [
              CrmFollowup(
                  leadId: 1,
                  name: '[Lead name]',
                  phoneMasked: '98XXXXXX41',
                  at: DateTime(2026, 11, 23, 11, 30),
                  overdue: true,
                  stage: 'In progress',
                  tag: null),
              CrmFollowup(
                  leadId: 2,
                  name: '[Second lead]',
                  phoneMasked: '98XXXXXX42',
                  at: DateTime(2026, 11, 23, 16, 0),
                  overdue: false,
                  stage: 'New',
                  tag: null),
              CrmFollowup(
                  leadId: 3,
                  name: '[Third lead]',
                  phoneMasked: '98XXXXXX43',
                  at: DateTime(2026, 11, 24, 10, 0),
                  overdue: false,
                  stage: 'In progress',
                  tag: null),
            ]);
    when(() => crm.lead(501)).thenAnswer((_) async => CrmLeadDetail.tryParse({
          'id': 501,
          'name': '[Lead name]',
          'phone_masked': '98XXXXXX41',
          'campaign': {'id': 1, 'name': '[Source]'},
          'stage': {'id': 3, 'name': 'In progress', 'kind': 'in_progress'},
          'attempts': 2,
          'open_call_id': 9001,
        })!);
    when(() => crm.courseNames()).thenAnswer((_) async => const []);
    when(() => crm.quizCurrentSafe()).thenAnswer((_) async => (
          data: const QuizCurrent(
            round: QuizRound(
              id: 7,
              status: 'opened',
              question: '[Question about the course?]',
              options: ['[First option]', '[Second option]', '[Third option]'],
              secondsLeft: 42,
            ),
          ),
          failure: null,
        ));
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('crm_leads, $theme', (tester) async {
      await expectScreenGolden(tester, 'crm_leads',
          dark: dark,
          size: const Size(320, 1000),
          screen: const CrmLeadsScreen());
    });

    testWidgets('crm_add_lead, $theme', (tester) async {
      await expectScreenGolden(tester, 'crm_add_lead',
          dark: dark,
          size: const Size(320, 860),
          screen: const CrmAddLeadScreen());
    });

    testWidgets('crm_calendar, $theme', (tester) async {
      await expectScreenGolden(tester, 'crm_calendar',
          dark: dark,
          size: const Size(320, 760),
          screen: CrmCalendarScreen(clock: _fixedNow));
    });

    testWidgets('crm_disposition, $theme', (tester) async {
      await expectScreenGolden(
        tester,
        'crm_disposition',
        dark: dark,
        size: const Size(320, 1000),
        screen: const CrmDispositionScreen(leadId: 501, callId: 9001),
        // "Connected", so the form shows (a tap before the image).
        before: (tester) async {
          await tester.tap(find.text('Connected'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        },
      );
      // Close the form so its one-second timer stops.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('crm_quiz_waiting, $theme', (tester) async {
      when(() => crm.quizCurrentSafe()).thenAnswer((_) async => (
            data: const QuizCurrent(
                round:
                    QuizRound(id: 7, status: 'delivered', answerSeconds: 45)),
            failure: null,
          ));
      await expectScreenGolden(tester, 'crm_quiz_waiting',
          dark: dark,
          size: const Size(320, 568),
          screen: const CrmQuizScreen());
    });

    testWidgets('crm_quiz_result, $theme', (tester) async {
      when(() => crm.quizAnswer(7, 1,
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => const QuizAnswerResult(
                roundId: 7,
                status: 'answered',
                correct: true,
                chosenIndex: 1,
                correctIndex: 1,
                explanation: '[Why the second option is right.]',
                kbSection: '[Knowledge Base section]',
              ));
      await expectScreenGolden(
        tester,
        'crm_quiz_result',
        dark: dark,
        size: const Size(320, 640),
        screen: const CrmQuizScreen(),
        before: (tester) async {
          await tester.tap(find.text('B. [Second option]'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        },
      );
    });

    testWidgets('crm_quiz_me, $theme', (tester) async {
      when(() => crm.quizMe()).thenAnswer((_) async => const QuizMe(
            today: QuizTally(rounds: 2, answered: 1, accuracy: 100),
            week: QuizTally(rounds: 10, answered: 8, accuracy: 75),
            month: QuizTally(rounds: 40, answered: 31, accuracy: 68),
            streak: 3,
            history: [
              QuizHistoryItem(
                  roundId: 7,
                  date: '2026-11-24',
                  kbSection: '[Knowledge Base section]',
                  status: 'answered',
                  correct: true),
              QuizHistoryItem(
                  roundId: 6,
                  date: '2026-11-23',
                  status: 'missed',
                  correct: false),
            ],
          ));
      await expectScreenGolden(tester, 'crm_quiz_me',
          dark: dark,
          size: const Size(320, 640),
          screen: const CrmQuizMeScreen());
    });

    testWidgets('crm_quiz, $theme', (tester) async {
      await expectScreenGolden(tester, 'crm_quiz',
          dark: dark,
          size: const Size(320, 640),
          screen: const CrmQuizScreen());
      // Close the quiz so its countdown stops.
      await tester.pumpWidget(const SizedBox());
    });
  }
}
