import 'package:equatable/equatable.dart';

/// Pack 05 (#784 items 20–30): the Scheduler's `/api/team/faculty/*` shapes
/// and the shoot fields from `/api/social/me/shoots`.
///
/// The parsing is deliberately forgiving: a field the Scheduler does not send
/// reads as null/empty, and the screen hides the control instead of inventing
/// a value.

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return const {};
}

String _str(Object? value) => value == null ? '' : value.toString();

String? _nullStr(Object? value) {
  final text = _str(value).trim();
  return text.isEmpty ? null : text;
}

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(_str(value)) ?? 0;
}

int? _nullInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(_str(value));
}

num _num(Object? value) {
  if (value is num) return value;
  return num.tryParse(_str(value)) ?? 0;
}

num? _nullNum(Object? value) {
  if (value == null) return null;
  if (value is num) return value;
  return num.tryParse(_str(value));
}

double? _nullDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(_str(value));
}

bool _bool(Object? value) => value == true || _str(value).toLowerCase() == 'true';

List<dynamic> _list(Object? value) => value is List ? value : const [];

List<Map<String, dynamic>> _maps(Object? value) =>
    [for (final item in _list(value)) _map(item)];

String _day(Object? value) {
  final text = _str(value);
  return text.length >= 10 ? text.substring(0, 10) : text;
}

// ── day and week ───────────────────────────────────────────────────────────

class FacultyCourseRef extends Equatable {
  const FacultyCourseRef({required this.id, required this.name, this.shortName});
  final String id, name;
  final String? shortName;

  factory FacultyCourseRef.fromJson(Map<String, dynamic> j) => FacultyCourseRef(
        id: _str(j['id']),
        name: _str(j['name']),
        shortName: _nullStr(j['short_name']),
      );

  @override
  List<Object?> get props => [id, name, shortName];
}

class FacultyTestDue extends Equatable {
  const FacultyTestDue({
    required this.courseId,
    required this.courseName,
    this.courseShortName,
    required this.moduleNo,
    required this.moduleName,
    this.batchId,
    this.batchName,
  });
  final String courseId, courseName;
  final String? courseShortName;
  final int moduleNo;
  final String moduleName;
  final String? batchId, batchName;

  factory FacultyTestDue.fromJson(Map<String, dynamic> j) => FacultyTestDue(
        courseId: _str(j['course_id']),
        courseName: _str(j['course_name']),
        courseShortName: _nullStr(j['course_short_name']),
        moduleNo: _int(j['module_no']),
        moduleName: _str(j['module_name']),
        batchId: _nullStr(j['batch_id']),
        batchName: _nullStr(j['batch_name']),
      );

  @override
  List<Object?> get props =>
      [courseId, courseName, courseShortName, moduleNo, moduleName, batchId, batchName];
}

class FacultyDaySession extends Equatable {
  const FacultyDaySession({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.daysOfWeek,
    this.mode,
    this.room,
    this.locationId,
    this.locationName,
    required this.covered,
    this.originalFacultyId,
    this.originalFacultyName,
    this.substituteFacultyId,
    this.substituteFacultyName,
    this.coveringFacultyName,
    required this.courses,
    required this.testsDue,
    required this.students,
    required this.marked,
    this.markedBy,
    this.markedAt,
  });
  final String id, name;
  final String? startTime, endTime;
  final List<String> daysOfWeek;
  final String? mode, room;
  final int? locationId;
  final String? locationName;
  final bool covered;
  final String? originalFacultyId, originalFacultyName;
  final String? substituteFacultyId, substituteFacultyName;
  final String? coveringFacultyName;
  final List<FacultyCourseRef> courses;
  final List<FacultyTestDue> testsDue;
  final int students;
  final bool marked;
  final String? markedBy;
  final String? markedAt;

  factory FacultyDaySession.fromJson(Map<String, dynamic> j) =>
      FacultyDaySession(
        id: _str(j['id']),
        name: _str(j['name']),
        startTime: _nullStr(j['start_time']),
        endTime: _nullStr(j['end_time']),
        daysOfWeek: [for (final d in _list(j['days_of_week'])) _str(d)],
        mode: _nullStr(j['mode']),
        room: _nullStr(j['room']),
        locationId: _nullInt(j['location_id']),
        locationName: _nullStr(j['location_name']),
        covered: _bool(j['covered']),
        originalFacultyId: _nullStr(j['original_faculty_id']),
        originalFacultyName: _nullStr(j['original_faculty_name']),
        substituteFacultyId: _nullStr(j['substitute_faculty_id']),
        substituteFacultyName: _nullStr(j['substitute_faculty_name']),
        coveringFacultyName: _nullStr(j['covering_faculty_name']),
        courses: [for (final c in _maps(j['courses'])) FacultyCourseRef.fromJson(c)],
        testsDue: [for (final t in _maps(j['tests_due'])) FacultyTestDue.fromJson(t)],
        students: _int(j['students']),
        marked: _bool(j['marked']),
        markedBy: _nullStr(j['marked_by']),
        markedAt: _nullStr(j['marked_at']),
      );

  @override
  List<Object?> get props => [
        id, name, startTime, endTime, daysOfWeek, mode, room, locationId,
        locationName, covered, originalFacultyId, originalFacultyName,
        substituteFacultyId, substituteFacultyName, coveringFacultyName,
        courses, testsDue, students, marked, markedBy, markedAt,
      ];
}

class FacultyDayIndicators extends Equatable {
  const FacultyDayIndicators({
    this.sessionsToday = 0,
    this.markedToday = 0,
    this.todayPercentage = 0,
    this.monthExpected = 0,
    this.monthMarked = 0,
    this.monthPercentage = 0,
    this.activeStudents = 0,
    this.totalStudents = 0,
    this.sessionsWithoutAttendance = 0,
  });
  final int sessionsToday, markedToday, todayPercentage;
  final int monthExpected, monthMarked, monthPercentage;
  final int activeStudents, totalStudents, sessionsWithoutAttendance;

  factory FacultyDayIndicators.fromJson(Map<String, dynamic> j) =>
      FacultyDayIndicators(
        sessionsToday: _int(j['sessions_today']),
        markedToday: _int(j['marked_today']),
        todayPercentage: _int(j['today_percentage']),
        monthExpected: _int(j['month_expected']),
        monthMarked: _int(j['month_marked']),
        monthPercentage: _int(j['month_percentage']),
        activeStudents: _int(j['active_students']),
        totalStudents: _int(j['total_students']),
        sessionsWithoutAttendance: _int(j['sessions_without_attendance']),
      );

