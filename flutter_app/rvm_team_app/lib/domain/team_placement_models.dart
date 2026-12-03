// Pack 06 · Placement (#784 items 31-43): the shapes the Team API returns
// for the placement screens. Parsed defensively so a backend tweak cannot
// crash a screen; a missing field is null and the screen hides its control.
import 'package:equatable/equatable.dart';

import 'team_stage2_models.dart';

int? _int(Object? v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));
String? _text(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

DateTime? _date(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;
Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};
Map<String, dynamic>? _mapOrNull(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : null;
List<Map<String, dynamic>> _maps(Object? v) => [
      if (v is List)
        for (final e in v)
          if (e is Map) e.cast<String, dynamic>(),
    ];

String placementMoney(int? paise) {
  if (paise == null) return '—';
  final rupees = paise / 100;
  final whole = rupees.truncate();
  final sign = whole < 0 ? '-' : '';
  final digits = whole.abs().toString();
  final grouped =
      digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '$sign₹$grouped';
}

// ── summary (item 31) ─────────────────────────────────────────────────────

class PlacementTodaySoFar extends Equatable {
  const PlacementTodaySoFar({
    required this.calls,
    required this.connected,
    required this.converted,
    this.proofsApproved,
  });

  final int calls, connected, converted;
  final int? proofsApproved;

  static PlacementTodaySoFar? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementTodaySoFar(
      calls: _int(j['calls']) ?? 0,
      connected: _int(j['connected']) ?? 0,
      converted: _int(j['converted']) ?? 0,
      proofsApproved: _int(j['proofs_approved']),
    );
  }

  @override
  List<Object?> get props => [calls, connected, converted, proofsApproved];
}

class PlacementFollowupCounts extends Equatable {
  const PlacementFollowupCounts({
    this.available = false,
    this.reason,
    this.asOf,
    this.today = 0,
    this.overdue = 0,
    this.upcoming = 0,
    this.newToday = 0,
    this.totalOpen = 0,
    this.closed,
    this.closedReason,
  });

  final bool available;
  final String? reason, asOf, closedReason;
  final int today, overdue, upcoming, newToday, totalOpen;
  final int? closed;

  static PlacementFollowupCounts? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementFollowupCounts(
      available: j['available'] != false,
      reason: _text(j['reason']),
      asOf: _text(j['as_of']),
      today: _int(j['today']) ?? 0,
      overdue: _int(j['overdue']) ?? 0,
      upcoming: _int(j['upcoming']) ?? 0,
      newToday: _int(j['new_today']) ?? 0,
      totalOpen: _int(j['total_open']) ?? 0,
      closed: _int(j['closed']),
      closedReason: _text(j['closed_reason']),
    );
  }

  @override
  List<Object?> get props => [
        available,
        reason,
        asOf,
        today,
        overdue,
        upcoming,
        newToday,
        totalOpen,
        closed,
        closedReason,
      ];
}

class PlacementProofCounts extends Equatable {
  const PlacementProofCounts({
    this.available = false,
    this.reason,
    this.verifyDays = 14,
    this.open = 0,
    this.late = 0,
    this.waitingForStudent = 0,
    this.approvedToday = 0,
    this.rejectedToday = 0,
  });

  final bool available;
  final String? reason;
  final int verifyDays, open, late, waitingForStudent;
  final int approvedToday, rejectedToday;

  static PlacementProofCounts? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementProofCounts(
      available: j['available'] != false,
      reason: _text(j['reason']),
      verifyDays: _int(j['verify_days']) ?? 14,
      open: _int(j['open']) ?? 0,
      late: _int(j['late']) ?? 0,
      waitingForStudent: _int(j['waiting_for_student']) ?? 0,
      approvedToday: _int(j['approved_today']) ?? 0,
      rejectedToday: _int(j['rejected_today']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [
        available,
        reason,
        verifyDays,
        open,
        late,
        waitingForStudent,
        approvedToday,
        rejectedToday,
      ];
}

class PlacementCampusSummary extends Equatable {
  const PlacementCampusSummary({
    this.available = false,
    this.partial = false,
    this.reason,
    this.companies,
    this.overdue,
    this.dueToday,
    this.callsToday,
    this.connectedToday,
  });

  final bool available, partial;
  final String? reason;
  final int? companies, overdue, dueToday, callsToday, connectedToday;

  static PlacementCampusSummary? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementCampusSummary(
      available: j['available'] == true,
      partial: j['partial'] == true,
      reason: _text(j['reason']),
      companies: _int(j['companies']),
      overdue: _int(j['overdue']),
      dueToday: _int(j['due_today']),
      callsToday: _int(j['calls_today']),
      connectedToday: _int(j['connected_today']),
    );
  }

  @override
  List<Object?> get props => [
        available,
        partial,
        reason,
        companies,
        overdue,
        dueToday,
        callsToday,
        connectedToday,
      ];
}

class PlacementSummary extends Equatable {
  const PlacementSummary({
    this.adminId,
    this.isHead = false,
    this.todaySoFar,
    this.callsToday = 0,
    this.connectedToday = 0,
    this.convertedToday = 0,
    this.followups,
    this.proofs,
    this.campus,
  });

