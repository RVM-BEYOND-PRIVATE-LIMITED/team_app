// team_app #156, build plan step 28 (third group): the helpdesk as template
// passes.
//
// - helpdesk: "Raise a ticket and follow its thread", one card with Refresh
//   and two tickets (status pills, overdue in crimson), "Team queue", the
//   pinned "Raise a ticket" fade;
// - queue: "Tickets your role serves", the tickets as rows, "Refresh";
// - ticket: the subject as the h2, the category line, the infra register,
//   the overdue line, the description, the action pills, Thread and the
//   messages, the message box and Send, Assign;
// - raise_ticket_sheet: the sheet open (no kit drawing: "needs design").
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:bloc_test/bloc_test.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/helpdesk/bloc/helpdesk_bloc.dart';
import 'package:rvm_team_app/features/helpdesk/helpdesk_screen.dart';
import 'package:rvm_team_app/features/helpdesk/queue_screen.dart';
import 'package:rvm_team_app/features/helpdesk/ticket_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockEss extends Mock implements EssRepository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

const _categories = [
  HelpdeskCategory(
      id: 'facility',
      name: 'Facility',
      slug: 'facility',
      isTicket: true,
      confidential: false,
      allowsHold: true),
  HelpdeskCategory(
      id: 'it_lab',
      name: 'IT / Lab',
      slug: 'it_lab',
      isTicket: true,
      confidential: false,
      allowsHold: true),
];

Map<String, dynamic> _ticketJson(
  String id,
  String ref, {
  required String subject,
  required String category,
  String status = 'open',
  int? overdue,
  Map<String, dynamic>? assignee,
  Map<String, dynamic>? infra,
}) =>
    {
      'id': id,
      'ref': ref,
      'category': {'id': category, 'name': category, 'slug': category},
      'subject': subject,
      'body': '[The description of what went wrong.]',
      'status': status,
      'priority': '[Priority]',
      'anonymous': false,
      'mine': true,
      if (overdue != null) 'overdue_minutes': overdue,
      if (assignee != null) 'assignee': assignee,
      if (infra != null) 'infra': infra,
    };

final _tickets = [
  HelpdeskTicket.fromJson(_ticketJson('t1', '[HD-0001]',
      subject: '[Subject one]',
      category: '[Category]',
      overdue: 30,
      assignee: {'id': 'p1', 'full_name': '[Assignee name]'},
      infra: {'ticket_no': 42, 'status': 'open'})),
  HelpdeskTicket.fromJson(_ticketJson('t2', '[HD-0002]',
      subject: '[Subject two]', category: '[Category]', status: 'in_progress')),
];

final _detail = HelpdeskTicketDetail.fromJson({
  'ticket': _ticketJson('t1', '[HD-0001]',
      subject: '[Subject one]',
      category: '[Category]',
      overdue: 30,
      infra: {'ticket_no': 42, 'status': 'open'}),
  'messages': [
    {
      'id': 'm1',
      'kind': 'comment',
      'body': '[The words of the first message.]',
      'author': {'id': 'p1', 'full_name': '[Author name]'},
    },
    {'id': 'm2', 'kind': 'event', 'event': 'claimed'},
  ],
});

void main() {
  setUp(() {
    final ess = _MockEss();
    when(() => ess.helpdeskCategories()).thenAnswer(
        (_) async => const HelpdeskSettings(categories: _categories, reopenDays: 7));
    when(() => ess.myTickets(status: any(named: 'status')))
        .thenAnswer((_) async => _tickets);
    when(() => ess.helpdeskQueue(
            status: any(named: 'status'), category: any(named: 'category')))
        .thenAnswer((_) async =>
            HelpdeskQueue(tickets: _tickets, categories: _categories));
    when(() => ess.ticket(any())).thenAnswer((_) async => _detail);
    getIt.registerSingleton<EssRepository>(ess);
    getIt.registerFactory<HelpdeskBloc>(() => HelpdeskBloc(ess));
  });
  tearDown(() => getIt.reset());

  Widget wrap(Widget app) {
    final auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.admin),
    ));
    return BlocProvider<TeamAuthBloc>.value(value: auth, child: app);
  }

  final screens = <String, (Widget Function(), double)>{
    'helpdesk': (() => const HelpdeskScreen(), 820),
    'helpdesk_queue': (() => const HelpdeskQueueScreen(), 640),
    'ticket': (() => const TicketScreen(ticketId: 't1'), 1000),
  };
  for (final MapEntry(key: name, value: (screen, height))
      in screens.entries) {
    for (final dark in [false, true]) {
      testWidgets('$name ${dark ? 'dark' : 'light'}', (tester) async {
        await expectScreenGolden(tester, name,
            size: Size(320, height), screen: screen(), dark: dark, wrap: wrap);
      });
    }
  }

  for (final dark in [false, true]) {
    testWidgets('raise_ticket_sheet ${dark ? 'dark' : 'light'}',
        (tester) async {
      await expectScreenGolden(tester, 'raise_ticket_sheet',
          size: const Size(320, 760),
          screen: const HelpdeskScreen(),
          dark: dark,
          wrap: wrap, before: (tester) async {
        await tester.tap(find.text('Raise a ticket').last, warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      });
    });
  }
}
