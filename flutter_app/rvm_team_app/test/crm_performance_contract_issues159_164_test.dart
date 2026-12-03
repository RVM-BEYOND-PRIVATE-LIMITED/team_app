import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';

/// The Team app's Performance requests, checked against the real Scheduler CRM
/// contract 0.39.0 field names. Invented data only.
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

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

CrmRemoteDataSource _source(_Host host) {
  final dio = Dio(BaseOptions(baseUrl: 'https://scheduler.test/api'))
    ..httpClientAdapter = host;
  return CrmRemoteDataSource(dio);
}

Map<String, dynamic> _body(RequestOptions options) =>
    (options.data as Map).cast<String, dynamic>();

void main() {
  test('one-on-one finish sends the contract field names', () async {
    final host = _Host((_) => _json({}));
    await _source(host).oneOnOneFinish(
      41,
      topics: const ['A', 'E'],
      remark: 'Invented remark',
      actionItems: const ['Invented action'],
    );

    expect(host.seen.single.path, '/crm/performance/one-on-ones/41/finish');
    expect(_body(host.seen.single), {
      'topics_covered': ['A', 'E'],
      'private_remark': 'Invented remark',
      'action_items': ['Invented action'],
    });
  });

  test('a move sends scheduled_at, not at', () async {
    final host = _Host((_) => _json({}));
    final at = DateTime.utc(2026, 12, 2, 10);
    await _source(host).oneOnOneMove(41,
        at: at, reason: 'Invented reason');

    expect(host.seen.single.method, 'PATCH');
    expect(host.seen.single.path, '/crm/performance/one-on-ones/41');
    expect(_body(host.seen.single)['scheduled_at'],
        at.toIso8601String());
    expect(_body(host.seen.single)['at'], isNull);
    expect(_body(host.seen.single)['reason'], 'Invented reason');
  });

  test('a mark keeps its remark inside the item and its reason outside',
      () async {
    final host = _Host((_) => _json({}));
    await _source(host).oneOnOneItem(
      41,
      qNo: 2,
      score: 0.5,
      remark: 'Invented remark',
      reason: 'Invented correction',
    );

    final body = _body(host.seen.single);
    expect(body['remark'], isNull);
    expect(body['reason'], 'Invented correction');
    expect(body['items'], [
      {'q_no': 2, 'score': 0.5, 'remark': 'Invented remark'},
    ]);
  });

  test('a close sends its status and reason', () async {
    final host = _Host((_) => _json({}));
    await _source(host)
        .oneOnOneClose(41, status: 'cancelled', reason: 'Invented reason');

    expect(_body(host.seen.single), {
      'status': 'cancelled',
      'reason': 'Invented reason',
    });
  });

  test('a skill test finish sends private_remark', () async {
    final host = _Host((_) => _json({}));
    await _source(host)
        .skillTestFinish(9, remark: 'Invented remark');

    expect(_body(host.seen.single), {'private_remark': 'Invented remark'});
  });

  test('the skill-test list reads the contract rows', () async {
    final host = _Host((_) => _json({
          'rows': [
            {
              'id': 9,
              'kind': 'skill_test',
              'name': 'Caller A',
              'status': 'in_progress',
              'mode': 'oral',
              'scheduled_at': '2026-12-01T10:00:00.000Z',
              'started_at': '2026-12-01T10:00:00.000Z',
            },
          ],
        }));

    final tests = await _source(host).skillTests();
    expect(tests.single.id, 9);
    expect(tests.single.name, 'Caller A');
    expect(tests.single.status, 'in_progress');
  });

  test('the training list reads the contract rows and meet_url', () async {
    final host = _Host((_) => _json({
          'from': '2026-11-01',
          'to': '2027-01-29',
          'rows': [
            {
              'id': 7,
              'topic_code': 'C12',
              'topic_title': 'Topic one',
              'title': 'Session one',
              'starts_at': '2026-12-03T09:30:00.000Z',
              'minutes': 60,
              'mode': 'online',
              'location': null,
              'meet_url': 'https://meet.example.test/training',
              'trainer': {'user_id': null, 'name': 'Trainer One'},
              'status': 'scheduled',
            },
          ],
        }));

    final sessions = await _source(host).trainingSessions();
    expect(sessions.single.id, isNotNull);
    expect(sessions.single.link, 'https://meet.example.test/training');
    expect(sessions.single.trainer, 'Trainer One');
  });

  test('the settings reply gives the branch and topic filters', () async {
    final host = _Host((_) => _json({
          'values': {},
          'editable': [],
          'topics': [
            {'code': 'C12', 'title': 'Topic one'},
          ],
          'branches': [
            {'id': 1, 'name': 'Branch one'},
          ],
        }));

    final settings = await _source(host).performanceSettings();
    expect(settings.topics.single.code, 'C12');
    expect(settings.topics.single.title, 'Topic one');
    expect(settings.branches.single.id, '1');
    expect(settings.branches.single.name, 'Branch one');
  });

  test('the leaderboard reads top through the data source', () async {
    final host = _Host((_) => _json({
          'installed': true,
          'period': {
            'key': 'this_week',
            'from': '2026-11-30',
            'to': '2026-12-06',
          },
          'top': [
            {'rank': 1, 'name': 'Caller A', 'pct': 80},
          ],
          'me': null,
        }));

    final board = await _source(host)
        .performanceLeaderboard(period: 'this_week');
    expect(board.rows.single.name, 'Caller A');
    expect(board.me.ranked, isFalse);
    expect(board.me.pct, isNull);
  });
}