  final String? adminId;
  final bool isHead;
  final PlacementTodaySoFar? todaySoFar;
  final int callsToday, connectedToday, convertedToday;
  final PlacementFollowupCounts? followups;
  final PlacementProofCounts? proofs;
  final PlacementCampusSummary? campus;

  bool get available => todaySoFar != null || followups?.available == true;

  factory PlacementSummary.fromJson(Map<String, dynamic> j) {
    final scheduler = _map(j['scheduler']);
    return PlacementSummary(
      adminId: _text(j['admin_id']),
      isHead: j['is_head'] == true,
      todaySoFar: PlacementTodaySoFar.tryParse(j['today_so_far']),
      callsToday: _int(scheduler['calls_today']) ?? 0,
      connectedToday: _int(scheduler['connected_today']) ?? 0,
      convertedToday: _int(scheduler['converted_today']) ?? 0,
      followups: PlacementFollowupCounts.tryParse(j['followups']),
      proofs: PlacementProofCounts.tryParse(j['proofs']),
      campus: PlacementCampusSummary.tryParse(j['campus']),
    );
  }

  static PlacementSummary? tryParse(Object? value) {
    final j = _mapOrNull(value);
    return j == null ? null : PlacementSummary.fromJson(j);
  }

  @override
  List<Object?> get props => [
        adminId,
        isHead,
        todaySoFar,
        callsToday,
        connectedToday,
        convertedToday,
        followups,
        proofs,
        campus,
      ];
}

// ── one company (items 32, 33, 37) ───────────────────────────────────────

class PlacementOwner extends Equatable {
  const PlacementOwner({
    this.adminId,
    this.employeeId,
    this.name,
    this.isHead = false,
  });

  final String? adminId, employeeId, name;
  final bool isHead;

  static PlacementOwner? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementOwner(
      adminId: _text(j['admin_id']),
      employeeId: _text(j['employee_id']),
      name: _text(j['name']),
      isHead: j['is_head'] == true,
    );
  }

  @override
  List<Object?> get props => [adminId, employeeId, name, isHead];
}

class PlacementCall extends Equatable {
  const PlacementCall({
    this.callId,
    this.at,
    this.by,
    this.byUserId,
    this.outcome,
    this.status,
    this.inProgressState,
    this.nextFollowUpOn,
    this.durationSeconds,
    this.remark,
    this.openingsRoles = const [],
    this.openingsCount,
    this.notConnectedReason,
    this.reasonNotConverted,
    this.spokeTo,
  });

  final Object? callId;
  final DateTime? at;
  final String? by, byUserId, outcome, status, inProgressState;
  final String? nextFollowUpOn;
  final int? durationSeconds;
  final String? remark;
  final List<String> openingsRoles;
  final int? openingsCount;
  final String? notConnectedReason, reasonNotConverted, spokeTo;

  static PlacementCall? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final roles = <String>[
      if (j['openings_roles'] is List)
        for (final r in j['openings_roles'] as List)
          if (_text(r) != null) _text(r)!,
    ];
    return PlacementCall(
      callId: j['call_id'],
      at: _date(j['at']),
      by: _text(j['by']),
      byUserId: _text(j['by_user_id']),
      outcome: _text(j['outcome']),
      status: _text(j['status']),
      inProgressState: _text(j['in_progress_state']),
      nextFollowUpOn: _text(j['next_follow_up_on']),
      durationSeconds: _int(j['duration_seconds']),
      remark: _text(j['remark']),
      openingsRoles: roles,
      openingsCount: _int(j['openings_count']),
      notConnectedReason: _text(j['not_connected_reason']),
      reasonNotConverted: _text(j['reason_not_converted']),
      spokeTo: _text(j['spoke_to']),
    );
  }

  String? get outcomeLabel {
    final o = outcome;
    if (o == null) return null;
    if (o == 'connected') return 'Connected';
    if (o == 'not_connected') return 'Not connected';
    return o.replaceAll('_', ' ');
  }

  @override
  List<Object?> get props => [
        callId,
        at,
        by,
        byUserId,
        outcome,
        status,
        inProgressState,
        nextFollowUpOn,
        durationSeconds,
        remark,
        openingsRoles,
        openingsCount,
        notConnectedReason,
        reasonNotConverted,
        spokeTo,
      ];
}

class PlacementVerifiedStudent extends Equatable {
  const PlacementVerifiedStudent({
    this.proofId,
    this.admissionId,
    this.studentName,
    this.admissionNumber,
    this.role,
    this.status,
    this.joiningDate,
    this.verifiedAt,
    this.payoutStatus,
  });

  final String? proofId, admissionId, studentName, admissionNumber;
  final String? role, status;
  final DateTime? joiningDate, verifiedAt;
  final String? payoutStatus;

