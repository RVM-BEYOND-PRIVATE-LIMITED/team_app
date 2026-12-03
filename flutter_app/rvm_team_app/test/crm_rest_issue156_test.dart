// team_app #156, build plan step 18: the CRM screens that are template
// passes (kit team.crm_leads, team.crm_add_lead, team.crm_calendar,
// team.crm_call and team.crm_disposition).
//
// What these pin, screen by screen, with the real strings and handlers:
// - My Leads: the kit's order (the bucket chips, "Start calling · [bucket]"
//   as the outline button, the leads as rows in one card, then "Find by
//   number" and "Refresh", which the kit moves out of the app bar); no fade;
//   an overdue follow-up in crimson; only masked numbers; the row and its
//   Call kept apart; a bucket chip; the lookup dialog (Cancel, too short,
//   Find) whose field lives through its closing fade, and which scrolls
//   instead of overflowing on a 320 x 568 phone at text x1 to x3 with the
//   keyboard up or down (Find still answers at x3); Refresh and a pull
//   that waits; the loading blocks before the answer; the error. (The pair
//   "Find by number" / "Refresh" side by side at the kit's 390 px is in
//   real_fonts/crm_leads_fit_issue156_test: the test font is too wide.)
// - Add a lead: the labels above the 56 px boxes; "Add and dispose" as the one
//   fade; the checks before sending; the lead created and its form opened;
//   "Saving…"; a number on file in the sheet, its three rows pressed (Log
//   my call to the dialer and the form, Transfer to me and its refusal,
//   Open the lead), the sheet at 320 x 568 and text x3, keyboard up or
//   down; a number box's limit shown only near it (and to screen readers);
//   the loading blocks under the app bar.
// - Follow-ups: the Day / Upcoming tabs, each day's heading and count over its
//   rows, overdue in crimson with its own icon, "Refresh" after the list;
//   Day; a row opening the lead; the empty week with Refresh; never "No
//   follow-ups" before the answer; a pull that waits.
// - Call: the app bar over the loading blocks, no spinner, then the dialer
//   and the form.
// - Call form: "Call form" with the timer at its end, the lead card with
//   the web CRM's context first, "Save and finish" as the one fade and off
//   until answered; the
//   connected form (labels above, the script answers folded, the follow-up
//   button); the not-connected form sent to the server; the connected form
//   filled in and sent (the Tag chosen, the script answers, the follow-up
//   through the date and time pickers); a final Stage dropping the
//   follow-up; Pick a time through the pickers; Speak the remark; the
//   remark's limit shown only near it; the microphone its own button for
//   screen readers; the loading blocks under the app bar.
// - Each at 320 x 568 at text x3 with the keyboard up, light and dark (the
//   call form's two branches opened for real: the chip in full view).

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_add_lead_screen.dart';
import 'package:rvm_team_app/features/crm/crm_calendar_screen.dart';
import 'package:rvm_team_app/features/crm/crm_call_screen.dart';
import 'package:rvm_team_app/features/crm/crm_disposition_screen.dart';
import 'package:rvm_team_app/features/crm/crm_leads_screen.dart';
import 'package:rvm_team_app/features/crm/crm_refresh.dart';
import 'package:rvm_team_app/features/crm/crm_shared.dart';
import 'package:rvm_team_app/features/crm/voice_remarks.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

class _FakeDraft extends Fake implements CrmDispositionDraft {}

CrmLeadSummary _summary(int id, String name,
        {String? followup, String stage = 'In progress'}) =>
    CrmLeadSummary.tryParse({
      'id': id,
      'name': name,
      'phone_masked': '98XXXXXX4$id',
      'campaign': {'id': 1, 'name': 'Enquiries'},
      'stage': {'id': 3, 'name': stage, 'kind': 'in_progress'},
      'status': 'follow_up',
      'next_followup_at': followup,
      'attempts': 1,
    })!;

/// Lead 1 is overdue (a day long gone, local time), lead 2 is due in a far
/// year, lead 3 has no follow-up.
final _all = [
  _summary(1, 'Lead One', followup: '2026-11-20T11:30:00'),
  _summary(2, 'Lead Two', followup: '2099-01-05T10:00:00'),
  _summary(3, 'Lead Three', stage: 'New'),
];

CrmLeadPage _page(CrmBucket bucket) => CrmLeadPage(
      leads: switch (bucket) {
        CrmBucket.all => _all,
        CrmBucket.followUp => [_all.first],
        _ => const [],
      },
      next: null,
    );

CrmLeadDetail _detail(
        {int id = 501,
        String stageKind = 'open',
        int stageId = 1,
        String stageName = 'Open'}) =>
    CrmLeadDetail.tryParse({
      'id': id,
      'name': 'Test Lead',
      'phone_masked': '90XXXXXX01',
      'campaign': {'id': 1, 'name': 'Enquiries'},
      'stage': {'id': stageId, 'name': stageName, 'kind': stageKind},
      'attempts': 0,
      'open_call_id': 9001,
    })!;

CrmLeadDetail _richDetail() => CrmLeadDetail.tryParse({
      'id': 501,
      'name': 'Test Lead',
      'phone_masked': '90XXXXXX01',
      'alt_phone_masked': '91XXXXXX02',
      'campaign': {'id': 1, 'name': 'Enquiries'},
      'stage': {'id': 1, 'name': 'Open', 'kind': 'open'},
      'tag': {'id': 9, 'name': 'Hot'},
      'owner': {'user_id': 'u1', 'name': 'Asha'},
      'status': 'follow_up',
      'source': 'walk_in',
      'attempts': 3,
      'last_contact_at': '2026-11-20T10:00:00',
      'next_followup_at': '2099-01-05T10:00:00',
      'latest_remark': 'Wants the weekend batch',
      'props': {'Course': 'AutoCAD', 'City': 'Pune'},
    })!;

final _setup = CrmSetup.fromJson({
  'pipeline': {'id': 1, 'name': 'Sales'},
  'stages': [
    {
      'id': 1,
      'name': 'Open',
      'kind': 'open',
      'position': 1,
      'tags': [
        {'id': 11, 'name': 'Diploma lead'}
      ],
    },
    {
      'id': 2,
      'name': 'Not connected',
      'kind': 'not_connected',
      'position': 2,
      'tags': [],
    },
    {
      'id': 3,
      'name': 'In progress',
      'kind': 'in_progress',
      'position': 3,
      'tags': [
        {'id': 31, 'name': 'Warm'}
      ],
    },
    {'id': 4, 'name': 'Converted', 'kind': 'converted', 'position': 4},
    {'id': 5, 'name': 'Lost', 'kind': 'lost', 'position': 5},
  ],
  'moves': [
    {'from_stage_id': 1, 'to_stage_id': 3},
    {'from_stage_id': 3, 'to_stage_id': 4},
  ],
  'campaigns': [
    {'id': 1, 'name': 'Enquiries', 'priority': 1, 'paused': false},
    {'id': 2, 'name': 'Walk-ins', 'priority': 2, 'paused': false},
  ],
  'not_connected_reasons': [
    {'code': 'busy', 'label': 'Busy', 'retries': 3, 'gap_minutes': 60},
    {
      'code': 'invalid_number',
      'label': 'Invalid number',
      'retries': 0,
      'closes_at_once': true,
    },
  ],
  'followup_presets': [
    {'code': '1h', 'minutes': 60},
    {'code': '6h', 'minutes': 360},
    {'code': '1d', 'minutes': 1440},
  ],
});

DateTime _today(int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, hour);
}

/// Today 9:00 (overdue), today 18:00 and tomorrow 10:00, local time.
List<CrmFollowup> _followups() => [
      CrmFollowup(
          leadId: 1,
          name: 'Lead One',
          phoneMasked: '98XXXXXX41',
          at: _today(9),
          overdue: true,
          stage: 'In progress',
          tag: null),
      CrmFollowup(
          leadId: 2,
          name: 'Lead Two',
          phoneMasked: '98XXXXXX42',
          at: _today(18),
          overdue: false,
          stage: 'New',
          tag: null),
      CrmFollowup(
          leadId: 3,
          name: 'Lead Three',
          phoneMasked: '98XXXXXX43',
          at: _today(10).add(const Duration(days: 1)),
          overdue: false,
          stage: 'In progress',
          tag: null),
    ];

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday'
];

String _dayTitle(DateTime day) =>
    '${_weekdays[day.weekday - 1]} · ${crmDay(day)}';

