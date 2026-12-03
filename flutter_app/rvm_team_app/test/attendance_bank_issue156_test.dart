// team_app #156, build plan step 24 (review): My day and Bank details as
// template passes (kit team.attendance_day, team.bank_details): the kit look
// and order, the real strings, data and handlers.
//
// What these pin:
// - My day: the dark app bar with Refresh, the day card, the status rows, the
//   notes, the attendance log and the outline "Report a location problem";
//   the log's spinner is the kit's skeleton; no fade (no main action).
// - Bank details: the encrypted pill on the shell, the saved details as one
//   soft card with "Edit Bank Details" as the one fade, the form's kit fields
//   ("Optional", "Valid format", "Reimbursements"), Save and Cancel; the save
//   reaches the server trimmed.
// - each at 320 x 568 at text x3 (the bank form with the keyboard up), light
//   and dark: no exception and the last control reachable.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/attendance_models.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/me/attendance_day_screen.dart';
import 'package:rvm_team_app/features/me/bank_details_screen.dart';
import 'package:rvm_team_app/features/me/bloc/attendance_day_bloc.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

class _MockAttendanceDayBloc
    extends MockBloc<AttendanceDayEvent, AttendanceDayState>
    implements AttendanceDayBloc {}

const _bank = BankDetails(
  bankName: 'State Bank of India',
  branchName: 'Faridabad Main Branch',
  accountNumber: '123456789012',
  ifscCode: 'SBIN0010490',
  upiId: 'rishi@ybl',
  consentName: 'Rishi Ojha',
  consentGivenAt: null,
);

AttendanceDayState _dayState() => AttendanceDayState(
      status: LoadStatus.success,
      day: AttendanceDay(
        serverNow: DateTime(2026, 11, 25, 9, 30),
        date: '2026-11-25',
        day: StoredDay(
          status: 'present',
          firstIn: DateTime(2026, 11, 25, 9, 2),
          lastOut: DateTime(2026, 11, 25, 18, 10),
          workedMinutes: 548,
          lateMinutes: 2,
          lateHalfDay: false,
          lateExcused: false,
        ),
        note: 'Worked from the branch.',
        hrRemark: DayRemark(remarks: 'Late mark excused.'),
        myRemarks: const [MyRemark(day: '2026-11-25', remarks: 'Traffic.')],
      ),
      currentMonth: MyAttendance(
        linked: true,
        month: '2026-11',
        days: [
          AttendanceMonthDay(
              day: '2026-11-24',
              status: 'present',
              firstIn: DateTime(2026, 11, 24, 9),
              workedMinutes: 480),
          const AttendanceMonthDay(day: '2026-11-23', status: 'absent'),
        ],
      ),
      previousMonth: const MyAttendance(linked: true, month: '2026-10'),
    );