  static PlacementVerifiedStudent? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementVerifiedStudent(
      proofId: _text(j['proof_id']),
      admissionId: _text(j['admission_id']),
      studentName: _text(j['student_name']),
      admissionNumber: _text(j['admission_number']),
      role: _text(j['role']),
      status: _text(j['status']),
      joiningDate: _date(j['joining_date']),
      verifiedAt: _date(j['verified_at']),
      payoutStatus: _text(j['payout_status']),
    );
  }

  @override
  List<Object?> get props => [
        proofId,
        admissionId,
        studentName,
        admissionNumber,
        role,
        status,
        joiningDate,
        verifiedAt,
        payoutStatus,
      ];
}

class PlacementVerifiedStudents extends Equatable {
  const PlacementVerifiedStudents({
    this.entryId,
    this.company,
    this.count = 0,
    this.students = const [],
  });

  final String? entryId, company;
  final int count;
  final List<PlacementVerifiedStudent> students;

  static PlacementVerifiedStudents? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementVerifiedStudents(
      entryId: _text(j['entry_id']),
      company: _text(j['company']),
      count: _int(j['count']) ?? 0,
      students: [
        for (final s in _maps(j['students']))
          if (PlacementVerifiedStudent.tryParse(s) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props => [entryId, company, count, students];
}

class PlacementCompanyDetail extends Equatable {
  const PlacementCompanyDetail({
    required this.entryId,
    this.companyName,
    this.city,
    this.turnoverBand,
    this.contactPerson,
    this.contactRole,
    this.phoneMasked,
    this.status,
    this.nextFollowUpOn,
    this.lastCallOutcome,
    this.latestRemark,
    this.allottedAdminId,
    this.owner,
    this.isMine = false,
    this.readOnly = false,
    this.canWork = false,
    this.callCount = 0,
    this.lastCall,
    this.callsSource,
    this.calls = const [],
    this.verifiedStudents,
  });

  final String entryId;
  final String? companyName, city, turnoverBand, contactPerson, contactRole;
  final String? phoneMasked, status, nextFollowUpOn, lastCallOutcome;
  final String? latestRemark, allottedAdminId, callsSource;
  final PlacementOwner? owner;
  final bool isMine, readOnly, canWork;
  final int callCount;
  final PlacementCall? lastCall;
  final List<PlacementCall> calls;
  final PlacementVerifiedStudents? verifiedStudents;

  static PlacementCompanyDetail? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final id = _text(j['entry_id']);
    if (id == null) return null;
    return PlacementCompanyDetail(
      entryId: id,
      companyName: _text(j['company_name']),
      city: _text(j['city']),
      turnoverBand: _text(j['turnover_band']),
      contactPerson: _text(j['contact_person']),
      contactRole: _text(j['contact_role']),
      phoneMasked: _text(j['phone_masked']),
      status: _text(j['status']),
      nextFollowUpOn: _text(j['next_follow_up_on']),
      lastCallOutcome: _text(j['last_call_outcome']),
      latestRemark: _text(j['latest_remark']),
      allottedAdminId: _text(j['allotted_admin_id']),
      owner: PlacementOwner.tryParse(j['owner']),
      isMine: j['is_mine'] == true,
      readOnly: j['read_only'] == true,
      canWork: j['can_work'] == true,
      callCount: _int(j['call_count']) ?? 0,
      lastCall: PlacementCall.tryParse(j['last_call']),
      callsSource: _text(j['calls_source']),
      calls: [
        for (final c in _maps(j['calls']))
          if (PlacementCall.tryParse(c) case final row?) row,
      ],
      verifiedStudents:
          PlacementVerifiedStudents.tryParse(j['verified_students']),
    );
  }

  @override
  List<Object?> get props => [
        entryId,
        companyName,
        city,
        turnoverBand,
        contactPerson,
        contactRole,
        phoneMasked,
        status,
        nextFollowUpOn,
        lastCallOutcome,
        latestRemark,
        allottedAdminId,
        owner,
        isMine,
        readOnly,
        canWork,
        callCount,
        lastCall,
        callsSource,
        calls,
        verifiedStudents,
      ];
}

class PlacementCallHistory extends Equatable {
  const PlacementCallHistory({
    required this.entryId,
    this.available = false,
    this.source,
    this.campusReason,
    this.callCount = 0,
    this.lastCall,
    this.calls = const [],
  });

  final String entryId;
  final bool available;
  final String? source, campusReason;
  final int callCount;
  final PlacementCall? lastCall;
  final List<PlacementCall> calls;

  static PlacementCallHistory? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final id = _text(j['entry_id']);
    if (id == null) return null;
    return PlacementCallHistory(
      entryId: id,
      available: j['available'] == true,
      source: _text(j['source']),
      campusReason: _text(j['campus_reason']),
      callCount: _int(j['call_count']) ?? 0,
      lastCall: PlacementCall.tryParse(j['last_call']),
      calls: [
        for (final c in _maps(j['calls']))
          if (PlacementCall.tryParse(c) case final row?) row,
      ],
    );
  }

  @override
  List<Object?> get props =>
      [entryId, available, source, campusReason, callCount, lastCall, calls];
}

class PlacementSearchRow extends Equatable {
  const PlacementSearchRow({
    required this.followup,
    this.city,
    this.contactPerson,
    this.contactRole,
    this.callCount,
    this.ownerName,
    this.isMine = false,
    this.readOnly = false,
    this.canWork = false,
  });

