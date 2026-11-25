// team_app #156, build plan step 29 (second group): the HR document desk and
// an employee's personal details as template passes (kits
// team.hr_documents, team.employee_personal).
//
// What these pin, with the real strings and handlers:
// - Documents desk: the shell app bar "Documents desk" with its back arrow,
//   "Pick an employee" in the muted line, "Choose an employee" as the one fade
//   while nobody is picked; the picker reads the directory, the chosen person's
//   documents load (hrEmployeeDocuments), each document is a card (type as the
//   h3, status pill, file name, rejection reason) with Open, Verify (pending
//   only), Reject (pending only) and Delete; Verify and Reject call their
//   handlers and reload; the reject dialog owns its field (Cancel sends
//   nothing); "Refresh" and "Choose employee" are rows; the error and empty
//   states.
// - Employee personal: the app bar with the employee's name, the employee as a
//   row, the labels above the fields, the seeded values, one Save fade that
//   sends the trimmed patch, the pincode check stopping a short one, the error
//   state.
// - Both at 320 x 568 at text x3, light and dark: nothing overflows.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/hr/bloc/employee_personal_bloc.dart';
import 'package:rvm_team_app/features/hr/employee_personal_screen.dart';
import 'package:rvm_team_app/features/hr/hr_documents_screen.dart';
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

const _employee = EmployeeCard(
    id: 'e1', fullName: 'Suresh Yadav', employeeCode: 'RVM-0217');

const _personal = PersonalDetails(
  dateOfBirth: '1994-01-02',
  bloodGroup: 'B+',
  addressLine1: '12 Old Road',
  city: 'Faridabad',
  state: 'Haryana',
  pincode: '121001',
  emergencyName: 'Asha Yadav',
  emergencyRelation: 'Sister',
  emergencyPhone: '9876543210',
);

const _types = [
  DocumentType(
      slug: 'aadhaar',
      name: 'Aadhaar',
      isMandatory: true,
      essOnly: false),
  DocumentType(slug: 'pan', name: 'PAN', isMandatory: true, essOnly: false),
];

