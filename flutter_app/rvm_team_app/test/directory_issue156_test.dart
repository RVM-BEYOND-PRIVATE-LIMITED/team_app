// team_app #156, build plan step 25: the colleague directory as a template
// pass (kit team.directory, 3 controls): the kit's look and order, the real
// strings, data and handlers.
//
// What these pin:
// - the shell header with the back button, the search field (C01) and the
//   people as kit rows in one card (C03: photo or initials, the name, the
//   job role, the notice mark), each opening the colleague's sheet;
// - the search still waits 350 ms after the last letter, and the server
//   gets the trimmed query;
// - "Showing the first 50 — narrow your search." under a truncated answer;
// - the loading blocks, the failure with Retry (C02) and the empty state;
// - 320 x 568 at text x3, light and dark: no exception.

import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/ess_repository.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/my_team/directory_screen.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockEssRepository extends Mock implements EssRepository {}

OrgCard _card(String id, String name,
        {String? designation, bool notice = false}) =>
    OrgCard(
      id: id,
      fullName: name,
      designation: designation,
      noticePeriod: notice,
      employeeCode: 'RVM/T/$id',
      photoUpdatedAt: '2026-11-01T00:00:00Z',
    );

void main() {
  setUpAll(() {
    registerFallbackValue('');
  });

  late _MockEssRepository ess;

  setUp(() async {
    await getIt.reset();
    ess = _MockEssRepository();
    when(() => ess.directory(query: any(named: 'query')))
        .thenAnswer((_) async => DirectoryPage(
              people: [
                _card('p1', 'Asha Test', designation: 'Faculty'),
                _card('p2', 'Bala Test', notice: true),
              ],
              truncated: false,
            ));
    getIt.registerSingleton<EssRepository>(ess);
  });
  tearDown(getIt.reset);

  Future<void> pumpDirectory(WidgetTester tester, {bool dark = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: const DirectoryScreen(),
    ));
    await tester.pumpAndSettle();
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the search and the people in the kit', (tester) async {
      await pumpDirectory(tester, dark: dark);

      expect(find.text('Directory'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Name or employee code'), findsOneWidget);
      expect(find.byType(TeamListCard), findsOneWidget);
      final rows = tester
          .widgetList<TeamListRow>(find.byType(TeamListRow))
          .toList(growable: false);
      expect(rows, hasLength(2));
      expect(rows[0].title, 'Asha Test');
      expect(rows[0].subtitle, 'Faculty');
      expect(rows[1].subtitle, 'Job role not recorded');
      expect(rows[0].onTap, isNotNull);
      // The person serving notice carries the information mark.
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 320 x 568 at text x3', (tester) async {
      smallPhone(tester);
      await pumpDirectory(tester, dark: dark);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 x 568, text x3, dark, keyboard up: no overflow',
      (tester) async {
    smallPhone(tester);
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.dark(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
          child: const DirectoryScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('the search waits 350 ms and sends the trimmed words',
      (tester) async {
    await pumpDirectory(tester);
    clearInteractions(ess);
    await tester.enterText(find.byType(TextField), '  bala  ');
    await tester.pump(const Duration(milliseconds: 200));
    verifyNever(() => ess.directory(query: any(named: 'query')));
    await tester.pump(const Duration(milliseconds: 200));
    verify(() => ess.directory(query: 'bala')).called(1);
  });

  testWidgets('a truncated answer says so below the rows', (tester) async {
    when(() => ess.directory(query: any(named: 'query')))
        .thenAnswer((_) async => DirectoryPage(
              people: [_card('p1', 'Asha Test')],
              truncated: true,
            ));
    await pumpDirectory(tester);
    expect(find.text('Showing the first 50 — narrow your search.'),
        findsOneWidget);
  });

  testWidgets('the empty answer is the kit empty state', (tester) async {
    when(() => ess.directory(query: any(named: 'query')))
        .thenAnswer((_) async =>
            const DirectoryPage(people: [], truncated: false));
    await pumpDirectory(tester);
    expect(find.byType(AppEmpty), findsOneWidget);
    expect(find.text('No colleagues matched.'), findsOneWidget);
  });

  testWidgets('a failure shows the kit error and Retry searches again',
      (tester) async {
    when(() => ess.directory(query: any(named: 'query')))
        .thenAnswer((_) async => throw const TimeoutFailure());
    await pumpDirectory(tester);
    expect(find.byType(AppError), findsOneWidget);
    expect(find.text(const TimeoutFailure().message), findsOneWidget);
    clearInteractions(ess);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    verify(() => ess.directory(query: '')).called(1);
  });

  testWidgets('a slow first search shows skeleton blocks, never a spinner',
      (tester) async {
    final answer = Completer<DirectoryPage>();
    when(() => ess.directory(query: any(named: 'query')))
        .thenAnswer((_) => answer.future);
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: const DirectoryScreen(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    answer.complete(const DirectoryPage(people: [], truncated: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