  final PlacementFollowup followup;
  final String? city, contactPerson, contactRole, ownerName;

  String get entryId => followup.entryId;
  String? get companyName => followup.companyName;
  String? get phoneMasked => followup.phoneMasked;
  final int? callCount;
  final bool isMine, readOnly, canWork;

  @override
  List<Object?> get props => [
        followup,
        city,
        contactPerson,
        contactRole,
        callCount,
        ownerName,
        isMine,
        readOnly,
        canWork,
      ];
}

class PlacementCompanySearch extends Equatable {
  const PlacementCompanySearch({
    this.q,
    this.scope,
    this.searchedCallers = 0,
    this.truncatedCallers = false,
    this.source,
    this.note,
    this.rows = const [],
    this.truncated = false,
  });

  final String? q, scope, source, note;
  final int searchedCallers;
  final bool truncatedCallers, truncated;
  final List<PlacementSearchRow> rows;

  static PlacementCompanySearch? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementCompanySearch(
      q: _text(j['q']),
      scope: _text(j['scope']),
      searchedCallers: _int(j['searched_callers']) ?? 0,
      truncatedCallers: j['truncated_callers'] == true,
      source: _text(j['source']),
      note: _text(j['note']),
      rows: [
        for (final r in _maps(j['rows']))
          if (_searchRow(r) case final row?) row,
      ],
      truncated: j['truncated'] == true,
    );
  }

  static PlacementSearchRow? _searchRow(Map<String, dynamic> j) {
    final followup = _followup(j);
    if (followup == null) return null;
    final owner = _map(j['owner']);
    return PlacementSearchRow(
      followup: followup,
      city: _text(j['city']),
      contactPerson: _text(j['contact_person']),
      contactRole: _text(j['contact_role']),
      callCount: _int(j['call_count']),
      ownerName: _text(j['owner_name']) ?? _text(owner['name']),
      isMine: j['is_mine'] == true,
      readOnly: j['read_only'] == true,
      canWork: j['can_work'] == true,
    );
  }

  @override
  List<Object?> get props => [
        q,
        scope,
        searchedCallers,
        truncatedCallers,
        source,
        note,
        rows,
        truncated,
      ];
}

// ── next company (item 35) ────────────────────────────────────────────────

class PlacementRemaining extends Equatable {
  const PlacementRemaining({
    this.overdue = 0,
    this.today = 0,
    this.newToday = 0,
  });

  final int overdue, today, newToday;

  static PlacementRemaining? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementRemaining(
      overdue: _int(j['overdue']) ?? 0,
      today: _int(j['today']) ?? 0,
      newToday: _int(j['new']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [overdue, today, newToday];
}

class PlacementNextCompany extends Equatable {
  const PlacementNextCompany({
    this.adminId,
    this.tab,
    this.bucket,
    this.row,
    this.remaining,
    this.total = 0,
  });

  final String? adminId, tab, bucket;
  final PlacementFollowup? row;
  final PlacementRemaining? remaining;
  final int total;

  bool get hasRow => row != null;

  static PlacementNextCompany? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementNextCompany(
      adminId: _text(j['admin_id']),
      tab: _text(j['tab']),
      bucket: _text(j['bucket']),
      row: _followup(j['row']),
      remaining: PlacementRemaining.tryParse(j['remaining']),
      total: _int(j['total']) ?? 0,
    );
  }

  String get bucketLabel => switch (bucket) {
        'overdue' => 'Overdue',
        'today' => 'Due today',
        'new' => 'New today',
        _ => 'Next',
      };

  @override
  List<Object?> get props => [adminId, tab, bucket, row, remaining, total];
}

// ── one verification (items 38, 39, 41) ───────────────────────────────────

class PlacementVerificationTask extends Equatable {
  const PlacementVerificationTask({
    required this.id,
    this.studentName,
    this.company,
    this.role,
    this.source,
    this.createdAt,
    this.ageDays = 0,
    this.status,
    this.decidedAt,
    this.withdrawnAt,
  });

  final String id;
  final String? studentName, company, role, source, status;
  final DateTime? createdAt, decidedAt, withdrawnAt;
  final int ageDays;