const _page = DocumentPage(
  types: _types,
  documents: [
    EssDocument(
        id: 'd1',
        docType: 'aadhaar',
        fileName: 'aadhaar.pdf',
        status: 'pending'),
    EssDocument(
        id: 'd2', docType: 'pan', fileName: 'pan.pdf', status: 'verified'),
    EssDocument(
        id: 'd3',
        docType: 'aadhaar',
        fileName: 'old.jpg',
        status: 'rejected',
        rejectionReason: 'Blurred.'),
  ],
);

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
    when(() => repo.hrEmployeeDocuments(any())).thenAnswer((_) async => _page);
    when(() => repo.verifyDocument(any(), any()))
        .thenAnswer((_) async => _page.documents.first);
    when(() => repo.rejectDocument(any(), any(), any()))
        .thenAnswer((_) async => _page.documents.first);
    when(() => repo.deleteDocument(any(), any())).thenAnswer((_) async {});
    when(() => repo.hrDocumentFileUrl(any(), any()))
        .thenAnswer((_) async => 'https://files.example/signed');
    when(() => repo.employeePersonal(any())).thenAnswer(
        (_) async => (employee: _employee, personal: _personal));
    when(() => repo.updateEmployeePersonal(any(), any())).thenAnswer(
        (_) async => (employee: _employee, personal: _personal));
    getIt.registerSingleton<EssRepository>(repo);
    getIt.registerFactoryParam<EmployeePersonalBloc, String, void>(
        (employeeId, _) => EmployeePersonalBloc(repo, employeeId));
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
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(app(screen, dark: dark));
    await tester.pumpAndSettle();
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

  group('Documents desk', () {
    testWidgets('the order: one fade, the documents, then the rows',
        (tester) async {
      await pump(tester, const HrDocumentsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Documents desk'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.text('Pick an employee'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);

      await pickSuresh(tester);

      verify(() => repo.hrEmployeeDocuments('e1')).called(1);
      expect(find.text('Aadhaar'), findsNWidgets(2));
      expect(find.text('aadhaar.pdf'), findsOneWidget);
      expect(find.text('pan.pdf'), findsOneWidget);
      expect(find.text('Reason: Blurred.'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      // Open on all three; Verify and Reject only on the pending one.
      expect(find.widgetWithText(TeamTextButton, 'Open'), findsNWidgets(3));
      expect(find.widgetWithText(TeamDarkButton, 'Verify'), findsOneWidget);
      expect(find.widgetWithText(TeamDangerOutlineButton, 'Reject'),
          findsOneWidget);
      expect(find.widgetWithText(TeamDangerOutlineButton, 'Delete'),
          findsNWidgets(3));
      // C01: Refresh and Choose employee at the end.
      expect(find.widgetWithText(TeamListRow, 'Refresh'), findsOneWidget);
      expect(find.widgetWithText(TeamListRow, 'Choose employee'),
          findsOneWidget);
      expect(
          tester.getTopLeft(find.text('Refresh')).dy,
          greaterThan(tester.getTopLeft(find.text('pan.pdf')).dy));
    });

    testWidgets('Verify calls the handler and reloads', (tester) async {
      await pump(tester, const HrDocumentsScreen());
      await pickSuresh(tester);
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Verify'));
      await tester.pumpAndSettle();
      verify(() => repo.verifyDocument('e1', 'd1')).called(1);
      verify(() => repo.hrEmployeeDocuments('e1')).called(2);
    });

    testWidgets('Reject sends the trimmed reason', (tester) async {
      await pump(tester, const HrDocumentsScreen());
      await pickSuresh(tester);
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      expect(find.text('Reject document'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Blurred photo  ');
      await tester.tap(find.widgetWithText(TeamDangerButton, 'Reject'));
      await tester.pumpAndSettle();
      verify(() => repo.rejectDocument('e1', 'd1', 'Blurred photo')).called(1);
    });

    testWidgets('the reject field survives its closing fade', (tester) async {
      await pump(tester, const HrDocumentsScreen());
      await pickSuresh(tester);
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Something typed');
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Reject document'), findsNothing);
      expect(tester.takeException(), isNull);
      verifyNever(() => repo.rejectDocument(any(), any(), any()));
    });

    testWidgets('Open copies the secure link and says so', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await pump(tester, const HrDocumentsScreen());
      await pickSuresh(tester);
      await tester.tap(find.widgetWithText(TeamTextButton, 'Open').first);
      await tester.pumpAndSettle();
      verify(() => repo.hrDocumentFileUrl('e1', 'd1')).called(1);
      expect(find.text('Secure link copied (5 minutes).'), findsOneWidget);
    });

    testWidgets('the error state and the empty state', (tester) async {
      when(() => repo.hrEmployeeDocuments(any()))
          .thenThrow(const ServerFailure('Documents unavailable.'));
      await pump(tester, const HrDocumentsScreen());
      await pickSuresh(tester);
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Documents unavailable.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('no documents is the empty state', (tester) async {
      when(() => repo.hrEmployeeDocuments(any()))
          .thenAnswer((_) async => const DocumentPage(types: _types, documents: []));
      await pump(tester, const HrDocumentsScreen());
      await pickSuresh(tester);
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No documents uploaded.'), findsOneWidget);
    });
  });

  group('Employee personal', () {
    testWidgets('the labels above the boxes, the seeded values, one fade',
        (tester) async {
      await pump(tester,
          const EmployeePersonalScreen(employeeId: 'e1', employeeName: 'Suresh Yadav'));
      expect(tester.takeException(), isNull);
      expect(find.text('Suresh Yadav'), findsNWidgets(2));
      expect(find.text('Date of birth'), findsOneWidget);
      expect(find.text('Blood group'), findsOneWidget);
      expect(find.text('Address line 1'), findsOneWidget);
      expect(find.text('Emergency contact'), findsOneWidget);
      expect(find.text('1994-01-02'), findsOneWidget);
      expect(find.text('B+'), findsOneWidget);
      expect(find.text('Faridabad'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'Save'), findsOneWidget);
      expect(
          find.text('HR sets every field. Only blood group and emergency '
              'contact are employee-editable.'),
          findsOneWidget);
      verify(() => repo.employeePersonal('e1')).called(1);
    });

    testWidgets('Save sends the trimmed patch', (tester) async {
      await pump(tester, const EmployeePersonalScreen(employeeId: 'e1'));
      final fields = find.byType(TextField);
      // City is the fourth box (date of birth, blood group is a dropdown,
      // address 1, address 2, city).
      await tester.enterText(fields.at(3), '  Noida  ');
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Save'));
      await tester.pumpAndSettle();
      final patch = verify(() => repo.updateEmployeePersonal('e1', captureAny()))
          .captured
          .single as Map<String, dynamic>;
      expect(patch['city'], 'Noida');
      expect(patch['blood_group'], 'B+');
      expect(patch['pincode'], '121001');
      expect(find.text('Saved.'), findsOneWidget);
    });

    testWidgets('a short pincode is stopped', (tester) async {
      await pump(tester, const EmployeePersonalScreen(employeeId: 'e1'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(5), '123');
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('Pincode is 6 digits.'), findsOneWidget);
      verifyNever(() => repo.updateEmployeePersonal(any(), any()));
    });

    testWidgets('the error state', (tester) async {
      when(() => repo.employeePersonal(any()))
          .thenThrow(const ServerFailure('Could not read the record.'));
      await pump(tester, const EmployeePersonalScreen(employeeId: 'e1'));
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text('Could not read the record.'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';
    testWidgets('documents $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester, const HrDocumentsScreen(),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await pickSuresh(tester);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });

    testWidgets('personal $name at 320 x 568, text x3: no overflow',
        (tester) async {
      await pump(tester,
          const EmployeePersonalScreen(employeeId: 'e1', employeeName: 'Suresh Yadav'),
          dark: dark, size: const Size(320, 568), text: 3);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  }
}
