// team_app #156, build plan step 16: the hand-drawn CRM lead (kit
// team.crm_lead).
//
// What these pin: the summary block with the lead (two initials, the name,
// the masked number and source in mono), its pills (the stage as the light
// pill first, the app's own pills kept), the overdue follow-up in
// danger-on-shell, the remark and "Call" as the one fade; N01: the existing
// WhatsApp template button as the kit's WhatsApp fade, second in the grid,
// sending through the server so the number is never shown; the grid in two
// columns, stacking when a label would not fit; Call off for a final
// stage; the details rows and the timeline in mono; loading and failure
// under the app bar; and 320 x 568 at text x3 with the keyboard up.
//
// Added by the #156 review, the restyled actions pressed: "Call" on a stage
// that is not final starts the call, opens the dialer and then the form;
// "Add reference" sends the dialog's name and phone, trimmed; "Transfer to
// me" asks first and transfers only on yes.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/crm_lead_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockCrmRepository extends Mock implements CrmRepository {}

CrmLeadDetail _lead({
  String stageKind = 'in_progress',
  bool optOut = false,
  int? openCall = 9001,
  String? ownerId,
  String remark = 'Wants the evening batch.',
}) =>
    CrmLeadDetail.tryParse({
      'id': 501,
      'name': 'Rohit Kumar',
      'phone_masked': '98XXXXXX41',
      'campaign': {'id': 1, 'name': 'Enquiries'},
      'stage': {'id': 3, 'name': 'In progress', 'kind': stageKind},
      'tag': {'id': 7, 'name': 'Warm'},
      'owner':
          ownerId == null ? null : {'user_id': ownerId, 'name': 'Owner Name'},
      'status': 'open',
      'next_followup_at':
          DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
      'attempts': 2,
      'last_contact_at': null,
      'latest_remark': remark,
      'source': 'meta',
      'alt_phone_masked': null,
      'props': {'Qualification': 'ITI, Fitter', 'When can join': 'This month'},
      'source_detail': {},
      'created_at': '2026-11-17T21:40:00+05:30',
      'assigned_at': null,
      'whatsapp_opt_out': optOut,
      'referrer_lead_id': null,
      'open_call_id': openCall,
    })!;

final _timeline = CrmTimelinePage(events: [
  CrmTimelineEvent(
    id: 1,
    type: 'created',
    at: DateTime(2026, 11, 17, 21, 40),
    actorName: 'system',
    payload: const {},
  ),
], next: null);

const _template = CrmWaTemplate(
  id: 11,
  name: 'Batch timings',
  language: 'en',
  purpose: 'follow_up',
  approved: true,
  preview: 'The evening batch starts at 6 pm.',
);

