import 'package:dio/dio.dart';

import '../session_rotator.dart';
import '../token_store.dart';

/// Attaches the Scheduler bearer token to every request and decides, from the
/// reply's `code`, whether a 401 ends the session.
///
/// With [sessions] (the kept sign-in shared with the ESS client, team_app #50)
/// the token is also renewed: before sending when it is about to expire, and
/// once after the Scheduler refuses it, after which the request is sent again
/// through [dio]. That keeps a Scheduler-only screen working past the access
/// token's hour, for a portal and for an attendance-only sign-in.
///
/// Not every Scheduler 401 is a rejected token: several controllers answer 401
/// for their own reasons while the session is fine (e.g. GET /activities →
/// "Authentication required with location."). Signing out on those kicks a
/// working user back to login, so [SessionRotator.verdictFor] decides.
///
/// When the person's access has ended (an exited account or a changed
/// password: [SessionRotator.accessEndedCodes]), the session ends with the
/// server's message for the sign-in screen (team_app #52 item 8). A 403 never
/// ends it: a 403 `NOT_ACTIVE` reaches the screen that asked, as before.
///
/// A request sent with [keepSessionKey] never ends the session, whatever its
/// 401 says (team_app #50 item 5).
class BearerAuthInterceptor extends Interceptor {
  BearerAuthInterceptor(
    this._tokens, {
    DateTime Function()? clock,
    SessionRotator? sessions,
    Dio? dio,
  })  : _now = clock ?? sessions?.clock ?? DateTime.now,
        _sessions = sessions,
        _dio = dio;

  final TokenStore _tokens;
  final DateTime Function() _now;
  final SessionRotator? _sessions;
  final Dio? _dio;

  static const _retriedKey = 'rvm.auth.retried';

  /// Set to true in a request's `extra` when its 401 must never end the
  /// session (team_app #50 item 5): an optional read, such as the modules list
  /// (`GET /api/me/features`), whose refusal means "nothing extra", not "sign
  /// in again". The token is still renewed and the request sent once more, as
  /// for any request, through the one shared renewal. If the 401 stands, it
  /// reaches the caller as an error and nobody is signed out: the next
  /// ordinary request still decides that, as before.
  static const keepSessionKey = 'rvm.auth.keepSession';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final sessions = _sessions;
    final token = sessions == null
        ? await _tokens.readSchedulerToken()
        : await sessions.tokenForRequest();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }
    final options = err.requestOptions;
    // The sign-out cleared the token while this request was in flight. Its
    // 401 is the old session ending, not a new error: hand it back as a value
    // so a screen that is being torn down cannot raise a raw DioException.
    // Only a request that actually carried a token qualifies; a sign-in call
    // that never had one keeps its ordinary 401 handling.
    if (_sentToken(options) != null &&
        await _tokens.readSchedulerToken() == null) {
      handler.resolve(err.response!);
      return;
    }
    final verdict = SessionRotator.verdictFor(
      err.response?.data,
      sentToken: _sentToken(options) ?? await _tokens.readSchedulerToken(),
      now: _now(),
    );
    if (verdict == SessionVerdict.keep) {
      // A controller's own 401 (a missing location, a wrong password) is the
      // screen's answer, not a session error. Hand it back as a value: the
      // data source turns it into a typed Failure, and a debug build does not
      // stop on a DioException the app already handles.
      _resolve(handler, err);
      return;
    }

    // Renew once, then send the request again. Without a kept sign-in, after
    // a renewal that did not succeed, or when the renewed token is refused
    // too, the session is over, unless the verdict says to keep it.
    final sessions = _sessions;
    final dio = _dio;
    if (verdict == SessionVerdict.over ||
        sessions == null ||
        dio == null ||
        options.extra[_retriedKey] == true) {
      await _refused(err, handler, verdict);
      return;
    }
    if (!await sessions.renew()) {
      await _refused(err, handler, verdict,
          refusal: sessions.refusalMessage);
      return;
    }

    options.extra[_retriedKey] = true;
    try {
      // The replay runs the whole chain again, so it picks up the renewed
      // token, the punch cookie and the same Idempotency-Key, and a 401 on it
      // is judged here once more, with no second renewal.
      handler.resolve(await dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// The 401 stands: the session is over unless [verdict] keeps it or the
  /// request asked to keep it ([keepSessionKey]). Its message for the sign-in
  /// screen is the reply's own when access has ended, else the refused
  /// renewal's ([refusal]).
  Future<void> _refused(
    DioException err,
    ErrorInterceptorHandler handler,
    SessionVerdict verdict, {
    String? refusal,
  }) async {
    if (verdict != SessionVerdict.renewOrKeep &&
        err.requestOptions.extra[keepSessionKey] != true) {
      await _endSession(
          message:
              SessionRotator.accessEndedMessage(err.response?.data) ?? refusal);
    }
    handler.next(err);
  }

  /// Hands a 401 back as a response value, or falls back to the error when the
  /// adapter gave no response at all.
  static void _resolve(ErrorInterceptorHandler handler, DioException err) {
    final response = err.response;
    if (response == null) {
      handler.next(err);
    } else {
      handler.resolve(response);
    }
  }

  Future<void> _endSession({String? message}) async {
    final sessions = _sessions;
    if (sessions != null) {
      await sessions.endSession(message: message);
    } else {
      await _tokens.onUnauthorized(message: message);
    }
  }

  /// The token the refused request carried.
  static String? _sentToken(RequestOptions options) {
    final header = options.headers['Authorization'];
    if (header is! String || !header.startsWith('Bearer ')) return null;
    final token = header.substring('Bearer '.length);
    return token.isEmpty ? null : token;
  }
}
