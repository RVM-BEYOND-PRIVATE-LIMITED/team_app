// ignore_for_file: unnecessary_null_comparison, unnecessary_non_null_assertion
import 'package:equatable/equatable.dart';

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));
double? _double(Object? v) => v is num ? v.toDouble() : double.tryParse('$v');
String _str(Object? v) => v?.toString() ?? '';
DateTime? _date(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
bool _bool(Object? v) => v == true;
Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _maps(Object? v) => [
      if (v is List)
        for (final e in v)
          if (e is Map) e.cast<String, dynamic>(),
    ];

// ── security (#52) ────────────────────────────────────────────────────────

class TeamAccess extends Equatable {
  const TeamAccess({
    required this.employeeName,
    required this.punchedIn,
    required this.onShift,
    required this.shiftStart,
    required this.shiftEnd,
    required this.deviceStatus,
    required this.devicePending,
    required this.sessionLive,
    required this.sessionSuperseded,
    required this.idleMinutes,
    required this.modules,
    required this.now,
  });

  final String employeeName;
  final bool punchedIn;
  final bool onShift;
  final String? shiftStart;
  final String? shiftEnd;
  final String deviceStatus;
  final bool devicePending;
  final bool sessionLive;
  final bool sessionSuperseded;
  final int idleMinutes;
  final Set<String> modules;
  final DateTime? now;

  bool get deviceBound => deviceStatus == 'bound';
  bool get mustPunchIn => !punchedIn;

  static TeamAccess fromJson(Map<String, dynamic> j) {
    final employee = _map(j['employee']);
    final shift = _map(j['shift']);
    final device = _map(j['device']);
    final session = _map(j['session']);
    return TeamAccess(
      employeeName: _str(employee['full_name']),
      punchedIn: _bool(j['punched_in']),
      onShift: _bool(j['on_shift']),
      shiftStart: shift['start']?.toString(),
      shiftEnd: shift['end']?.toString(),
      deviceStatus: _str(device['status']),
      devicePending: _bool(device['pending']),
      sessionLive: session.containsKey('live') ? _bool(session['live']) : true,
      sessionSuperseded: _bool(session['superseded']),
      idleMinutes: _int(j['idle_minutes']) ?? 30,
      modules: {
        for (final m in _maps(j['modules'])) _str(m['key']),
      },
      now: _date(j['now']),
    );
  }

  @override
  List<Object?> get props => [
        employeeName,
        punchedIn,
        onShift,
        deviceStatus,
        devicePending,
        sessionLive,
        sessionSuperseded,
        idleMinutes,
        modules,
      ];
}

class TeamSecurityAlert extends Equatable {
  const TeamSecurityAlert({
    required this.id,
    required this.kind,
    required this.day,
    required this.createdAt,
    required this.employeeName,
    required this.employeeCode,
    required this.module,
    required this.source,
    required this.records,
    required this.threshold,
  });

  final String id;
  final String kind;
  final String day;
  final DateTime? createdAt;
  final String? employeeName;
  final String? employeeCode;
  final String? module;
  final String? source;
  final int? records;
  final int? threshold;

  String get title => switch (kind) {
        'new_phone' => 'New phone waiting',
        'outside_shift' => 'Use outside shift',
        'many_records' => 'Many records opened',
        _ => kind.replaceAll('_', ' '),
      };

  static TeamSecurityAlert? tryParse(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : null;
    if (j == null) return null;
    final id = _str(j['id']);
    if (id.isEmpty) return null;
    final employee = _map(j['employee']);
    final detail = _map(j['detail']);
    return TeamSecurityAlert(
      id: id,
      kind: _str(j['kind']),
      day: _str(j['day']),
      createdAt: _date(j['created_at']),
      employeeName: employee['full_name']?.toString(),
      employeeCode: employee['employee_code']?.toString(),
      module: detail['module']?.toString(),
      source: detail['source']?.toString(),
      records: _int(detail['records']),
      threshold: _int(detail['threshold']),
    );
  }

  @override
  List<Object?> get props => [id, kind, day, employeeName];
}

/// A phone asking to become someone's bound phone (#175, team_app #52).
///
/// The Scheduler answers `/hr/attendance-admin/device-requests` with the
/// employee nested under `employee`, the short user-agent label as `phone`,
/// whether the approval binds the phone now or at its first punch (`binds`),
/// and where the request came from (`source`: a punch or the Team app's
/// sign-in). The card shows those details, not a bare id.
class TeamDeviceRequest extends Equatable {
  const TeamDeviceRequest({
    required this.id,
    required this.employeeName,
    this.employeeCode,
    this.source,
    this.phone,
    this.binds,
    this.fromApp = false,
    required this.status,
    this.requestedAt,
    this.decidedAt,
    this.decidedBy,
    this.note,
  });

  final String id;
  final String employeeName;
  final String? employeeCode;

  /// `punch` or `sign_in`.
  final String? source;

  /// The short user-agent label the Scheduler calls the phone, e.g.
  /// "RVM-Team/0.1.0 · Android 14".
  final String? phone;

  /// `now` (a punch binds the phone at once) or `first_punch` (a sign-in
  /// binds it at its next punch).
  final String? binds;
  final bool fromApp;

  /// `pending`, `approved`, `used`, `rejected` or `cancelled`.
  final String status;
  final DateTime? requestedAt;
  final DateTime? decidedAt;
  final String? decidedBy;
  final String? note;

  bool get isPending => status.trim().toLowerCase() == 'pending';

  String get statusLabel => switch (status.trim().toLowerCase()) {
        'pending' => 'Waiting for approval',
        'approved' => 'Approved · first punch pending',
        'used' => 'Approved',
        'rejected' || 'refused' => 'Refused',
        'cancelled' => 'Cancelled',
        _ => status,
      };

  String? get sourceLabel => switch (source?.trim().toLowerCase()) {
        'punch' => 'Asked from a punch',
        'sign_in' => 'Asked from the Team app sign-in',
        _ => null,
      };

  String? get bindsLabel => switch (binds?.trim().toLowerCase()) {
        'now' => 'Approving binds this phone now',
        'first_punch' => 'Approving binds this phone at its first punch',
        _ => null,
      };

  static TeamDeviceRequest? tryParse(Object? value) {
    final j = _map(value);
    final id = _str(j['id']);
    if (id.isEmpty) return null;
    final employee = _map(j['employee']);
    final nestedName = _str(employee['full_name']).trim();
    final flatName = _str(j['employee_name']).trim();
    final otherName = _str(j['full_name']).trim();
    final name = nestedName.isNotEmpty
        ? nestedName
        : (flatName.isNotEmpty ? flatName : otherName);
    final nestedCode = _str(employee['employee_code']).trim();
    final flatCode = _str(j['employee_code']).trim();
    final status = _str(j['status']).trim();
    return TeamDeviceRequest(
      id: id,
      employeeName: name.isEmpty ? 'Employee' : name,
      employeeCode: nestedCode.isNotEmpty
          ? nestedCode
          : (flatCode.isNotEmpty ? flatCode : null),
      source: j['source']?.toString(),
      phone: j['phone']?.toString(),
      binds: j['binds']?.toString(),
      fromApp: _bool(j['from_app']),
      status: status.isEmpty ? 'pending' : status,
      requestedAt: _date(j['requested_at'] ?? j['requestedAt']),
      decidedAt: _date(j['decided_at'] ?? j['decidedAt']),
      decidedBy: j['decided_by_name']?.toString(),
      note: j['note']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        employeeName,
        employeeCode,
        source,
        phone,
        binds,
        fromApp,
        status,
        requestedAt,
        decidedAt,
        decidedBy,
        note,
      ];
}

/// The idle lock's clock, kept out of the widget so the boundary is testable:
/// at [limit] the screen locks, one minute before it does not.
class IdleLock {
  const IdleLock({required this.limit, required this.lastActive});
  final Duration limit;
  final DateTime lastActive;

  bool lockedAt(DateTime now) => now.difference(lastActive) >= limit;
  Duration remainingAt(DateTime now) {
    final left = limit - now.difference(lastActive);
    return left.isNegative ? Duration.zero : left;
  }
}

// ── pending counts, branch health, fees (#53) ─────────────────────────────

class PendingCount extends Equatable {
  const PendingCount({
    required this.key,
    required this.count,
    required this.available,
    required this.list,
  });

  final String key;
  final int count;
  final bool available;
  final String list;

  String get label => switch (key) {
        'fee_followups_due' => 'Fee follow-ups due',
        'absent_three_in_a_row' => 'Absent three classes in a row',
        'fee_plan_pending' => 'Waiting for a fee plan',
        'paid_number_not_linked' => 'Paid number not linked',
        'complaints_open' => 'Open complaints',
        'phone_change_requests' => 'Phone changes',
        'extra_view_requests' => 'Extra views',
        'complaints_past_48_hours' => 'Complaints past 48 hours',
        'placement_flagged' => 'Placement proofs flagged',
        _ => key.replaceAll('_', ' '),
      };

  static PendingCount fromJson(Object? value) {
    final j = _map(value);
    return PendingCount(
      key: _str(j['key']),
      count: _int(j['count']) ?? 0,
      available: j['available'] != false,
      list: _str(j['list']),
    );
  }

  @override
  List<Object?> get props => [key, count, available, list];
}

class AbsentStreak extends Equatable {
  const AbsentStreak({
    required this.studentId,
    required this.studentName,
    required this.admissionNumber,
    required this.batchName,
    required this.lastAbsent,
    required this.lastPresent,
    this.streakCount = 0,
    this.missedClasses = 0,
    this.feeHold = false,
    this.phoneMasked,
    this.dropoutRecommended = false,
  });

  final String studentId;
  final String studentName;
  final String admissionNumber;
  final String? batchName;
  final String? lastAbsent;
  final String? lastPresent;

  /// Pack 04 (#784 item 11): the streak detail and the flags the desk acts on.
  final int streakCount, missedClasses;
  final bool feeHold, dropoutRecommended;
  final String? phoneMasked;

  static AbsentStreak? tryParse(Object? value) {
    final j = _map(value);
    if (j == null) return null;
    final id = _str(j['student_id']);
    if (id.isEmpty) return null;
    return AbsentStreak(
      studentId: id,
      studentName: _str(j['student_name']),
      admissionNumber: _str(j['admission_number']),
      batchName: j['batch_name']?.toString(),
      lastAbsent: j['last_absent']?.toString(),
      lastPresent: j['last_present']?.toString(),
      streakCount: _int(j['streak_count']) ?? 0,
      missedClasses: _int(j['missed_classes']) ?? 0,
      feeHold: j['fee_hold'] == true,
      phoneMasked: j['phone_masked']?.toString(),
      dropoutRecommended: j['dropout_recommended'] == true,
    );
  }

  @override
  List<Object?> get props => [
        studentId,
        studentName,
        admissionNumber,
        streakCount,
        missedClasses,
        feeHold,
        phoneMasked,
        dropoutRecommended,
      ];
}

class JoiningCounts extends Equatable {
  const JoiningCounts(
      {this.expected = 0,
      this.pending = 0,
      this.allotted = 0,
      this.joined = 0});
  final int expected, pending, allotted, joined;
  static JoiningCounts fromJson(Object? value) {
    final j = _map(value);
    return JoiningCounts(
        expected: _int(j['expected']) ?? 0,
        pending: _int(j['pending']) ?? 0,
        allotted: _int(j['allotted']) ?? 0,
        joined: _int(j['joined']) ?? 0);
  }

  @override
  List<Object?> get props => [expected, pending, allotted, joined];
}

class BranchHealthRow extends Equatable {
  const BranchHealthRow({
    required this.locationId,
    required this.name,
    this.admissions,
    this.joining,
    this.attendanceMarked,
    this.attendancePresent,
    this.attendancePct,
    this.dropouts,
    this.overdue1to30,
    this.overdue31to60,
    this.overdueOver60,
    this.overdueTotal,
  });

  final int locationId;
  final String name;
  final int? admissions;
  final JoiningCounts? joining;
  final int? attendanceMarked;
  final int? attendancePresent;
  final double? attendancePct;
  final int? dropouts;
  final int? overdue1to30, overdue31to60, overdueOver60, overdueTotal;

  static BranchHealthRow? tryParse(Object? value) {
    final j = _map(value);
    if (j == null) return null;
    final id = _int(j['location_id']);
    if (id == null) return null;
    final attendance = _map(j['attendance']);
    final dropouts = _map(j['dropouts']);
    final overdue = _map(j['overdue_students']);
    return BranchHealthRow(
      locationId: id,
      name: _str(j['name']),
      admissions: j['admissions'] is Map ? null : _int(j['admissions']),
      joining: j['joining'] is Map ? JoiningCounts.fromJson(j['joining']) : null,
      attendanceMarked: _int(attendance['marked']),
      attendancePresent: _int(attendance['present']),
      attendancePct: _double(attendance['pct']),
      dropouts: _int(dropouts['count']),
      overdue1to30: _int(overdue['1_30']),
      overdue31to60: _int(overdue['31_60']),
      overdueOver60: _int(overdue['over_60']),
      overdueTotal: _int(overdue['total']),
    );
  }

  @override
  List<Object?> get props => [
        locationId,
        name,
        admissions,
        joining,
        attendanceMarked,
        attendancePresent,
        attendancePct,
        dropouts,
        overdue1to30,
        overdue31to60,
        overdueOver60,
        overdueTotal,
      ];
}

class BranchHealth extends Equatable {
  const BranchHealth(
      {required this.from, required this.to, required this.branches});
  final String from, to;
  final List<BranchHealthRow> branches;

  static BranchHealth fromJson(Map<String, dynamic> j) => BranchHealth(
        from: _str(j['from']),
        to: _str(j['to']),
        branches: [
          for (final r in _maps(j['branches']))
            if (BranchHealthRow.tryParse(r) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [from, to, branches];
}

class BranchMoneyRow extends Equatable {
  const BranchMoneyRow({
    required this.locationId,
    required this.name,
    required this.billedPaise,
    required this.collectedPaise,
    required this.outstandingPaise,
    required this.overduePaise,
  });

  final int locationId;
  final String name;
  final int billedPaise, collectedPaise, outstandingPaise, overduePaise;

  static BranchMoneyRow? tryParse(Object? value) {
    final j = _map(value);
    if (j == null) return null;
    final id = _int(j['location_id']);
    if (id == null) return null;
    final age = _map(j['overdue_paise_by_age']);
    return BranchMoneyRow(
      locationId: id,
      name: _str(j['name']),
      billedPaise: _int(j['billed_paise']) ?? 0,
      collectedPaise: _int(j['collected_paise']) ?? 0,
      outstandingPaise: _int(j['outstanding_paise']) ?? 0,
      overduePaise: _int(age['total']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      [locationId, name, billedPaise, collectedPaise, outstandingPaise, overduePaise];
}

class BranchHealthMoney extends Equatable {
  const BranchHealthMoney(
      {required this.from,
      required this.to,
      required this.branches,
      required this.totalBilled,
      required this.totalCollected,
      required this.totalOutstanding,
      required this.totalOverdue});
  final String from, to;
  final List<BranchMoneyRow> branches;
  final int totalBilled, totalCollected, totalOutstanding, totalOverdue;

  static BranchHealthMoney fromJson(Map<String, dynamic> j) {
    final total = _map(j['total']);
    final age = _map(total['overdue_paise_by_age']);
    return BranchHealthMoney(
      from: _str(j['from']),
      to: _str(j['to']),
      branches: [
        for (final r in _maps(j['branches']))
          if (BranchMoneyRow.tryParse(r) case final row?) row,
      ],
      totalBilled: _int(total['billed_paise']) ?? 0,
      totalCollected: _int(total['collected_paise']) ?? 0,
      totalOutstanding: _int(total['outstanding_paise']) ?? 0,
      totalOverdue: _int(age['total']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      [from, to, branches, totalBilled, totalCollected, totalOutstanding, totalOverdue];
}

/// A fee follow-up row. No money field exists on this model by design (D9).
class FeeFollowup extends Equatable {
  const FeeFollowup({
    required this.admissionId,
    required this.studentName,
    required this.admissionNumber,
    required this.phoneMasked,
    required this.courses,
    required this.batchName,
    required this.callDueDate,
    required this.daysOverdue,
    required this.lastRemark,
    required this.lastOutcome,
    required this.lastContactAt,
    required this.source,
    required this.callPriority,
    this.courseFeePaise,
    this.paidPaise,
    this.totalDuePaise,
    this.overduePaise,
    this.noAnswerInARow = 0,
  });

  final String admissionId;
  final String studentName;
  final String admissionNumber;
  final String? phoneMasked;
  final String? courses;
  final String? batchName;
  final String? callDueDate;
  final int daysOverdue;
  final String? lastRemark;
  final String? lastOutcome;
  final DateTime? lastContactAt;
  final String source;
  final String? callPriority;

  /// The Head of Operations, CEO and Super Admin receive these rupee figures;
  /// an Admin Manager's reply carries no amount key, so they stay null (D9).
  final int? courseFeePaise, paidPaise, totalDuePaise, overduePaise;

  /// Three No Answer calls in a row, when the server's rule is on (#281).
  final int noAnswerInARow;

  bool get hasAmounts =>
      courseFeePaise != null ||
      paidPaise != null ||
      totalDuePaise != null ||
      overduePaise != null;

  static FeeFollowup? tryParse(Object? value) {
    final j = _map(value);
    if (j == null) return null;
    final id = _str(j['admission_id']);
    if (id.isEmpty) return null;
    return FeeFollowup(
      admissionId: id,
      studentName: _str(j['student_name']),
      admissionNumber: _str(j['admission_number']),
      phoneMasked: j['phone_masked']?.toString(),
      courses: j['courses']?.toString(),
      batchName: j['batch_name']?.toString(),
      callDueDate: j['call_due_date']?.toString(),
      daysOverdue: _int(j['days_overdue']) ?? 0,
      lastRemark: j['last_remark']?.toString(),
      lastOutcome: j['last_outcome']?.toString(),
      lastContactAt: _date(j['last_contact_at']),
      source: _str(j['source']),
      callPriority: j['call_priority']?.toString(),
      courseFeePaise: _int(j['course_fee_paise']),
      paidPaise: _int(j['paid_paise']),
      totalDuePaise: _int(j['total_due_paise']),
      overduePaise: _int(j['overdue_paise']),
      noAnswerInARow: _int(j['no_answer_in_a_row']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [
        admissionId,
        studentName,
        admissionNumber,
        phoneMasked,
        courses,
        batchName,
        callDueDate,
        daysOverdue,
        lastRemark,
        lastOutcome,
        lastContactAt,
        source,
        callPriority,
      ];
}

class FeeList extends Equatable {
  const FeeList({
    required this.tab,
    required this.source,
    required this.date,
    required this.today,
    required this.overdue,
    required this.upcoming,
    required this.rows,
  });

  final String tab, source, date;
  final int today, overdue, upcoming;
  final List<FeeFollowup> rows;

  static FeeList fromJson(Map<String, dynamic> j) {
    final counts = _map(j['counts']);
    return FeeList(
      tab: _str(j['tab']),
      source: _str(j['source']),
      date: _str(j['date']),
      today: _int(counts['today']) ?? 0,
      overdue: _int(counts['overdue']) ?? 0,
      upcoming: _int(counts['upcoming']) ?? 0,
      rows: [
        for (final r in _maps(j['rows']))
          if (FeeFollowup.tryParse(r) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props =>
      [tab, source, date, today, overdue, upcoming, rows];
}

/// `GET /team/fees-followups/next` — the next student for "Start fee calls"
/// (Today first, then Overdue), with amounts for a money role.
class FeeNext extends Equatable {
  const FeeNext({required this.date, required this.row});
  final String date;
  final FeeFollowup? row;

  static FeeNext fromJson(Map<String, dynamic> j) => FeeNext(
        date: _str(j['date']),
        row: j['row'] == null ? null : FeeFollowup.tryParse(j['row']),
      );

  @override
  List<Object?> get props => [date, row];
}

class FeeHistoryRow extends Equatable {
  const FeeHistoryRow({
    required this.id,
    required this.at,
    required this.type,
    required this.outcome,
    required this.remark,
    required this.nextFollowupDate,
    required this.by,
  });

  final int id;
  final DateTime? at;
  final String type;
  final String? outcome;
  final String? remark;
  final String? nextFollowupDate;
  final String by;

  static FeeHistoryRow? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _int(j['id']);
    if (id == null) return null;
    return FeeHistoryRow(
      id: id,
      at: _date(j['at']),
      type: _str(j['type']),
      outcome: j['outcome']?.toString(),
      remark: j['remark']?.toString(),
      nextFollowupDate: j['next_follow_up_date']?.toString(),
      by: _str(j['by']),
    );
  }

  @override
  List<Object?> get props => [id, at, type, outcome, remark, nextFollowupDate, by];
}

class FeeShare extends Equatable {
  const FeeShare(
      {required this.userId,
      required this.name,
      required this.locationId,
      required this.since});
  final String userId, name;
  final int? locationId;
  final DateTime? since;

  static FeeShare? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['user_id']);
    if (id == null || id.isEmpty) return null;
    return FeeShare(
        userId: id,
        name: _str(j['name']),
        locationId: _int(j['location_id']),
        since: _date(j['since']));
  }

  @override
  List<Object?> get props => [userId, name, locationId, since];
}

class FeeShares extends Equatable {
  const FeeShares({required this.mine, required this.withMe});
  final List<FeeShare> mine, withMe;

  static FeeShares fromJson(Map<String, dynamic> j) => FeeShares(
        mine: [
          for (final r in _maps(j['mine']))
            if (FeeShare.tryParse(r) case final row?) row,
        ],
        withMe: [
          for (final r in _maps(j['with_me']))
            if (FeeShare.tryParse(r) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [mine, withMe];
}

class FeeOutcomeDraft extends Equatable {
  const FeeOutcomeDraft({
    this.status = 'Answered',
    this.remark = '',
    this.nextDate,
  });

  final String status;
  final String remark;
  final DateTime? nextDate;

  FeeOutcomeDraft copyWith(
          {String? status, String? remark, DateTime? nextDate, bool clearDate = false}) =>
      FeeOutcomeDraft(
        status: status ?? this.status,
        remark: remark ?? this.remark,
        nextDate: clearDate ? null : (nextDate ?? this.nextDate),
      );

  /// The Scheduler refuses today: the next follow-up is tomorrow or later.
  String? validate({DateTime? now}) {
    if (status != 'Answered' && status != 'No Answer') {
      return 'Choose Answered or No Answer.';
    }
    final today = now ?? DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final next = nextDate;
    if (next == null) return 'Pick the next follow-up date.';
    final picked = DateTime(next.year, next.month, next.day);
    if (!picked.isAfter(day)) return 'The next follow-up must be tomorrow or later.';
    return null;
  }

  Map<String, dynamic> toJson() => {
        'status': status,
        if (remark.trim().isNotEmpty) 'notes': remark.trim(),
        'next_follow_up_date': _dayString(nextDate!),
      };

  static String _dayString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => [status, remark, nextDate];
}

// ── scorecards (#55) ──────────────────────────────────────────────────────

class ScoreNumber extends Equatable {
  const ScoreNumber({
    required this.key,
    required this.value,
    required this.unit,
    required this.target,
    required this.better,
    required this.state,
    required this.available,
    required this.detail,
  });

  final String key;
  final num? value;
  final String unit;
  final num? target;
  final String better;
  final String state;
  final bool available;
  final Map<String, dynamic> detail;

  String get label => switch (key) {
        'overdue_cleared' => 'Overdue cleared',
        'joining_allotted' => 'Joining allotted',
        'joining_joined' => 'Joined',
        'attendance_pct' => 'Attendance',
        'dropouts' => 'Dropouts',
        'complaints_within_48h' => 'Complaints within 48h',
        'followups_on_time_pct' => 'Follow-ups on time',
        'joining_vs_target' => 'Joining vs target',
        'collections_paise' => 'Collections',
        'overdue_paise_by_age' => 'Overdue by age',
        'collections_pct' => 'Collections %',
        'joining_rate' => 'Joining rate',
        'dropout_rate' => 'Dropout rate',
        'overdue_over_60_paise' => 'Overdue over 60 days',
        _ => key.replaceAll('_', ' '),
      };

  bool get isMoney => unit == 'paise';

  static ScoreNumber? tryParse(Object? value) {
    final j = _map(value);
    final key = j == null ? null : _str(j['key']);
    if (key == null || key.isEmpty) return null;
    return ScoreNumber(
      key: key,
      value: j!['value'] is num ? j['value'] as num : num.tryParse('${j['value']}'),
      unit: _str(j['unit']),
      target: j['target'] is num ? j['target'] as num : num.tryParse('${j['target']}'),
      better: _str(j['better']),
      state: _str(j['state']),
      available: j['available'] != false,
      detail: _map(j['detail']),
    );
  }

  @override
  List<Object?> get props =>
      [key, value, unit, target, better, state, available, detail];
}

class ScoreBranch extends Equatable {
  const ScoreBranch(
      {required this.locationId, required this.name, required this.numbers});
  final int locationId;
  final String name;
  final List<ScoreNumber> numbers;

  static ScoreBranch? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _int(j['location_id']);
    if (id == null) return null;
    return ScoreBranch(
      locationId: id,
      name: _str(j['name']),
      numbers: [
        for (final n in _maps(j['numbers']))
          if (ScoreNumber.tryParse(n) case final number?) number,
      ],
    );
  }

  @override
  List<Object?> get props => [locationId, name, numbers];
}

class DropoutRow extends Equatable {
  const DropoutRow(
      {required this.admissionId,
      required this.locationId,
      required this.day,
      required this.reasonCode});
  final String admissionId, day, reasonCode;
  final int locationId;

  String get reasonLabel => switch (reasonCode) {
        'fees' => 'Fees',
        'distance' => 'Distance',
        'faculty' => 'Faculty',
        'family' => 'Family',
        'other' => 'Other',
        _ => 'Not given',
      };

  static DropoutRow? tryParse(Object? value) {
    final j = _map(value);
    final admission = j == null ? null : _str(j['admission_id']);
    if (admission == null || admission.isEmpty) return null;
    return DropoutRow(
        admissionId: admission,
        locationId: _int(j['location_id']) ?? 0,
        day: _str(j['day']),
        reasonCode: _str(j['reason_code']));
  }

  @override
  List<Object?> get props => [admissionId, locationId, day, reasonCode];
}

class OverdueTask extends Equatable {
  const OverdueTask(
      {required this.taskId,
      required this.title,
      required this.status,
      required this.dueDate,
      required this.daysOverdue,
      required this.assigneeName});
  final String taskId, title, status, dueDate, assigneeName;
  final int daysOverdue;

  static OverdueTask? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['task_id'] ?? j['id']);
    if (id == null || id.isEmpty) return null;
    return OverdueTask(
        taskId: id,
        title: _str(j['title']),
        status: _str(j['status']),
        dueDate: _str(j['due_date']),
        daysOverdue: _int(j['days_overdue']) ?? 0,
        assigneeName: _str(j['assignee_name']));
  }

  @override
  List<Object?> get props =>
      [taskId, title, status, dueDate, daysOverdue, assigneeName];
}

class Scorecard extends Equatable {
  const Scorecard({
    required this.audience,
    required this.periodKind,
    required this.startsOn,
    required this.endsOn,
    required this.branches,
    this.dropouts = const [],
    this.dropoutsAvailable = false,
    this.overdueTasks = const [],
    this.overdueTasksAvailable = false,
  });

  final String audience, periodKind, startsOn, endsOn;
  final List<ScoreBranch> branches;
  final List<DropoutRow> dropouts;
  final bool dropoutsAvailable;
  final List<OverdueTask> overdueTasks;
  final bool overdueTasksAvailable;

  static Scorecard fromJson(Map<String, dynamic> j) {
    final period = _map(j['period']);
    return Scorecard(
      audience: _str(j['audience']),
      periodKind: _str(period['kind']),
      startsOn: _str(period['starts_on']),
      endsOn: _str(period['ends_on']),
      branches: [
        for (final b in _maps(j['branches']))
          if (ScoreBranch.tryParse(b) case final branch?) branch,
      ],
      dropoutsAvailable: _map(j['dropouts'])['available'] == true,
      dropouts: [
        for (final d in _map(j['dropouts'])['rows'] as List? ?? const [])
          if (DropoutRow.tryParse(d) case final row?) row,
      ],
      overdueTasksAvailable:
          _map(j['overdue_tasks'])['available'] == true,
      overdueTasks: [
        for (final t in _map(j['overdue_tasks'])['tasks'] as List? ?? const [])
          if (OverdueTask.tryParse(t) case final task?) task,
      ],
    );
  }

  /// Hide a money number for the Admin Manager even if a reply ever carries it
  /// (D9). The server already omits it; this is the client's last guard.
  Scorecard withoutMoneyForAdminManager() => audience == 'admin_manager'
      ? Scorecard(
          audience: audience,
          periodKind: periodKind,
          startsOn: startsOn,
          endsOn: endsOn,
          dropouts: dropouts,
          dropoutsAvailable: dropoutsAvailable,
          overdueTasks: overdueTasks,
          overdueTasksAvailable: overdueTasksAvailable,
          branches: [
            for (final b in branches)
              ScoreBranch(
                  locationId: b.locationId,
                  name: b.name,
                  numbers: [
                    for (final n in b.numbers)
                      if (!n.isMoney) n,
                  ]),
          ],
        )
      : this;

  @override
  List<Object?> get props => [
        audience,
        periodKind,
        startsOn,
        endsOn,
        branches,
        dropouts,
        dropoutsAvailable,
        overdueTasks,
        overdueTasksAvailable,
      ];
}

class ScoreTarget extends Equatable {
  const ScoreTarget({
    required this.metricKey,
    required this.locationId,
    required this.period,
    required this.startsOn,
    required this.value,
    required this.better,
  });
  final String metricKey, period, startsOn, better;
  final int locationId;
  final num? value;

  static ScoreTarget? tryParse(Object? value) {
    final j = _map(value);
    final key = j == null ? null : _str(j['metric_key']);
    if (key == null || key.isEmpty) return null;
    return ScoreTarget(
      metricKey: key,
      locationId: _int(j!['location_id']) ?? 0,
      period: _str(j['period']),
      startsOn: _str(j['starts_on']),
      value: j['value'] is num ? j['value'] as num : null,
      better: _str(j['better']),
    );
  }

  @override
  List<Object?> get props =>
      [metricKey, locationId, period, startsOn, value, better];
}

class TargetsView extends Equatable {
  const TargetsView(
      {required this.period,
      required this.canSet,
      required this.keys,
      required this.targets});
  final String period, canSet;
  final List<Map<String, dynamic>> keys;
  final List<ScoreTarget> targets;

  static TargetsView fromJson(Map<String, dynamic> j) => TargetsView(
        period: _str(j['period']),
        canSet: _str(j['can_set']),
        keys: _maps(j['keys']),
        targets: [
          for (final t in _maps(j['targets']))
            if (ScoreTarget.tryParse(t) case final target?) target,
        ],
      );

  @override
  List<Object?> get props => [period, canSet, keys, targets];
}

// ── social (#54) ──────────────────────────────────────────────────────────

class SocialMe extends Equatable {
  const SocialMe(
      {required this.employeeId,
      required this.name,
      required this.role,
      required this.shoots,
      this.canMarkLive = false});
  final String employeeId, name, role;
  final List<SocialShoot> shoots;

  /// Pack 02 card N07: the server's `can.mark_live`, true only for marketing
  /// while the `manual_live` setting is on.
  final bool canMarkLive;

  static SocialMe fromJson(Map<String, dynamic> j) {
    final can = _map(j['can']);
    return SocialMe(
      employeeId: _str(j['employee_id']),
      name: _str(j['name']),
      role: _str(j['role']),
      canMarkLive: can['mark_live'] == true,
      shoots: [
        for (final s in _maps(j['shoots']))
          if (SocialShoot.tryParse(s) case final shoot?) shoot,
      ],
    );
  }

  @override
  List<Object?> get props => [employeeId, name, role, shoots, canMarkLive];
}

class SocialAccount extends Equatable {
  const SocialAccount({
    required this.id,
    required this.brand,
    required this.platform,
    required this.name,
    required this.handle,
    required this.active,
    this.connectionState = '',
    this.connected = false,
    this.needsReconnect = false,
    this.lastReadState,
    this.tokenExpiresAt,
  });
  final String id, brand, platform, name, handle;
  final bool active;

  /// Pack 02 accounts N02/N07: the feed connection state the server sends
  /// (`connected`, `needs_reconnect`, `not_connected`, `disconnected`,
  /// `inactive`). An older reply with no `connection` keeps it empty.
  final String connectionState;
  final bool connected, needsReconnect;
  final String? lastReadState;
  final DateTime? tokenExpiresAt;

  bool get canReconnect =>
      active && (needsReconnect || connectionState == 'not_connected');

  String get connectionLabel => switch (connectionState) {
        'connected' => 'Connected',
        'needs_reconnect' => 'Needs reconnecting',
        'not_connected' => 'Not connected',
        'disconnected' => 'Disconnected',
        'inactive' => 'Inactive',
        _ => active ? 'Active' : 'Off',
      };

  static SocialAccount? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    final connection = _map(j['connection']);
    final state = _str(connection['state']);
    return SocialAccount(
      id: id,
      brand: _str(j['brand']),
      platform: _str(j['platform']),
      name: _str(j['name']),
      handle: _str(j['handle']),
      active: j['active'] != false,
      connectionState: state,
      connected: connection['connected'] == true,
      needsReconnect: connection['needs_reconnect'] == true,
      lastReadState: connection['last_read_state']?.toString(),
      tokenExpiresAt: _date(connection['token_expires_at']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        brand,
        platform,
        name,
        handle,
        active,
        connectionState,
        connected,
        needsReconnect,
        lastReadState,
        tokenExpiresAt,
      ];
}

class SocialPerson extends Equatable {
  const SocialPerson(
      {required this.employeeId,
      required this.name,
      this.phone,
      this.whatsappUrl});
  final String employeeId, name;

  /// Pack 05 item 30: the staff number and WhatsApp link now shipped on a
  /// shoot's people, booked-by and moved-by (null when the server has none).
  final String? phone, whatsappUrl;

  static SocialPerson? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['employee_id']);
    if (id == null || id.isEmpty) return null;
    final phone = j['phone']?.toString().trim();
    final whatsapp = j['whatsapp_url']?.toString().trim();
    return SocialPerson(
      employeeId: id,
      name: _str(j['name']),
      phone: phone == null || phone.isEmpty ? null : phone,
      whatsappUrl: whatsapp == null || whatsapp.isEmpty ? null : whatsapp,
    );
  }

  @override
  List<Object?> get props => [employeeId, name, phone, whatsappUrl];
}

class SocialCard extends Equatable {
  const SocialCard({
    required this.id,
    required this.kind,
    required this.title,
    required this.stage,
    required this.editorName,
    this.editorId,
    required this.accounts,
    required this.brief,
    required this.deadline,
    required this.postDate,
    required this.postUrl,
    required this.todoAt,
    required this.doneAt,
    required this.liveAt,
    required this.createdAt,
    required this.editStage,
    this.parentShootId,
    this.shootId,
    this.shoot,
  });

  final String id, kind, title, stage;
  final String? editorName;
  final String? editorId;
  final List<SocialAccount> accounts;
  final Map<String, dynamic> brief;
  final String? deadline, postDate, postUrl, editStage;

  /// The shoot card a cut belongs to (`parent_shoot`), so its card can show
  /// the shoot's cuts and progress.
  final String? parentShootId;

  /// The shoot row behind a shoot card, for POST /social/shoots/:id/shot.
  final String? shootId;

  /// The full shoot block `GET /social/cards/{id}` carries for a shoot card.
  final SocialShoot? shoot;

  final DateTime? todoAt, doneAt, liveAt, createdAt;

  bool get isEditorAction => stage == 'todo';
  bool get isLive => stage == 'live';

  static SocialCard? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    final editor = _map(j['editor']);
    final shoot = j['shoot'] is Map ? SocialShoot.tryParse(j['shoot']) : null;
    return SocialCard(
      id: id,
      kind: _str(j['kind']),
      title: _str(j['title']),
      stage: _str(j['stage']),
      editorName: editor['name']?.toString(),
      editorId: editor['employee_id']?.toString(),
      accounts: [
        for (final a in _maps(j['accounts']))
          if (SocialAccount.tryParse(a) case final account?) account,
      ],
      brief: _map(j['brief']),
      deadline: j['deadline']?.toString(),
      postDate: j['post_date']?.toString(),
      postUrl: j['post_url']?.toString(),
      todoAt: _date(j['todo_at']),
      doneAt: _date(j['done_at']),
      liveAt: _date(j['live_at']),
      createdAt: _date(j['created_at']),
      editStage: j['edit_stage']?.toString(),
      parentShootId: switch (j['parent_shoot']) {
        final Object v when _str(v).isNotEmpty => _str(v),
        _ => null,
      },
      shootId: shoot?.id ??
          switch (j['shoot_id']) {
            final Object v when _str(v).isNotEmpty => _str(v),
            _ => null,
          },
      shoot: shoot,
    );
  }

  @override
  List<Object?> get props => [
        id,
        kind,
        title,
        stage,
        editorName,
        editorId,
        accounts,
        brief,
        deadline,
        postDate,
        postUrl,
        todoAt,
        doneAt,
        liveAt,
        createdAt,
        editStage,
        parentShootId,
        shootId,
        shoot,
      ];
}

class SocialShoot extends Equatable {
  const SocialShoot({
    required this.id,
    required this.cardId,
    required this.title,
    required this.day,
    required this.startTime,
    required this.minutes,
    required this.place,
    required this.prepare,
    required this.status,
    required this.people,
    required this.cuts,
    required this.liveCuts,
    this.bookedBy,
    this.movedBy,
    this.movedAt,
    this.wasDay,
    this.wasStartTime,
    this.wasMinutes,
  });

  final String id, cardId;
  final String? title;
  final String day, startTime;
  final int minutes;
  final String place, prepare, status;
  final List<SocialPerson> people;
  final int cuts, liveCuts;

  /// Pack 05 item 30: who booked and last moved the shoot (with a number),
  /// and the time it was moved from, when the server sends them.
  final SocialPerson? bookedBy, movedBy;
  final DateTime? movedAt;
  final String? wasDay, wasStartTime;
  final int? wasMinutes;

  static SocialShoot? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    final progress = _map(j['progress']);
    return SocialShoot(
      id: id,
      cardId: _str(j['card_id']),
      title: j['title']?.toString(),
      day: _str(j['day']),
      startTime: _str(j['start_time']),
      minutes: _int(j['minutes']) ?? 60,
      place: _str(j['place']),
      prepare: _str(j['prepare']),
      status: _str(j['status']),
      people: [
        for (final p in _maps(j['people']))
          if (SocialPerson.tryParse(p) case final person?) person,
      ],
      cuts: _int(progress['cuts']) ?? 0,
      liveCuts: _int(progress['live']) ?? 0,
      bookedBy: j['booked_by'] is Map
          ? SocialPerson.tryParse(j['booked_by'])
          : null,
      movedBy: j['moved_by'] is Map ? SocialPerson.tryParse(j['moved_by']) : null,
      movedAt: _date(j['moved_at']),
      wasDay: j['was_day']?.toString(),
      wasStartTime: j['was_start_time']?.toString(),
      wasMinutes: _int(j['was_minutes']),
    );
  }

  String get progressLabel => '$liveCuts of $cuts cuts live';

  @override
  List<Object?> get props => [
        id,
        cardId,
        title,
        day,
        startTime,
        minutes,
        place,
        prepare,
        status,
        people,
        cuts,
        liveCuts,
        bookedBy,
        movedBy,
        movedAt,
        wasDay,
        wasStartTime,
        wasMinutes,
      ];
}

class SocialHome extends Equatable {
  const SocialHome({
    required this.role,
    required this.stuck,
    required this.kitty,
    required this.todayPosts,
    required this.todayShoots,
    this.overdue = const [],
    this.today = const [],
    this.next = const [],
  });
  final String role;
  final List<SocialCard> stuck, kitty, todayPosts;
  final List<SocialShoot> todayShoots;

  /// The editor's home (`/social/home` with role editor): only his own cards,
  /// split by deadline.
  final List<SocialCard> overdue, today, next;

  static SocialHome fromJson(Map<String, dynamic> j) => SocialHome(
        role: _str(j['role']),
        overdue: [
          for (final c in _maps(j['overdue']))
            if (SocialCard.tryParse(c) case final card?) card,
        ],
        today: [
          for (final c in _maps(j['today']))
            if (SocialCard.tryParse(c) case final card?) card,
        ],
        next: [
          for (final c in _maps(j['next']))
            if (SocialCard.tryParse(c) case final card?) card,
        ],
        stuck: [
          for (final c in _maps(j['stuck']))
            if (SocialCard.tryParse(c) case final card?) card,
        ],
        kitty: [
          for (final c in _maps(j['kitty']))
            if (SocialCard.tryParse(c) case final card?) card,
        ],
        todayPosts: [
          for (final c in _maps(j['today_posts']))
            if (SocialCard.tryParse(c) case final card?) card,
        ],
        todayShoots: [
          for (final s in _maps(j['today_shoots']))
            if (SocialShoot.tryParse(s) case final shoot?) shoot,
        ],
      );

  @override
  List<Object?> get props =>
      [role, stuck, kitty, todayPosts, todayShoots, overdue, today, next];
}

class SocialCardEvent extends Equatable {
  const SocialCardEvent(
      {required this.id, required this.type, required this.actor, this.at});
  final String id, type, actor;
  final DateTime? at;

  static SocialCardEvent? tryParse(Object? value) {
    final j = _map(value);
    if (j == null) return null;
    final type = _str(j['type']);
    if (type.isEmpty) return null;
    return SocialCardEvent(
        id: _str(j['id']).isEmpty ? '${type}_${_str(j['at'])}' : _str(j['id']),
        type: type,
        actor: _str(j['by'] ?? j['actor']),
        at: _date(j['at']));
  }

  String get label => switch (type) {
        'created' => 'Card created',
        'done' => 'Marked Done',
        'scheduled' => 'Post date set',
        'live' => 'Went live',
        'shot' => 'Shoot marked shot',
        'moved' => 'Moved',
        _ => type.replaceAll('_', ' '),
      };

  @override
  List<Object?> get props => [id, type, actor, at];
}

class FreeSlot extends Equatable {
  const FreeSlot(
      {required this.day, required this.startTime, required this.endTime});
  final String day, startTime, endTime;

  static FreeSlot? tryParse(Object? value) {
    final j = _map(value);
    final day = j == null ? null : _str(j['day']);
    if (day == null || day.isEmpty) return null;
    return FreeSlot(
        day: day,
        startTime: _str(j['start_time']),
        endTime: _str(j['end_time']));
  }

  @override
  List<Object?> get props => [day, startTime, endTime];
}

// ── online classes (#132) ──────────────────────────────────────────────────

class OnlineClass extends Equatable {
  const OnlineClass({
    required this.id,
    required this.batchId,
    required this.classDate,
    required this.startTime,
    required this.endTime,
    this.meetLink,
    this.joinOpenAt,
    this.joinClosesAt,
    this.status = '',
  });
  final String id, batchId, classDate, startTime, endTime, status;
  final String? meetLink, joinOpenAt, joinClosesAt;

  bool get joinOpen {
    final open = DateTime.tryParse(joinOpenAt ?? '');
    final close = DateTime.tryParse(joinClosesAt ?? '');
    final now = DateTime.now();
    return (meetLink ?? '').isNotEmpty &&
        (open == null || !now.isBefore(open)) &&
        (close == null || !now.isAfter(close));
  }

  static OnlineClass? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return OnlineClass(
      id: id,
      batchId: _str(j['batch_id']),
      classDate: _str(j['class_date'] ?? j['date']),
      startTime: _str(j['start_time'] ?? j['start']),
      endTime: _str(j['end_time'] ?? j['end']),
      meetLink: _str(j['meet_link']),
      joinOpenAt: _str(j['join_open_at']),
      joinClosesAt: _str(j['join_closes_at']),
      status: _str(j['status']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        batchId,
        classDate,
        startTime,
        endTime,
        meetLink,
        joinOpenAt,
        joinClosesAt,
        status,
      ];
}

class OnlineAttendanceStudent extends Equatable {
  const OnlineAttendanceStudent({
    required this.studentId,
    required this.name,
    required this.secondsOnline,
    this.suggested,
    this.feeHold = false,
  });
  final String studentId, name;
  final int secondsOnline;
  final String? suggested;
  final bool feeHold;

  OnlineAttendanceStudent copyWith({String? suggested}) =>
      OnlineAttendanceStudent(
          studentId: studentId,
          name: name,
          secondsOnline: secondsOnline,
          suggested: suggested ?? this.suggested,
          feeHold: feeHold);

  static OnlineAttendanceStudent? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['student_id'] ?? j['id']);
    if (id == null || id.isEmpty) return null;
    return OnlineAttendanceStudent(
      studentId: id,
      name: _str(j['name'] ?? j['full_name']),
      secondsOnline: _int(j['seconds_online'] ?? j['seconds']) ?? 0,
      suggested: _str(j['suggested']).isEmpty ? null : _str(j['suggested']),
      feeHold: j['fee_hold'] == true,
    );
  }

  @override
  List<Object?> get props => [studentId, name, secondsOnline, suggested, feeHold];
}

class OnlineUnmatched extends Equatable {
  const OnlineUnmatched(
      {required this.id, required this.displayName, required this.seconds,
      this.matchedTo});
  final String id, displayName;
  final int seconds;
  final String? matchedTo;

  static OnlineUnmatched? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return OnlineUnmatched(
        id: id,
        displayName: _str(j['display_name']),
        seconds: _int(j['seconds']) ?? 0,
        matchedTo: _str(j['matched_to']));
  }

  @override
  List<Object?> get props => [id, displayName, seconds, matchedTo];
}

class OnlineAttendancePrefill extends Equatable {
  const OnlineAttendancePrefill(
      {required this.classId,
      required this.classDate,
      required this.students,
      required this.unmatched});
  final String classId, classDate;
  final List<OnlineAttendanceStudent> students;
  final List<OnlineUnmatched> unmatched;

  static OnlineAttendancePrefill fromJson(Map<String, dynamic> j) {
    final c = _map(j['class']);
    return OnlineAttendancePrefill(
      classId: _str(c['id']),
      classDate: _str(c['date']),
      students: [
        for (final s in _maps(j['students']))
          if (OnlineAttendanceStudent.tryParse(s) case final row?) row,
      ],
      unmatched: [
        for (final u in _maps(j['unmatched']))
          if (OnlineUnmatched.tryParse(u) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props => [classId, classDate, students, unmatched];
}

// ── desk and placement (#56) ───────────────────────────────────────────────

/// The `detail` block a desk queue carries (Pack 04 item 14): how old its
/// oldest item is, the complaint kinds, and how many were done today.
class DeskQueueDetail extends Equatable {
  const DeskQueueDetail({
    this.oldestAgeHours,
    this.kinds = const {},
    this.doneToday,
  });

  final int? oldestAgeHours;
  final Map<String, int> kinds;
  final int? doneToday;

  static DeskQueueDetail? tryParse(Object? value) {
    if (value is! Map) return null;
    final j = value.cast<String, dynamic>();
    return DeskQueueDetail(
      oldestAgeHours: _int(j['oldest_age_hours']),
      kinds: {
        for (final e in _map(j['kinds']).entries)
          if (_int(e.value) case final n?) e.key: n,
      },
      doneToday: _int(j['done_today']),
    );
  }

  @override
  List<Object?> get props => [oldestAgeHours, kinds, doneToday];
}

class DeskQueue extends Equatable {
  const DeskQueue(
      {required this.key,
      required this.count,
      required this.available,
      this.detail});
  final String key;
  final int count;
  final bool available;
  final DeskQueueDetail? detail;

  String get label => switch (key) {
        'number_not_linked' || 'paid_number_not_linked' ||
        'unlinked_paid' =>
          'Number not linked',
        'phone_change_requests' || 'phone_changes' ||
        'phone_changes_open' =>
          'Phone change requests',
        'extra_view_requests' || 'view_requests' ||
        'view_requests_open' =>
          'Extra view requests',
        'fee_plan_pending' => 'Waiting for a fee plan',
        'absent_three_in_a_row' => 'Absent three in a row',
        'complaints_open' => 'Open complaints',
        'complaints_reply_overdue' => 'Complaints with no reply',
        'complaints_resolve_overdue' => 'Complaints past 48 hours',
        'complaints_escalated' => 'Escalated complaints',
        'hr_queue_open' => 'HR complaint queue',
        _ => key.replaceAll('_', ' '),
      };

  static DeskQueue fromJson(Map<String, dynamic> j,
          {String? key, DeskQueueDetail? detail}) =>
      DeskQueue(
        key: key ?? _str(j['key']),
        count: _int(j['count']) ?? 0,
        available: j['available'] != false,
        detail: detail ?? DeskQueueDetail.tryParse(j['detail']),
      );

  @override
  List<Object?> get props => [key, count, available, detail];
}

class LinkCandidate extends Equatable {
  const LinkCandidate({
    required this.studentId,
    required this.name,
    required this.admissionNumber,
    required this.course,
    required this.batch,
    required this.phoneMasked,
  });
  final String studentId, name, admissionNumber, course, batch;
  final String? phoneMasked;

  static LinkCandidate? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['student_id'] ?? j['id']);
    if (id == null || id.isEmpty) return null;
    return LinkCandidate(
      studentId: id,
      name: _str(j['student_name'] ?? j['name']),
      admissionNumber: _str(j['admission_number']),
      course: _str(j['course']),
      batch: _str(j['batch_name'] ?? j['batch']),
      phoneMasked: j['phone_masked']?.toString(),
    );
  }

  @override
  List<Object?> get props =>
      [studentId, name, admissionNumber, course, batch, phoneMasked];
}

class FeePlanInstallment extends Equatable {
  const FeePlanInstallment({required this.dueDate, required this.amountPaise});
  final String dueDate;
  final int amountPaise;

  static FeePlanInstallment? tryParse(Object? value) {
    final j = _map(value);
    final due = _str(j['due_date']);
    final amount = _int(j['amount_paise'] ?? j['amount']);
    if (due.isEmpty || amount == null) return null;
    return FeePlanInstallment(dueDate: due, amountPaise: amount);
  }

  @override
  List<Object?> get props => [dueDate, amountPaise];
}

class FeePlanPending extends Equatable {
  const FeePlanPending({
    required this.admissionId,
    required this.admissionNumber,
    required this.studentName,
    required this.admissionChannel,
    this.createdAt,
    this.courses,
    this.courseFeePaise,
    this.paidPaise,
    this.balancePaise,
    this.installments = const [],
  });
  final String admissionId, admissionNumber, studentName, admissionChannel;
  final DateTime? createdAt;

  /// The server's price list for this admission (Pack 04 item 16): what the
  /// course costs, what is paid, the balance and the stored instalments.
  final String? courses;
  final int? courseFeePaise, paidPaise, balancePaise;
  final List<FeePlanInstallment> installments;

  bool get hasPrice => courseFeePaise != null;

  static FeePlanPending? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['admission_id'] ?? j['id']);
    if (id == null || id.isEmpty) return null;
    return FeePlanPending(
      admissionId: id,
      admissionNumber: _str(j['admission_number']),
      studentName: _str(j['student_name']),
      admissionChannel: _str(j['admission_channel']),
      createdAt: _date(j['created_at']),
      courses: j['courses']?.toString(),
      courseFeePaise: _int(j['course_fee_paise']),
      paidPaise: _int(j['paid_paise']),
      balancePaise: _int(j['balance_paise']),
      installments: [
        for (final i in _maps(j['installments']))
          if (FeePlanInstallment.tryParse(i) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props => [
        admissionId,
        admissionNumber,
        studentName,
        admissionChannel,
        createdAt,
        courses,
        courseFeePaise,
        paidPaise,
        balancePaise,
        installments,
      ];
}

class LinkRequest extends Equatable {
  const LinkRequest({
    required this.id,
    required this.studentName,
    required this.admissionNumber,
    required this.phoneMasked,
    required this.createdAt,
  });
  final String id, studentName, admissionNumber;
  final String? phoneMasked;
  final DateTime? createdAt;

  static LinkRequest? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return LinkRequest(
      id: id,
      studentName: _str(j['student_name'] ?? j['name']),
      admissionNumber: _str(j['admission_number']),
      phoneMasked: j['phone_masked']?.toString(),
      createdAt: _date(j['created_at']),
    );
  }

  @override
  List<Object?> get props => [id, studentName, admissionNumber, phoneMasked, createdAt];
}

class PhoneChangeRequest extends Equatable {
  const PhoneChangeRequest({
    required this.id,
    required this.studentName,
    required this.oldMasked,
    required this.newMasked,
    required this.createdAt,
    this.status,
    this.kind,
    this.reason,
    this.note,
    this.newPlatform,
    this.decidedAt,
  });
  final String id, studentName;
  final String? oldMasked, newMasked;
  final DateTime? createdAt;

  /// The server's own status and the words typed on the request (item 15).
  final String? status, kind, reason, note, newPlatform;
  final DateTime? decidedAt;

  static PhoneChangeRequest? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return PhoneChangeRequest(
      id: id,
      studentName: _str(j['student_name'] ?? j['name']),
      oldMasked: (j['old_phone_masked'] ?? j['phone_masked'])?.toString(),
      newMasked: j['new_phone_masked']?.toString(),
      createdAt: _date(j['created_at']),
      status: j['status']?.toString(),
      kind: j['kind']?.toString(),
      reason: j['reason']?.toString(),
      note: j['note']?.toString(),
      newPlatform: j['new_platform']?.toString(),
      decidedAt: _date(j['decided_at']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        studentName,
        oldMasked,
        newMasked,
        createdAt,
        status,
        kind,
        reason,
        note,
        newPlatform,
        decidedAt,
      ];
}

class ViewRequest extends Equatable {
  const ViewRequest({
    required this.id,
    required this.studentName,
    required this.videoTitle,
    required this.viewsUsed,
    required this.createdAt,
    this.asked,
    this.watchedPct,
    this.accessEndsOn,
    this.decisionReason,
    this.note,
    this.status,
  });
  final String id, studentName, videoTitle;
  final int viewsUsed;
  final DateTime? createdAt;

  /// The detail the Pack 04 view list carries (item 15): why it was asked,
  /// how far the student watched, when access ends, and a rejection reason
  /// kept apart from the student's note.
  final String? asked, accessEndsOn, decisionReason, note, status;
  final double? watchedPct;

  static ViewRequest? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return ViewRequest(
      id: id,
      studentName: _str(j['student_name'] ?? j['name']),
      videoTitle: _str(j['video_title']),
      viewsUsed: _int(j['views_used']) ?? 0,
      createdAt: _date(j['created_at']),
      asked: (j['asked'] ?? j['reason'])?.toString(),
      watchedPct: _double(j['watched_pct']),
      accessEndsOn: j['access_ends_on']?.toString(),
      decisionReason: j['decision_reason']?.toString(),
      note: j['note']?.toString(),
      status: j['status']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        studentName,
        videoTitle,
        viewsUsed,
        createdAt,
        asked,
        watchedPct,
        accessEndsOn,
        decisionReason,
        note,
        status,
      ];
}

class PlacementFollowup extends Equatable {
  const PlacementFollowup({
    required this.entryId,
    required this.companyName,
    required this.phoneMasked,
    required this.status,
    required this.nextFollowUpOn,
    required this.lastCallOutcome,
    required this.latestRemark,
    this.city,
    this.turnoverBand,
    this.contactName,
    this.contactRole,
    this.callCount,
    this.ownerName,
    this.industry,
    this.createdAt,
    this.lastCallAt,
    this.isMine,
    this.verifiedStudents,
    this.latestStudent,
  });
  final String entryId;
  final String? companyName,
      phoneMasked,
      status,
      nextFollowUpOn,
      lastCallOutcome,
      latestRemark;

  /// Optional Data Bank details the server may send on the follow-up row.
  /// The screens draw them only when they are present, never invented.
  final String? city,
      turnoverBand,
      contactName,
      contactRole,
      ownerName,
      industry,
      latestStudent;
  final int? callCount, verifiedStudents;
  final DateTime? createdAt, lastCallAt;
  final bool? isMine;

  /// The follow-up date, when the server sends a parseable day.
  DateTime? get followUpDate => _date(nextFollowUpOn);

  /// Converted and not converted close the follow-up, as on Campus.
  bool get isClosed =>
      status == 'converted' ||
      status == 'not_converted' ||
      status == 'closed';

  /// Days past the follow-up date (IST day), zero on the day itself and
  /// negative before it. Null when there is no follow-up date.
  int? get daysOverdue {
    final day = followUpDate;
    if (day == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(day.year, day.month, day.day);
    return today.difference(due).inDays;
  }

  static PlacementFollowup? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['entry_id']);
    if (id == null || id.isEmpty) return null;
    String? text(Object? v) {
      final s = _str(v).trim();
      return s.isEmpty ? null : s;
    }

    final owner = text(j['owner_name'] ??
        j['allotted_to'] ??
        j['assigned_to'] ??
        j['caller_name']);
    final mine = j.containsKey('is_mine')
        ? _bool(j['is_mine'])
        : (j.containsKey('mine') ? _bool(j['mine']) : null);
    return PlacementFollowup(
      entryId: id,
      companyName: text(j['company_name']),
      phoneMasked: text(j['phone_masked']),
      status: text(j['status']),
      nextFollowUpOn: text(j['next_follow_up_on'] ?? j['follow_up_on']),
      lastCallOutcome: text(j['last_call_outcome']),
      latestRemark: text(j['latest_remark']),
      city: text(j['city']),
      turnoverBand: text(j['turnover_band'] ?? j['turnover']),
      contactName: text(j['contact_name']),
      contactRole: text(j['contact_role']),
      callCount: _int(j['call_count'] ?? j['calls_count'] ?? j['calls']),
      ownerName: owner,
      industry: text(j['industry']),
      createdAt: _date(j['created_at'] ?? j['added_at']),
      lastCallAt: _date(j['last_call_at']),
      isMine: mine,
      verifiedStudents:
          _int(j['verified_students'] ?? j['students_count'] ?? j['joined_count']),
      latestStudent: text(j['latest_student']),
    );
  }

  @override
  List<Object?> get props => [
        entryId,
        companyName,
        phoneMasked,
        status,
        nextFollowUpOn,
        lastCallOutcome,
        latestRemark,
        city,
        turnoverBand,
        contactName,
        contactRole,
        callCount,
        ownerName,
        industry,
        createdAt,
        lastCallAt,
        isMine,
        verifiedStudents,
        latestStudent,
      ];
}

class PlacementVerification extends Equatable {
  const PlacementVerification({
    required this.id,
    required this.studentName,
    required this.company,
    required this.role,
    required this.source,
    required this.createdAt,
    required this.ageDays,
    required this.flagged,
    required this.status,
    required this.hasProof,
    required this.studentCall,
    required this.companyCall,
    this.proofUrl,
    this.studentCallConfirmed,
    this.companyCallConfirmed,
    this.studentCallNote,
    this.companyCallNote,
    this.course,
    this.salary,
    this.joiningDate,
    this.sentAt,
    this.studentPhoneMasked,
    this.companyContactName,
    this.companyContactRole,
    this.companyPhoneMasked,
    this.alreadyRewarded = false,
    this.rewardStatus,
    this.payoutStatus,
    this.marketingConsent,
    this.approvedBy,
    this.approvedAt,
    this.rejectionReason,
  });
  final String id, source, status;
  final String? studentName, company, role;
  final DateTime? createdAt, studentCall, companyCall;
  final int ageDays;
  final bool flagged, hasProof;

  /// The secure proof link the server returns, when it sends one.
  final String? proofUrl;

  /// Call results and the optional proof details the server may send.
  final bool? studentCallConfirmed, companyCallConfirmed;
  final String? studentCallNote,
      companyCallNote,
      course,
      salary,
      studentPhoneMasked,
      companyContactName,
      companyContactRole,
      companyPhoneMasked,
      rewardStatus,
      payoutStatus,
      marketingConsent,
      approvedBy,
      rejectionReason;
  final DateTime? joiningDate, sentAt, approvedAt;
  final bool alreadyRewarded;

  bool get studentConfirmed => studentCallConfirmed ?? studentCall != null;
  bool get companyConfirmed => companyCallConfirmed ?? companyCall != null;

  /// The server is still the authority; this is the pack's lock drawn on
  /// the client. The letter, both calls and the one-reward rule.
  bool get canApprove =>
      hasProof &&
      studentConfirmed &&
      companyConfirmed &&
      !alreadyRewarded &&
      !isDone;

  bool get isDone => status == 'done' || status == 'approved' || status == 'rejected';

  /// The source pill: a student's upload, or the company's selection event.
  bool get fromCompany {
    final s = source.toLowerCase();
    return s.contains('company') ||
        s.contains('selection') ||
        s.contains('hired');
  }

  bool get waitingForLetter => !hasProof && !isDone;

  String get doneLabel {
    if (rejectionReason != null && rejectionReason!.trim().isNotEmpty) {
      return 'Rejected';
    }
    final payout = (payoutStatus ?? '').toLowerCase();
    if (payout == 'failed' || payout == 'payout_failed') return 'Payout failed';
    if (payout == 'paid') return 'Paid';
    if (payout == 'sending' || payout == 'processing') return 'Sending';
    return 'Approved';
  }

  static PlacementVerification? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    String? text(Object? v) {
      final s = _str(v).trim();
      return s.isEmpty ? null : s;
    }

    final studentCall = _date(j['student_call'] ?? j['student_call_at']);
    final companyCall = _date(j['company_call'] ?? j['company_call_at']);
    return PlacementVerification(
      id: id,
      studentName: text(j['student_name']),
      company: text(j['company']),
      role: text(j['role']),
      source: _str(j['source']),
      createdAt: _date(j['created_at'] ?? j['task_made_at']),
      ageDays: _int(j['age_days']) ?? 0,
      flagged: j['flagged'] == true,
      status: _str(j['status']),
      hasProof: j['has_proof'] == true,
      studentCall: studentCall,
      companyCall: companyCall,
      proofUrl: text(j['proof_url'] ?? j['proof_document_url']),
      studentCallConfirmed: j.containsKey('student_call_confirmed')
          ? _bool(j['student_call_confirmed'])
          : studentCall != null,
      companyCallConfirmed: j.containsKey('company_call_confirmed')
          ? _bool(j['company_call_confirmed'])
          : companyCall != null,
      studentCallNote: text(j['student_call_note']),
      companyCallNote: text(j['company_call_note']),
      course: text(j['course'] ?? j['trade']),
      salary: text(j['salary']),
      joiningDate: _date(j['joining_date']),
      sentAt: _date(j['sent_at'] ?? j['proof_sent_at']),
      studentPhoneMasked: text(j['student_phone_masked']),
      companyContactName: text(j['company_contact_name']),
      companyContactRole: text(j['company_contact_role']),
      companyPhoneMasked: text(j['company_phone_masked']),
      alreadyRewarded: _bool(j['already_rewarded'] ?? j['reward_exists']),
      rewardStatus: text(j['reward_status']),
      payoutStatus: text(j['payout_status']),
      marketingConsent: text(j['marketing_consent']),
      approvedBy: text(j['approved_by'] ?? j['verified_by']),
      approvedAt: _date(j['approved_at'] ?? j['verified_at']),
      rejectionReason: text(j['rejection_reason'] ?? j['reject_reason']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        studentName,
        company,
        role,
        source,
        createdAt,
        ageDays,
        flagged,
        status,
        hasProof,
        studentCall,
        companyCall,
        proofUrl,
        studentCallConfirmed,
        companyCallConfirmed,
        studentCallNote,
        companyCallNote,
        course,
        salary,
        joiningDate,
        sentAt,
        studentPhoneMasked,
        companyContactName,
        companyContactRole,
        companyPhoneMasked,
        alreadyRewarded,
        rewardStatus,
        payoutStatus,
        marketingConsent,
        approvedBy,
        approvedAt,
        rejectionReason,
      ];
}

// ── complaints and moderation (#58) ───────────────────────────────────────

class ComplaintRow extends Equatable {
  const ComplaintRow({
    required this.id,
    required this.category,
    required this.studentName,
    required this.course,
    required this.batch,
    required this.status,
    required this.createdAt,
    required this.replyDue,
    required this.resolveDue,
    required this.overdueReply,
    required this.overdueResolve,
    required this.reopened,
    required this.queue,
    this.branchName,
    this.firstSeenAt,
    this.resolvedAt,
    this.closedAt,
    this.reopenUntil,
  });

  final String id, category, studentName, course, batch, status, queue;
  final DateTime? createdAt, replyDue, resolveDue;
  final bool overdueReply, overdueResolve, reopened;

  /// Pack 04 item 17: the branch and the Seen / reopened clocks the list and
  /// the thread carry.
  final String? branchName;
  final DateTime? firstSeenAt, resolvedAt, closedAt, reopenUntil;

  static ComplaintRow? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    final reopenCount = _int(j['reopen_count']) ?? 0;
    return ComplaintRow(
      id: id,
      category: _str(j['category']),
      studentName: _str(j['student_name']),
      course: _str(j['course']),
      batch: _str(j['batch_name'] ?? j['batch']),
      status: _str(j['status']),
      createdAt: _date(j['created_at']),
      replyDue: _date(j['reply_due_at']),
      resolveDue: _date(j['resolve_due_at']),
      overdueReply: j['reply_overdue'] == true,
      overdueResolve: j['resolve_overdue'] == true,
      reopened: j['reopened'] == true || reopenCount > 0,
      queue: _str(j['queue']),
      branchName: j['branch_name']?.toString(),
      firstSeenAt: _date(j['first_seen_at']),
      resolvedAt: _date(j['resolved_at']),
      closedAt: _date(j['closed_at']),
      reopenUntil: _date(j['reopen_until']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        category,
        studentName,
        course,
        batch,
        status,
        createdAt,
        replyDue,
        resolveDue,
        overdueReply,
        overdueResolve,
        reopened,
        queue,
        branchName,
        firstSeenAt,
        resolvedAt,
        closedAt,
        reopenUntil,
      ];
}

class ComplaintMessage extends Equatable {
  const ComplaintMessage(
      {required this.id,
      required this.author,
      required this.body,
      required this.createdAt});
  final String id, author, body;
  final DateTime? createdAt;

  static ComplaintMessage? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null) return null;
    return ComplaintMessage(
        id: id,
        author: _str(j['author']),
        body: _str(j['body']),
        createdAt: _date(j['created_at']));
  }

  @override
  List<Object?> get props => [id, author, body, createdAt];
}

class ComplaintThread extends Equatable {
  const ComplaintThread(
      {required this.complaint,
      required this.description,
      required this.messages,
      this.resolutionNote});
  final ComplaintRow complaint;
  final String description;
  final List<ComplaintMessage> messages;

  /// What was done to resolve it (Pack 04 item 17).
  final String? resolutionNote;

  static ComplaintThread? fromJson(Map<String, dynamic> j) {
    final raw = _map(j['complaint'] ?? j);
    final complaint = ComplaintRow.tryParse(raw);
    if (complaint == null) return null;
    return ComplaintThread(
      complaint: complaint,
      description: _str(j['description'] ?? raw['description']),
      resolutionNote: (j['resolution_note'] ?? raw['resolution_note'])
          ?.toString(),
      messages: [
        for (final m in _maps(j['messages']))
          if (ComplaintMessage.tryParse(m) case final message?) message,
      ],
    );
  }

  @override
  List<Object?> get props =>
      [complaint, description, messages, resolutionNote];
}

class ModerationReport extends Equatable {
  const ModerationReport({
    required this.id,
    required this.postId,
    required this.postText,
    required this.group,
    required this.reports,
    required this.hidden,
  });
  final String id, postId, postText, group;
  final int reports;
  final bool hidden;

  static ModerationReport? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return ModerationReport(
      id: id,
      postId: _str(j['post_id']),
      postText: _str(j['post_text'] ?? j['text']),
      group: _str(j['group_name'] ?? j['group']),
      reports: _int(j['reports']) ?? 1,
      hidden: j['hidden'] == true,
    );
  }

  @override
  List<Object?> get props => [id, postId, postText, group, reports, hidden];
}

class ModerationAction extends Equatable {
  const ModerationAction(
      {required this.id,
      required this.action,
      required this.actor,
      required this.at});
  final String id, action, actor;
  final DateTime? at;

  static ModerationAction? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null) return null;
    return ModerationAction(
        id: id,
        action: _str(j['action']),
        actor: _str(j['actor']),
        at: _date(j['at']));
  }

  @override
  List<Object?> get props => [id, action, actor, at];
}

// ── faculty test marks (#57) ───────────────────────────────────────────────

class BatchTest extends Equatable {
  const BatchTest({
    required this.id,
    required this.courseId,
    required this.moduleName,
    required this.maxMarks,
    required this.testDate,
    required this.scores,
  });
  final String id, courseId, moduleName;
  final num maxMarks;
  final String testDate;
  final List<Map<String, dynamic>> scores;

  static BatchTest? tryParse(Object? value) {
    final j = _map(value);
    final id = j == null ? null : _str(j['id']);
    if (id == null || id.isEmpty) return null;
    return BatchTest(
      id: id,
      courseId: _str(j['course_id']),
      moduleName: _str(j['module_name']),
      maxMarks: j['max_marks'] is num ? j['max_marks'] as num : 100,
      testDate: _str(j['test_date']),
      scores: _maps(j['scores'] ?? j['marks']),
    );
  }

  @override
  List<Object?> get props =>
      [id, courseId, moduleName, maxMarks, testDate, scores];
}

class MarksRosterRow extends Equatable {
  const MarksRosterRow({
    required this.studentId,
    required this.name,
    required this.admissionNumber,
    this.marks,
    this.absent = false,
  });
  final String studentId, name, admissionNumber;
  final num? marks;
  final bool absent;

  MarksRosterRow copyWith({num? marks, bool? absent, bool clearMarks = false}) =>
      MarksRosterRow(
        studentId: studentId,
        name: name,
        admissionNumber: admissionNumber,
        marks: clearMarks ? null : (marks ?? this.marks),
        absent: absent ?? this.absent,
      );

  Map<String, dynamic> toJson() => absent
      ? {'student_id': studentId, 'absent': true}
      : {'student_id': studentId, 'marks': marks ?? 0};

  @override
  List<Object?> get props =>
      [studentId, name, admissionNumber, marks, absent];
}

// ── Pack 04 operations shapes (#784 items 8-19) ────────────────────────────

/// `GET /api/team/ops/joining` — Monday joining by admission (item 10).
class JoiningStudent extends Equatable {
  const JoiningStudent({
    required this.admissionId,
    required this.locationId,
    required this.branchName,
    required this.studentName,
    required this.admissionNumber,
    required this.phoneMasked,
    required this.courses,
    required this.courseIds,
    required this.batchNames,
    required this.phase,
    required this.expectedJoiningDate,
    required this.actualJoiningDate,
    required this.joined,
    required this.reason,
    required this.note,
  });

  final String admissionId, studentName, admissionNumber, phase;
  final int locationId;
  final String? branchName, phoneMasked, courses;
  final List<String> courseIds, batchNames;
  final String? expectedJoiningDate, actualJoiningDate;
  final bool joined;
  final String? reason, note;

  static JoiningStudent? tryParse(Object? value) {
    final j = _map(value);
    final id = _str(j['admission_id']);
    if (id.isEmpty) return null;
    return JoiningStudent(
      admissionId: id,
      locationId: _int(j['location_id']) ?? 0,
      branchName: j['branch_name']?.toString(),
      studentName: _str(j['student_name']),
      admissionNumber: _str(j['admission_number']),
      phoneMasked: j['phone_masked']?.toString(),
      courses: j['courses']?.toString(),
      courseIds: [for (final c in (j['course_ids'] as List? ?? const [])) _str(c)],
      batchNames: [for (final b in (j['batch_names'] as List? ?? const [])) _str(b)],
      phase: _str(j['phase']),
      expectedJoiningDate: j['expected_joining_date']?.toString(),
      actualJoiningDate: j['actual_joining_date']?.toString(),
      joined: j['joined'] == true,
      reason: j['reason']?.toString(),
      note: j['note']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        admissionId,
        locationId,
        branchName,
        studentName,
        admissionNumber,
        phoneMasked,
        courses,
        courseIds,
        batchNames,
        phase,
        expectedJoiningDate,
        actualJoiningDate,
        joined,
        reason,
        note,
      ];
}

class OpsJoining extends Equatable {
  const OpsJoining({
    required this.date,
    required this.phase,
    required this.courseId,
    required this.noBatch,
    required this.allotted,
    required this.joined,
    required this.expected,
    required this.joinedPct,
    required this.students,
  });

  final String date;
  final String? phase, courseId;
  final int noBatch, allotted, joined, expected;
  final double? joinedPct;
  final List<JoiningStudent> students;

  static OpsJoining fromJson(Map<String, dynamic> j) {
    final counts = _map(j['counts']);
    return OpsJoining(
      date: _str(j['date']),
      phase: j['phase']?.toString(),
      courseId: j['course_id']?.toString(),
      noBatch: _int(counts['no_batch']) ?? 0,
      allotted: _int(counts['allotted']) ?? 0,
      joined: _int(counts['joined']) ?? 0,
      expected: _int(counts['expected']) ?? 0,
      joinedPct: _double(counts['joined_pct']),
      students: [
        for (final s in _maps(j['students']))
          if (JoiningStudent.tryParse(s) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props =>
      [date, phase, courseId, noBatch, allotted, joined, expected, joinedPct, students];
}

class JoiningCourse extends Equatable {
  const JoiningCourse({
    required this.courseId,
    required this.name,
    required this.expected,
    required this.joined,
    required this.notJoined,
    required this.joinedPct,
  });
  final String courseId, name;
  final int expected, joined, notJoined;
  final double? joinedPct;

  static JoiningCourse? tryParse(Object? value) {
    final j = _map(value);
    final id = _str(j['course_id']);
    if (id.isEmpty) return null;
    return JoiningCourse(
      courseId: id,
      name: _str(j['name']),
      expected: _int(j['expected']) ?? 0,
      joined: _int(j['joined']) ?? 0,
      notJoined: _int(j['not_joined']) ?? 0,
      joinedPct: _double(j['joined_pct']),
    );
  }

  @override
  List<Object?> get props => [courseId, name, expected, joined, notJoined, joinedPct];
}

class OpsJoiningCourses extends Equatable {
  const OpsJoiningCourses({required this.date, required this.courses});
  final String date;
  final List<JoiningCourse> courses;

  static OpsJoiningCourses fromJson(Map<String, dynamic> j) => OpsJoiningCourses(
        date: _str(j['date']),
        courses: [
          for (final c in _maps(j['courses']))
            if (JoiningCourse.tryParse(c) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [date, courses];
}

/// `GET /api/team/ops/batches?admission_id=` — batches with live seats for one
/// admission (item 9).
class OpsBatch extends Equatable {
  const OpsBatch({
    required this.batchId,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.startTime,
    required this.endTime,
    required this.daysOfWeek,
    required this.facultyName,
    required this.maxStudents,
    required this.taken,
    required this.seatsLeft,
    required this.courseIds,
  });

  final String batchId, name;
  final String? startDate, endDate, startTime, endTime, facultyName;
  final List<String> daysOfWeek, courseIds;
  final int? maxStudents;
  final int taken, seatsLeft;

  static OpsBatch? tryParse(Object? value) {
    final j = _map(value);
    final id = _str(j['batch_id']);
    if (id.isEmpty) return null;
    return OpsBatch(
      batchId: id,
      name: _str(j['name']),
      startDate: j['start_date']?.toString(),
      endDate: j['end_date']?.toString(),
      startTime: j['start_time']?.toString(),
      endTime: j['end_time']?.toString(),
      daysOfWeek: [for (final d in (j['days_of_week'] as List? ?? const [])) _str(d)],
      facultyName: j['faculty_name']?.toString(),
      maxStudents: _int(j['max_students']),
      taken: _int(j['taken']) ?? 0,
      seatsLeft: _int(j['seats_left']) ?? 0,
      courseIds: [for (final c in (j['course_ids'] as List? ?? const [])) _str(c)],
    );
  }

  @override
  List<Object?> get props => [
        batchId,
        name,
        startDate,
        endDate,
        startTime,
        endTime,
        daysOfWeek,
        facultyName,
        maxStudents,
        taken,
        seatsLeft,
        courseIds,
      ];
}

class OpsBatchList extends Equatable {
  const OpsBatchList({required this.admissionId, required this.batches});
  final String admissionId;
  final List<OpsBatch> batches;

  static OpsBatchList fromJson(Map<String, dynamic> j) => OpsBatchList(
        admissionId: _str(j['admission_id']),
        batches: [
          for (final b in _maps(j['batches']))
            if (OpsBatch.tryParse(b) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [admissionId, batches];
}

/// `GET /api/team/ops/dropouts` — the recommendation list (item 12).
class OpsDropout extends Equatable {
  const OpsDropout({
    required this.id,
    required this.admissionId,
    required this.locationId,
    required this.studentId,
    required this.studentName,
    required this.admissionNumber,
    required this.reason,
    required this.note,
    required this.decision,
    required this.recommendedAt,
    required this.decidedAt,
    required this.decisionNote,
  });

  final String id, admissionId, studentId, studentName, admissionNumber, reason, decision;
  final int locationId;
  final String? note, decisionNote;
  final DateTime? recommendedAt, decidedAt;

  bool get isPending => decision == 'pending';

  static OpsDropout? tryParse(Object? value) {
    final j = _map(value);
    final id = _str(j['id']);
    if (id.isEmpty) return null;
    return OpsDropout(
      id: id,
      admissionId: _str(j['admission_id']),
      locationId: _int(j['location_id']) ?? 0,
      studentId: _str(j['student_id']),
      studentName: _str(j['student_name']),
      admissionNumber: _str(j['admission_number']),
      reason: _str(j['reason']),
      note: j['note']?.toString(),
      decision: _str(j['decision']),
      recommendedAt: _date(j['recommended_at']),
      decidedAt: _date(j['decided_at']),
      decisionNote: j['decision_note']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        admissionId,
        locationId,
        studentId,
        studentName,
        admissionNumber,
        reason,
        note,
        decision,
        recommendedAt,
        decidedAt,
        decisionNote,
      ];
}

class OpsDropoutList extends Equatable {
  const OpsDropoutList({required this.status, required this.dropouts});
  final String? status;
  final List<OpsDropout> dropouts;

  static OpsDropoutList fromJson(Map<String, dynamic> j) => OpsDropoutList(
        status: j['status']?.toString(),
        dropouts: [
          for (final d in _maps(j['dropouts']))
            if (OpsDropout.tryParse(d) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [status, dropouts];
}

/// `GET /api/team/ops/alerts?date=` — branches under 70% joined (item 18).
class OpsAlert extends Equatable {
  const OpsAlert({
    required this.locationId,
    required this.branchName,
    required this.expected,
    required this.joined,
    required this.joinedPct,
  });
  final int locationId, expected, joined;
  final String? branchName;
  final double? joinedPct;

  static OpsAlert? tryParse(Object? value) {
    final j = _map(value);
    final id = _int(j['location_id']);
    if (id == null) return null;
    return OpsAlert(
      locationId: id,
      branchName: j['branch_name']?.toString(),
      expected: _int(j['expected']) ?? 0,
      joined: _int(j['joined']) ?? 0,
      joinedPct: _double(j['joined_pct']),
    );
  }

  @override
  List<Object?> get props =>
      [locationId, branchName, expected, joined, joinedPct];
}

class OpsAlerts extends Equatable {
  const OpsAlerts({
    required this.date,
    required this.thresholdPct,
    required this.alerts,
  });
  final String date;
  final double? thresholdPct;
  final List<OpsAlert> alerts;

  static OpsAlerts fromJson(Map<String, dynamic> j) => OpsAlerts(
        date: _str(j['date']),
        thresholdPct: _double(j['threshold_pct']),
        alerts: [
          for (final a in _maps(j['alerts']))
            if (OpsAlert.tryParse(a) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [date, thresholdPct, alerts];
}

/// `GET /api/team/ops/branches/{id}` — one branch's operations overview
/// (item 18).
class OpsBranchOverview extends Equatable {
  const OpsBranchOverview({
    required this.locationId,
    required this.branchName,
    required this.date,
    required this.noBatch,
    required this.allotted,
    required this.joined,
    required this.expected,
    required this.joinedPct,
    required this.absentThreeInARow,
    required this.dropoutsPending,
    required this.fees,
    required this.desk,
  });

  final int locationId;
  final String? branchName, date;
  final int noBatch, allotted, joined, expected;
  final double? joinedPct;
  final int? absentThreeInARow, dropoutsPending;

  /// The branch's own fees, only for a money role (a raw map).
  final Map<String, dynamic>? fees;

  /// The branch's student-desk queue counts (item 18), when the server sent
  /// them.
  final Map<String, dynamic>? desk;

  static OpsBranchOverview fromJson(Map<String, dynamic> j) {
    final joining = _map(j['joining']);
    return OpsBranchOverview(
      locationId: _int(j['location_id']) ?? 0,
      branchName: j['branch_name']?.toString(),
      date: j['date']?.toString(),
      noBatch: _int(joining['no_batch']) ?? 0,
      allotted: _int(joining['allotted']) ?? 0,
      joined: _int(joining['joined']) ?? 0,
      expected: _int(joining['expected']) ?? 0,
      joinedPct: _double(joining['joined_pct']),
      absentThreeInARow: _int(j['absent_three_in_a_row']),
      dropoutsPending: _int(j['dropouts_pending']),
      fees: j['fees'] is Map ? _map(j['fees']) : null,
      desk: j['desk'] is Map ? _map(j['desk']) : null,
    );
  }

  @override
  List<Object?> get props => [
        locationId,
        branchName,
        date,
        noBatch,
        allotted,
        joined,
        expected,
        joinedPct,
        absentThreeInARow,
        dropoutsPending,
        fees,
        desk,
      ];
}

/// `GET /api/team/ops/total-fees` — fees, collected and due by branch and by
/// course (item 19), with the overall total.
class TotalFeesCourse extends Equatable {
  const TotalFeesCourse({
    required this.courseId,
    required this.name,
    required this.students,
    required this.totalFeesPaise,
    required this.paidPaise,
    required this.duePaise,
  });
  final String courseId, name;
  final int students, totalFeesPaise, paidPaise, duePaise;

  static TotalFeesCourse? tryParse(Object? value) {
    final j = _map(value);
    final id = _str(j['course_id']);
    if (id.isEmpty) return null;
    return TotalFeesCourse(
      courseId: id,
      name: _str(j['name']),
      students: _int(j['students']) ?? 0,
      totalFeesPaise: _int(j['total_fees_paise']) ?? 0,
      paidPaise: _int(j['paid_paise']) ?? 0,
      duePaise: _int(j['due_paise']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      [courseId, name, students, totalFeesPaise, paidPaise, duePaise];
}

class TotalFeesBranch extends Equatable {
  const TotalFeesBranch({
    required this.locationId,
    required this.name,
    required this.students,
    required this.totalFeesPaise,
    required this.paidPaise,
    required this.duePaise,
    required this.byCourse,
  });
  final int locationId, students, totalFeesPaise, paidPaise, duePaise;
  final String name;
  final List<TotalFeesCourse> byCourse;

  static TotalFeesBranch? tryParse(Object? value) {
    final j = _map(value);
    final id = _int(j['location_id']);
    if (id == null) return null;
    return TotalFeesBranch(
      locationId: id,
      name: _str(j['name']),
      students: _int(j['students']) ?? 0,
      totalFeesPaise: _int(j['total_fees_paise']) ?? 0,
      paidPaise: _int(j['paid_paise']) ?? 0,
      duePaise: _int(j['due_paise']) ?? 0,
      byCourse: [
        for (final c in _maps(j['by_course']))
          if (TotalFeesCourse.tryParse(c) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props => [
        locationId,
        name,
        students,
        totalFeesPaise,
        paidPaise,
        duePaise,
        byCourse,
      ];
}

class TotalFeesReport extends Equatable {
  const TotalFeesReport({
    required this.branches,
    required this.students,
    required this.totalFeesPaise,
    required this.paidPaise,
    required this.duePaise,
  });
  final List<TotalFeesBranch> branches;
  final int students, totalFeesPaise, paidPaise, duePaise;

  static TotalFeesReport fromJson(Map<String, dynamic> j) {
    final total = _map(j['total']);
    return TotalFeesReport(
      branches: [
        for (final b in _maps(j['branches']))
          if (TotalFeesBranch.tryParse(b) case final row?) row,
      ],
      students: _int(total['students']) ?? 0,
      totalFeesPaise: _int(total['total_fees_paise']) ?? 0,
      paidPaise: _int(total['paid_paise']) ?? 0,
      duePaise: _int(total['due_paise']) ?? 0,
    );
  }

  @override
  List<Object?> get props =>
      [branches, students, totalFeesPaise, paidPaise, duePaise];
}

/// The counts behind the complaints tabs (item 17).
class ComplaintCounts extends Equatable {
  const ComplaintCounts({
    required this.open,
    required this.overdue,
    required this.escalated,
    required this.reopened,
    required this.resolved,
  });
  final int open, overdue, escalated, reopened, resolved;

  static ComplaintCounts fromJson(Map<String, dynamic> j) => ComplaintCounts(
        open: _int(j['open']) ?? 0,
        overdue: _int(j['overdue']) ?? 0,
        escalated: _int(j['escalated']) ?? 0,
        reopened: _int(j['reopened']) ?? 0,
        resolved: _int(j['resolved']) ?? 0,
      );

  @override
  List<Object?> get props => [open, overdue, escalated, reopened, resolved];
}

/// A module setting the app may show or change (`scorecards.hoo_sets_am_targets`).
class TeamSetting extends Equatable {
  const TeamSetting({
    required this.module,
    required this.key,
    required this.value,
    required this.type,
  });
  final String module, key, type;
  final Object? value;

  bool get asBool => value == true;
  int? get asInt => _int(value);

  static TeamSetting? tryParse(Object? value) {
    final j = _map(value);
    final module = _str(j['module']);
    final key = _str(j['key']);
    if (module.isEmpty || key.isEmpty) return null;
    return TeamSetting(
      module: module,
      key: key,
      value: j['value'],
      type: _str(j['type']),
    );
  }

  @override
  List<Object?> get props => [module, key, value, type];
}

class SettingsView extends Equatable {
  const SettingsView({required this.settings});
  final List<TeamSetting> settings;

  static SettingsView fromJson(Map<String, dynamic> j) => SettingsView(
        settings: [
          for (final s in _maps(j['settings']))
            if (TeamSetting.tryParse(s) case final row?) row,
        ],
      );

  TeamSetting? byKey(String module, String key) {
    for (final s in settings) {
      if (s.module == module && s.key == key) return s;
    }
    return null;
  }

  @override
  List<Object?> get props => [settings];
}
