// Pack 01 · Sales CRM: the phone layouts the CEO drew, bound to the real
// Scheduler data only.
//
// These pin the two things the pack asks for that the old screens did not:
// - CRM home: the shift pill and Find by number on the dark app bar, the break
//   inside the summary block, and no callback card, queue or "Today so far"
//   because the home endpoint does not send them yet (#779);
// - My leads: the pack's bucket chips, the dark "Start calling · [bucket]"
//   pill, the lead cards with their circular Call button, and the bucket-only
//   filter sheet (the full filter contract is #779).
// The same real home renders for a counsellor and a team leader; the pack's
// fourth stat (unallocated) is not faked.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/domain/quiz_models.dart';
import 'package:rvm_team_app/features/crm/crm_filters_screen.dart';
import 'package:rvm_team_app/features/crm/crm_home_screen.dart';
import 'package:rvm_team_app/features/crm/crm_leads_screen.dart';
import 'package:rvm_team_app/features/crm/crm_shared.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

CrmLeadSummary _lead(int id, String name, {String status = 'follow_up'}) =>
    CrmLeadSummary.tryParse({
      'id': id,
      'name': name,
      'phone_masked': '98XXXXXX4$id',
      'campaign': {'id': 1, 'name': 'Enquiries'},
      'stage': {'id': 3, 'name': 'In progress', 'kind': 'in_progress'},
      'status': status,
      'attempts': 2,
      'latest_remark': 'Wants the weekend batch.',
    })!;

const _home = CrmHome(
  followupsDueToday: 14,
  missed: 3,
  callbacksWaiting: 7,
  newLeads: 5,
  openCall: null,
  onBreak: false,
  autoDial: false,
);

void main() {
  late _MockCrmRepository crm;

  setUpAll(() => registerFallbackValue(CrmBucket.all));

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.homeSafe())
        .thenAnswer((_) async => (data: _home, failure: null));
    when(() => crm.quizCurrentSafe())
        .thenAnswer((_) async => (data: const QuizCurrent(), failure: null));
    when(() => crm.knowledgeBase()).thenAnswer(
        (_) async => const CrmKnowledgeBaseResult(CrmKnowledgeBaseOutcome.notFound));
    when(() => crm.setBreak(any()))
        .thenAnswer((i) async => i.positionalArguments.first as bool);
    when(() => crm.setup()).thenAnswer((_) async => const CrmSetup(
          pipelineId: 1,
          pipelineName: 'Sales',
          stages: [],
          moves: [],
          campaigns: [],
          properties: [],
          reasons: [],
          followupPresets: [],
          webCallMode: 'push',
          autoDialDefault: false,
          formAlertMinutes: 10,
        ));
    when(() => crm.myLeads(any())).thenAnswer((i) async {
      final bucket = i.positionalArguments.first as CrmBucket;
      return CrmLeadPage(
        leads: switch (bucket) {
          CrmBucket.all => [_lead(1, 'Lead One'), _lead(2, 'Lead Two')],
          CrmBucket.followUp => [_lead(1, 'Lead One')],
          _ => const [],
        },
        next: null,
      );
    });
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: screen,
    ));
    await tester.pumpAndSettle();
  }

  for (final level in ['counsellor', 'team_leader']) {
    testWidgets('home · $level: the real counts and no faked pack cards',
        (tester) async {
      final module = CrmModuleBloc(
        () async => CrmModule(
          enabled: true,
          level: level,
          winbackVisible: false,
          winbackCanManage: false,
          tabs: const ['leads'],
          defaultTab: 'leads',
        ),
        loadMe: () async => CrmMe(
          userId: 'me-1',
          name: 'Caller',
          level: level,
          capabilities: level == 'counsellor'
              ? const {}
              : const {'self_transfer', 'reallot'},
          allCampaigns: false,
          onBreak: false,
          openCallId: null,
        ),
      );
      addTearDown(module.close);
      getIt.registerSingleton<CrmModuleBloc>(module);
      module.add(const CrmModuleLoadRequested());
      await module.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);

      when(() => crm.homeSafe()).thenAnswer((_) async => (
            data: CrmHome(
              followupsDueToday: 14,
              missed: 3,
              callbacksWaiting: 7,
              newLeads: 5,
              openCall: null,
              onBreak: false,
              autoDial: false,
              level: level,
            ),
            failure: null,
          ));
      await pump(tester, const CrmHomeScreen());
      expect(tester.takeException(), isNull);

      // The four counts the endpoint sends, including the pack's New leads.
      for (final text in [
        '14',
        '3',
        '7',
        '5',
        'Due today',
        'Missed',
        'Callbacks',
        'New leads',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // The waiting callback, queue and Today cards are real only when the
      // home reply carries them; this fixture has none, so none is faked.
      for (final absent in [
        'Callback waiting',
        'Call back now',
        'Next in your queue',
        'Today so far',
      ]) {
        expect(find.textContaining(absent), findsNothing, reason: absent);
      }
      // Only a Team Leader and above sees the calling room entry.
      expect(find.text('Calling room'),
          level == 'counsellor' ? findsNothing : findsOneWidget);
      // The dark app bar carries the shift pill and Find by number.
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.text('On shift')),
          findsOneWidget);
      expect(find.byTooltip('Find by number'), findsOneWidget);
      // The break sits inside the summary block.
      expect(
          find.descendant(
              of: find.byType(TeamSummaryBlock),
              matching: find.text('Take a break')),
          findsOneWidget);
    });
  }

  testWidgets('home · Find by number opens the exact-number dialog',
      (tester) async {
    await pump(tester, const CrmHomeScreen());
    await tester.tap(find.byTooltip('Find by number'));
    await tester.pumpAndSettle();
    expect(find.text('Find by exact number'), findsOneWidget);
  });

  testWidgets('leads · the pack chips, the dark Start calling and Call discs',
      (tester) async {
    await pump(tester, const CrmLeadsScreen());
    expect(tester.takeException(), isNull);

    for (final label in [
      'All 2',
      'Uncontacted 0',
      'In progress 0',
      'Follow-up 1',
      'Not connected 0',
    ]) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget,
          reason: label);
    }
    expect(find.widgetWithText(TeamDarkButton, 'Start calling · All'),
        findsOneWidget);
    expect(find.text('2 leads · All'), findsOneWidget);
    expect(find.byType(CrmLeadTile), findsNWidgets(2));
    expect(find.byType(CrmCallCircleButton), findsNWidgets(2));
    // The pack's campaign and follow-up active chips are not drawn: the API
    // cannot filter by them yet (#779).
    expect(find.textContaining('Campaign:'), findsNothing);
    expect(find.textContaining('Follow-up:'), findsNothing);
  });

  testWidgets('leads · the Filters action and the real filter screen',
      (tester) async {
    await pump(tester, const CrmLeadsScreen());
    expect(find.byTooltip('Filters'), findsOneWidget);

    await pump(tester, const CrmFiltersScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('Filters'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Show leads'), findsOneWidget);
    expect(find.text('Save this filter'), findsOneWidget);
    expect(find.textContaining('#779'), findsNothing);
  });
}
