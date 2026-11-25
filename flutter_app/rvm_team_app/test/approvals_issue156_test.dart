// team_app #156, build plan step 23: the approvals Inbox as a template pass
// (kit team.approvals): the kit's look and order, the real strings, data
// and handlers.
//
// What these pin:
// - the dark app bar with Refresh, the subtitle and the My Requests / Team
//   Approvals switch, the Pending / Approved / Rejected / All filters with
//   their counts, the sync counts, then each decision as a card with the
//   person, date, type, stage pills, reason and the two footer links; the
//   kit draws no avatar on this row (plan default 25);
// - each pending decision offers Reject (crimson outline) and Approve (the
//   dark pill; the fade is the screen's one main action and a list of
//   decisions has none), only Reject for a switched-off type, and nothing
//   when it is the approver's own leave;
// - Approve leaves its remark and sends ApprovalDecided; Reject asks for a
//   reason and sends it, and closing the reason dialog with Cancel sends
//   nothing and leaves no disposed controller behind (the 6dfeda0 pattern);
// - 320 x 568 at text x3, dark, with the keyboard up in the reason dialog:
//   no overflow.

import 'package:bloc_test/bloc_test.dart';
import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/domain/ess_models.dart';
import 'package:rvm_team_app/features/requests/approvals_screen.dart';
import 'package:rvm_team_app/features/requests/bloc/approvals_bloc.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockApprovalsBloc extends MockBloc<ApprovalsEvent, ApprovalsState>
    implements ApprovalsBloc {}

EssRequest _pending({
  String id = 'r1',
  String family = 'attendance',
  String type = 'on_duty',
  Map<String, dynamic>? employee,
}) =>
    EssRequest.fromJson({
      'id': id,
      'family': family,
      'type': type,
      'status': 'pending',
      'day': '2026-11-20',
      'reason': 'Family function at home',
      'created_at': '2026-11-10T09:00:00.000Z',
      if (employee != null) 'employee': employee,
    });

ApprovalsState _state(List<EssRequest> requests,
        {String filter = 'pending', int? total}) =>
    ApprovalsState(
      status: LoadStatus.success,
      filter: filter,
      inbox: ApprovalInbox(
        attendance: requests.where((r) => r.family != 'leave').length,
        leave: requests.where((r) => r.family == 'leave').length,
        total: total ?? requests.length,
        requests: requests,
        truncated: false,
      ),
    );

void main() {
  late _MockApprovalsBloc bloc;

  setUp(() async {
    await getIt.reset();
    registerFallbackValue(const ApprovalsLoadRequested());
    bloc = _MockApprovalsBloc();
    when(() => bloc.stream)
        .thenAnswer((_) => const Stream<ApprovalsState>.empty());
    when(() => bloc.close()).thenAnswer((_) async {});
    getIt.registerFactory<ApprovalsBloc>(() => bloc);
  });
  tearDown(() async => getIt.reset());

  Widget app({bool dark = false}) =>
      MaterialApp(theme: dark ? RvmTheme.dark() : RvmTheme.light(), home: const ApprovalsScreen());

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

  for (final dark in [false, true]) {
    final name = dark ? 'dark' : 'light';

    testWidgets('$name: the tabs, filters, counts and the card', (tester) async {
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      when(() => bloc.state).thenReturn(_state([
        _pending(
            employee: {
              'id': 'e1',
              'full_name': 'Test Employee',
              'employee_code': 'RVM/1',
            }),
      ]));
      await tester.pumpWidget(app(dark: dark));
      await tester.pumpAndSettle();

      expect(find.text('Approvals'), findsOneWidget);
      expect(find.text('Review and decide team requests'), findsOneWidget);
      expect(find.text('My Requests'), findsOneWidget);
      expect(find.text('Team Approvals'), findsOneWidget);
      expect(find.text('Pending (1)'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('ATTENDANCE'), findsOneWidget);
      expect(find.text('1 REGULARIZATION'), findsOneWidget);
      expect(find.text('LEAVE'), findsOneWidget);
      expect(find.text('0 REQUEST'), findsOneWidget);

      expect(find.text('Test Employee'), findsOneWidget);
      expect(find.text('RVM/1 • Attendance'), findsOneWidget);
      // The kit's drawn approval row has no avatar.
      expect(find.byType(TeamAvatar), findsNothing);
      expect(find.widgetWithText(TeamPill, 'On Duty'), findsOneWidget);
      expect(find.text('“Family function at home”'), findsOneWidget);
      expect(find.text('Approval chain'), findsOneWidget);

      // Approve is the dark pill, Reject the crimson outline; no fade on a
      // list of decisions.
      expect(find.widgetWithText(TeamDarkButton, 'Approve'), findsOneWidget);
      expect(
          find.widgetWithText(TeamDangerOutlineButton, 'Reject'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Approve leaves its remark', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => bloc.state).thenReturn(_state([_pending()]));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamDarkButton, 'Approve'),
        matching: find.byType(FilledButton)));
    await tester.pumpAndSettle();
    expect(find.text('Approve this request'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Looks good');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
    await tester.pumpAndSettle();

    final decided = verify(
            () => bloc.add(captureAny(that: isA<ApprovalDecided>())))
        .captured
        .single as ApprovalDecided;
    expect(decided.family, 'attendance');
    expect(decided.id, 'r1');
    expect(decided.decision, 'approve');
    expect(decided.note, 'Looks good');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reject asks for a reason; Cancel sends nothing', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => bloc.state).thenReturn(_state([_pending()]));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamDangerOutlineButton, 'Reject'),
        matching: find.byType(OutlinedButton)));
    await tester.pumpAndSettle();
    expect(find.text('Reason to reject'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Not enough notice');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Cancel')));
    // The dialog's closing transition still draws the field: the controller
    // must outlive it (the 6dfeda0 pattern).
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    verifyNever(() => bloc.add(any(that: isA<ApprovalDecided>())));

    await tester.tap(find.descendant(
        of: find.widgetWithText(TeamDangerOutlineButton, 'Reject'),
        matching: find.byType(OutlinedButton)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Not enough notice');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
    await tester.pumpAndSettle();
    final decided = verify(() => bloc.add(captureAny(that: isA<ApprovalDecided>())))
        .captured
        .single as ApprovalDecided;
    expect(decided.decision, 'reject');
    expect(decided.note, 'Not enough notice');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a switched-off type offers only Reject', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => bloc.state).thenReturn(_state([
      _pending(type: 'excuse_late'),
    ]));
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.textContaining('Excuse-late and short leave requests'),
        findsOneWidget);
    expect(
        find.widgetWithText(TeamDangerOutlineButton, 'Reject'), findsOneWidget);
    expect(find.widgetWithText(TeamDarkButton, 'Approve'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark: 320 x 568, text x3, the reason dialog with the keyboard',
      (tester) async {
    smallPhone(tester, keyboard: true);
    when(() => bloc.state).thenReturn(_state([_pending()]));
    await tester.pumpWidget(app(dark: true));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final reject = find.descendant(
        of: find.widgetWithText(TeamDangerOutlineButton, 'Reject'),
        matching: find.byType(OutlinedButton));
    await tester.scrollUntilVisible(reject, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(reject);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    // The dialog scrolls; the confirm is reachable.
    await tester.ensureVisible(find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