  @override
  List<Object?> get props => [
        sessionsToday, markedToday, todayPercentage, monthExpected,
        monthMarked, monthPercentage, activeStudents, totalStudents,
        sessionsWithoutAttendance,
      ];
}

class FacultyDayReply extends Equatable {
  const FacultyDayReply({
    required this.date,
    required this.sessions,
    required this.testsDue,
    required this.testsDueCount,
    required this.shoots,
    required this.openTickets,
    required this.indicators,
    required this.marksEditHours,
  });
  final String date;
  final List<FacultyDaySession> sessions;
  final List<FacultyTestDue> testsDue;
  final int testsDueCount;
  final List<FacultyShoot> shoots;
  final int openTickets;
  final FacultyDayIndicators indicators;
  final int marksEditHours;

  factory FacultyDayReply.fromJson(Map<String, dynamic> j) => FacultyDayReply(
        date: _str(j['date']),
        sessions: [for (final s in _maps(j['sessions'])) FacultyDaySession.fromJson(s)],
        testsDue: [for (final t in _maps(j['tests_due'])) FacultyTestDue.fromJson(t)],
        testsDueCount: _int(j['tests_due_count']),
        shoots: [for (final s in _maps(j['shoots'])) FacultyShoot.fromJson(s)],
        openTickets: _int(j['open_tickets']),
        indicators: FacultyDayIndicators.fromJson(_map(j['indicators'])),
        marksEditHours: _int(_map(j['settings'])['marks_edit_hours']),
      );

  @override
  List<Object?> get props => [
        date, sessions, testsDue, testsDueCount, shoots, openTickets,
        indicators, marksEditHours,
      ];
}

class FacultyFreeSlot extends Equatable {
  const FacultyFreeSlot({required this.day, required this.startTime, required this.endTime});
  final String day, startTime, endTime;

  factory FacultyFreeSlot.fromJson(Map<String, dynamic> j) => FacultyFreeSlot(
        day: _day(j['day']),
        startTime: _str(j['start_time']),
        endTime: _str(j['end_time']),
      );

  @override
  List<Object?> get props => [day, startTime, endTime];
}

class FacultyWeekDay extends Equatable {
  const FacultyWeekDay({
    required this.date,
    required this.weekday,
    required this.off,
    required this.sessions,
    required this.shoots,
    required this.freeSlots,
  });
  final String date, weekday;
  final bool off;
  final List<FacultyDaySession> sessions;
  final List<FacultyShoot> shoots;
  final List<FacultyFreeSlot> freeSlots;

  factory FacultyWeekDay.fromJson(Map<String, dynamic> j) => FacultyWeekDay(
        date: _day(j['date']),
        weekday: _str(j['weekday']),
        off: _bool(j['off']),
        sessions: [for (final s in _maps(j['sessions'])) FacultyDaySession.fromJson(s)],
        shoots: [for (final s in _maps(j['shoots'])) FacultyShoot.fromJson(s)],
        freeSlots: [for (final f in _maps(j['free_slots'])) FacultyFreeSlot.fromJson(f)],
      );

  @override
  List<Object?> get props => [date, weekday, off, sessions, shoots, freeSlots];
}

class FacultyWeekReply extends Equatable {
  const FacultyWeekReply({
    required this.from,
    required this.to,
    required this.freeSlotsAvailable,
    required this.days,
  });
  final String from, to;
  final bool freeSlotsAvailable;
  final List<FacultyWeekDay> days;

  factory FacultyWeekReply.fromJson(Map<String, dynamic> j) => FacultyWeekReply(
        from: _day(j['from']),
        to: _day(j['to']),
        freeSlotsAvailable: _bool(j['free_slots_available']),
        days: [for (final d in _maps(j['days'])) FacultyWeekDay.fromJson(d)],
      );

  @override
  List<Object?> get props => [from, to, freeSlotsAvailable, days];
}

// ── batches and modules ────────────────────────────────────────────────────

class FacultyModule extends Equatable {
  const FacultyModule({
    required this.moduleNo,
    required this.name,
    required this.source,
    required this.tested,
    required this.started,
    required this.status,
    required this.nextUntested,
  });
  final int moduleNo;
  final String name, source, status;
  final bool tested, started, nextUntested;

  factory FacultyModule.fromJson(Map<String, dynamic> j) => FacultyModule(
        moduleNo: _int(j['module_no']),
        name: _str(j['name']),
        source: _str(j['source']),
        tested: _bool(j['tested']),
        started: _bool(j['started']),
        status: _str(j['status']),
        nextUntested: _bool(j['next_untested']),
      );

  @override
  List<Object?> get props =>
      [moduleNo, name, source, tested, started, status, nextUntested];
}

class FacultyModuleCourse extends Equatable {
  const FacultyModuleCourse({
    required this.courseId,
    required this.courseName,
    this.shortName,
    required this.modules,
    this.currentModule,
    this.nextUntested,
  });
  final String courseId, courseName;
  final String? shortName;
  final List<FacultyModule> modules;
  final String? currentModule;
  final FacultyModule? nextUntested;

  factory FacultyModuleCourse.fromJson(Map<String, dynamic> j) {
    final next = _map(j['next_untested']);
    return FacultyModuleCourse(
      courseId: _str(j['course_id']),
      courseName: _str(j['course_name']),
      shortName: _nullStr(j['short_name']),
      modules: [for (final m in _maps(j['modules'])) FacultyModule.fromJson(m)],
      currentModule: _nullStr(j['current_module']),
      nextUntested: next.isEmpty ? null : FacultyModule.fromJson(next),
    );
  }

  @override
  List<Object?> get props =>
      [courseId, courseName, shortName, modules, currentModule, nextUntested];
}

class FacultyCourseProgress extends Equatable {
  const FacultyCourseProgress({
    required this.id,
    required this.name,
    this.shortName,
    required this.modulesTotal,
    required this.modulesTested,
    this.progressPct,
    this.currentModule,
    this.nextTestModule,
  });
  final String id, name;
  final String? shortName;
  final int modulesTotal, modulesTested;
  final double? progressPct;
  final String? currentModule, nextTestModule;

  factory FacultyCourseProgress.fromJson(Map<String, dynamic> j) =>
      FacultyCourseProgress(
        id: _str(j['id']),
        name: _str(j['name']),
        shortName: _nullStr(j['short_name']),
        modulesTotal: _int(j['modules_total']),
        modulesTested: _int(j['modules_tested']),
        progressPct: _nullDouble(j['progress_pct']),
        currentModule: _nullStr(j['current_module']),
        nextTestModule: _nullStr(j['next_test_module']),
      );

