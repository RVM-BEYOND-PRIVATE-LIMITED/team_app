// Pack 06 · Placement backend adoption (#784 items 31-43).
//
// The old phone test pins the screens when only the Stage 2 lists are in the
// build. This one registers the Scheduler Dio and pins the Pack 06 shapes:
// today-so-far and the counts, the server's next company, server-side search
// with another caller read-only, the company detail/call trail/verified
// students, the verification detail and approve pre-check, and the Head's
// caller view with its reminder. The models are pinned on their own too.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:core_ui/core_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/data/repositories/team_stage2_repository.dart';
import 'package:rvm_team_app/domain/models.dart';
import 'package:rvm_team_app/domain/team_placement_models.dart';
import 'package:rvm_team_app/domain/team_stage2_models.dart';
import 'package:rvm_team_app/features/placement/placement_company_screens.dart';
import 'package:rvm_team_app/features/placement/placement_screens.dart';
import 'package:rvm_team_app/injection.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

class _MockStage2 extends Mock implements TeamStage2Repository {}

TeamAccess get _access => TeamAccess.fromJson({
      'punched_in': true,
      'on_shift': true,
      'employee': {'full_name': 'Ritika'},
      'device': {'status': 'bound'},
      'session': {'live': true},
      'modules': [
        {'key': 'placement'}
      ],
    });

PlacementFollowup _followup(String id, String name,
        {bool mine = true, String? owner}) =>
    PlacementFollowup.tryParse({
      'entry_id': id,
      'company_name': name,
      'phone_masked': '98XXXXXX01',
      'status': 'in_progress',
      'next_follow_up_on': '2026-11-20',
      'last_call_outcome': 'connected',
      'latest_remark': 'Call after lunch.',
      'is_mine': mine,
      if (owner != null) 'owner_name': owner,
    })!;

PlacementVerification _proof(String id, String student) =>
    PlacementVerification.tryParse({
      'id': id,
      'student_name': student,
      'company': 'Kaveriya Precision Tools',
      'role': 'VMC operator',
      'source': 'student',
      'created_at': '2026-11-22',
      'age_days': 3,
      'flagged': false,
      'status': 'pending',
      'has_proof': true,
      'student_call': '2026-11-28T10:00:00Z',
      'company_call': '2026-11-30T10:00:00Z',
    })!;

ResponseBody _json(Object? body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _Host implements HttpClientAdapter {
  _Host(this.answer);
  final FutureOr<ResponseBody> Function(RequestOptions o) answer;
  final List<RequestOptions> seen = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    return answer(options);
  }

  @override
  void close({bool force = false}) {}
}

Dio _dio(HttpClientAdapter host) =>
    Dio(BaseOptions(baseUrl: 'https://scheduler.test/api'))
      ..httpClientAdapter = host;

Map<String, Object?> _summary() => {
      'admin_id': 'adm-1',
      'is_head': false,
      'scheduler': {
        'calls_today': 7,
        'connected_today': 5,
        'converted_today': 2,
      },
      'today_so_far': {
        'calls': 7,
        'connected': 5,
        'converted': 2,
        'proofs_approved': 3,
      },
      'followups': {
        'available': true,
        'today': 4,
        'overdue': 2,
        'upcoming': 6,
        'new_today': 1,
        'total_open': 12,
      },
      'proofs': {
        'available': true,
        'verify_days': 14,
        'open': 5,
        'late': 1,
        'waiting_for_student': 2,
        'approved_today': 3,
        'rejected_today': 0,
      },
      'campus': {'available': true, 'partial': false},
    };

Map<String, Object?> _next() => {
      'admin_id': 'adm-1',
      'tab': 'overdue',
      'bucket': 'overdue',
      'row': {
        'entry_id': 'e9',
        'company_name': 'Oldest Tools',
        'phone_masked': '98XXXXXX09',
        'status': 'in_progress',
        'next_follow_up_on': '2026-11-15',
      },
      'remaining': {'overdue': 2, 'today': 1, 'new': 3},
      'total': 6,
    };

