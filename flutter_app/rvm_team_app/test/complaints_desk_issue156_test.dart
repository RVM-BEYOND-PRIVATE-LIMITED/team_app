// team_app #156, build plan step 28 (first group): the complaints and the
// student desk as template passes (kits team.complaints,
// team.complaint_thread, team.desk_home, team.link_phone,
// team.phone_changes, team.view_requests; the fee plan has no kit drawing,
// "needs design").
//
// What these pin, with the real strings and handlers:
// - Complaints: the kit's order (the filter chips, the complaints as rows
//   in one card, "Refresh" as the outline pill after them; nothing on the
//   app bar), no fade; an overdue reply in crimson, Reopened and Past 48h as
//   pills; a chip asks for its filter; Refresh and a pull reload; a row
//   opens its thread; the grey blocks before the answer; the error; empty.
// - The thread: the category as the h2, the messages, the reply sent
//   trimmed; "Resolve" (it was an app-bar icon) opens the kit dialog, whose
//   field lives through its closing fade (the #6dfeda0 pattern that
//   complaints_screens.dart:307 had): Cancel sends nothing, Resolve sends
//   the note.
// - Student desk: the queues as rows with their counts, "Not available
//   yet" not opening, Refresh after them; each queue opens its screen.
// - Link a phone: the kit's order, labels above the boxes, the one fade off
//   until an admission is picked; the checks; the link sent.
// - Phone changes and extra views: each request a card with the dark yes
//   and the outline Refuse (one fade per screen: none here); the note
//   dialog (desk_screens.dart:364's pattern) survives its closing fade and
//   sends the note; Grant one sends.
// - Fee plan: the labels above the boxes, the one fade, the plan sent.
// - Every screen at 320 x 568 at text x3, keyboard up and down, light and
//   dark: nothing overflows while scrolled through.

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/complaints/complaints_screens.dart';
import 'package:rvm_team_app/features/desk/desk_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/states.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'support/on_shell.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

ComplaintRow _complaint(String id,
        {bool overdueReply = false,
        bool overdueResolve = false,
        bool reopened = false}) =>
    ComplaintRow.tryParse({
      'id': id,
      'category': 'Category $id',
      'student_name': 'Student $id',
      'course': 'Course',
      'batch_name': 'Batch',
      'status': 'open',
      'reply_due_at': '2026-11-24T10:00:00Z',
      'resolve_due_at': '2026-11-26T10:00:00Z',
      'reply_overdue': overdueReply,
      'resolve_overdue': overdueResolve,
      'reopened': reopened,
    })!;

final _thread = ComplaintThread.fromJson({
  'complaint': {
    'id': 'c1',
    'category': 'Fees',
    'student_name': 'Student One',
    'course': 'Course',
    'batch_name': 'Batch',
    'status': 'open',
    'reopened': true,
  },
  'description': 'The receipt was not sent.',
  'messages': [
    {'id': 'm1', 'author': 'student', 'body': 'Please help.'},
    {'id': 'm2', 'author': 'staff', 'body': 'Looking into it.'},
  ],
})!;

const _queues = [
  DeskQueue(key: 'number_not_linked', count: 4, available: true),
  DeskQueue(key: 'phone_changes', count: 2, available: true),
  DeskQueue(key: 'view_requests', count: 1, available: true),
  DeskQueue(key: 'fee_plan_pending', count: 3, available: true),
  DeskQueue(key: 'complaints_open', count: 9, available: false),
];

final _phoneChange = PhoneChangeRequest.tryParse({
  'id': 'p1',
  'student_name': 'Student Phone',
  'old_phone_masked': '98XXXXXX01',
  'new_phone_masked': '97XXXXXX02',
})!;

final _viewRequest = ViewRequest.tryParse({
  'id': 'v1',
  'student_name': 'Student View',
  'video_title': 'Lesson 4',
  'views_used': 3,
})!;

final _candidate = LinkCandidate.tryParse({
  'student_id': 's9',
  'student_name': 'Student Link',
  'admission_number': 'ADM-9',
  'course': 'Course',
  'batch_name': 'Batch',
})!;

