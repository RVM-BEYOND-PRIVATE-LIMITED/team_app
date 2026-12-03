import 'package:core_network/core_network.dart';
import 'package:dio/dio.dart';

import '../../domain/team_faculty_models.dart';
import '../dio_executor.dart';

/// The Scheduler routes behind CEO Pack 05 (items 20–30):
/// `/api/team/faculty/*`, plus the shoot fields on `/api/social/me/shoots`.
///
/// Every call is a read or a write the Scheduler already gates with punchAuth
/// and the exact faculty/hod/ceo/super_admin roles. A write carries an
/// Idempotency-Key, as the Scheduler expects.
class TeamFacultyRemoteDataSource with DioExecutor {
  TeamFacultyRemoteDataSource(this._dio);

  final Dio _dio;

  Options _opts({String? key}) => Options(
        extra: {
          if (key != null && key.isNotEmpty)
            IdempotencyInterceptor.extraKey: key,
        },
      );

  Map<String, dynamic> _map(Object? body) =>
      body is Map ? body.cast<String, dynamic>() : (throw const ParseFailure());

  String _key(String? key) => key ?? IdempotencyInterceptor.newKey();

  Future<FacultyDayReply> day({required String date}) => guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/day',
            queryParameters: {'date': date}, options: _opts());
        return FacultyDayReply.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyWeekReply> week({required String from, required String to}) =>
      guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/week',
            queryParameters: {'from': from, 'to': to}, options: _opts());
        return FacultyWeekReply.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyBatchList> batches({String? status}) => guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/batches',
            queryParameters: {if (status != null) 'status': status},
            options: _opts());
        return FacultyBatchList.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyBatchDetail> batch(String batchId) => guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/batches/$batchId',
            options: _opts());
        return FacultyBatchDetail.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyRoster> roster(String batchId, {required String date}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/batches/$batchId/roster',
            queryParameters: {'date': date},
            options: _opts());
        return FacultyRoster.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyRosterHistory> rosterHistory(String batchId, {int limit = 10}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/batches/$batchId/roster-history',
            queryParameters: {'limit': limit},
            options: _opts());
        return FacultyRosterHistory.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyAttendanceLog> attendanceLog(String batchId,
          {int limit = 10, String? before}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/batches/$batchId/attendance-log',
            queryParameters: {
              'limit': limit,
              if (before != null) 'before': before,
            },
            options: _opts());
        return FacultyAttendanceLog.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyReopenReply> reopenAttendance(
          String batchId, String date, {String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/batches/$batchId/attendance/$date/reopen',
            data: const {},
            options: _opts(key: _key(key)));
        return FacultyReopenReply.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyTestsReply> tests(String batchId) => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/batches/$batchId/tests',
            options: _opts());
        return FacultyTestsReply.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyBatchModules> batchModules(String batchId) => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/batches/$batchId/modules',
            options: _opts());
        return FacultyBatchModules.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyCourseModules> courseModules(String courseId) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/courses/$courseId/modules',
            options: _opts());
        return FacultyCourseModules.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyHealthReply> studentsHealth({String filter = 'all'}) =>
      guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/students/health',
            queryParameters: {'filter': filter}, options: _opts());
        return FacultyHealthReply.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyFlagReply> flagStudent(String studentId,
          {required String reason, String? note, String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/students/$studentId/flag',
            data: {
              'reason': reason,
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
            },
            options: _opts(key: _key(key)));
        return FacultyFlagReply.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyStudentAttendance> studentAttendance(String studentId,
          {String? batchId}) =>
      guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/students/$studentId/attendance',
            queryParameters: {if (batchId != null) 'batch_id': batchId},
            options: _opts());
        return FacultyStudentAttendance.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyTicketsReply> tickets({String tab = 'corrections'}) =>
      guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/tickets',
            queryParameters: {'tab': tab}, options: _opts());
        return FacultyTicketsReply.fromJson(_map(bodyOf(res)));
      });

  Future<void> decideCorrection(String id,
          {required bool approve, String? note, String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/tickets/corrections/$id/decide',
            data: {
              'decision': approve ? 'approve' : 'reject',
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
            },
            options: _opts(key: _key(key)));
        bodyOf(res);
      });

  Future<void> replyTagged(String id, {required String message, String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/tickets/tagged/$id/reply',
            data: {'message': message},
            options: _opts(key: _key(key)));
        bodyOf(res);
      });

  Future<FacultyRepair> repair(String id) => guard(() async {
        final res = await _dio.get<Object?>(
            '/team/faculty/tickets/repairs/$id',
            options: _opts());
        return FacultyRepair.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyRepairPhoto> uploadRepairPhoto(
      List<int> bytes, String filename,
      {String? key}) =>
      guard(() async {
        final form = FormData.fromMap({
          'photo': MultipartFile.fromBytes(
            bytes,
            filename: filename.isEmpty ? 'photo.jpg' : filename,
          ),
        });
        final res = await _dio.post<Object?>(
            '/team/faculty/tickets/repairs/photo',
            data: form,
            options: _opts(key: _key(key)));
        return FacultyRepairPhoto.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyRepair> createRepair({
    String? assetId,
    required String problemKind,
    required String impact,
    required String description,
    String? photoPath,
    String? key,
  }) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/tickets/repairs',
            data: {
              if (assetId != null && assetId.isNotEmpty) 'asset_id': assetId,
              'problem_kind': problemKind,
              'impact': impact,
              'description': description,
              if (photoPath != null && photoPath.isNotEmpty)
                'photo_path': photoPath,
            },
            options: _opts(key: _key(key)));
        return FacultyRepair.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyRepair> updateRepair(String id,
          {String? note, String? photoPath, String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/tickets/repairs/$id/update',
            data: {
              if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
              if (photoPath != null && photoPath.isNotEmpty)
                'photo_path': photoPath,
            },
            options: _opts(key: _key(key)));
        return FacultyRepair.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyRepair> closeRepair(String id, {String? key}) =>
      guard(() async {
        final res = await _dio.post<Object?>(
            '/team/faculty/tickets/repairs/$id/close',
            data: const {},
            options: _opts(key: _key(key)));
        return FacultyRepair.fromJson(_map(bodyOf(res)));
      });

  Future<FacultyAssetsReply> assets({String? status, String? type, String? q}) =>
      guard(() async {
        final res = await _dio.get<Object?>('/team/faculty/assets',
            queryParameters: {
              if (status != null && status.isNotEmpty) 'status': status,
              if (type != null && type.isNotEmpty) 'type': type,
              if (q != null && q.isNotEmpty) 'q': q,
            },
            options: _opts());
        return FacultyAssetsReply.fromJson(_map(bodyOf(res)));
      });

  /// The shoot phone / moved-by / was-time fields live on social's own route
  /// (item 30); the faculty router does not duplicate them.
  Future<FacultyShootsReply> shoots() => guard(() async {
        final res =
            await _dio.get<Object?>('/social/me/shoots', options: _opts());
        return FacultyShootsReply.fromJson(_map(bodyOf(res)));
      });
}