Map<String, Object?> _companyDetail() => {
      'entry_id': 'e1',
      'company_name': 'Kaveriya Precision Tools',
      'city': 'Faridabad',
      'turnover_band': 'Medium',
      'contact_person': 'Mr. R. Bansal',
      'contact_role': 'HR manager',
      'phone_masked': '98XXXXXX01',
      'status': 'in_progress',
      'next_follow_up_on': '2026-11-20',
      'last_call_outcome': 'connected',
      'latest_remark': 'Wants three VMC operators.',
      'allotted_admin_id': 'adm-2',
      'owner': {'admin_id': 'adm-2', 'name': 'Sonam', 'is_head': false},
      'is_mine': false,
      'read_only': true,
      'can_work': false,
      'call_count': 2,
      'calls_source': 'campus',
      'last_call': {
        'call_id': 'c2',
        'at': '2026-11-30T10:00:00Z',
        'outcome': 'connected',
        'status': 'in_progress',
        'remark': 'Wants three VMC operators.',
        'openings_roles': ['VMC', 'Quality'],
        'openings_count': 3,
        'spoke_to': 'Mr. Bansal',
      },
      'calls': [
        {
          'call_id': 'c2',
          'at': '2026-11-30T10:00:00Z',
          'outcome': 'connected',
          'status': 'in_progress',
          'remark': 'Wants three VMC operators.',
          'openings_roles': ['VMC', 'Quality'],
          'openings_count': 3,
          'spoke_to': 'Mr. Bansal',
        },
        {
          'call_id': 'c1',
          'at': '2026-11-25T10:00:00Z',
          'outcome': 'not_connected',
          'status': 'in_progress',
          'not_connected_reason': 'busy',
        },
      ],
      'verified_students': {
        'company': 'Kaveriya Precision Tools',
        'count': 6,
        'students': [
          {
            'proof_id': 'proof:1',
            'student_name': 'Amit Verma',
            'role': 'VMC operator',
            'status': 'paid',
            'joining_date': '2026-11-02',
            'payout_status': 'paid',
          },
        ],
      },
    };

Map<String, Object?> _verificationDetail() => {
      'task': {
        'id': 'v1',
        'student_name': 'Amit Verma',
        'company': 'Kaveriya Precision Tools',
        'role': 'VMC operator',
        'source': 'proof',
        'created_at': '2026-11-22T06:00:00Z',
        'age_days': 3,
        'status': 'pending',
      },
      'proof': {
        'available': true,
        'status': 'submitted',
        'salary_paise': 2100000,
        'joining_date': '2026-11-02',
        'sent_at': '2026-11-22T06:00:00Z',
        'letter': {
          'content_type': 'application/pdf',
          'uploaded': true,
          'inline': true,
          'download_allowed': false,
        },
      },
      'calls': [
        {
          'at': '2026-11-28T10:00:00Z',
          'kind': 'student',
          'outcome': 'confirmed',
          'note': 'Joined 2 Nov, still working.',
          'joined_status': 'still_working',
          'testimonial_status': 'will_send',
        },
      ],
      'retries': [
        {
          'id': 'r1',
          'kind': 'company',
          'retry_at': '2026-12-01T04:30:00Z',
        }
      ],
      'approve_precheck': {
        'can_approve': false,
        'student_called': true,
        'company_called': false,
        'reasons': ['COMPANY_CALL_REQUIRED'],
      },
      'approve_check': {
        'can_approve': false,
        'letter_present': true,
        'proof_status': 'submitted',
        'student_called': true,
        'company_called': false,
        'already_rewarded': false,
        'reasons': ['COMPANY_CALL_REQUIRED'],
        'server_authoritative': true,
      },
      'payout': null,
      'payout_summary': {
        'available': false,
        'note': 'Only the provider kind and the last 4 characters are stored.',
      },
      'already_rewarded': false,
      'testimonial': {
        'available': true,
        'text': 'Joined 2 Nov, still working.',
        'video_status': 'will_send',
        'joined_status': 'still_working',
      },
      'marketing_consent': {
        'available': true,
        'granted': true,
        'text_version': 'v2',
      },
    };

Map<String, Object?> _callers() => {
      'as_of': '2026-12-01',
      'daily_target': 30,
      'callers': [
        {
          'employee_id': 'emp1',
          'name': 'Ritika',
          'campus_admin_id': 'adm-1',
          'is_head': false,
          'active': true,
          'calls_today': 12,
          'connected_today': 8,
          'converted_today': 2,
          'assigned': 40,
          'due_today': 9,
          'overdue': 3,
          'daily_target': 30,
          'calls_left': 18,
          'campus_available': true,
        },
      ],
      'calls_source': 'scheduler_audit',
    };

