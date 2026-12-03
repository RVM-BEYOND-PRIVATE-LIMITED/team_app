// team_app #156, build plan step 29 (second group): the HR document desk and
// an employee's personal details as template passes.
//
// - hr_documents: "Pick an employee" line, three documents (Aadhaar pending,
//   PAN verified, an old one rejected), Open / Verify / Reject / Delete,
//   "Refresh" and "Choose employee";
// - employee_personal: the employee row, the labels above the boxes, the
//   seeded values, "Save", the note.
//
// 320 wide, light and dark. [brackets] stand for data, as in the kit.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/bloc/employee_personal_bloc.dart';
import 'package:rvm_team_app/features/hr/employee_personal_screen.dart';
import 'package:rvm_team_app/features/hr/hr_documents_screen.dart';
import 'package:rvm_team_app/injection.dart';

import 'screen_golden.dart';

class _MockEss extends Mock implements EssRepository {}

const _person = OrgCard(
  id: 'e1',
  fullName: '[Employee name]',
  employeeCode: 'RVM-0217',
  noticePeriod: false,
);

const _employee = EmployeeCard(
    id: 'e1', fullName: '[Employee name]', employeeCode: 'RVM-0217');

const _personal = PersonalDetails(
  dateOfBirth: '1994-01-02',
  bloodGroup: 'B+',
  addressLine1: '[Address line 1]',
  addressLine2: '[Address line 2]',
  city: '[City]',
  state: '[State]',
  pincode: '121001',
  emergencyName: '[Contact name]',
  emergencyRelation: '[Relationship]',
  emergencyPhone: '9876543210',
);

const _types = [
  DocumentType(
      slug: 'aadhaar', name: '[Aadhaar]', isMandatory: true, essOnly: false),
  DocumentType(slug: 'pan', name: '[PAN]', isMandatory: true, essOnly: false),
];

const _page = DocumentPage(
  types: _types,
  documents: [
    EssDocument(
        id: 'd1',
        docType: 'aadhaar',
        fileName: '[aadhaar.pdf]',
        status: 'pending'),
    EssDocument(
        id: 'd2', docType: 'pan', fileName: '[pan.pdf]', status: 'verified'),
    EssDocument(
        id: 'd3',
        docType: 'aadhaar',
        fileName: '[old.jpg]',
        status: 'rejected',
        rejectionReason: '[The reason the HR typed.]'),
  ],
);

void main() {
  setUp(() {
    final repo = _MockEss();
    when(() => repo.directory(
            query: any(named: 'query'),
            branchId: any(named: 'branchId'),
            departmentId: any(named: 'departmentId')))
        .thenAnswer((_) async =>
            const DirectoryPage(people: [_person], truncated: false));
    when(() => repo.hrEmployeeDocuments(any())).thenAnswer((_) async => _page);
    when(() => repo.employeePersonal(any())).thenAnswer(
        (_) async => (employee: _employee, personal: _personal));
    getIt.registerSingleton<EssRepository>(repo);
    getIt.registerFactoryParam<EmployeePersonalBloc, String, void>(
        (employeeId, _) => EmployeePersonalBloc(repo, employeeId));
  });
  tearDown(() => getIt.reset());

  for (final dark in [false, true]) {
    testWidgets('hr_documents ${dark ? 'dark' : 'light'}', (tester) async {
      await expectScreenGolden(tester, 'hr_documents',
          size: const Size(320, 1300),
          screen: const HrDocumentsScreen(),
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

    testWidgets('employee_personal ${dark ? 'dark' : 'light'}',
        (tester) async {
      await expectScreenGolden(tester, 'employee_personal',
          size: const Size(320, 1300),
          screen: const EmployeePersonalScreen(
              employeeId: 'e1', employeeName: '[Employee name]'),
          dark: dark);
    });
  }
}
