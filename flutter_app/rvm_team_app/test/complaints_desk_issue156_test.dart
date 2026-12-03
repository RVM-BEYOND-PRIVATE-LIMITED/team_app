// Pack 04: complaints, the complaint thread and the student desk screens.
//
// These pin the phone drawings' order and labels: the complaint filter chips
// with counts, the age pill, the thread's resolve action and reply, the desk
// queue rows (fee plans locked for an Admin Manager), the link-phone states,
// the ID-checked approve gate, the refusal sheets and the fee-plan lock.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_ui/core_ui.dart';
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
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

ComplaintRow _complaint(String id, String category,
        {bool overdueReply = false,
        bool overdueResolve = false,
        bool reopened = false,
        String status = 'open'}) =>
    ComplaintRow.tryParse({
      'id': id,
      'category': category,
      'student_name': 'Student $id',
      'course': 'Course',
      'batch_name': 'Batch',
      'status': status,
      'created_at': '2026-11-30T04:00:00Z',
      'reply_due_at': '2026-11-30T10:00:00Z',
      'resolve_due_at': '2026-12-02T10:00:00Z',
      'reply_overdue': overdueReply,
      'resolve_overdue': overdueResolve,
      'reopened': reopened,
    })!;

final _thread = ComplaintThread.fromJson({
  'complaint': {
    'id': 'c1',
    'category': 'Fees',
    'student_name': 'Student One',
    'course': 'Course',
    'batch_name': 'Batch',
    'status': 'open',
    'created_at': '2026-11-30T04:00:00Z',
    'reply_due_at': '2026-11-30T10:00:00Z',
    'resolve_due_at': '2026-12-02T10:00:00Z',
    'overdue_resolve': true,
    'reopened': true,
  },
  'description': 'The receipt was not sent.',
  'messages': [
    {'id': 'm1', 'author': 'student', 'body': 'Please help.'},
    {'id': 'm2', 'author': 'Ritika', 'body': 'Looking into it.'},
  ],
})!;

const _queues = [
  DeskQueue(key: 'number_not_linked', count: 4, available: true),
  DeskQueue(key: 'phone_changes', count: 2, available: true),
  DeskQueue(key: 'view_requests', count: 1, available: true),
  DeskQueue(key: 'fee_plan_pending', count: 3, available: true),
  DeskQueue(key: 'complaints_open', count: 9, available: false),
];

final _phoneChange = PhoneChangeRequest.tryParse({
  'id': 'p1',
  'student_name': 'Student Phone',
  'old_phone_masked': '98XXXXXX01',
  'new_phone_masked': '97XXXXXX02',
})!;

final _viewRequest = ViewRequest.tryParse({
  'id': 'v1',
  'student_name': 'Student View',
  'video_title': 'Lesson 4',
  'views_used': 3,
})!;

final _candidate = LinkCandidate.tryParse({
  'student_id': 's9',
  'student_name': 'Student Link',
  'admission_number': 'ADM-9',
  'course': 'Course',
  'batch_name': 'Batch',
})!;

