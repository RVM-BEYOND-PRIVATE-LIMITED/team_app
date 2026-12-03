// team_app #156, build plan step 24: profile-change and data requests as
// template passes (kit team.change_requests, team.data_requests): the kit look
// and order, the real strings, data and handlers.
//
// What these pin:
// - Profile changes: the dark header with Refresh, "New request" as the one
//   fade, each request as a soft card with its status pill and HR's answer;
//   the dialog creates a request with the fields trimmed, and owns its fields
//   so closing it leaves no disposed-controller error.
// - Data requests: the dark app bar with Refresh, "New request" as the one
//   fade, each request as a card with its status pill and HR's answer; the
//   sheet sends Correct / Delete with the details trimmed and owns its field.
// - each at 320 x 568 at text x3 (the data requests sheet with the keyboard
//   up), light and dark: no exception and the last control reachable.

import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/me/bloc/data_requests_bloc.dart';
import 'package:rvm_team_app/features/me/change_requests_screen.dart';
import 'package:rvm_team_app/features/me/data_requests_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

const _requests = [
  ChangeRequest(
    id: 'c1',
    field: 'address',
    oldValue: '12 Old Road',
    newValue: '14 New Road',
    reason: 'Moved house last month.',
    status: 'pending',
  ),
  ChangeRequest(
    id: 'c2',
    field: 'legal_name',
    newValue: 'Rishi Rao Ojha',
    reason: 'Name corrected at the registrar.',
    status: 'approved',
    decidedByName: 'HR Desk',
    decisionNote: 'Approved, applied in the Scheduler.',
  ),
];

