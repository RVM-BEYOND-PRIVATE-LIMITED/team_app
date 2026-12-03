import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/data/datasources/crm_remote_data_source.dart';
import 'package:rvm_team_app/domain/crm_models.dart';

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body),
      status,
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

/// 409 `DISPOSITION_PENDING` is a normal state (an earlier call's form is
/// still open), so it must come back as a value, never as a thrown failure.
/// The debugger otherwise pauses on the expected throw.
void main() {
  Dio dio() => Dio(BaseOptions(
        baseUrl: 'https://scheduler.test/api',
        // The Scheduler client's rule: every refusal but 401 is a value.
        validateStatus: (status) => status != 401,
      ));

  test('startCall returns the open-call state instead of throwing', () async {
    final host = _Host((_) => _json(409, const {
          'message': "Finish the open call's form first.",
          'code': 'DISPOSITION_PENDING',
        }));
    final client = dio()..httpClientAdapter = host;

    final started = await CrmRemoteDataSource(client).startCall(501);
    expect(started.dispositionPending, isTrue);
    expect(started.callId, 0);
    expect(started.phone, isNull);
  });

  test('next returns the open-call state instead of throwing', () async {
    final host = _Host((_) => _json(409, const {
          'message': "Finish the open call's form first.",
          'code': 'DISPOSITION_PENDING',
        }));
    final client = dio()..httpClientAdapter = host;

    final next = await CrmRemoteDataSource(client).next();
    expect(next.reason, 'disposition_pending');
    expect(next.lead, isNull);
  });

  test('the sentinel is a value with no call behind it', () {
    const pending = CrmStartedCall.dispositionPending();
    expect(pending.dispositionPending, isTrue);
    expect(CrmStartedCall.fromJson(const {
      'call_id': 7,
      'lead_id': 5,
      'mode': 'dial',
      'phone': '0000000000',
    }).dispositionPending,
        isFalse);
  });
}