  @override
  List<Object?> get props => [
        id, name, shortName, modulesTotal, modulesTested, progressPct,
        currentModule, nextTestModule,
      ];
}

class FacultyBatchSummary extends Equatable {
  const FacultyBatchSummary({
    required this.id,
    required this.name,
    required this.status,
    this.startDate,
    this.endDate,
    this.startTime,
    this.endTime,
    required this.daysOfWeek,
    this.mode,
    this.room,
    this.locationId,
    this.locationName,
    this.facultyId,
    required this.covered,
    required this.courses,
    required this.courseShortCodes,
    required this.students,
    required this.rosterCount,
    required this.feeHoldCount,
    this.attendancePct,
  });
  final String id, name, status;
  final String? startDate, endDate, startTime, endTime;
  final List<String> daysOfWeek;
  final String? mode, room;
  final int? locationId;
  final String? locationName, facultyId;
  final bool covered;
  final List<FacultyCourseProgress> courses;
  final List<String> courseShortCodes;
  final int students, rosterCount, feeHoldCount;
  final double? attendancePct;

  factory FacultyBatchSummary.fromJson(Map<String, dynamic> j) =>
      FacultyBatchSummary(
        id: _str(j['id']),
        name: _str(j['name']),
        status: _str(j['status']),
        startDate: _nullStr(j['start_date']),
        endDate: _nullStr(j['end_date']),
        startTime: _nullStr(j['start_time']),
        endTime: _nullStr(j['end_time']),
        daysOfWeek: [for (final d in _list(j['days_of_week'])) _str(d)],
        mode: _nullStr(j['mode']),
        room: _nullStr(j['room']),
        locationId: _nullInt(j['location_id']),
        locationName: _nullStr(j['location_name']),
        facultyId: _nullStr(j['faculty_id']),
        covered: _bool(j['covered']),
        courses: [for (final c in _maps(j['courses'])) FacultyCourseProgress.fromJson(c)],
        courseShortCodes: [for (final c in _list(j['course_short_codes'])) _str(c)],
        students: _int(j['students']),
        rosterCount: _int(j['roster_count']),
        feeHoldCount: _int(j['fee_hold_count']),
        attendancePct: _nullDouble(j['attendance_pct']),
      );

  @override
  List<Object?> get props => [
        id, name, status, startDate, endDate, startTime, endTime, daysOfWeek,
        mode, room, locationId, locationName, facultyId, covered, courses,
        courseShortCodes, students, rosterCount, feeHoldCount, attendancePct,
      ];
}

class FacultyBatchList extends Equatable {
  const FacultyBatchList({
    this.status,
    required this.counts,
    required this.batches,
  });
  final String? status;
  final Map<String, int> counts;
  final List<FacultyBatchSummary> batches;

  factory FacultyBatchList.fromJson(Map<String, dynamic> j) => FacultyBatchList(
        status: _nullStr(j['status']),
        counts: {
          for (final entry in _map(j['counts']).entries)
            entry.key: _int(entry.value),
        },
        batches: [for (final b in _maps(j['batches'])) FacultyBatchSummary.fromJson(b)],
      );

  @override
  List<Object?> get props => [status, counts, batches];
}

class FacultyBatchDetail extends Equatable {
  const FacultyBatchDetail({
    required this.id,
    required this.name,
    required this.status,
    this.startDate,
    this.endDate,
    this.startTime,
    this.endTime,
    required this.daysOfWeek,
    this.mode,
    this.room,
    this.locationId,
    this.locationName,
    this.facultyId,
    required this.covered,
    required this.courses,
    required this.rosterCount,
    required this.joinedCount,
    required this.feeHoldCount,
    this.attendancePct,
    required this.modules,
    this.currentModule,
    this.nextTestModule,
  });
  final String id, name, status;
  final String? startDate, endDate, startTime, endTime;
  final List<String> daysOfWeek;
  final String? mode, room;
  final int? locationId;
  final String? locationName, facultyId;
  final bool covered;
  final List<FacultyCourseRef> courses;
  final int rosterCount, joinedCount, feeHoldCount;
  final double? attendancePct;
  final List<FacultyModuleCourse> modules;
  final String? currentModule, nextTestModule;

  factory FacultyBatchDetail.fromJson(Map<String, dynamic> j) => FacultyBatchDetail(
        id: _str(j['id']),
        name: _str(j['name']),
        status: _str(j['status']),
        startDate: _nullStr(j['start_date']),
        endDate: _nullStr(j['end_date']),
        startTime: _nullStr(j['start_time']),
        endTime: _nullStr(j['end_time']),
        daysOfWeek: [for (final d in _list(j['days_of_week'])) _str(d)],
        mode: _nullStr(j['mode']),
        room: _nullStr(j['room']),
        locationId: _nullInt(j['location_id']),
        locationName: _nullStr(j['location_name']),
        facultyId: _nullStr(j['faculty_id']),
        covered: _bool(j['covered']),
        courses: [for (final c in _maps(j['courses'])) FacultyCourseRef.fromJson(c)],
        rosterCount: _int(j['roster_count']),
        joinedCount: _int(j['joined_count']),
        feeHoldCount: _int(j['fee_hold_count']),
        attendancePct: _nullDouble(j['attendance_pct']),
        modules: [for (final m in _maps(j['modules'])) FacultyModuleCourse.fromJson(m)],
        currentModule: _nullStr(j['current_module']),
        nextTestModule: _nullStr(j['next_test_module']),
      );

  @override
  List<Object?> get props => [
        id, name, status, startDate, endDate, startTime, endTime, daysOfWeek,
        mode, room, locationId, locationName, facultyId, covered, courses,
        rosterCount, joinedCount, feeHoldCount, attendancePct, modules,
        currentModule, nextTestModule,
      ];
}

class FacultyBatchModules extends Equatable {
  const FacultyBatchModules({required this.batchId, required this.batchName, required this.courses});
  final String batchId, batchName;
  final List<FacultyModuleCourse> courses;

  factory FacultyBatchModules.fromJson(Map<String, dynamic> j) => FacultyBatchModules(
        batchId: _str(j['batch_id']),
        batchName: _str(j['batch_name']),
        courses: [for (final c in _maps(j['courses'])) FacultyModuleCourse.fromJson(c)],
      );