  static PlacementVerificationTask? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final id = _text(j['id']);
    if (id == null) return null;
    return PlacementVerificationTask(
      id: id,
      studentName: _text(j['student_name']),
      company: _text(j['company']),
      role: _text(j['role']),
      source: _text(j['source']),
      createdAt: _date(j['created_at']),
      ageDays: _int(j['age_days']) ?? 0,
      status: _text(j['status']),
      decidedAt: _date(j['decided_at']),
      withdrawnAt: _date(j['withdrawn_at']),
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
        status,
        decidedAt,
        withdrawnAt,
      ];
}

class PlacementLetterMeta extends Equatable {
  const PlacementLetterMeta({
    this.contentType,
    this.documentType,
    this.uploaded = false,
    this.inline = true,
    this.downloadAllowed = false,
  });

  final String? contentType, documentType;
  final bool uploaded, inline, downloadAllowed;

  static PlacementLetterMeta? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementLetterMeta(
      contentType: _text(j['content_type']),
      documentType: _text(j['document_type']),
      uploaded: j['uploaded'] == true,
      inline: j['inline'] != false,
      downloadAllowed: j['download_allowed'] == true,
    );
  }

  @override
  List<Object?> get props =>
      [contentType, documentType, uploaded, inline, downloadAllowed];
}

class PlacementProofDetail extends Equatable {
  const PlacementProofDetail({
    this.available = false,
    this.reason,
    this.status,
    this.salaryPaise,
    this.joiningDate,
    this.sentAt,
    this.submittedAt,
    this.dueAt,
    this.decidedAt,
    this.decidedBy,
    this.approvedAt,
    this.approvedByName,
    this.rejectionReason,
    this.note,
    this.letter,
  });

  final bool available;
  final String? reason,
      status,
      decidedBy,
      approvedByName,
      rejectionReason,
      note;
  final int? salaryPaise;
  final DateTime? joiningDate,
      sentAt,
      submittedAt,
      dueAt,
      decidedAt,
      approvedAt;
  final PlacementLetterMeta? letter;

  static PlacementProofDetail? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementProofDetail(
      available: j['available'] == true,
      reason: _text(j['reason']),
      status: _text(j['status']),
      salaryPaise: _int(j['salary_paise']),
      joiningDate: _date(j['joining_date']),
      sentAt: _date(j['sent_at']),
      submittedAt: _date(j['submitted_at']),
      dueAt: _date(j['due_at']),
      decidedAt: _date(j['decided_at']),
      decidedBy: _text(j['decided_by']),
      approvedAt: _date(j['approved_at']),
      approvedByName: _text(j['approved_by_name']),
      rejectionReason: _text(j['rejection_reason']),
      note: _text(j['note']),
      letter: PlacementLetterMeta.tryParse(j['letter']),
    );
  }

  @override
  List<Object?> get props => [
        available,
        reason,
        status,
        salaryPaise,
        joiningDate,
        sentAt,
        submittedAt,
        dueAt,
        decidedAt,
        decidedBy,
        approvedAt,
        approvedByName,
        rejectionReason,
        note,
        letter,
      ];
}

class PlacementPlacedRecord extends Equatable {
  const PlacementPlacedRecord({
    this.company,
    this.role,
    this.status,
    this.eventDate,
    this.receivedAt,
    this.source,
  });

  final String? company, role, status, source;
  final DateTime? eventDate, receivedAt;

  static PlacementPlacedRecord? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementPlacedRecord(
      company: _text(j['company']),
      role: _text(j['role']),
      status: _text(j['status']),
      eventDate: _date(j['event_date']),
      receivedAt: _date(j['received_at']),
      source: _text(j['source']),
    );
  }

  @override
  List<Object?> get props =>
      [company, role, status, eventDate, receivedAt, source];
}

class PlacementVerificationCall extends Equatable {
  const PlacementVerificationCall({
    this.at,
    this.kind,
    this.outcome,
    this.note,
    this.by,
    this.spokeTo,
    this.joinedStatus,
    this.joiningDate,
    this.testimonial,
    this.testimonialStatus,
    this.companyConfirms,
    this.roleDateMatch,
    this.retryAt,
    this.studentJoined,
    this.companyConfirmed,
    this.roleMatched,
  });

  final DateTime? at, joiningDate, retryAt;
  final String? kind, outcome, note, by, spokeTo, joinedStatus;
  final String? testimonial, testimonialStatus, companyConfirms, roleDateMatch;
  final bool? studentJoined, companyConfirmed, roleMatched;

