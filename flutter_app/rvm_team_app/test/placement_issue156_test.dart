// team_app #156, build plan step 30 (second group): placement as a template
// pass (kits team.placement_home and team.placement_verify).
//
// What these pin, with the real strings and handlers:
// - Placement: the shell app bar "Placement" with no icon actions; "Company
//   follow-ups today" and "Proof checks" in the order the screen already
//   had, each follow-up a kit card with its masked number, status and remark
//   and a "Call" outline pill (the screen can hold several calls, so no
//   fade), each proof a card that opens its check, then "Refresh" as the
//   kit's outline pill (it was an app-bar icon). Call dials the revealed
//   number and opens the outcome sheet. A failed load is the kit's error
//   state with Retry; nothing today, both real empty lines.
// - Proof check: the student's proof as one kit card, then "Call student"
//   and "Call company" outline pills, "Approve" the one orange fade and
//   "Reject" the crimson-outline pill, in that order. Call dials and logs;
//   Call company keeps its real message; Approve and Reject ask for a note
//   whose field lives through its closing fade (the #6dfeda0 pattern that
//   placement_screens.dart:446 had) and send it trimmed.
// - Both screens at 320 x 568 at text x3, dark, keyboard up: nothing
//   overflows while scrolled through.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/placement/placement_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/platform/call_launcher.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

final _followup = PlacementFollowup.tryParse({
  'entry_id': 'e1',
  'company_name': 'Acme Ltd',
  'phone_masked': '98XXXXXX01',
  'status': 'open',
  'latest_remark': 'Call after lunch.',
})!;

final _task = PlacementVerification.tryParse({
  'id': 'v1',
  'student_name': 'Student One',
  'company': 'Acme Ltd',
  'role': 'Engineer',
  'source': 'campus',
  'age_days': 3,
  'flagged': false,
  'status': 'pending',
  'has_proof': false,
})!;

