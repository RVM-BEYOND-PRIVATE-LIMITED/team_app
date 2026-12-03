// team_app #156, build plan step 29 (first group): the HR bank read and the
// profile-change queue as template passes.
//
// - hr_bank: "Pick an employee", the bank's label/value rows and the
//   masked-and-audited note, "Choose employee";
// - hr_change_requests: "HR review queue", three requests (pending warning,
//   approved, rejected), Approve / Reject, "Refresh".
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/hr_bank_screen.dart';
import 'package:rvm_team_app/features/hr/hr_change_requests_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockEss extends Mock implements EssRepository {}

const _person = OrgCard(
  id: 'e1',
  fullName: '[Employee name]',
  employeeCode: 'RVM-0217',
  noticePeriod: false,
);

const _bank = BankDetails(
  bankName: '[Bank name]',
  branchName: '[Branch]',
  accountNumber: 'XXXXXX4321',
  ifscCode: 'SBIN0001234',
  upiId: '[upi@bank]',
  consentName: '[Consent name]',
);

final _changes = [
  const ChangeRequest(
    id: 'c1',
    field: 'address',
    oldValue: '[Old address]',
    newValue: '[New address]',
    reason: '[Why the change is needed.]',
    status: 'pending',
  ),
  const ChangeRequest(
    id: 'c2',
    field: 'legal_name',
    newValue: '[New name]',
    reason: '[Why the change is needed.]',
    status: 'approved',
    decisionNote: '[The note the HR left.]',
    decidedByName: '[HR name]',
  ),
  const ChangeRequest(
    id: 'c3',
    field: 'date_of_birth',
    newValue: '1994-01-02',
    reason: '[Why the change is needed.]',
    status: 'rejected',
    decisionNote: '[The note the HR left.]',
    decidedByName: '[HR name]',
  ),
];

void main() {
  setUp(() {
    final repo = _MockEss();
    when(() => repo.directory(
            query: any(named: 'query'),
            branchId: any(named: 'branchId'),
            departmentId: any(named: 'departmentId')))
        .thenAnswer((_) async =>
            const DirectoryPage(people: [_person], truncated: false));
    when(() => repo.hrEmployeeBank(any())).thenAnswer((_) async => _bank);
    when(() => repo.hrChangeRequests()).thenAnswer((_) async => _changes);
    getIt.registerSingleton<EssRepository>(repo);
  });
  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    testWidgets('hr_bank ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'hr_bank',
          size: const Size(320, 760),
          screen: const HrBankScreen(),
          dark: dark, before: (tester) async {
        await tester.tap(find.text('Choose an employee'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.enterText(find.byType(TextField), 'Employee');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('[Employee name]'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      });
    });

    testWidgets('hr_change_requests ${dark ? 'dark' : 'light'}',
        (tester) async {
      await expectScreenGolden(tester, 'hr_change_requests',
          size: const Size(320, 1000),
          screen: const HrChangeRequestsScreen(),
          dark: dark);
    });
  }
}