void main() {
  late _MockStage2 repo;
  late _Host host;
  late List<RequestOptions> seen;

  setUp(() {
    repo = _MockStage2();
    when(() => repo.accessSafe())
        .thenAnswer((_) async => (data: _access, failure: null));
    when(() => repo.companyFollowups(tab: any(named: 'tab')))
        .thenAnswer((_) async => [_followup('e1', 'Kaveriya Precision Tools')]);
    when(() => repo.verifications(status: any(named: 'status'))).thenAnswer(
        (i) async => i.namedArguments[#status] == 'pending'
            ? [_proof('v1', 'Amit Verma')]
            : const <PlacementVerification>[]);
    when(() => repo.recordCompanyCall(any(),
        outcome: any(named: 'outcome'),
        status: any(named: 'status'),
        inProgressState: any(named: 'inProgressState'),
        nextFollowUpOn: any(named: 'nextFollowUpOn'),
        remark: any(named: 'remark'),
        key: any(named: 'key'))).thenAnswer((_) async {});
    host = _Host((o) {
      final path = o.path;
      if (path.endsWith('/placement/summary')) return _json(_summary());
      if (path.endsWith('/placement/next')) return _json(_next());
      if (path.endsWith('/company-followups/counts')) {
        return _json({
          'available': true,
          'today': 4,
          'overdue': 2,
          'upcoming': 6,
          'new_today': 1,
          'total_open': 12,
        });
      }
      if (path.endsWith('/verifications/counts')) {
        return _json({
          'available': true,
          'open': 5,
          'late': 1,
          'waiting_for_student': 2,
          'approved_today': 3,
        });
      }
      if (path.endsWith('/company-followups/search')) {
        return _json({
          'q': 'kaveri',
          'scope': 'team',
          'rows': [
            {
              'entry_id': 'e2',
              'company_name': 'Kaveriya Tools',
              'phone_masked': '98XXXXXX02',
              'status': 'in_progress',
              'city': 'Faridabad',
              'owner_name': 'Sonam',
              'is_mine': false,
              'read_only': true,
              'can_work': false,
            }
          ],
        });
      }
      if (path.endsWith('/verified-students')) {
        return _json({
          'entry_id': 'e1',
          'company': 'Kaveriya Precision Tools',
          'count': 6,
          'students': [
            {
              'proof_id': 'proof:1',
              'student_name': 'Amit Verma',
              'role': 'VMC operator',
              'status': 'paid',
              'joining_date': '2026-11-02',
            }
          ],
        });
      }
      if (path.endsWith('/company-followups/e1')) {
        return _json(_companyDetail());
      }
      if (path.endsWith('/verifications/v1/letter')) {
        return _json({
          'task': 'v1',
          'company': 'Kaveriya Precision Tools',
          'content_type': 'image/png',
          'url': 'https://signed.test/letter.png',
          'inline': true,
          'download_allowed': false,
          'screenshot_protection': {
            'enforced_by_app': true,
            'app_must_set': 'FLAG_SECURE',
          },
        });
      }
      if (path.endsWith('/verifications/v1')) {
        return _json(_verificationDetail());
      }
      if (path.endsWith('/placement/callers')) return _json(_callers());
      if (path.endsWith('/callers/emp1/remind')) {
        return _json({
          'sent': true,
          'employee_id': 'emp1',
          'name': 'Ritika',
          'overdue': 3,
          'push': 'queued',
        });
      }
      if (path.endsWith('/company-followups/e1/calls')) {
        return _json({'entry_id': 'e1', 'call_id': 'c3'});
      }
      return _json({});
    });
    seen = host.seen;
    getIt.registerSingleton<TeamStage2Repository>(repo);
    getIt.registerSingleton<Dio>(_dio(host));
  });

  tearDown(() => getIt.reset());

  Future<void> pump(WidgetTester tester, Widget screen,
      {Size size = const Size(390, 1600), bool settle = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: RvmTheme.light(),
      home: screen,
    ));
    if (settle) await tester.pumpAndSettle();
  }

  group('models parse the Pack 06 shapes', () {
    test('summary carries today so far and both count groups', () {
      final s = PlacementSummary.tryParse(_summary())!;
      expect(s.todaySoFar?.calls, 7);
      expect(s.todaySoFar?.proofsApproved, 3);
      expect(s.followups?.overdue, 2);
      expect(s.proofs?.late, 1);
    });

    test('company detail carries owner, read-only, calls and students', () {
      final c = PlacementCompanyDetail.tryParse(_companyDetail())!;
      expect(c.owner?.name, 'Sonam');
      expect(c.readOnly, isTrue);
      expect(c.lastCall?.openingsCount, 3);
      expect(c.calls.first.openingsRoles, contains('VMC'));
      expect(c.calls.last.notConnectedReason, 'busy');
      expect(c.verifiedStudents?.count, 6);
    });

    test('next company keeps its bucket and remaining counts', () {
      final n = PlacementNextCompany.tryParse(_next())!;
      expect(n.bucket, 'overdue');
      expect(n.remaining?.newToday, 3);
      expect(n.row?.companyName, 'Oldest Tools');
    });

    test('verification detail carries the pre-check reasons and consent', () {
      final d = PlacementVerificationDetail.tryParse(_verificationDetail())!;
      expect(d.approveCheck?.canApprove, isFalse);
      expect(d.approveCheck?.reasons, ['COMPANY_CALL_REQUIRED']);
      expect(d.proof?.salaryPaise, 2100000);
      expect(d.marketingConsent?.granted, isTrue);
      expect(d.retries.single.kind, 'company');
    });

    test('callers carry the target and Campus workload', () {
      final c = PlacementCallers.tryParse(_callers())!;
      expect(c.callers.single.callsLeft, 18);
      expect(c.callers.single.overdue, 3);
      expect(c.dailyTarget, 30);
    });

    test('a priority task opens its entity and falls back to an in-app path',
        () {
      final task = PriorityTask.fromJson({
        'id': 't1',
        'title': 'Open the proof',
        'entity_type': 'placement_proof',
        'entity_id': 'proof:123',
        'link': '/placement/verifications/proof:123',
        'link_type': 'in_app',
        'link_label': 'Open the proof',
      });
      expect(priorityTaskAppRoute(task), '/placement/verify/proof:123');
      final company = PriorityTask.fromJson({
        'id': 't2',
        'title': 'Call the company',
        'entity_type': 'placement_company',
        'entity_id': 'e1',
      });
      expect(priorityTaskAppRoute(company), '/placement/company/e1');
    });
  });

  group('the screens read the Pack 06 routes', () {
    testWidgets('home shows today so far and the server next company',
        (tester) async {
      await pump(tester, const PlacementHomeScreen());
      expect(find.text('Today so far'), findsOneWidget);
      expect(find.text('Calls'), findsOneWidget);
      expect(find.text('Proofs approved'), findsOneWidget);
      expect(find.text('Oldest Tools'), findsOneWidget);
      expect(find.textContaining('2 overdue · 1 called today · 3 new'),
          findsOneWidget);
      expect(seen.any((o) => o.path.endsWith('/placement/summary')), isTrue);
      expect(seen.any((o) => o.path.endsWith('/placement/next')), isTrue);
    });

    testWidgets('follow-ups and proofs use the standalone counts',
        (tester) async {
      await pump(tester, const PlacementFollowupsScreen());
      expect(find.widgetWithText(ChoiceChip, 'Overdue 2'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Today 4'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Coming up 6'), findsOneWidget);
      await pump(tester, const PlacementProofsScreen());
      expect(find.widgetWithText(ChoiceChip, 'Due 4'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Past 14 days 1'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Waiting for student 2'),
          findsOneWidget);
    });

    testWidgets('search is the server\'s and another caller is read-only',
        (tester) async {
      await pump(tester, const PlacementFollowupsScreen(openSearch: true));
      await tester.enterText(find.byType(TextField), 'kaveri');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(seen.any((o) => o.path.endsWith('/company-followups/search')),
          isTrue);
      expect(find.text('Kaveriya Tools'), findsOneWidget);
      expect(find.textContaining('allotted to Sonam'), findsOneWidget);
      expect(find.textContaining('98XXXXXX02'), findsOneWidget);
    });

    testWidgets('company shows owner, call trail and verified students',
        (tester) async {
      final f = _followup('e1', 'Kaveriya Precision Tools', mine: false);
      await pump(tester, PlacementCompanyScreen(id: 'e1', initial: f));
      expect(find.textContaining('Sonam'), findsWidgets);
      expect(find.text('Campus call log'), findsOneWidget);
      expect(find.textContaining('Openings: VMC, Quality'), findsOneWidget);
      expect(find.textContaining('Why not: busy'), findsOneWidget);
      expect(find.text('RVM students here'), findsOneWidget);
      expect(find.textContaining('Amit Verma'), findsOneWidget);
      expect(find.widgetWithText(TeamOutlineButton, 'View all 6 students'),
          findsOneWidget);
    });

    testWidgets('verification shows payout, consent and every missing reason',
        (tester) async {
      await pump(tester, const PlacementVerifyScreen(id: 'v1'));
      expect(find.text('What is still missing'), findsOneWidget);
      expect(find.textContaining('The company has not been called yet.'),
          findsOneWidget);
      expect(find.textContaining('Marketing use of his story: Granted'),
          findsOneWidget);
      final approve = tester.widget<TeamFadeButton>(
          find.widgetWithText(TeamFadeButton, 'Approve'));
      expect(approve.onPressed, isNull);
    });

    testWidgets('the Head sees each caller and can remind', (tester) async {
      await pump(tester, const PlacementHopHomeScreen());
      expect(find.text('Ritika'), findsOneWidget);
      expect(find.textContaining('18 calls left'), findsOneWidget);
      expect(find.textContaining('40 assigned · 3 overdue'), findsOneWidget);
      await tester.tap(find.widgetWithText(TeamTextButton, 'Remind'));
      await tester.pumpAndSettle();
      expect(seen.any((o) => o.path.endsWith('/callers/emp1/remind')), isTrue);
      expect(find.textContaining('Reminder queued for Ritika'), findsOneWidget);
    });
  });
}