void main() {
  late _MockStage2 repo;
  late _MockTeamAuthBloc auth;

  setUp(() {
    repo = _MockStage2();
    auth = _MockTeamAuthBloc();
    when(() => auth.state).thenReturn(const TeamAuthState(
      status: TeamAuthStatus.authenticated,
      identity: StaffIdentity(userId: 'u1', role: AppRole.hoo),
    ));
    when(() => repo.complaints(filter: any(named: 'filter')))
        .thenAnswer((_) async => [
              _complaint('1', 'Lab', overdueReply: true),
              _complaint('2', 'Hostel', overdueResolve: true),
              _complaint('3', 'Fees', reopened: true),
              _complaint('4', 'Classroom', status: 'resolved'),
            ]);
    when(() => repo.complaint(any())).thenAnswer((_) async => _thread);
    when(() => repo.replyComplaint(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.setComplaintStatus(any(),
        status: any(named: 'status'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.deskCounts()).thenAnswer((_) async => _queues);
    when(() => repo.linkRequests()).thenAnswer((_) async => [
          LinkRequest.tryParse({
            'id': 'r1',
            'student_name': 'Student Waiting',
            'admission_number': 'ADM-1',
          })!,
        ]);
    when(() => repo.linkCandidates(any()))
        .thenAnswer((_) async => [_candidate]);
    when(() => repo.linkStudent(
        admissionId: any(named: 'admissionId'),
        phone: any(named: 'phone'),
        reason: any(named: 'reason'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.phoneChanges()).thenAnswer((_) async => [_phoneChange]);
    when(() => repo.decidePhoneChange(any(),
        approve: any(named: 'approve'),
        reason: any(named: 'reason'),
        note: any(named: 'note'),
        idChecked: any(named: 'idChecked'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.viewRequests()).thenAnswer((_) async => [_viewRequest]);
    when(() => repo.decideViewRequest(any(),
        grant: any(named: 'grant'),
        note: any(named: 'note'),
        reason: any(named: 'reason'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.feePlans()).thenAnswer((_) async => [
          FeePlanPending.tryParse({
            'admission_id': 'a7',
            'admission_number': 'ADM-7',
            'student_name': 'Student Plan',
            'admission_channel': 'app',
          })!,
        ]);
    when(() => repo.setFeePlan(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });

  tearDown(() => getIt.reset());

  Widget withAuth(Widget app) =>
      BlocProvider<TeamAuthBloc>.value(value: auth, child: app);

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool auth = true,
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
    final app = MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    );
    await tester.pumpWidget(auth ? withAuth(app) : app);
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

  group('Complaints', () {
    testWidgets('the filter chips carry their counts; a row shows its age',
        (tester) async {
      await pump(tester, const ComplaintsScreen());
      expect(find.text('Open 3'), findsOneWidget);
      expect(find.text('Past 48h 1'), findsOneWidget);
      expect(find.text('Reopened 1'), findsOneWidget);
      expect(find.text('Resolved 1'), findsOneWidget);
      expect(find.text('Lab'), findsOneWidget);
      expect(find.text('No reply'), findsOneWidget);
      expect(find.text('Past 48h'), findsWidgets);
      await tester.tap(find.text('Resolved 1'));
      await tester.pumpAndSettle();
      expect(find.text('Classroom'), findsOneWidget);
      expect(find.text('Lab'), findsNothing);
    });

    testWidgets('a row opens its thread', (tester) async {
      await pump(tester, const ComplaintsScreen());
      await tester.tap(find.text('Lab'));
      await tester.pumpAndSettle();
      expect(find.text('Complaint'), findsOneWidget);
      expect(find.text('The receipt was not sent.'), findsOneWidget);
    });
  });

  group('Complaint thread', () {
    testWidgets('the message bubbles, the reply and the resolve action',
        (tester) async {
      await pump(tester, const ComplaintThreadScreen(id: 'c1'));
      expect(find.text('Please help.'), findsOneWidget);
      expect(find.text('Looking into it.'), findsOneWidget);
      expect(find.byTooltip('Resolve'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  We will fix it  ');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      verify(() => repo.replyComplaint('c1', 'We will fix it',
          key: any(named: 'key'))).called(1);
    });

    testWidgets('Resolve asks for one line and sends it', (tester) async {
      await pump(tester, const ComplaintThreadScreen(id: 'c1'));
      await tester.tap(find.byTooltip('Resolve'));
      await tester.pumpAndSettle();
      expect(find.text('What was done?'), findsOneWidget);
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'Receipt sent');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Resolve').last);
      await tester.pumpAndSettle();
      verify(() => repo.setComplaintStatus('c1',
          status: 'resolved',
          note: 'Receipt sent',
          key: any(named: 'key'))).called(1);
    });
  });

  group('Student desk', () {
    testWidgets('the Head of Operations sees fee plans first', (tester) async {
      await pump(tester, const DeskHomeScreen());
      expect(find.text('Fee plans to enter'), findsOneWidget);
      expect(find.text('Link a phone number'), findsOneWidget);
      expect(find.text('Phone changes'), findsOneWidget);
      expect(find.text('Extra video views'), findsOneWidget);
      expect(find.text('Complaints'), findsOneWidget);
      expect(find.byTooltip('Refresh'), findsOneWidget);
    });

    testWidgets('an Admin Manager sees the fee-plan count locked',
        (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(userId: 'u1', role: AppRole.adminManager),
      ));
      await pump(tester, const DeskHomeScreen());
      expect(
          find.text('The Head of Operations enters the plan'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
    });
  });

  group('Link a phone', () {
    testWidgets('the picked admission, the two numbers and the link',
        (tester) async {
      await pump(tester, const LinkPhoneScreen());
      await tester.enterText(find.byType(TextField).at(0), 'Student Link');
      await tester.tap(find.text('Find admission'));
      await tester.pumpAndSettle();
      expect(find.text('Pick the admission'), findsOneWidget);
      expect(find.text('1 found'), findsOneWidget);
      expect(find.text('Student Link'), findsWidgets);
      await tester.tap(find.text('Student Link').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), '9123450538');
      await tester.enterText(find.byType(TextField).at(2), '9123450538');
      await tester.tap(find.text('Link this phone'));
      await tester.pumpAndSettle();
      verify(() => repo.linkStudent(
          admissionId: 's9',
          phone: '9123450538',
          reason: 'Linked from the Team app',
          key: any(named: 'key'))).called(1);
      expect(find.text("Student Link's phone is linked"), findsOneWidget);
      expect(find.text('Link another'), findsOneWidget);
    });

    testWidgets('the two numbers must match', (tester) async {
      await pump(tester, const LinkPhoneScreen());
      await tester.enterText(find.byType(TextField).at(0), 'Student Link');
      await tester.tap(find.text('Find admission'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student Link').last);
      await tester.enterText(find.byType(TextField).at(1), '9123450538');
      await tester.enterText(find.byType(TextField).at(2), '9123450583');
      await tester.tap(find.text('Link this phone'));
      await tester.pumpAndSettle();
      expect(find.text('The two numbers do not match.'), findsOneWidget);
      verifyNever(() => repo.linkStudent(
          admissionId: any(named: 'admissionId'),
          phone: any(named: 'phone'),
          reason: any(named: 'reason'),
          key: any(named: 'key')));
    });

    testWidgets('not found says what to try', (tester) async {
      when(() => repo.linkCandidates(any())).thenAnswer((_) async => []);
      await pump(tester, const LinkPhoneScreen());
      await tester.enterText(find.byType(TextField).at(0), 'Nobody');
      await tester.tap(find.text('Find admission'));
      await tester.pumpAndSettle();
      expect(find.text('No admission found'), findsOneWidget);
      expect(find.textContaining('admission number from his receipt'),
          findsOneWidget);
    });
  });

  group('Phone changes', () {
    testWidgets('Approve is off until ID is checked', (tester) async {
      await pump(tester, const PhoneChangesScreen());
      expect(find.text('ID checked'), findsOneWidget);
      final approve = find.widgetWithText(TeamDarkButton, 'Approve');
      expect(tester.widget<TeamDarkButton>(approve).onPressed, isNull);
      await tester.tap(find.text('ID checked'));
      await tester.pumpAndSettle();
      await tester.tap(approve);
      await tester.pumpAndSettle();
      verify(() => repo.decidePhoneChange('p1',
          approve: true,
          reason: 'ID checked at the desk',
          idChecked: true,
          key: any(named: 'key'))).called(1);
    });

    testWidgets('Refuse asks for a reason and a note', (tester) async {
      await pump(tester, const PhoneChangesScreen());
      final refuse = find.widgetWithText(TeamOutlineButton, 'Refuse');
      await tester.ensureVisible(refuse);
      await tester.pumpAndSettle();
      await tester.tap(refuse);
      await tester.pumpAndSettle();
      expect(find.text('Why'), findsOneWidget);
      expect(find.text('Did not come with ID'), findsOneWidget);
      await tester.tap(find.text('Did not come with ID'));
      await tester.enterText(
          find.descendant(
              of: find.byType(BottomSheet), matching: find.byType(TextField)),
          'Bring Aadhaar');
      await tester.tap(find.text('Send refusal'));
      await tester.pumpAndSettle();
      verify(() => repo.decidePhoneChange('p1',
          approve: false,
          reason: 'Did not come with ID',
          note: 'Bring Aadhaar',
          key: any(named: 'key'))).called(1);
    });
  });

  group('Extra video views', () {
    testWidgets('Grant one sends and Refuse asks why', (tester) async {
      await pump(tester, const ViewRequestsScreen());
      expect(find.textContaining('Lesson 4'), findsOneWidget);
      await tester.tap(find.text('Grant one'));
      await tester.pumpAndSettle();
      verify(() => repo.decideViewRequest('v1',
          grant: true,
          note: 'Granted from the Team app',
          key: any(named: 'key'))).called(1);

      final refuse = find.widgetWithText(TeamOutlineButton, 'Refuse');
      await tester.ensureVisible(refuse);
      await tester.pumpAndSettle();
      await tester.tap(refuse);
      await tester.pumpAndSettle();
      expect(find.text('Already given extra'), findsOneWidget);
      await tester.tap(find.text('Watched fully'));
      await tester.tap(find.text('Send refusal'));
      await tester.pumpAndSettle();
      verify(() => repo.decideViewRequest('v1',
          grant: false,
          reason: 'Watched fully',
          key: any(named: 'key'))).called(1);
    });
  });

  group('Fee plan', () {
    testWidgets('an Admin Manager sees only the lock', (tester) async {
      when(() => auth.state).thenReturn(const TeamAuthState(
        status: TeamAuthStatus.authenticated,
        identity: StaffIdentity(userId: 'u1', role: AppRole.adminManager),
      ));
      await pump(tester, const FeePlanScreen());
      expect(
          find.text('The Head of Operations enters fee plans'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('the Head of Operations enters the plan', (tester) async {
      await pump(tester, const FeePlanScreen());
      expect(find.text('Student Plan'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), 'a7');
      await tester.enterText(find.byType(TextField).at(1), '30000');
      await tester.pumpAndSettle();
      expect(find.textContaining('Adds up to'), findsOneWidget);
      await tester.tap(find.text('Save plan'));
      await tester.pumpAndSettle();
      verify(() => repo.setFeePlan('a7', any(), key: any(named: 'key')))
          .called(1);
    });
  });

  group('320 x 568 at text x3', () {
    final screens = <String, Widget Function()>{
      'complaints': () => const ComplaintsScreen(),
      'complaint_thread': () => const ComplaintThreadScreen(id: 'c1'),
      'desk_home': () => const DeskHomeScreen(),
      'link_phone': () => const LinkPhoneScreen(),
      'phone_changes': () => const PhoneChangesScreen(),
      'view_requests': () => const ViewRequestsScreen(),
      'fee_plan': () => const FeePlanScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      for (final dark in [false, true]) {
        testWidgets('$name, ${dark ? 'dark' : 'light'}', (tester) async {
          await pump(tester, screen(),
              dark: dark, size: const Size(320, 568), text: 3);
          expect(tester.takeException(), isNull);
          await scrollThrough(tester);
        });
      }
    }
  });
}