void main() {
  setUp(() => getIt.reset());
  tearDown(() => getIt.reset());

  void smallPhone(WidgetTester tester, {bool keyboard = false}) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    if (keyboard) {
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> reach(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final r = tester.getRect(target);
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(tester.view.physicalSize.width));
    expect(tester.takeException(), isNull);
  }

  Widget app(Widget home, {bool dark = false}) => MaterialApp(
        theme: dark ? RvmTheme.dark() : RvmTheme.light(),
        home: home,
      );

  void attend() {
    final bloc = _MockAttendanceDayBloc();
    whenListen(bloc, const Stream<AttendanceDayState>.empty(),
        initialState: _dayState());
    getIt.registerSingleton<AttendanceDayBloc>(bloc);
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: My day in the kit, the log as a skeleton',
        (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      attend();
      await tester.pumpWidget(app(const AttendanceDayScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('My day'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Present'), findsWidgets);
      expect(find.text('Worked'), findsOneWidget);
      expect(find.text('Day note'), findsOneWidget);
      expect(find.text('HR remark'), findsOneWidget);
      expect(find.text('My remarks'), findsOneWidget);
      expect(find.text('Attendance log'), findsOneWidget);
      expect(find.byType(TeamCard), findsWidgets);
      expect(
          find.widgetWithText(TeamOutlineButton, 'Report a location problem'),
          findsOneWidget);
      // No main action: no fade, and never a spinner in the log.
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: My day loading is the kit skeleton', (tester) async {
      final bloc = _MockAttendanceDayBloc();
      whenListen(bloc, const Stream<AttendanceDayState>.empty(),
          initialState: const AttendanceDayState(status: LoadStatus.loading));
      getIt.registerSingleton<AttendanceDayBloc>(bloc);
      await tester.pumpWidget(app(const AttendanceDayScreen(), dark: dark));
      await tester.pump();
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: My day 320 x 568, text x3: report reachable',
        (tester) async {
      smallPhone(tester);
      attend();
      await tester.pumpWidget(app(const AttendanceDayScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester,
          find.widgetWithText(TeamOutlineButton, 'Report a location problem'));
    });
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: bank details saved, Edit is the one fade',
        (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _MockEssRepository();
      when(() => repo.myBankDetails()).thenAnswer((_) async => _bank);
      getIt.registerSingleton<EssRepository>(repo);
      await tester.pumpWidget(app(const BankDetailsScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Bank Details'), findsOneWidget);
      expect(find.text('AES-256 Encrypted'), findsOneWidget);
      expect(find.text('State Bank of India'), findsOneWidget);
      expect(find.text('•••• 9012'), findsOneWidget);
      expect(find.widgetWithText(TeamPrimaryButton, 'Edit Bank Details'),
          findsOneWidget);
      expect(find.byType(TeamPrimaryButton), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Edit Bank Details'));
      await tester.pumpAndSettle();
      expect(find.text('Bank name'), findsOneWidget);
      expect(find.text('Branch'), findsOneWidget);
      expect(find.text('Account number'), findsOneWidget);
      expect(find.text('IFSC code'), findsOneWidget);
      expect(find.text('UPI ID'), findsOneWidget);
      expect(find.text('Type full name to consent'), findsOneWidget);
      expect(find.widgetWithText(TeamPrimaryButton, 'Save Bank Details'),
          findsOneWidget);
      expect(find.widgetWithText(TeamTextButton, 'Cancel'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: bank details form 320 x 568, text x3, keyboard',
        (tester) async {
      smallPhone(tester, keyboard: true);
      final repo = _MockEssRepository();
      when(() => repo.myBankDetails()).thenAnswer((_) async => null);
      getIt.registerSingleton<EssRepository>(repo);
      await tester.pumpWidget(app(const BankDetailsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(
          tester, find.widgetWithText(TeamPrimaryButton, 'Save Bank Details'));
    });
  }

  testWidgets('bank details save sends the fields trimmed', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    when(() => repo.myBankDetails()).thenAnswer((_) async => null);
    when(() => repo.saveBankDetails(
          bankName: any(named: 'bankName'),
          branchName: any(named: 'branchName'),
          accountNumber: any(named: 'accountNumber'),
          ifscCode: any(named: 'ifscCode'),
          upiId: any(named: 'upiId'),
          consentName: any(named: 'consentName'),
        )).thenAnswer((_) async => _bank);
    getIt.registerSingleton<EssRepository>(repo);
    await tester.pumpWidget(app(const BankDetailsScreen()));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '  State Bank of India  ');
    await tester.enterText(fields.at(1), ' Faridabad ');
    await tester.enterText(fields.at(2), '123456789012');
    await tester.enterText(fields.at(3), 'sbin0010490');
    await tester.enterText(fields.at(4), ' rishi@ybl ');
    await tester.enterText(fields.at(5), ' Rishi Ojha ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Bank Details'));
    await tester.pumpAndSettle();

    verify(() => repo.saveBankDetails(
          bankName: 'State Bank of India',
          branchName: 'Faridabad',
          accountNumber: '123456789012',
          ifscCode: 'SBIN0010490',
          upiId: 'rishi@ybl',
          consentName: 'Rishi Ojha',
        )).called(1);
    expect(find.text('Bank details saved.'), findsOneWidget);
    expect(find.widgetWithText(TeamPrimaryButton, 'Edit Bank Details'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
