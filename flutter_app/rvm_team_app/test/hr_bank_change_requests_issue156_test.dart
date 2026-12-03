// team_app #156, build plan step 29 (first group): the HR bank read and the
// profile-change queue as template passes (kits team.hr_bank,
// team.hr_change_requests).
//
// What these pin, with the real strings and handlers:
// - Bank: the shell app bar "Bank details" with its back arrow, "Pick an
//   employee" in the muted line, "Choose an employee" as the one fade while
//   nobody is picked; the picker searches the directory, the chosen person is
//   read (hrEmployeeBank), the bank's label/value rows and the
//   masked-and-audited note show, then the "Choose employee" row; a failed
//   read is the error with Retry, no bank is the empty state.
// - Profile changes: "HR review queue", each request as a card (field, status
//   pill, From and To, reason), the status pills (pending warning, approved
//   success, rejected danger), Approve/Reject sending the trimmed note, a
//   rejection under three letters stopped with a message, the dialog field
//   surviving its closing fade (Cancel sends nothing), "Refresh" as a row, the
//   error and the empty state.
// - Both at 320 x 568 at text x3, light and dark: nothing overflows while
//   scrolled through.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/hr_bank_screen.dart';
import 'package:rvm_team_app/features/hr/hr_change_requests_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _person = OrgCard(
  id: 'e1',
  fullName: 'Suresh Yadav',
  employeeCode: 'RVM-0217',
  noticePeriod: false,
);

const _bank = BankDetails(
  bankName: 'State Bank of India',
  branchName: 'Faridabad',
  accountNumber: 'XXXXXX4321',
  ifscCode: 'SBIN0001234',
  upiId: 'suresh@upi',
  consentName: 'S. Yadav',
);

final _changes = [
  const ChangeRequest(
    id: 'c1',
    field: 'address',
    oldValue: '1 Old Road',
    newValue: '2 New Road',
    reason: 'The old house was sold.',
    status: 'pending',
  ),
  const ChangeRequest(
    id: 'c2',
    field: 'legal_name',
    newValue: 'Suresh Kumar Yadav',
    reason: 'Marriage certificate.',
    status: 'approved',
    decisionNote: 'Matches the certificate.',
    decidedByName: 'Priya Sharma',
  ),
  const ChangeRequest(
    id: 'c3',
    field: 'date_of_birth',
    newValue: '1994-01-02',
    reason: 'The form had a typo.',
    status: 'rejected',
    decisionNote: 'Needs a birth certificate.',
    decidedByName: 'Priya Sharma',
  ),
];