  @override
  List<Object?> get props => [batchId, batchName, courses];
}

class FacultyCourseModules extends Equatable {
  const FacultyCourseModules({
    required this.courseId,
    required this.courseName,
    this.shortName,
    required this.modules,
    this.currentModule,
    required this.notStarted,
  });
  final String courseId, courseName;
  final String? shortName;
  final List<FacultyModule> modules;
  final String? currentModule;
  final List<String> notStarted;

  factory FacultyCourseModules.fromJson(Map<String, dynamic> j) => FacultyCourseModules(
        courseId: _str(j['course_id']),
        courseName: _str(j['course_name']),
        shortName: _nullStr(j['short_name']),
        modules: [for (final m in _maps(j['modules'])) FacultyModule.fromJson(m)],
        currentModule: _nullStr(j['current_module']),
        notStarted: [for (final n in _list(j['not_started'])) _str(n)],
      );

  @override
  List<Object?> get props => [courseId, courseName, shortName, modules, currentModule, notStarted];
}

// ── roster and attendance ──────────────────────────────────────────────────

class FacultyDot extends Equatable {
  const FacultyDot({required this.date, required this.state});
  final String date, state;

  bool? get present => switch (state) {
        'present' => true,
        'absent' => false,
        _ => null,
      };

  factory FacultyDot.fromJson(Map<String, dynamic> j) =>
      FacultyDot(date: _day(j['date']), state: _str(j['state']));

  @override
  List<Object?> get props => [date, state];
}

class FacultyRosterStudent extends Equatable {
  const FacultyRosterStudent({
    required this.id,
    this.fullName,
    this.admissionNumber,
    this.joinedAt,
    this.marked,
    this.absentReason,
    required this.feeHold,
    this.attendancePct,
    required this.lastClasses,
  });
  final String id;
  final String? fullName, admissionNumber, joinedAt;
  final String? marked, absentReason;
  final bool feeHold;
  final double? attendancePct;
  final List<FacultyDot> lastClasses;

  bool get isPresent => marked == 'present';
  bool get isAbsent => marked == 'absent';
  bool get isMarked => marked != null;

  factory FacultyRosterStudent.fromJson(Map<String, dynamic> j) =>
      FacultyRosterStudent(
        id: _str(j['id']),
        fullName: _nullStr(j['full_name']),
        admissionNumber: _nullStr(j['admission_number']),
        joinedAt: _nullStr(j['joined_at']),
        marked: _nullStr(j['marked']),
        absentReason: _nullStr(j['absent_reason']),
        feeHold: _bool(j['fee_hold']),
        attendancePct: _nullDouble(j['attendance_pct']),
        lastClasses: [for (final d in _maps(j['last_classes'])) FacultyDot.fromJson(d)],
      );

  @override
  List<Object?> get props => [
        id, fullName, admissionNumber, joinedAt, marked, absentReason,
        feeHold, attendancePct, lastClasses,
      ];
}

class FacultyRoster extends Equatable {
  const FacultyRoster({
    required this.batchId,
    required this.batchName,
    this.room,
    this.startTime,
    this.endTime,
    required this.date,
    required this.alreadyMarked,
    required this.canEdit,
    required this.canReopen,
    required this.reopened,
    this.editUntil,
    this.markedBy,
    this.markedAt,
    required this.students,
  });
  final String batchId, batchName;
  final String? room, startTime, endTime;
  final String date;
  final bool alreadyMarked, canEdit, canReopen, reopened;
  final String? editUntil, markedBy, markedAt;
  final List<FacultyRosterStudent> students;

  factory FacultyRoster.fromJson(Map<String, dynamic> j) {
    final batch = _map(j['batch']);
    return FacultyRoster(
      batchId: _str(batch['id']),
      batchName: _str(batch['name']),
      room: _nullStr(batch['room']),
      startTime: _nullStr(batch['start_time']),
      endTime: _nullStr(batch['end_time']),
      date: _day(j['date']),
      alreadyMarked: _bool(j['already_marked']),
      canEdit: _bool(j['can_edit']),
      canReopen: _bool(j['can_reopen']),
      reopened: _bool(j['reopened']),
      editUntil: _nullStr(j['edit_until']),
      markedBy: _nullStr(j['marked_by']),
      markedAt: _nullStr(j['marked_at']),
      students: [for (final s in _maps(j['students'])) FacultyRosterStudent.fromJson(s)],
    );
  }

  @override
  List<Object?> get props => [
        batchId, batchName, room, startTime, endTime, date, alreadyMarked,
        canEdit, canReopen, reopened, editUntil, markedBy, markedAt, students,
      ];
}

class FacultyHistoryStudent extends Equatable {
  const FacultyHistoryStudent({
    required this.id,
    this.fullName,
    this.admissionNumber,
    this.attendancePct,
    required this.dots,
  });
  final String id;
  final String? fullName, admissionNumber;
  final double? attendancePct;
  final List<FacultyDot> dots;

  factory FacultyHistoryStudent.fromJson(Map<String, dynamic> j) => FacultyHistoryStudent(
        id: _str(j['id']),
        fullName: _nullStr(j['full_name']),
        admissionNumber: _nullStr(j['admission_number']),
        attendancePct: _nullDouble(j['attendance_pct']),
        dots: [for (final d in _maps(j['dots'])) FacultyDot.fromJson(d)],
      );

  @override
  List<Object?> get props => [id, fullName, admissionNumber, attendancePct, dots];
}

class FacultyRosterHistory extends Equatable {
  const FacultyRosterHistory({
    required this.batchId,
    required this.batchName,
    required this.days,
    required this.students,
  });
  final String batchId, batchName;
  final List<String> days;
  final List<FacultyHistoryStudent> students;

  factory FacultyRosterHistory.fromJson(Map<String, dynamic> j) => FacultyRosterHistory(
        batchId: _str(j['batch_id']),
        batchName: _str(j['batch_name']),
        days: [for (final d in _list(j['days'])) _day(d)],
        students: [for (final s in _maps(j['students'])) FacultyHistoryStudent.fromJson(s)],
      );

  @override
  List<Object?> get props => [batchId, batchName, days, students];
}

class FacultyLogDay extends Equatable {
  const FacultyLogDay({
    required this.date,
    required this.present,
    required this.absent,
    required this.total,
    this.markedBy,
    this.markedAt,
    required this.canEdit,
  });
  final String date;
  final int present, absent, total;
  final String? markedBy, markedAt;
  final bool canEdit;

