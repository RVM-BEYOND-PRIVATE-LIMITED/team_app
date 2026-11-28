// The Sales CRM home's three counts are bound to the real backend:
//   GET /api/crm/dialer/home  ->  counts { followups_due_today, missed, callbacks_waiting }
// (Scheduler_Backend controllers/crm/dialerController.js exports.home;
// contracts/crm.openapi.yaml DialerHome; asserted end-to-end by the backend's
// tests/integration/crmDialer.test.js "3 due, 2 missed and 1 waiting callback").
//
// These tests pin the app side of that binding: the exact path, the body shape
// the Scheduler sends, and every count reaching CrmHome (the UI reads those
// three fields in crm_home_screen.dart).

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';
import 'package:rvm_team_app/domain/crm_models.dart';

ResponseBody _json(Object body) => ResponseBody.fromString(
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

CrmRemoteDataSource _source(_Host host) {
  final dio = Dio(BaseOptions(
    baseUrl: 'https://scheduler.test/api',
    validateStatus: (s) => s != null && s >= 200 && s < 300,
  ))
    ..httpClientAdapter = host;
  return CrmRemoteDataSource(dio);
}

/// The reply as the Scheduler writes it (contract DialerHome example).
Map<String, Object?> _reply({
  int due = 14,
  int missed = 3,
  int callbacks = 1,
}) =>
    {
      'counts': {
        'followups_due_today': due,
        'missed': missed,
        'callbacks_waiting': callbacks,
      },
      'open_call': null,
      'on_break': false,
      'auto_dial': false,
    };

void main() {
  group('CrmHome from the backend reply', () {
    test('reads all three counts from counts{} exactly', () {
      final home = CrmHome.fromJson(_reply());

      expect(home.followupsDueToday, 14);
      expect(home.missed, 3);
      expect(home.callbacksWaiting, 1);
    });

    test('zeros are zeros, not a parse fallback', () {
      final home = CrmHome.fromJson(_reply(due: 0, missed: 0, callbacks: 0));

      expect(home.followupsDueToday, 0);
      expect(home.missed, 0);
      expect(home.callbacksWaiting, 0);
    });
  });

  group('CrmRemoteDataSource.home()', () {
    test('asks GET /crm/dialer/home and binds counts', () async {
      final host = _Host((_) => _json(_reply(due: 7, missed: 2, callbacks: 5)));

      final home = await _source(host).home();

      expect(host.seen.single.method, 'GET');
      expect(host.seen.single.uri.toString(),
          'https://scheduler.test/api/crm/dialer/home');
      expect(home.followupsDueToday, 7);
      expect(home.missed, 2);
      expect(home.callbacksWaiting, 5);
    });

    test('homeSafe() binds the same three counts', () async {
      final host =
          _Host((_) => _json(_reply(due: 14, missed: 3, callbacks: 27)));

      final result = await _source(host).homeSafe();

      expect(result.failure, isNull);
      expect(result.data!.followupsDueToday, 14);
      expect(result.data!.missed, 3);
      expect(result.data!.callbacksWaiting, 27);
    });
  });
}