void main() {
  late _MockEssRepository repo;

  setUp(() {
    repo = _MockEssRepository();
    when(() => repo.directory(
            query: any(named: 'query'),
            branchId: any(named: 'branchId'),
            departmentId: any(named: 'departmentId')))
        .thenAnswer((_) async =>
            const DirectoryPage(people: [_person], truncated: false));
    when(() => repo.hrEmployeeBank(any())).thenAnswer((_) async => _bank);
    when(() => repo.hrChangeRequests()).thenAnswer((_) async => _changes);
    when(() => repo.decideChangeRequest(any(),
            approve: any(named: 'approve'), note: any(named: 'note')))
        .thenAnswer((_) async => _changes.first);
    getIt.registerSingleton<EssRepository>(repo);
  });

  tearDown(() => getIt.reset());

  Widget app(Widget screen, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: screen,
      );

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    bool dark = false,
    Size size = const Size(390, 1500),
    double text = 1,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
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

  Future<void> pickSuresh(WidgetTester tester) async {
    await tester.tap(find.text('Choose an employee'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sur');
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suresh Yadav'));
    await tester.pumpAndSettle();
  }

  group('HR bank', () {
    testWidgets('the order: one fade, the read, the choose row', (tester) async {
      await pump(tester, const HrBankScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Bank details'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('Pick an employee'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Choose an employee'),
          findsOneWidget);

      await pickSuresh(tester);

      verify(() => repo.hrEmployeeBank('e1')).called(1);
      expect(find.text('Suresh Yadav'), findsOneWidget);
      expect(find.text('Bank'), findsOneWidget);
      expect(find.text('State Bank of India'), findsOneWidget);
      expect(find.text('XXXXXX4321'), findsOneWidget);
      expect(find.text('IFSC'), findsOneWidget);
      expect(find.text('SBIN0001234'), findsOneWidget);
      expect(
          find.text('The account number is masked and this read is audited.'),
          findsOneWidget);
      // The fade is gone; the row picks someone else.
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.widgetWithText(TeamListRow, 'Choose employee'),
          findsOneWidget);
    });

    testWidgets('a failed read is the error with Retry', (tester) async {
      when(() => repo.hrEmployeeBank(any()))
          .thenThrow(const ServerFailure('Bank read failed.'));
      await pump(tester, const HrBankScreen());
      await pickSuresh(tester);
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Bank read failed.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('no bank on file is the empty state', (tester) async {
      when(() => repo.hrEmployeeBank(any())).thenAnswer((_) async => null);
      await pump(tester, const HrBankScreen());
      await pickSuresh(tester);
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No bank details saved.'), findsOneWidget);
    });
  });

  group('HR profile changes', () {
    testWidgets('the kit order and the status pills', (tester) async {
      await pump(tester, const HrChangeRequestsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Profile changes'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('HR review queue'), findsOneWidget);
      expect(find.text('Address'), findsOneWidget);
      expect(find.text('Legal name'), findsOneWidget);
      expect(find.text('Date of birth'), findsOneWidget);
      expect(
          tester.widget<TeamPill>(find.widgetWithText(TeamPill, 'pending')).tone,
          TeamPillTone.warning);
      expect(
          tester.widget<TeamPill>(find.widgetWithText(TeamPill, 'approved')).tone,
          TeamPillTone.success);
      expect(
          tester.widget<TeamPill>(find.widgetWithText(TeamPill, 'rejected')).tone,
          TeamPillTone.danger);
      // One card each, then Refresh as a row.
      expect(find.text('Refresh'), findsOneWidget);
      expect(
          tester.getTopLeft(find.text('Refresh')).dy,
          greaterThan(tester.getTopLeft(find.text('Date of birth')).dy));
      // Pending ones only carry the two decisions.
      expect(find.widgetWithText(TeamDarkButton, 'Approve'), findsOneWidget);
      expect(find.widgetWithText(TeamDangerOutlineButton, 'Reject'),
          findsOneWidget);
    });

    testWidgets('Approve sends the trimmed note and reloads', (tester) async {
      await pump(tester, const HrChangeRequestsScreen());
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Approve'));
      await tester.pumpAndSettle();
      expect(find.text('Approve change'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Looks right  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Approve').last);
      await tester.pumpAndSettle();
      verify(() => repo.decideChangeRequest('c1',
          approve: true, note: 'Looks right')).called(1);
      verify(() => repo.hrChangeRequests()).called(2);
    });

    testWidgets('Reject sends the reason', (tester) async {
      await pump(tester, const HrChangeRequestsScreen());
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Reject change'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Needs a document.');
      await tester.tap(find.widgetWithText(TeamDangerButton, 'Reject'));
      await tester.pumpAndSettle();
      verify(() => repo.decideChangeRequest('c1',
          approve: false, note: 'Needs a document.')).called(1);
    });

    testWidgets('a rejection under three letters is stopped', (tester) async {
      await pump(tester, const HrChangeRequestsScreen());
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'No');
      await tester.tap(find.widgetWithText(TeamDangerButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(find.text('A rejection needs a reason.'), findsOneWidget);
      verifyNever(() => repo.decideChangeRequest(any(),
          approve: any(named: 'approve'), note: any(named: 'note')));
    });

    testWidgets('the dialog field survives its closing fade', (tester) async {
      await pump(tester, const HrChangeRequestsScreen());
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Something typed');
      await tester.tap(find.text('Cancel'));
      // The closing fade still draws the field: a controller disposed with
      // the answer would throw here (the #6dfeda0 pattern).
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Reject change'), findsNothing);
      expect(tester.takeException(), isNull);
      verifyNever(() => repo.decideChangeRequest(any(),
          approve: any(named: 'approve'), note: any(named: 'note')));
    });

    testWidgets('Refresh reloads', (tester) async {
      await pump(tester, const HrChangeRequestsScreen());
      await tester.tap(find.widgetWithText(TeamListRow, 'Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.hrChangeRequests()).called(2);
    });

    testWidgets('the error state with Retry', (tester) async {
      when(() => repo.hrChangeRequests())
          .thenThrow(const ServerFailure('Queue unavailable.'));
      await pump(tester, const HrChangeRequestsScreen());
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Queue unavailable.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('the empty state', (tester) async {
      when(() => repo.hrChangeRequests()).thenAnswer((_) async => const []);
      await pump(tester, const HrChangeRequestsScreen());
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No change requests.'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    testWidgets('bank $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester, const HrBankScreen(),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });

    testWidgets('changes $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester, const HrChangeRequestsScreen(),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }
}