  static PlacementVerificationCall? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementVerificationCall(
      at: _date(j['at']),
      kind: _text(j['kind']),
      outcome: _text(j['outcome']),
      note: _text(j['note']),
      by: _text(j['by']),
      spokeTo: _text(j['spoke_to']),
      joinedStatus: _text(j['joined_status']),
      joiningDate: _date(j['joining_date']),
      testimonial: _text(j['testimonial']),
      testimonialStatus: _text(j['testimonial_status']),
      companyConfirms: _text(j['company_confirms']),
      roleDateMatch: _text(j['role_date_match']),
      retryAt: _date(j['retry_at']),
      studentJoined:
          j['student_joined'] is bool ? j['student_joined'] as bool : null,
      companyConfirmed: j['company_confirmed'] is bool
          ? j['company_confirmed'] as bool
          : null,
      roleMatched: j['role_matched'] is bool ? j['role_matched'] as bool : null,
    );
  }

  bool get confirmed =>
      outcome == 'confirmed' ||
      studentJoined == true ||
      companyConfirmed == true;

  @override
  List<Object?> get props => [
        at,
        kind,
        outcome,
        note,
        by,
        spokeTo,
        joinedStatus,
        joiningDate,
        testimonial,
        testimonialStatus,
        companyConfirms,
        roleDateMatch,
        retryAt,
        studentJoined,
        companyConfirmed,
        roleMatched,
      ];
}

class PlacementRetry extends Equatable {
  const PlacementRetry({
    this.id,
    this.kind,
    this.retryAt,
    this.note,
    this.createdAt,
  });

  final String? id, kind, note;
  final DateTime? retryAt, createdAt;

  static PlacementRetry? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementRetry(
      id: _text(j['id']),
      kind: _text(j['kind']),
      retryAt: _date(j['retry_at']),
      note: _text(j['note']),
      createdAt: _date(j['created_at']),
    );
  }

  @override
  List<Object?> get props => [id, kind, retryAt, note, createdAt];
}

class PlacementApproveCheck extends Equatable {
  const PlacementApproveCheck({
    this.canApprove = false,
    this.letterPresent = false,
    this.proofStatus,
    this.studentCalled = false,
    this.companyCalled = false,
    this.alreadyRewarded = false,
    this.reasons = const [],
    this.serverAuthoritative = false,
  });

  final bool canApprove, letterPresent, studentCalled, companyCalled;
  final bool alreadyRewarded, serverAuthoritative;
  final String? proofStatus;
  final List<String> reasons;

  static PlacementApproveCheck? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementApproveCheck(
      canApprove: j['can_approve'] == true,
      letterPresent: j['letter_present'] == true,
      proofStatus: _text(j['proof_status']),
      studentCalled: j['student_called'] == true,
      companyCalled: j['company_called'] == true,
      alreadyRewarded: j['already_rewarded'] == true,
      reasons: [
        for (final r in (j['reasons'] as List? ?? const []))
          if (_text(r) != null) _text(r)!,
      ],
      serverAuthoritative: j['server_authoritative'] == true,
    );
  }

  /// The plain words for a server reason code.
  static String reasonLabel(String code) => switch (code) {
        'NO_PROOF' => 'The student has not sent a proof yet.',
        'ALREADY_DECIDED' => 'This task is already decided.',
        'LETTER_REQUIRED' => 'The offer or joining letter is missing.',
        'STUDENT_CALL_REQUIRED' => 'The student has not been called yet.',
        'COMPANY_CALL_REQUIRED' => 'The company has not been called yet.',
        'ALREADY_REWARDED' =>
          'This student was already rewarded for this company.',
        _ => code.replaceAll('_', ' ').toLowerCase(),
      };

  @override
  List<Object?> get props => [
        canApprove,
        letterPresent,
        proofStatus,
        studentCalled,
        companyCalled,
        alreadyRewarded,
        reasons,
        serverAuthoritative,
      ];
}

class PlacementPayoutAccount extends Equatable {
  const PlacementPayoutAccount({
    this.kind,
    this.last4,
    this.status,
    this.verifiedAt,
  });

  final String? kind, last4, status;
  final DateTime? verifiedAt;

  static PlacementPayoutAccount? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementPayoutAccount(
      kind: _text(j['kind']),
      last4: _text(j['last4']),
      status: _text(j['status']),
      verifiedAt: _date(j['verified_at']),
    );
  }

  @override
  List<Object?> get props => [kind, last4, status, verifiedAt];
}

class PlacementPayoutSummary extends Equatable {
  const PlacementPayoutSummary({
    this.available = false,
    this.status,
    this.mode,
    this.amountPaise,
    this.createdAt,
    this.updatedAt,
    this.paidAt,
    this.account,
    this.upiAvailable = false,
    this.note,
  });

  final bool available, upiAvailable;
  final String? status, mode, note;
  final int? amountPaise;
  final DateTime? createdAt, updatedAt, paidAt;
  final PlacementPayoutAccount? account;

  static PlacementPayoutSummary? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementPayoutSummary(
      available: j['available'] == true,
      status: _text(j['status']),
      mode: _text(j['mode']),
      amountPaise: _int(j['amount_paise']),
      createdAt: _date(j['created_at']),
      updatedAt: _date(j['updated_at']),
      paidAt: _date(j['paid_at']),
      account: PlacementPayoutAccount.tryParse(j['account']),
      upiAvailable: j['upi_available'] == true,
      note: _text(j['note']),
    );
  }

  @override
  List<Object?> get props => [
        available,
        status,
        mode,
        amountPaise,
        createdAt,
        updatedAt,
        paidAt,
        account,
        upiAvailable,
        note,
      ];
}

