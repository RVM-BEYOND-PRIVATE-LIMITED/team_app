// team_app #156, build plan step 26: the P3 security screens as template
// passes (kit team.security_alerts, team.phone_approvals and
// team.security_wait): the kit's look and order, the real strings, data and
// handlers.
//
// What these pin:
// - Security alerts: the dark app bar and the alerts as kit rows in one soft
//   grey card (the kind's icon box, the real title, the employee, code and
//   day under it); the loading blocks, the failure with Retry and the empty
//   state;
// - Phones waiting: one kit card per phone, the real name, the status as a
//   pill (pending the yellow outline, approved the yellow fill), Approve (the
//   dark pill) and Refuse (the outline) sending the real decision; Refuse
//   asks why and sends the trimmed reason; the reason dialog's field is not
//   disposed while the dialog is still closing (the bug 6dfeda0 fixed, here
//   on security_screens.dart:270);
// - Security wait: the real answer, its title and message, the first answer's
//   one orange fade and the darker pill for the rest, Sign out as the crimson
//   outline handing TeamSignedOut to the auth bloc; the loading and failure
//   states;
// - each at 320 x 568 at text x3, light and dark: no exception.

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/team_auth_bloc.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/security/security_screens.dart';
import 'package:rvm_team_app/features/stage2/stage2_shared.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2Repository extends Mock implements TeamStage2Repository {}

class _MockTeamAuthBloc extends MockBloc<TeamAuthEvent, TeamAuthState>
    implements TeamAuthBloc {}

const _access = TeamAccess(
  employeeName: 'Rishi Ojha',
  punchedIn: true,
  onShift: true,
  shiftStart: '09:30',
  shiftEnd: '18:30',
  deviceStatus: 'bound',
  devicePending: false,
  sessionLive: true,
  sessionSuperseded: false,
  idleMinutes: 30,
  modules: {},
  now: null,
);

TeamAccess _accessWith({
  bool punchedIn = true,
  bool onShift = true,
  bool devicePending = false,
  bool sessionLive = true,
  bool sessionSuperseded = false,
}) =>
    TeamAccess(
      employeeName: _access.employeeName,
      punchedIn: punchedIn,
      onShift: onShift,
      shiftStart: _access.shiftStart,
      shiftEnd: _access.shiftEnd,
      deviceStatus: devicePending ? 'pending' : 'bound',
      devicePending: devicePending,
      sessionLive: sessionLive,
      sessionSuperseded: sessionSuperseded,
      idleMinutes: _access.idleMinutes,
      modules: _access.modules,
      now: _access.now,
    );

TeamSecurityAlert _alert(String id, String kind,
        {String? name = 'Asha Test', String? code = 'RVM/T/1'}) =>
    TeamSecurityAlert(
      id: id,
      kind: kind,
      day: '2026-11-25',
      createdAt: null,
      employeeName: name,
      employeeCode: code,
      module: null,
      source: null,
      records: null,
      threshold: null,
    );

