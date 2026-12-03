// team_app #156, build plan step 28 (first group): the complaints and the
// student desk as template passes.
//
// - complaints: the app bar, the filter chips, two complaints as rows in
//   one card (an overdue reply in crimson, Reopened and Past 48h as pills),
//   "Refresh" as the outline pill;
// - complaint_thread: the category as the h2 with Reopened, the student
//   line, the description, the messages, the reply box, the tonal send
//   button and "Resolve";
// - desk_home: the queues as rows with their counts (one not available
//   yet), "Refresh";
// - link_phone: the waiting request, the search field, "Find admission",
//   the two number fields and "Link this phone" as the one fade (off until
//   an admission is picked);
// - phone_changes: a request as a card with Approve (dark) and Refuse.
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:bloc_test/bloc_test.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/complaints/complaints_screens.dart';
import 'package:rvm_team_app/features/desk/desk_screens.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

Widget _withAuth(Widget app) {
  final auth = _MockTeamAuthBloc();
  when(() => auth.state).thenReturn(const TeamAuthState(
    status: TeamAuthStatus.authenticated,
    identity: StaffIdentity(userId: 'u1', role: AppRole.hoo),
  ));
  return BlocProvider<TeamAuthBloc>.value(value: auth, child: app);
}

ComplaintRow _complaint(String id, String category,
        {bool overdueReply = false,
        bool overdueResolve = false,
        bool reopened = false}) =>
    ComplaintRow.tryParse({
      'id': id,
      'category': category,
      'student_name': '[Student name]',
      'course': '[Course]',
      'batch_name': '[Batch]',
      'status': 'open',
      'reply_due_at': '2026-11-24T04:30:00Z',
      'resolve_due_at': '2026-11-26T04:30:00Z',
      'reply_overdue': overdueReply,
      'resolve_overdue': overdueResolve,
      'reopened': reopened,
    })!;

void main() {
  setUp(() {
    final repo = _MockStage2();
    when(() => repo.complaints(filter: any(named: 'filter')))
        .thenAnswer((_) async => [
              _complaint('1', '[Fees]', overdueReply: true, reopened: true),
              _complaint('2', '[Faculty]', overdueResolve: true),
            ]);
    when(() => repo.complaint(any()))
        .thenAnswer((_) async => ComplaintThread.fromJson({
              'complaint': {
                'id': 'c1',
                'category': '[Category]',
                'student_name': '[Student name]',
                'course': '[Course]',
                'batch_name': '[Batch]',
                'status': 'open',
                'reply_due_at': '2026-11-24T04:30:00Z',
                'resolve_due_at': '2026-11-26T04:30:00Z',
                'reopened': true,
              },
              'description': '[Description]',
              'messages': [
                {
                  'id': 'm1',
                  'author': 'student',
                  'body': '[Message]',
                  'created_at': '2026-11-24T04:30:00Z',
                },
              ],
            })!);
    when(() => repo.deskCounts()).thenAnswer((_) async => const [
          DeskQueue(key: 'number_not_linked', count: 4, available: true),
          DeskQueue(key: 'phone_changes', count: 2, available: true),
          DeskQueue(key: 'complaints_open', count: 9, available: false),
        ]);
    when(() => repo.linkRequests()).thenAnswer((_) async => [
          LinkRequest.tryParse({
            'id': 'r1',
            'student_name': '[Student name]',
            'admission_number': '[Admission number]',
            'phone_masked': '98XXXXXX01',
          })!,
        ]);
    when(() => repo.phoneChanges()).thenAnswer((_) async => [
          PhoneChangeRequest.tryParse({
            'id': 'p1',
            'student_name': '[Student name]',
            'old_phone_masked': '98XXXXXX01',
            'new_phone_masked': '97XXXXXX02',
          })!,
        ]);
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });
  tearDown(() => getIt.reset());

  final screens = <String, Widget Function()>{
    'complaints': () => const ComplaintsScreen(),
    'complaint_thread': () => const ComplaintThreadScreen(id: 'c1'),
    'desk_home': () => const DeskHomeScreen(),
    'link_phone': () => const LinkPhoneScreen(),
    'phone_changes': () => const PhoneChangesScreen(),
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final dark in [false, true]) {
      testWidgets('$name ${dark ? 'dark' : 'light'}', (tester) async {
        await expectScreenGolden(tester, name,
            size: const Size(320, 760),
            screen: screen(),
            dark: dark,
            wrap: _withAuth);
      });
    }
  }
}