void main() {
  late _MockStage2 repo;
  late List<Uri> dialled;

  setUp(() {
    repo = _MockStage2();
    dialled = [];
    when(() => repo.companyFollowups()).thenAnswer((_) async => [_followup]);
    when(() => repo.verifications(status: any(named: 'status')))
        .thenAnswer((i) async =>
            i.namedArguments[#status] == 'pending' ? [_task] : const []);
    when(() => repo.revealCompany(any(), key: any(named: 'key')))
        .thenAnswer((_) async => '9000000001');
    when(() => repo.revealPlacement(any(),
        kind: any(named: 'kind'),
        key: any(named: 'key'))).thenAnswer((_) async => '9000000002');
    when(() => repo.placementCall(any(),
        kind: any(named: 'kind'),
        outcome: any(named: 'outcome'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.decidePlacement(any(),
        approve: any(named: 'approve'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async => const {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
    getIt.registerSingleton<CallLauncher>(CallLauncher(launch: (uri) async {
      dialled.add(uri);
      return true;
    }));
  });

  tearDown(() => getIt.reset());

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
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
    await tester.pumpWidget(MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: screen,
    ));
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

  Future<void> throughTheFade(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  group('Placement', () {
    testWidgets('the kit order; Refresh left the app bar; no fade',
        (tester) async {
      await pump(tester, const PlacementHomeScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Placement'), findsOneWidget);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.byType(IconButton)),
          findsNothing);
      expect(find.byType(TeamFadeButton), findsNothing);

      expect(find.text('Company follow-ups today'), findsOneWidget);
      expect(find.text('Acme Ltd'), findsOneWidget);
      expect(find.text('98XXXXXX01 · open'), findsOneWidget);
      expect(find.text('“Call after lunch.”'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Call'), findsOneWidget);

      expect(find.text('Proof checks'), findsOneWidget);
      expect(find.text('Student One'), findsOneWidget);
      expect(find.text('Acme Ltd · Engineer · campus'), findsOneWidget);
      expect(find.text('3 days old'), findsOneWidget);

      final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
      expect(refresh, findsOneWidget);
      expect(top(tester, find.text('Student One')), lessThan(top(tester, refresh)));
    });

    testWidgets('Call dials the revealed number and opens the outcome sheet',
        (tester) async {
      await pump(tester, const PlacementHomeScreen());
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Call'));
      await tester.pumpAndSettle();
      verify(() => repo.revealCompany('e1', key: any(named: 'key'))).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '9000000001')]);
      expect(find.text('Company call'), findsOneWidget);
    });

    testWidgets('a proof opens its check', (tester) async {
      final router = GoRouter(initialLocation: '/placement', routes: [
        GoRoute(
            path: '/placement', builder: (_, __) => const PlacementHomeScreen()),
        GoRoute(
            path: '/placement/verify/:id',
            builder: (_, s) => Text('verify ${s.pathParameters['id']}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
          theme: RvmTheme.light(), routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student One'));
      await tester.pumpAndSettle();
      expect(find.text('verify v1'), findsOneWidget);
    });

    testWidgets('Refresh reads again', (tester) async {
      await pump(tester, const PlacementHomeScreen());
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Refresh'),
          warnIfMissed: false);
      await tester.pumpAndSettle();
      verify(() => repo.companyFollowups()).called(2);
    });

    testWidgets('grey blocks, then the error with Retry; empty lines',
        (tester) async {
      var fail = true;
      when(() => repo.companyFollowups()).thenAnswer((_) async {
        if (fail) throw const ServerFailure('Follow-ups are down.');
        return const [];
      });
      when(() => repo.verifications(status: any(named: 'status')))
          .thenAnswer((_) async => const []);
      await pump(tester, const PlacementHomeScreen(), settle: false);
      expect(find.byType(AppLoading), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Follow-ups are down.'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No company call today.'), findsOneWidget);
      expect(find.text('No proof is waiting.'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Refresh'), findsOneWidget);
    });

    testWidgets('320 x 568 at text x3, dark, keyboard up: no overflow',
        (tester) async {
      await pump(tester, const PlacementHomeScreen(),
          size: const Size(320, 568), text: 3, dark: true, keyboard: 300);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  });

  group('Proof check', () {
    testWidgets('the kit order: the proof card, calls, Approve, Reject',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      expect(tester.takeException(), isNull);
      expect(find.text('Proof check'), findsOneWidget);
      expect(find.text('Student One'), findsOneWidget);
      expect(find.text('Acme Ltd · Engineer'), findsOneWidget);
      expect(find.text('Source: campus · 3 days'), findsOneWidget);
      expect(find.text('No proof from the student'), findsOneWidget);

      final student = find.widgetWithText(TeamOutlineButton, 'Call student');
      final company = find.widgetWithText(TeamOutlineButton, 'Call company');
      final approve = find.widgetWithText(TeamFadeButton, 'Approve');
      final reject =
          find.widgetWithText(TeamDangerOutlineButton, 'Reject');
      expect(student, findsOneWidget);
      expect(company, findsOneWidget);
      expect(approve, findsOneWidget);
      expect(reject, findsOneWidget);
      expect(top(tester, student), lessThan(top(tester, company)));
      expect(top(tester, company), lessThan(top(tester, approve)));
      expect(top(tester, approve), lessThan(top(tester, reject)));
    });

    testWidgets('Call student dials and logs the call', (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Call student'));
      await throughTheFade(tester);
      verify(() => repo.revealPlacement('v1',
          kind: 'student', key: any(named: 'key'))).called(1);
      verify(() => repo.placementCall('v1',
          kind: 'student',
          outcome: 'confirmed',
          key: any(named: 'key'))).called(1);
      expect(dialled, [Uri(scheme: 'tel', path: '9000000002')]);
      expect(find.text('Call logged.'), findsOneWidget);
    });

    testWidgets('Call company keeps its real message; nothing is dialled',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Call company'));
      await tester.pumpAndSettle();
      expect(
          find.text('Company numbers live in Campus. Call the company from the '
              'company calling list.'),
          findsOneWidget);
      expect(dialled, isEmpty);
    });

    testWidgets('Approve asks for a note that outlives the fade and sends it',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      await tester.tap(find.widgetWithText(TeamFadeButton, 'Approve'));
      await tester.pumpAndSettle();
      expect(find.text('Add a note'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '  Looks good  ');
      await tester.tap(find.text('Save'));
      await throughTheFade(tester);

      verify(() => repo.decidePlacement('v1',
          approve: true,
          note: 'Looks good',
          key: any(named: 'key'))).called(1);
    });

    testWidgets('Reject sends its note with approve false; Cancel sends nothing',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      verifyNever(() => repo.decidePlacement(any(),
          approve: any(named: 'approve'),
          note: any(named: 'note'),
          key: any(named: 'key')));

      await tester.tap(find.widgetWithText(TeamDangerOutlineButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Proof is old');
      await tester.tap(find.text('Save'));
      await throughTheFade(tester);
      verify(() => repo.decidePlacement('v1',
          approve: false,
          note: 'Proof is old',
          key: any(named: 'key'))).called(1);
    });

    testWidgets('a failed load is the kit error with Retry', (tester) async {
      when(() => repo.verifications(status: any(named: 'status')))
          .thenAnswer((_) async => throw const ServerFailure('Proofs are down.'));
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      expect(find.text('Proofs are down.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('320 x 568 at text x3, dark, keyboard up: no overflow',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'),
          size: const Size(320, 568), text: 3, dark: true, keyboard: 300);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester);
    });
  });
}