void main() {
  late _MockStage2 repo;

  setUp(() {
    repo = _MockStage2();
    when(() => repo.complaints(filter: any(named: 'filter')))
        .thenAnswer((i) async => [
              _complaint('1', overdueReply: true, reopened: true),
              _complaint('2', overdueResolve: true),
            ]);
    when(() => repo.complaint(any())).thenAnswer((_) async => _thread);
    when(() => repo.replyComplaint(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    when(() => repo.setComplaintStatus(any(),
        status: any(named: 'status'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.deskCounts()).thenAnswer((_) async => _queues);
    when(() => repo.linkRequests()).thenAnswer((_) async => [
          LinkRequest.tryParse({
            'id': 'r1',
            'student_name': 'Student Waiting',
            'admission_number': 'ADM-1',
          })!,
        ]);
    when(() => repo.linkCandidates(any()))
        .thenAnswer((_) async => [_candidate]);
    when(() => repo.linkStudent(
        admissionId: any(named: 'admissionId'),
        phone: any(named: 'phone'),
        reason: any(named: 'reason'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.phoneChanges()).thenAnswer((_) async => [_phoneChange]);
    when(() => repo.decidePhoneChange(any(),
        approve: any(named: 'approve'),
        reason: any(named: 'reason'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.viewRequests()).thenAnswer((_) async => [_viewRequest]);
    when(() => repo.decideViewRequest(any(),
        grant: any(named: 'grant'),
        note: any(named: 'note'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    when(() => repo.feePlanPending()).thenAnswer((_) async => [
          FeePlanPending.tryParse({
            'admission_id': 'a7',
            'admission_number': 'ADM-7',
            'student_name': 'Student Plan',
            'admission_channel': 'app',
          })!,
        ]);
    when(() => repo.setFeePlan(any(), any(), key: any(named: 'key')))
        .thenAnswer((_) async {});
    getIt.registerSingleton<TeamStage2Repository>(repo);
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

  /// Scrolls the screen's list to its end, checking for an exception (an
  /// overflow) at every step.
  Future<void> scrollThrough(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -150),
          warnIfMissed: false);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }

  /// No orange fade on the screen.
  void expectNoFade() => expect(find.byType(TeamFadeButton), findsNothing);

  /// The app bar carries the title and the back arrow only.
  void expectBareAppBar() => expect(
      find.descendant(
          of: find.byType(AppBar), matching: find.byType(IconButton)),
      findsNothing);

  double top(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

  // ── complaints ────────────────────────────────────────────────────────

  group('Complaints', () {
    testWidgets(
        'the kit order: chips, rows in one card, Refresh after; no fade',
        (tester) async {
      await pump(tester, const ComplaintsScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Complaints'), findsOneWidget);
      expectBareAppBar();
      expectNoFade();
      expect(find.byType(ChoiceChip), findsNWidgets(4));
      expect(find.byType(TeamListCard), findsOneWidget);
      expect(find.byType(TeamListRow), findsNWidgets(2));
      final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
      expect(refresh, findsOneWidget);
      expect(top(tester, find.text('Open')),
          lessThan(top(tester, find.text('Category 1'))));
      expect(
          top(tester, find.text('Category 2')), lessThan(top(tester, refresh)));
      // The pills, under the words.
      expect(find.widgetWithText(TeamPill, 'Reopened'), findsOneWidget);
      final past =
          tester.widget<TeamPill>(find.widgetWithText(TeamPill, 'Past 48h'));
      expect(past.tone, TeamPillTone.danger);
    });

    for (final dark in [false, true]) {
      testWidgets('${dark ? 'dark' : 'light'}: an overdue reply in crimson',
          (tester) async {
        final p = dark ? RvmPalette.dark : RvmPalette.light;
        await pump(tester, const ComplaintsScreen(), dark: dark);
        final overdue = find.textContaining('(overdue)');
        expect(overdue, findsOneWidget);
        expectReads(tester, overdue,
            roles: [p.danger], background: p.surface, min: 4.5);
        final ontime = find.textContaining('reply', findRichText: true).last;
        expect(drawnColor(tester, ontime), p.textMuted);
      });
    }

    testWidgets('a chip asks for its filter; Refresh and a pull reload',
        (tester) async {
      await pump(tester, const ComplaintsScreen());
      verify(() => repo.complaints(filter: 'open')).called(1);
      await tester.tap(find.text('Overdue'));
      await tester.pumpAndSettle();
      verify(() => repo.complaints(filter: 'overdue')).called(1);
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Refresh'));
      await tester.pumpAndSettle();
      verify(() => repo.complaints(filter: 'overdue')).called(1);
      await tester.fling(
          find.byType(Scrollable).first, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      verify(() => repo.complaints(filter: 'overdue')).called(1);
    });

    testWidgets('a row opens its thread', (tester) async {
      final router = GoRouter(initialLocation: '/complaints', routes: [
        GoRoute(
            path: '/complaints', builder: (_, __) => const ComplaintsScreen()),
        GoRoute(
            path: '/complaints/:id', builder: (_, s) => Text('at ${s.uri}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(
          MaterialApp.router(theme: RvmTheme.light(), routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Category 2'));
      await tester.pumpAndSettle();
      expect(find.text('at /complaints/2'), findsOneWidget);
    });

    testWidgets('grey blocks before the answer, then the rows', (tester) async {
      await pump(tester, const ComplaintsScreen(), settle: false);
      expect(find.byType(AppLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('No complaints in open.'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(AppLoading), findsNothing);
    });

    testWidgets('the error with Retry; empty', (tester) async {
      var fail = true;
      when(() => repo.complaints(filter: any(named: 'filter')))
          .thenAnswer((_) async {
        if (fail) throw const ServerFailure('The server is down.');
        return const [];
      });
      await pump(tester, const ComplaintsScreen());
      expect(find.text('The server is down.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No complaints in open.'), findsOneWidget);
    });
  });

  group('Complaint thread', () {
    testWidgets('the kit order; Resolve left the app bar; no fade',
        (tester) async {
      await pump(tester, const ComplaintThreadScreen(id: 'c1'));
      expect(tester.takeException(), isNull);
      expectBareAppBar();
      expectNoFade();
      final title =
          tester.widget<TeamFitText>(find.widgetWithText(TeamFitText, 'Fees'));
      expect(title.style?.fontSize, RvmType.h2.fontSize);
      expect(find.text('Reopened'), findsOneWidget);
      expect(find.text('The receipt was not sent.'), findsOneWidget);
      expect(find.text('STUDENT'), findsOneWidget);
      expect(find.text('Looking into it.'), findsOneWidget);
      final box = find.byType(TextField);
      final send = find.byTooltip('Send');
      final resolve = find.widgetWithText(TeamOutlineButton, 'Resolve');
      expect(top(tester, find.text('Looking into it.')),
          lessThan(top(tester, box)));
      expect(top(tester, box), lessThan(top(tester, send)));
      expect(top(tester, send), lessThan(top(tester, resolve)));
      expect(tester.getSize(send).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a reply is sent trimmed and the thread reloads',
        (tester) async {
      await pump(tester, const ComplaintThreadScreen(id: 'c1'));
      await tester.enterText(find.byType(TextField), '  We sent it again.  ');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      verify(() => repo.replyComplaint('c1', 'We sent it again.',
          key: any(named: 'key'))).called(1);
      verify(() => repo.complaint('c1')).called(2);
    });

    testWidgets(
        'Resolve: the dialog keeps its field through its closing fade; '
        'Cancel sends nothing, Resolve sends the note', (tester) async {
      await pump(tester, const ComplaintThreadScreen(id: 'c1'));
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Resolve'));
      await tester.pumpAndSettle();
      expect(find.text('Resolve with a note'), findsOneWidget);
      expect(find.text('What was done?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      verifyNever(() => repo.setComplaintStatus(any(),
          status: any(named: 'status'),
          note: any(named: 'note'),
          key: any(named: 'key')));

      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Resolve'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          '  Receipt re-sent  ');
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Resolve'));
      // The closing fade draws the field: it must still be alive.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      verify(() => repo.setComplaintStatus('c1',
          status: 'resolved',
          note: 'Receipt re-sent',
          key: any(named: 'key'))).called(1);
      expect(find.text('Complaint resolved.'), findsOneWidget);
    });

    testWidgets('a reply that fails shows the reason in crimson',
        (tester) async {
      when(() => repo.replyComplaint(any(), any(), key: any(named: 'key')))
          .thenThrow(const ServerFailure('Could not send.'));
      await pump(tester, const ComplaintThreadScreen(id: 'c1'));
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expectReads(tester, find.text('Could not send.'),
          roles: [RvmPalette.light.danger],
          background: RvmPalette.light.bg,
          min: 4.5);
    });
  });

  // ── the student desk ──────────────────────────────────────────────────

  group('Student desk', () {
    testWidgets('the queues as rows with counts; Refresh after; no fade',
        (tester) async {
      await pump(tester, const DeskHomeScreen());
      expect(tester.takeException(), isNull);
      expectBareAppBar();
      expectNoFade();
      expect(find.byType(TeamListCard), findsOneWidget);
      expect(find.byType(TeamListRow), findsNWidgets(5));
      expect(find.text('Number not linked'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Not available yet'), findsOneWidget);
      final refresh = find.widgetWithText(TeamOutlineButton, 'Refresh');
      expect(top(tester, find.text('Open complaints')),
          lessThan(top(tester, refresh)));
      // A queue that does not open: no chevron, no tap.
      final closed = tester.widget<TeamListRow>(find.ancestor(
          of: find.text('Open complaints'),
          matching: find.byType(TeamListRow)));
      expect(closed.onTap, isNull);
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      verify(() => repo.deskCounts()).called(2);
    });

    for (final (queue, title) in [
      ('Number not linked', 'Link a phone'),
      ('Phone change requests', 'Phone changes'),
      ('Extra view requests', 'Extra views'),
      ('Waiting for a fee plan', 'Fee plan'),
    ]) {
      testWidgets('$queue opens $title', (tester) async {
        await pump(tester, const DeskHomeScreen());
        await tester.tap(find.text(queue));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, title), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Link a phone', () {
    testWidgets('the kit order; one fade, off until an admission is picked',
        (tester) async {
      await pump(tester, const LinkPhoneScreen());
      expect(find.text('Waiting to be linked'), findsOneWidget);
      expect(find.text('Name, admission number or phone'), findsOneWidget);
      expect(find.byType(TeamFadeButton), findsOneWidget);
      final fade = find.widgetWithText(TeamFadeButton, 'Link this phone');
      expect(tester.widget<TeamFadeButton>(fade).onPressed, isNull);
      final search = find.text('Name, admission number or phone');
      final findButton =
          find.widgetWithText(TeamOutlineButton, 'Find admission');
      expect(top(tester, search), lessThan(top(tester, findButton)));
      expect(top(tester, findButton),
          lessThan(top(tester, find.text('Student number'))));
      expect(top(tester, find.text('Enter it again')),
          lessThan(top(tester, fade)));

      await tester.enterText(find.byType(TextField).first, 'Student');
      await tester.tap(findButton);
      await tester.pumpAndSettle();
      verify(() => repo.linkCandidates('Student')).called(1);
      await tester.tap(find.text('Student Link'));
      await tester.pump();
      expect(tester.widget<TeamFadeButton>(fade).onPressed, isNotNull);
      expect(
          tester.getSemantics(find.text('Student Link')),
          matchesSemantics(
            isButton: true,
            hasTapAction: true,
            hasFocusAction: true,
            isFocusable: true,
            hasCheckedState: true,
            isChecked: true,
            isInMutuallyExclusiveGroup: true,
            label: 'Student Link\nADM-9 · Course · Batch',
          ));
    });

    testWidgets('a waiting request fills the search and finds it',
        (tester) async {
      await pump(tester, const LinkPhoneScreen());
      await tester.tap(find.text('Student Waiting'));
      await tester.pumpAndSettle();
      verify(() => repo.linkCandidates('ADM-1')).called(1);
    });

    testWidgets('the checks, then the link is sent', (tester) async {
      await pump(tester, const LinkPhoneScreen());
      await tester
          .tap(find.widgetWithText(TeamOutlineButton, 'Find admission'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student Link'));
      await tester.pump();
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(1), '98765');
      await tester.tap(find.text('Link this phone'));
      await tester.pump();
      expect(find.text('Enter the full ten-digit number.'), findsOneWidget);
      await tester.enterText(fields.at(1), '9876543210');
      await tester.enterText(fields.at(2), '9876543211');
      await tester.tap(find.text('Link this phone'));
      await tester.pump();
      expect(find.text('The two numbers do not match.'), findsOneWidget);
      await tester.enterText(fields.at(2), '9876543210');
      await tester.tap(find.text('Link this phone'));
      await tester.pumpAndSettle();
      verify(() => repo.linkStudent(
          admissionId: 's9',
          phone: '9876543210',
          reason: 'Linked from the Team app',
          key: any(named: 'key'))).called(1);
    });
  });

  group('Phone changes and extra views', () {
    testWidgets('a request: the dark yes and the outline Refuse, no fade',
        (tester) async {
      await pump(tester, const PhoneChangesScreen());
      expectNoFade();
      expect(find.text('Student Phone'), findsOneWidget);
      expect(find.text('98XXXXXX01 → 97XXXXXX02'), findsOneWidget);
      expect(find.widgetWithText(TeamDarkButton, 'Approve'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'Refuse'), findsOneWidget);
    });

    for (final approve in [true, false]) {
      testWidgets(
          '${approve ? 'Approve' : 'Refuse'}: the note dialog lives through '
          'its closing fade and the note is sent', (tester) async {
        await pump(tester, const PhoneChangesScreen());
        await tester.tap(find.text(approve ? 'Approve' : 'Refuse'));
        await tester.pumpAndSettle();
        expect(find.text(approve ? 'Approve with a note' : 'Why refuse?'),
            findsOneWidget);
        expect(find.text('Note'), findsOneWidget);
        await tester.enterText(
            find.descendant(
                of: find.byType(AlertDialog), matching: find.byType(TextField)),
            ' Checked with the parent ');
        await tester.tap(find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(
                TeamDarkButton, approve ? 'Approve' : 'Refuse')));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          expect(tester.takeException(), isNull);
        }
        await tester.pumpAndSettle();
        verify(() => repo.decidePhoneChange('p1',
            approve: approve,
            reason: 'Checked with the parent',
            key: any(named: 'key'))).called(1);
        verify(() => repo.phoneChanges()).called(2);
      });
    }

    testWidgets('a note under three letters sends nothing', (tester) async {
      await pump(tester, const PhoneChangesScreen());
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'ok');
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TeamDarkButton, 'Approve')));
      await tester.pumpAndSettle();
      verifyNever(() => repo.decidePhoneChange(any(),
          approve: any(named: 'approve'),
          reason: any(named: 'reason'),
          key: any(named: 'key')));
    });

    testWidgets('Grant one and Refuse are sent', (tester) async {
      await pump(tester, const ViewRequestsScreen());
      expectNoFade();
      expect(find.text('Lesson 4 · 3 views used'), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamDarkButton, 'Grant one'));
      await tester.pumpAndSettle();
      verify(() => repo.decideViewRequest('v1',
          grant: true,
          note: 'Granted from the Team app',
          key: any(named: 'key'))).called(1);
      await tester.tap(find.widgetWithText(TeamOutlineButton, 'Refuse'));
      await tester.pumpAndSettle();
      verify(() => repo.decideViewRequest('v1',
          grant: false,
          note: 'Refused in the Team app',
          key: any(named: 'key'))).called(1);
    });
  });

  group('Fee plan (needs design)', () {
    testWidgets('labels above the boxes, one fade, the plan is sent',
        (tester) async {
      await pump(tester, const FeePlanScreen());
      expect(find.text('Waiting for a plan'), findsOneWidget);
      for (final label in [
        'Admission id',
        'Total fee (₹)',
        'Instalments',
        'First instalment due',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.byType(TeamFadeButton), findsOneWidget);
      await tester.tap(find.text('Student Plan'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(1), '9000');
      await tester.tap(find.text('Save fee plan'));
      await tester.pumpAndSettle();
      final captured = verify(
              () => repo.setFeePlan('a7', captureAny(), key: any(named: 'key')))
          .captured
          .single as List<Map<String, dynamic>>;
      expect(captured.map((i) => i['amount']), [3000, 3000, 3000]);
    });
  });

  // ── the small phone ───────────────────────────────────────────────────

  group('320 x 568 at text x3', () {
    final screens = <String, Widget Function()>{
      'complaints': () => const ComplaintsScreen(),
      'thread': () => const ComplaintThreadScreen(id: 'c1'),
      'desk': () => const DeskHomeScreen(),
      'link': () => const LinkPhoneScreen(),
      'phone changes': () => const PhoneChangesScreen(),
      'views': () => const ViewRequestsScreen(),
      'fee plan': () => const FeePlanScreen(),
    };
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      for (final dark in [false, true]) {
        for (final keyboard in [0.0, 300.0]) {
          testWidgets(
              '$name, ${dark ? 'dark' : 'light'}, keyboard ${keyboard > 0 ? 'up' : 'down'}',
              (tester) async {
            await pump(tester, screen(),
                dark: dark,
                size: const Size(320, 568),
                text: 3,
                keyboard: keyboard);
            expect(tester.takeException(), isNull);
            await scrollThrough(tester);
          });
        }
      }
    }

    testWidgets('the thread at x3 with the keyboard up: Resolve is reachable',
        (tester) async {
      await pump(tester, const ComplaintThreadScreen(id: 'c1'),
          size: const Size(320, 568), text: 3, keyboard: 300);
      await tester.scrollUntilVisible(
          find.widgetWithText(TeamOutlineButton, 'Resolve'), 100,
          scrollable: find.byType(Scrollable).first);
      final button = find.widgetWithText(TeamOutlineButton, 'Resolve');
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    });

    testWidgets('the note dialog at x3 with the keyboard up', (tester) async {
      await pump(tester, const PhoneChangesScreen(),
          size: const Size(320, 568), text: 3, keyboard: 300);
      await tester.scrollUntilVisible(find.text('Approve'), 100,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  });
}