const _dataRequests = [
  EssDataRequest(
    id: 'd1',
    kind: 'correct',
    details: 'My date of birth is one day off.',
    status: 'open',
  ),
  EssDataRequest(
    id: 'd2',
    kind: 'delete',
    details: 'Remove my old phone number.',
    status: 'done',
    resolutionNote: 'Removed from the HR record.',
    resolvedByName: 'HR Desk',
  ),
];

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

  Future<void> reach(WidgetTester tester, Finder target,
      {Finder? scrollable}) async {
    await tester.scrollUntilVisible(target, 200,
        scrollable: scrollable ?? find.byType(Scrollable).first);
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

  void registerChanges(_MockEssRepository repo) {
    when(() => repo.myChangeRequests()).thenAnswer((_) async => _requests);
    getIt.registerSingleton<EssRepository>(repo);
  }

  void registerData(_MockEssRepository repo) {
    when(() => repo.myDataRequests()).thenAnswer((_) async => _dataRequests);
    getIt
      ..registerSingleton<EssRepository>(repo)
      ..registerFactory<DataRequestsBloc>(() => DataRequestsBloc(repo));
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: profile changes in the kit, New request the one fade',
        (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      registerChanges(_MockEssRepository());
      await tester.pumpWidget(app(const ChangeRequestsScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Profile changes'), findsOneWidget);
      expect(find.text('Ask HR to correct your record'), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'New request'),
          findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.text('Address'), findsOneWidget);
      expect(find.text('From: 12 Old Road'), findsOneWidget);
      expect(find.text('To: 14 New Road'), findsOneWidget);
      expect(find.text('pending'), findsOneWidget);
      expect(find.text('approved'), findsOneWidget);
      expect(find.text('HR: Approved, applied in the Scheduler. — HR Desk'),
          findsOneWidget);
      expect(find.byType(TeamCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: profile changes 320 x 568, text x3: last card reachable',
        (tester) async {
      smallPhone(tester);
      registerChanges(_MockEssRepository());
      await tester.pumpWidget(app(const ChangeRequestsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('HR: Approved, applied in the Scheduler. — HR Desk'));
    });

    testWidgets('$name: data requests in the kit, New request the one fade',
        (tester) async {
      tester.view.physicalSize = const Size(400, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      registerData(_MockEssRepository());
      await tester.pumpWidget(app(const DataRequestsScreen(), dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Data requests'), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
      expect(find.widgetWithText(TeamFadeButton, 'New request'),
          findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.text('Correct my data'), findsOneWidget);
      expect(find.text('Delete my data'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('HR: Removed from the HR record.'),
          findsOneWidget);
      expect(find.text('— HR Desk'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: data requests 320 x 568, text x3: last card reachable',
        (tester) async {
      smallPhone(tester);
      registerData(_MockEssRepository());
      await tester.pumpWidget(app(const DataRequestsScreen(), dark: dark));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await reach(tester, find.text('HR: Removed from the HR record.'));
    });

    testWidgets('$name: data requests sheet, the keyboard up: Send reachable',
        (tester) async {
      smallPhone(tester, keyboard: true);
      registerData(_MockEssRepository());
      await tester.pumpWidget(app(const DataRequestsScreen(), dark: dark));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New request'));
      await tester.pumpAndSettle();
      expect(find.text('New data request'), findsOneWidget);
      expect(find.text('What should HR change or delete?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await reach(tester, find.widgetWithText(TeamFadeButton, 'Send to HR'),
          scrollable: find.byType(Scrollable).last);
    });
  }

  testWidgets('profile change: the dialog sends the fields trimmed',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    when(() => repo.myChangeRequests()).thenAnswer((_) async => _requests);
    when(() => repo.createChangeRequest(
          field: any(named: 'field'),
          oldValue: any(named: 'oldValue'),
          newValue: any(named: 'newValue'),
          reason: any(named: 'reason'),
        )).thenAnswer((_) async => _requests.first);
    getIt.registerSingleton<EssRepository>(repo);
    await tester.pumpWidget(app(const ChangeRequestsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New request'));
    await tester.pumpAndSettle();
    expect(find.text('Request a change'), findsOneWidget);

    // Address, not the default date of birth (which opens a calendar).
    await tester.tap(find.text('Date of birth'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Address').last);
    await tester.pumpAndSettle();

    final fields = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), '  12 Old Road  ');
    await tester.enterText(fields.at(1), '  14 New Road  ');
    await tester.enterText(fields.at(2), '  Moved house last month.  ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();

    verify(() => repo.createChangeRequest(
          field: 'address',
          oldValue: '12 Old Road',
          newValue: '14 New Road',
          reason: 'Moved house last month.',
        )).called(1);
    expect(find.text('Request a change'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile change: the dialog owns its fields and closes cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    registerChanges(_MockEssRepository());
    await tester.pumpWidget(app(const ChangeRequestsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New request'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), '12 Old Road');
    await tester.enterText(fields.at(1), '14 New Road');
    await tester.enterText(fields.at(2), 'Moved house.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Request a change'), findsNothing);
    // The fields stay drawn through the closing transition; nothing disposed
    // them under it.
    expect(tester.takeException(), isNull);
  });

  testWidgets('data request: the sheet sends Delete with the details trimmed',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    when(() => repo.myDataRequests()).thenAnswer((_) async => _dataRequests);
    when(() => repo.createDataRequest(
          kind: any(named: 'kind'),
          details: any(named: 'details'),
        )).thenAnswer((_) async => _dataRequests.first);
    getIt
      ..registerSingleton<EssRepository>(repo)
      ..registerFactory<DataRequestsBloc>(() => DataRequestsBloc(repo));
    await tester.pumpWidget(app(const DataRequestsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New request'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(TextField)),
        '  Remove my old phone number.  ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to HR'));
    await tester.pumpAndSettle();

    verify(() => repo.createDataRequest(
          kind: 'delete',
          details: 'Remove my old phone number.',
        )).called(1);
    expect(find.text('Request sent to HR.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('data request: the sheet owns its field and closes cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    registerData(_MockEssRepository());
    await tester.pumpWidget(app(const DataRequestsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New request'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(TextField)),
        'Remove my old phone number.');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('New data request'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile changes loading is the kit skeleton', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _MockEssRepository();
    final never = Completer<List<ChangeRequest>>();
    when(() => repo.myChangeRequests()).thenAnswer((_) => never.future);
    getIt.registerSingleton<EssRepository>(repo);
    await tester.pumpWidget(app(const ChangeRequestsScreen()));
    await tester.pump();
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