class PlacementTestimonial extends Equatable {
  const PlacementTestimonial({
    this.available = false,
    this.reason,
    this.text,
    this.videoStatus,
    this.recordedAt,
    this.by,
    this.joinedStatus,
    this.joiningDate,
  });

  final bool available;
  final String? reason, text, videoStatus, by, joinedStatus;
  final DateTime? recordedAt, joiningDate;

  static PlacementTestimonial? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementTestimonial(
      available: j['available'] == true,
      reason: _text(j['reason']),
      text: _text(j['text']),
      videoStatus: _text(j['video_status']),
      recordedAt: _date(j['recorded_at']),
      by: _text(j['by']),
      joinedStatus: _text(j['joined_status']),
      joiningDate: _date(j['joining_date']),
    );
  }

  @override
  List<Object?> get props => [
        available,
        reason,
        text,
        videoStatus,
        recordedAt,
        by,
        joinedStatus,
        joiningDate,
      ];
}

class PlacementMarketingConsent extends Equatable {
  const PlacementMarketingConsent({
    this.available = false,
    this.reason,
    this.granted = false,
    this.grantedAt,
    this.withdrawnAt,
    this.textVersion,
    this.language,
  });

  final bool available, granted;
  final String? reason, textVersion, language;
  final DateTime? grantedAt, withdrawnAt;

  static PlacementMarketingConsent? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementMarketingConsent(
      available: j['available'] == true,
      reason: _text(j['reason']),
      granted: j['granted'] == true,
      grantedAt: _date(j['granted_at']),
      withdrawnAt: _date(j['withdrawn_at']),
      textVersion: _text(j['text_version']),
      language: _text(j['language']),
    );
  }

  @override
  List<Object?> get props => [
        available,
        reason,
        granted,
        grantedAt,
        withdrawnAt,
        textVersion,
        language
      ];
}

class PlacementVerificationDetail extends Equatable {
  const PlacementVerificationDetail({
    required this.task,
    this.proof,
    this.placedRecord,
    this.calls = const [],
    this.retries = const [],
    this.approvePrecheck,
    this.approveCheck,
    this.payout,
    this.payoutSummary,
    this.alreadyRewarded = false,
    this.rewardPayoutId,
    this.testimonial,
    this.marketingConsent,
  });

  final PlacementVerificationTask task;
  final PlacementProofDetail? proof;
  final PlacementPlacedRecord? placedRecord;
  final List<PlacementVerificationCall> calls;
  final List<PlacementRetry> retries;
  final PlacementApproveCheck? approvePrecheck;
  final PlacementApproveCheck? approveCheck;
  final PlacementPayoutSummary? payout;
  final PlacementPayoutSummary? payoutSummary;
  final bool alreadyRewarded;
  final String? rewardPayoutId;
  final PlacementTestimonial? testimonial;
  final PlacementMarketingConsent? marketingConsent;

  PlacementVerificationCall? callFor(String kind) {
    for (final c in calls) {
      if (c.kind == kind) return c;
    }
    return null;
  }

  static PlacementVerificationDetail? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final task = PlacementVerificationTask.tryParse(j['task']);
    if (task == null) return null;
    return PlacementVerificationDetail(
      task: task,
      proof: PlacementProofDetail.tryParse(j['proof']),
      placedRecord: PlacementPlacedRecord.tryParse(j['placed_record']),
      calls: [
        for (final c in _maps(j['calls']))
          if (PlacementVerificationCall.tryParse(c) case final row?) row,
      ],
      retries: [
        for (final r in _maps(j['retries']))
          if (PlacementRetry.tryParse(r) case final row?) row,
      ],
      approvePrecheck: PlacementApproveCheck.tryParse(j['approve_precheck']),
      approveCheck: PlacementApproveCheck.tryParse(j['approve_check']),
      payout: PlacementPayoutSummary.tryParse(j['payout']),
      payoutSummary: PlacementPayoutSummary.tryParse(j['payout_summary']),
      alreadyRewarded: j['already_rewarded'] == true,
      rewardPayoutId: _text(j['reward_payout_id']),
      testimonial: PlacementTestimonial.tryParse(j['testimonial']),
      marketingConsent:
          PlacementMarketingConsent.tryParse(j['marketing_consent']),
    );
  }

  @override
  List<Object?> get props => [
        task,
        proof,
        placedRecord,
        calls,
        retries,
        approvePrecheck,
        approveCheck,
        payout,
        payoutSummary,
        alreadyRewarded,
        rewardPayoutId,
        testimonial,
        marketingConsent,
      ];
}

class PlacementLetter extends Equatable {
  const PlacementLetter({
    this.task,
    this.company,
    this.role,
    this.contentType,
    this.url,
    this.expiresInSeconds = 300,
    this.inline = true,
    this.downloadAllowed = false,
    this.flagSecureRequired = true,
  });

