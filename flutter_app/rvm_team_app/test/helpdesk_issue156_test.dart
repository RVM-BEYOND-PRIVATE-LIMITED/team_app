// team_app #156, build plan step 28 (third group): the helpdesk, the team
// queue, the ticket and the raise-ticket sheet as template passes (kits
// team.helpdesk, team.helpdesk_queue, team.ticket; the sheet has no kit
// drawing: "needs design").
//
// What these pin, with the real strings and handlers:
// - Helpdesk: the shell app bar "Helpdesk" with its back arrow (no app-bar
//   actions), then "Raise a ticket and follow its thread", one card of rows
//   with "Refresh" first and the tickets under it (the ref and subject, the
//   category, who has it, "overdue" in crimson, the status as a pill under
//   the words: Open the orange tint, In progress the warning outline), then
//   "Team queue" in its own card (not for an attendance-only sign-in) and
//   "Raise a ticket" as the screen's one fade, pinned under the list; a
//   Refresh row, a pull and a row's return reload; a row opens its ticket,
//   Team queue opens the queue; grey blocks before the answer, the error
//   with Retry, the empty state.
// - The queue: "Tickets your role serves", the tickets as rows in one card
//   (status, who has it, overdue crimson), then "Refresh" in its own card;
//   no fade; the same loading, error and empty states.
// - The ticket: the app bar with the ref, the subject as the h2, the
//   category / status / priority, who has it, the infra register, "Overdue
//   by" in crimson, the description, the actions as pills (Claim the dark
//   one, the rest outline), "Thread" as the h3 over the messages as rows in
//   one card, then the message box and the 48 px tonal Send, and "Assign"
//   as the outline pill at the end; no fade. A comment is sent trimmed and
//   the thread reloads; a status action and Claim send their action; the
//   close dialog (its field lives through its closing fade) sends the
//   reason; the assign dialog (its field, a skeleton while the search runs
//   and the found colleagues as rows) assigns the person; Cancel sends
//   nothing; the error and Retry.
// - The raise-ticket sheet: the labels above the 56 px boxes, the two
//   limits shown only near them, the anonymous row's switch, "Send to the
//   team" as the dark pill; a ticket is raised with the chosen category,
//   trimmed subject and body, "Ticket sent."; a check stops an empty form.
// - Every screen at 320 x 568 at text x3, keyboard up and down, light and
//   dark: nothing overflows while scrolled through.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/app_feedback.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/helpdesk/bloc/helpdesk_bloc.dart';
import 'package:rvm_team_app/features/helpdesk/helpdesk_screen.dart';
import 'package:rvm_team_app/features/helpdesk/queue_screen.dart';
import 'package:rvm_team_app/features/helpdesk/ticket_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEss extends Mock implements EssRepository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

HelpdeskCategory _category(String id, String name,
        {bool ticket = true, String? flow}) =>
    HelpdeskCategory(
      id: id,
      name: name,
      slug: id,
      isTicket: ticket,
      flow: flow,
      confidential: false,
      allowsHold: true,
    );

final _categories = [
  _category('facility', 'Facility'),
  _category('it_lab', 'IT / Lab'),
  _category('hr_leave', 'Leave', ticket: false, flow: 'Leave'),
];

Map<String, dynamic> _ticketJson(
  String id,
  String ref, {
  required String subject,
  required String category,
  String status = 'open',
  bool mine = true,
  int? overdue,
  Map<String, dynamic>? assignee,
  Map<String, dynamic>? infra,
}) =>
    {
      'id': id,
      'ref': ref,
      'category': {'id': category, 'name': category, 'slug': category},
      'subject': subject,
      'body': 'The fan stopped overnight.',
      'status': status,
      'priority': 'high',
      'anonymous': false,
      'mine': mine,
      if (overdue != null) 'overdue_minutes': overdue,
      if (assignee != null) 'assignee': assignee,
      if (infra != null) 'infra': infra,
    };