  factory FacultyLogDay.fromJson(Map<String, dynamic> j) => FacultyLogDay(
        date: _day(j['date']),
        present: _int(j['present']),
        absent: _int(j['absent']),
        total: _int(j['total']),
        markedBy: _nullStr(j['marked_by']),
        markedAt: _nullStr(j['marked_at']),
        canEdit: _bool(j['can_edit']),
      );

  @override
  List<Object?> get props => [date, present, absent, total, markedBy, markedAt, canEdit];
}

class FacultyAttendanceLog extends Equatable {
  const FacultyAttendanceLog({
    required this.batchId,
    required this.batchName,
    required this.days,
  });
  final String batchId, batchName;
  final List<FacultyLogDay> days;

  factory FacultyAttendanceLog.fromJson(Map<String, dynamic> j) => FacultyAttendanceLog(
        batchId: _str(j['batch_id']),
        batchName: _str(j['batch_name']),
        days: [for (final d in _maps(j['days'])) FacultyLogDay.fromJson(d)],
      );

  @override
  List<Object?> get props => [batchId, batchName, days];
}

class FacultyReopenReply extends Equatable {
  const FacultyReopenReply({
    required this.batchId,
    required this.date,
    required this.reopened,
    required this.canEdit,
    this.editUntil,
  });
  final String batchId, date;
  final bool reopened, canEdit;
  final String? editUntil;

  factory FacultyReopenReply.fromJson(Map<String, dynamic> j) => FacultyReopenReply(
        batchId: _str(j['batch_id']),
        date: _day(j['date']),
        reopened: _bool(j['reopened']),
        canEdit: _bool(j['can_edit']),
        editUntil: _nullStr(j['edit_until']),
      );

  @override
  List<Object?> get props => [batchId, date, reopened, canEdit, editUntil];
}

// ── tests ──────────────────────────────────────────────────────────────────

class FacultyTestScore extends Equatable {
  const FacultyTestScore({
    required this.studentId,
    this.name,
    this.marks,
    required this.absent,
    this.pct,
  });
  final String studentId;
  final String? name;
  final num? marks;
  final bool absent;
  final double? pct;

  factory FacultyTestScore.fromJson(Map<String, dynamic> j) => FacultyTestScore(
        studentId: _str(j['student_id']),
        name: _nullStr(j['name']),
        marks: _nullNum(j['marks']),
        absent: _bool(j['absent']),
        pct: _nullDouble(j['pct']),
      );

  @override
  List<Object?> get props => [studentId, name, marks, absent, pct];
}

class FacultyTestRow extends Equatable {
  const FacultyTestRow({
    required this.id,
    required this.batchId,
    required this.courseId,
    required this.moduleName,
    required this.maxMarks,
    required this.testDate,
    this.enteredBy,
    this.enteredByName,
    this.enteredAt,
    this.updatedAt,
    required this.editable,
    this.editUntil,
    required this.readOnly,
    this.readOnlyReason,
    required this.pastModule,
    this.moduleStatus,
    required this.scores,
    this.averagePct,
  });
  final String id, batchId, courseId, moduleName;
  final num maxMarks;
  final String testDate;
  final String? enteredBy, enteredByName, enteredAt, updatedAt;
  final bool editable;
  final String? editUntil;
  final bool readOnly;
  final String? readOnlyReason;
  final bool pastModule;
  final String? moduleStatus;
  final List<FacultyTestScore> scores;
  final double? averagePct;

  factory FacultyTestRow.fromJson(Map<String, dynamic> j) => FacultyTestRow(
        id: _str(j['id']),
        batchId: _str(j['batch_id']),
        courseId: _str(j['course_id']),
        moduleName: _str(j['module_name']),
        maxMarks: _num(j['max_marks']),
        testDate: _day(j['test_date']),
        enteredBy: _nullStr(j['entered_by']),
        enteredByName: _nullStr(j['entered_by_name']),
        enteredAt: _nullStr(j['entered_at']),
        updatedAt: _nullStr(j['updated_at']),
        editable: _bool(j['editable']),
        editUntil: _nullStr(j['edit_until']),
        readOnly: _bool(j['read_only']),
        readOnlyReason: _nullStr(j['read_only_reason']),
        pastModule: _bool(j['past_module']),
        moduleStatus: _nullStr(j['module_status']),
        scores: [for (final s in _maps(j['scores'])) FacultyTestScore.fromJson(s)],
        averagePct: _nullDouble(j['average_pct']),
      );

  @override
  List<Object?> get props => [
        id, batchId, courseId, moduleName, maxMarks, testDate, enteredBy,
        enteredByName, enteredAt, updatedAt, editable, editUntil, readOnly,
        readOnlyReason, pastModule, moduleStatus, scores, averagePct,
      ];
}

class FacultyTestsReply extends Equatable {
  const FacultyTestsReply({
    required this.batchId,
    required this.batchName,
    required this.tests,
    required this.modules,
    required this.dueTests,
    required this.marksEditHours,
    required this.lowScorePct,
  });
  final String batchId, batchName;
  final List<FacultyTestRow> tests;
  final List<FacultyModuleCourse> modules;
  final List<FacultyTestDue> dueTests;
  final int marksEditHours;
  final int lowScorePct;

  factory FacultyTestsReply.fromJson(Map<String, dynamic> j) => FacultyTestsReply(
        batchId: _str(j['batch_id']),
        batchName: _str(j['batch_name']),
        tests: [for (final t in _maps(j['tests'])) FacultyTestRow.fromJson(t)],
        modules: [for (final m in _maps(j['modules'])) FacultyModuleCourse.fromJson(m)],
        dueTests: [for (final d in _maps(j['due_tests'])) FacultyTestDue.fromJson(d)],
        marksEditHours: _int(_map(j['settings'])['marks_edit_hours']),
        lowScorePct: _int(_map(j['settings'])['low_score_pct']),
      );

  @override
  List<Object?> get props =>
      [batchId, batchName, tests, modules, dueTests, marksEditHours, lowScorePct];
}

// ── student health ─────────────────────────────────────────────────────────

class FacultyHealthStudent extends Equatable {
  const FacultyHealthStudent({
    required this.id,
    this.name,
    this.admissionNumber,
    required this.batchNames,
    this.attendancePct,
    required this.absentStreak,
    this.lowScorePct,
    required this.reasons,
    required this.amTold,
    this.flaggedAt,
  });
  final String id;
  final String? name, admissionNumber;
  final List<String> batchNames;
  final double? attendancePct;
  final int absentStreak;
  final double? lowScorePct;
  final List<String> reasons;
  final bool amTold;
  final String? flaggedAt;

