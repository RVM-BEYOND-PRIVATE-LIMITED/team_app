import 'package:core_network/core_network.dart';
import 'package:dio/dio.dart';

import '../../domain/crm_models.dart';
import '../../domain/crm_performance_models.dart';
import '../../domain/quiz_models.dart';
import '../../router/module_routes.dart';
import '../dio_executor.dart';
import '../module_request.dart';

/// The Sales CRM API on the Scheduler (team_app #51, Scheduler_Backend #163,
/// #164, #170, #171, #168).
///
/// Every request carries [TeamModule.crm] so a 404 `NOT_FOUND` from a closed
/// switch reads as "module off" (`ModuleUnavailableFailure`), not "no data".
/// The mutating calls also carry an `Idempotency-Key`; a form passes its own
/// [idempotencyKey] so a retry is the same action, never a second one. A lead
/// number travels only in a request body; it never appears in a path, a query
/// or a log.
class CrmRemoteDataSource with DioExecutor {
  CrmRemoteDataSource(this._dio);

  final Dio _dio;

  static Options _options(
          {String? idempotencyKey, bool module = true, bool soft = false}) =>
      Options(
        extra: {
          if (module) ...?TeamModule.crm.requestOptions.extra,
          if (idempotencyKey != null && idempotencyKey.isNotEmpty)
            IdempotencyInterceptor.extraKey: idempotencyKey,
        },
        // A gate refusal (the phone is not bound, not punched in) is a screen
        // state for the home read, not an exception. A 401 still goes through
        // the bearer interceptor: a spent session must end.
        validateStatus: soft ? (status) => status != 401 : null,
      );

  Map<String, dynamic> _map(Object? body) {
    if (body is Map) return body.cast<String, dynamic>();
    throw const ParseFailure();
  }

  /// The server's machine code in an error body, read without throwing.
  static String? _codeOf(Object? body) {
    if (body is! Map) return null;
    final code = body['code'];
    if (code != null) return code.toString();
    final error = body['error'];
    if (error is Map) return error['code']?.toString();
    return null;
  }