final _myTickets = [
  HelpdeskTicket.fromJson(_ticketJson('t1', 'HD-0001',
      subject: 'AC not working',
      category: 'Facility',
      overdue: 30,
      assignee: {'id': 'p1', 'full_name': 'Asha Test'},
      infra: {'ticket_no': 42, 'status': 'open'})),
  HelpdeskTicket.fromJson(_ticketJson('t2', 'HD-0002',
      subject: 'Laptop broken', category: 'IT / Lab', status: 'in_progress')),
];

final _detail = HelpdeskTicketDetail.fromJson({
  'ticket': _ticketJson('t1', 'HD-0001',
      subject: 'AC not working',
      category: 'Facility',
      overdue: 30,
      infra: {'ticket_no': 42, 'status': 'open'}),
  'messages': [
    {
      'id': 'm1',
      'kind': 'comment',
      'body': 'Please look at the second floor.',
      'author': {'id': 'p1', 'full_name': 'Asha Test'},
    },
    {'id': 'm2', 'kind': 'event', 'event': 'claimed'},
  ],
});

final _queue = HelpdeskQueue(
  tickets: [
    HelpdeskTicket.fromJson(_ticketJson('q1', 'HD-0100',
        subject: 'Printer jam', category: 'Facility', overdue: 12)),
    HelpdeskTicket.fromJson(_ticketJson('q2', 'HD-0101',
        subject: 'Wi-Fi down', category: 'IT / Lab', status: 'on_hold')),
  ],
  categories: _categories,
);

const _person = OrgCard(
  id: 'p9',
  fullName: 'Bala Test',
  employeeCode: 'RVM/T/9',
  designation: 'Counsellor',
  noticePeriod: false,
);