  factory FacultyHealthStudent.fromJson(Map<String, dynamic> j) => FacultyHealthStudent(
        id: _str(j['id']),
        name: _nullStr(j['name']),
        admissionNumber: _nullStr(j['admission_number']),
        batchNames: [for (final b in _list(j['batch_names'])) _str(b)],
        attendancePct: _nullDouble(j['attendance_pct']),
        absentStreak: _int(j['absent_streak']),
        lowScorePct: _nullDouble(j['low_score_pct']),
        reasons: [for (final r in _list(j['reasons'])) _str(r)],
        amTold: _bool(j['am_told']),
        flaggedAt: _nullStr(j['flagged_at']),
      );

  @override
  List<Object?> get props => [
        id, name, admissionNumber, batchNames, attendancePct, absentStreak,
        lowScorePct, reasons, amTold, flaggedAt,
      ];
}

class FacultyHealthThresholds extends Equatable {
  const FacultyHealthThresholds({
    this.attendanceUnderPct = 75,
    this.absentStreak = 3,
    this.lowScorePct = 40,
  });
  final int attendanceUnderPct, absentStreak, lowScorePct;

  factory FacultyHealthThresholds.fromJson(Map<String, dynamic> j) =>
      FacultyHealthThresholds(
        attendanceUnderPct: _int(j['attendance_under_pct']),
        absentStreak: _int(j['absent_streak']),
        lowScorePct: _int(j['low_score_pct']),
      );

  @override
  List<Object?> get props => [attendanceUnderPct, absentStreak, lowScorePct];
}

class FacultyHealthReply extends Equatable {
  const FacultyHealthReply({
    required this.filter,
    required this.counts,
    required this.thresholds,
    required this.students,
  });
  final String filter;
  final Map<String, int> counts;
  final FacultyHealthThresholds thresholds;
  final List<FacultyHealthStudent> students;

  factory FacultyHealthReply.fromJson(Map<String, dynamic> j) => FacultyHealthReply(
        filter: _str(j['filter']),
        counts: {for (final e in _map(j['counts']).entries) e.key: _int(e.value)},
        thresholds: FacultyHealthThresholds.fromJson(_map(j['thresholds'])),
        students: [for (final s in _maps(j['students'])) FacultyHealthStudent.fromJson(s)],
      );

  @override
  List<Object?> get props => [filter, counts, thresholds, students];
}

class FacultyFlagReply extends Equatable {
  const FacultyFlagReply({
    required this.id,
    required this.studentId,
    required this.reason,
    required this.amTold,
    required this.status,
    this.flaggedAt,
  });
  final String id, studentId, reason, status;
  final bool amTold;
  final String? flaggedAt;

  factory FacultyFlagReply.fromJson(Map<String, dynamic> j) => FacultyFlagReply(
        id: _str(j['id']),
        studentId: _str(j['student_id']),
        reason: _str(j['reason']),
        amTold: _bool(j['am_told']),
        status: _str(j['status']),
        flaggedAt: _nullStr(j['flagged_at']),
      );

  @override
  List<Object?> get props => [id, studentId, reason, amTold, status, flaggedAt];
}

class FacultyStudentBatchAttendance extends Equatable {
  const FacultyStudentBatchAttendance({
    required this.batchId,
    this.batchName,
    this.attendancePct,
    required this.absentStreak,
    required this.lastClasses,
  });
  final String batchId;
  final String? batchName;
  final double? attendancePct;
  final int absentStreak;
  final List<FacultyDot> lastClasses;

  factory FacultyStudentBatchAttendance.fromJson(Map<String, dynamic> j) =>
      FacultyStudentBatchAttendance(
        batchId: _str(j['batch_id']),
        batchName: _nullStr(j['batch_name']),
        attendancePct: _nullDouble(j['attendance_pct']),
        absentStreak: _int(j['absent_streak']),
        lastClasses: [for (final d in _maps(j['last_classes'])) FacultyDot.fromJson(d)],
      );

  @override
  List<Object?> get props =>
      [batchId, batchName, attendancePct, absentStreak, lastClasses];
}

class FacultyStudentDay extends Equatable {
  const FacultyStudentDay({
    required this.date,
    required this.batchId,
    required this.state,
    this.absentReason,
  });
  final String date, batchId, state;
  final String? absentReason;

  factory FacultyStudentDay.fromJson(Map<String, dynamic> j) => FacultyStudentDay(
        date: _day(j['date']),
        batchId: _str(j['batch_id']),
        state: _str(j['state']),
        absentReason: _nullStr(j['absent_reason']),
      );

  @override
  List<Object?> get props => [date, batchId, state, absentReason];
}

class FacultyStudentAttendance extends Equatable {
  const FacultyStudentAttendance({
    required this.studentId,
    this.name,
    this.admissionNumber,
    this.attendancePct,
    required this.lastClasses,
    required this.batches,
    required this.days,
  });
  final String studentId;
  final String? name, admissionNumber;
  final double? attendancePct;
  final List<FacultyDot> lastClasses;
  final List<FacultyStudentBatchAttendance> batches;
  final List<FacultyStudentDay> days;

  factory FacultyStudentAttendance.fromJson(Map<String, dynamic> j) =>
      FacultyStudentAttendance(
        studentId: _str(j['student_id']),
        name: _nullStr(j['name']),
        admissionNumber: _nullStr(j['admission_number']),
        attendancePct: _nullDouble(j['attendance_pct']),
        lastClasses: [for (final d in _maps(j['last_classes'])) FacultyDot.fromJson(d)],
        batches: [
          for (final b in _maps(j['batches']))
            FacultyStudentBatchAttendance.fromJson(b),
        ],
        days: [for (final d in _maps(j['days'])) FacultyStudentDay.fromJson(d)],
      );

  @override
  List<Object?> get props =>
      [studentId, name, admissionNumber, attendancePct, lastClasses, batches, days];
}

// ── tickets and repairs ────────────────────────────────────────────────────

class FacultyCorrection extends Equatable {
  const FacultyCorrection({
    required this.id,
    required this.studentId,
    this.studentName,
    this.admissionNumber,
    required this.batchId,
    this.batchName,
    required this.sessionDate,
    required this.reason,
    required this.status,
    this.createdAt,
    required this.overdue,
    this.decidedAt,
    this.decisionNote,
  });
  final String id, studentId;
  final String? studentName, admissionNumber;
  final String batchId;
  final String? batchName;
  final String sessionDate, reason, status;
  final String? createdAt;
  final bool overdue;
  final String? decidedAt, decisionNote;

