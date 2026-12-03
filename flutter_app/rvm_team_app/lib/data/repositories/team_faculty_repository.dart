import '../../domain/team_faculty_models.dart';
import '../datasources/team_faculty_remote_data_source.dart';

/// Pack 05 faculty reads and writes. One place for the screens to call, so a
/// test can stand in a fake repository without touching getIt's Scheduler
/// registrations (the faculty screens build this directly).
class TeamFacultyRepository {
  TeamFacultyRepository({required TeamFacultyRemoteDataSource remote})
      : _remote = remote;

  final TeamFacultyRemoteDataSource _remote;

  Future<FacultyDayReply> day({required String date}) =>
      _remote.day(date: date);
  Future<FacultyWeekReply> week({required String from, required String to}) =>
      _remote.week(from: from, to: to);
  Future<FacultyBatchList> batches({String? status}) =>
      _remote.batches(status: status);
  Future<FacultyBatchDetail> batch(String batchId) => _remote.batch(batchId);
  Future<FacultyRoster> roster(String batchId, {required String date}) =>
      _remote.roster(batchId, date: date);
  Future<FacultyRosterHistory> rosterHistory(String batchId, {int limit = 10}) =>
      _remote.rosterHistory(batchId, limit: limit);
  Future<FacultyAttendanceLog> attendanceLog(String batchId,
          {int limit = 10, String? before}) =>
      _remote.attendanceLog(batchId, limit: limit, before: before);
  Future<FacultyReopenReply> reopenAttendance(String batchId, String date,
          {String? key}) =>
      _remote.reopenAttendance(batchId, date, key: key);
  Future<FacultyTestsReply> tests(String batchId) => _remote.tests(batchId);
  Future<FacultyBatchModules> batchModules(String batchId) =>
      _remote.batchModules(batchId);
  Future<FacultyCourseModules> courseModules(String courseId) =>
      _remote.courseModules(courseId);
  Future<FacultyHealthReply> studentsHealth({String filter = 'all'}) =>
      _remote.studentsHealth(filter: filter);
  Future<FacultyFlagReply> flagStudent(String studentId,
          {required String reason, String? note, String? key}) =>
      _remote.flagStudent(studentId, reason: reason, note: note, key: key);
  Future<FacultyStudentAttendance> studentAttendance(String studentId,
          {String? batchId}) =>
      _remote.studentAttendance(studentId, batchId: batchId);
  Future<FacultyTicketsReply> tickets({String tab = 'corrections'}) =>
      _remote.tickets(tab: tab);
  Future<void> decideCorrection(String id,
          {required bool approve, String? note, String? key}) =>
      _remote.decideCorrection(id, approve: approve, note: note, key: key);
  Future<void> replyTagged(String id, {required String message, String? key}) =>
      _remote.replyTagged(id, message: message, key: key);
  Future<FacultyRepair> repair(String id) => _remote.repair(id);
  Future<FacultyRepairPhoto> uploadRepairPhoto(
          List<int> bytes, String filename, {String? key}) =>
      _remote.uploadRepairPhoto(bytes, filename, key: key);
  Future<FacultyRepair> createRepair({
    String? assetId,
    required String problemKind,
    required String impact,
    required String description,
    String? photoPath,
    String? key,
  }) =>
      _remote.createRepair(
        assetId: assetId,
        problemKind: problemKind,
        impact: impact,
        description: description,
        photoPath: photoPath,
        key: key,
      );
  Future<FacultyRepair> updateRepair(String id,
          {String? note, String? photoPath, String? key}) =>
      _remote.updateRepair(id, note: note, photoPath: photoPath, key: key);
  Future<FacultyRepair> closeRepair(String id, {String? key}) =>
      _remote.closeRepair(id, key: key);
  Future<FacultyAssetsReply> assets({String? status, String? type, String? q}) =>
      _remote.assets(status: status, type: type, q: q);
  Future<FacultyShootsReply> shoots() => _remote.shoots();
}