void main() {
  late _MockEss ess;
  late _MockTeamAuthBloc auth;

  setUp(() async {
    await getIt.reset();
    ess = _MockEss();
    auth = _MockTeamAuthBloc();
    getIt.registerSingleton<EssRepository>(ess);
    getIt.registerFactory<HelpdeskBloc>(() => HelpdeskBloc(ess));
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.admin),
    ));
    when(() => ess.helpdeskCategories()).thenAnswer(
        (_) async => HelpdeskSettings(categories: _categories, reopenDays: 7));
    when(() => ess.myTickets(status: any(named: 'status')))
        .thenAnswer((_) async => _myTickets);
    when(() => ess.helpdeskQueue(
            status: any(named: 'status'), category: any(named: 'category')))
        .thenAnswer((_) async => _queue);
    when(() => ess.ticket(any())).thenAnswer((_) async => _detail);
    when(() => ess.ticketAction(any(), any(),
            data: any(named: 'data')))
        .thenAnswer((_) async => _myTickets.first);
    when(() => ess.addTicketComment(
            id: any(named: 'id'), body: any(named: 'body')))
        .thenAnswer((_) async => const HelpdeskMessage(
            id: 'm3', kind: 'comment', body: 'On it.'));
    when(() => ess.assignTicket(
            id: any(named: 'id'),
            employeeId: any(named: 'employeeId'),
            note: any(named: 'note')))
        .thenAnswer((_) async => _myTickets.first);
    when(() => ess.raiseTicket(
            category: any(named: 'category'),
            subject: any(named: 'subject'),
            body: any(named: 'body'),
            anonymous: any(named: 'anonymous')))
        .thenAnswer((_) async => _myTickets.first);
    when(() => ess.directory(
            query: any(named: 'query'),
            branchId: any(named: 'branchId'),
            departmentId: any(named: 'departmentId')))
        .thenAnswer((_) async =>
            const DirectoryPage(people: [_person], truncated: false));
  });

  tearDown(() => getIt.reset());

  Widget app(Widget screen, {bool dark = false}) =>
      BlocProvider<TeamAuthBloc>.value(
        value: auth,
        child: MaterialApp(
          navigatorKey: rootNavigatorKey,
          theme: dark ? RvmTheme.dark() : RvmTheme.light(),
          home: screen,
        ),
      );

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
    await tester.pumpWidget(app(screen, dark: dark));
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

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  Color? spanColor(WidgetTester tester, Finder rich, String word) {
    final widget = tester.widget<RichText>(rich);
    Color? found;
    widget.text.visitChildren((span) {
      if (span is TextSpan && span.text == word) {
        found = span.style?.color;
        return false;
      }
      return true;
    });
    return found;
  }

  // ── helpdesk ──────────────────────────────────────────────────────────

  group('Helpdesk', () {
    testWidgets('the kit order; no app-bar actions, one fade', (tester) async {
      await pump(tester, const HelpdeskScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Helpdesk'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('Raise a ticket and follow its thread'), findsOneWidget);
      final fade = find.widgetWithText(TeamFadeButton, 'Raise a ticket');
      expect(fade, findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      // One card: Refresh first, the two tickets under it.
      expect(find.byType(TeamListCard), findsNWidgets(2));
      expect(find.byType(TeamListRow), findsNWidgets(4));
      expect(find.text('Refresh'), findsOneWidget);
      expect(top(tester, find.text('Refresh')),
          lessThan(top(tester, find.textContaining('HD-0001'))));
      expect(top(tester, find.textContaining('HD-0001')),
          lessThan(top(tester, find.textContaining('HD-0002'))));
      // Then Team queue in its own card, then the fade.
      expect(top(tester, find.textContaining('HD-0002')),
          lessThan(top(tester, find.text('Team queue'))));
      expect(top(tester, find.text('Team queue')), lessThan(top(tester, fade)));
      verify(() => ess.myTickets(status: null)).called(1);
    });

    testWidgets('the status pills: Open orange, In progress warning',
        (tester) async {
      await pump(tester, const HelpdeskScreen());
      expect(
          tester.widget<TeamPill>(find.widgetWithText(TeamPill, 'Open')).tone,
          TeamPillTone.orange);
      expect(
          tester
              .widget<TeamPill>(find.widgetWithText(TeamPill, 'In progress'))
              .tone,
          TeamPillTone.warning);
      expect(find.textContaining('with Asha Test'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: overdue in crimson',
          (tester) async {
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        await pump(tester, const HelpdeskScreen(), dark: dark);
        final overdue =
            find.textContaining('overdue', findRichText: true).first;
        expect(spanColor(tester, overdue, 'overdue'), p.danger);
      });
    }

    testWidgets('a Refresh row and a pull reload', (tester) async {
      await pump(tester, const HelpdeskScreen());
      verify(() => ess.myTickets(status: null)).called(1);
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      verify(() => ess.myTickets(status: null)).called(1);
      await tester.fling(
          find.byType(Scrollable).first, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      verify(() => ess.myTickets(status: null)).called(1);
    });

    testWidgets('a row opens its ticket; Team queue opens the queue',
        (tester) async {
      final router = GoRouter(initialLocation: '/helpdesk', routes: [
        GoRoute(
            path: '/helpdesk', builder: (_, __) => const HelpdeskScreen()),
        GoRoute(
            path: '/helpdesk/queue', builder: (_, __) => const Text('queue')),
        GoRoute(
            path: '/helpdesk/ticket/:id',
            builder: (_, s) => Text('ticket ${s.pathParameters['id']}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(BlocProvider<TeamAuthBloc>.value(
          value: auth,
          child: MaterialApp.router(
              theme: RvmTheme.light(), routerConfig: router)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Team queue'));
      await tester.pumpAndSettle();
      expect(find.text('queue'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('HD-0002'));
      await tester.pumpAndSettle();
      expect(find.text('ticket t2'), findsOneWidget);
    });

    testWidgets('an attendance-only sign-in is not offered the queue',
        (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(
            userId: 'e1', role: AppRole.unknown, attendance: true),
      ));
      await pump(tester, const HelpdeskScreen());
      expect(find.text('Team queue'), findsNothing);
      expect(find.widgetWithText(TeamFadeButton, 'Raise a ticket'),
          findsOneWidget);
    });

    testWidgets('grey blocks before the answer, then the rows', (tester) async {
      await pump(tester, const HelpdeskScreen(), settle: false);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(AppLoading), findsNothing);
      expect(find.textContaining('HD-0001'), findsOneWidget);
    });

    testWidgets('the error with Retry; empty', (tester) async {
      var fail = true;
      when(() => ess.myTickets(status: any(named: 'status')))
          .thenAnswer((_) async {
        if (fail) throw const ServerFailure('The server is down.');
        return const [];
      });
      await pump(tester, const HelpdeskScreen());
      expect(find.text('The server is down.'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Retry'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No tickets yet.\nRaise one and it goes to the right team.'),
          findsOneWidget);
    });
  });

  // ── queue ─────────────────────────────────────────────────────────────

  group('Team queue', () {
    testWidgets('the kit order; Refresh after the rows; no fade',
        (tester) async {
      await pump(tester, const HelpdeskQueueScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Team queue'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.text('Tickets your role serves'), findsOneWidget);
      expect(find.byType(TeamListCard), findsNWidgets(2));
      expect(find.byType(TeamListRow), findsNWidgets(3));
      expect(top(tester, find.textContaining('HD-0100')),
          lessThan(top(tester, find.text('Refresh'))));
      expect(find.textContaining('Printer jam'), findsOneWidget);
      expect(find.textContaining('Wi-Fi down'), findsOneWidget);
    });

    testWidgets('a row opens its ticket', (tester) async {
      final router = GoRouter(initialLocation: '/helpdesk/queue', routes: [
        GoRoute(
            path: '/helpdesk/queue',
            builder: (_, __) => const HelpdeskQueueScreen()),
        GoRoute(
            path: '/helpdesk/ticket/:id',
            builder: (_, s) => Text('ticket ${s.pathParameters['id']}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
          theme: RvmTheme.light(), routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('HD-0101'));
      await tester.pumpAndSettle();
      expect(find.text('ticket q2'), findsOneWidget);
    });

    testWidgets('Refresh and a pull reload', (tester) async {
      await pump(tester, const HelpdeskQueueScreen());
      verify(() => ess.helpdeskQueue(
          status: any(named: 'status'),
          category: any(named: 'category'))).called(1);
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      verify(() => ess.helpdeskQueue(
          status: any(named: 'status'),
          category: any(named: 'category'))).called(1);
      await tester.fling(
          find.byType(Scrollable).first, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      verify(() => ess.helpdeskQueue(
          status: any(named: 'status'),
          category: any(named: 'category'))).called(1);
    });

    testWidgets('a role the queue does not serve: its reason, no throw',
        (tester) async {
      when(() => ess.helpdeskQueue(
              status: any(named: 'status'),
              category: any(named: 'category')))
          .thenAnswer((_) async => const HelpdeskQueue(
                tickets: [],
                categories: [],
                failure: ForbiddenFailure(
                    'Only HR, the CEO and super admins can open this.',
                    'HR_ACCESS_DENIED'),
              ));
      await pump(tester, const HelpdeskQueueScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Only HR, the CEO and super admins can open this.'),
          findsOneWidget);
      expect(find.text('The queue is empty.'), findsNothing);
    });

    testWidgets('grey blocks, the error with Retry, empty', (tester) async {
      await pump(tester, const HelpdeskQueueScreen(), settle: false);
      expect(find.byType(AppLoading), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(AppLoading), findsNothing);

      when(() => ess.helpdeskQueue(
              status: any(named: 'status'),
              category: any(named: 'category')))
          .thenThrow(const ServerFailure('Queue unavailable.'));
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const HelpdeskQueueScreen());
      expect(find.text('Queue unavailable.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      when(() => ess.helpdeskQueue(
              status: any(named: 'status'),
              category: any(named: 'category')))
          .thenAnswer((_) async =>
              const HelpdeskQueue(tickets: [], categories: []));
      await tester.pumpWidget(const SizedBox());
      await pump(tester, const HelpdeskQueueScreen());
      expect(find.text('The queue is empty.'), findsOneWidget);
    });
  });

  // ── ticket ────────────────────────────────────────────────────────────

  group('Ticket', () {
    testWidgets('the kit order; no fade', (tester) async {
      await pump(tester, const TicketScreen(ticketId: 't1'));
      expect(tester.takeException(), isNull);
      expect(find.text('HD-0001'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      final subject =
          tester.widget<TeamFitText>(find.widgetWithText(TeamFitText, 'AC not working'));
      expect(subject.style?.fontSize, RvmType.h2.fontSize);
      expect(find.text('Thread'), findsOneWidget);
      expect(tester.widget<Text>(find.text('Thread')).style?.fontSize,
          RvmType.h3.fontSize);
      expect(find.text('Please look at the second floor.'), findsOneWidget);
      expect(find.text('Ticket claimed'), findsOneWidget);
      // The actions as pills, Claim the dark one.
      expect(find.widgetWithText(TeamDarkButton, 'Claim'), findsOneWidget);
      for (final label in ['In progress', 'Resolved', 'Close']) {
        expect(find.widgetWithText(TeamOutlineButton, label), findsOneWidget,
            reason: label);
      }
      final box = find.byType(TextField);
      final send = find.byTooltip('Send');
      final assign = find.widgetWithText(TeamOutlineButton, 'Assign');
      expect(top(tester, find.text('Thread')), lessThan(top(tester, box)));
      expect(top(tester, box), lessThan(top(tester, send)));
      expect(top(tester, send), lessThan(top(tester, assign)));
      expect(tester.getSize(send).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a comment is sent trimmed and the thread reloads',
        (tester) async {
      await pump(tester, const TicketScreen(ticketId: 't1'));
      await tester.enterText(find.byType(TextField), '  On it now.  ');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      verify(() => ess.addTicketComment(id: 't1', body: 'On it now.')).called(1);
      verify(() => ess.ticket('t1')).called(2);
    });

    testWidgets('a status action sends its action', (tester) async {
      await pump(tester, const TicketScreen(ticketId: 't1'));
      await tester.tap(find.text('In progress'), warnIfMissed: false);
      await tester.pumpAndSettle();
      final data = verify(() => ess.ticketAction('t1', 'status',
              data: captureAny(named: 'data')))
          .captured
          .single as Map<String, dynamic>;
      expect(data, {'status': 'in_progress'});
      verify(() => ess.ticket('t1')).called(2);
    });

    testWidgets('Claim sends the action', (tester) async {
      await pump(tester, const TicketScreen(ticketId: 't1'));
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Claim'));
      await tester.pumpAndSettle();
      verify(() => ess.ticketAction('t1', 'claim', data: null)).called(1);
    });

    testWidgets(
        'Close: the dialog keeps its field through its closing fade; '
        'Cancel sends nothing, Close sends the reason', (tester) async {
      await pump(tester, const TicketScreen(ticketId: 't1'));
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Close'));
      await tester.pumpAndSettle();
      expect(find.text('Close the ticket'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      verifyNever(() => ess.ticketAction(any(), 'close',
          data: any(named: 'data')));

      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Close'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          '  Fixed at the panel  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Close'));
      // The closing fade draws the field: it must still be alive.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      final data = verify(() => ess.ticketAction('t1', 'close',
              data: captureAny(named: 'data')))
          .captured
          .single as Map<String, dynamic>;
      expect(data, {'closing_reason': 'Fixed at the panel'});
    });

    testWidgets(
        'Assign: the field lives through its closing fade; a colleague is '
        'searched and assigned; Cancel sends nothing', (tester) async {
      await pump(tester, const TicketScreen(ticketId: 't1'));
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Assign'));
      await tester.pumpAndSettle();
      expect(find.text('Assign ticket'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      verifyNever(() => ess.assignTicket(
          id: any(named: 'id'),
          employeeId: any(named: 'employeeId'),
          note: any(named: 'note')));

      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Assign'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'Bala');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Bala Test'), findsOneWidget);
      await tester.tap(find.text('Bala Test'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      verify(() => ess.assignTicket(
          id: 't1', employeeId: 'p9', note: null)).called(1);
      verify(() => ess.ticket('t1')).called(2);
    });

    testWidgets('the error with Retry', (tester) async {
      when(() => ess.ticket(any()))
          .thenThrow(const ServerFailure('Ticket not found.'));
      await pump(tester, const TicketScreen(ticketId: 't1'));
      expect(find.text('Ticket not found.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      verify(() => ess.ticket('t1')).called(2);
    });
  });

  // ── raise a ticket ────────────────────────────────────────────────────

  group('Raise a ticket', () {
    Future<void> openSheet(WidgetTester tester) async {
      await pump(tester, const HelpdeskScreen());
      await tester.tap(find.text('Raise a ticket').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TeamSheetHeader, 'Raise a ticket'),
          findsOneWidget);
    }

    Finder field(String label) => find.descendant(
        of: find.widgetWithText(TeamField, label),
        matching: find.byType(TextField));

    testWidgets('the labels above the boxes and the dark Send',
        (tester) async {
      await openSheet(tester);
      for (final label in ['Category', 'Subject', 'What happened?']) {
        expect(find.widgetWithText(TeamField, label), findsOneWidget,
            reason: label);
      }
      expect(find.widgetWithText(TeamDarkButton, 'Send to the team'),
          findsOneWidget);
      expect(find.text('Raise anonymously'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);
    });

    testWidgets('a ticket is raised with the chosen category and trimmed text',
        (tester) async {
      await openSheet(tester);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Facility').last);
      await tester.pumpAndSettle();
      await tester.enterText(field('Subject'), '  Broken fan  ');
      await tester.enterText(field('What happened?'), '  It stopped.  ');
      await tester.tap(find.text('Raise anonymously'));
      await tester.pump();
      await tester.tap(find.text('Send to the team'), warnIfMissed: false);
      await tester.pumpAndSettle();
      verify(() => ess.raiseTicket(
          category: 'facility',
          subject: 'Broken fan',
          body: 'It stopped.',
          anonymous: true)).called(1);
      expect(find.text('Ticket sent.'), findsOneWidget);
      verify(() => ess.myTickets(status: any(named: 'status'))).called(2);
    });

    testWidgets('an empty form is stopped with a message', (tester) async {
      await openSheet(tester);
      await tester.tap(find.text('Send to the team'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('Choose a category.'), findsOneWidget);
      verifyNever(() => ess.raiseTicket(
          category: any(named: 'category'),
          subject: any(named: 'subject'),
          body: any(named: 'body'),
          anonymous: any(named: 'anonymous')));
      // Let the toast's timer run out so the tree is clean when it goes.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });
  });

  // ── responsive ────────────────────────────────────────────────────────

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    for (final (screen, title) in [
      (const HelpdeskScreen(), 'helpdesk'),
      (const HelpdeskQueueScreen(), 'queue'),
      (const TicketScreen(ticketId: 't1'), 'ticket'),
    ]) {
      testWidgets('$title $name at 320 x 568, text x3: no overflow',
          (tester) async {
        await pump(tester, screen,
            dark: dark, size: const Size(320, 568), text: 3);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester);
      });
    }

    testWidgets('the raise sheet $name at x3 with the keyboard up',
        (tester) async {
      await pump(tester, const HelpdeskScreen(),
          dark: dark,
          size: const Size(320, 568),
          text: 3,
          keyboard: 260);
      await tester.tap(find.text('Raise a ticket').last, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TeamSheetHeader, 'Raise a ticket'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }
}