  bool get open => status.toLowerCase() == 'open';

  factory FacultyCorrection.fromJson(Map<String, dynamic> j) => FacultyCorrection(
        id: _str(j['id']),
        studentId: _str(j['student_id']),
        studentName: _nullStr(j['student_name']),
        admissionNumber: _nullStr(j['admission_number']),
        batchId: _str(j['batch_id']),
        batchName: _nullStr(j['batch_name']),
        sessionDate: _day(j['session_date']),
        reason: _str(j['reason']),
        status: _str(j['status']),
        createdAt: _nullStr(j['created_at']),
        overdue: _bool(j['overdue']),
        decidedAt: _nullStr(j['decided_at']),
        decisionNote: _nullStr(j['decision_note']),
      );

  @override
  List<Object?> get props => [
        id, studentId, studentName, admissionNumber, batchId, batchName,
        sessionDate, reason, status, createdAt, overdue, decidedAt, decisionNote,
      ];
}

class FacultyTaggedTicket extends Equatable {
  const FacultyTaggedTicket({
    required this.id,
    required this.title,
    required this.summary,
    required this.status,
    this.priority,
    this.category,
    this.messageCount = 0,
    required this.open,
    this.createdAt,
    this.updatedAt,
  });
  final String id, title, summary, status;
  final String? priority, category;
  final int messageCount;
  final bool open;
  final String? createdAt, updatedAt;

  factory FacultyTaggedTicket.fromJson(Map<String, dynamic> j) => FacultyTaggedTicket(
        id: _str(j['id']),
        title: _str(j['title']),
        summary: _str(j['summary']),
        status: _str(j['status']),
        priority: _nullStr(j['priority']),
        category: _nullStr(j['category']),
        messageCount: _int(j['message_count']),
        open: _bool(j['open']),
        createdAt: _nullStr(j['created_at']),
        updatedAt: _nullStr(j['updated_at']),
      );

  @override
  List<Object?> get props => [
        id, title, summary, status, priority, category, messageCount, open,
        createdAt, updatedAt,
      ];
}

class FacultyRepair extends Equatable {
  const FacultyRepair({
    required this.id,
    this.assetId,
    this.assetLabel,
    required this.problemKind,
    required this.impact,
    required this.description,
    this.photoPath,
    this.photoUrl,
    required this.status,
    this.infraTicketId,
    required this.open,
    this.createdAt,
    this.updatedAt,
    this.closedAt,
    this.updates = const [],
  });
  final String id;
  final String? assetId, assetLabel;
  final String problemKind, impact, description;
  final String? photoPath, photoUrl;
  final String status;
  final String? infraTicketId;
  final bool open;
  final String? createdAt, updatedAt, closedAt;
  final List<FacultyRepairUpdate> updates;

  factory FacultyRepair.fromJson(Map<String, dynamic> j) => FacultyRepair(
        id: _str(j['id']),
        assetId: _nullStr(j['asset_id']),
        assetLabel: _nullStr(j['asset_label']),
        problemKind: _str(j['problem_kind']),
        impact: _str(j['impact']),
        description: _str(j['description']),
        photoPath: _nullStr(j['photo_path']),
        photoUrl: _nullStr(j['photo_url']),
        status: _str(j['status']),
        infraTicketId: _nullStr(j['infra_ticket_id']),
        open: _bool(j['open']),
        createdAt: _nullStr(j['created_at']),
        updatedAt: _nullStr(j['updated_at']),
        closedAt: _nullStr(j['closed_at']),
        updates: [for (final u in _maps(j['updates'])) FacultyRepairUpdate.fromJson(u)],
      );

  @override
  List<Object?> get props => [
        id, assetId, assetLabel, problemKind, impact, description, photoPath,
        photoUrl, status, infraTicketId, open, createdAt, updatedAt, closedAt,
        updates,
      ];
}

class FacultyRepairUpdate extends Equatable {
  const FacultyRepairUpdate({
    required this.id,
    required this.note,
    this.photoPath,
    this.addedBy,
    this.addedAt,
  });
  final String id, note;
  final String? photoPath, addedBy, addedAt;

  factory FacultyRepairUpdate.fromJson(Map<String, dynamic> j) => FacultyRepairUpdate(
        id: _str(j['id']),
        note: _str(j['note']),
        photoPath: _nullStr(j['photo_path']),
        addedBy: _nullStr(j['added_by']),
        addedAt: _nullStr(j['added_at']),
      );

  @override
  List<Object?> get props => [id, note, photoPath, addedBy, addedAt];
}

class FacultyTicketsReply extends Equatable {
  const FacultyTicketsReply({
    required this.tab,
    required this.counts,
    required this.corrections,
    required this.tagged,
    required this.repairs,
  });
  final String tab;
  final Map<String, int> counts;
  final List<FacultyCorrection> corrections;
  final List<FacultyTaggedTicket> tagged;
  final List<FacultyRepair> repairs;

  factory FacultyTicketsReply.fromJson(Map<String, dynamic> j) => FacultyTicketsReply(
        tab: _str(j['tab']),
        counts: {for (final e in _map(j['counts']).entries) e.key: _int(e.value)},
        corrections: [for (final c in _maps(j['corrections'])) FacultyCorrection.fromJson(c)],
        tagged: [for (final t in _maps(j['tagged'])) FacultyTaggedTicket.fromJson(t)],
        repairs: [for (final r in _maps(j['repairs'])) FacultyRepair.fromJson(r)],
      );

  @override
  List<Object?> get props => [tab, counts, corrections, tagged, repairs];
}

class FacultyAsset extends Equatable {
  const FacultyAsset({
    required this.id,
    this.assetCode,
    required this.assetType,
    this.identifier,
    this.makeModel,
    required this.quantity,
    required this.holderType,
    this.holderName,
    this.holderDesignation,
    this.place,
    required this.status,
  });
  final String id;
  final String? assetCode;
  final String assetType;
  final String? identifier, makeModel;
  final num quantity;
  final String holderType;
  final String? holderName, holderDesignation, place;
  final String status;

  String get label =>
      [assetType, identifier ?? makeModel].whereType<String>().where((s) => s.isNotEmpty).join(' - ');

