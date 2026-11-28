// The 28 Nov field-review fixes' server binding: the lead remark edit
// (PATCH /crm/leads/:id) and the caller's /crm/me capabilities that decide
// "Transfer to me" and who may edit a lead.
//
// The UI half is pinned in crm_lead_issue156_test.dart; these tests pin the
// exact path and body the Scheduler receives, and that the CRM module asks for
// /crm/me only once the module is open.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rvm_team_app/bloc/crm_module_bloc.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';
import 'package:rvm_team_app/data/repositories/crm_repository.dart';
import 'package:rvm_team_app/domain/crm_models.dart';
import 'package:rvm_team_app/features/crm/bloc/crm_blocs.dart';

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _MockCrmRepository extends Mock implements CrmRepository {}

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

CrmRemoteDataSource _source(_Host host) {
  final dio = Dio(BaseOptions(
    baseUrl: 'https://scheduler.test/api',
    validateStatus: (s) => s != null && s >= 200 && s < 300,
  ))
    ..httpClientAdapter = host;
  return CrmRemoteDataSource(dio);
}

Map<String, Object?> _leadReply({String remark = 'Call back at 6.'}) => {
      'id': 501,
      'name': 'Lead One',
      'phone_masked': '98XXXXXX41',
      'campaign': {'id': 1, 'name': 'Enquiries'},
      'stage': {'id': 3, 'name': 'In progress', 'kind': 'in_progress'},
      'tag': null,
      'owner': {'user_id': 'me-1', 'name': 'Caller'},
      'status': 'open',
      'next_followup_at': null,
      'attempts': 1,
      'last_contact_at': null,
      'latest_remark': remark,
      'source': 'meta',
      'alt_phone_masked': null,
      'props': const {},
      'source_detail': const {},
      'created_at': null,
      'assigned_at': null,
      'whatsapp_opt_out': false,
      'referrer_lead_id': null,
      'open_call_id': null,
    };

const _openModule = CrmModule(
  enabled: true,
  level: 'counsellor',
  winbackVisible: false,
  winbackCanManage: false,
  tabs: ['leads'],
  defaultTab: 'leads',
);

const _me = CrmMe(
  userId: 'me-1',
  name: 'Caller',
  level: 'counsellor',
  capabilities: {'self_transfer', 'reallot'},
  allCampaigns: false,
  onBreak: false,
  openCallId: null,
);

void main() {
  group('PATCH /crm/leads/:id', () {
    test('sends only the fields the edit holds, with the remark trimmed',
        () async {
      final host = _Host((_) => _json(_leadReply()));

      final detail = await _source(host).updateLead(
        501,
        name: 'Lead One',
        props: const {'Qualification': 'ITI'},
        remark: '  Call back at 6.  ',
      );

      expect(host.seen.single.method, 'PATCH');
      expect(host.seen.single.uri.toString(),
          'https://scheduler.test/api/crm/leads/501');
      expect(host.seen.single.data, {
        'name': 'Lead One',
        'props': {'Qualification': 'ITI'},
        'remark': 'Call back at 6.',
      });
      expect(detail.summary.latestRemark, 'Call back at 6.');
      expect(detail.summary.ownerId, 'me-1');
    });

    test('a remark-only edit sends the remark alone', () async {
      final host = _Host((_) => _json(_leadReply()));

      final detail =
          await _source(host).updateLead(501, remark: 'Call back at 6.');

      expect(host.seen.single.data, {'remark': 'Call back at 6.'});
      expect(detail.summary.id, 501);
    });

    test('an answer that is not a lead is a ParseFailure, not a crash',
        () async {
      final host = _Host((_) => _json({'ok': true}));

      await expectLater(
          _source(host).updateLead(501, remark: 'Call back at 6.'),
          throwsA(isA<Exception>()));
    });
  });


  group('CrmCalendarBloc follow-up range', () {
    test('asks from Monday through 31 days later, not just this week',
        () async {
      final repo = _MockCrmRepository();
      DateTime? from;
      DateTime? to;
      when(() => repo.followups(
            from: any(named: 'from'),
            to: any(named: 'to'),
          )).thenAnswer((invocation) async {
        from = invocation.namedArguments[#from] as DateTime;
        to = invocation.namedArguments[#to] as DateTime;
        return const <CrmFollowup>[];
      });
      final bloc = CrmCalendarBloc(repo);
      addTearDown(bloc.close);

      final answered =
          bloc.stream.firstWhere((state) => state.answered);
      bloc.add(const CrmCalendarLoadRequested());
      await answered;

      expect(from, isNotNull);
      expect(to, isNotNull);
      expect(from!.weekday, DateTime.monday);
      expect(to!.difference(from!).inDays, 31);
      expect(to!.isAfter(DateTime.now()), isTrue);
    });
  });
  group('CrmModuleBloc /crm/me', () {
    test('asks /crm/me once the module is open, and keeps its answer',
        () async {
      var asks = 0;
      final bloc = CrmModuleBloc(
        () async => _openModule,
        loadMe: () async {
          asks++;
          return _me;
        },
      );
      addTearDown(bloc.close);

      final ready = bloc.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);
      bloc.add(const CrmModuleLoadRequested());
      final state = await ready;

      expect(asks, 1);
      expect(state.module, _openModule);
      expect(state.me?.userId, 'me-1');
      expect(state.me?.can('self_transfer'), isTrue);
    });

    test('asks nothing when the module is closed', () async {
      var asks = 0;
      final bloc = CrmModuleBloc(
        () async => const CrmModule(
          enabled: false,
          level: null,
          winbackVisible: false,
          winbackCanManage: false,
          tabs: [],
          defaultTab: null,
        ),
        loadMe: () async {
          asks++;
          return _me;
        },
      );
      addTearDown(bloc.close);

      final ready = bloc.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);
      bloc.add(const CrmModuleLoadRequested());
      final state = await ready;

      expect(asks, 0);
      expect(state.me, isNull);
    });

    test('a failed /crm/me leaves the caller unknown, not the module off',
        () async {
      final bloc = CrmModuleBloc(
        () async => _openModule,
        loadMe: () async => throw StateError('offline'),
      );
      addTearDown(bloc.close);

      final ready = bloc.stream
          .firstWhere((state) => state.status == CrmModuleStatus.ready);
      bloc.add(const CrmModuleLoadRequested());
      final state = await ready;

      expect(state.module, _openModule);
      expect(state.me, isNull);
      expect(state.entriesAllowed, isTrue);
    });
  });
}
