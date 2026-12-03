// team_app #156, build plan steps 15 and 16: the hand-drawn CRM screens.
//
// - crm_home: the app bar, the summary block with the three counts and
//   "Start calling", the highlight card (here the quiz of the day: an open
//   call's card looks the same but opens its form at once), the list card,
//   the break and the note, at 320 wide, light and dark.
// - crm_lead: the app bar, the summary block with the lead, its pills, the
//   overdue follow-up, the remark and "Call"; the actions with N01, the
//   WhatsApp fade; the details and the timeline; at 360 wide (two columns
//   of actions; at 320 they stack), light and dark.
//
// Fixed data; [brackets] stand for data, as in the kit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_home_screen.dart';
import 'package:rvm_team_app/features/crm/crm_lead_screen.dart';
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
    when(() => crm.lead(501)).thenAnswer((_) async => CrmLeadDetail.tryParse({
          'id': 501,
          'name': '[Lead name]',
          'phone_masked': '98XXXXXX41',
          'campaign': {'id': 1, 'name': '[Source]'},
          'stage': {'id': 3, 'name': 'In progress', 'kind': 'in_progress'},
          'tag': {'id': 7, 'name': 'Warm'},
          // A fixed day long gone: overdue, and the same words every run.
          'next_followup_at': '2026-11-20T11:30:00+05:30',
          'attempts': 2,
          'latest_remark': '[Last remark]',
          'props': {
            'Qualification': '[ITI, Fitter]',
            'When can join': '[This month]',
          },
          'whatsapp_opt_out': false,
          'open_call_id': 9001,
        })!);
    when(() => crm.timeline(501)).thenAnswer((_) async => CrmTimelinePage(
          events: [
            CrmTimelineEvent(
                id: 2,
                type: 'stage_changed',
                at: DateTime(2026, 11, 18, 16, 12),
                actorName: '[Caller]',
                payload: const {'stage': 'In progress'}),
            CrmTimelineEvent(
                id: 1,
                type: 'created',
                at: DateTime(2026, 11, 17, 21, 40),
                actorName: 'system',
                payload: const {}),
          ],
          next: null,
        ));
    when(() => crm.waTemplates()).thenAnswer((_) async => const [
          CrmWaTemplate(
              id: 11,
              name: '[Template]',
              language: 'en',
              purpose: 'follow_up',
              approved: true,
              preview: null),
        ]);
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    testWidgets('crm_home, ${dark ? 'dark' : 'light'}', (tester) async {
      // Registered in the test body: its answer runs in the test's zone, as
      // the app's own load does (team_app #161).
      getIt.registerSingleton<CrmModuleBloc>(
          CrmModuleBloc(() async => const CrmModule(
                enabled: true,
                level: 'team_leader',
                winbackVisible: true,
                winbackCanManage: false,
                tabs: ['quiz_me', 'quiz_results'],
                defaultTab: 'dialer',
              )));
      await expectScreenGolden(
        tester,
        'crm_home',
        dark: dark,
        size: const Size(320, 1100),
        screen: const CrmHomeScreen(),
      );
    });
  }

  for (final dark in [false, true]) {
    testWidgets('crm_lead, ${dark ? 'dark' : 'light'}', (tester) async {
      // A Team Leader caller: the lead's controls (Transfer to me, Edit
      // remark) are the ones the crew sees, and they stay hidden until
      // `/crm/me` names the caller.
      final bloc = CrmModuleBloc(
        () async => const CrmModule(
          enabled: true,
          level: 'team_leader',
          winbackVisible: false,
          winbackCanManage: false,
          tabs: ['leads'],
          defaultTab: 'leads',
        ),
        loadMe: () async => const CrmMe(
          userId: 'me-1',
          name: '[Caller]',
          level: 'team_leader',
          capabilities: {'self_transfer', 'reallot'},
          allCampaigns: false,
          onBreak: false,
          openCallId: null,
        ),
      );
      addTearDown(bloc.close);
      getIt.registerSingleton<CrmModuleBloc>(bloc);
      bloc.add(const CrmModuleLoadRequested());
      await bloc.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);
      await expectScreenGolden(
        tester,
        'crm_lead',
        dark: dark,
        size: const Size(360, 1100),
        screen: const CrmLeadScreen(leadId: 501),
      );
    });
  }
}