  Future<({CrmHome? data, Failure? failure})> _safeHome() async {
    try {
      final res = await _dio.get<Object?>('/crm/dialer/home',
          options: _options(soft: true));
      final status = res.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        return (data: null, failure: failureFromResponse(status, res.data));
      }
      return (data: CrmHome.fromJson(_map(res.data)), failure: null);
    } on DioException catch (e) {
      return (data: null, failure: Failure.fromDio(e));
    } on Failure catch (failure) {
      return (data: null, failure: failure);
    } catch (_) {
      return (data: null, failure: const UnknownFailure());
    }
  }

  Future<CrmMe> me() => guard(() async {
        final res = await _dio.get<Object?>('/crm/me', options: _options());
        return CrmMe.fromJson(_map(bodyOf(res)));
      });

  Future<CrmSetup> setup() => guard(() async {
        final res = await _dio.get<Object?>('/crm/setup', options: _options());
        return CrmSetup.fromJson(_map(bodyOf(res)));
      });

  /// The Scheduler's public course catalog, names only (team_app #160). The
  /// rows also carry a price; it is dropped here. The read is not a CRM
  /// module route, so it carries no module switch.
  Future<List<String>> courseNames() => guard(() async {
        final res = await _dio.get<Object?>(
          '/courses',
          options: _options(module: false),
        );
        return CrmCourses.namesFrom(bodyOf(res));
      });

  /// The person's CRM tabs (#161). A 404 `NOT_FOUND` is the module off: the
  /// caller hides the CRM entries and shows no error.
  Future<CrmModule> module() => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/module',
          // Optional: a 401 is "no answer about the tabs", not a DioException
          // that stops the debugger. The session's next ordinary request still
          // decides whether it has ended.
          options: Options(
            extra: TeamModule.crm.requestOptions.extra,
            validateStatus: (_) => true,
          ),
        );
        return CrmModule.tryParse(_map(bodyOf(res))) ??
            (throw const ParseFailure());
      });

  /// The Sales Knowledge Base (contract 0.32.0). [opened] is sent once, when
  /// the panel opens, so that read alone is logged. [etag] is the weak ETag
  /// of the copy the panel holds: while it is current the reply is `304` and
  /// [CrmKnowledgeBaseResult.data] is null. A `404` is the switch off, not an
  /// error, and a `409` is the quiz lock.
  Future<CrmKnowledgeBaseResult> knowledgeBase({
    bool opened = false,
    String? etag,
  }) async {
    try {
      final res = await _dio.get<Object?>(
        '/crm/knowledge-base',
        queryParameters: {if (opened) 'opened': '1'},
        options: Options(
          headers: {if (etag != null) 'If-None-Match': etag},
          extra: TeamModule.crm.requestOptions.extra,
          // A refusal is a screen state here: 304/404/409/503 come back as
          // values, while a 401 still throws so the kept sign-in can renew.
          validateStatus: (status) => status != 401,
        ),
      );
      final status = res.statusCode ?? 0;
      final replyEtag = res.headers.value('etag');
      if (status == 304) {
        return CrmKnowledgeBaseResult(
          CrmKnowledgeBaseOutcome.notModified,
          etag: replyEtag ?? etag,
        );
      }
      if (status == 404) {
        return const CrmKnowledgeBaseResult(CrmKnowledgeBaseOutcome.notFound);
      }
      if (status == 409) {
        return const CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.quizInProgress);
      }
      if (status == 503) {
        return const CrmKnowledgeBaseResult(
            CrmKnowledgeBaseOutcome.unavailable);
      }
      if (status < 200 || status >= 300) {
        final failure = failureFromResponse(status, res.data);
        return CrmKnowledgeBaseResult(
          CrmKnowledgeBaseOutcome.failed,
          message: failure.message,
        );
      }
      final data = CrmKnowledgeBase.tryParse(res.data);
      if (data == null) throw const ParseFailure();
      return CrmKnowledgeBaseResult(
        CrmKnowledgeBaseOutcome.ok,
        data: data,
        etag: replyEtag,
      );
    } on DioException catch (e) {
      return CrmKnowledgeBaseResult(
        CrmKnowledgeBaseOutcome.failed,
        message: Failure.fromDio(e).message,
      );
    } on Failure catch (failure) {
      return CrmKnowledgeBaseResult(
        CrmKnowledgeBaseOutcome.failed,
        message: failure.message,
      );
    } catch (_) {
      return const CrmKnowledgeBaseResult(
        CrmKnowledgeBaseOutcome.failed,
        message: 'Could not read the Knowledge Base.',
      );
    }
  }

  /// The whole team's taps per Knowledge Base keyword over the last 30 days
  /// (contract 0.56.0), so the most used come first. Keys the app does not
  /// know, or counts that are not numbers, are left out.
  Future<Map<String, int>> kbKeywordUses() => guard(() async {
        final res = await _dio.get<Object?>('/crm/knowledge-base/keywords',
            options: _options());
        final uses = _map(bodyOf(res))['uses'];
        return {
          if (uses is Map)
            for (final e in uses.entries)
              if (e.key is String && e.value is num)
                e.key as String: (e.value as num).toInt(),
        };
      });

  /// A keyword button tapped in the Knowledge Base (recorded; contract
  /// 0.56.0). The screen never waits on it.
  Future<void> kbKeywordUsed(String key) => guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/knowledge-base/keywords/${Uri.encodeComponent(key)}/used',
          options: _options(),
        );
        bodyOf(res);
      });

  Future<CrmHome> home() => guard(() async {
        final res =
            await _dio.get<Object?>('/crm/dialer/home', options: _options());
        return CrmHome.fromJson(_map(bodyOf(res)));
      });

  /// The home read without throwing: a 403 `DEVICE_NOT_BOUND` is shown as the
  /// blocked state, not raised as a Failure the debugger pauses on.
  Future<({CrmHome? data, Failure? failure})> homeSafe() => _safeHome();

  /// Pack 01 add lead: the live duplicate check as the number is typed. It
  /// returns the matching lead masked; it writes no grant or reveal row.
  Future<CrmDuplicateCheck> checkLead(String phone) => guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/check',
          data: {'phone': phone},
          options: _options(),
        );
        return CrmDuplicateCheck.fromJson(_map(bodyOf(res)));
      });

  /// Pack 01 live calls: the day's inbound calls (masked numbers) and the IVR
  /// switch state.
  Future<({List<CrmInboundCall> calls, bool ivrEnabled})> inboundCalls(
          {String? date}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/inbound-calls',
          queryParameters: {if (date != null) 'date': date},
          options: _options(),
        );
        final body = _map(bodyOf(res));
        final ivr = body['ivr'] is Map
            ? (body['ivr'] as Map).cast<String, dynamic>()
            : const <String, dynamic>{};
        return (
          calls: [
            for (final c in (body['calls'] as List? ?? const []))
              if (CrmInboundCall.tryParse(c) case final call?) call,
          ],
          ivrEnabled: ivr['enabled'] == true,
        );
      });

  /// Pack 01 TL home: every caller's state (available, on break, busy,
  /// punched out).
  Future<List<CrmTeamPerson>> teamState() => guard(() async {
        final res = await _dio.get<Object?>('/crm/team/state',
            options: _options());
        final body = _map(bodyOf(res));
        return [
          for (final p in (body['people'] as List? ?? const []))
            if (CrmTeamPerson.tryParse(p) case final person?) person,
        ];
      });

  /// Pack 01 TL home: the IVR routing switch (Team Leader and above).
  Future<bool> setIvr(bool enabled) => guard(() async {
        final res = await _dio.put<Object?>(
          '/crm/settings/ivr',
          data: {'enabled': enabled},
          options: _options(
              idempotencyKey:
                  IdempotencyInterceptor.newKey()),
        );
        final body = _map(bodyOf(res));
        return body['ivr_enabled'] == true;
      });

  /// Pack 01 filters: the caller's own leads with the server's filter
  /// grammar. Only the keys the phone draws are sent.
  Future<CrmLeadPage> searchMyLeads(
    Map<String, dynamic> filters, {
    String? cursor,
    int limit = 50,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/my/leads/search',
          data: {
            'filters': filters,
            if (cursor != null) 'cursor': cursor,
            'limit': limit,
          },
          options: _options(),
        );
        return CrmLeadPage.fromJson(_map(bodyOf(res)));
      });

  /// Pack 01 filters: this person's saved filters.
  Future<List<CrmSavedFilter>> savedFilters() => guard(() async {
        final res = await _dio.get<Object?>('/crm/saved-filters',
            options: _options());
        final body = _map(bodyOf(res));
        return [
          for (final f in (body['filters'] as List? ?? const []))
            if (CrmSavedFilter.tryParse(f) case final filter?) filter,
        ];
      });

  /// Pack 01 filters: save the current filter by name (upsert by name).
  Future<CrmSavedFilter> saveFilter(
          String name, Map<String, dynamic> filters) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/saved-filters',
          data: {'name': name, 'filters': filters},
          options: _options(
              idempotencyKey: IdempotencyInterceptor.newKey()),
        );
        final parsed = CrmSavedFilter.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  /// Pack 01 HOD home: the scoped dashboard cards (behind the
  /// `crm_dashboards` switch; a 404 is "not open", not an error).
  Future<Map<String, dynamic>> dashboard() => guard(() async {
        final res = await _dio.get<Object?>('/crm/dashboard',
            options: _options());
        return _map(bodyOf(res));
      });

  Future<CrmNextLead> next(
          {CrmBucket? bucket, bool? autoDial, String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/dialer/next',
          data: {
            if (bucket != null) 'bucket': bucket.wire,
            if (autoDial != null) 'auto_dial': autoDial,
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        // An open call is an expected state, not an error: return it as a
        // value so nothing has to throw (or pause a debugger on) the refusal.
        final status = res.statusCode ?? 0;
        if (status >= 400 && _codeOf(res.data) == 'DISPOSITION_PENDING') {
          return const CrmNextLead(
              lead: null, reason: 'disposition_pending');
        }
        return CrmNextLead.fromJson(_map(bodyOf(res)));
      });

  Future<CrmHome> setBreak(
    bool onBreak, {
    String? reason,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/dialer/break',
          data: {
            'on_break': onBreak,
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        final body = _map(bodyOf(res));
        // The break reply is not a home reply; keep the caller's counts by
        // asking again where they are needed.
        return CrmHome(
          followupsDueToday: 0,
          missed: 0,
          callbacksWaiting: 0,
          openCall: null,
          onBreak: body['on_break'] == true,
          autoDial: false,
        );
      });

  /// The five buckets (team_app #51). A refusal is a value on the page, not a
  /// thrown [Failure]: on a phone HR has not bound the Scheduler answers
  /// `403 DEVICE_NOT_BOUND`, and My Leads must draw its blocked state without
  /// the debugger stopping on the throw.
  Future<CrmLeadPage> myLeads(
    CrmBucket bucket, {
    String? cursor,
    int limit = 50,
  }) async {
    try {
      final res = await _dio.get<Object?>(
        '/crm/my/leads',
        queryParameters: {
          'bucket': bucket.wire,
          'limit': limit,
          if (cursor != null) 'cursor': cursor,
        },
        options: _options(soft: true),
      );
      final status = res.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        return CrmLeadPage(
          leads: const [],
          next: null,
          failure: responseFailure(res),
        );
      }
      return CrmLeadPage.fromJson(_map(res.data));
    } on DioException catch (e) {
      final failure = Failure.fromDio(e);
      // A spent session still goes through the sign-in's renewal.
      if (failure is UnauthorizedFailure) throw failure;
      return CrmLeadPage(leads: const [], next: null, failure: failure);
    } on Failure catch (failure) {
      if (failure is UnauthorizedFailure) rethrow;
      return CrmLeadPage(leads: const [], next: null, failure: failure);
    } catch (_) {
      return const CrmLeadPage(
          leads: [], next: null, failure: UnknownFailure());
    }
  }

  Future<CrmLeadDetail> lead(int leadId) => guard(() async {
        final res =
            await _dio.get<Object?>('/crm/leads/$leadId', options: _options());
        final detail = CrmLeadDetail.tryParse(bodyOf(res));
        if (detail == null) throw const ParseFailure();
        return detail;
      });

  /// `PATCH /crm/leads/:id` — the lead panel's edit. [remark] becomes the
  /// lead's latest remark and one timeline row. The server answers
  /// `403 CRM_NOT_YOUR_LEAD` for somebody else's lead (a caller may change
  /// only their own).
  Future<CrmLeadDetail> updateLead(
    int leadId, {
    String? name,
    String? altPhone,
    Map<String, String>? props,
    String? remark,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.patch<Object?>(
          '/crm/leads/$leadId',
          data: {
            if (name != null) 'name': name,
            if (altPhone != null) 'alt_phone': altPhone,
            if (props != null) 'props': props,
            if (remark != null) 'remark': remark.trim(),
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        final detail = CrmLeadDetail.tryParse(bodyOf(res));
        if (detail == null) throw const ParseFailure();
        return detail;
      });

  Future<CrmTimelinePage> timeline(
    int leadId, {
    String? cursor,
    int limit = 50,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/leads/$leadId/timeline',
          queryParameters: {
            'limit': limit,
            if (cursor != null) 'cursor': cursor,
          },
          options: _options(),
        );
        return CrmTimelinePage.fromJson(_map(bodyOf(res)));
      });

  Future<CrmLookupResult> lookup(String phone, {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/lookup',
          data: {'phone': phone},
          options: _options(idempotencyKey: idempotencyKey),
        );
        return CrmLookupResult.fromJson(_map(bodyOf(res)));
      });

  Future<CrmAddLeadResult> addLead({
    required String name,
    required String phone,
    required String source,
    required int campaignId,
    String? altPhone,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads',
          data: {
            'name': name,
            'phone': phone,
            'source': source,
            'campaign_id': campaignId,
            if (altPhone != null && altPhone.trim().isNotEmpty)
              'alt_phone': altPhone,
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        return CrmAddLeadResult.fromJson(_map(bodyOf(res)));
      });

  Future<CrmStartedCall> startCall(
    int leadId, {
    String origin = 'dialer',
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/$leadId/call',
          data: {'client': 'app', 'origin': origin},
          options: _options(idempotencyKey: idempotencyKey),
        );
        // See [next]: an open call comes back as a value, never a thrown
        // failure, so the caller can open that form without an exception.
        final status = res.statusCode ?? 0;
        if (status >= 400 && _codeOf(res.data) == 'DISPOSITION_PENDING') {
          return const CrmStartedCall.dispositionPending();
        }
        return CrmStartedCall.fromJson(_map(bodyOf(res)));
      });

  /// The number a Call started on the web left for this phone (#51 item 14).
  Future<String> dial(int callId) => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/calls/$callId/dial',
          options: _options(),
        );
        final phone = _map(bodyOf(res))['phone'];
        if (phone is! String || phone.isEmpty) throw const ParseFailure();
        return phone;
      });

  Future<CrmDisposeResult> dispose(
    int callId,
    CrmDispositionDraft draft, {
    bool? autoDial,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/calls/$callId/dispose',
          data: {
            ...draft.toJson(),
            if (autoDial != null) 'auto_dial': autoDial
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        return CrmDisposeResult.fromJson(_map(bodyOf(res)));
      });

  Future<List<CrmFollowup>> followups({
    required DateTime from,
    required DateTime to,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/followups',
          queryParameters: {
            'from': _dateOnly(from),
            'to': _dateOnly(to),
          },
          options: _options(),
        );
        final body = _map(bodyOf(res));
        return [
          for (final item in (body['followups'] as List? ?? const []))
            if (CrmFollowup.tryParse(item) case final parsed?) parsed,
        ];
      });

  Future<CrmAddLeadResult> addReference(
    int leadId, {
    required String name,
    required String phone,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/$leadId/references',
          data: {'name': name, 'phone': phone},
          options: _options(idempotencyKey: idempotencyKey),
        );
        return CrmAddLeadResult.fromJson(_map(bodyOf(res)));
      });

  Future<void> transferToMe(int leadId, {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/$leadId/transfer-to-me',
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  /// KP, 3 Dec 2026 (contract 0.53.0): whom a lead can be given to, for every
  /// level.
  Future<List<CrmReassignPerson>> reassignPeople() => guard(() async {
        final res = await _dio.get<Object?>('/crm/reassign/people',
            options: _options());
        final body = _map(bodyOf(res));
        return [
          for (final p in (body['people'] as List? ?? const []))
            if (CrmReassignPerson.tryParse(p) case final person?) person,
        ];
      });

  /// Gives the lead to [toUserId] with a remark (3 to 300 letters). Every
  /// level may move a lead it owns; Team Lead and up any lead in reach
  /// (`403 CRM_NOT_YOUR_LEAD` otherwise). True when the owner changed.
  Future<bool> reassign(int leadId, String toUserId, String remark,
          {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/$leadId/reassign',
          data: {'to_user_id': toUserId, 'remark': remark},
          options: _options(idempotencyKey: idempotencyKey),
        );
        return _map(bodyOf(res))['changed'] == true;
      });

  Future<List<CrmWaTemplate>> waTemplates() => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/wa/templates',
          queryParameters: {'purpose': 'lead_screen'},
          options: _options(),
        );
        final body = _map(bodyOf(res));
        return [
          for (final item in (body['templates'] as List? ?? const []))
            if (CrmWaTemplate.tryParse(item) case final parsed?) parsed,
        ];
      });

  Future<void> sendWhatsapp(
    int leadId, {
    required int templateId,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/leads/$leadId/whatsapp',
          data: {'template_id': templateId},
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  static String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  // ── sales quiz (#152, Scheduler_Backend #692) ───────────────────────────
  Future<QuizCurrent> quizCurrent() => guard(() async {
        final res =
            await _dio.get<Object?>('/crm/quiz/current', options: _options());
        return QuizCurrent.fromJson(_map(bodyOf(res)));
      });

  /// The quiz without throwing when the switch is closed or nothing is due.
  Future<({QuizCurrent? data, Failure? failure})> quizCurrentSafe() async {
    try {
      final res = await _dio.get<Object?>(
        '/crm/quiz/current',
        options: _options(soft: true),
      );
      final status = res.statusCode ?? 0;
      if (status == 404) return (data: null, failure: null);
      if (status < 200 || status >= 300) {
        return (data: null, failure: failureFromResponse(status, res.data));
      }
      return (data: QuizCurrent.fromJson(_map(res.data)), failure: null);
    } on DioException catch (e) {
      return (data: null, failure: Failure.fromDio(e));
    } on Failure catch (failure) {
      return (data: null, failure: failure);
    } catch (_) {
      return (data: null, failure: const UnknownFailure());
    }
  }

  Future<QuizOpened> quizOpen(int roundId, {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/quiz/rounds/$roundId/open',
          options: _options(idempotencyKey: idempotencyKey),
        );
        return QuizOpened.fromJson(_map(bodyOf(res)));
      });

  Future<QuizAnswerResult> quizAnswer(int roundId, int choice,
          {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/quiz/rounds/$roundId/answer',
          data: {'choice': choice},
          options: _options(idempotencyKey: idempotencyKey),
        );
        return QuizAnswerResult.fromJson(_map(bodyOf(res)));
      });

  Future<QuizMe> quizMe() => guard(() async {
        final res =
            await _dio.get<Object?>('/crm/quiz/me', options: _options());
        return QuizMe.fromJson(_map(bodyOf(res)));
      });

  Future<QuizResults> quizResults({
    required String from,
    required String to,
    String? userId,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/quiz/results',
          queryParameters: {
            'from': from,
            'to': to,
            if (userId != null) 'user_id': userId,
          },
          options: _options(),
        );
        return QuizResults.fromJson(_map(bodyOf(res)));
      });

  // ── performance (#159, #162, #163, #164) ────────────────────────────────

  Future<CrmPerformanceMe> performanceMe({required String period}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/me',
          queryParameters: {'period': period},
          options: _options(),
        );
        return CrmPerformanceMe.parse(bodyOf(res));
      });

  Future<CrmPerformanceLeaderboard> performanceLeaderboard(
          {required String period}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/leaderboard',
          queryParameters: {'period': period},
          options: _options(),
        );
        return CrmPerformanceLeaderboard.parse(bodyOf(res));
      });

  Future<CrmPerfSettings> performanceSettings() => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/settings',
          options: _options(),
        );
        return CrmPerfSettings.parse(bodyOf(res));
      });

  Future<CrmMySchedule> mySchedule({required int days}) => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/my-schedule',
          queryParameters: {'days': '$days'},
          options: _options(),
        );
        return CrmMySchedule.parse(bodyOf(res));
      });

  Future<CrmPerformanceTeam> performanceTeam({
    String? from,
    String? to,
    String? branchId,
    String? verdict,
    String? topic,
    bool opened = false,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/team',
          queryParameters: {
            if (from != null) 'from': from,
            if (to != null) 'to': to,
            if (branchId != null) 'branch_id': branchId,
            if (verdict != null) 'verdict': verdict,
            if (topic != null) 'topic': topic,
            if (opened) 'opened': '1',
          },
          options: _options(),
        );
        return CrmPerformanceTeam.parse(bodyOf(res));
      });

  Future<CrmPerfPersonDetail> performancePerson(
    String employeeId, {
    String? from,
    String? to,
    bool opened = false,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/people/$employeeId',
          queryParameters: {
            if (from != null) 'from': from,
            if (to != null) 'to': to,
            if (opened) 'opened': '1',
          },
          options: _options(),
        );
        return CrmPerfPersonDetail.parse(bodyOf(res), employeeId: employeeId);
      });

  Future<CrmOneOnOneWeek> oneOnOnes({String? week}) => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/one-on-ones',
          queryParameters: {if (week != null) 'week': week},
          options: _options(),
        );
        return CrmOneOnOneWeek.parse(bodyOf(res));
      });

  Future<CrmOneOnOneDetail> oneOnOne(int id, {bool opened = false}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/one-on-ones/$id',
          queryParameters: {if (opened) 'opened': '1'},
          options: _options(),
        );
        return CrmOneOnOneDetail.parse(bodyOf(res), id: id);
      });

  Future<CrmOneOnOneDetail> oneOnOneStart(int id, {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/performance/one-on-ones/$id/start',
          data: const <String, dynamic>{},
          options: _options(idempotencyKey: idempotencyKey),
        );
        final body = perfMap(bodyOf(res));
        return CrmOneOnOneDetail.parse(
            body['one_on_one'] ?? body['meeting'] ?? body,
            id: id);
      });

  Future<void> oneOnOneClose(
    int id, {
    required String status,
    String? reason,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/performance/one-on-ones/$id/close',
          data: {
            'status': status,
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<void> oneOnOneMove(
    int id, {
    required DateTime at,
    required String reason,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.patch<Object?>(
          '/crm/performance/one-on-ones/$id',
          data: {'scheduled_at': _iso(at), 'reason': reason.trim()},
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<void> oneOnOneItem(
    int id, {
    required int qNo,
    double? score,
    bool skipped = false,
    String? remark,
    String? reason,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.put<Object?>(
          '/crm/performance/one-on-ones/$id/items',
          data: {
            'items': [
              {
                'q_no': qNo,
                if (skipped) 'skipped': true else 'score': score,
                if (remark != null && remark.trim().isNotEmpty)
                  'remark': remark.trim(),
              },
            ],
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<void> oneOnOneRedraw(int id, int qNo, {String? idempotencyKey}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/performance/one-on-ones/$id/items/$qNo/redraw',
          data: const <String, dynamic>{},
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<void> oneOnOneFinish(
    int id, {
    required List<String> topics,
    String? remark,
    List<String> actionItems = const [],
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/performance/one-on-ones/$id/finish',
          data: {
            'topics_covered': topics,
            if (remark != null && remark.trim().isNotEmpty)
              'private_remark': remark.trim(),
            if (actionItems.isNotEmpty) 'action_items': actionItems,
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<List<CrmPerfRosterPerson>> performanceRoster() => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/roster',
          options: _options(),
        );
        final body = _map(bodyOf(res));
        return [
          for (final person in perfList(body['people'] ?? body['roster']))
            if (CrmPerfRosterPerson.parse(person) case final parsed?) parsed,
        ];
      });

  Future<CrmSkillTestSummary> startSkillTest({
    required String employeeId,
    required String mode,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/performance/skill-tests',
          data: {'employee_id': employeeId, 'mode': mode},
          options: _options(idempotencyKey: idempotencyKey),
        );
        final body = perfMap(bodyOf(res));
        final test = CrmSkillTestSummary.parse(
            body['skill_test'] ?? body['test'] ?? body);
        if (test == null) throw const ParseFailure();
        return test;
      });

  Future<List<CrmSkillTestSummary>> skillTests() => guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/skill-tests',
          options: _options(),
        );
        final body = _map(bodyOf(res));
        return [
          for (final test
              in perfList(body['rows'] ?? body['tests'] ?? body['skill_tests']))
            if (CrmSkillTestSummary.parse(test) case final parsed?) parsed,
        ];
      });

  Future<CrmSkillTestDetail> skillTest(int id, {bool opened = false}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/skill-tests/$id',
          queryParameters: {if (opened) 'opened': '1'},
          options: _options(),
        );
        return CrmSkillTestDetail.parse(bodyOf(res), id: id);
      });

  Future<void> skillTestItem(
    int id, {
    required int qNo,
    double? score,
    bool skipped = false,
    String? remark,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.put<Object?>(
          '/crm/performance/skill-tests/$id/items',
          data: {
            'items': [
              {
                'q_no': qNo,
                if (skipped) 'skipped': true else 'score': score,
                if (remark != null && remark.trim().isNotEmpty)
                  'remark': remark.trim(),
              },
            ],
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<void> skillTestFinish(
    int id, {
    String? remark,
    String? idempotencyKey,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
          '/crm/performance/skill-tests/$id/finish',
          data: {
            if (remark != null && remark.trim().isNotEmpty)
              'private_remark': remark.trim(),
          },
          options: _options(idempotencyKey: idempotencyKey),
        );
        bodyOf(res);
      });

  Future<CrmTrainingMatrix> trainingMatrix({
    String? branchId,
    String? topic,
    bool needsOnly = false,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/training/matrix',
          queryParameters: {
            if (branchId != null) 'branch_id': branchId,
            if (topic != null) 'topic': topic,
            if (needsOnly) 'needs_only': '1',
          },
          options: _options(),
        );
        return CrmTrainingMatrix.parse(bodyOf(res));
      });

  Future<List<CrmTrainingSession>> trainingSessions({
    String? from,
    String? to,
    String? topic,
    String? status,
  }) =>
      guard(() async {
        final res = await _dio.get<Object?>(
          '/crm/performance/training/sessions',
          queryParameters: {
            if (from != null) 'from': from,
            if (to != null) 'to': to,
            if (topic != null) 'topic': topic,
            if (status != null) 'status': status,
          },
          options: _options(),
        );
        final body = _map(bodyOf(res));
        return [
          for (final session in perfList(body['rows'] ?? body['sessions']))
            if (CrmTrainingSession.parse(session) case final parsed?) parsed,
        ];
      });

  static String _iso(DateTime value) => value.toUtc().toIso8601String();
}
