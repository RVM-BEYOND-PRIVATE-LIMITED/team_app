import 'package:core_network/core_network.dart';
import 'package:equatable/equatable.dart';

/// Models for the Team RVM ESS backend (`team_app`, `/api/ess`), shaped by
/// `packages/contracts/openapi.yaml` (v0.2.1). Kept apart from the Scheduler
/// `models.dart` so the two backends never blur.

Map<String, dynamic>? _map(dynamic v) =>
    v is Map ? v.cast<String, dynamic>() : null;
String? _str(dynamic v) => v?.toString();
int? _int(dynamic v) =>
    v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
num? _num(dynamic v) => v is num ? v : (v is String ? num.tryParse(v) : null);

/// '1', '0.5', '1.5' — never '1.0'.
String _daysLabel(num? v) {
  if (v == null) return '—';
  return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];
String _shortDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${_months[d.month - 1]}';
}

bool _bool(dynamic v) => v == true;
DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString());
List<String> _strings(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList(growable: false) : const [];

/// `GET /health`.
class EssHealth extends Equatable {
  const EssHealth({
    required this.ok,
    this.serverTime,
    this.version,
    this.minAppVersion,
    this.latestAppVersion,
    this.db,
  });

  final bool ok;
  final DateTime? serverTime;
  final String? version;
  final String? minAppVersion;
  final String? latestAppVersion;
  final String? db;

  bool get dbReachable => db == 'ok';

  factory EssHealth.fromJson(Map<String, dynamic> j) => EssHealth(
        ok: _bool(j['ok']),
        serverTime: _date(j['server_time']),
        version: _str(j['version']),
        minAppVersion: _str(j['min_app_version']),
        latestAppVersion: _str(j['latest_app_version']),
        db: _str(j['db']),
      );

  @override
  List<Object?> get props => [ok, version, minAppVersion, latestAppVersion, db];
}

class EssOrganizationRef extends Equatable {
  const EssOrganizationRef({required this.id, required this.name});
  final String id;
  final String name;
  factory EssOrganizationRef.fromJson(Map<String, dynamic> j) =>
      EssOrganizationRef(id: _str(j['id']) ?? '', name: _str(j['name']) ?? '');
  @override
  List<Object?> get props => [id, name];
}

class EssManagerRef extends Equatable {
  const EssManagerRef({required this.id, required this.fullName});
  final String id;
  final String fullName;
  factory EssManagerRef.fromJson(Map<String, dynamic> j) => EssManagerRef(
      id: _str(j['id']) ?? '', fullName: _str(j['full_name']) ?? '');
  @override
  List<Object?> get props => [id, fullName];
}

/// `Employee` schema — the caller's HR record.
class EssEmployee extends Equatable {
  const EssEmployee({
    required this.id,
    required this.fullName,
    this.employeeCode,
    this.designation,
    required this.employmentStatus,
    this.branch,
    this.department,
    this.manager,
  });

  final String id;
  final String fullName;
  final String? employeeCode;
  final String? designation;
  final String employmentStatus;
  final EssOrganizationRef? branch;
  final EssOrganizationRef? department;
  final EssManagerRef? manager;

  factory EssEmployee.fromJson(Map<String, dynamic> j) => EssEmployee(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
        designation: _str(j['designation']),
        employmentStatus: _str(j['employment_status']) ?? 'active',
        branch: _map(j['branch']) == null
            ? null
            : EssOrganizationRef.fromJson(_map(j['branch'])!),
        department: _map(j['department']) == null
            ? null
            : EssOrganizationRef.fromJson(_map(j['department'])!),
        manager: _map(j['manager']) == null
            ? null
            : EssManagerRef.fromJson(_map(j['manager'])!),
      );

  @override
  List<Object?> get props =>
      [id, fullName, employeeCode, designation, employmentStatus];
}

/// `Login` schema — which token the request carried.
class EssLogin extends Equatable {
  const EssLogin({required this.kind, this.role, this.userId});
  final String kind;
  final String? role;
  final String? userId;

  bool get isEmployee => kind == 'attendance' || role != null;

  factory EssLogin.fromJson(Map<String, dynamic> j) => EssLogin(
        kind: _str(j['kind']) ?? 'portal',
        role: _str(j['role']),
        userId: _str(j['user_id']),
      );

  @override
  List<Object?> get props => [kind, role, userId];
}

class EssMe extends Equatable {
  const EssMe({required this.employee, required this.login});
  final EssEmployee employee;
  final EssLogin login;
  factory EssMe.fromJson(Map<String, dynamic> j) => EssMe(
        employee: EssEmployee.fromJson(_map(j['employee']) ?? const {}),
        login: EssLogin.fromJson(_map(j['login']) ?? const {}),
      );
  @override
  List<Object?> get props => [employee, login];
}

/// `GET /me/account` — the account surface for the signed-in kind (issue #13).
///
/// A portal sign-in has the Scheduler's own Account & Security. An
/// attendance-only sign-in has no `users` row, so the ESS answers the small
/// part it owns: the identifiers (read-only, HR-managed) and the password.
class EssAccount extends Equatable {
  const EssAccount({
    required this.loginKind,
    this.role,
    this.username,
    this.email,
    this.emailVerified = false,
    this.phoneNumber,
    this.twoFactorEnabled = false,
    required this.canChangeEmail,
    required this.canChangePhone,
    required this.canChangePassword,
    required this.canUseTwoFactor,
    this.note,
  });

  /// `portal` or `attendance`.
  final String loginKind;
  final String? role;
  final String? username;
  final String? email;
  final bool emailVerified;
  final String? phoneNumber;
  final bool twoFactorEnabled;
  final bool canChangeEmail;
  final bool canChangePhone;
  final bool canChangePassword;
  final bool canUseTwoFactor;

  /// The sentence HR's policy puts on the screen (e.g. "Ask HR to change your
  /// email or phone number."), null for a portal login.
  final String? note;

  bool get isAttendance => loginKind == 'attendance';

  factory EssAccount.fromJson(Map<String, dynamic> j) => EssAccount(
        loginKind: _str(j['login_kind']) ?? 'portal',
        role: _str(j['role']),
        username: _str(j['username']),
        email: _str(j['email']),
        emailVerified: _bool(j['email_verified']),
        phoneNumber: _str(j['phone_number']),
        twoFactorEnabled: _bool(j['two_factor_enabled']),
        canChangeEmail: _bool(j['can_change_email']),
        canChangePhone: _bool(j['can_change_phone']),
        canChangePassword: _bool(j['can_change_password']),
        canUseTwoFactor: _bool(j['can_use_two_factor']),
        note: _str(j['note']),
      );

  @override
  List<Object?> get props => [
        loginKind,
        role,
        username,
        email,
        emailVerified,
        phoneNumber,
        canChangeEmail,
        canChangePhone,
        canChangePassword
      ];
}

/// `Capabilities` schema — what the app may show this person.
class EssCapabilities extends Equatable {
  const EssCapabilities({
    required this.tabs,
    required this.sectionTime,
    required this.sectionHelpdesk,
    required this.sectionDocuments,
    required this.sectionProfile,
    required this.sectionWork,
    required this.hasReports,
    required this.directReports,
    required this.approvalsOwnReports,
    required this.approvalsAnyRequest,
    required this.approvalRequestTypes,
    required this.hrScope,
    required this.wallPost,
    required this.wallAnnounce,
    required this.wallModerate,
    required this.pushEnabled,
    required this.integrityRequired,
    this.feedbackSend = false,
    this.feedbackReview = false,
    this.requestTypes = const [],
  });

  final List<String> tabs;
  final bool sectionTime;
  final bool sectionHelpdesk;
  final bool sectionDocuments;
  final bool sectionProfile;
  final bool sectionWork;
  final bool hasReports;
  final int directReports;
  final bool approvalsOwnReports;
  final bool approvalsAnyRequest;
  final List<String> approvalRequestTypes;
  final List<String> hrScope;
  final bool wallPost;
  final bool wallAnnounce;
  final bool wallModerate;
  final bool pushEnabled;
  final bool integrityRequired;

  /// In-app feedback (#151): every staff login may send; only the exact
  /// super_admin role may review.
  final bool feedbackSend;
  final bool feedbackReview;

  /// `requests.types` from `GET /me/capabilities`: the request types the
  /// server offers this person, each with its own `offered` flag. WFH is
  /// `offered` only for the employees HR enabled in `hr_ess_wfh_allowances`
  /// (KP, 22 Oct), so the app can hide the WFH entry for everyone else.
  final List<LeaveBalanceType> requestTypes;

  /// True when the server offers work from home to this person. The Scheduler
  /// enables it per employee (HR's allowance), so this is the one answer that
  /// decides whether the WFH entry is shown at all.
  bool get wfhOffered =>
      requestTypes.any((type) => type.type == 'wfh' && type.offered);

  bool get canSeeHrTools => hrScope.isNotEmpty || approvalsAnyRequest;

  factory EssCapabilities.fromJson(Map<String, dynamic> j) {
    final sections = _map(j['sections']) ?? const {};
    final team = _map(j['team']) ?? const {};
    final approvals = _map(j['approvals']) ?? const {};
    final wall = _map(j['wall']) ?? const {};
    final push = _map(j['push']) ?? const {};
    final integrity = _map(j['integrity']) ?? const {};
    final feedback = _map(j['feedback']) ?? const {};
    final requests = _map(j['requests']) ?? const {};
    return EssCapabilities(
      tabs: _strings(j['tabs']),
      sectionTime: _bool(sections['time']),
      sectionHelpdesk: _bool(sections['helpdesk']),
      sectionDocuments: _bool(sections['documents']),
      sectionProfile: _bool(sections['profile']),
      sectionWork: _bool(sections['work']),
      hasReports: _bool(team['has_reports']),
      directReports: _int(team['direct_reports']) ?? 0,
      approvalsOwnReports: _bool(approvals['own_reports']),
      approvalsAnyRequest: _bool(approvals['any_request']),
      approvalRequestTypes: _strings(approvals['request_types']),
      hrScope: _strings(approvals['hr_scope']),
      wallPost: _bool(wall['post']),
      wallAnnounce: _bool(wall['announce']),
      wallModerate: _bool(wall['moderate']),
      pushEnabled: _bool(push['enabled']),
      integrityRequired: _bool(integrity['required']),
      feedbackSend: _bool(feedback['send']),
      feedbackReview: _bool(feedback['review']),
      requestTypes: _maps(requests['types'])
          .map(LeaveBalanceType.fromJson)
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [
        tabs,
        sectionTime,
        sectionWork,
        directReports,
        hrScope,
        wallPost,
        feedbackSend,
        feedbackReview,
        requestTypes,
      ];
}

/// `PersonalDetails` schema (E9).
class PersonalDetails extends Equatable {
  const PersonalDetails({
    this.dateOfBirth,
    this.bloodGroup,
    this.addressLine1,
    this.addressLine2,
    this.city,
    this.state,
    this.pincode,
    this.emergencyName,
    this.emergencyRelation,
    this.emergencyPhone,
    this.updatedAt,
    this.updatedByName,
  });

  final String? dateOfBirth;
  final String? bloodGroup;
  final String? addressLine1;
  final String? addressLine2;
  final String? city;
  final String? state;
  final String? pincode;
  final String? emergencyName;
  final String? emergencyRelation;
  final String? emergencyPhone;
  final DateTime? updatedAt;
  final String? updatedByName;

  factory PersonalDetails.fromJson(Map<String, dynamic> j) => PersonalDetails(
        dateOfBirth: _str(j['date_of_birth']),
        bloodGroup: _str(j['blood_group']),
        addressLine1: _str(j['address_line1']),
        addressLine2: _str(j['address_line2']),
        city: _str(j['city']),
        state: _str(j['state']),
        pincode: _str(j['pincode']),
        emergencyName: _str(j['emergency_name']),
        emergencyRelation: _str(j['emergency_relation']),
        emergencyPhone: _str(j['emergency_phone']),
        updatedAt: _date(j['updated_at']),
        updatedByName: _str(j['updated_by_name']),
      );

  String? get addressOneLine {
    final parts = [addressLine1, addressLine2, city, state, pincode]
        .where((p) => p != null && p.trim().isNotEmpty)
        .toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  @override
  List<Object?> get props => [
        dateOfBirth,
        bloodGroup,
        addressLine1,
        addressLine2,
        city,
        state,
        pincode,
        emergencyName,
        emergencyRelation,
        emergencyPhone,
        updatedAt,
      ];
}

class SocialProfile extends Equatable {
  const SocialProfile({
    this.about,
    this.likes,
    this.dislikes,
    this.anniversaryDate,
    this.bloodGroup,
  });

  final String? about;
  final String? likes;
  final String? dislikes;
  final String? anniversaryDate;
  final String? bloodGroup;

  factory SocialProfile.fromJson(Map<String, dynamic> j) => SocialProfile(
        about: _str(j['about']),
        likes: _str(j['likes']),
        dislikes: _str(j['dislikes']),
        anniversaryDate: _str(j['anniversary_date']),
        bloodGroup: _str(j['blood_group']),
      );

  @override
  List<Object?> get props =>
      [about, likes, dislikes, anniversaryDate, bloodGroup];
}

class WorkExperience extends Equatable {
  const WorkExperience({
    required this.id,
    required this.company,
    required this.roleTitle,
    required this.fromDate,
    this.toDate,
    this.isCurrent = false,
    this.location,
    this.description,
    this.isVisible = true,
  });

  final String id;
  final String company;
  final String roleTitle;
  final String fromDate;
  final String? toDate;
  final bool isCurrent;
  final String? location;
  final String? description;
  final bool isVisible;

  factory WorkExperience.fromJson(Map<String, dynamic> j) => WorkExperience(
        id: _str(j['id']) ?? '',
        company: _str(j['company']) ?? '',
        roleTitle: _str(j['role_title']) ?? '',
        fromDate: _str(j['from_date']) ?? '',
        toDate: _str(j['to_date']),
        isCurrent: _bool(j['is_current']),
        location: _str(j['location']),
        description: _str(j['description']),
        isVisible: j['is_visible'] != false,
      );

  Map<String, dynamic> toJson() => {
        'company': company,
        'role_title': roleTitle,
        'from_date': fromDate,
        'to_date': isCurrent ? null : toDate,
        'is_current': isCurrent,
        'location': location,
        'description': description,
        'is_visible': isVisible,
      };

  @override
  List<Object?> get props => [
        id,
        company,
        roleTitle,
        fromDate,
        toDate,
        isCurrent,
        location,
        description,
        isVisible
      ];
}

/// `EmployeeCard` — who a row is about.
class EmployeeCard extends Equatable {
  const EmployeeCard(
      {required this.id, required this.fullName, this.employeeCode});
  final String id;
  final String fullName;
  final String? employeeCode;
  factory EmployeeCard.fromJson(Map<String, dynamic> j) => EmployeeCard(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
      );
  @override
  List<Object?> get props => [id, fullName, employeeCode];
}

class BranchRef extends Equatable {
  const BranchRef({required this.id, required this.name});
  final String id;
  final String name;
  factory BranchRef.fromJson(Map<String, dynamic> j) =>
      BranchRef(id: _str(j['id']) ?? '', name: _str(j['name']) ?? '');
  @override
  List<Object?> get props => [id, name];
}

/// `DataRequest` (owner) / `HrDataRequest` (HR) — one shape, optional extras.
class EssDataRequest extends Equatable {
  const EssDataRequest({
    required this.id,
    required this.kind,
    required this.details,
    required this.status,
    this.createdAt,
    this.resolvedAt,
    this.resolutionNote,
    this.resolvedByName,
    this.employee,
  });

  final String id;
  final String kind; // correct | delete
  final String details;
  final String status; // open | done | rejected
  final DateTime? createdAt;
  final DateTime? resolvedAt;
  final String? resolutionNote;
  final String? resolvedByName;
  final EmployeeCard? employee;

  bool get isOpen => status == 'open';

  String get kindLabel =>
      kind == 'delete' ? 'Delete my data' : 'Correct my data';

  factory EssDataRequest.fromJson(Map<String, dynamic> j) => EssDataRequest(
        id: _str(j['id']) ?? '',
        kind: _str(j['kind']) ?? 'correct',
        details: _str(j['details']) ?? '',
        status: _str(j['status']) ?? 'open',
        createdAt: _date(j['created_at']),
        resolvedAt: _date(j['resolved_at']),
        resolutionNote: _str(j['resolution_note']),
        resolvedByName: _str(j['resolved_by_name']),
        employee: _map(j['employee']) == null
            ? null
            : EmployeeCard.fromJson(_map(j['employee'])!),
      );

  @override
  List<Object?> get props => [id, kind, status, createdAt, resolutionNote];
}

/// `SignInResolution` — one-field sign-in resolver answer (A5).
class SignInResolution extends Equatable {
  const SignInResolution(
      {required this.kind,
      this.loginWith,
      this.locationNames = const [],
      this.methods = const []});
  final String kind; // portal | attendance | unknown
  final String? loginWith; // as_typed | username_or_phone
  final List<String> locationNames;
  final List<String> methods; // code | password

  factory SignInResolution.fromJson(Map<String, dynamic> j) => SignInResolution(
        kind: _str(j['kind']) ?? 'unknown',
        loginWith: _str(j['login_with']),
        locationNames: _strings(j['location_names']),
        methods: _strings(j['methods']),
      );

  @override
  List<Object?> get props => [kind, loginWith, locationNames, methods];
}

/// `StoredDay` (B1) — the Scheduler's row for one day.
class StoredDay extends Equatable {
  const StoredDay({
    required this.status,
    this.leaveType,
    this.source,
    this.firstIn,
    this.lastOut,
    this.workedMinutes,
    this.lateMinutes,
    this.earlyExitMinutes,
    this.lateCount,
    required this.lateHalfDay,
    required this.lateExcused,
    this.shiftStart,
    this.shiftEnd,
  });

  final String status;
  final String? leaveType;
  final String? source;
  final DateTime? firstIn;
  final DateTime? lastOut;
  final int? workedMinutes;
  final int? lateMinutes;
  final int? earlyExitMinutes;
  final int? lateCount;
  final bool lateHalfDay;
  final bool lateExcused;
  final String? shiftStart;
  final String? shiftEnd;

  factory StoredDay.fromJson(Map<String, dynamic> j) => StoredDay(
        status: _str(j['status']) ?? 'unknown',
        leaveType: _str(j['leave_type']),
        source: _str(j['source']),
        firstIn: _date(j['first_in']),
        lastOut: _date(j['last_out']),
        workedMinutes: _int(j['worked_minutes']),
        lateMinutes: _int(j['late_minutes']),
        earlyExitMinutes: _int(j['early_exit_minutes']),
        lateCount: _int(j['late_count']),
        lateHalfDay: _bool(j['late_half_day']),
        lateExcused: _bool(j['late_excused']),
        shiftStart: _str(j['shift_start']),
        shiftEnd: _str(j['shift_end']),
      );

  @override
  List<Object?> get props =>
      [status, firstIn, lastOut, workedMinutes, lateMinutes];
}

class DayRemark extends Equatable {
  const DayRemark({required this.remarks, this.updatedAt});
  final String remarks;
  final DateTime? updatedAt;
  factory DayRemark.fromJson(Map<String, dynamic> j) => DayRemark(
      remarks: _str(j['remarks']) ?? '', updatedAt: _date(j['updated_at']));
  @override
  List<Object?> get props => [remarks, updatedAt];
}

class MyRemark extends Equatable {
  const MyRemark({required this.day, required this.remarks, this.updatedAt});
  final String day;
  final String remarks;
  final DateTime? updatedAt;
  factory MyRemark.fromJson(Map<String, dynamic> j) => MyRemark(
        day: _str(j['day']) ?? '',
        remarks: _str(j['remarks']) ?? '',
        updatedAt: _date(j['updated_at']),
      );
  @override
  List<Object?> get props => [day, remarks, updatedAt];
}

/// `AttendanceDay` (B1).
class AttendanceDay extends Equatable {
  const AttendanceDay({
    required this.serverNow,
    required this.date,
    this.day,
    this.note,
    this.hrRemark,
    this.myRemarks = const [],
  });

  final DateTime? serverNow;
  final String date;
  final StoredDay? day;
  final String? note;
  final DayRemark? hrRemark;
  final List<MyRemark> myRemarks;

  factory AttendanceDay.fromJson(Map<String, dynamic> j) => AttendanceDay(
        serverNow: _date(j['server_now']),
        date: _str(j['date']) ?? '',
        day:
            _map(j['day']) == null ? null : StoredDay.fromJson(_map(j['day'])!),
        note: _str(j['note']),
        hrRemark: _map(j['hr_remark']) == null
            ? null
            : DayRemark.fromJson(_map(j['hr_remark'])!),
        myRemarks: j['my_remarks'] is List
            ? (j['my_remarks'] as List)
                .whereType<Map>()
                .map((e) => MyRemark.fromJson(e.cast<String, dynamic>()))
                .toList(growable: false)
            : const [],
      );

  @override
  List<Object?> get props => [date, day, note, hrRemark, myRemarks];
}

/// `MockLocationReport` (B14).
class MockLocationReport extends Equatable {
  const MockLocationReport({
    required this.id,
    this.reportedAt,
    this.kind,
    this.latitude,
    this.longitude,
    this.accuracyM,
    this.provider,
    this.appVersion,
    this.installId,
    this.employee,
    this.branch,
  });

  final String id;
  final DateTime? reportedAt;
  final String? kind;
  final double? latitude;
  final double? longitude;
  final double? accuracyM;
  final String? provider;
  final String? appVersion;
  final String? installId;
  final EmployeeCard? employee;
  final BranchRef? branch;

  factory MockLocationReport.fromJson(Map<String, dynamic> j) =>
      MockLocationReport(
        id: _str(j['id']) ?? '',
        reportedAt: _date(j['reported_at']),
        kind: _str(j['kind']),
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        accuracyM: (j['accuracy_m'] as num?)?.toDouble(),
        provider: _str(j['provider']),
        appVersion: _str(j['app_version']),
        installId: _str(j['install_id']),
        employee: _map(j['employee']) == null
            ? null
            : EmployeeCard.fromJson(_map(j['employee'])!),
        branch: _map(j['branch']) == null
            ? null
            : BranchRef.fromJson(_map(j['branch'])!),
      );

  @override
  List<Object?> get props => [id, reportedAt, kind, latitude, longitude];
}

/// `RegisteredPhone` (B8).
class RegisteredPhone extends Equatable {
  const RegisteredPhone({
    required this.id,
    required this.status,
    this.boundAt,
    this.lastSeenAt,
    this.revokedAt,
    this.revokedByName,
    this.revokeReason,
    this.employee,
    this.branch,
  });

  final String id;
  final String status; // active | revoked
  final DateTime? boundAt;
  final DateTime? lastSeenAt;
  final DateTime? revokedAt;
  final String? revokedByName;
  final String? revokeReason;
  final EmployeeCard? employee;
  final BranchRef? branch;

  bool get isActive => status == 'active';

  factory RegisteredPhone.fromJson(Map<String, dynamic> j) => RegisteredPhone(
        id: _str(j['id']) ?? '',
        status: _str(j['status']) ?? 'active',
        boundAt: _date(j['bound_at']),
        lastSeenAt: _date(j['last_seen_at']),
        revokedAt: _date(j['revoked_at']),
        revokedByName: _str(j['revoked_by_name']),
        revokeReason: _str(j['revoke_reason']),
        employee: _map(j['employee']) == null
            ? null
            : EmployeeCard.fromJson(_map(j['employee'])!),
        branch: _map(j['branch']) == null
            ? null
            : BranchRef.fromJson(_map(j['branch'])!),
      );

  @override
  List<Object?> get props => [id, status, boundAt, lastSeenAt, revokeReason];
}

/// `SessionSummary` — one kept sign-in (A3).
class TeamSession extends Equatable {
  const TeamSession({
    required this.id,
    this.deviceLabel,
    this.createdAt,
    this.lastUsedAt,
    this.expiresAt,
    required this.current,
  });

  final String id;
  final String? deviceLabel;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;
  final bool current;

  factory TeamSession.fromJson(Map<String, dynamic> j) => TeamSession(
        id: _str(j['id']) ?? '',
        deviceLabel: _str(j['device_label']),
        createdAt: _date(j['created_at']),
        lastUsedAt: _date(j['last_used_at']),
        expiresAt: _date(j['expires_at']),
        current: _bool(j['current']),
      );

  @override
  List<Object?> get props =>
      [id, deviceLabel, createdAt, lastUsedAt, expiresAt, current];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 1E — Me & My Team (routes meProfile.js, meOrg.js, team.js; policy/me.js)
// ═══════════════════════════════════════════════════════════════════════════

List<Map<String, dynamic>> _maps(dynamic v) => v is List
    ? v
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList(growable: false)
    : const [];

/// A colleague card shared by the org, directory and team views (E2/E6/E8).
class OrgCard extends Equatable {
  const OrgCard({
    required this.id,
    required this.fullName,
    this.employeeCode,
    this.designation,
    this.department,
    this.branch,
    this.email,
    this.phone,
    this.employmentStatus,
    required this.noticePeriod,
    this.photoUrl,
    this.photoUpdatedAt,
  });

  final String id;
  final String fullName;
  final String? employeeCode;
  final String? designation;
  final BranchRef? department;
  final BranchRef? branch;
  final String? email;
  final String? phone;
  final String? employmentStatus;
  final bool noticePeriod;
  final String? photoUrl;
  final String? photoUpdatedAt;

  factory OrgCard.fromJson(Map<String, dynamic> j) => OrgCard(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
        designation: _str(j['designation']),
        department: _map(j['department']) == null
            ? null
            : BranchRef.fromJson(_map(j['department'])!),
        branch: _map(j['branch']) == null
            ? null
            : BranchRef.fromJson(_map(j['branch'])!),
        email: _str(j['email']),
        phone: _str(j['phone']),
        employmentStatus: _str(j['employment_status']),
        noticePeriod: _bool(j['notice_period']),
        photoUrl: _str(j['photo_url']),
        photoUpdatedAt: _str(j['photo_updated_at']),
      );

  /// Cache key for the avatar bytes: the person and the stored photo's stamp, never the
  /// short-lived URL (issue #139, R2).
  String get photoCacheKey => '$id|${photoUpdatedAt ?? ''}';

  @override
  List<Object?> get props => [
        id,
        fullName,
        designation,
        department,
        branch,
        email,
        phone,
        noticePeriod,
        photoUrl,
        photoUpdatedAt,
      ];
}

class ColleagueProfile extends Equatable {
  const ColleagueProfile({
    required this.person,
    this.dateOfJoining,
    this.dateOfBirth,
    this.photoUrl,
    this.badges = const [],
    this.workExperience = const [],
    this.about,
    this.likes,
    this.dislikes,
    this.anniversaryDate,
    this.bloodGroup,
  });

  final OrgCard person;
  final String? dateOfJoining;
  final String? dateOfBirth;
  final String? photoUrl;
  final List<EarnedBadge> badges;
  final List<WorkExperience> workExperience;
  final String? about;
  final String? likes;
  final String? dislikes;
  final String? anniversaryDate;
  final String? bloodGroup;

  factory ColleagueProfile.fromJson(Map<String, dynamic> j) {
    final employee = _map(j['employee']) ?? const {};
    return ColleagueProfile(
      person: OrgCard.fromJson(employee),
      dateOfJoining: _str(employee['date_of_joining']),
      dateOfBirth: _str(employee['date_of_birth']),
      photoUrl: _str(employee['photo_url']),
      badges: _maps(j['earned_badges'])
          .map(EarnedBadge.fromJson)
          .toList(growable: false),
      workExperience: _maps(j['work_experience'])
          .map(WorkExperience.fromJson)
          .toList(growable: false),
      about: _str(j['about']),
      likes: _str(j['likes']),
      dislikes: _str(j['dislikes']),
      anniversaryDate: _str(j['anniversary_date']),
      bloodGroup: _str(j['blood_group']),
    );
  }

  int get badgeCount => badges.fold(0, (sum, badge) => sum + badge.count);

  @override
  List<Object?> get props => [
        person,
        dateOfJoining,
        dateOfBirth,
        photoUrl,
        badges,
        workExperience,
        about,
        likes,
        dislikes,
        anniversaryDate,
        bloodGroup
      ];
}

class OrgNode extends Equatable {
  const OrgNode({
    required this.card,
    required this.isMe,
    this.children = const [],
  });

  final OrgCard card;
  final bool isMe;
  final List<OrgNode> children;

  factory OrgNode.fromJson(Map<String, dynamic> j) => OrgNode(
        card: OrgCard.fromJson(j),
        isMe: _bool(j['is_me']),
        children:
            _maps(j['children']).map(OrgNode.fromJson).toList(growable: false),
      );

  @override
  List<Object?> get props => [card, isMe, children];
}

/// `GET /me/org`.
class OrgView extends Equatable {
  const OrgView({
    required this.managerChain,
    required this.reportsToCeoNotRecorded,
    required this.peers,
    required this.directReportCount,
    required this.directReports,
    this.department,
    required this.departmentPeople,
    this.tree = const [],
  });

  final List<OrgCard> managerChain;
  final bool reportsToCeoNotRecorded;
  final List<OrgCard> peers;
  final int directReportCount;
  final List<OrgCard> directReports;
  final BranchRef? department;
  final List<OrgCard> departmentPeople;
  final List<OrgNode> tree;

  factory OrgView.fromJson(Map<String, dynamic> j) {
    final dept = _map(j['department']);
    final reports = _map(j['direct_reports']) ?? const {};
    return OrgView(
      managerChain: _maps(j['manager_chain'])
          .map(OrgCard.fromJson)
          .toList(growable: false),
      reportsToCeoNotRecorded: _bool(j['reports_to_ceo_not_recorded']),
      peers: _maps(j['peers']).map(OrgCard.fromJson).toList(growable: false),
      directReportCount: _int(reports['count']) ?? 0,
      directReports: _maps(reports['people'])
          .map(OrgCard.fromJson)
          .toList(growable: false),
      department: dept == null ? null : BranchRef.fromJson(dept),
      departmentPeople: dept == null
          ? const []
          : _maps(dept['people']).map(OrgCard.fromJson).toList(growable: false),
      tree: _maps(j['tree']).map(OrgNode.fromJson).toList(growable: false),
    );
  }

  @override
  List<Object?> get props =>
      [managerChain, peers, directReportCount, department, tree];
}

/// `GET /directory`.
class DirectoryPage extends Equatable {
  const DirectoryPage({required this.people, required this.truncated});
  final List<OrgCard> people;
  final bool truncated;
  factory DirectoryPage.fromJson(Map<String, dynamic> j) => DirectoryPage(
        people:
            _maps(j['people']).map(OrgCard.fromJson).toList(growable: false),
        truncated: _bool(j['truncated']),
      );
  @override
  List<Object?> get props => [people, truncated];
}

/// One row of `GET /team/today`: an [OrgCard] plus the day's state (E6/H4).
class TeamPerson extends Equatable {
  const TeamPerson(
      {required this.card,
      required this.state,
      required this.late,
      this.lateMinutes,
      this.firstIn,
      this.lastOut});
  final OrgCard card;
  final String state; // in | done | not_in | on_leave | week_off | holiday
  final bool late;
  final int? lateMinutes;
  final DateTime? firstIn;
  final DateTime? lastOut;

  factory TeamPerson.fromJson(Map<String, dynamic> j) => TeamPerson(
        card: OrgCard.fromJson(j),
        state: _str(j['state']) ?? 'not_in',
        late: _bool(j['late']),
        lateMinutes: _int(j['late_minutes']),
        firstIn: _date(j['first_in']),
        lastOut: _date(j['last_out']),
      );

  @override
  List<Object?> get props => [card, state, late, lateMinutes];
}

/// `GET /team/today`.
class TeamTodayView extends Equatable {
  const TeamTodayView({
    this.scope,
    required this.date,
    required this.filter,
    required this.all,
    required this.notIn,
    required this.late,
    required this.onLeave,
    required this.people,
  });

  final String? scope; // reports | branch | null
  final String date;
  final String filter;
  final int all;
  final int notIn;
  final int late;
  final int onLeave;
  final List<TeamPerson> people;

  bool get hasRoster => scope != null;

  factory TeamTodayView.fromJson(Map<String, dynamic> j) {
    final c = _map(j['counts']) ?? const {};
    return TeamTodayView(
      scope: _str(j['scope']),
      date: _str(j['date']) ?? '',
      filter: _str(j['filter']) ?? 'all',
      all: _int(c['all']) ?? 0,
      notIn: _int(c['not_in']) ?? 0,
      late: _int(c['late']) ?? 0,
      onLeave: _int(c['on_leave']) ?? 0,
      people:
          _maps(j['people']).map(TeamPerson.fromJson).toList(growable: false),
    );
  }

  @override
  List<Object?> get props =>
      [scope, date, filter, all, notIn, late, onLeave, people];
}

class OffWeekPerson extends Equatable {
  const OffWeekPerson({required this.card, required this.days});
  final OrgCard card;
  final List<String> days;
  factory OffWeekPerson.fromJson(Map<String, dynamic> j) =>
      OffWeekPerson(card: OrgCard.fromJson(j), days: _strings(j['days']));
  @override
  List<Object?> get props => [card, days];
}

/// `GET /team/off-this-week`.
class TeamOffWeek extends Equatable {
  const TeamOffWeek(
      {required this.from, required this.to, this.scope, required this.people});
  final String from;
  final String to;
  final String? scope; // reports | peers | null
  final List<OffWeekPerson> people;

  factory TeamOffWeek.fromJson(Map<String, dynamic> j) {
    final week = _map(j['week']) ?? const {};
    return TeamOffWeek(
      from: _str(week['from']) ?? '',
      to: _str(week['to']) ?? '',
      scope: _str(j['scope']),
      people: _maps(j['people'])
          .map(OffWeekPerson.fromJson)
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [from, to, scope, people];
}

/// `GET /me/profile` — the HR record's Summary/Job plus Personal and the Timeline (E1/E12).
class MyProfileEmployee extends Equatable {
  const MyProfileEmployee({
    required this.id,
    required this.fullName,
    this.employeeCode,
    this.designation,
    this.department,
    this.branch,
    this.manager,
    this.dateOfJoining,
    this.employmentStatus,
    required this.noticePeriod,
    this.email,
    this.phone,
    this.photoUrl,
  });

  final String id;
  final String fullName;
  final String? employeeCode;
  final String? designation;
  final BranchRef? department;
  final BranchRef? branch;
  final EssManagerRef? manager;
  final String? dateOfJoining;
  final String? employmentStatus;
  final bool noticePeriod;
  final String? email;
  final String? phone;
  final String? photoUrl;

  factory MyProfileEmployee.fromJson(Map<String, dynamic> j) =>
      MyProfileEmployee(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
        designation: _str(j['designation']),
        department: _map(j['department']) == null
            ? null
            : BranchRef.fromJson(_map(j['department'])!),
        branch: _map(j['branch']) == null
            ? null
            : BranchRef.fromJson(_map(j['branch'])!),
        manager: _map(j['manager']) == null
            ? null
            : EssManagerRef.fromJson(_map(j['manager'])!),
        dateOfJoining: _str(j['date_of_joining']),
        employmentStatus: _str(j['employment_status']),
        noticePeriod: _bool(j['notice_period']),
        email: _str(j['email']),
        phone: _str(j['phone']),
        photoUrl: _str(j['photo_url']),
      );

  @override
  List<Object?> get props => [
        id,
        fullName,
        designation,
        department,
        branch,
        dateOfJoining,
        noticePeriod,
        photoUrl
      ];
}

class TimelineEvent extends Equatable {
  const TimelineEvent(
      {required this.id, required this.title, this.kind, this.at, this.detail});
  final String id;

  /// The stable backend kind (`PROMOTED`, `REPORTING_LINE_CHANGED`, …).
  /// Clients filter on this, never on the English [title] (issue #15).
  final String? kind;
  final String title;
  final DateTime? at;

  /// The safe extra line the backend adds, e.g. "From Sandeep Sharma to
  /// Akshit Makhija" or "Now Technical Product Manager" (issue 24).
  final String? detail;

  factory TimelineEvent.fromJson(Map<String, dynamic> j) => TimelineEvent(
        id: _str(j['id']) ?? '',
        kind: _str(j['kind']),
        title: _str(j['title']) ?? '',
        at: _date(j['at']),
        detail: _str(j['detail']),
      );

  @override
  List<Object?> get props => [id, kind, title, at, detail];
}

class MyProfile extends Equatable {
  const MyProfile(
      {required this.employee, required this.personal, required this.timeline});
  final MyProfileEmployee employee;
  final PersonalDetails personal;
  final List<TimelineEvent> timeline;
  factory MyProfile.fromJson(Map<String, dynamic> j) => MyProfile(
        employee: MyProfileEmployee.fromJson(_map(j['employee']) ?? const {}),
        personal: PersonalDetails.fromJson(_map(j['personal']) ?? const {}),
        timeline: _maps(j['timeline'])
            .map(TimelineEvent.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props => [employee, personal, timeline];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 1C — requests, leave and approvals (policy/requests.js, approvals.js)
// ═══════════════════════════════════════════════════════════════════════════

class RequestEmployee extends Equatable {
  const RequestEmployee(
      {required this.id, required this.fullName, this.employeeCode});
  final String id;
  final String fullName;
  final String? employeeCode;
  factory RequestEmployee.fromJson(Map<String, dynamic> j) => RequestEmployee(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
      );
  @override
  List<Object?> get props => [id, fullName, employeeCode];
}

class LateMark extends Equatable {
  const LateMark(
      {this.lateMinutes,
      this.lateCount,
      required this.lateHalfDay,
      required this.lateExcused});
  final int? lateMinutes;
  final int? lateCount;
  final bool lateHalfDay;
  final bool lateExcused;
  factory LateMark.fromJson(Map<String, dynamic> j) => LateMark(
        lateMinutes: _int(j['late_minutes']),
        lateCount: _int(j['late_count']),
        lateHalfDay: _bool(j['late_half_day']),
        lateExcused: _bool(j['late_excused']),
      );
  @override
  List<Object?> get props => [lateMinutes, lateCount, lateHalfDay, lateExcused];
}

/// The context an approvals row carries (D1): how many of this kind this month, the day's late
/// mark, and who else is off that day.
class ApprovalContext extends Equatable {
  const ApprovalContext(
      {this.typeThisMonth = 0,
      this.monthLimit,
      this.late,
      this.othersOffCount = 0,
      this.othersOffNames = const []});
  final int typeThisMonth;
  final int? monthLimit;
  final LateMark? late;
  final int othersOffCount;
  final List<String> othersOffNames;
  factory ApprovalContext.fromJson(Map<String, dynamic> j) {
    final off = _map(j['others_off']) ?? const {};
    return ApprovalContext(
      typeThisMonth: _int(j['type_this_month']) ?? 0,
      monthLimit: _int(j['month_limit']),
      late:
          _map(j['late']) == null ? null : LateMark.fromJson(_map(j['late'])!),
      othersOffCount: _int(off['count']) ?? 0,
      othersOffNames: _strings(off['names']),
    );
  }
  @override
  List<Object?> get props =>
      [typeThisMonth, monthLimit, late, othersOffCount, othersOffNames];
}

/// Why a leave's usual approver was replaced (`routing_note`, #43), in staff
/// words, or null.
String? leaveRoutingNoteText(String? note) => switch (note) {
      'on_leave' => 'Your usual approver is on leave, so a backup decides.',
      'not_active' =>
        'Your usual approver is no longer active, so a backup decides.',
      'same_person' => 'Nobody approves their own leave, so a backup decides.',
      'no_approver' => 'No approver is set yet, so a backup decides.',
      'switch_over_hr_close' =>
        'Moved to HR when the new leave policy started.',
      _ => null,
    };

/// Request types RVM switched off on 12 Nov 2026 (team_app #44): the new
/// attendance policy has no grace period, so a late mark can no longer be
/// excused. They are no longer offered; a pending one may only be rejected or
/// withdrawn. The server refuses new ones with `REQUEST_TYPE_SWITCHED_OFF`.
const switchedOffRequestTypes = {'excuse_late', 'short_leave'};

/// The server's code for a switched-off type, and what staff are told.
const requestTypeSwitchedOffCode = 'REQUEST_TYPE_SWITCHED_OFF';
const requestTypeSwitchedOffMessage =
    'Excuse-late and short leave requests are switched off.';

/// One request (attendance or leave) as the app reads it (C1–C4, D1).
class EssRequest extends Equatable {
  const EssRequest({
    required this.id,
    required this.family,
    required this.type,
    required this.status,
    required this.day,
    this.endDay,
    this.portion = 'full',
    this.dayCount = 1,
    this.workingDays = const [],
    this.requiresFinalApproval = false,
    this.stage = 'manager',
    this.adminManagerEmployeeId,
    this.adminManagerName,
    this.isTeaching = false,
    this.substituteFacultyId,
    this.substituteFacultyName,
    this.classTiming,
    this.managerApprovedByName,
    this.managerApprovedAt,
    this.managerRemark,
    required this.reason,
    this.createdAt,
    this.decidedAt,
    this.decidedByName,
    this.decisionNote,
    this.cancelledAt,
    this.cancelledByName,
    this.cancelReason,
    this.place,
    this.fixIn,
    this.fixOut,
    this.employee,
    this.context,
    this.source = 'ess',
    this.secondApprovalNeeded = false,
    this.approverIsHrPool = false,
    this.finalApproverName,
    this.finalApproverIsHrPool = false,
    this.routingNote,
    this.waitingOn,
    this.waitingDays,
    this.filedVia,
    this.lateNotice = false,
    this.enteredByName,
    this.clUnits,
    this.lwpUnits,
  });

  final String id;
  final String family; // attendance | leave
  final String type; // on_duty | fix_a_day | excuse_late | cl | lwp
  final String status; // pending | approved | rejected | withdrawn | cancelled
  final String day;

  /// Leave only: the last day, and the half-day choice. Equal/single for attendance.
  final String? endDay;
  final String portion; // full | first_half | second_half
  final num dayCount;
  final List<String> workingDays;

  /// Leave takes a branch Admin Manager round, then a Super Admin final round.
  final bool requiresFinalApproval;
  final String stage; // manager | final
  final String? adminManagerEmployeeId;
  final String? adminManagerName;
  final bool isTeaching;
  final String? substituteFacultyId;
  final String? substituteFacultyName;
  final String? classTiming;
  final String? managerApprovedByName;
  final DateTime? managerApprovedAt;
  final String? managerRemark;
  final String reason;
  final DateTime? createdAt;
  final DateTime? decidedAt;
  final String? decidedByName;
  final String? decisionNote;
  final DateTime? cancelledAt;
  final String? cancelledByName;
  final String? cancelReason;
  final String? place;
  final String? fixIn;
  final String? fixOut;
  final RequestEmployee? employee;
  final ApprovalContext? context;

  /// Where the row lives: `ess` (attendance requests, work from home) or
  /// `scheduler` (casual leave and leave without pay, team_app #43). It decides
  /// which backend withdraws or decides it.
  final String source;

  /// Scheduler leave (#43): a 2nd approver is needed because the leave is
  /// longer than the person's threshold; the last required approval is final.
  final bool secondApprovalNeeded;

  /// The 1st approver is "any HR approver" rather than a named person.
  final bool approverIsHrPool;
  final String? finalApproverName;
  final bool finalApproverIsHrPool;

  /// Why the usual approver was replaced: on_leave | not_active | same_person |
  /// no_approver | switch_over_hr_close.
  final String? routingNote;

  /// A pending leave's current approver (a name, or "HR") and how long it has waited.
  final String? waitingOn;
  final int? waitingDays;

  /// self | hr_entry | legacy.
  final String? filedVia;

  /// Starts with less notice than the rule wants (a faculty leave 3 days ahead).
  final bool lateNotice;
  final String? enteredByName;

  /// What an approved leave was written as (CL is used first, the rest is LWP).
  final num? clUnits;
  final num? lwpUnits;

  bool get isPending => status == 'pending';

  /// Casual leave / leave without pay, read from and decided on the Scheduler.
  bool get isSchedulerLeave => source == 'scheduler';

  /// HR entered this short-notice leave on the person's behalf, already approved.
  bool get isRecordedByHr => filedVia == 'hr_entry';

  /// The 1st of two approvals: approving sends it on to the 2nd approver.
  bool get approvalSendsOn => stage == 'manager' && secondApprovalNeeded;

  /// "Written as 1 CL + 1 LWP" for an approved leave, or null.
  String? get writtenAsLabel {
    if (status != 'approved') return null;
    final parts = <String>[
      if ((clUnits ?? 0) > 0) '${_daysLabel(clUnits!)} CL',
      if ((lwpUnits ?? 0) > 0) '${_daysLabel(lwpUnits!)} LWP',
    ];
    return parts.isEmpty ? null : 'Written as ${parts.join(' + ')}';
  }

  /// "Waiting on Shallu · 2 days" for a pending leave, or null.
  String? get waitingSummary {
    final stage = stageLabel;
    if (stage == null) return null;
    final days = waitingDays;
    if (days == null) return stage;
    if (days <= 0) return '$stage · since today';
    return '$stage · $days ${days == 1 ? 'day' : 'days'}';
  }

  /// "Waiting 3 days" for a pending leave, or null.
  String? get waitingLabel {
    final days = waitingDays;
    if (!isPending || days == null) return null;
    if (days <= 0) return 'Waiting since today';
    return 'Waiting $days ${days == 1 ? 'day' : 'days'}';
  }

  /// Why the usual approver was replaced, in staff words, or null.
  String? get routingNoteLabel => leaveRoutingNoteText(routingNote);

  /// An excuse-late or short-leave request: may be rejected or withdrawn, never approved.
  bool get isSwitchedOffType => switchedOffRequestTypes.contains(type);

  bool get isLeave => family == 'leave';
  bool get isHalfDay => portion == 'first_half' || portion == 'second_half';

  /// '12 Nov', or '12 Nov – 15 Nov' for a range.
  String get dateLabel {
    final last = endDay;
    if (last == null || last == day) return _shortDate(day);
    return '${_shortDate(day)} – ${_shortDate(last)}';
  }

  String get portionLabel => switch (portion) {
        'first_half' => 'First half',
        'second_half' => 'Second half',
        _ => 'Full day',
      };

  String get daysLabel =>
      '${_daysLabel(dayCount)} ${dayCount == 1 ? 'day' : 'days'}';

  /// Who a pending leave waits on, from the Scheduler's approver mapping
  /// (#43): "Waiting on Shallu", or "Waiting on HR". Null when not known.
  String? get stageLabel {
    if (!isPending) return null;
    final who = waitingOn?.trim();
    if (who == null || who.isEmpty) return null;
    return 'Waiting on $who';
  }

  /// 'Substitute · timing' once a teaching leave has coverage, or null.
  String? get coverageLabel {
    final substitute = substituteFacultyName?.trim();
    final timing = classTiming?.trim();
    if ((substitute == null || substitute.isEmpty) &&
        (timing == null || timing.isEmpty)) {
      return null;
    }
    return [
      if (substitute != null && substitute.isNotEmpty) substitute,
      if (timing != null && timing.isNotEmpty) timing,
    ].join(' · ');
  }

  String get typeLabel => switch (type) {
        'on_duty' => 'On duty',
        'fix_a_day' => 'Fix a day',
        'excuse_late' => 'Excuse a late',
        'cl' => 'Casual leave',
        'lwp' => 'Leave without pay',
        'wfh' => 'Work from home',
        _ => type,
      };

  /// A Scheduler leave row (`/hr/my-attendance/leave*`, #43). It carries no
  /// `family`, so it is set here; without it the row would read as attendance.
  factory EssRequest.fromSchedulerLeave(Map<String, dynamic> j) =>
      EssRequest.fromJson({...j, 'family': 'leave'}, source: 'scheduler');

  factory EssRequest.fromJson(Map<String, dynamic> j,
          {String source = 'ess'}) =>
      EssRequest(
        id: _str(j['id']) ?? '',
        family: _str(j['family']) ?? 'attendance',
        type: _str(j['type']) ?? '',
        status: _str(j['status']) ?? 'pending',
        day: _str(j['day']) ?? '',
        endDay: _str(j['end_day']),
        portion: _str(j['portion']) ?? 'full',
        dayCount: _num(j['day_count']) ?? 1,
        workingDays: (j['working_days'] is List)
            ? (j['working_days'] as List)
                .map((e) => e.toString())
                .toList(growable: false)
            : const [],
        requiresFinalApproval: _bool(j['requires_final_approval']),
        stage: _str(j['stage']) ?? 'manager',
        adminManagerEmployeeId: _str(j['admin_manager_employee_id']),
        adminManagerName: _str(j['admin_manager_name']),
        isTeaching: _bool(j['is_teaching']),
        substituteFacultyId: _str(j['substitute_faculty_id']),
        substituteFacultyName: _str(j['substitute_faculty_name']),
        classTiming: _str(j['class_timing']),
        managerApprovedByName: _str(j['manager_approved_by_name']),
        managerApprovedAt: _date(j['manager_approved_at']),
        managerRemark: _str(j['manager_remark']),
        reason: _str(j['reason']) ?? '',
        createdAt: _date(j['created_at']),
        decidedAt: _date(j['decided_at']),
        decidedByName: _str(j['decided_by_name']),
        decisionNote: _str(j['decision_note']),
        cancelledAt: _date(j['cancelled_at']),
        cancelledByName: _str(j['cancelled_by_name']),
        cancelReason: _str(j['cancel_reason']),
        place: _str(j['place']),
        fixIn: _str(j['fix_in']),
        fixOut: _str(j['fix_out']),
        employee: _map(j['employee']) == null
            ? null
            : RequestEmployee.fromJson(_map(j['employee'])!),
        context: _map(j['context']) == null
            ? null
            : ApprovalContext.fromJson(_map(j['context'])!),
        source: source,
        secondApprovalNeeded: _bool(j['second_approval_needed']),
        approverIsHrPool: _bool(j['approver_is_hr_pool']),
        finalApproverName: _str(j['final_approver_name']),
        finalApproverIsHrPool: _bool(j['final_approver_is_hr_pool']),
        routingNote: _str(j['routing_note']),
        waitingOn: _str(j['waiting_on']),
        waitingDays: _int(j['waiting_days']),
        filedVia: _str(j['filed_via']),
        lateNotice: _bool(j['late_notice']),
        enteredByName: _str(j['entered_by_name']),
        clUnits: _num(j['cl_units']),
        lwpUnits: _num(j['lwp_units']),
      );

  @override
  List<Object?> get props => [
        id,
        family,
        type,
        status,
        day,
        endDay,
        portion,
        dayCount,
        stage,
        adminManagerEmployeeId,
        isTeaching,
        substituteFacultyId,
        classTiming,
        reason,
        decidedByName,
        decisionNote,
        source,
        secondApprovalNeeded,
        waitingOn,
        waitingDays,
        filedVia,
        lateNotice,
        clUnits,
        lwpUnits,
      ];
}

/// `GET /approvals`.
class ApprovalInbox extends Equatable {
  const ApprovalInbox(
      {this.attendance = 0,
      this.leave = 0,
      this.total = 0,
      required this.requests,
      required this.truncated});
  final int attendance;
  final int leave;
  final int total;
  final List<EssRequest> requests;
  final bool truncated;
  factory ApprovalInbox.fromJson(Map<String, dynamic> j) {
    final c = _map(j['counts']) ?? const {};
    return ApprovalInbox(
      attendance: _int(c['attendance']) ?? 0,
      leave: _int(c['leave']) ?? 0,
      total: _int(c['total']) ?? 0,
      requests:
          _maps(j['requests']).map(EssRequest.fromJson).toList(growable: false),
      truncated: _bool(j['truncated']),
    );
  }
  @override
  List<Object?> get props => [attendance, leave, total, requests];
}

/// A substitute faculty choice from `GET /leave-faculty`.
class LeaveFacultyOption extends Equatable {
  const LeaveFacultyOption({required this.id, required this.name});
  final String id;
  final String name;
  factory LeaveFacultyOption.fromJson(Map<String, dynamic> j) =>
      LeaveFacultyOption(
        id: _str(j['id']) ?? '',
        name: _str(j['name']) ?? '',
      );
  @override
  List<Object?> get props => [id, name];
}

/// Where a leave would go (`GET /hr/my-attendance/leave/route`, and `my_route`
/// on the overview): the approver from HR's mapping, and a 2nd approver only
/// when the leave is longer than the person's threshold (#43).
class LeaveRoute extends Equatable {
  const LeaveRoute({
    this.approverName,
    this.approverIsHrPool = false,
    this.secondNeeded = false,
    this.secondName,
    this.secondIsHrPool = false,
    this.thresholdDays,
    this.routingNote,
  });
  final String? approverName;
  final bool approverIsHrPool;
  final bool secondNeeded;
  final String? secondName;
  final bool secondIsHrPool;
  final int? thresholdDays;
  final String? routingNote;

  String? get routingNoteLabel => leaveRoutingNoteText(routingNote);

  String? get _first => approverIsHrPool ? 'HR' : approverName?.trim();
  String? get _second => secondIsHrPool ? 'HR' : secondName?.trim();

  /// "Goes to Shallu, then Bhupender", "Goes to Nisha", or null when unknown.
  String? get summary {
    final first = _first;
    if (first == null || first.isEmpty) return null;
    final second = _second;
    if (secondNeeded && second != null && second.isNotEmpty) {
      return 'Goes to $first, then $second';
    }
    return 'Goes to $first';
  }

  factory LeaveRoute.fromJson(Map<String, dynamic> j) {
    final approver = _map(j['approver']);
    final second = _map(j['second']);
    return LeaveRoute(
      approverName: approver == null ? null : _str(approver['full_name']),
      approverIsHrPool: _bool(j['approver_is_hr_pool']),
      secondNeeded: _bool(j['second_needed']),
      secondName: second == null ? null : _str(second['full_name']),
      secondIsHrPool: _bool(j['second_is_hr_pool']),
      thresholdDays: _int(j['threshold_days']),
      routingNote: _str(j['routing_note']),
    );
  }

  @override
  List<Object?> get props => [
        approverName,
        approverIsHrPool,
        secondNeeded,
        secondName,
        secondIsHrPool,
        thresholdDays,
        routingNote,
      ];
}

/// What the Approvals entry shows (#45): everything waiting on this person
/// (Scheduler leave + ESS attendance and work from home), and whether the
/// Scheduler's approver mapping makes them a leave approver at all.
class ApprovalsSummary extends Equatable {
  const ApprovalsSummary(
      {required this.pending,
      required this.canApproveLeave,
      this.pendingPhones = 0});
  final int pending;
  final bool canApproveLeave;

  /// New phones waiting for an HR/Super Admin decision (team_app #147).
  final int pendingPhones;
  @override
  List<Object?> get props => [pending, canApproveLeave, pendingPhones];
}

/// `GET /hr/my-attendance/leave/route?day=&end_day=&portion=`.
class LeaveRoutePreview extends Equatable {
  const LeaveRoutePreview(
      {required this.route, this.workingDays = const [], this.dayCount});
  final LeaveRoute route;
  final List<String> workingDays;
  final num? dayCount;
  factory LeaveRoutePreview.fromJson(Map<String, dynamic> j) =>
      LeaveRoutePreview(
        route: LeaveRoute.fromJson(_map(j['route']) ?? const {}),
        workingDays: _strings(j['working_days']),
        dayCount: _num(j['day_count']),
      );
  @override
  List<Object?> get props => [route, workingDays, dayCount];
}

/// `GET /hr/my-attendance/leave?month=` (#43): the person's own leave, the
/// approvals waiting on them, and the rules the apply form needs.
class LeaveOverview extends Equatable {
  const LeaveOverview({
    required this.month,
    this.today,
    this.earliestSelfDay,
    this.shortNoticeMessage,
    this.myRoute,
    this.balances = const [],
    this.requests = const [],
    this.approvals = const [],
    this.approvalsCount = 0,
    this.decided = const [],
    this.inHrPool = false,
    this.canApprove = false,
    this.canManage = false,
    this.employeeId,
  });
  final String month;
  final String? today;

  /// The viewer's own employee id: nobody approves their own leave.
  final String? employeeId;

  /// The first day the person may apply for themselves (today + 4, IST; RVM, 13 Nov 2026).
  final String? earliestSelfDay;
  final String? shortNoticeMessage;
  final LeaveRoute? myRoute;
  final List<LeaveBalanceType> balances;
  final List<EssRequest> requests;

  /// Leave waiting on this person, oldest first.
  final List<EssRequest> approvals;
  final int approvalsCount;
  final List<EssRequest> decided;
  final bool inHrPool;
  final bool canApprove;

  /// HR, HR Executive, CEO and super admin: may cancel an approved leave.
  final bool canManage;

  /// The Scheduler reads the table the ESS shares, so its lists can include
  /// work-from-home rows; those stay on the ESS and are dropped here.
  static List<EssRequest> _leave(dynamic rows) => _maps(rows)
      .where((r) => r['type'] == 'cl' || r['type'] == 'lwp')
      .map(EssRequest.fromSchedulerLeave)
      .toList(growable: false);

  factory LeaveOverview.fromJson(Map<String, dynamic> j) {
    final route = _map(j['my_route']);
    final approvals = _leave(j['approvals']);
    return LeaveOverview(
      month: _str(j['month']) ?? '',
      today: _str(j['today']),
      earliestSelfDay: _str(j['earliest_self_day']),
      shortNoticeMessage: _str(j['short_notice_message']),
      myRoute: route == null ? null : LeaveRoute.fromJson(route),
      balances: _maps(j['balances'])
          .map(LeaveBalanceType.fromJson)
          .toList(growable: false),
      requests: _leave(j['requests']),
      approvals: approvals,
      approvalsCount: _int(j['approvals_count']) ?? approvals.length,
      decided: _leave(j['decided']),
      inHrPool: _bool(j['in_hr_pool']),
      canApprove: _bool(j['can_approve']),
      canManage: _bool(j['can_manage']),
      employeeId: _str(_map(j['employee'])?['id']),
    );
  }

  @override
  List<Object?> get props => [
        month,
        earliestSelfDay,
        myRoute,
        balances,
        requests,
        approvals,
        approvalsCount,
        decided,
        canApprove,
        canManage,
      ];
}

/// One colleague off on a leave's dates (`GET /leave/whos-off`).
class LeaveOffEntry extends Equatable {
  const LeaveOffEntry({
    required this.name,
    required this.status,
    required this.day,
    this.endDay,
    this.portion = 'full',
  });
  final String name;
  final String status; // pending | approved
  final String day;
  final String? endDay;
  final String portion;

  String get dateLabel {
    final last = endDay;
    if (last == null || last == day) return _shortDate(day);
    return '${_shortDate(day)} – ${_shortDate(last)}';
  }

  factory LeaveOffEntry.fromJson(Map<String, dynamic> j) {
    final employee = _map(j['employee']);
    return LeaveOffEntry(
      name:
          (employee == null ? null : _str(employee['full_name'])) ?? 'Unknown',
      status: _str(j['status']) ?? '',
      day: _str(j['day']) ?? '',
      endDay: _str(j['end_day']),
      portion: _str(j['portion']) ?? 'full',
    );
  }
  @override
  List<Object?> get props => [name, status, day, endDay, portion];
}

/// `GET /hr/my-attendance/leave/whos-off?request_id=`: who else in the same
/// branch and approver team is off on the request's dates.
class LeaveWhosOff extends Equatable {
  const LeaveWhosOff({this.from, this.to, this.off = const []});
  final String? from;
  final String? to;
  final List<LeaveOffEntry> off;
  factory LeaveWhosOff.fromJson(Map<String, dynamic> j) => LeaveWhosOff(
        from: _str(j['from']),
        to: _str(j['to']),
        off:
            _maps(j['off']).map(LeaveOffEntry.fromJson).toList(growable: false),
      );
  @override
  List<Object?> get props => [from, to, off];
}

/// `POST /hr/my-attendance/leave/:id/decide`: `advanced` (sent on to the 2nd
/// approver), `approved` or `rejected`.
class LeaveDecision extends Equatable {
  const LeaveDecision({required this.request, required this.outcome});
  final EssRequest request;
  final String outcome;
  bool get advanced => outcome == 'advanced';
  factory LeaveDecision.fromJson(Map<String, dynamic> j) => LeaveDecision(
        request: EssRequest.fromSchedulerLeave(_map(j['request']) ?? const {}),
        outcome: _str(j['outcome']) ?? '',
      );
  @override
  List<Object?> get props => [request, outcome];
}

/// A day cut for lateness, short hours or absence that the month's CL
/// covered when the month closed (the Scheduler's CL covers, HRMS plan
/// Upgrade 1): `kind` is late_half_day, short_hours or absent.
class LeaveCoverDay extends Equatable {
  const LeaveCoverDay({required this.day, required this.units, required this.kind});
  final String day;
  final num units;
  final String kind;

  factory LeaveCoverDay.fromJson(Map<String, dynamic> j) => LeaveCoverDay(
        day: _str(j['day']) ?? '',
        units: _num(j['units']) ?? 0,
        kind: _str(j['kind']) ?? '',
      );
  @override
  List<Object?> get props => [day, units, kind];
}

/// One row of `GET /leave/balances`.
class LeaveBalanceType extends Equatable {
  const LeaveBalanceType({
    required this.type,
    required this.offered,
    required this.unit,
    required this.phase,
    this.allowed,
    required this.used,
    required this.pending,
    this.remaining,
    this.covered = 0,
    this.coverDays = const [],
  });
  final String type;
  final bool offered;
  final String unit; // days | minutes
  final int phase;
  final num? allowed;
  final num used;
  final num pending;
  final num? remaining;

  /// CL only: the part of [used] that covered cut days at month close.
  final num covered;
  final List<LeaveCoverDay> coverDays;

  String get label => switch (type) {
        'on_duty' => 'On duty',
        'fix_a_day' => 'Fix a day',
        'excuse_late' => 'Excuse a late',
        'leave_cl' => 'Casual leave',
        'leave_lwp' => 'Leave without pay',
        'short_leave' => 'Short leave',
        'wfh' => 'Work from home',
        _ => type,
      };

  factory LeaveBalanceType.fromJson(Map<String, dynamic> j) => LeaveBalanceType(
        type: _str(j['type']) ?? '',
        // The Scheduler's leave balances (#43) carry no `offered`; every row it
        // returns is one the person has. The ESS rows say so explicitly.
        offered: j.containsKey('offered') ? _bool(j['offered']) : true,
        unit: _str(j['unit']) ?? 'days',
        phase: _int(j['phase']) ?? 1,
        allowed: _num(j['allowed']),
        used: _num(j['used']) ?? 0,
        pending: _num(j['pending']) ?? 0,
        remaining: _num(j['remaining']),
        covered: _num(j['covered']) ?? 0,
        coverDays: _maps(j['cover_days'])
            .map(LeaveCoverDay.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props =>
      [type, offered, allowed, used, pending, remaining, covered, coverDays];
}

class LeaveBalances extends Equatable {
  const LeaveBalances({required this.month, required this.types});
  final String month;
  final List<LeaveBalanceType> types;
  factory LeaveBalances.fromJson(Map<String, dynamic> j) => LeaveBalances(
      month: _str(j['month']) ?? '',
      types: _maps(j['types'])
          .map(LeaveBalanceType.fromJson)
          .toList(growable: false));
  @override
  List<Object?> get props => [month, types];
}

/// One row of HR's WFH allowance list (`GET /hr/wfh-allowances`, KP 22 Oct).
class HrWfhAllowance extends Equatable {
  const HrWfhAllowance({
    required this.employeeId,
    required this.employee,
    required this.enabled,
    required this.monthlyLimitDays,
    this.note,
    this.setByName,
    this.updatedAt,
  });

  final String employeeId;
  final OrgCard employee;
  final bool enabled;
  final int monthlyLimitDays;
  final String? note;
  final String? setByName;
  final DateTime? updatedAt;

  factory HrWfhAllowance.fromJson(Map<String, dynamic> j) => HrWfhAllowance(
        employeeId: _str(j['employee_id']) ?? '',
        employee: OrgCard.fromJson(_map(j['employee']) ?? const {}),
        enabled: _bool(j['enabled']),
        monthlyLimitDays: _int(j['monthly_limit_days']) ?? 1,
        note: _str(j['note']),
        setByName: _str(j['set_by_name']),
        updatedAt: _date(j['updated_at']),
      );

  @override
  List<Object?> get props =>
      [employeeId, enabled, monthlyLimitDays, note, updatedAt];
}

/// `GET /hr/wfh-allowances` — the rows plus whether the list was cut at 200.
class HrWfhAllowancePage extends Equatable {
  const HrWfhAllowancePage({required this.rows, required this.truncated});
  final List<HrWfhAllowance> rows;
  final bool truncated;

  factory HrWfhAllowancePage.fromJson(Map<String, dynamic> j) =>
      HrWfhAllowancePage(
        rows: _maps(j['allowances'])
            .map(HrWfhAllowance.fromJson)
            .toList(growable: false),
        truncated: _bool(j['truncated']),
      );

  @override
  List<Object?> get props => [rows, truncated];
}

/// HR's per-employee work-from-home allowance (KP, 22 Oct): the month, whether the
/// login is enabled, the fixed monthly limit and this month's numbers.
class WfhAllowance extends Equatable {
  const WfhAllowance({
    required this.month,
    required this.enabled,
    required this.monthlyLimitDays,
    required this.used,
    required this.pending,
    required this.remaining,
  });
  final String month;
  final bool enabled;
  final int monthlyLimitDays;
  final int used;
  final int pending;
  final int remaining;

  factory WfhAllowance.fromJson(Map<String, dynamic> j) => WfhAllowance(
        month: _str(j['month']) ?? '',
        enabled: j['enabled'] == true,
        monthlyLimitDays: _int(j['monthly_limit_days']) ?? 0,
        used: _int(j['used']) ?? 0,
        pending: _int(j['pending']) ?? 0,
        remaining: _int(j['remaining']) ?? 0,
      );

  @override
  List<Object?> get props =>
      [month, enabled, monthlyLimitDays, used, pending, remaining];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 1D — notifications (routes/notifications.js, policy/notifications.js)
// ═══════════════════════════════════════════════════════════════════════════

class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    this.data = const {},
    this.readAt,
    this.createdAt,
  });
  final String id;
  final String category;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get unread => readAt == null;

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: _str(j['id']) ?? '',
        category: _str(j['category']) ?? '',
        title: _str(j['title']) ?? '',
        body: _str(j['body']) ?? '',
        data: _map(j['data']) ?? const {},
        readAt: _date(j['read_at']),
        createdAt: _date(j['created_at']),
      );

  @override
  List<Object?> get props => [id, category, title, body, readAt, createdAt];
}

class NotificationPage extends Equatable {
  const NotificationPage(
      {required this.notifications,
      required this.unread,
      required this.truncated});
  final List<AppNotification> notifications;
  final int unread;
  final bool truncated;
  factory NotificationPage.fromJson(Map<String, dynamic> j) => NotificationPage(
        notifications: _maps(j['notifications'])
            .map(AppNotification.fromJson)
            .toList(growable: false),
        unread: _int(j['unread']) ?? 0,
        truncated: _bool(j['truncated']),
      );
  @override
  List<Object?> get props => [notifications, unread, truncated];
}

class NotificationCategorySetting extends Equatable {
  const NotificationCategorySetting(
      {required this.category, required this.enabled});
  final String category;
  final bool enabled;
  String get label => switch (category) {
        'approvals' => 'Approvals waiting for me',
        'decisions' => 'My requests decided',
        'priority_tasks' => 'Priority tasks',
        'mentions' => 'Mentions',
        'replies' => 'Replies',
        'praise' => 'Praise',
        'announcements' => 'Announcements',
        'acknowledgements' => 'Acknowledgements',
        'polls' => 'Polls',
        'helpdesk' => 'Helpdesk',
        'crm_callback' => 'CRM callbacks',
        'crm_call' => 'CRM calls',
        'crm_lead_assigned' || 'crm_lead_assign' => 'CRM lead assigned',
        'crm_followup' || 'crm_follow_up' => 'CRM follow-ups',
        'crm_alert' => 'CRM alerts',
        'crm_one_on_one' => 'CRM one-on-ones',
        'crm_training' => 'CRM training',
        'leave' => 'Leave',
        'attendance' => 'Attendance',
        'fees' => 'Fees',
        'placement' => 'Placement',
        'payroll' => 'Payroll',
        'security' => 'Security',
        _ => _humanize(category),
      };

  /// A server key nobody has named yet still reads as words, never
  /// `crm_lead_assign`.
  static String _humanize(String key) {
    final words = key
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return key;
    final first = words.first;
    words[0] = first[0].toUpperCase() + first.substring(1);
    return words.join(' ');
  }

  factory NotificationCategorySetting.fromJson(Map<String, dynamic> j) =>
      NotificationCategorySetting(
          category: _str(j['category']) ?? '', enabled: _bool(j['enabled']));
  @override
  List<Object?> get props => [category, enabled];
}

class NotificationSettings extends Equatable {
  const NotificationSettings(
      {required this.categories, this.quietFrom, this.quietTo});
  final List<NotificationCategorySetting> categories;
  final String? quietFrom;
  final String? quietTo;

  Set<String> get disabled =>
      categories.where((c) => !c.enabled).map((c) => c.category).toSet();

  factory NotificationSettings.fromJson(Map<String, dynamic> j) {
    final quiet = _map(j['quiet_hours']) ?? const {};
    return NotificationSettings(
      categories: _maps(j['categories'])
          .map(NotificationCategorySetting.fromJson)
          .toList(growable: false),
      quietFrom: _str(quiet['from']),
      quietTo: _str(quiet['to']),
    );
  }
  @override
  List<Object?> get props => [categories, quietFrom, quietTo];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 2A — the Wall (routes/wall*.js, routes/wallViews.js, policy/wall.js)
// ═══════════════════════════════════════════════════════════════════════════

class WallAttachment extends Equatable {
  const WallAttachment({this.name, this.contentType, this.url});
  final String? name;
  final String? contentType;
  final String? url;
  factory WallAttachment.fromJson(Map<String, dynamic> j) => WallAttachment(
      name: _str(j['name']),
      contentType: _str(j['content_type']),
      url: _str(j['url']));
  @override
  List<Object?> get props => [name, contentType, url];
}

class WallPerson extends Equatable {
  const WallPerson(
      {required this.id,
      required this.fullName,
      this.employeeCode,
      this.designation,
      this.photoUrl,
      this.photoUpdatedAt});
  final String id;
  final String fullName;
  final String? employeeCode;
  final String? designation;
  final String? photoUrl;
  final String? photoUpdatedAt;
  factory WallPerson.fromJson(Map<String, dynamic> j) => WallPerson(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
        designation: _str(j['designation']),
        photoUrl: _str(j['photo_url']),
        photoUpdatedAt: _str(j['photo_updated_at']),
      );
  String get photoCacheKey => '$id|${photoUpdatedAt ?? ''}';
  @override
  List<Object?> get props =>
      [id, fullName, employeeCode, designation, photoUrl, photoUpdatedAt];
}

class WallReactionCounts extends Equatable {
  const WallReactionCounts({required this.counts, required this.total});
  final Map<String, int> counts;
  final int total;
  factory WallReactionCounts.fromJson(Map<String, dynamic> j) =>
      WallReactionCounts(
        counts: j.map((k, v) => MapEntry(k, _int(v) ?? 0)),
        total: (j.values.fold<int>(0, (n, v) => n + (_int(v) ?? 0))),
      );
  @override
  List<Object?> get props => [counts, total];
}

class WallPollOption extends Equatable {
  const WallPollOption(
      {required this.id,
      required this.label,
      this.position = 0,
      this.votes = 0});
  final String id;
  final String label;
  final int position;
  final int votes;
  factory WallPollOption.fromJson(Map<String, dynamic> j) => WallPollOption(
        id: _str(j['id']) ?? '',
        label: _str(j['label']) ?? '',
        position: _int(j['position']) ?? 0,
        votes: _int(j['votes']) ?? 0,
      );
  @override
  List<Object?> get props => [id, label, votes];
}

class WallPoll extends Equatable {
  const WallPoll({
    required this.multiple,
    required this.anonymous,
    this.closesOn,
    required this.closed,
    this.closedAt,
    required this.optionsLocked,
    required this.totalVotes,
    required this.myOptionIds,
    required this.options,
  });
  final bool multiple;
  final bool anonymous;
  final String? closesOn;
  final bool closed;
  final DateTime? closedAt;
  final bool optionsLocked;
  final int totalVotes;
  final List<String> myOptionIds;
  final List<WallPollOption> options;

  factory WallPoll.fromJson(Map<String, dynamic> j) => WallPoll(
        multiple: _bool(j['multiple']),
        anonymous: _bool(j['anonymous']),
        closesOn: _str(j['closes_on']),
        closed: _bool(j['closed']),
        closedAt: _date(j['closed_at']),
        optionsLocked: _bool(j['options_locked']),
        totalVotes: _int(j['total_votes']) ?? 0,
        myOptionIds: _strings(j['my_option_ids']),
        options: _maps(j['options'])
            .map(WallPollOption.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props =>
      [multiple, closed, totalVotes, myOptionIds, options];
}

/// One feed row (post | praise | wish | poll). A deleted row keeps only its place.
class WallPost extends Equatable {
  const WallPost({
    required this.id,
    required this.kind,
    this.scope = 'org',
    this.branchId,
    this.author,
    required this.mine,
    this.body,
    this.attachments = const [],
    this.mentions = const [],
    this.about,
    required this.edited,
    this.editedAt,
    this.createdAt,
    this.updatedAt,
    required this.hidden,
    required this.deleted,
    this.badgeId,
    this.badgeLabel,
    this.occasion,
    this.reactions,
    this.commentCount = 0,
    this.poll,
    this.myReaction,
  });

  final String id;
  final String kind;
  final String scope;
  final String? branchId;
  final WallPerson? author;
  final bool mine;
  final String? body;
  final List<WallAttachment> attachments;
  final List<WallPerson> mentions;
  final WallPerson? about;
  final bool edited;
  final DateTime? editedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hidden;
  final bool deleted;
  final String? badgeId;
  final String? badgeLabel;
  final String? occasion;
  final WallReactionCounts? reactions;
  final int commentCount;
  final WallPoll? poll;
  final String? myReaction;

  bool get isPraise => kind == 'praise';

  factory WallPost.fromJson(Map<String, dynamic> j) {
    final badge = _map(j['badge']);
    return WallPost(
      id: _str(j['id']) ?? '',
      kind: _str(j['kind']) ?? 'post',
      scope: _str(j['scope']) ?? 'org',
      branchId: _str(j['branch_id']),
      author: _map(j['author']) == null
          ? null
          : WallPerson.fromJson(_map(j['author'])!),
      mine: _bool(j['mine']),
      body: _str(j['body']),
      attachments: _maps(j['attachments'])
          .map(WallAttachment.fromJson)
          .toList(growable: false),
      mentions:
          _maps(j['mentions']).map(WallPerson.fromJson).toList(growable: false),
      about: _map(j['about']) == null
          ? null
          : WallPerson.fromJson(_map(j['about'])!),
      edited: _bool(j['edited']),
      editedAt: _date(j['edited_at']),
      createdAt: _date(j['created_at']),
      updatedAt: _date(j['updated_at']),
      hidden: _bool(j['hidden']),
      deleted: _bool(j['deleted']),
      badgeId: badge == null ? null : _str(badge['id']),
      badgeLabel: badge == null ? null : _str(badge['label']),
      occasion: _str(j['occasion']),
      reactions: _map(j['reactions']) == null
          ? null
          : WallReactionCounts.fromJson(_map(j['reactions'])!),
      commentCount: _int(j['comment_count']) ?? 0,
      poll:
          _map(j['poll']) == null ? null : WallPoll.fromJson(_map(j['poll'])!),
      myReaction: _str(j['my_reaction']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        kind,
        mine,
        body,
        edited,
        hidden,
        deleted,
        badgeId,
        reactions,
        commentCount,
        poll,
        myReaction
      ];
}

/// "Who reacted": one group per emoji, with the people behind it (F2).
class WallReactionGroup extends Equatable {
  const WallReactionGroup(
      {required this.reaction, required this.count, required this.people});
  final String reaction;
  final int count;
  final List<WallPerson> people;
  factory WallReactionGroup.fromJson(Map<String, dynamic> j) =>
      WallReactionGroup(
        reaction: _str(j['reaction']) ?? '',
        count: _int(j['count']) ?? 0,
        people:
            _maps(j['people']).map(WallPerson.fromJson).toList(growable: false),
      );
  @override
  List<Object?> get props => [reaction, count, people];
}

class PraiseBadge extends Equatable {
  const PraiseBadge(
      {required this.id,
      required this.label,
      this.forGroup,
      this.awardedBy = const []});
  final String id;
  final String label;
  final String? forGroup;

  /// Wire roles that may give this badge. Empty means every colleague may.
  final List<String> awardedBy;

  factory PraiseBadge.fromJson(Map<String, dynamic> j) => PraiseBadge(
      id: _str(j['id']) ?? '',
      label: _str(j['label']) ?? '',
      forGroup: _str(j['for']),
      awardedBy: _strings(j['awarded_by']));
  @override
  List<Object?> get props => [id, label, forGroup, awardedBy];
}

/// One badge a person has actually earned, with how many times and when last.
class EarnedBadge extends Equatable {
  const EarnedBadge({
    required this.id,
    required this.label,
    this.forGroup,
    this.count = 1,
    this.lastEarnedAt,
  });

  final String id;
  final String label;
  final String? forGroup;
  final int count;
  final DateTime? lastEarnedAt;

  factory EarnedBadge.fromJson(Map<String, dynamic> j) => EarnedBadge(
        id: _str(j['id']) ?? '',
        label: _str(j['label']) ?? '',
        forGroup: _str(j['for']),
        count: _int(j['count']) ?? 1,
        lastEarnedAt: _date(j['last_earned_at']),
      );

  @override
  List<Object?> get props => [id, label, forGroup, count, lastEarnedAt];
}

class PraisePage extends Equatable {
  const PraisePage(
      {required this.praise, required this.badges, this.earned = const []});
  final List<WallPost> praise;
  final List<PraiseBadge> badges;
  final List<EarnedBadge> earned;
  factory PraisePage.fromJson(Map<String, dynamic> j) => PraisePage(
        praise:
            _maps(j['praise']).map(WallPost.fromJson).toList(growable: false),
        badges: _maps(j['badges'])
            .map(PraiseBadge.fromJson)
            .toList(growable: false),
        earned: _maps(j['earned'])
            .map(EarnedBadge.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props => [praise, badges, earned];
}

class WallComment extends Equatable {
  const WallComment({
    required this.id,
    this.postId,
    this.parentId,
    this.author,
    required this.mine,
    this.body,
    this.mentions = const [],
    this.reactions,
    this.replyCount = 0,
    this.createdAt,
    required this.edited,
    required this.hidden,
    required this.deleted,
    this.replies = const [],
    this.myReaction,
  });

  final String id;
  final String? postId;
  final String? parentId;
  final WallPerson? author;
  final bool mine;
  final String? body;
  final List<WallPerson> mentions;
  final WallReactionCounts? reactions;
  final int replyCount;
  final DateTime? createdAt;
  final bool edited;
  final bool hidden;
  final bool deleted;
  final List<WallComment> replies;
  final String? myReaction;

  factory WallComment.fromJson(Map<String, dynamic> j) => WallComment(
        id: _str(j['id']) ?? '',
        postId: _str(j['post_id']),
        parentId: _str(j['parent_id']),
        author: _map(j['author']) == null
            ? null
            : WallPerson.fromJson(_map(j['author'])!),
        mine: _bool(j['mine']),
        body: _str(j['body']),
        mentions: _maps(j['mentions'])
            .map(WallPerson.fromJson)
            .toList(growable: false),
        reactions: _map(j['reactions']) == null
            ? null
            : WallReactionCounts.fromJson(_map(j['reactions'])!),
        replyCount: _int(j['reply_count']) ?? 0,
        createdAt: _date(j['created_at']),
        edited: _bool(j['edited']),
        hidden: _bool(j['hidden']),
        deleted: _bool(j['deleted']),
        replies: _maps(j['replies'])
            .map(WallComment.fromJson)
            .toList(growable: false),
        myReaction: _str(j['my_reaction']),
      );

  @override
  List<Object?> get props => [
        id,
        postId,
        parentId,
        mine,
        body,
        edited,
        hidden,
        deleted,
        replyCount,
        replies,
        myReaction
      ];
}

class WallFeed extends Equatable {
  const WallFeed({required this.posts, required this.truncated});
  final List<WallPost> posts;
  final bool truncated;
  factory WallFeed.fromJson(Map<String, dynamic> j) => WallFeed(
      posts: _maps(j['posts']).map(WallPost.fromJson).toList(growable: false),
      truncated: _bool(j['truncated']));
  @override
  List<Object?> get props => [posts, truncated];
}

class WallSettings extends Equatable {
  const WallSettings({
    required this.scopes,
    required this.reactions,
    required this.badges,
    required this.maxAttachments,
    required this.maxPinned,
    required this.maxBody,
    required this.maxComment,
    required this.praiseMaxReason,
  });

  final List<String> scopes;
  final List<String> reactions;
  final List<PraiseBadge> badges;
  final int maxAttachments;
  final int maxPinned;
  final int maxBody;
  final int maxComment;
  final int praiseMaxReason;

  factory WallSettings.fromJson(Map<String, dynamic> j) {
    final post = _map(j['post']) ?? const {};
    final comment = _map(j['comment']) ?? const {};
    final praise = _map(j['praise']) ?? const {};
    final announcement = _map(j['announcement']) ?? const {};
    return WallSettings(
      scopes: _strings(post['scopes']),
      reactions: _strings(j['reactions']),
      badges: _maps(praise['badges'])
          .map(PraiseBadge.fromJson)
          .toList(growable: false),
      maxAttachments: _int(post['max_attachments']) ?? 5,
      maxPinned: _int(announcement['max_pinned']) ?? 3,
      maxBody: _int(post['max_body']) ?? 2000,
      maxComment: _int(comment['max_body']) ?? 1000,
      praiseMaxReason: _int(praise['max_reason']) ?? 280,
    );
  }

  @override
  List<Object?> get props => [
        scopes,
        reactions,
        badges,
        maxAttachments,
        maxPinned,
        maxBody,
        maxComment
      ];
}

class WallAnnouncement extends Equatable {
  const WallAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    this.attachments = const [],
    this.author,
    required this.mine,
    this.audienceLabel,
    required this.needsAck,
    this.closesOn,
    required this.pinned,
    this.publishedAt,
    this.createdAt,
    this.readAt,
    this.ackAt,
  });
  final String id;
  final String title;
  final String body;
  final List<WallAttachment> attachments;
  final WallPerson? author;
  final bool mine;
  final String? audienceLabel;
  final bool needsAck;
  final String? closesOn;
  final bool pinned;
  final DateTime? publishedAt;
  final DateTime? createdAt;
  final DateTime? readAt;
  final DateTime? ackAt;

  bool get acked => ackAt != null;
  bool get read => readAt != null;

  factory WallAnnouncement.fromJson(Map<String, dynamic> j) => WallAnnouncement(
        id: _str(j['id']) ?? '',
        title: _str(j['title']) ?? '',
        body: _str(j['body']) ?? '',
        attachments: _maps(j['attachments'])
            .map(WallAttachment.fromJson)
            .toList(growable: false),
        author: _map(j['author']) == null
            ? null
            : WallPerson.fromJson(_map(j['author'])!),
        mine: _bool(j['mine']),
        audienceLabel: _str(j['audience_label']),
        needsAck: _bool(j['needs_ack']),
        closesOn: _str(j['closes_on']),
        pinned: _bool(j['pinned']),
        publishedAt: _date(j['published_at']),
        createdAt: _date(j['created_at']),
        readAt: _date(j['read_at']),
        ackAt: _date(j['ack_at']),
      );
  @override
  List<Object?> get props => [id, title, mine, needsAck, pinned, readAt, ackAt];
}

/// One birthday / anniversary / new-joiner card (F6). The server sends the person as `employee`.
class CelebrationCard extends Equatable {
  const CelebrationCard(
      {required this.employee,
      this.on,
      this.wishedByMe = false,
      this.wishCount = 0});
  final WallPerson employee;
  final String? on;
  final bool wishedByMe;
  final int wishCount;
  factory CelebrationCard.fromJson(Map<String, dynamic> j) => CelebrationCard(
        employee: WallPerson.fromJson(_map(j['employee']) ?? const {}),
        on: _str(j['on']) ?? _str(j['date_of_joining']),
        wishedByMe: _bool(j['wished_by_me']),
        wishCount: _int(j['wish_count']) ?? 0,
      );
  @override
  List<Object?> get props => [employee, on, wishedByMe, wishCount];
}

class WallCelebrations extends Equatable {
  const WallCelebrations({
    required this.today,
    required this.windowDays,
    required this.birthdays,
    required this.anniversaries,
    required this.newJoiners,
    this.promotions = const [],
    required this.hiddenCount,
  });
  final String today;
  final int windowDays;
  final List<CelebrationCard> birthdays;
  final List<CelebrationCard> anniversaries;
  final List<CelebrationCard> newJoiners;
  final List<CelebrationCard> promotions;
  final int hiddenCount;

  bool get isEmpty =>
      birthdays.isEmpty &&
      anniversaries.isEmpty &&
      newJoiners.isEmpty &&
      promotions.isEmpty;

  factory WallCelebrations.fromJson(Map<String, dynamic> j) => WallCelebrations(
        today: _str(j['today']) ?? '',
        windowDays: _int(j['window_days']) ?? 7,
        birthdays: _maps(j['birthdays'])
            .map(CelebrationCard.fromJson)
            .toList(growable: false),
        anniversaries: _maps(j['anniversaries'])
            .map(CelebrationCard.fromJson)
            .toList(growable: false),
        newJoiners: _maps(j['new_joiners'])
            .map(CelebrationCard.fromJson)
            .toList(growable: false),
        promotions: _maps(j['promotions'])
            .map(CelebrationCard.fromJson)
            .toList(growable: false),
        hiddenCount: _int(j['birthdays_hidden']) ?? 0,
      );
  @override
  List<Object?> get props =>
      [today, birthdays, anniversaries, newJoiners, promotions, hiddenCount];
}

/// One post with its comments (`GET /wall/posts/:id`).
class WallPostDetail extends Equatable {
  const WallPostDetail(
      {required this.post, required this.comments, required this.truncated});
  final WallPost post;
  final List<WallComment> comments;
  final bool truncated;
  factory WallPostDetail.fromJson(Map<String, dynamic> j) {
    final post = _map(j['post']) ?? const {};
    return WallPostDetail(
      post: WallPost.fromJson(post),
      comments: _maps(post['comments'])
          .map(WallComment.fromJson)
          .toList(growable: false),
      truncated: _bool(j['truncated']) || _bool(post['truncated']),
    );
  }
  @override
  List<Object?> get props => [post, comments, truncated];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 2B — Helpdesk (routes/helpdesk*.js, lib/helpdeskKit.js, policy/helpdesk.js)
// ═══════════════════════════════════════════════════════════════════════════

class HelpdeskCategory extends Equatable {
  const HelpdeskCategory({
    required this.id,
    required this.name,
    this.slug,
    required this.isTicket,
    this.flow,
    required this.confidential,
    required this.allowsHold,
    this.priority,
    this.firstResponseHours,
    this.resolutionHours,
  });
  final String id;
  final String name;
  final String? slug;
  final bool isTicket;
  final String? flow;
  final bool confidential;
  final bool allowsHold;
  final String? priority;
  final int? firstResponseHours;
  final int? resolutionHours;
  factory HelpdeskCategory.fromJson(Map<String, dynamic> j) => HelpdeskCategory(
        id: _str(j['id']) ?? '',
        name: _str(j['name']) ?? '',
        slug: _str(j['slug']),
        isTicket: _bool(j['is_ticket']),
        flow: _str(j['flow']),
        confidential: _bool(j['confidential']),
        allowsHold: _bool(j['allows_hold']),
        priority: _str(j['priority']),
        firstResponseHours: _int(j['first_response_hours']),
        resolutionHours: _int(j['resolution_hours']),
      );
  @override
  List<Object?> get props =>
      [id, name, isTicket, flow, confidential, allowsHold, priority];
}

class HelpdeskSettings extends Equatable {
  const HelpdeskSettings({required this.categories, required this.reopenDays});
  final List<HelpdeskCategory> categories;
  final int reopenDays;
  factory HelpdeskSettings.fromJson(Map<String, dynamic> j) => HelpdeskSettings(
      categories: _maps(j['categories'])
          .map(HelpdeskCategory.fromJson)
          .toList(growable: false),
      reopenDays: _int(j['reopen_days']) ?? 7);
  @override
  List<Object?> get props => [categories, reopenDays];
}

/// G6: the Admin Manager's infra register row mirroring a lab/facility ticket.
class HelpdeskInfraLink extends Equatable {
  const HelpdeskInfraLink({
    this.ticketNo,
    required this.status,
    this.closedOn,
  });

  final int? ticketNo;
  final String status; // open | closed
  final DateTime? closedOn;

  factory HelpdeskInfraLink.fromJson(Map<String, dynamic> j) =>
      HelpdeskInfraLink(
        ticketNo: _int(j['ticket_no']),
        status: _str(j['status']) ?? 'open',
        closedOn: _date(j['closed_on']),
      );

  @override
  List<Object?> get props => [ticketNo, status, closedOn];
}

class HelpdeskTicket extends Equatable {
  const HelpdeskTicket({
    required this.id,
    required this.ref,
    required this.category,
    this.priority,
    required this.subject,
    this.body,
    required this.status,
    required this.anonymous,
    this.raisedBy,
    this.assignee,
    this.attachments = const [],
    this.firstResponseAt,
    this.firstResponseDueAt,
    this.resolutionDueAt,
    this.resolvedAt,
    this.closedAt,
    this.closingReason,
    this.rating,
    this.escalationLevel = 0,
    this.overdueMinutes,
    this.infra,
    this.createdAt,
    this.updatedAt,
    required this.mine,
  });

  final String id;
  final String ref;
  final HelpdeskCategory category;
  final String? priority;
  final String subject;
  final String? body;
  final String status;
  final bool anonymous;
  final WallPerson? raisedBy;
  final WallPerson? assignee;
  final List<WallAttachment> attachments;
  final DateTime? firstResponseAt;
  final DateTime? firstResponseDueAt;
  final DateTime? resolutionDueAt;
  final DateTime? resolvedAt;
  final DateTime? closedAt;
  final String? closingReason;
  final int? rating;
  final int escalationLevel;
  final int? overdueMinutes;
  final HelpdeskInfraLink? infra;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool mine;

  bool get overdue => overdueMinutes != null;
  bool get isOpen => !['closed', 'withdrawn'].contains(status);

  factory HelpdeskTicket.fromJson(Map<String, dynamic> j) => HelpdeskTicket(
        id: _str(j['id']) ?? '',
        ref: _str(j['ref']) ?? '',
        category: HelpdeskCategory.fromJson(_map(j['category']) ?? const {}),
        priority: _str(j['priority']),
        subject: _str(j['subject']) ?? '',
        body: _str(j['body']),
        status: _str(j['status']) ?? 'open',
        anonymous: _bool(j['anonymous']),
        raisedBy: _map(j['raised_by']) == null
            ? null
            : WallPerson.fromJson(_map(j['raised_by'])!),
        assignee: _map(j['assignee']) == null
            ? null
            : WallPerson.fromJson(_map(j['assignee'])!),
        attachments: _maps(j['attachments'])
            .map(WallAttachment.fromJson)
            .toList(growable: false),
        firstResponseAt: _date(j['first_response_at']),
        firstResponseDueAt: _date(j['first_response_due_at']),
        resolutionDueAt: _date(j['resolution_due_at']),
        resolvedAt: _date(j['resolved_at']),
        closedAt: _date(j['closed_at']),
        closingReason: _str(j['closing_reason']),
        rating: _int(j['rating']),
        escalationLevel: _int(j['escalation_level']) ?? 0,
        overdueMinutes: _int(j['overdue_minutes']),
        infra: _map(j['infra']) == null
            ? null
            : HelpdeskInfraLink.fromJson(_map(j['infra'])!),
        createdAt: _date(j['created_at']),
        updatedAt: _date(j['updated_at']),
        mine: _bool(j['mine']),
      );

  @override
  List<Object?> get props => [
        id,
        ref,
        status,
        subject,
        priority,
        assignee,
        overdueMinutes,
        escalationLevel,
        infra
      ];
}

class HelpdeskMessage extends Equatable {
  const HelpdeskMessage(
      {required this.id,
      this.ticketId,
      required this.kind,
      this.body,
      this.event,
      this.details = const {},
      this.author,
      this.createdAt});
  final String id;
  final String? ticketId;
  final String kind; // comment | event
  final String? body;
  final String? event;
  final Map<String, dynamic> details;
  final WallPerson? author;
  final DateTime? createdAt;
  factory HelpdeskMessage.fromJson(Map<String, dynamic> j) => HelpdeskMessage(
        id: _str(j['id']) ?? '',
        ticketId: _str(j['ticket_id']),
        kind: _str(j['kind']) ?? 'comment',
        body: _str(j['body']),
        event: _str(j['event']),
        details: _map(j['details']) ?? const {},
        author: _map(j['author']) == null
            ? null
            : WallPerson.fromJson(_map(j['author'])!),
        createdAt: _date(j['created_at']),
      );
  @override
  List<Object?> get props => [id, kind, body, event, author, createdAt];
}

class HelpdeskTicketDetail extends Equatable {
  const HelpdeskTicketDetail({required this.ticket, required this.messages});
  final HelpdeskTicket ticket;
  final List<HelpdeskMessage> messages;
  factory HelpdeskTicketDetail.fromJson(Map<String, dynamic> j) =>
      HelpdeskTicketDetail(
        ticket: HelpdeskTicket.fromJson(_map(j['ticket']) ?? const {}),
        messages: _maps(j['messages'])
            .map(HelpdeskMessage.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props => [ticket, messages];
}

class HelpdeskQueue extends Equatable {
  const HelpdeskQueue({
    required this.tickets,
    required this.categories,
    this.failure,
  });
  final List<HelpdeskTicket> tickets;
  final List<HelpdeskCategory> categories;

  /// A refusal the queue read came back as a value instead of an exception
  /// (a `403 HR_ACCESS_DENIED` for a role the queue does not serve), so the
  /// screen shows the reason without the debugger stopping on a thrown
  /// [Failure].
  final Failure? failure;

  factory HelpdeskQueue.fromJson(Map<String, dynamic> j) => HelpdeskQueue(
        tickets: _maps(j['tickets'])
            .map(HelpdeskTicket.fromJson)
            .toList(growable: false),
        categories: _maps(j['categories'])
            .map(HelpdeskCategory.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props => [tickets, categories, failure];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 2C — documents, profile-change requests, bank details, ID card
// (routes/documents.js, changeRequests.js, bankDetails.js, idCard.js)
// ═══════════════════════════════════════════════════════════════════════════

class DocumentType extends Equatable {
  const DocumentType(
      {required this.slug,
      required this.name,
      required this.isMandatory,
      required this.essOnly,
      this.sort = 0});
  final String slug;
  final String name;
  final bool isMandatory;
  final bool essOnly;
  final int sort;
  factory DocumentType.fromJson(Map<String, dynamic> j) => DocumentType(
        slug: _str(j['slug']) ?? '',
        name: _str(j['name']) ?? '',
        isMandatory: _bool(j['is_mandatory']),
        essOnly: _bool(j['ess_only']),
        sort: _int(j['sort']) ?? 0,
      );
  @override
  List<Object?> get props => [slug, name, isMandatory, essOnly, sort];
}

class EssDocument extends Equatable {
  const EssDocument({
    required this.id,
    required this.docType,
    required this.fileName,
    this.contentType,
    this.sizeBytes,
    this.remark,
    required this.status, // pending | verified | rejected
    this.verifiedByName,
    this.verifiedAt,
    this.rejectionReason,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String docType;
  final String fileName;
  final String? contentType;
  final int? sizeBytes;
  final String? remark;
  final String status;
  final String? verifiedByName;
  final DateTime? verifiedAt;
  final String? rejectionReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isVerified => status == 'verified';
  bool get isRejected => status == 'rejected';

  factory EssDocument.fromJson(Map<String, dynamic> j) => EssDocument(
        id: _str(j['id']) ?? '',
        docType: _str(j['doc_type']) ?? '',
        fileName: _str(j['file_name']) ?? '',
        contentType: _str(j['content_type']),
        sizeBytes: _int(j['size_bytes']),
        remark: _str(j['remark']),
        status: _str(j['status']) ?? 'pending',
        verifiedByName: _str(j['verified_by_name']),
        verifiedAt: _date(j['verified_at']),
        rejectionReason: _str(j['rejection_reason']),
        createdAt: _date(j['created_at']),
        updatedAt: _date(j['updated_at']),
      );
  @override
  List<Object?> get props =>
      [id, docType, fileName, status, rejectionReason, createdAt];
}

class DocumentPage extends Equatable {
  const DocumentPage({required this.types, required this.documents});
  final List<DocumentType> types;
  final List<EssDocument> documents;
  factory DocumentPage.fromJson(Map<String, dynamic> j) => DocumentPage(
        types: _maps(j['types'])
            .map(DocumentType.fromJson)
            .toList(growable: false),
        documents: _maps(j['documents'])
            .map(EssDocument.fromJson)
            .toList(growable: false),
      );
  @override
  List<Object?> get props => [types, documents];
}

class ChangeRequest extends Equatable {
  const ChangeRequest({
    required this.id,
    required this.field,
    this.oldValue,
    required this.newValue,
    required this.reason,
    required this.status,
    this.decidedByName,
    this.decidedAt,
    this.decisionNote,
    this.createdAt,
  });
  final String id;
  final String field; // date_of_birth | address | legal_name
  final String? oldValue;
  final String newValue;
  final String reason;
  final String status;
  final String? decidedByName;
  final DateTime? decidedAt;
  final String? decisionNote;
  final DateTime? createdAt;

  String get fieldLabel => switch (field) {
        'date_of_birth' => 'Date of birth',
        'address' => 'Address',
        'legal_name' => 'Legal name',
        _ => field,
      };

  factory ChangeRequest.fromJson(Map<String, dynamic> j) => ChangeRequest(
        id: _str(j['id']) ?? '',
        field: _str(j['field']) ?? '',
        oldValue: _str(j['old_value']),
        newValue: _str(j['new_value']) ?? '',
        reason: _str(j['reason']) ?? '',
        status: _str(j['status']) ?? 'pending',
        decidedByName: _str(j['decided_by_name']),
        decidedAt: _date(j['decided_at']),
        decisionNote: _str(j['decision_note']),
        createdAt: _date(j['created_at']),
      );
  @override
  List<Object?> get props => [id, field, status, newValue, createdAt];
}

class BankDetails extends Equatable {
  const BankDetails({
    required this.bankName,
    this.branchName,
    required this.accountNumber,
    required this.ifscCode,
    this.upiId,
    this.consentGivenAt,
    this.consentName,
    this.updatedByName,
    this.createdAt,
    this.updatedAt,
  });
  final String bankName;
  final String? branchName;
  final String accountNumber;
  final String ifscCode;
  final String? upiId;
  final DateTime? consentGivenAt;
  final String? consentName;
  final String? updatedByName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory BankDetails.fromJson(Map<String, dynamic> j) => BankDetails(
        bankName: _str(j['bank_name']) ?? '',
        branchName: _str(j['branch_name']),
        accountNumber: _str(j['account_number']) ?? '',
        ifscCode: _str(j['ifsc_code']) ?? '',
        upiId: _str(j['upi_id']),
        consentGivenAt: _date(j['consent_given_at']),
        consentName: _str(j['consent_name']),
        updatedByName: _str(j['updated_by_name']),
        createdAt: _date(j['created_at']),
        updatedAt: _date(j['updated_at']),
      );
  @override
  List<Object?> get props =>
      [bankName, accountNumber, ifscCode, upiId, consentGivenAt];
}

class IdCard extends Equatable {
  const IdCard({
    required this.fullName,
    this.employeeCode,
    this.designation,
    this.departmentName,
    this.branchName,
    this.photoUrl,
    this.verifyUrl,
  });
  final String fullName;
  final String? employeeCode;
  final String? designation;
  final String? departmentName;
  final String? branchName;
  final String? photoUrl;
  final String? verifyUrl;
  factory IdCard.fromJson(Map<String, dynamic> j) => IdCard(
        fullName: _str(j['full_name']) ?? '',
        employeeCode: _str(j['employee_code']),
        designation: _str(j['designation']),
        departmentName: _str(j['department_name']),
        branchName: _str(j['branch_name']),
        photoUrl: _str(j['photo_url']),
        verifyUrl: _str(j['verify_url']),
      );
  @override
  List<Object?> get props => [
        fullName,
        employeeCode,
        designation,
        departmentName,
        branchName,
        photoUrl
      ];
}

// ═══════════════════════════════════════════════════════════════════════════
// Phase 2D — leaders, faculty day, approval chains, short leave
// ═══════════════════════════════════════════════════════════════════════════

class LeadersOverview extends Equatable {
  const LeadersOverview({
    required this.headcount,
    required this.inCount,
    required this.doneCount,
    required this.notIn,
    required this.onLeave,
    required this.weekOff,
    required this.holiday,
    required this.offThisWeek,
    required this.pendingAttendance,
    required this.pendingLeave,
    required this.pendingTotal,
    this.oldestDays,
  });
  final int headcount;
  final int inCount;
  final int doneCount;
  final int notIn;
  final int onLeave;
  final int weekOff;
  final int holiday;
  final int offThisWeek;
  final int pendingAttendance;
  final int pendingLeave;
  final int pendingTotal;
  final int? oldestDays;

  factory LeadersOverview.fromJson(Map<String, dynamic> j) {
    final a = _map(j['attendance_today']) ?? const {};
    final p = _map(j['pending']) ?? const {};
    return LeadersOverview(
      headcount: _int(j['headcount']) ?? 0,
      inCount: _int(a['in']) ?? 0,
      doneCount: _int(a['done']) ?? 0,
      notIn: _int(a['not_in']) ?? 0,
      onLeave: _int(a['on_leave']) ?? 0,
      weekOff: _int(a['week_off']) ?? 0,
      holiday: _int(a['holiday']) ?? 0,
      offThisWeek: _int(j['off_this_week']) ?? 0,
      pendingAttendance: _int(p['attendance']) ?? 0,
      pendingLeave: _int(p['leave']) ?? 0,
      pendingTotal: _int(p['total']) ?? 0,
      oldestDays: _int(p['oldest_days']),
    );
  }
  @override
  List<Object?> get props => [
        headcount,
        inCount,
        notIn,
        onLeave,
        offThisWeek,
        pendingTotal,
        oldestDays
      ];
}

class FacultySession extends Equatable {
  const FacultySession({
    required this.id,
    required this.name,
    this.startTime,
    this.endTime,
    this.locationName,
    this.meetLink,
    required this.covered,
    required this.students,
    required this.marked,
  });
  final String id;
  final String name;
  final String? startTime;
  final String? endTime;
  final String? locationName;

  /// The Google Meet link for this class, when the server sends one (#57).
  final String? meetLink;
  final bool covered;
  final int students;
  final bool marked;
  factory FacultySession.fromJson(Map<String, dynamic> j) => FacultySession(
        id: _str(j['id']) ?? '',
        name: _str(j['name']) ?? '',
        startTime: _str(j['start_time']),
        endTime: _str(j['end_time']),
        locationName: _str(j['location_name']),
        meetLink: _str(j['meet_link'] ?? j['meetLink']),
        covered: _bool(j['covered']),
        students: _int(j['students']) ?? 0,
        marked: _bool(j['marked']),
      );
  @override
  List<Object?> get props => [
        id,
        name,
        startTime,
        endTime,
        locationName,
        meetLink,
        covered,
        students,
        marked
      ];
}

class FacultyDay extends Equatable {
  const FacultyDay({
    required this.date,
    required this.sessions,
    required this.pendingRemarks,
    required this.sessionsToday,
    required this.markedToday,
    required this.todayPercentage,
    required this.monthExpected,
    required this.monthMarked,
    required this.monthPercentage,
    required this.activeStudents,
    required this.totalStudents,
    required this.sessionsWithoutAttendance,
  });
  final String date;
  final List<FacultySession> sessions;
  final int pendingRemarks;
  final int sessionsToday;
  final int markedToday;
  final int todayPercentage;
  final int monthExpected;
  final int monthMarked;
  final int monthPercentage;
  final int activeStudents;
  final int totalStudents;
  final int sessionsWithoutAttendance;

  factory FacultyDay.fromJson(Map<String, dynamic> j) {
    final i = _map(j['indicators']) ?? const {};
    return FacultyDay(
      date: _str(j['date']) ?? '',
      sessions: _maps(j['sessions'])
          .map(FacultySession.fromJson)
          .toList(growable: false),
      pendingRemarks: _int(j['pending_remarks']) ?? 0,
      sessionsToday: _int(i['sessions_today']) ?? 0,
      markedToday: _int(i['marked_today']) ?? 0,
      todayPercentage: _int(i['today_percentage']) ?? 0,
      monthExpected: _int(i['month_expected']) ?? 0,
      monthMarked: _int(i['month_marked']) ?? 0,
      monthPercentage: _int(i['month_percentage']) ?? 0,
      activeStudents: _int(i['active_students']) ?? 0,
      totalStudents: _int(i['total_students']) ?? 0,
      sessionsWithoutAttendance: _int(i['sessions_without_attendance']) ?? 0,
    );
  }
  @override
  List<Object?> get props => [
        date,
        sessions,
        pendingRemarks,
        sessionsToday,
        markedToday,
        monthPercentage
      ];
}

/// One student on the ESS class roster (`GET /me/batches/{id}/roster`).
class ClassRosterStudent extends Equatable {
  const ClassRosterStudent({
    required this.id,
    this.fullName,
    this.admissionNumber,
    this.marked,
    this.absentReason,
    this.followUpComment,
    this.feeHold = false,
  });

  final String id;
  final String? fullName;
  final String? admissionNumber;

  /// `present`, `absent`, or null when the day has no row for this student.
  final String? marked;
  final String? absentReason;
  final String? followUpComment;

  /// The server's yes/no fee hold (`fee_hold: boolean`, the roster flag agreed
  /// in Scheduler_Backend#178). Today's roster does not send it, so a missing
  /// or non-boolean value reads as false. The app never works a hold out and
  /// never sees an amount or a date. Nothing shows it yet (#57 item 1).
  final bool feeHold;

  bool get isPresent => marked == 'present';
  bool get isAbsent => marked == 'absent';
  bool get isMarked => marked != null;

  factory ClassRosterStudent.fromJson(Map<String, dynamic> j) =>
      ClassRosterStudent(
        id: _str(j['id']) ?? '',
        fullName: _str(j['full_name']),
        admissionNumber: _str(j['admission_number']),
        marked: _str(j['marked']),
        absentReason: _str(j['absent_reason']),
        followUpComment: _str(j['follow_up_comment']),
        feeHold: _bool(j['fee_hold']),
      );

  @override
  List<Object?> get props => [
        id,
        fullName,
        admissionNumber,
        marked,
        absentReason,
        followUpComment,
        feeHold
      ];
}

/// `GET /me/batches/{id}/roster?date=` — the day and its lock state.
class ClassRoster extends Equatable {
  const ClassRoster({
    required this.batchId,
    required this.batchName,
    required this.date,
    required this.alreadyMarked,
    required this.canEdit,
    required this.students,
  });

  final String batchId;
  final String batchName;
  final String date;
  final bool alreadyMarked;
  final bool canEdit;
  final List<ClassRosterStudent> students;

  factory ClassRoster.fromJson(Map<String, dynamic> j) {
    final batch = _map(j['batch']) ?? const {};
    return ClassRoster(
      batchId: _str(batch['id']) ?? '',
      batchName: _str(batch['name']) ?? '',
      date: _str(j['date']) ?? '',
      alreadyMarked: _bool(j['already_marked']),
      canEdit: _bool(j['can_edit']),
      students: _maps(j['students'])
          .map(ClassRosterStudent.fromJson)
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props =>
      [batchId, batchName, date, alreadyMarked, canEdit, students];
}

class MeetAttendanceRow extends Equatable {
  const MeetAttendanceRow({
    required this.studentId,
    required this.name,
    this.admissionNumber,
    required this.present,
  });
  final String studentId, name;
  final String? admissionNumber;
  final bool present;

  MeetAttendanceRow copyWith({bool? present}) => MeetAttendanceRow(
      studentId: studentId,
      name: name,
      admissionNumber: admissionNumber,
      present: present ?? this.present);

  static MeetAttendanceRow? tryParse(Object? value) {
    final j = _map(value);
    if (j == null) return null;
    final id = _str(j['student_id'] ?? j['id']) ?? '';
    if (id.isEmpty) return null;
    return MeetAttendanceRow(
      studentId: id,
      name: _str(j['name'] ?? j['full_name']) ?? '',
      admissionNumber: _str(j['admission_number']),
      present: _bool(j['present']),
    );
  }

  @override
  List<Object?> get props => [studentId, name, admissionNumber, present];
}

class MeetAttendance extends Equatable {
  const MeetAttendance({required this.date, required this.rows});
  final String date;
  final List<MeetAttendanceRow> rows;

  static MeetAttendance fromJson(Map<String, dynamic> j) => MeetAttendance(
        date: _str(j['date']) ?? '',
        rows: [
          for (final r in _maps(j['students'] ?? j['rows']))
            if (MeetAttendanceRow.tryParse(r) case final row?) row,
        ],
      );

  @override
  List<Object?> get props => [date, rows];
}

class ApprovalChainEntry extends Equatable {
  const ApprovalChainEntry(
      {required this.employee, required this.mayDecide, required this.skipped});
  final WallPerson employee;
  final bool mayDecide;
  final String? skipped;
  factory ApprovalChainEntry.fromJson(Map<String, dynamic> j) =>
      ApprovalChainEntry(
        employee: WallPerson.fromJson(_map(j['employee']) ?? const {}),
        mayDecide: _bool(j['may_decide']),
        skipped: _str(j['skipped']),
      );
  @override
  List<Object?> get props => [employee, mayDecide, skipped];
}

class ApprovalChain extends Equatable {
  const ApprovalChain(
      {required this.request, required this.chain, required this.hrFallback});
  final EssRequest request;
  final List<ApprovalChainEntry> chain;
  final bool hrFallback;
  factory ApprovalChain.fromJson(Map<String, dynamic> j) => ApprovalChain(
        request: EssRequest.fromJson(_map(j['request']) ?? const {}),
        chain: _maps(j['chain'])
            .map(ApprovalChainEntry.fromJson)
            .toList(growable: false),
        hrFallback: _bool(j['hr_fallback']),
      );
  @override
  List<Object?> get props => [request, chain, hrFallback];
}

// ═══════════════════════════════════════════════════════════════════════════
// HR desk — request limits, change requests, documents, bank read
// ═══════════════════════════════════════════════════════════════════════════

class RequestLimit extends Equatable {
  const RequestLimit(
      {required this.type,
      this.limitCount,
      this.limitMinutes,
      this.updatedByName,
      this.updatedAt});
  final String type;
  final int? limitCount;
  final int? limitMinutes;
  final String? updatedByName;
  final DateTime? updatedAt;

  String get label => switch (type) {
        'on_duty' => 'On duty',
        'fix_a_day' => 'Fix a day',
        'excuse_late' => 'Excuse a late',
        'leave_cl' => 'Casual leave',
        'leave_lwp' => 'Leave without pay',
        'short_leave' => 'Short leave (minutes)',
        'wfh' => 'Work from home',
        _ => type,
      };

  /// Excuse-late / short-leave: switched off, so HR has no limit to edit.
  bool get isSwitchedOff => switchedOffRequestTypes.contains(type);

  factory RequestLimit.fromJson(Map<String, dynamic> j) => RequestLimit(
        type: _str(j['type']) ?? '',
        limitCount: _int(j['limit_count']),
        limitMinutes: _int(j['limit_minutes']),
        updatedByName: _str(j['updated_by_name']),
        updatedAt: _date(j['updated_at']),
      );
  @override
  List<Object?> get props => [type, limitCount, limitMinutes, updatedByName];
}

class WallReport extends Equatable {
  const WallReport({
    required this.id,
    required this.target,
    this.postId,
    this.commentId,
    this.targetPreview,
    required this.targetDeleted,
    required this.targetHidden,
    this.reporter,
    required this.reason,
    this.detail,
    required this.status,
    this.resolvedByName,
    this.resolutionNote,
    this.createdAt,
  });
  final String id;
  final String target; // post | comment
  final String? postId;
  final String? commentId;
  final String? targetPreview;
  final bool targetDeleted;
  final bool targetHidden;
  final WallPerson? reporter;
  final String reason;
  final String? detail;
  final String status;
  final String? resolvedByName;
  final String? resolutionNote;
  final DateTime? createdAt;
  factory WallReport.fromJson(Map<String, dynamic> j) => WallReport(
        id: _str(j['id']) ?? '',
        target: _str(j['target']) ?? 'post',
        postId: _str(j['post_id']),
        commentId: _str(j['comment_id']),
        targetPreview: _str(j['target_preview']),
        targetDeleted: _bool(j['target_deleted']),
        targetHidden: _bool(j['target_hidden']),
        reporter: _map(j['reporter']) == null
            ? null
            : WallPerson.fromJson(_map(j['reporter'])!),
        reason: _str(j['reason']) ?? '',
        detail: _str(j['detail']),
        status: _str(j['status']) ?? 'open',
        resolvedByName: _str(j['resolved_by_name']),
        resolutionNote: _str(j['resolution_note']),
        createdAt: _date(j['created_at']),
      );
  @override
  List<Object?> get props => [id, target, status, reason, targetHidden];
}

class ModerationEntry extends Equatable {
  const ModerationEntry(
      {required this.id,
      this.at,
      this.actorName,
      required this.action,
      this.details = const {}});
  final String id;
  final DateTime? at;
  final String? actorName;
  final String action;
  final Map<String, dynamic> details;
  factory ModerationEntry.fromJson(Map<String, dynamic> j) => ModerationEntry(
        id: _str(j['id']) ?? '',
        at: _date(j['at']),
        actorName: _str(j['actor_name']),
        action: _str(j['action']) ?? '',
        details: _map(j['details']) ?? const {},
      );
  @override
  List<Object?> get props => [id, at, actorName, action];
}

/// One in-app feedback item's kind (#151).
enum AppFeedbackKind {
  bug,
  suggestion,
  other;

  String get wire => name;

  static AppFeedbackKind fromWire(String? value) => switch (value) {
        'suggestion' => AppFeedbackKind.suggestion,
        'other' => AppFeedbackKind.other,
        _ => AppFeedbackKind.bug,
      };

  String get label => switch (this) {
        AppFeedbackKind.bug => 'Bug',
        AppFeedbackKind.suggestion => 'Suggestion',
        AppFeedbackKind.other => 'Other',
      };
}

/// The context the app attaches to one item (#151). Every field is optional.
class AppFeedbackContext extends Equatable {
  const AppFeedbackContext({
    this.screen,
    this.appVersion,
    this.buildNumber,
    this.platform,
    this.osVersion,
    this.deviceModel,
  });

  final String? screen;
  final String? appVersion;
  final String? buildNumber;
  final String? platform;
  final String? osVersion;
  final String? deviceModel;

  Map<String, dynamic> toJson() => {
        if (screen != null && screen!.isNotEmpty) 'screen': screen,
        if (appVersion != null && appVersion!.isNotEmpty)
          'app_version': appVersion,
        if (buildNumber != null && buildNumber!.isNotEmpty)
          'build_number': buildNumber,
        if (platform != null && platform!.isNotEmpty) 'platform': platform,
        if (osVersion != null && osVersion!.isNotEmpty) 'os_version': osVersion,
        if (deviceModel != null && deviceModel!.isNotEmpty)
          'device_model': deviceModel,
      };

  factory AppFeedbackContext.fromJson(Map<String, dynamic> j) =>
      AppFeedbackContext(
        screen: _str(j['screen']),
        appVersion: _str(j['app_version']),
        buildNumber: _str(j['build_number']),
        platform: _str(j['platform']),
        osVersion: _str(j['os_version']),
        deviceModel: _str(j['device_model']),
      );

  String get summary => [
        if (screen != null && screen!.isNotEmpty) screen,
        if (appVersion != null && appVersion!.isNotEmpty) 'v$appVersion',
        if (osVersion != null && osVersion!.isNotEmpty) osVersion,
        if (deviceModel != null && deviceModel!.isNotEmpty) deviceModel,
      ].join(' · ');

  @override
  List<Object?> get props =>
      [screen, appVersion, buildNumber, platform, osVersion, deviceModel];
}

/// The receipt of a sent item.
class AppFeedbackReceipt extends Equatable {
  const AppFeedbackReceipt({
    required this.id,
    required this.kind,
    required this.hasScreenshot,
    this.createdAt,
  });

  final String id;
  final AppFeedbackKind kind;
  final bool hasScreenshot;
  final DateTime? createdAt;

  factory AppFeedbackReceipt.fromJson(Map<String, dynamic> j) =>
      AppFeedbackReceipt(
        id: _str(j['id']) ?? '',
        kind: AppFeedbackKind.fromWire(_str(j['kind'])),
        hasScreenshot: _bool(j['has_screenshot']),
        createdAt: _date(j['created_at']),
      );

  @override
  List<Object?> get props => [id, kind, hasScreenshot, createdAt];
}

/// One item in the super admins' list (#151).
class AppFeedbackEntry extends Equatable {
  const AppFeedbackEntry({
    required this.id,
    required this.kind,
    required this.message,
    required this.context,
    required this.hasScreenshot,
    this.createdAt,
    this.employeeId,
    this.employeeName,
    this.employeeCode,
  });

  final String id;
  final AppFeedbackKind kind;
  final String message;
  final AppFeedbackContext context;
  final bool hasScreenshot;
  final DateTime? createdAt;
  final String? employeeId;
  final String? employeeName;
  final String? employeeCode;

  factory AppFeedbackEntry.fromJson(Map<String, dynamic> j) {
    final employee = _map(j['employee']) ?? const {};
    return AppFeedbackEntry(
      id: _str(j['id']) ?? '',
      kind: AppFeedbackKind.fromWire(_str(j['kind'])),
      message: _str(j['message']) ?? '',
      context: AppFeedbackContext.fromJson(
          _map(j['context']) ?? const <String, dynamic>{}),
      hasScreenshot: _bool(j['has_screenshot']),
      createdAt: _date(j['created_at']),
      employeeId: _str(employee['id']),
      employeeName: _str(employee['full_name']),
      employeeCode: _str(employee['employee_code']),
    );
  }

  @override
  List<Object?> get props => [
        id,
        kind,
        message,
        context,
        hasScreenshot,
        createdAt,
        employeeId,
        employeeName,
        employeeCode,
      ];
}

class AppFeedbackPage extends Equatable {
  const AppFeedbackPage({required this.items, this.nextBefore});

  final List<AppFeedbackEntry> items;
  final String? nextBefore;

  factory AppFeedbackPage.fromJson(Map<String, dynamic> j) => AppFeedbackPage(
        items: [
          for (final row
              in (j['feedback'] is List ? j['feedback'] as List : const []))
            AppFeedbackEntry.fromJson(_map(row) ?? const <String, dynamic>{}),
        ],
        nextBefore: _str(j['next_before']),
      );

  @override
  List<Object?> get props => [items, nextBefore];
}

/// A 5-minute signed link to one item's screenshot.
class AppFeedbackScreenshot extends Equatable {
  const AppFeedbackScreenshot({
    required this.url,
    required this.name,
    required this.contentType,
    required this.expiresIn,
  });

  final String url;
  final String name;
  final String contentType;
  final int expiresIn;

  factory AppFeedbackScreenshot.fromJson(Map<String, dynamic> j) {
    final file = _map(j['file']) ?? const {};
    return AppFeedbackScreenshot(
      url: _str(file['url']) ?? '',
      name: _str(file['name']) ?? '',
      contentType: _str(file['content_type']) ?? 'image/png',
      expiresIn: _int(file['expires_in']) ?? 300,
    );
  }

  @override
  List<Object?> get props => [url, name, contentType, expiresIn];
}