  final String? task, company, role, contentType, url;
  final int expiresInSeconds;
  final bool inline, downloadAllowed, flagSecureRequired;

  static PlacementLetter? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final protection = _map(j['screenshot_protection']);
    final url = _text(j['url']) ?? _text(j['signed_url']);
    return PlacementLetter(
      task: _text(j['task']),
      company: _text(j['company']),
      role: _text(j['role']),
      contentType: _text(j['content_type']),
      url: url,
      expiresInSeconds: _int(j['expires_in_seconds']) ?? 300,
      inline: j['inline'] != false,
      downloadAllowed: j['download_allowed'] == true,
      flagSecureRequired: protection['app_must_set'] == 'FLAG_SECURE' ||
          protection['enforced_by_app'] == true,
    );
  }

  @override
  List<Object?> get props => [
        task,
        company,
        role,
        contentType,
        url,
        expiresInSeconds,
        inline,
        downloadAllowed,
        flagSecureRequired,
      ];
}

// ── Head of Placement callers (item 42) ───────────────────────────────────

class PlacementCallerRow extends Equatable {
  const PlacementCallerRow({
    required this.employeeId,
    this.name,
    this.campusAdminId,
    this.isHead = false,
    this.active = false,
    this.callsToday = 0,
    this.connectedToday = 0,
    this.convertedToday = 0,
    this.assigned,
    this.dueToday,
    this.overdue,
    this.dailyTarget = 30,
    this.callsLeft = 0,
    this.campusAvailable = false,
    this.campusReason,
  });

  final String employeeId;
  final String? name, campusAdminId, campusReason;
  final bool isHead, active, campusAvailable;
  final int callsToday, connectedToday, convertedToday, dailyTarget, callsLeft;
  final int? assigned, dueToday, overdue;

  static PlacementCallerRow? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    final id = _text(j['employee_id']);
    if (id == null) return null;
    return PlacementCallerRow(
      employeeId: id,
      name: _text(j['name']),
      campusAdminId: _text(j['campus_admin_id']),
      isHead: j['is_head'] == true,
      active: j['active'] == true,
      callsToday: _int(j['calls_today']) ?? 0,
      connectedToday: _int(j['connected_today']) ?? 0,
      convertedToday: _int(j['converted_today']) ?? 0,
      assigned: _int(j['assigned']),
      dueToday: _int(j['due_today']),
      overdue: _int(j['overdue']),
      dailyTarget: _int(j['daily_target']) ?? 30,
      callsLeft: _int(j['calls_left']) ?? 0,
      campusAvailable: j['campus_available'] == true,
      campusReason: _text(j['campus_reason']),
    );
  }

  @override
  List<Object?> get props => [
        employeeId,
        name,
        campusAdminId,
        isHead,
        active,
        callsToday,
        connectedToday,
        convertedToday,
        assigned,
        dueToday,
        overdue,
        dailyTarget,
        callsLeft,
        campusAvailable,
        campusReason,
      ];
}

class PlacementCallers extends Equatable {
  const PlacementCallers({
    this.asOf,
    this.dailyTarget = 30,
    this.callers = const [],
    this.callsSource,
    this.campusSource,
  });

  final String? asOf, callsSource, campusSource;
  final int dailyTarget;
  final List<PlacementCallerRow> callers;

  int get callsToday => callers.fold(0, (sum, c) => sum + c.callsToday);
  int get connectedToday => callers.fold(0, (sum, c) => sum + c.connectedToday);
  int get convertedToday => callers.fold(0, (sum, c) => sum + c.convertedToday);

  static PlacementCallers? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementCallers(
      asOf: _text(j['as_of']),
      dailyTarget: _int(j['daily_target']) ?? 30,
      callers: [
        for (final c in _maps(j['callers']))
          if (PlacementCallerRow.tryParse(c) case final row?) row,
      ],
      callsSource: _text(j['calls_source']),
      campusSource: _text(j['campus_source']),
    );
  }

  @override
  List<Object?> get props =>
      [asOf, dailyTarget, callers, callsSource, campusSource];
}

class PlacementRemindResult extends Equatable {
  const PlacementRemindResult({
    this.sent = false,
    this.employeeId,
    this.name,
    this.overdue,
    this.push,
  });

  final bool sent;
  final String? employeeId, name, push;
  final int? overdue;

  static PlacementRemindResult? tryParse(Object? value) {
    final j = _mapOrNull(value);
    if (j == null) return null;
    return PlacementRemindResult(
      sent: j['sent'] == true,
      employeeId: _text(j['employee_id']),
      name: _text(j['name']),
      overdue: _int(j['overdue']),
      push: _text(j['push']),
    );
  }

  @override
  List<Object?> get props => [sent, employeeId, name, overdue, push];
}

// The follow-up row is already modelled by the Stage 2 `PlacementFollowup`;
// the new routes return the same shape.
PlacementFollowup? _followup(Object? value) {
  if (value is! Map) return null;
  return PlacementFollowup.tryParse(value);
}