void main() {
  late _MockCrmRepository crm;

  setUp(() async {
    await getIt.reset();
    crm = _MockCrmRepository();
    when(() => crm.lead(501)).thenAnswer((_) async => _lead());
    when(() => crm.timeline(501)).thenAnswer((_) async => _timeline);
    when(() => crm.waTemplates()).thenAnswer((_) async => const [_template]);
    when(() => crm.sendWhatsapp(501,
        templateId: any(named: 'templateId'),
        idempotencyKey: any(named: 'idempotencyKey'))).thenAnswer((_) async {});
    getIt.registerSingleton<CrmRepository>(crm);
  });

  tearDown(() => getIt.reset());

  /// The signed-in caller in the CRM: the answer `GET /crm/module` followed by
  /// `GET /crm/me` gives the shell (the screens read it from GetIt).
  Future<void> registerCrmUser({
    String userId = 'me-1',
    Set<String> capabilities = const {},
  }) async {
    final bloc = CrmModuleBloc(
      () async => const CrmModule(
        enabled: true,
        level: 'counsellor',
        winbackVisible: false,
        winbackCanManage: false,
        tabs: ['leads'],
        defaultTab: 'leads',
      ),
      loadMe: () async => CrmMe(
        userId: userId,
        name: 'Caller',
        level: 'counsellor',
        capabilities: capabilities,
        allCampaigns: false,
        onBreak: false,
        openCallId: null,
      ),
    );
    addTearDown(bloc.close);
    getIt.registerSingleton<CrmModuleBloc>(bloc);
    bloc.add(const CrmModuleLoadRequested());
    await bloc.stream.firstWhere((state) => state.status == CrmModuleStatus.ready);
  }

  /// Registers a default CRM caller (a Team Leader) for the tests that do not
  /// name one. Strict UI: before `/crm/me` the transfer and edit controls stay
  /// hidden, so a test that expects them must provide the caller.
  Future<void> ensureCrmUser() async {
    if (getIt.isRegistered<CrmModuleBloc>()) return;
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
        name: 'Caller',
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
  }

  Future<void> pump(
    WidgetTester tester, {
    bool dark = false,
    Size size = const Size(390, 1400),
    double text = 1,
    double keyboard = 0,
    bool settle = true,
  }) async {
    await ensureCrmUser();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: const CrmLeadScreen(leadId: 501),
    ));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  for (final dark in [false, true]) {
    final p = dark ? RvmPalette.dark : RvmPalette.light;
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the lead, its pills, the follow-up and Call',
        (tester) async {
      await pump(tester, dark: dark);
      expect(tester.takeException(), isNull);
      final block = find.byType(TeamSummaryBlock);

      expect(find.descendant(of: block, matching: find.text('RK')),
          findsOneWidget);
      expect(drawnColor(tester, find.text('Rohit Kumar')), p.onShell);
      // The masked number and source, in mono and the full on-shell colour so
      // the number reads at a glance (the field review asked for this).
      final source = find.text('98XXXXXX41 · Enquiries');
      expect(drawnColor(tester, source), p.onShell);
      expect(tester.widget<Text>(source).style!.fontFamily,
          RvmType.mono.fontFamily);
      // The stage leads the pills as the light pill; the app's own pills
      // stay.
      final stage = tester.widget<TeamHeaderPill>(find.ancestor(
          of: find.text('In progress'), matching: find.byType(TeamHeaderPill)));
      expect(stage.strong, isTrue);
      expect(drawnColor(tester, find.text('In progress')), p.shell);
      for (final pill in ['Warm', '2 attempts']) {
        expect(find.descendant(of: block, matching: find.text(pill)),
            findsOneWidget,
            reason: pill);
      }
      // Overdue: danger-on-shell.
      expect(drawnColor(tester, find.textContaining('Follow-up')),
          p.dangerOnShell);
      expect(find.text('“Wants the evening batch.”'), findsOneWidget);
      // "Call" is the screen's one fade, in the block.
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(
          find.descendant(
              of: block, matching: find.widgetWithText(TeamFadeButton, 'Call')),
          findsOneWidget);
    });
  }

  testWidgets('N01: WhatsApp is the green fade, second, through the server',
      (tester) async {
    // Wide, so the test font's em-wide letters fit two columns (the real
    // fonts' widths: real_fonts/crm_lead_fit_issue156_test).
    await pump(tester, size: const Size(1080, 1400));
    final whatsapp = find.widgetWithText(TeamWhatsAppButton, 'WhatsApp');
    expect(whatsapp, findsOneWidget);
    // The kit's order: Finish form, WhatsApp, Add reference, Transfer to me.
    final labels = [
      'Finish form',
      'WhatsApp',
      'Add reference',
      'Transfer to me'
    ];
    final at = [for (final l in labels) tester.getTopLeft(find.text(l))];
    expect(at[0].dy, closeTo(at[1].dy, 1), reason: 'one row');
    expect(at[1].dx, greaterThan(at[0].dx));
    expect(at[2].dy, greaterThan(at[0].dy));
    expect(at[2].dy, closeTo(at[3].dy, 1), reason: 'one row');
    expect(
        find.widgetWithText(TeamOutlineButton, 'Finish form'), findsOneWidget);
    // Only the masked number is ever on screen.
    expect(find.textContaining(RegExp(r'\d{10}')), findsNothing);

    // The label: the press scale's Transform is not on the hit path.
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp template'), findsOneWidget);
    await tester.tap(find.text('Batch timings'));
    await tester.pumpAndSettle();
    verify(() => crm.sendWhatsapp(501,
        templateId: 11,
        idempotencyKey: any(named: 'idempotencyKey'))).called(1);
    expect(find.text('WhatsApp queued.'), findsOneWidget);
  });

  testWidgets('opted out: no WhatsApp button, the pill says so',
      (tester) async {
    when(() => crm.lead(501)).thenAnswer((_) async => _lead(optOut: true));
    await pump(tester);
    expect(find.byType(TeamWhatsAppButton), findsNothing);
    expect(find.text('WhatsApp opted out'), findsOneWidget);
  });

  testWidgets('a final stage: Call is off', (tester) async {
    when(() => crm.lead(501))
        .thenAnswer((_) async => _lead(stageKind: 'converted'));
    await pump(tester);
    final call = tester.widget<FilledButton>(find.descendant(
        of: find.widgetWithText(TeamFadeButton, 'Call'),
        matching: find.byType(FilledButton)));
    expect(call.onPressed, isNull);
  });

  testWidgets('on a 320 px phone the actions stack in one column',
      (tester) async {
    await pump(tester, size: const Size(320, 1400));
    final labels = [
      'Finish form',
      'WhatsApp',
      'Add reference',
      'Transfer to me'
    ];
    final at = [for (final l in labels) tester.getCenter(find.text(l))];
    for (var i = 1; i < at.length; i++) {
      expect(at[i].dy, greaterThan(at[i - 1].dy), reason: labels[i]);
      expect(at[i].dx, closeTo(at[0].dx, 30), reason: labels[i]);
    }
  });

  testWidgets('the details as rows, the timeline in mono', (tester) async {
    await pump(tester);
    expect(find.text('Details'), findsOneWidget);
    for (final (key, value) in [
      ('Qualification', 'ITI, Fitter'),
      ('When can join', 'This month'),
    ]) {
      final row =
          find.ancestor(of: find.text(key), matching: find.byType(TeamListRow));
      expect(
          find.descendant(of: row, matching: find.text(value)), findsOneWidget);
    }
    expect(find.text('Lead created'), findsOneWidget);
    final meta = find.textContaining('system');
    expect(
        tester.widget<Text>(meta).style!.fontFamily, RvmType.mono.fontFamily);
  });

  testWidgets('loading: the grey blocks under the app bar', (tester) async {
    final reply = Completer<CrmLeadDetail>();
    when(() => crm.lead(501)).thenAnswer((_) => reply.future);
    await pump(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Lead'), findsOneWidget);
    expect(find.byType(AppLoading), findsOneWidget);
    // Never "not available" before the answer.
    expect(find.text('This lead is not available.'), findsNothing);
    reply.complete(_lead());
    await tester.pumpAndSettle();
    expect(find.text('Rohit Kumar'), findsOneWidget);
  });

  testWidgets('a failed load: the error under the app bar', (tester) async {
    when(() => crm.lead(501))
        .thenThrow(const ServerFailure('The lead could not be loaded.'));
    await pump(tester);
    expect(find.text('Lead'), findsOneWidget);
    expect(find.byType(AppError), findsOneWidget);
  });

  testWidgets('a pull reloads the lead and waits for it', (tester) async {
    await pump(tester);
    final reply = Completer<CrmLeadDetail>();
    when(() => crm.lead(501)).thenAnswer((_) => reply.future);
    await tester.fling(find.byType(ListView), const Offset(0, 800), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    reply.complete(_lead());
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  group('the actions pressed', () {
    /// The lead at its route, under a router whose form route is a stub
    /// page keyed by its whole location.
    Future<void> pumpRouted(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(initialLocation: '/crm/lead/501', routes: [
        GoRoute(
            path: '/crm/lead/:id',
            builder: (_, s) =>
                CrmLeadScreen(leadId: int.parse(s.pathParameters['id']!))),
        GoRoute(
            path: '/crm/lead/:id/dispose',
            builder: (_, s) => Text('dispose ${s.pathParameters['id']}',
                key: ValueKey(s.uri.toString()))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(
          MaterialApp.router(theme: RvmTheme.light(), routerConfig: router));
      await tester.pumpAndSettle();
    }

    testWidgets('Call starts the call, opens the dialer, then the form',
        (tester) async {
      final dialled = <Uri>[];
      getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
        dialled.add(uri);
        return true;
      }));
      when(() => crm.startCall(501, origin: 'dialer')).thenAnswer((_) async =>
          const CrmStartedCall(
              callId: 88,
              leadId: 501,
              startedAt: null,
              mode: 'dial',
              phone: '0000000000'));
      await pumpRouted(tester);

      // The label: the press scale's Transform is not on the hit path.
      await tester.tap(find.text('Call'));
      await tester.pumpAndSettle();
      // One tap: no confirmation dialog stands between Call and the dialer.
      expect(find.text('Call this lead?'), findsNothing);
      verify(() => crm.startCall(501, origin: 'dialer')).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '0000000000')]);
      expect(
          find.byKey(
              const ValueKey('/crm/lead/501/dispose?callId=88&origin=dialer')),
          findsOneWidget);
    });

    testWidgets('Call starts at once, with no confirmation dialog',
        (tester) async {
      final dialled = <Uri>[];
      getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
        dialled.add(uri);
        return true;
      }));
      when(() => crm.startCall(501, origin: 'dialer')).thenAnswer((_) async =>
          const CrmStartedCall(
              callId: 88,
              leadId: 501,
              startedAt: null,
              mode: 'dial',
              phone: '0000000000'));
      await pumpRouted(tester);

      await tester.tap(find.text('Call'));
      await tester.pumpAndSettle();

      expect(find.text('Call this lead?'), findsNothing);
      expect(find.text('Call now'), findsNothing);
      verify(() => crm.startCall(501, origin: 'dialer')).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '0000000000')]);
    });

    testWidgets('Add reference sends the name and phone, trimmed',
        (tester) async {
      when(() => crm.addReference(501,
              name: any(named: 'name'),
              phone: any(named: 'phone'),
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async => const CrmAddLeadResult(
              lead: null, existed: false, ownerName: null, callId: null));
      await pump(tester);

      await tester.tap(find.text('Add reference'));
      await tester.pumpAndSettle();
      expect(find.text('Add a reference'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextField, 'Friend’s name'), '  Test Friend ');
      await tester.enterText(
          find.widgetWithText(TextField, 'Phone number'), ' 0000000000  ');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      verify(() => crm.addReference(501,
          name: 'Test Friend',
          phone: '0000000000',
          idempotencyKey: any(named: 'idempotencyKey'))).called(1);
      expect(find.text('Reference added.'), findsOneWidget);
    });

    testWidgets('Transfer to me asks first, then transfers', (tester) async {
      when(() => crm.transferToMe(501,
              idempotencyKey: any(named: 'idempotencyKey')))
          .thenAnswer((_) async {});
      await pump(tester);

      // No: nothing is sent.
      await tester.tap(find.text('Transfer to me'));
      await tester.pumpAndSettle();
      expect(find.text('Transfer to me?'), findsOneWidget);
      expect(find.text('This lead will become yours.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => crm.transferToMe(any(),
          idempotencyKey: any(named: 'idempotencyKey')));

      // Yes: the server transfers it and the lead is read again.
      await tester.tap(find.text('Transfer to me'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transfer'));
      await tester.pumpAndSettle();
      verify(() => crm.transferToMe(501,
          idempotencyKey: any(named: 'idempotencyKey'))).called(1);
      // Once on opening, once after the transfer.
      verify(() => crm.lead(501)).called(2);
      expect(find.text('This lead is yours now.'), findsOneWidget);
    });
  });

  testWidgets('a caller cannot transfer or edit another owner\'s lead',
      (tester) async {
    await registerCrmUser(userId: 'me-1');
    when(() => crm.lead(501)).thenAnswer((_) async => _lead(ownerId: 'other'));
    await pump(tester);

    expect(find.text('Transfer to me'), findsNothing);
    expect(find.byTooltip('Edit remark'), findsNothing);
    expect(find.text('Reassign'), findsNothing);
  });

  testWidgets('a caller edits their own lead, but still cannot transfer it',
      (tester) async {
    await registerCrmUser(userId: 'me-1');
    when(() => crm.lead(501)).thenAnswer((_) async => _lead(ownerId: 'me-1'));
    await pump(tester);

    expect(find.text('Transfer to me'), findsNothing);
    expect(find.byTooltip('Edit remark'), findsOneWidget);
    // KP, 3 Dec 2026: a caller may give their own lead to someone else.
    expect(find.text('Reassign'), findsOneWidget);
  });

  testWidgets('a team leader may transfer and edit a lead in scope',
      (tester) async {
    await registerCrmUser(
        userId: 'lead-1',
        capabilities: const {'self_transfer', 'reallot'});
    when(() => crm.lead(501)).thenAnswer((_) async => _lead(ownerId: 'other'));
    await pump(tester);

    expect(find.text('Transfer to me'), findsOneWidget);
    expect(find.byTooltip('Edit remark'), findsOneWidget);
    expect(find.text('Reassign'), findsOneWidget);
  });

  // ── Reassign (KP, 3 Dec 2026) ─────────────────────────────────────────

  /// Opens Reassign, picks [person], types [reason] and confirms.
  Future<void> reassignTo(
      WidgetTester tester, String person, String reason) async {
    await tester.tap(find.text('Reassign'));
    await tester.pumpAndSettle();
    expect(find.text('Reassign this lead'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamField, 'Give the lead to'),
        matching: find.byWidgetPredicate((w) => w is DropdownButton)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(person).last);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.widgetWithText(TeamField, 'Why is it moving? (required)'),
            matching: find.byType(TextField)),
        reason);
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Reassign')));
    await tester.pumpAndSettle();
  }

  void stubPeople() {
    when(() => crm.reassignPeople()).thenAnswer((_) async => const [
          CrmReassignPerson(
              userId: 'other', name: 'Owner Name', level: 'counsellor'),
          CrmReassignPerson(userId: 'me-1', name: 'Caller', level: 'counsellor'),
          CrmReassignPerson(userId: 'u2', name: 'Ravi', level: 'counsellor'),
        ]);
    when(() => crm.reassign(501, any(), any(),
            idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => true);
  }

  testWidgets(
      'a team leader reassigns a lead: the owner is not offered, the lead '
      'moves with the reason, and the screen stays and reloads',
      (tester) async {
    stubPeople();
    when(() => crm.lead(501)).thenAnswer((_) async => _lead(ownerId: 'other'));
    await pump(tester);
    await tester.tap(find.text('Reassign'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamField, 'Give the lead to'),
        matching: find.byWidgetPredicate((w) => w is DropdownButton)));
    await tester.pumpAndSettle();
    expect(find.text('Owner Name · Caller'), findsNothing);
    expect(find.text('Ravi · Caller'), findsWidgets);
    await tester.tap(find.text('Ravi · Caller').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TeamTextButton, 'Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => crm.reassign(any(), any(), any(),
        idempotencyKey: any(named: 'idempotencyKey')));

    await reassignTo(tester, 'Ravi · Caller', 'Ravi speaks Tamil');
    verify(() => crm.reassign(501, 'u2', 'Ravi speaks Tamil',
        idempotencyKey: any(named: 'idempotencyKey', that: isNotNull)))
        .called(1);
    expect(find.text('Reassign this lead'), findsNothing);
    expect(find.text('The lead is now with Ravi.'), findsOneWidget);
    expect(find.byType(CrmLeadScreen), findsOneWidget);
    // Once on opening, once after the move.
    verify(() => crm.lead(501)).called(2);
  });

  testWidgets(
      'a caller reassigns their own lead and leaves it; the screen they '
      'came from is told', (tester) async {
    stubPeople();
    await registerCrmUser(userId: 'me-1');
    when(() => crm.lead(501)).thenAnswer((_) async => _lead(ownerId: 'me-1'));
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bool? answer;
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              answer = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                      builder: (_) => const CrmLeadScreen(leadId: 501)));
            },
            child: const Text('Open the lead'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open the lead'));
    await tester.pumpAndSettle();

    await reassignTo(tester, 'Ravi · Caller', 'Ravi speaks Tamil');
    verify(() => crm.reassign(501, 'u2', 'Ravi speaks Tamil',
        idempotencyKey: any(named: 'idempotencyKey'))).called(1);
    expect(find.byType(CrmLeadScreen), findsNothing);
    expect(answer, isTrue);
    expect(find.text('The lead is now with Ravi.'), findsOneWidget);
  });

  testWidgets('a refused reassign keeps the dialog open and says why',
      (tester) async {
    stubPeople();
    when(() => crm.reassign(501, any(), any(),
            idempotencyKey: any(named: 'idempotencyKey')))
        .thenThrow(const UnknownFailure('This lead is outside your scope.'));
    await pump(tester);
    await reassignTo(tester, 'Ravi · Caller', 'Ravi speaks Tamil');
    expect(find.text('Reassign this lead'), findsOneWidget);
    expect(find.text('This lead is outside your scope.'), findsOneWidget);
    expect(find.textContaining('The lead is now with'), findsNothing);
  });

  testWidgets('the remark copies, then saves through PATCH', (tester) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await pump(tester);
    expect(find.text('“Wants the evening batch.”'), findsOneWidget);

    await tester.tap(find.byTooltip('Copy remark'));
    await tester.pumpAndSettle();
    expect(find.text('Remark copied.'), findsOneWidget);
    expect(
        calls.where((call) =>
            call.method == 'Clipboard.setData' &&
            (call.arguments as Map)['text'] == 'Wants the evening batch.'),
        hasLength(1));

    when(() => crm.updateLead(501,
            remark: 'Call back at 6.',
            idempotencyKey: any(named: 'idempotencyKey')))
        .thenAnswer((_) async => _lead(remark: 'Call back at 6.'));
    await tester.tap(find.byTooltip('Edit remark'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Call back at 6.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    verify(() => crm.updateLead(501,
        remark: 'Call back at 6.',
        idempotencyKey: any(named: 'idempotencyKey'))).called(1);
    expect(find.text('Remark updated.'), findsOneWidget);
    expect(find.text('“Call back at 6.”'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets(
        '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with the keyboard up',
        (tester) async {
      await pump(tester,
          dark: dark, size: const Size(320, 568), text: 3, keyboard: 300);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 50; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -150),
            warnIfMissed: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(find.text('Lead created'), findsOneWidget);
    });
  }
}