  factory FacultyAsset.fromJson(Map<String, dynamic> j) => FacultyAsset(
        id: _str(j['id']),
        assetCode: _nullStr(j['asset_code']),
        assetType: _str(j['asset_type']),
        identifier: _nullStr(j['identifier']),
        makeModel: _nullStr(j['make_model']),
        quantity: _num(j['quantity']),
        holderType: _str(j['holder_type']),
        holderName: _nullStr(j['holder_name']),
        holderDesignation: _nullStr(j['holder_designation']),
        place: _nullStr(j['place']),
        status: _str(j['status']),
      );

  @override
  List<Object?> get props => [
        id, assetCode, assetType, identifier, makeModel, quantity, holderType,
        holderName, holderDesignation, place, status,
      ];
}

class FacultyAssetsReply extends Equatable {
  const FacultyAssetsReply({this.branchId, required this.assets});
  final int? branchId;
  final List<FacultyAsset> assets;

  factory FacultyAssetsReply.fromJson(Map<String, dynamic> j) => FacultyAssetsReply(
        branchId: _nullInt(j['branch_id']),
        assets: [for (final a in _maps(j['assets'])) FacultyAsset.fromJson(a)],
      );

  @override
  List<Object?> get props => [branchId, assets];
}

class FacultyRepairPhoto extends Equatable {
  const FacultyRepairPhoto({
    required this.path,
    this.signedUrl,
    this.mimeType,
    this.sizeBytes,
  });
  final String path;
  final String? signedUrl, mimeType;
  final int? sizeBytes;

  factory FacultyRepairPhoto.fromJson(Map<String, dynamic> j) => FacultyRepairPhoto(
        path: _str(j['path']),
        signedUrl: _nullStr(j['signed_url']),
        mimeType: _nullStr(j['mime_type']),
        sizeBytes: _nullInt(j['size_bytes']),
      );

  @override
  List<Object?> get props => [path, signedUrl, mimeType, sizeBytes];
}

// ── shoots (item 30) ───────────────────────────────────────────────────────

class FacultyShootPerson extends Equatable {
  const FacultyShootPerson({
    required this.employeeId,
    this.name,
    this.phone,
    this.whatsappUrl,
  });
  final String employeeId;
  final String? name, phone, whatsappUrl;

  factory FacultyShootPerson.fromJson(Map<String, dynamic> j) => FacultyShootPerson(
        employeeId: _str(j['employee_id']),
        name: _nullStr(j['name']),
        phone: _nullStr(j['phone']),
        whatsappUrl: _nullStr(j['whatsapp_url']),
      );

  @override
  List<Object?> get props => [employeeId, name, phone, whatsappUrl];
}

class FacultyShootContact extends Equatable {
  const FacultyShootContact({
    required this.employeeId,
    this.name,
    this.phone,
    this.whatsappUrl,
  });
  final String employeeId;
  final String? name, phone, whatsappUrl;

  factory FacultyShootContact.fromJson(Map<String, dynamic> j) => FacultyShootContact(
        employeeId: _str(j['employee_id']),
        name: _nullStr(j['name']),
        phone: _nullStr(j['phone']),
        whatsappUrl: _nullStr(j['whatsapp_url']),
      );

  @override
  List<Object?> get props => [employeeId, name, phone, whatsappUrl];
}

class FacultyShoot extends Equatable {
  const FacultyShoot({
    required this.id,
    required this.cardId,
    this.title,
    required this.day,
    required this.startTime,
    required this.minutes,
    required this.place,
    required this.prepare,
    required this.status,
    this.boardStage,
    required this.people,
    this.bookedBy,
    this.movedBy,
    this.movedAt,
    this.wasDay,
    this.wasStartTime,
    this.wasMinutes,
    required this.cuts,
    required this.liveCuts,
  });
  final String id, cardId;
  final String? title;
  final String day, startTime;
  final int minutes;
  final String place, prepare, status;
  final String? boardStage;
  final List<FacultyShootPerson> people;
  final FacultyShootContact? bookedBy, movedBy;
  final String? movedAt, wasDay, wasStartTime;
  final int? wasMinutes;
  final int cuts, liveCuts;

  bool get moved => status.toLowerCase() == 'moved' || movedAt != null;

  /// A shoot may arrive either as a bare shoot row or with a `shoot` wrapper;
  /// both shapes read the same here.
  factory FacultyShoot.fromJson(Map<String, dynamic> j) {
    final shoot = j['shoot'] is Map ? _map(j['shoot']) : j;
    final progress = _map(shoot['progress']);
    final booked = _map(shoot['booked_by']);
    final moved = _map(shoot['moved_by']);
    return FacultyShoot(
      id: _str(shoot['id']),
      cardId: _str(shoot['card_id']),
      title: _nullStr(shoot['title']),
      day: _day(shoot['day']),
      startTime: _str(shoot['start_time']),
      minutes: _int(shoot['minutes']),
      place: _str(shoot['place']),
      prepare: _str(shoot['prepare']),
      status: _str(shoot['status']),
      boardStage: _nullStr(shoot['board_stage']),
      people: [for (final p in _maps(shoot['people'])) FacultyShootPerson.fromJson(p)],
      bookedBy: booked.isEmpty ? null : FacultyShootContact.fromJson(booked),
      movedBy: moved.isEmpty ? null : FacultyShootContact.fromJson(moved),
      movedAt: _nullStr(shoot['moved_at']),
      wasDay: _nullStr(shoot['was_day']),
      wasStartTime: _nullStr(shoot['was_start_time']),
      wasMinutes: _nullInt(shoot['was_minutes']),
      cuts: _int(progress['cuts']),
      liveCuts: _int(progress['live']),
    );
  }

  @override
  List<Object?> get props => [
        id, cardId, title, day, startTime, minutes, place, prepare, status,
        boardStage, people, bookedBy, movedBy, movedAt, wasDay, wasStartTime,
        wasMinutes, cuts, liveCuts,
      ];
}

class FacultyShootsReply extends Equatable {
  const FacultyShootsReply({required this.shoots, required this.marketingContacts});
  final List<FacultyShoot> shoots;
  final List<FacultyShootContact> marketingContacts;

  factory FacultyShootsReply.fromJson(Map<String, dynamic> j) => FacultyShootsReply(
        shoots: [for (final s in _maps(j['shoots'])) FacultyShoot.fromJson(s)],
        marketingContacts: [
          for (final c in _maps(j['marketing_contacts']))
            FacultyShootContact.fromJson(c),
        ],
      );

  @override
  List<Object?> get props => [shoots, marketingContacts];
}