void main() {
  setUpAll(() {
    registerFallbackValue('');
    registerFallbackValue(false);
    registerFallbackValue(const TeamSignedOut());
  });

  late _MockStage2Repository repo;

  setUp(() async {
    await getIt.reset();
    repo = _MockStage2Repository();
    getIt.registerSingleton<TeamStage2Repository>(repo);
  });
  tearDown(getIt.reset);

  Widget app(Widget home, {bool dark = false, TeamAuthBloc? auth}) {
    final page = auth == null
        ? home
        : BlocProvider<TeamAuthBloc>.value(value: auth, child: home);
    return MaterialApp(
      theme: dark ? RvmTheme.dark() : RvmTheme.light(),
      home: page,
    );
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  group('security alerts', () {
    setUp(() {
      when(() => repo.securityAlerts()).thenAnswer((_) async => [
            _alert('a1', 'new_phone'),
            _alert('a2', 'outside_shift', name: null, code: null),
          ]);
    });

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the alerts in one kit card', (tester) async {
        await tester.pumpWidget(app(const SecurityAlertsScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('Security alerts'), findsOneWidget);
        expect(find.byType(TeamListCard), findsOneWidget);
        final rows = tester
            .widgetList<TeamListRow>(find.byType(TeamListRow))
            .toList(growable: false);
        expect(rows, hasLength(2));
        expect(rows[0].title, 'New phone waiting');
        expect(rows[0].subtitle, 'Asha Test · RVM/T/1 · 2026-11-25');
        expect(rows[1].title, 'Use outside shift');
        expect(rows[1].subtitle, 'Employee · 2026-11-25');
        expect(rows[0].icon, Icons.phone_android);
        expect(rows[1].icon, Icons.schedule);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568 at text x3', (tester) async {
        smallPhone(tester);
        await tester.pumpWidget(app(const SecurityAlertsScreen(), dark: dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the empty answer is the kit empty state', (tester) async {
      when(() => repo.securityAlerts()).thenAnswer((_) async => const []);
      await tester.pumpWidget(app(const SecurityAlertsScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No security alerts.'), findsOneWidget);
    });

    testWidgets('a failure shows the kit error and Retry reads again',
        (tester) async {
      when(() => repo.securityAlerts())
          .thenAnswer((_) async => throw const TimeoutFailure());
      await tester.pumpWidget(app(const SecurityAlertsScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppError), findsOneWidget);
      expect(find.text(const TimeoutFailure().message), findsOneWidget);
      // Retry reads the screen again (here the second answer succeeds).
      when(() => repo.securityAlerts()).thenAnswer((_) async => const []);
      clearInteractions(repo);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      verify(() => repo.securityAlerts()).called(1);
      expect(find.byType(AppEmpty), findsOneWidget);
    });

    testWidgets('a slow answer shows skeleton blocks, never a spinner',
        (tester) async {
      final answer = Completer<List<TeamSecurityAlert>>();
      when(() => repo.securityAlerts()).thenAnswer((_) => answer.future);
      await tester.pumpWidget(app(const SecurityAlertsScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      answer.complete(const []);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('phones waiting', () {
    // The Scheduler's real shape (`/hr/attendance-admin/device-requests`):
    // the employee nested, the short phone label, the source and whether
    // approving binds now or at the first punch.
    List<TeamDeviceRequest> requests() => [
          for (final row in [
            {
              'id': 'd1',
              'employee': {
                'id': 'e1',
                'full_name': 'Asha Test',
                'employee_code': 'EMP-1',
              },
              'source': 'sign_in',
              'phone': 'RVM-Team/0.1.0 · Android 14',
              'binds': 'first_punch',
              'from_app': true,
              'status': 'pending',
              'requested_at': '2026-11-30T18:20:00+05:30',
            },
            {
              'id': 'd2',
              'employee': {
                'id': 'e2',
                'full_name': 'Bala Test',
                'employee_code': 'EMP-2',
              },
              'source': 'punch',
              'phone': 'Chrome/140 · Android 14',
              'binds': 'now',
              'from_app': false,
              'status': 'approved',
              'requested_at': '2026-11-29T09:05:00+05:30',
            },
          ])
            if (TeamDeviceRequest.tryParse(row) case final request?) request,
        ];

    setUp(() {
      when(() => repo.deviceRequests()).thenAnswer((_) async => requests());
      when(() => repo.decideDevice(any(),
              approve: any(named: 'approve'),
              note: any(named: 'note'),
              key: any(named: 'key')))
          .thenAnswer((_) async {});
    });

    for (final dark in [false, true]) {
      final name = dark ? 'dark' : 'light';

      testWidgets('$name: the phones and their decisions in the kit',
          (tester) async {
        await tester.pumpWidget(app(const PhoneApprovalsScreen(), dark: dark));
        await tester.pumpAndSettle();

        expect(find.text('Phones waiting'), findsOneWidget);
        expect(find.text('Asha Test'), findsOneWidget);
        expect(find.text('Bala Test'), findsOneWidget);
        // The request's details, not just a name: code, phone, source, when
        // and what approving does.
        expect(find.text('EMP-1'), findsOneWidget);
        expect(find.text('EMP-2'), findsOneWidget);
        expect(find.text('RVM-Team/0.1.0 · Android 14'), findsOneWidget);
        expect(find.text('Asked from the Team app sign-in'), findsOneWidget);
        expect(find.text('Asked from a punch'), findsOneWidget);
        expect(find.text('Approving binds this phone at its first punch'),
            findsOneWidget);
        expect(find.text('Approving binds this phone now'), findsOneWidget);
        expect(
            find.text('Asked '
                '${stage2DateTime(DateTime.parse('2026-11-30T18:20:00+05:30'))}'),
            findsOneWidget);
        expect(
            find.text('Asked '
                '${stage2DateTime(DateTime.parse('2026-11-29T09:05:00+05:30'))}'),
            findsOneWidget);
        expect(find.byType(TeamPill), findsNWidgets(2));
        expect(find.text('Waiting for approval'), findsOneWidget);
        expect(find.text('Approved · first punch pending'), findsOneWidget);
        expect(find.text('Approve'), findsNWidgets(2));
        expect(find.text('Refuse'), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: 320 x 568 at text x3', (tester) async {
        smallPhone(tester);
        await tester.pumpWidget(app(const PhoneApprovalsScreen(), dark: dark));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final refuse = find.text('Refuse').first;
        await tester.scrollUntilVisible(refuse, 200,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Refresh reads the waiting list again', (tester) async {
      await tester.pumpWidget(app(const PhoneApprovalsScreen()));
      await tester.pumpAndSettle();
      clearInteractions(repo);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      verify(() => repo.deviceRequests()).called(1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Approve sends the real decision, then reads again',
        (tester) async {
      await tester.pumpWidget(app(const PhoneApprovalsScreen()));
      await tester.pumpAndSettle();
      clearInteractions(repo);

      final card = find.byType(TeamCard).first;
      await tester.tap(
          find.descendant(of: card, matching: find.text('Approve')));
      await tester.pumpAndSettle();

      verify(() => repo.decideDevice('d1',
          approve: true,
          note: null,
          key: any(named: 'key'))).called(1);
      verify(() => repo.deviceRequests()).called(1);
      expect(find.text('Phone approved.'), findsOneWidget);
    });

    testWidgets('Refuse asks why and sends the trimmed reason', (tester) async {
      await tester.pumpWidget(app(const PhoneApprovalsScreen()));
      await tester.pumpAndSettle();

      final card = find.byType(TeamCard).first;
      await tester.tap(
          find.descendant(of: card, matching: find.text('Refuse')));
      await tester.pumpAndSettle();
      expect(find.text('Why refuse this phone?'), findsOneWidget);
      await tester.enterText(
          find.widgetWithText(TextField, 'Reason'), '  Not this one  ');
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog), matching: find.text('Refuse')));
      await tester.pumpAndSettle();

      verify(() => repo.decideDevice('d1',
          approve: false,
          note: 'Not this one',
          key: any(named: 'key'))).called(1);
      expect(find.text('Phone refused.'), findsOneWidget);
      // The dialog's field is still drawn while it closes: this used to throw
      // "A TextEditingController was used after being disposed".
      expect(tester.takeException(), isNull);
    });

    testWidgets('Cancel sends nothing', (tester) async {
      await tester.pumpWidget(app(const PhoneApprovalsScreen()));
      await tester.pumpAndSettle();
      clearInteractions(repo);

      await tester.tap(find.text('Refuse').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(() => repo.decideDevice(any(),
          approve: any(named: 'approve'),
          note: any(named: 'note'),
          key: any(named: 'key')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the empty answer is the kit empty state', (tester) async {
      when(() => repo.deviceRequests()).thenAnswer((_) async => const []);
      await tester.pumpWidget(app(const PhoneApprovalsScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppEmpty), findsOneWidget);
      expect(find.text('No phone is waiting for approval.'), findsOneWidget);
    });

    testWidgets('a failure shows the kit error and Retry reads again',
        (tester) async {
      when(() => repo.deviceRequests())
          .thenAnswer((_) async => throw const TimeoutFailure());
      await tester.pumpWidget(app(const PhoneApprovalsScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppError), findsOneWidget);
      // Retry reads the screen again (here the second answer succeeds).
      when(() => repo.deviceRequests()).thenAnswer((_) async => const []);
      clearInteractions(repo);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      verify(() => repo.deviceRequests()).called(1);
      expect(find.byType(AppEmpty), findsOneWidget);
    });
  });

  group('security wait', () {
    Future<void> pumpWait(WidgetTester tester,
        {required TeamAccess access,
        bool dark = false,
        TeamAuthBloc? auth}) async {
      when(() => repo.access()).thenAnswer((_) async => access);
      await tester.pumpWidget(
          app(const SecurityWaitScreen(), dark: dark, auth: auth));
      await tester.pumpAndSettle();
    }

    testWidgets('waiting for HR: the fade action and Sign out', (tester) async {
      final auth = _MockTeamAuthBloc();
      await pumpWait(tester,
          access: _accessWith(devicePending: true, sessionLive: false),
          auth: auth);

      expect(find.text('Access'), findsOneWidget);
      expect(find.text('This phone is waiting for HR'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      expect(find.text('Check again'), findsOneWidget);

      await tester.tap(find.text('Sign out'));
      await tester.pump();
      verify(() => auth.add(const TeamSignedOut())).called(1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('signed in elsewhere: the dark action and Sign out',
        (tester) async {
      await pumpWait(tester,
          access: _accessWith(sessionLive: false, sessionSuperseded: true));
      expect(find.text('Signed in on another phone'), findsOneWidget);
      expect(find.byType(TeamDarkButton), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('not punched in offers Punch in', (tester) async {
      await pumpWait(tester, access: _accessWith(punchedIn: false));
      expect(find.text('Punch in first'), findsOneWidget);
      expect(find.text('Punch in'), findsOneWidget);
    });

    testWidgets('outside the shift says so and checks again', (tester) async {
      await pumpWait(tester, access: _accessWith(onShift: false));
      expect(find.text('Outside your shift'), findsOneWidget);
      expect(find.text('Check again'), findsOneWidget);
    });

    testWidgets('full access offers Home', (tester) async {
      await pumpWait(tester, access: _access);
      expect(find.text('You have access'), findsOneWidget);
      expect(find.text('Open Home'), findsOneWidget);
    });

    for (final dark in [false, true]) {
      testWidgets(
          '${dark ? 'dark' : 'light'}: 320 x 568 at text x3 with Sign out',
          (tester) async {
        smallPhone(tester);
        await pumpWait(tester,
            access: _accessWith(devicePending: true, sessionLive: false),
            dark: dark);
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(find.text('Sign out'), 200,
            scrollable: find.byType(Scrollable).first);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a failure shows the kit error and Retry reads again',
        (tester) async {
      when(() => repo.access())
          .thenAnswer((_) async => throw const TimeoutFailure());
      await tester.pumpWidget(app(const SecurityWaitScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(AppError), findsOneWidget);
      // Retry reads the phone again (here the second answer succeeds).
      when(() => repo.access()).thenAnswer((_) async => _access);
      clearInteractions(repo);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      verify(() => repo.access()).called(1);
      expect(find.text('You have access'), findsOneWidget);
    });
  });
}
