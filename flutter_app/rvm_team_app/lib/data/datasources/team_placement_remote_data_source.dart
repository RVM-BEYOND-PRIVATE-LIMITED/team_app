import 'package:core_network/core_network.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../../domain/team_placement_models.dart';
import '../../router/module_routes.dart';
import '../dio_executor.dart';
import '../module_request.dart';

/// The Pack 06 placement routes (#784 items 31-43). They sit under
/// `/api/team/placement` behind the `placement` module switch, so every call
/// carries that module tag exactly as the Stage 2 client does.
///
/// A caller key is sent on every write; a form passes its own key so a retry
/// is one action.
class TeamPlacementRemoteDataSource with DioExecutor {
  TeamPlacementRemoteDataSource(this._dio);

  final Dio _dio;

  Options _opts({String? key}) => Options(
        extra: {
          ...?TeamModule.placement.requestOptions.extra,
          if (key != null && key.isNotEmpty)
            IdempotencyInterceptor.extraKey: key,
        },
      );

  Map<String, dynamic> _map(Object? body) =>
      body is Map ? body.cast<String, dynamic>() : const {};

  // ── summary and counts (item 31) ─────────────────────────────────────────

  Future<PlacementSummary> summary({String? adminId}) => guard(() async {
        final res = await _dio.get<Object?>('/team/placement/summary',
            queryParameters: {if (adminId != null) 'admin_id': adminId},
            options: _opts());
        final parsed = PlacementSummary.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementFollowupCounts> followupCounts({String? adminId}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/company-followups/counts',
            queryParameters: {if (adminId != null) 'admin_id': adminId},
            options: _opts());
        final parsed = PlacementFollowupCounts.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementProofCounts> proofCounts() => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/verifications/counts',
            options: _opts());
        final parsed = PlacementProofCounts.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  // ── one company (items 32, 33, 34, 35, 37) ───────────────────────────────

  Future<PlacementCompanyDetail> company(String entryId, {String? adminId}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/company-followups/$entryId',
            queryParameters: {if (adminId != null) 'admin_id': adminId},
            options: _opts());
        final parsed = PlacementCompanyDetail.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementCallHistory> companyCalls(String entryId,
          {String? adminId}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/company-followups/$entryId/calls',
            queryParameters: {if (adminId != null) 'admin_id': adminId},
            options: _opts());
        final parsed = PlacementCallHistory.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementVerifiedStudents> verifiedStudents(String entryId) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/company-followups/$entryId/verified-students',
            options: _opts());
        final parsed = PlacementVerifiedStudents.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementCompanySearch> searchCompanies(String q,
          {String? adminId, String? scope}) =>
      guard(() async {
        final res =
            await _dio.get<Object?>('/team/placement/company-followups/search',
                queryParameters: {
                  'q': q,
                  if (adminId != null) 'admin_id': adminId,
                  if (scope != null) 'scope': scope,
                },
                options: _opts());
        final parsed = PlacementCompanySearch.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementNextCompany> nextCompany({String? adminId}) =>
      guard(() async {
        final res = await _dio.get<Object?>('/team/placement/next',
            queryParameters: {if (adminId != null) 'admin_id': adminId},
            options: _opts());
        final parsed = PlacementNextCompany.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<String> revealCompany(String entryId, {String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/company-followups/$entryId/reveal',
            options: _opts(key: key));
        final phone = _map(bodyOf(res))['phone'];
        if (phone is! String || phone.isEmpty) throw const ParseFailure();
        return phone;
      });

  Future<Map<String, dynamic>> recordCompanyCall(
    String entryId, {
    required String outcome,
    required String status,
    String? inProgressState,
    String? nextFollowUpOn,
    String? remark,
    List<String>? openingsRoles,
    int? openingsCount,
    String? notConnectedReason,
    String? reasonNotConverted,
    String? spokeTo,
    String? key,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/company-followups/$entryId/calls',
            data: {
              'outcome': outcome,
              'status': status,
              if (inProgressState != null) 'in_progress_state': inProgressState,
              if (nextFollowUpOn != null) 'next_follow_up_on': nextFollowUpOn,
              if (remark != null) 'remark': remark,
              if (openingsRoles != null) 'openings_roles': openingsRoles,
              if (openingsCount != null) 'openings_count': openingsCount,
              if (notConnectedReason != null)
                'not_connected_reason': notConnectedReason,
              if (reasonNotConverted != null)
                'reason_not_converted': reasonNotConverted,
              if (spokeTo != null) 'spoke_to': spokeTo,
            },
            options: _opts(key: key));
        return _map(bodyOf(res));
      });

  Future<void> requestCall(String entryId, {String? key}) => guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/company-followups/$entryId/call-request',
            options: _opts(key: key));
        bodyOf(res);
      });

  // ── one verification (items 38, 39, 40, 41) ──────────────────────────────

  Future<PlacementVerificationDetail> verification(String id) =>
      guard(() async {
        final res = await _dio.get<Object?>('/team/placement/verifications/$id',
            options: _opts());
        final parsed = PlacementVerificationDetail.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementPayoutSummary> verificationPayout(String id) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/verifications/$id/payout',
            options: _opts());
        final body = _map(bodyOf(res));
        final parsed = PlacementPayoutSummary.tryParse(body['payout']) ??
            PlacementPayoutSummary.tryParse(body);
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementApproveCheck> approvePrecheck(String id) => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/verifications/$id/approve-precheck',
            options: _opts());
        final body = _map(bodyOf(res));
        final parsed = PlacementApproveCheck.tryParse(body['approve_check']);
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<String> verificationProofUrl(String id) => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/verifications/$id/proof',
            options: _opts());
        final url = _map(bodyOf(res))['url'];
        if (url is! String || url.isEmpty) throw const ParseFailure();
        return url;
      });

  Future<PlacementLetter> verificationLetter(String id) => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/placement/verifications/$id/letter',
            options: _opts());
        final parsed = PlacementLetter.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<String> revealStudent(String id, {String? key}) => guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/verifications/$id/reveal',
            data: {'kind': 'student'},
            options: _opts(key: key));
        final phone = _map(bodyOf(res))['phone'];
        if (phone is! String || phone.isEmpty) throw const ParseFailure();
        return phone;
      });

  Future<Map<String, dynamic>> verificationCall(
    String id, {
    required String kind,
    required String outcome,
    String? note,
    String? joinedStatus,
    String? joinedDate,
    String? testimonialStatus,
    String? testimonial,
    String? spokeTo,
    String? companyConfirms,
    String? roleDateMatch,
    bool? studentJoined,
    bool? companyConfirmed,
    bool? roleMatched,
    String? retryAt,
    String? key,
  }) =>
      guard(() async {
        final res =
            await _dio.post<Object?>('/team/placement/verifications/$id/calls',
                data: {
                  'kind': kind,
                  'outcome': outcome,
                  if (note != null) 'note': note,
                  if (joinedStatus != null) 'joined_status': joinedStatus,
                  if (joinedDate != null) 'joined_date': joinedDate,
                  if (testimonialStatus != null)
                    'testimonial_status': testimonialStatus,
                  if (testimonial != null) 'testimonial': testimonial,
                  if (spokeTo != null) 'spoke_to': spokeTo,
                  if (companyConfirms != null)
                    'company_confirms': companyConfirms,
                  if (roleDateMatch != null) 'role_date_match': roleDateMatch,
                  if (studentJoined != null) 'student_joined': studentJoined,
                  if (companyConfirmed != null)
                    'company_confirmed': companyConfirmed,
                  if (roleMatched != null) 'role_matched': roleMatched,
                  if (retryAt != null) 'retry_at': retryAt,
                },
                options: _opts(key: key));
        return _map(bodyOf(res));
      });

  Future<Map<String, dynamic>> callRetry(
    String id, {
    required String kind,
    required String retryAt,
    String? note,
    String? key,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/verifications/$id/call-retry',
            data: {
              'kind': kind,
              'retry_at': retryAt,
              if (note != null) 'note': note,
            },
            options: _opts(key: key));
        return _map(bodyOf(res));
      });

  Future<Map<String, dynamic>> decide(String id,
          {required bool approve, required String note, String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/verifications/$id/decide',
            data: {'decision': approve ? 'approve' : 'reject', 'note': note},
            options: _opts(key: key));
        return _map(bodyOf(res));
      });

  // ── Head of Placement (item 42) ──────────────────────────────────────────

  Future<PlacementCallers> callers() => guard(() async {
        final res = await _dio.get<Object?>('/team/placement/callers',
            options: _opts());
        final parsed = PlacementCallers.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });

  Future<PlacementRemindResult> remindCaller(String employeeId,
          {String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/placement/callers/$employeeId/remind',
            options: _opts(key: key));
        final parsed = PlacementRemindResult.tryParse(bodyOf(res));
        if (parsed == null) throw const ParseFailure();
        return parsed;
      });
}

/// The client, or null when this build has no Scheduler Dio (a widget test,
/// or a screen reached before the app is configured). A screen then falls
/// back to the Stage 2 lists it already had instead of failing.
TeamPlacementRemoteDataSource? teamPlacementRemoteOrNull() {
  final getIt = GetIt.instance;
  if (!getIt.isRegistered<Dio>()) return null;
  return TeamPlacementRemoteDataSource(getIt<Dio>());
}