void main() {
  late _MockCrmRepository crm;

  setUpAll(() {
    registerFallbackValue(CrmBucket.all);
    registerFallbackValue(_FakeDraft());
  });

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.myLeads(any())).thenAnswer(
        (i) async => _page(i.positionalArguments.first as CrmBucket));
    when(() => crm.setup()).thenAnswer((_) async => _setup);
    when(() => crm.lead(501)).thenAnswer((_) async => _detail());
    when(() => crm.courseNames()).thenAnswer(
        (_) async => const ['AutoCAD Mechanical', 'Diploma', 'SolidWorks']);
    when(() => crm.followups(from: any(named: 'from'), to: any(named: 'to')))
        .thenAnswer((_) async => _followups());
    getIt.registerSingleton<CrmRepository>(crm);
    // A Team Leader caller, so the on-file sheet's "Transfer to me" is the
    // control a team lead sees; strict UI keeps it hidden until /crm/me.
    final crmBloc = CrmModuleBloc(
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
        name: 'Caller',
        level: 'team_leader',
        capabilities: {'self_transfer', 'reallot'},
        allCampaigns: false,
        onBreak: false,
        openCallId: null,
      ),
    );
    addTearDown(crmBloc.close);
    getIt.registerSingleton<CrmModuleBloc>(crmBloc);
    crmBloc.add(const CrmModuleLoadRequested());
    await crmBloc.stream
        .firstWhere((state) => state.status == CrmModuleStatus.ready);
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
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
      home: screen,
    ));
    if (settle) await tester.pumpAndSettle();
  }

  /// [initial] under a router whose other CRM routes are stub pages keyed
  /// by their whole location; [screen] builds the route under test.
  Future<void> pumpRouted(WidgetTester tester,
      {required String initial,
      required String path,
      required Widget Function(GoRouterState state) screen,
      Size size = const Size(390, 1400),
      double text = 1,
      double keyboard = 0,
      bool settle = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    Widget stub(GoRouterState s) =>
        Text('at ${s.uri}', key: ValueKey(s.uri.toString()));
    final router = GoRouter(initialLocation: initial, routes: [
      GoRoute(path: path, builder: (_, s) => screen(s)),
      for (final other in [
        '/crm',
        '/crm/lead/:id',
        '/crm/lead/:id/dispose',
      ])
        if (other != path) GoRoute(path: other, builder: (_, s) => stub(s)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(
        MaterialApp.router(theme: RvmTheme.light(), routerConfig: router));
    if (settle) await tester.pumpAndSettle();
  }

  /// Scrolls the screen's list to its end, checking for an exception (an
  /// overflow) at every step.
  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  void registerDialer(List<Uri> dialled) =>
      getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
        dialled.add(uri);
        return true;
      }));

  // ── My Leads ──────────────────────────────────────────────────────────

  group('My Leads', () {
    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the pack order, no fade, the app bar actions',
          (tester) async {
        await pump(tester, const CrmLeadsScreen(), dark: dark);
        expect(tester.takeException(), isNull);
        expect(find.text('My leads'), findsOneWidget);
        // C01, N01 and C02: Find by number, Filters and Refresh.
        for (final tooltip in ['Find by number', 'Filters', 'Refresh']) {
          expect(
              find.descendant(
                  of: find.byType(AppBar),
                  matching: find.byTooltip(tooltip)),
              findsOneWidget,
              reason: tooltip);
        }
        // C03: the five buckets with their counts, as chips.
        for (final label in [
          'All 3',
          'Uncontacted 0',
          'In progress 0',
          'Follow-up 1',
          'Not connected 0',
        ]) {
          expect(find.widgetWithText(ChoiceChip, label), findsOneWidget,
              reason: label);
        }
        expect(
            tester.widget<ChoiceChip>(find.byType(ChoiceChip).first).selected,
            isTrue);
        // Every chip is a 48 px target.
        for (final chip in tester.widgetList(find.byType(ChoiceChip))) {
          expect(tester.getSize(find.byWidget(chip)).height,
              greaterThanOrEqualTo(48));
        }
        // C04: the dark pill; C05: the lead cards.
        expect(find.widgetWithText(TeamDarkButton, 'Start calling · All'),
            findsOneWidget);
        expect(find.byType(CrmLeadTile), findsNWidgets(3));
        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        expect(top('All 3'), lessThan(top('Start calling · All')));
        expect(top('Start calling · All'), lessThan(top('Lead One')));
        expect(find.text('3 leads · All'), findsOneWidget);
        // No orange fade on this screen.
        expect(find.byType(TeamFadeButton), findsNothing);
      });

      testWidgets('$name: the follow-ups, overdue in crimson; masked only',
          (tester) async {
        await pump(tester, const CrmLeadsScreen(), dark: dark);
        final overdue = find.text('Overdue · 20/11 11:30 AM');
        expect(drawnColor(tester, overdue), p.danger);
        expect(tester.widget<Text>(overdue).style!.fontWeight, FontWeight.w700);
        expect(drawnColor(tester, find.text('Follow-up 5/1 10:00 AM')),
            p.text);
        // The masked number and stage read in the full text colour now, so the
        // number is not lost in the muted follow-up line.
        expect(drawnColor(tester, find.text('98XXXXXX41 · In progress')),
            p.text);
        expect(drawnColor(tester, find.text('Lead One')), p.text);
        // No real number anywhere.
        expect(find.textContaining(RegExp(r'\d{10}')), findsNothing);
        // The big orange Call button is its own button.
        expect(find.byType(CrmCallCircleButton), findsNWidgets(3));
      });
    }

    testWidgets(
        'Reassign on each card (KP, 3 Dec 2026): the caller is left out; '
        'the lead moves with the reason, and the list reloads',
        (tester) async {
      when(() => crm.reassignPeople()).thenAnswer((_) async => const [
            CrmReassignPerson(userId: 'me-1', name: 'Caller', level: 'team_leader'),
            CrmReassignPerson(userId: 'u2', name: 'Ravi', level: 'counsellor'),
          ]);
      when(() => crm.reassign(any(), any(), any(),
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => true);
      await pump(tester, const CrmLeadsScreen());
      expect(find.widgetWithText(TeamTextButton, 'Reassign'), findsNWidgets(3));
      clearInteractions(crm);

      final card = find.ancestor(
          of: find.text('Lead One'), matching: find.byType(CrmLeadTile));
      await tester.tap(find.descendant(of: card, matching: find.text('Reassign')));
      await tester.pumpAndSettle();
      expect(find.text('Reassign this lead'), findsOneWidget);
      final field = find.widgetWithText(TeamField, 'Give the lead to');
      await tester.tap(find.descendant(
          of: field,
          matching: find.byWidgetPredicate((w) => w is DropdownButton)));
      await tester.pumpAndSettle();
      // The caller (the owner) is not offered.
      expect(find.text('Caller · Team Lead'), findsNothing);
      await tester.tap(find.text('Ravi · Caller').last);
      await tester.pumpAndSettle();
      final confirm = find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Reassign'));
      expect(
          tester
              .widget<TeamDarkButton>(find.ancestor(
                  of: confirm, matching: find.byType(TeamDarkButton)))
              .onPressed,
          isNull,
          reason: 'no reason yet');
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Why is it moving? (required)'),
              matching: find.byType(TextField)),
          'Ravi takes the evening calls');
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      verify(() => crm.reassign(1, 'u2', 'Ravi takes the evening calls',
          idempotencyKey: any(named: 'idempotencyKey', that: isNotNull)))
          .called(1);
      expect(find.text('Reassign this lead'), findsNothing);
      expect(find.text('The lead is now with Ravi.'), findsOneWidget);
      // The list asks the server again.
      verify(() => crm.myLeads(any())).called(greaterThan(0));
    });

    testWidgets(
        'Reassign refused: the dialog stays open and says why; nothing '
        'reloads', (tester) async {
      when(() => crm.reassignPeople()).thenAnswer((_) async => const [
            CrmReassignPerson(userId: 'u2', name: 'Ravi', level: 'counsellor'),
          ]);
      when(() => crm.reassign(any(), any(), any(),
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenThrow(const UnknownFailure('You can reassign only your own leads.'));
      await pump(tester, const CrmLeadsScreen());
      clearInteractions(crm);
      final card = find.ancestor(
          of: find.text('Lead Two'), matching: find.byType(CrmLeadTile));
      await tester.tap(find.descendant(of: card, matching: find.text('Reassign')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.widgetWithText(TeamField, 'Give the lead to'),
          matching: find.byWidgetPredicate((w) => w is DropdownButton)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ravi · Caller').last);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Why is it moving? (required)'),
              matching: find.byType(TextField)),
          'Moving it on');
      await tester.pump();
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Reassign')));
      await tester.pumpAndSettle();
      expect(find.text('Reassign this lead'), findsOneWidget);
      expect(find.text('You can reassign only your own leads.'), findsOneWidget);
      verifyNever(() => crm.myLeads(any()));
      // Cancel closes it.
      await tester.tap(find.widgetWithText(TeamTextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Reassign this lead'), findsNothing);
    });

    testWidgets('a bucket chip shows its leads and names Start calling',
        (tester) async {
      await pump(tester, const CrmLeadsScreen());
      await tester.tap(find.text('Follow-up 1'));
      await tester.pumpAndSettle();
      expect(find.text('Start calling · Follow-up'), findsOneWidget);
      expect(find.text('Lead One'), findsOneWidget);
      expect(find.text('Lead Two'), findsNothing);

      // An empty bucket: its message where the list was; the chips and the
      // app bar actions stay.
      await tester.tap(find.text('Uncontacted 0'));
      await tester.pumpAndSettle();
      expect(find.text('No leads in uncontacted.'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNWidgets(5));
      expect(find.byTooltip('Find by number'), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsOneWidget);
    });

    testWidgets('Start calling asks for the bucket\'s next lead',
        (tester) async {
      when(() => crm.next(bucket: CrmBucket.all)).thenAnswer(
          (_) async => const CrmNextLead(lead: null, reason: 'empty'));
      await pump(tester, const CrmLeadsScreen());
      await tester.tap(find.text('Start calling · All'));
      await tester.pumpAndSettle();
      verify(() => crm.next(bucket: CrmBucket.all)).called(1);
      expect(find.text('No lead is waiting in All.'), findsOneWidget);
    });

    testWidgets('a row opens the lead; its Call starts the call',
        (tester) async {
      final dialled = <Uri>[];
      registerDialer(dialled);
      when(() => crm.startCall(1, origin: 'dialer')).thenAnswer((_) async =>
          const CrmStartedCall(
              callId: 88,
              leadId: 1,
              startedAt: null,
              mode: 'dial',
              phone: '0000000000'));
      await pumpRouted(tester,
          initial: '/crm/leads',
          path: '/crm/leads',
          screen: (_) => const CrmLeadsScreen());

      await tester.tap(find.text('Lead Two'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('/crm/lead/2')), findsOneWidget);
      verifyNever(() => crm.startCall(any(), origin: any(named: 'origin')));

      // Back on the list, the first row's Call.
      GoRouter.of(tester.element(find.byKey(const ValueKey('/crm/lead/2'))))
          .pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Call').first);
      await tester.pumpAndSettle();
      // One tap: no confirmation dialog stands between Call and the dialer.
      expect(find.text('Call this lead?'), findsNothing);
      verify(() => crm.startCall(1, origin: 'dialer')).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '0000000000')]);
      expect(
          find.byKey(
              const ValueKey('/crm/lead/1/dispose?callId=88&origin=dialer')),
          findsOneWidget);
    });

    testWidgets('screen readers: the row is one button, Call another',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const CrmLeadsScreen());
      final call = tester.getSemantics(find.byTooltip('Call').first);
      expect(call, containsSemantics(tooltip: 'Call', isButton: true));
      final row = tester.getSemantics(find.text('Lead One'));
      expect(row, containsSemantics(isButton: true));
      expect(row.label, contains('Lead One'));
      expect(row.label, contains('98XXXXXX41 · In progress'));
      expect(row.tooltip, isNot('Call'));
      handle.dispose();
    });

    testWidgets(
        'Find by number: Cancel and a short number send nothing; Find opens '
        'the lead; the field lives through the closing fade', (tester) async {
      when(() => crm.lookup('0000000000',
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => CrmLookupResult(
              lead: _detail(), ownerName: null, grantedUntil: null));
      await pumpRouted(tester,
          initial: '/crm/leads',
          path: '/crm/leads',
          screen: (_) => const CrmLeadsScreen());

      await tester.tap(find.byTooltip('Find by number'));
      await tester.pumpAndSettle();
      expect(find.text('Find by exact number'), findsOneWidget);
      // The kit field: its label above the box, the hint inside.
      final field = find.widgetWithText(TeamField, 'Full phone number');
      expect(field, findsOneWidget);
      expect(find.widgetWithText(TextField, '10 digits'), findsOneWidget);
      expect(
          tester.getBottomLeft(find.text('Full phone number')).dy,
          lessThanOrEqualTo(tester
              .getTopLeft(find.descendant(
                  of: field, matching: find.byType(InputDecorator)))
              .dy));
      expect(find.widgetWithText(TeamDarkButton, 'Find'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Find by exact number'), findsNothing);

      await tester.tap(find.byTooltip('Find by number'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12345');
      await tester.tap(find.text('Find'));
      await tester.pumpAndSettle();
      expect(find.text('Find by exact number'), findsOneWidget);

      await tester.enterText(find.byType(TextField), ' 0000000000 ');
      await tester.tap(find.text('Find'));
      // Through the dialog's closing fade, frame by frame: its field is
      // still drawn and its controller must still be alive.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verify(() => crm.lookup('0000000000',
          idempotencyKey: any(named: 'idempotencyKey'))).called(1);
      expect(find.byKey(const ValueKey('/crm/lead/501')), findsOneWidget);
    });

    testWidgets(
        'Find by number on a 320 x 568 phone: no overflow at text x1 to x3, '
        'the keyboard up or down (#156 review)', (tester) async {
      for (final text in [1.0, 1.5, 2.0, 3.0]) {
        // The field takes the focus as the dialog opens, so the keyboard
        // is up in normal use.
        for (final keyboard in [0.0, 300.0]) {
          final at = 'x$text, keyboard $keyboard';
          await pump(tester, const CrmLeadsScreen(),
              size: const Size(320, 568), text: text, keyboard: keyboard);
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Find by number'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: at);
          expect(find.text('Find by exact number'), findsOneWidget, reason: at);
          // The title and the field scroll between the pinned actions.
          final scroll = find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(SingleChildScrollView));
          expect(scroll, findsOneWidget, reason: at);
          await tester.drag(scroll, const Offset(0, -300));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: at);
          // Both actions stay on the dialog, inside the phone.
          for (final action in ['Cancel', 'Find']) {
            final rect = tester.getRect(find.text(action));
            expect(rect.bottom, lessThanOrEqualTo(568 - keyboard),
                reason: '$action, $at');
          }
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets(
        'Find by number at text x3 with the keyboard up: the number typed '
        'and Find still open the lead', (tester) async {
      when(() => crm.lookup('0000000000',
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => CrmLookupResult(
              lead: _detail(), ownerName: null, grantedUntil: null));
      await pumpRouted(tester,
          initial: '/crm/leads',
          path: '/crm/leads',
          screen: (_) => const CrmLeadsScreen(),
          size: const Size(320, 568),
          text: 3,
          keyboard: 300);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Find by number'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0000000000');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Find'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      verify(() => crm.lookup('0000000000',
          idempotencyKey: any(named: 'idempotencyKey'))).called(1);
      expect(find.byKey(const ValueKey('/crm/lead/501')), findsOneWidget);
    });

    testWidgets('Refresh reloads; a pull waits for the leads', (tester) async {
      await pump(tester, const CrmLeadsScreen());
      verify(() => crm.myLeads(any())).called(5);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      verify(() => crm.myLeads(any())).called(5);

      final reply = Completer<CrmLeadPage>();
      when(() => crm.myLeads(any())).thenAnswer((_) => reply.future);
      await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      reply.complete(_page(CrmBucket.all));
      await tester.pumpAndSettle();
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });

    testWidgets('loading: the grey blocks, never "No leads" before the answer',
        (tester) async {
      final reply = Completer<CrmLeadPage>();
      when(() => crm.myLeads(any())).thenAnswer((_) => reply.future);
      await pump(tester, const CrmLeadsScreen(), settle: false);
      // The very first frame, before the load has started.
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.textContaining('No leads'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.text('My leads'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      reply.complete(_page(CrmBucket.all));
      await tester.pumpAndSettle();
      expect(find.text('Lead One'), findsOneWidget);
    });

    testWidgets('a failed load: the error under the app bar', (tester) async {
      when(() => crm.myLeads(any()))
          .thenThrow(const ServerFailure('The leads could not be loaded.'));
      await pump(tester, const CrmLeadsScreen());
      expect(find.text('My leads'), findsOneWidget);
      expect(find.byType(AppError), findsOneWidget);
    });

    testWidgets('a phone HR has not bound: the blocked state, no throw',
        (tester) async {
      when(() => crm.myLeads(any())).thenAnswer((_) async => const CrmLeadPage(
            leads: [],
            next: null,
            failure: ForbiddenFailure(
                'This phone is not your registered phone. Use your registered '
                    'phone, or ask HR to approve this one.',
                'DEVICE_NOT_BOUND'),
          ));
      await pump(tester, const CrmLeadsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('My leads'), findsOneWidget);
      expect(find.text('This phone is not approved'), findsOneWidget);
      expect(find.textContaining('ask HR to approve this one'), findsOneWidget);
      expect(find.byType(AppError), findsNothing);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the '
          'keyboard up', (tester) async {
        await pump(tester, const CrmLeadsScreen(),
            dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester);
        expect(find.byTooltip('Refresh'), findsOneWidget);
      });
    }
  });

  // ── Add a lead ────────────────────────────────────────────────────────

  group('Add a lead', () {
    setUp(() {
      when(() => crm.addLead(
                name: any(named: 'name'),
                phone: any(named: 'phone'),
                source: any(named: 'source'),
                campaignId: any(named: 'campaignId'),
                altPhone: any(named: 'altPhone'),
                idempotencyKey: any(named: 'idempotencyKey'),
              ))
          .thenAnswer((_) async => CrmAddLeadResult(
              lead: _detail(), existed: false, ownerName: null, callId: 77));
    });

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: the labels above the boxes; Add and '
          'call is the one fade', (tester) async {
        await pump(tester, const CrmAddLeadScreen(), dark: dark);
        expect(tester.takeException(), isNull);
        expect(find.text('Add a lead'), findsOneWidget);
        double? last;
        for (final label in [
          'Name',
          'Phone number',
          'Alternate number (optional)',
          'Source',
          'Campaign',
        ]) {
          final field = find.widgetWithText(TeamField, label);
          expect(field, findsOneWidget, reason: label);
          final box =
              find.descendant(of: field, matching: find.byType(InputDecorator));
          // The label above its box, 13 px 700 in the text colour.
          expect(tester.getBottomLeft(find.text(label)).dy,
              lessThanOrEqualTo(tester.getTopLeft(box).dy),
              reason: label);
          final style = tester.widget<Text>(find.text(label)).style!;
          expect(style.fontSize, 13, reason: label);
          expect(style.fontWeight, FontWeight.w700, reason: label);
          expect(drawnColor(tester, find.text(label)), p.text, reason: label);
          // The kit's 56 px box, the dropdowns too.
          expect(tester.getSize(box).height, 56, reason: label);
          // In the kit's order.
          final y = tester.getTopLeft(field).dy;
          if (last != null) expect(y, greaterThan(last), reason: label);
          last = y;
        }
        expect(find.widgetWithText(TextField, '10 digits'), findsOneWidget);
        expect(find.text('Walk-in'), findsOneWidget);
        expect(find.text('Enquiries'), findsOneWidget);
        expect(find.byType(TeamFadeButton), findsOneWidget);
        expect(find.widgetWithText(TeamFadeButton, 'Add and dispose'),
            findsOneWidget);
        expect(find.textContaining('One phone number is always one lead.'), findsOneWidget);
      });
    }

    testWidgets('screen readers: each box is named by its label',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const CrmAddLeadScreen());
      final name = tester.getSemantics(find.byType(TextField).first);
      expect(name, containsSemantics(isTextField: true));
      expect(name.label, contains('Name'));
      handle.dispose();
    });

    testWidgets('the checks before sending', (tester) async {
      await pump(tester, const CrmAddLeadScreen());
      await tester.tap(find.text('Add and dispose'));
      await tester.pump();
      expect(find.text('Enter a name.'), findsOneWidget);
      // Messages queue: let the first one in, its four seconds pass, and
      // it go.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Name'),
              matching: find.byType(TextField)),
          'Test Person');
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Phone number'),
              matching: find.byType(TextField)),
          '12345');
      await tester.tap(find.text('Add and dispose'));
      await tester.pump();
      expect(find.text('Enter the full ten-digit number.'), findsOneWidget);
      verifyNever(() => crm.addLead(
            name: any(named: 'name'),
            phone: any(named: 'phone'),
            source: any(named: 'source'),
            campaignId: any(named: 'campaignId'),
            altPhone: any(named: 'altPhone'),
            idempotencyKey: any(named: 'idempotencyKey'),
          ));
    });

    testWidgets('a new lead: sent as typed and chosen, then its form opens',
        (tester) async {
      final reply = Completer<CrmAddLeadResult>();
      when(() => crm.addLead(
            name: any(named: 'name'),
            phone: any(named: 'phone'),
            source: any(named: 'source'),
            campaignId: any(named: 'campaignId'),
            altPhone: any(named: 'altPhone'),
            idempotencyKey: any(named: 'idempotencyKey'),
          )).thenAnswer((_) => reply.future);
      await pumpRouted(tester,
          initial: '/crm/add',
          path: '/crm/add',
          screen: (_) => const CrmAddLeadScreen());
      Finder box(String label) => find.descendant(
          of: find.widgetWithText(TeamField, label),
          matching: find.byType(TextField));
      await tester.enterText(box('Name'), '  Test Person ');
      await tester.enterText(box('Phone number'), '0000000000');
      // Source: Referral; Campaign: Walk-ins.
      await tester.tap(find.text('Walk-in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Referral').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enquiries'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Walk-ins').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add and dispose'));
      await tester.pump();
      // While it saves: "Saving…", and the button is off.
      expect(find.text('Saving…'), findsOneWidget);
      final saving = tester.widget<FilledButton>(find.descendant(
          of: find.widgetWithText(TeamFadeButton, 'Saving…'),
          matching: find.byType(FilledButton)));
      expect(saving.onPressed, isNull);

      reply.complete(CrmAddLeadResult(
          lead: _detail(), existed: false, ownerName: null, callId: 77));
      await tester.pumpAndSettle();
      verify(() => crm.addLead(
            name: 'Test Person',
            phone: '0000000000',
            source: 'referral',
            campaignId: 2,
            altPhone: null,
            idempotencyKey: any(named: 'idempotencyKey'),
          )).called(1);
      expect(
          find.byKey(
              const ValueKey('/crm/lead/501/dispose?callId=77&origin=manual')),
          findsOneWidget);
    });

    testWidgets('a number on file: its owner and three rows in the sheet',
        (tester) async {
      when(() => crm.addLead(
                name: any(named: 'name'),
                phone: any(named: 'phone'),
                source: any(named: 'source'),
                campaignId: any(named: 'campaignId'),
                altPhone: any(named: 'altPhone'),
                idempotencyKey: any(named: 'idempotencyKey'),
              ))
          .thenAnswer((_) async => CrmAddLeadResult(
              lead: _detail(),
              existed: true,
              ownerName: 'Owner One',
              callId: null));
      await pumpRouted(tester,
          initial: '/crm/add',
          path: '/crm/add',
          screen: (_) => const CrmAddLeadScreen());
      Finder box(String label) => find.descendant(
          of: find.widgetWithText(TeamField, label),
          matching: find.byType(TextField));
      await tester.enterText(box('Name'), 'Test Person');
      await tester.enterText(box('Phone number'), '0000000000');
      await tester.tap(find.text('Add and dispose'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TeamSheetHeader, 'Test Lead'), findsOneWidget);
      expect(find.text('Already on file · Owner One'), findsOneWidget);
      for (final row in ['Log my call', 'Transfer to me', 'Open the lead']) {
        expect(find.widgetWithText(TeamListRow, row), findsOneWidget,
            reason: row);
      }
      await tester.tap(find.text('Open the lead'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('/crm/lead/501')), findsOneWidget);
    });

    /// A number already on file: the form sent, the sheet open.
    Future<void> openOnFile(WidgetTester tester,
        {Size size = const Size(390, 1400),
        double text = 1,
        double keyboard = 0}) async {
      when(() => crm.addLead(
                name: any(named: 'name'),
                phone: any(named: 'phone'),
                source: any(named: 'source'),
                campaignId: any(named: 'campaignId'),
                altPhone: any(named: 'altPhone'),
                idempotencyKey: any(named: 'idempotencyKey'),
              ))
          .thenAnswer((_) async => CrmAddLeadResult(
              lead: _detail(),
              existed: true,
              ownerName: 'Owner One',
              callId: null));
      await pumpRouted(tester,
          initial: '/crm/add',
          path: '/crm/add',
          screen: (_) => const CrmAddLeadScreen(),
          size: size,
          text: text,
          keyboard: keyboard);
      Finder box(String label) => find.descendant(
          of: find.widgetWithText(TeamField, label),
          matching: find.byType(TextField));
      await tester.enterText(box('Name'), 'Test Person');
      await tester.enterText(box('Phone number'), '0000000000');
      await tester.scrollUntilVisible(find.text('Add and dispose'), 100,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add and dispose'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Already on file · Owner One'), findsOneWidget);
    }

    testWidgets(
        'a number on file: Log my call starts a manual call, the dialer, '
        'then its form', (tester) async {
      final dialled = <Uri>[];
      registerDialer(dialled);
      when(() => crm.startCall(501, origin: 'manual')).thenAnswer((_) async =>
          const CrmStartedCall(
              callId: 88,
              leadId: 501,
              startedAt: null,
              mode: 'dial',
              phone: '0000000000'));
      await openOnFile(tester);
      await tester.tap(find.text('Log my call'));
      await tester.pumpAndSettle();
      expect(find.text('Already on file · Owner One'), findsNothing);
      // One tap: no confirmation dialog stands between Call and the dialer.
      expect(find.text('Call this lead?'), findsNothing);
      verify(() => crm.startCall(501, origin: 'manual')).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '0000000000')]);
      expect(
          find.byKey(
              const ValueKey('/crm/lead/501/dispose?callId=88&origin=manual')),
          findsOneWidget);
    });

    testWidgets(
        'a number on file: Transfer to me moves the lead and opens it; a '
        'refusal is said', (tester) async {
      when(() => crm.transferToMe(501,
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async {});
      await openOnFile(tester);
      await tester.tap(find.text('Transfer to me'));
      await tester.pumpAndSettle();
      verify(() => crm.transferToMe(501,
          idempotencyKey: any(named: 'idempotencyKey'))).called(1);
      expect(find.byKey(const ValueKey('/crm/lead/501')), findsOneWidget);

      // Refused: the server's words, and the form stays.
      await tester.pumpWidget(const SizedBox());
      when(() => crm.transferToMe(501,
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenThrow(const ServerFailure('This lead is not yours to take.'));
      await openOnFile(tester);
      await tester.tap(find.text('Transfer to me'));
      await tester.pumpAndSettle();
      expect(find.text('This lead is not yours to take.'), findsOneWidget);
      expect(find.text('Add and dispose'), findsOneWidget);
    });

    testWidgets(
        'a number on file at 320 x 568, text x3, the keyboard up or down: '
        'the sheet scrolls without overflow and its rows answer',
        (tester) async {
      for (final keyboard in [300.0, 0.0]) {
        await openOnFile(tester,
            size: const Size(320, 568), text: 3, keyboard: keyboard);
        final sheet = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(SingleChildScrollView));
        expect(sheet, findsOneWidget);
        for (var i = 0; i < 6; i++) {
          await tester.drag(sheet, const Offset(0, -150));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'keyboard $keyboard');
        }
        await tester.ensureVisible(find.text('Open the lead'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open the lead'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'keyboard $keyboard');
        expect(find.byKey(const ValueKey('/crm/lead/501')), findsOneWidget,
            reason: 'keyboard $keyboard');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets(
        'the number boxes show their limit only near it, for screen readers '
        'too (#156 review)', (tester) async {
      final handle = tester.ensureSemantics();
      final p = RvmPalette.light;
      await pump(tester, const CrmAddLeadScreen());
      final alt = find.descendant(
          of: find.widgetWithText(TeamField, 'Alternate number (optional)'),
          matching: find.byType(TextField));
      // Well inside the 16: no counter, as the kit draws the box.
      await tester.enterText(alt, '1' * 14);
      await tester.pump();
      expect(find.text('14/16'), findsNothing);
      // From nine tenths: the kit's caption under the box, muted.
      await tester.enterText(alt, '1' * 15);
      await tester.pump();
      final counter = find.text('15/16');
      expect(counter, findsOneWidget);
      expect(drawnColor(tester, counter), p.textMuted);
      expect(tester.widget<Text>(counter).style!.fontSize,
          RvmType.caption.fontSize);
      // Under the box (below the typed line), at its end.
      final typed =
          find.descendant(of: alt, matching: find.byType(EditableText));
      expect(tester.getTopLeft(counter).dy,
          greaterThan(tester.getBottomLeft(typed).dy));
      expect(tester.getTopRight(counter).dx,
          greaterThan(tester.getCenter(alt).dx));
      expect(find.bySemanticsLabel('1 character remaining'), findsOneWidget);
      // The limit holds: the 17th digit is not taken.
      await tester.enterText(alt, '1' * 17);
      await tester.pump();
      expect(find.text('16/16'), findsOneWidget);
      expect(find.bySemanticsLabel('No characters remaining'), findsOneWidget);
      expect(tester.widget<TextField>(alt).controller!.text, '1' * 16);
      handle.dispose();
    });

    testWidgets('loading: the app bar over the grey blocks', (tester) async {
      final reply = Completer<CrmSetup>();
      when(() => crm.setup()).thenAnswer((_) => reply.future);
      await pump(tester, const CrmAddLeadScreen(), settle: false);
      expect(find.text('Add a lead'), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      reply.complete(_setup);
      await tester.pumpAndSettle();
      expect(find.text('Add and dispose'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the '
          'keyboard up', (tester) async {
        await pump(tester, const CrmAddLeadScreen(),
            dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester);
        expect(find.textContaining('One phone number is always one lead.'), findsOneWidget);
      });
    }
  });

  // ── Follow-ups ────────────────────────────────────────────────────────

  group('Follow-ups', () {
    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: the Day / Week tabs, the week strip, '
          'Missed first and Later today', (tester) async {
        await pump(tester, const CrmCalendarScreen(), dark: dark);
        expect(tester.takeException(), isNull);
        expect(find.text('Follow-ups'), findsOneWidget);
        // C01: Refresh on the app bar.
        expect(
            find.descendant(
                of: find.byType(AppBar),
                matching: find.byTooltip('Refresh')),
            findsOneWidget);
        final tabs =
            tester.widget<TeamSegmentedTabs>(find.byType(TeamSegmentedTabs));
        expect(tabs.labels, ['Day', 'Week']);
        expect(tabs.selectedIndex, 0);
        // The selected day's missed and later follow-ups.
        expect(find.text('Missed'), findsOneWidget);
        expect(find.text('Later today'), findsOneWidget);
        expect(find.text('Lead One'), findsOneWidget);
        expect(find.text('Lead Two'), findsOneWidget);
        expect(find.text('Lead Three'), findsNothing);
        // The overdue one is crimson, with the danger colour on its time.
        final late = find.text('9:00 AM');
        expect(drawnColor(tester, late), p.danger);
        expect(drawnColor(tester, find.text('6:00 PM')), p.text);
        expect(find.byType(TeamFadeButton), findsNothing);
      });
    }

    testWidgets('Week groups every loaded day by day', (tester) async {
      await pump(tester, const CrmCalendarScreen());
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(find.text('Lead One'), findsOneWidget);
      expect(find.text('Lead Two'), findsOneWidget);
      expect(find.text('Lead Three'), findsOneWidget);
      // A day heading with its count.
      expect(find.text(_dayTitle(_today(0))), findsOneWidget);
      expect(find.text(_dayTitle(_today(10).add(const Duration(days: 1)))),
          findsOneWidget);
    });

    testWidgets('a row opens its lead', (tester) async {
      await pumpRouted(tester,
          initial: '/crm/calendar',
          path: '/crm/calendar',
          screen: (_) => const CrmCalendarScreen());
      await tester.tap(find.text('Lead Two'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('/crm/lead/2')), findsOneWidget);
    });

    testWidgets('an empty list: its message, and Refresh asks again',
        (tester) async {
      when(() => crm.followups(from: any(named: 'from'), to: any(named: 'to')))
          .thenAnswer((_) async => const []);
      await pump(tester, const CrmCalendarScreen());
      expect(find.text('No follow-ups coming up.'), findsOneWidget);
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      verify(() =>
              crm.followups(from: any(named: 'from'), to: any(named: 'to')))
          .called(2);
    });

    testWidgets(
        'loading: the grey blocks, never "No follow-ups" before the answer',
        (tester) async {
      final reply = Completer<List<CrmFollowup>>();
      when(() => crm.followups(from: any(named: 'from'), to: any(named: 'to')))
          .thenAnswer((_) => reply.future);
      await pump(tester, const CrmCalendarScreen(), settle: false);
      // The very first frame, before the load has started.
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.text('No follow-ups coming up.'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AppLoading), findsOneWidget);
      reply.complete(const []);
      await tester.pumpAndSettle();
      expect(find.text('No follow-ups coming up.'), findsOneWidget);
    });

    testWidgets('a pull waits for the follow-ups; a failure shows the error',
        (tester) async {
      await pump(tester, const CrmCalendarScreen());
      final reply = Completer<List<CrmFollowup>>();
      when(() => crm.followups(from: any(named: 'from'), to: any(named: 'to')))
          .thenAnswer((_) => reply.future);
      await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      reply.complete(_followups());
      await tester.pumpAndSettle();
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });

    testWidgets('a failed load: the error under the app bar', (tester) async {
      when(() => crm.followups(from: any(named: 'from'), to: any(named: 'to')))
          .thenThrow(
              const ServerFailure('The follow-ups could not be loaded.'));
      await pump(tester, const CrmCalendarScreen());
      expect(find.text('Follow-ups'), findsOneWidget);
      expect(find.byType(AppError), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the '
          'keyboard up', (tester) async {
        await pump(tester, const CrmCalendarScreen(),
            dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester);
        expect(find.byTooltip('Refresh'), findsOneWidget);
      });
    }
  });

  // ── Call ──────────────────────────────────────────────────────────────

  group('Call', () {
    testWidgets(
        'the app bar over the grey blocks, no spinner; then the dialer and '
        'the form', (tester) async {
      final dialled = <Uri>[];
      registerDialer(dialled);
      final number = Completer<String>();
      when(() => crm.dial(9001)).thenAnswer((_) => number.future);
      await pumpRouted(tester,
          initial: '/crm/call/9001?leadId=501',
          path: '/crm/call/:callId',
          screen: (s) => CrmCallScreen(
              callId: int.parse(s.pathParameters['callId']!),
              leadId: int.parse(s.uri.queryParameters['leadId']!)),
          settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Calling'), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      verify(() => crm.dial(9001)).called(1);

      number.complete('0000000000');
      await tester.pumpAndSettle();
      expect(dialled, [Uri(scheme: 'tel', path: '0000000000')]);
      expect(
          find.byKey(const ValueKey(
              '/crm/lead/501/dispose?callId=9001&origin=callback')),
          findsOneWidget);
    });
  });

  // ── Call form ─────────────────────────────────────────────────────────

  group('Call form', () {
    /// The form's one-second timer never lets the frames settle: fixed
    /// frames instead.
    Future<void> open(WidgetTester tester,
        {bool dark = false,
        Size size = const Size(390, 1600),
        double text = 1,
        double keyboard = 0}) async {
      await pump(tester, const CrmDispositionScreen(leadId: 501, callId: 9001),
          dark: dark,
          size: size,
          text: text,
          keyboard: keyboard,
          settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> close(WidgetTester tester) =>
        tester.pumpWidget(const SizedBox());

    /// The Stage dropdown's own value, apart from the lead card's stage pill.
    Finder stageValue(String value) => find.descendant(
        of: find.widgetWithText(TeamField, 'Stage'),
        matching: find.text(value));

    for (final dark in [false, true]) {
      final p = dark ? RvmPalette.dark : RvmPalette.light;
      testWidgets(
          '${dark ? 'dark' : 'light'}: Call form with its timer; the name '
          'first; Save the one fade, off until answered', (tester) async {
        await open(tester, dark: dark);
        expect(tester.takeException(), isNull);
        final bar = find.byType(AppBar);
        expect(
            find.descendant(
                of: bar, matching: find.text('Dispose · Test Lead')),
            findsOneWidget);
        final timer =
            find.descendant(of: bar, matching: find.textContaining('Form 00:'));
        expect(timer, findsOneWidget);
        expect(tester.widget<Text>(timer).style!.fontFeatures,
            contains(const FontFeature.tabularFigures()));
        expectReads(tester, timer,
            roles: [p.shellMuted], background: p.shell, min: 4.5);
        // The lead's name, then the question, then the two chips.
        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        expect(top('Test Lead'), lessThan(top('Did the call connect?')));
        expect(top('Did the call connect?'), lessThan(top('Connected')));
        expect(drawnColor(tester, find.text('Test Lead')), p.text);
        expect(find.widgetWithText(ChoiceChip, 'Connected'), findsOneWidget);
        expect(
            find.widgetWithText(ChoiceChip, 'Not connected'), findsOneWidget);
        // C14: the one fade, off until the call is answered.
        expect(find.byType(TeamFadeButton), findsOneWidget);
        final save = tester.widget<FilledButton>(find.descendant(
            of: find.widgetWithText(TeamFadeButton, 'Save and finish'),
            matching: find.byType(FilledButton)));
        expect(save.onPressed, isNull);

        // The timer keeps its words, and after ten minutes it is crimson
        // on the shell and bolder.
        await tester.pump(const Duration(minutes: 10, seconds: 1));
        final late =
            find.descendant(of: bar, matching: find.textContaining('Form 10:'));
        expectReads(tester, late,
            roles: [p.dangerOnShell], background: p.shell, min: 4.5);
        expect(tester.widget<Text>(late).style!.fontWeight, FontWeight.w800);
        await close(tester);
      });
    }

    testWidgets('the lead card carries the web context above the form',
        (tester) async {
      when(() => crm.lead(501)).thenAnswer((_) async => _richDetail());
      await open(tester);
      expect(tester.takeException(), isNull);
      // Who is being called: the identity and the masked numbers.
      expect(find.text('Test Lead'), findsOneWidget);
      expect(find.text('90XXXXXX01 · Alt 91XXXXXX02'), findsOneWidget);
      expect(find.text('Enquiries · walk_in'), findsOneWidget);
      // What the web lead panel tells the caller.
      expect(find.text('Hot'), findsOneWidget);
      expect(find.text('Owner: Asha'), findsOneWidget);
      expect(find.text('Follow-ups'), findsOneWidget);
      expect(find.text('3 attempts'), findsOneWidget);
      expect(find.textContaining('Follow-up '), findsOneWidget);
      expect(find.textContaining('Last contact '), findsOneWidget);
      expect(find.textContaining('Wants the weekend batch'), findsOneWidget);
      expect(find.text('Course'), findsOneWidget);
      expect(find.text('AutoCAD'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);
      expect(find.text('Pune'), findsOneWidget);
      // The question still follows the card.
      expect(tester.getTopLeft(find.text('Did the call connect?')).dy,
          greaterThan(tester.getTopLeft(find.text('Test Lead')).dy));
      await close(tester);
    });

    testWidgets('a call from Not connected picks a valid Stage on Connected',
        (tester) async {
      when(() => crm.lead(501)).thenAnswer((_) async => _detail(
          stageKind: 'not_connected', stageId: 2, stageName: 'Not connected'));
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      // Not connected is not a stage a connected call may be saved to; the
      // first allowed stage is chosen so the dropdown has its own value.
      expect(stageValue('Open'), findsOneWidget);
    });

    testWidgets(
        'connected: the labels above, the script answers folded, the '
        'follow-up button; a missing remark is said in crimson',
        (tester) async {
      await open(tester);
      final p = RvmPalette.light;
      await tester.tap(find.text('Connected'));
      await tester.pump();
      for (final label in ['Stage', 'Tag', 'Remark (required)']) {
        expect(find.widgetWithText(TeamField, label), findsOneWidget,
            reason: label);
      }
      expect(stageValue('Open'), findsOneWidget);
      // Folded as before; opened, the three fields in the kit's stack.
      expect(find.text('Script answers (optional)'), findsOneWidget);
      expect(find.text('Education'), findsNothing);
      await tester.tap(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in ['Education', 'Work experience', 'Course package']) {
        expect(find.widgetWithText(TeamField, label), findsOneWidget,
            reason: label);
      }
      expect(
          find.widgetWithText(
              TeamOutlineButton, 'Set next follow-up (required)'),
          findsOneWidget);

      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      final message =
          find.text('A remark is required when the call connected.');
      expect(message, findsOneWidget);
      expect(drawnColor(tester, message), p.danger);
      verifyNever(() => crm.dispose(any(), any(),
          autoDial: any(named: 'autoDial'),
          idempotencyKey: any(named: 'idempotencyKey')));
      await close(tester);
    });

    testWidgets(
        'not connected: why, the try-again chips, Pick a time; the form '
        'reaches the server, then the CRM home', (tester) async {
      final bus = CrmRefreshBus();
      getIt.registerSingleton<CrmRefreshBus>(bus);
      when(() => crm.dispose(9001, any(),
              autoDial: any(named: 'autoDial'),
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => const CrmDisposeResult(
              lead: null,
              callId: 9001,
              formSeconds: 30,
              closedBySystem: false));
      await pumpRouted(tester,
          initial: '/crm/lead/501/dispose?callId=9001',
          path: '/crm/lead/:id/dispose',
          screen: (s) => CrmDispositionScreen(
              leadId: int.parse(s.pathParameters['id']!),
              callId: int.parse(s.uri.queryParameters['callId']!)),
          settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('Not connected'));
      await tester.pump();
      expect(find.widgetWithText(TeamField, 'Why not?'), findsOneWidget);
      expect(find.widgetWithText(TeamField, 'Remark'), findsOneWidget);
      for (final chip in ['1 hour', '6 hours', '1 day', 'Pick a time']) {
        expect(find.widgetWithText(ChoiceChip, chip), findsOneWidget,
            reason: chip);
      }
      // Pick a time shows its button.
      expect(find.text('Pick date and time'), findsNothing);
      await tester.tap(find.text('Pick a time'));
      await tester.pump();
      expect(find.widgetWithText(TeamOutlineButton, 'Pick date and time'),
          findsOneWidget);

      // Why: Busy; try again in 6 hours; a remark.
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Busy').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('6 hours'));
      await tester.pump();
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Remark'),
              matching: find.byType(TextField)),
          'Busy, call later');
      await tester.pump();

      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final draft = verify(() => crm.dispose(9001, captureAny(),
              autoDial: false, idempotencyKey: any(named: 'idempotencyKey')))
          .captured
          .single as CrmDispositionDraft;
      expect(draft.connected, isFalse);
      expect(draft.reason, 'busy');
      expect(draft.nextTry, '6h');
      expect(draft.remark, 'Busy, call later');
      expect(find.byKey(const ValueKey('/crm')), findsOneWidget);
      // The CRM home reloads its counts for the call just saved.
      expect(bus.revision, 1);
    });

    /// The form under a router (Save goes on to the CRM home), the server
    /// taking the form.
    Future<void> openRouted(WidgetTester tester) async {
      when(() => crm.dispose(9001, any(),
              autoDial: any(named: 'autoDial'),
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => const CrmDisposeResult(
              lead: null,
              callId: 9001,
              formSeconds: 30,
              closedBySystem: false));
      await pumpRouted(tester,
          initial: '/crm/lead/501/dispose?callId=9001',
          path: '/crm/lead/:id/dispose',
          screen: (s) => CrmDispositionScreen(
              leadId: int.parse(s.pathParameters['id']!),
              callId: int.parse(s.uri.queryParameters['callId']!)),
          size: const Size(390, 1600),
          settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// Picks [label] in the dropdown of the field labelled [field].
    Future<void> choose(WidgetTester tester, String field, String label) async {
      await tester.tap(find.descendant(
          of: find.widgetWithText(TeamField, field),
          matching: find.byWidgetPredicate((w) => w is DropdownButton)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(label).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    /// The labels of [field]'s dropdown, in its own order.
    List<String> dropdownLabels(WidgetTester tester, String field) {
      final dropdown = tester.widget<DropdownButton<dynamic>>(find.descendant(
          of: find.widgetWithText(TeamField, field),
          matching: find.byWidgetPredicate((w) => w is DropdownButton)));
      return [
        for (final item in dropdown.items!) ((item.child as Text).data ?? ''),
      ];
    }

    /// "Set next follow-up" or "Pick date and time": OK in the date picker,
    /// then OK in the time picker.
    Future<void> pickFollowup(WidgetTester tester, String button) async {
      await tester.tap(find.text(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TimePickerDialog), findsNothing);
    }

    CrmDispositionDraft sent() => verify(() => crm.dispose(9001, captureAny(),
            autoDial: false, idempotencyKey: any(named: 'idempotencyKey')))
        .captured
        .single as CrmDispositionDraft;

    testWidgets(
        'connected, filled in: the tag, the remark, the script answers and '
        'the follow-up picked in the date and time pickers reach the server',
        (tester) async {
      await openRouted(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      // Tag (C04): the stage's own tag.
      await choose(tester, 'Tag', 'Diploma lead');
      Finder box(String label) => find.descendant(
          of: find.widgetWithText(TeamField, label),
          matching: find.byType(TextField));
      await tester.enterText(box('Remark (required)'), 'Wants the diploma');
      // The script answers (C06 to C08): the dropdowns, with Other's box.
      await tester.tap(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await choose(tester, 'Education', 'ITI');
      await choose(tester, 'Work experience', 'Other');
      await tester.enterText(box('Work experience'), 'Two years');
      await choose(tester, 'Course package', 'Diploma');
      // C09: the date picker, then the time picker; the button then says
      // when.
      final before = DateTime.now();
      await pickFollowup(tester, 'Set next follow-up (required)');
      expect(find.text('Set next follow-up (required)'), findsNothing);
      expect(
          find.descendant(
              of: find.byType(TeamOutlineButton),
              matching: find.textContaining('Next follow-up: ')),
          findsOneWidget);

      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      final draft = sent();
      expect(draft.connected, isTrue);
      expect(draft.stageId, 1);
      expect(draft.tagId, 11);
      expect(draft.remark, 'Wants the diploma');
      expect(draft.toJson()['script'], {
        'education': 'ITI',
        'work_experience': 'Two years',
        'course_package': 'Diploma',
      });
      // About an hour on, to the minute (the pickers' first answer).
      expect(draft.nextFollowupAt, isNotNull);
      expect(
          draft.nextFollowupAt!
              .isAfter(before.add(const Duration(minutes: 58))),
          isTrue);
      expect(find.byKey(const ValueKey('/crm')), findsOneWidget);
    });

    testWidgets(
        'connected, a final stage: the follow-up gives way to its note, one '
        'already picked is dropped, and the form goes without it',
        (tester) async {
      when(() => crm.lead(501)).thenAnswer((_) async => _detail(
          stageId: 3, stageName: 'In progress', stageKind: 'in_progress'));
      await openRouted(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      expect(stageValue('In progress'), findsOneWidget);
      await pickFollowup(tester, 'Set next follow-up (required)');
      expect(find.textContaining('Next follow-up: '), findsOneWidget);

      // Stage (C03): Converted. The lead card follows the form: its stage
      // pill and its status pill both say Converted, not the old status.
      await choose(tester, 'Stage', 'Converted');
      final card = find.byType(CrmLeadContextCard);
      expect(
          find.descendant(
              of: card, matching: find.widgetWithText(TeamPill, 'Converted')),
          findsNWidgets(2));
      expect(
          find.descendant(
              of: card, matching: find.widgetWithText(TeamPill, 'In progress')),
          findsNothing);
      // The follow-up button is gone; only "Save and reassign…" stays.
      expect(
          find.descendant(
              of: find.byType(TeamOutlineButton),
              matching: find.textContaining('follow-up')),
          findsNothing);
      expect(find.byType(TeamOutlineButton), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Save and reassign…'),
          findsOneWidget);
      expect(find.text('A converted or lost lead needs no follow-up.'),
          findsOneWidget);
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Remark (required)'),
              matching: find.byType(TextField)),
          'Paid the fee');
      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final draft = sent();
      expect(draft.stageId, 4);
      expect(draft.stageIsFinal, isTrue);
      expect(draft.nextFollowupAt, isNull);
      expect(draft.toJson().containsKey('next_followup_at'), isFalse);
      expect(find.byKey(const ValueKey('/crm')), findsOneWidget);
    });

    testWidgets(
        'not connected, Pick a time: the pickers set the try-again time and '
        'the form carries it', (tester) async {
      await openRouted(tester);
      await tester.tap(find.text('Not connected'));
      await tester.pump();
      await choose(tester, 'Why not?', 'Busy');
      await tester.tap(find.text('Pick a time'));
      await tester.pump();
      await pickFollowup(tester, 'Pick date and time');
      expect(find.text('Pick date and time'), findsNothing);
      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final draft = sent();
      expect(draft.reason, 'busy');
      expect(draft.nextTry, 'pick');
      expect(draft.toJson()['next_followup_at'], isNotNull);
    });

    testWidgets(
        'a LOST lead on a connected call may go to every stage except '
        'Not connected (#160)', (tester) async {
      when(() => crm.lead(501)).thenAnswer((_) async =>
          _detail(stageId: 5, stageName: 'Lost', stageKind: 'lost'));
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      expect(dropdownLabels(tester, 'Stage'),
          ['Open', 'In progress', 'Converted', 'Lost']);
      expect(dropdownLabels(tester, 'Stage'), isNot(contains('Not connected')));
      await close(tester);
    });

    testWidgets(
        'changing the stage rebuilds Tag and clears one that no longer '
        'belongs (#160)', (tester) async {
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      await choose(tester, 'Tag', 'Diploma lead');
      expect(find.text('Diploma lead'), findsOneWidget);

      await choose(tester, 'Stage', 'In progress');
      expect(dropdownLabels(tester, 'Tag'), ['Warm']);
      final tag = tester.widget<DropdownButton<dynamic>>(find.descendant(
          of: find.widgetWithText(TeamField, 'Tag'),
          matching: find.byWidgetPredicate((w) => w is DropdownButton)));
      expect(tag.value, isNull);
      await close(tester);
    });

    testWidgets(
        'education and work experience offer the web presets and their '
        'Other box (#160)', (tester) async {
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      await tester.tap(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(dropdownLabels(tester, 'Education'), [
        '10th',
        '12th',
        'ITI',
        'Diploma',
        'B.Tech / B.E.',
        'B.Sc',
        'B.Com',
        'BA',
        'M.Tech',
        'MBA',
        'Other',
      ]);
      expect(dropdownLabels(tester, 'Work experience'), [
        'Fresher',
        '0–1 year',
        '1–3 years',
        '3–5 years',
        '5–10 years',
        '10+ years',
        'Other',
      ]);

      await choose(tester, 'Education', 'Other');
      final education = find.descendant(
          of: find.widgetWithText(TeamField, 'Education'),
          matching: find.byType(TextField));
      expect(education, findsOneWidget);
      await tester.enterText(education, 'Diploma in mechanical');
      await tester.pump();
      expect(tester.widget<TextField>(education).controller!.text,
          'Diploma in mechanical');
      await close(tester);
    });

    testWidgets(
        'course package comes from the server, with Other to type (#160)',
        (tester) async {
      when(() => crm.courseNames())
          .thenAnswer((_) async => const ['SolidWorks', 'AutoCAD']);
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      await tester.tap(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(dropdownLabels(tester, 'Course package'),
          ['AutoCAD', 'SolidWorks', 'Other (type below)']);

      await choose(tester, 'Course package', 'Other (type below)');
      final course = find.descendant(
          of: find.widgetWithText(TeamField, 'Course package'),
          matching: find.byType(TextField));
      expect(course, findsOneWidget);
      await tester.enterText(course, 'Custom course');
      await tester.pump();
      expect(
          tester.widget<TextField>(course).controller!.text, 'Custom course');
      await close(tester);
    });

    testWidgets(
        'an unreachable course catalog keeps the fallback and still lets a '
        'course be typed and sent (#160)', (tester) async {
      when(() => crm.courseNames())
          .thenAnswer((_) async => throw const NoConnectionFailure());
      await openRouted(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Remark (required)'),
              matching: find.byType(TextField)),
          'Wants a course');
      await tester.tap(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(dropdownLabels(tester, 'Course package'),
          [...CrmCourses.fallback, 'Other (type below)']);

      await choose(tester, 'Course package', 'Other (type below)');
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Course package'),
              matching: find.byType(TextField)),
          'Diploma in design');
      await tester.pump();
      await pickFollowup(tester, 'Set next follow-up (required)');
      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sent().coursePackage, 'Diploma in design');
    });

    testWidgets(
        'dark 320 x 568 at text x3 with the keyboard: the script dropdowns '
        'and Other box fit (#160)', (tester) async {
      await open(tester,
          dark: true, size: const Size(320, 568), text: 3, keyboard: 300);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('Connected'), 100,
          scrollable: list);
      final chip = find.widgetWithText(ChoiceChip, 'Connected');
      await tester.ensureVisible(chip);
      await tester.pump();
      await tester.tap(chip);
      await tester.pump();
      await tester.scrollUntilVisible(
          find.text('Script answers (optional)'), 100,
          scrollable: list);
      await tester.ensureVisible(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.tap(find.text('Script answers (optional)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      for (final field in ['Education', 'Work experience', 'Course package']) {
        await tester.scrollUntilVisible(
            find.widgetWithText(TeamField, field), 100,
            scrollable: list);
        await tester.pump();
      }
      await scrollThrough(tester);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets(
        'Speak the remark: the words heard are added to the remark and sent',
        (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(VoiceRemarks.channel, (call) async {
        expect(call.method, 'recognize');
        return 'call back after lunch';
      });
      addTearDown(
          () => messenger.setMockMethodCallHandler(VoiceRemarks.channel, null));
      await openRouted(tester);
      await tester.tap(find.text('Not connected'));
      await tester.pump();
      await choose(tester, 'Why not?', 'Busy');
      await tester.tap(find.text('1 hour'));
      await tester.pump();
      final remark = find.descendant(
          of: find.widgetWithText(TeamField, 'Remark'),
          matching: find.byType(TextField));
      await tester.enterText(remark, 'Busy.');
      await tester.tap(find.byTooltip('Speak the remark'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<TextField>(remark).controller!.text,
          'Busy. call back after lunch');
      await tester.tap(find.text('Save and finish'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sent().remark, 'Busy. call back after lunch');
    });

    testWidgets(
        'the remark shows its 2000 limit only near it (#156 review: it '
        'stopped the typing silently)', (tester) async {
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      final remark = find.descendant(
          of: find.widgetWithText(TeamField, 'Remark (required)'),
          matching: find.byType(TextField));
      await tester.enterText(remark, 'a' * 1799);
      await tester.pump();
      expect(find.textContaining('/2000'), findsNothing);
      await tester.enterText(remark, 'a' * 1800);
      await tester.pump();
      expect(find.text('1800/2000'), findsOneWidget);
      await tester.enterText(remark, 'a' * 2100);
      await tester.pump();
      expect(find.text('2000/2000'), findsOneWidget);
      expect(tester.widget<TextField>(remark).controller!.text.length, 2000);
      await close(tester);

      // On a 320 x 568 phone at text x3 with the keyboard up, the caption
      // fits under the box.
      await open(tester, size: const Size(320, 568), text: 3, keyboard: 300);
      final list = find.byType(Scrollable).first;
      final chip = find.widgetWithText(ChoiceChip, 'Connected');
      await tester.scrollUntilVisible(find.text('Connected'), 100,
          scrollable: list);
      await tester.ensureVisible(chip);
      await tester.pump();
      await tester.tap(chip);
      await tester.pump();
      final small = find.descendant(
          of: find.widgetWithText(TeamField, 'Remark (required)'),
          matching: find.byType(TextField));
      await tester.scrollUntilVisible(small, 100, scrollable: list);
      await tester.enterText(small, 'a' * 1900);
      await tester.pump();
      await tester.ensureVisible(find.text('1900/2000'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('1900/2000'), findsOneWidget);
      await scrollThrough(tester);
      await close(tester);
    });

    testWidgets(
        'Save and reassign (KP, 3 Dec 2026): the owner is not offered; a '
        'person and a reason are needed; the result is saved, then the lead '
        'goes to the person chosen with the reason', (tester) async {
      when(() => crm.lead(501)).thenAnswer((_) async => _richDetail());
      when(() => crm.reassignPeople()).thenAnswer((_) async => const [
            CrmReassignPerson(userId: 'u1', name: 'Asha', level: 'counsellor'),
            CrmReassignPerson(userId: 'u2', name: 'Ravi', level: 'team_leader'),
          ]);
      when(() => crm.reassign(501, any(), any(),
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => true);
      await openRouted(tester);
      Finder reassignButton() =>
          find.widgetWithText(TeamOutlineButton, 'Save and reassign…');
      // Waits, like Save, for Connected or Not connected.
      expect(tester.widget<TeamOutlineButton>(reassignButton()).onPressed,
          isNull);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Not connected'));
      await tester.pump();
      await choose(tester, 'Why not?', 'Busy');
      await tester.tap(find.text('6 hours'));
      await tester.pump();
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Remark'),
              matching: find.byType(TextField)),
          'Busy, call later');
      await tester.pump();

      await tester.tap(find.text('Save and reassign…'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Reassign this lead'), findsOneWidget);
      // Asha owns the lead now, so only Ravi is offered.
      expect(dropdownLabels(tester, 'Give the lead to'), ['Ravi · Team Lead']);
      Finder confirm() => find.widgetWithText(TeamDarkButton, 'Save and reassign');
      expect(tester.widget<TeamDarkButton>(confirm()).onPressed, isNull);
      await choose(tester, 'Give the lead to', 'Ravi · Team Lead');
      expect(tester.widget<TeamDarkButton>(confirm()).onPressed, isNull,
          reason: 'no reason yet');
      await tester.enterText(
          find.descendant(
              of: find.widgetWithText(TeamField, 'Why is it moving? (required)'),
              matching: find.byType(TextField)),
          'Ravi takes the evening calls');
      await tester.pump();
      // Nothing is sent until the dialog's own button.
      verifyNever(() => crm.dispose(any(), any(),
          autoDial: any(named: 'autoDial'),
          idempotencyKey: any(named: 'idempotencyKey')));

      await tester.tap(find.text('Save and reassign'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      final draft = sent();
      expect(draft.connected, isFalse);
      expect(draft.reason, 'busy');
      verify(() => crm.reassign(501, 'u2', 'Ravi takes the evening calls',
          idempotencyKey: any(named: 'idempotencyKey', that: isNotNull)))
          .called(1);
      expect(find.byKey(const ValueKey('/crm')), findsOneWidget);
    });

    testWidgets(
        'Save and reassign: Cancel in the dialog sends nothing and keeps the '
        'form', (tester) async {
      when(() => crm.reassignPeople()).thenAnswer((_) async => const [
            CrmReassignPerson(userId: 'u2', name: 'Ravi', level: 'team_leader'),
          ]);
      await openRouted(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Not connected'));
      await tester.pump();
      await choose(tester, 'Why not?', 'Busy');
      await tester.tap(find.text('6 hours'));
      await tester.pump();
      await tester.tap(find.text('Save and reassign…'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Reassign this lead'), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamTextButton, 'Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Reassign this lead'), findsNothing);
      expect(find.text('Did the call connect?'), findsOneWidget);
      verifyNever(() => crm.dispose(any(), any(),
          autoDial: any(named: 'autoDial'),
          idempotencyKey: any(named: 'idempotencyKey')));
      verifyNever(() => crm.reassign(any(), any(), any(),
          idempotencyKey: any(named: 'idempotencyKey')));
    });

    testWidgets(
        'screen readers: the remark box is named; the microphone is '
        'its own button', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await tester.tap(find.text('Connected'));
      await tester.pump();
      final remark = find.descendant(
          of: find.widgetWithText(TeamField, 'Remark (required)'),
          matching: find.byType(TextField));
      final box = tester.getSemantics(remark);
      expect(box, containsSemantics(isTextField: true));
      expect(box.label, contains('Remark (required)'));
      final mic = tester.getSemantics(find.byTooltip('Speak the remark'));
      expect(
          mic, containsSemantics(tooltip: 'Speak the remark', isButton: true));
      expect(identical(mic, box), isFalse);
      handle.dispose();
      await close(tester);
    });

    testWidgets('loading: Call form over the grey blocks', (tester) async {
      final reply = Completer<CrmLeadDetail>();
      when(() => crm.lead(501)).thenAnswer((_) => reply.future);
      await pump(tester, const CrmDispositionScreen(leadId: 501, callId: 9001),
          settle: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Call form'), findsOneWidget);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      reply.complete(_detail());
      await tester.pump();
      await tester.pump();
      expect(find.text('Did the call connect?'), findsOneWidget);
      await close(tester);
    });

    for (final dark in [false, true]) {
      for (final branch in ['Connected', 'Not connected']) {
        testWidgets(
            '${dark ? 'dark' : 'light'}, $branch: 320 x 568 at text x3 with '
            'the keyboard up', (tester) async {
          await open(tester,
              dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
          expect(tester.takeException(), isNull);
          // The list builds lazily: scroll the chip into view, the whole
          // chip (the keyboard leaves about 200 px; tapping a chip half
          // under it missed, and the branch never opened: #156 review).
          final list = find.byType(Scrollable).first;
          await tester.scrollUntilVisible(find.text(branch), 100,
              scrollable: list);
          final chip = find.widgetWithText(ChoiceChip, branch);
          await tester.ensureVisible(chip);
          await tester.pump();
          await tester.tap(chip);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
          expect(
              find.widgetWithText(
                  TeamField, branch == 'Connected' ? 'Stage' : 'Why not?'),
              findsOneWidget);
          if (branch == 'Connected') {
            final tile = find.text('Script answers (optional)');
            await tester.scrollUntilVisible(tile, 100, scrollable: list);
            await tester.ensureVisible(tile);
            await tester.pump();
            await tester.tap(tile);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.widgetWithText(TeamField, 'Education'), findsOneWidget);
          }
          await scrollThrough(tester);
          expect(find.text('Save and finish'), findsOneWidget);
          await close(tester);
        });
      }
    }
  });
}
