import 'package:core_network/core_network.dart';
import 'package:equatable/equatable.dart';

/// The Sales CRM in the Team app (team_app #51). The shapes come from the
/// Scheduler's `contracts/crm.openapi.yaml`; no phone number is kept except
/// the one returned by a start-call reply, which is passed straight to the
/// dialer and never stored here.
enum CrmBucket {
  all('all', 'All'),
  uncontacted('uncontacted', 'Not called'),
  inProgress('in_progress', 'In progress'),
  followUp('follow_up', 'Follow-ups'),
  notConnected('not_connected', 'Not connected');

  const CrmBucket(this.wire, this.label);

  final String wire;
  final String label;
}

enum CrmStageKind {
  open,
  notConnected,
  inProgress,
  converted,
  lost;

  static CrmStageKind parse(Object? value) => switch (value) {
        'not_connected' => CrmStageKind.notConnected,
        'in_progress' => CrmStageKind.inProgress,
        'converted' => CrmStageKind.converted,
        'lost' => CrmStageKind.lost,
        _ => CrmStageKind.open,
      };

  bool get isFinal =>
      this == CrmStageKind.converted || this == CrmStageKind.lost;
}

class CrmUserRef extends Equatable {
  const CrmUserRef({required this.userId, required this.name});

  final String userId;
  final String name;

  static CrmUserRef? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['user_id'];
    if (id is! String || id.isEmpty) return null;
    return CrmUserRef(
        userId: id, name: (value['name'] ?? 'Unknown').toString());
  }

  @override
  List<Object?> get props => [userId, name];
}

class CrmTag extends Equatable {
  const CrmTag({required this.id, required this.name});

  final int id;
  final String name;

  static CrmTag? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    return CrmTag(id: id, name: (value['name'] ?? '').toString());
  }

  @override
  List<Object?> get props => [id, name];
}

class CrmStage extends Equatable {
  const CrmStage({
    required this.id,
    required this.name,
    required this.kind,
    required this.position,
    required this.tags,
  });

  final int id;
  final String name;
  final CrmStageKind kind;
  final int position;
  final List<CrmTag> tags;

  bool get isFinal => kind.isFinal;

  static CrmStage? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    return CrmStage(
      id: id,
      name: (value['name'] ?? '').toString(),
      kind: CrmStageKind.parse(value['kind']),
      position: _int(value['position']) ?? 0,
      tags: [
        for (final tag in (value['tags'] as List? ?? const []))
          if (CrmTag.tryParse(tag) case final parsed?) parsed,
      ],
    );
  }

  @override
  List<Object?> get props => [id, name, kind, position, tags];
}

class CrmCampaign extends Equatable {
  const CrmCampaign({
    required this.id,
    required this.name,
    required this.priority,
    required this.distribution,
    required this.paused,
  });

  final int id;
  final String name;
  final int priority;
  final String distribution;
  final bool paused;

  static CrmCampaign? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    return CrmCampaign(
      id: id,
      name: (value['name'] ?? '').toString(),
      priority: _int(value['priority']) ?? 0,
      distribution: (value['distribution'] ?? '').toString(),
      paused: value['paused'] == true,
    );
  }

  @override
  List<Object?> get props => [id, name, priority, distribution, paused];
}

class CrmProperty extends Equatable {
  const CrmProperty({
    required this.key,
    required this.label,
    required this.type,
    required this.position,
  });

  final String key;
  final String label;
  final String type;
  final int position;

  static CrmProperty? tryParse(Object? value) {
    if (value is! Map) return null;
    final key = value['key'];
    if (key is! String || key.isEmpty) return null;
    return CrmProperty(
      key: key,
      label: (value['label'] ?? key).toString(),
      type: (value['type'] ?? 'text').toString(),
      position: _int(value['position']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [key, label, type, position];
}

class CrmReason extends Equatable {
  const CrmReason({
    required this.code,
    required this.label,
    required this.retries,
    required this.gapMinutes,
    required this.closesAtOnce,
  });

  final String code;
  final String label;
  final int retries;
  final int gapMinutes;
  final bool closesAtOnce;

  static CrmReason? tryParse(Object? value) {
    if (value is! Map) return null;
    final code = value['code'];
    if (code is! String || code.isEmpty) return null;
    return CrmReason(
      code: code,
      label: (value['label'] ?? code).toString(),
      retries: _int(value['retries']) ?? 0,
      gapMinutes: _int(value['gap_minutes']) ?? 0,
      closesAtOnce: value['closes_at_once'] == true,
    );
  }

  @override
  List<Object?> get props => [code, label, retries, gapMinutes, closesAtOnce];
}

class CrmFollowupPreset extends Equatable {
  const CrmFollowupPreset({required this.code, required this.minutes});

  final String code;
  final int minutes;

  String get label => switch (code) {
        '1h' => '1 hour',
        '6h' => '6 hours',
        '1d' => '1 day',
        _ => code,
      };

  static CrmFollowupPreset? tryParse(Object? value) {
    if (value is! Map) return null;
    final code = value['code'];
    if (code is! String || code.isEmpty) return null;
    return CrmFollowupPreset(code: code, minutes: _int(value['minutes']) ?? 0);
  }

  @override
  List<Object?> get props => [code, minutes];
}

class CrmSetup extends Equatable {
  const CrmSetup({
    required this.pipelineId,
    required this.pipelineName,
    required this.stages,
    required this.moves,
    required this.campaigns,
    required this.properties,
    required this.reasons,
    required this.followupPresets,
    required this.webCallMode,
    required this.autoDialDefault,
    required this.formAlertMinutes,
  });

  final int pipelineId;
  final String pipelineName;
  final List<CrmStage> stages;
  final List<({int from, int to})> moves;
  final List<CrmCampaign> campaigns;
  final List<CrmProperty> properties;
  final List<CrmReason> reasons;
  final List<CrmFollowupPreset> followupPresets;
  final String webCallMode;
  final bool autoDialDefault;
  final int formAlertMinutes;

  CrmStage? stage(int id) {
    for (final s in stages) {
      if (s.id == id) return s;
    }
    return null;
  }

  CrmReason? reason(String code) {
    for (final r in reasons) {
      if (r.code == code) return r;
    }
    return null;
  }

  CrmFollowupPreset? preset(String code) {
    for (final p in followupPresets) {
      if (p.code == code) return p;
    }
    return null;
  }

  /// The stages the server allows after [fromStageId]. The lead's current
  /// stage is always offered, so a disposition can keep it unchanged.
  List<CrmStage> nextStages(int fromStageId) {
    final allowed = <int>{fromStageId};
    for (final move in moves) {
      if (move.from == fromStageId) allowed.add(move.to);
    }
    return [
      for (final stage in stages)
        if (allowed.contains(stage.id)) stage,
    ];
  }

  /// Every stage a connected call may be disposed to (team_app #160): all the
  /// pipeline's stages except Not connected, by position. The lead's current
  /// stage stays in the list when the setup carries it. The not-connected
  /// branch never reads this.
  List<CrmStage> connectedStages(int currentStageId) {
    final allowed = [
      for (final stage in stages)
        if (stage.kind != CrmStageKind.notConnected) stage,
    ];
    final current = stage(currentStageId);
    if (current != null &&
        current.kind != CrmStageKind.notConnected &&
        !allowed.any((stage) => stage.id == current.id)) {
      allowed.add(current);
    }
    allowed.sort((a, b) => a.position.compareTo(b.position));
    return allowed;
  }

  static CrmSetup fromJson(Map<String, dynamic> json) {
    final stages = [
      for (final s in (json['stages'] as List? ?? const []))
        if (CrmStage.tryParse(s) case final parsed?) parsed,
    ];
    final moves = [
      for (final m in (json['moves'] as List? ?? const []))
        if (m is Map)
          if ((_int(m['from_stage_id']), _int(m['to_stage_id']))
              case (final int from, final int to))
            (from: from, to: to),
    ];
    final settings = json['settings'] is Map
        ? (json['settings'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final pipeline = json['pipeline'] is Map
        ? (json['pipeline'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return CrmSetup(
      pipelineId: _int(pipeline['id']) ?? 0,
      pipelineName: (pipeline['name'] ?? 'Sales').toString(),
      stages: stages,
      moves: moves,
      campaigns: [
        for (final c in (json['campaigns'] as List? ?? const []))
          if (CrmCampaign.tryParse(c) case final parsed?) parsed,
      ],
      properties: [
        for (final p in (json['properties'] as List? ?? const []))
          if (CrmProperty.tryParse(p) case final parsed?) parsed,
      ],
      reasons: [
        for (final r in (json['not_connected_reasons'] as List? ?? const []))
          if (CrmReason.tryParse(r) case final parsed?) parsed,
      ],
      followupPresets: [
        for (final p in (json['followup_presets'] as List? ?? const []))
          if (CrmFollowupPreset.tryParse(p) case final parsed?) parsed,
      ],
      webCallMode: (settings['web_call_mode'] ?? 'push').toString(),
      autoDialDefault: settings['auto_dial_default'] == true,
      formAlertMinutes: _int(settings['form_alert_minutes']) ?? 10,
    );
  }

  @override
  List<Object?> get props => [
        pipelineId,
        pipelineName,
        stages,
        moves,
        campaigns,
        properties,
        reasons,
        followupPresets,
        webCallMode,
        autoDialDefault,
        formAlertMinutes,
      ];
}

class CrmMe extends Equatable {
  const CrmMe({
    required this.userId,
    required this.name,
    required this.level,
    required this.capabilities,
    required this.allCampaigns,
    required this.onBreak,
    required this.openCallId,
  });

  final String userId;
  final String name;
  final String level;
  final Set<String> capabilities;
  final bool allCampaigns;
  final bool onBreak;
  final int? openCallId;

  bool can(String capability) => capabilities.contains(capability);

  static CrmMe fromJson(Map<String, dynamic> json) {
    final scope = json['scope'] is Map
        ? (json['scope'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final state = json['state'] is Map
        ? (json['state'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return CrmMe(
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      level: (json['level'] ?? 'counsellor').toString(),
      capabilities: {
        for (final c in (json['capabilities'] as List? ?? const []))
          c.toString(),
      },
      allCampaigns: scope['all'] == true,
      onBreak: state['on_break'] == true,
      openCallId: _int(state['open_call_id']),
    );
  }

  @override
  List<Object?> get props =>
      [userId, name, level, capabilities, allCampaigns, onBreak, openCallId];
}

/// The CRM tabs the Sales page may list (contract 0.39.0, `SalesModule.tabs`).
/// Management (`dashboard`) and the audit trail (`audit`) stay on the web; the
/// parser keeps them but the app's hub has no entry for them.
const Set<String> crmModuleTabNames = {
  'dashboard',
  'dialer',
  'calendar',
  'leads',
  'live_calls',
  'campaigns',
  'uploads',
  'reports',
  'whatsapp',
  'settings',
  'quiz_me',
  'quiz_questions',
  'quiz_results',
  'performance',
  'training',
  'skill_tests',
  'audit',
  'winback',
};

/// The person's CRM tab list, from `GET /api/crm/module` (team_app #161,
/// contract 0.39.0 `SalesModule`). The server decides access: [enabled] is the
/// CRM switch for this person, [tabs] is what the Sales page may show, and
/// [level] is the CRM level (never used to decide access in the app).
class CrmModule extends Equatable {
  const CrmModule({
    required this.enabled,
    required this.level,
    required this.winbackVisible,
    required this.winbackCanManage,
    required this.tabs,
    required this.defaultTab,
  });

  final bool enabled;

  /// `counsellor|team_leader|sales_manager|sales_hod|admin`, or null when the
  /// CRM switch is closed for this person.
  final String? level;
  final bool winbackVisible;
  final bool winbackCanManage;

  /// The tabs in the server's order, with unknown names dropped.
  final List<String> tabs;
  final String? defaultTab;

  bool hasTab(String tab) => tabs.contains(tab);

  /// The reply, or null when it is not the documented `SalesModule`.
  static CrmModule? tryParse(Object? value) {
    if (value is! Map) return null;
    final crm = value['crm'];
    final winback = value['winback'];
    final tabs = value['tabs'];
    if (crm is! Map || winback is! Map || tabs is! List) return null;
    final enabled = crm['enabled'];
    final level = crm['level'];
    final visible = winback['visible'];
    final canManage = winback['can_manage'];
    if (enabled is! bool ||
        (level != null && level is! String) ||
        visible is! bool ||
        canManage is! bool) {
      return null;
    }
    return CrmModule(
      enabled: enabled,
      level: level as String?,
      winbackVisible: visible,
      winbackCanManage: canManage,
      tabs: [
        for (final tab in tabs)
          if (tab is String && crmModuleTabNames.contains(tab)) tab,
      ],
      defaultTab: value['default_tab'] is String
          ? value['default_tab'] as String
          : null,
    );
  }

  @override
  List<Object?> get props => [
        enabled,
        level,
        winbackVisible,
        winbackCanManage,
        tabs,
        defaultTab,
      ];
}

class CrmOpenCall extends Equatable {
  const CrmOpenCall({
    required this.callId,
    required this.leadId,
    required this.leadName,
    required this.startedAt,
  });

  final int callId;
  final int leadId;
  final String leadName;
  final DateTime? startedAt;

  static CrmOpenCall? tryParse(Object? value) {
    if (value is! Map) return null;
    final callId = _int(value['call_id']);
    final leadId = _int(value['lead_id']);
    if (callId == null || leadId == null) return null;
    return CrmOpenCall(
      callId: callId,
      leadId: leadId,
      leadName: (value['lead_name'] ?? 'Lead').toString(),
      startedAt: _date(value['started_at']),
    );
  }

  @override
  List<Object?> get props => [callId, leadId, leadName, startedAt];
}

class CrmHome extends Equatable {
  const CrmHome({
    required this.followupsDueToday,
    required this.missed,
    required this.callbacksWaiting,
    required this.openCall,
    required this.onBreak,
    required this.autoDial,
    this.newLeads = 0,
    this.callbacks = const [],
    this.queue = const [],
    this.today,
    this.access,
    this.level,
    this.unallocated,
  });

  final int followupsDueToday;
  final int missed;
  final int callbacksWaiting;
  final CrmOpenCall? openCall;
  final bool onBreak;
  final bool autoDial;

  /// Pack 01 home: the fourth count, the waiting callbacks, the next leads,
  /// today's numbers and the caller's punch state.
  final int newLeads;
  final List<CrmCallback> callbacks;
  final List<CrmLeadSummary> queue;
  final CrmToday? today;
  final CrmAccess? access;
  final String? level;
  final int? unallocated;

  CrmHome copyWith({bool? onBreak, bool? autoDial, CrmOpenCall? openCall}) =>
      CrmHome(
        followupsDueToday: followupsDueToday,
        missed: missed,
        callbacksWaiting: callbacksWaiting,
        openCall: openCall ?? this.openCall,
        onBreak: onBreak ?? this.onBreak,
        autoDial: autoDial ?? this.autoDial,
        newLeads: newLeads,
        callbacks: callbacks,
        queue: queue,
        today: today,
        access: access,
        level: level,
        unallocated: unallocated,
      );

  static CrmHome fromJson(Map<String, dynamic> json) {
    final counts = json['counts'] is Map
        ? (json['counts'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return CrmHome(
      followupsDueToday: _int(counts['followups_due_today']) ?? 0,
      missed: _int(counts['missed']) ?? 0,
      callbacksWaiting: _int(counts['callbacks_waiting']) ?? 0,
      newLeads: _int(counts['new_leads']) ?? 0,
      openCall: CrmOpenCall.tryParse(json['open_call']),
      onBreak: json['on_break'] == true,
      autoDial: json['auto_dial'] == true,
      callbacks: [
        for (final c in (json['callbacks'] as List? ?? const []))
          if (CrmCallback.tryParse(c) case final callback?) callback,
      ],
      queue: [
        for (final q in (json['queue'] as List? ?? const []))
          if (CrmLeadSummary.tryParse(q) case final lead?) lead,
      ],
      today: CrmToday.tryParse(json['today']),
      access: CrmAccess.tryParse(json['access']),
      level: json['level']?.toString(),
      unallocated: _int(json['unallocated']),
    );
  }

  @override
  List<Object?> get props => [
        followupsDueToday,
        missed,
        callbacksWaiting,
        openCall,
        onBreak,
        autoDial,
        newLeads,
        callbacks,
        queue,
        today,
        access,
        level,
        unallocated,
      ];
}

/// One waiting callback (Pack 01 home N04/N05).
class CrmCallback extends Equatable {
  const CrmCallback({
    required this.id,
    required this.leadId,
    required this.leadName,
    required this.receivedAt,
    required this.reason,
  });

  final int id, leadId;
  final String leadName, reason;
  final DateTime? receivedAt;

  static CrmCallback? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    final leadId = _int(value['lead_id']);
    if (id == null || leadId == null) return null;
    return CrmCallback(
      id: id,
      leadId: leadId,
      leadName: (value['lead_name'] ?? 'Lead').toString(),
      receivedAt: _date(value['received_at']),
      reason: (value['reason'] ?? 'Callback waiting').toString(),
    );
  }

  @override
  List<Object?> get props => [id, leadId, leadName, receivedAt, reason];
}

/// The home's "Today so far" numbers (Pack 01 home N09).
class CrmToday extends Equatable {
  const CrmToday({
    required this.calls,
    required this.connected,
    required this.avgFormSeconds,
    required this.converted,
  });

  final int calls, connected, avgFormSeconds, converted;

  static CrmToday? tryParse(Object? value) {
    if (value is! Map) return null;
    return CrmToday(
      calls: _int(value['calls']) ?? 0,
      connected: _int(value['connected']) ?? 0,
      avgFormSeconds: _int(value['avg_form_seconds']) ?? 0,
      converted: _int(value['converted']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [calls, connected, avgFormSeconds, converted];
}

/// The caller's punch state on the home (Pack 01 home N07).
class CrmAccess extends Equatable {
  const CrmAccess({
    required this.punchedIn,
    required this.onShift,
    required this.shift,
    required this.nextAction,
  });

  final bool punchedIn, onShift;
  final String? shift;
  final String nextAction;

  bool get needsPunch => nextAction == 'punch_in';

  static CrmAccess? tryParse(Object? value) {
    if (value is! Map) return null;
    return CrmAccess(
      punchedIn: value['punched_in'] == true,
      onShift: value['on_shift'] == true,
      shift: value['shift']?.toString(),
      nextAction: (value['next_action'] ?? '').toString(),
    );
  }

  @override
  List<Object?> get props => [punchedIn, onShift, shift, nextAction];
}

/// The Add-lead live duplicate check (Pack 01 add lead).
class CrmDuplicateCheck extends Equatable {
  const CrmDuplicateCheck({
    required this.exists,
    required this.match,
    required this.reason,
  });

  final bool exists;
  final CrmLeadSummary? match;
  final String? reason;

  static CrmDuplicateCheck fromJson(Map<String, dynamic> json) =>
      CrmDuplicateCheck(
        exists: json['exists'] == true,
        match: CrmLeadSummary.tryParse(json['match']),
        reason: json['reason']?.toString(),
      );

  @override
  List<Object?> get props => [exists, match, reason];
}

/// One inbound call row (Pack 01 live calls).
class CrmInboundCall extends Equatable {
  const CrmInboundCall({
    required this.id,
    required this.leadId,
    required this.callerMasked,
    required this.receivedAt,
    required this.status,
    required this.routedTo,
    required this.routedAt,
    required this.calledBack,
    required this.repeatCount,
    required this.reroutes,
  });

  final int id;
  final int? leadId;
  final String? callerMasked;
  final DateTime? receivedAt, routedAt;
  final String status;
  final CrmUserRef? routedTo;
  final bool calledBack;
  final int repeatCount, reroutes;

  static CrmInboundCall? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    return CrmInboundCall(
      id: id,
      leadId: _int(value['lead_id']),
      callerMasked: value['caller_masked']?.toString(),
      receivedAt: _date(value['received_at']),
      routedAt: _date(value['routed_at']),
      status: (value['status'] ?? '').toString(),
      routedTo: CrmUserRef.tryParse(value['routed_to']),
      calledBack: value['called_back'] == true,
      repeatCount: _int(value['repeat_count']) ?? 0,
      reroutes: _int(value['reroutes']) ?? 0,
    );
  }

  @override
  List<Object?> get props => [
        id,
        leadId,
        callerMasked,
        receivedAt,
        routedAt,
        status,
        routedTo,
        calledBack,
        repeatCount,
        reroutes,
      ];
}

/// One person a lead can be given to (`GET /crm/reassign/people`, Scheduler
/// CRM contract 0.53.0). KP, 3 Dec 2026: "everyone can reassign to everyone";
/// every level reads this list.
class CrmReassignPerson extends Equatable {
  const CrmReassignPerson({
    required this.userId,
    required this.name,
    required this.level,
  });

  final String userId, name, level;

  /// The level in the words the web CRM uses.
  String get levelLabel => switch (level) {
        'counsellor' => 'Caller',
        'team_leader' => 'Team Lead',
        'sales_manager' => 'Branch Manager',
        'sales_hod' => 'Sales Head',
        'admin' => 'CEO / Admin',
        _ => level.replaceAll('_', ' '),
      };

  static CrmReassignPerson? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['user_id'];
    if (id is! String || id.isEmpty) return null;
    return CrmReassignPerson(
      userId: id,
      name: (value['name'] ?? 'Unknown').toString(),
      level: (value['level'] ?? 'counsellor').toString(),
    );
  }

  @override
  List<Object?> get props => [userId, name, level];
}

/// One person in the calling room (Pack 01 TL home).
class CrmTeamPerson extends Equatable {
  const CrmTeamPerson({
    required this.userId,
    required this.name,
    required this.state,
    required this.busySince,
    required this.busyLeadId,
    required this.inboundEnabled,
    required this.lastAllottedAt,
  });

  final String userId, name, state;
  final DateTime? busySince, lastAllottedAt;
  final int? busyLeadId;
  final bool inboundEnabled;

  static CrmTeamPerson? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['user_id'];
    if (id is! String || id.isEmpty) return null;
    return CrmTeamPerson(
      userId: id,
      name: (value['name'] ?? 'Unknown').toString(),
      state: (value['state'] ?? 'punched_out').toString(),
      busySince: _date(value['busy_since']),
      busyLeadId: _int(value['busy_lead_id']),
      inboundEnabled: value['inbound_enabled'] != false,
      lastAllottedAt: _date(value['last_allotted_at']),
    );
  }

  @override
  List<Object?> get props => [
        userId,
        name,
        state,
        busySince,
        busyLeadId,
        inboundEnabled,
        lastAllottedAt,
      ];
}

class CrmLeadSummary extends Equatable {
  const CrmLeadSummary({
    required this.id,
    required this.name,
    required this.phoneMasked,
    required this.campaignName,
    required this.stageId,
    required this.stageName,
    required this.stageKind,
    required this.tagName,
    required this.ownerId,
    required this.ownerName,
    required this.status,
    required this.nextFollowupAt,
    required this.attempts,
    required this.lastContactAt,
    required this.latestRemark,
    required this.source,
  });

  final int id;
  final String name;
  final String phoneMasked;
  final String campaignName;
  final int stageId;
  final String stageName;
  final CrmStageKind stageKind;
  final String? tagName;
  final String? ownerId;
  final String? ownerName;
  final String status;
  final DateTime? nextFollowupAt;
  final int attempts;
  final DateTime? lastContactAt;
  final String? latestRemark;
  final String source;

  bool get overdue =>
      nextFollowupAt != null && nextFollowupAt!.isBefore(DateTime.now());

  static CrmLeadSummary? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    final campaign = value['campaign'] is Map
        ? (value['campaign'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final stage = value['stage'] is Map
        ? (value['stage'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final owner = CrmUserRef.tryParse(value['owner']);
    final tag = CrmTag.tryParse(value['tag']);
    return CrmLeadSummary(
      id: id,
      name: (value['name'] ?? 'Lead').toString(),
      phoneMasked: (value['phone_masked'] ?? '').toString(),
      campaignName: (campaign['name'] ?? '').toString(),
      stageId: _int(stage['id']) ?? 0,
      stageName: (stage['name'] ?? '').toString(),
      stageKind: CrmStageKind.parse(stage['kind']),
      tagName: tag?.name,
      ownerId: owner?.userId,
      ownerName: owner?.name,
      status: (value['status'] ?? '').toString(),
      nextFollowupAt: _date(value['next_followup_at']),
      attempts: _int(value['attempts']) ?? 0,
      lastContactAt: _date(value['last_contact_at']),
      latestRemark: value['latest_remark']?.toString(),
      source: (value['source'] ?? '').toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
        name,
        phoneMasked,
        campaignName,
        stageId,
        stageName,
        stageKind,
        tagName,
        ownerId,
        ownerName,
        status,
        nextFollowupAt,
        attempts,
        lastContactAt,
        latestRemark,
        source,
      ];
}

class CrmLeadDetail extends Equatable {
  const CrmLeadDetail({
    required this.summary,
    required this.altPhoneMasked,
    required this.properties,
    required this.createdAt,
    required this.assignedAt,
    required this.whatsappOptOut,
    required this.referrerLeadId,
    required this.openCallId,
  });

  final CrmLeadSummary summary;
  final String? altPhoneMasked;
  final Map<String, String> properties;
  final DateTime? createdAt;
  final DateTime? assignedAt;
  final bool whatsappOptOut;
  final int? referrerLeadId;
  final int? openCallId;

  int get id => summary.id;

  static CrmLeadDetail? tryParse(Object? value) {
    final summary = CrmLeadSummary.tryParse(value);
    if (summary == null || value is! Map) return null;
    final rawProps = value['props'];
    return CrmLeadDetail(
      summary: summary,
      altPhoneMasked: value['alt_phone_masked']?.toString(),
      properties: {
        if (rawProps is Map)
          for (final entry in rawProps.entries)
            entry.key.toString(): entry.value?.toString() ?? '',
      },
      createdAt: _date(value['created_at']),
      assignedAt: _date(value['assigned_at']),
      whatsappOptOut: value['whatsapp_opt_out'] == true,
      referrerLeadId: _int(value['referrer_lead_id']),
      openCallId: _int(value['open_call_id']),
    );
  }

  @override
  List<Object?> get props => [
        summary,
        altPhoneMasked,
        properties,
        createdAt,
        assignedAt,
        whatsappOptOut,
        referrerLeadId,
        openCallId,
      ];
}

class CrmLeadPage extends Equatable {
  const CrmLeadPage(
      {required this.leads, required this.next, this.total, this.failure});

  final List<CrmLeadSummary> leads;
  final String? next;

  /// The whole list's size, on the first page only (CRM contract 0.54.0,
  /// KP 4 Dec 2026: "total lead count should be visible"); null when the
  /// server could not count it in time, or is older.
  final int? total;

  /// A refusal the list read came back as a value instead of an exception
  /// (a 403 `DEVICE_NOT_BOUND` on a phone HR has not bound), so the screen
  /// shows its blocked state without the debugger stopping on a thrown
  /// [Failure].
  final Failure? failure;

  static CrmLeadPage fromJson(Map<String, dynamic> json) => CrmLeadPage(
        leads: [
          for (final lead in (json['leads'] as List? ?? const []))
            if (CrmLeadSummary.tryParse(lead) case final parsed?) parsed,
        ],
        next: json['next']?.toString(),
        total: json['total'] is num && (json['total'] as num) >= 0
            ? (json['total'] as num).toInt()
            : null,
      );

  @override
  List<Object?> get props => [leads, next, total, failure];
}

class CrmTimelineEvent extends Equatable {
  const CrmTimelineEvent({
    required this.id,
    required this.type,
    required this.at,
    required this.actorName,
    required this.payload,
  });

  final int id;
  final String type;
  final DateTime? at;
  final String? actorName;
  final Map<String, dynamic> payload;

  String get label {
    final stage = payload['stage']?.toString();
    final reason = payload['reason']?.toString();
    final remark = payload['remark']?.toString();
    return switch (type) {
      'created' => 'Lead created',
      'merged' => 'Number already on file',
      'assigned' => 'Assigned',
      'transferred' => 'Transferred',
      'call_started' => 'Call started',
      'number_revealed' => 'Number opened',
      'disposed' => 'Call saved${stage == null ? '' : ' · $stage'}',
      'stage_changed' => 'Stage changed${stage == null ? '' : ' · $stage'}',
      'tag_changed' => 'Tag changed',
      'followup_set' => 'Follow-up set',
      'remark' => remark ?? 'Remark added',
      'reference_added' => 'Reference added',
      'closed_by_system' =>
        'Closed by the system${reason == null ? '' : ' · $reason'}',
      'whatsapp_sent' => 'WhatsApp sent',
      'call_abandoned' => 'Call abandoned',
      _ => type.replaceAll('_', ' '),
    };
  }

  static CrmTimelineEvent? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    final actor = CrmUserRef.tryParse(value['actor']);
    final payload = value['payload'] is Map
        ? (value['payload'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return CrmTimelineEvent(
      id: id,
      type: (value['type'] ?? '').toString(),
      at: _date(value['at']),
      actorName: actor?.name,
      payload: payload,
    );
  }

  @override
  List<Object?> get props => [id, type, at, actorName, payload];
}

class CrmTimelinePage extends Equatable {
  const CrmTimelinePage({required this.events, required this.next});

  final List<CrmTimelineEvent> events;
  final String? next;

  static CrmTimelinePage fromJson(Map<String, dynamic> json) => CrmTimelinePage(
        events: [
          for (final e in (json['events'] as List? ?? const []))
            if (CrmTimelineEvent.tryParse(e) case final parsed?) parsed,
        ],
        next: json['next']?.toString(),
      );

  @override
  List<Object?> get props => [events, next];
}

class CrmNextLead extends Equatable {
  const CrmNextLead({required this.lead, required this.reason});

  final CrmLeadDetail? lead;
  final String reason;

  static CrmNextLead fromJson(Map<String, dynamic> json) => CrmNextLead(
        lead: CrmLeadDetail.tryParse(json['lead']),
        reason: (json['reason'] ?? 'empty').toString(),
      );

  @override
  List<Object?> get props => [lead, reason];
}

class CrmStartedCall extends Equatable {
  const CrmStartedCall({
    required this.callId,
    required this.leadId,
    required this.startedAt,
    required this.mode,
    required this.phone,
    this.context,
    this.dispositionPending = false,
  });

  /// The server refused a new call because an earlier one's form is still
  /// open (`409 DISPOSITION_PENDING`). The caller goes back to that form; this
  /// is a value, never a thrown failure, so an expected refusal is not an
  /// exception in the debugger either.
  const CrmStartedCall.dispositionPending()
      : callId = 0,
        leadId = 0,
        startedAt = null,
        mode = '',
        phone = null,
        context = null,
        dispositionPending = true;

  final int callId;
  final int leadId;
  final DateTime? startedAt;
  final String mode;

  /// True for [CrmStartedCall.dispositionPending] only.
  final bool dispositionPending;

  /// The number returned once by the start-call reply. It is held only until
  /// the dialer takes it and is never put into a model kept by a screen.
  final String? phone;

  /// Pack 01 calling: the lead, the last saved calls, the script and the
  /// Knowledge Base route the server sends with the start-call reply.
  final CrmCallContext? context;

  static CrmStartedCall fromJson(Map<String, dynamic> json) => CrmStartedCall(
        callId: _int(json['call_id']) ?? 0,
        leadId: _int(json['lead_id']) ?? 0,
        startedAt: _date(json['started_at']),
        mode: (json['mode'] ?? 'dial').toString(),
        phone: json['phone']?.toString(),
        context: CrmCallContext.tryParse(json['context']),
      );

  @override
  List<Object?> get props =>
      [callId, leadId, startedAt, mode, context, dispositionPending];
}

/// The call-screen context from `POST /crm/leads/:id/call`.
class CrmCallContext extends Equatable {
  const CrmCallContext({
    required this.lead,
    required this.lastCall,
    required this.recentCalls,
    required this.knowledgeBaseRoute,
  });

  final CrmLeadDetail? lead;
  final CrmPreviousCall? lastCall;
  final List<CrmPreviousCall> recentCalls;
  final String? knowledgeBaseRoute;

  static CrmCallContext? tryParse(Object? value) {
    if (value is! Map) return null;
    return CrmCallContext(
      lead: CrmLeadDetail.tryParse(value['lead']),
      lastCall: CrmPreviousCall.tryParse(value['last_call']),
      recentCalls: [
        for (final c in (value['recent_calls'] as List? ?? const []))
          if (CrmPreviousCall.tryParse(c) case final call?) call,
      ],
      knowledgeBaseRoute: value['knowledge_base_route']?.toString(),
    );
  }

  @override
  List<Object?> get props => [lead, lastCall, recentCalls, knowledgeBaseRoute];
}

/// One saved call in the call-screen context.
class CrmPreviousCall extends Equatable {
  const CrmPreviousCall({
    required this.id,
    required this.callId,
    required this.byName,
    required this.connected,
    required this.reason,
    required this.remark,
    required this.script,
    required this.at,
  });

  final int id, callId;
  final String? byName;
  final bool connected;
  final String? reason, remark;
  final Map<String, dynamic> script;
  final DateTime? at;

  static CrmPreviousCall? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    final by = value['by'] is Map
        ? (value['by'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return CrmPreviousCall(
      id: id,
      callId: _int(value['call_id']) ?? 0,
      byName: by['name']?.toString(),
      connected: value['connected'] == true,
      reason: value['reason']?.toString(),
      remark: value['remark']?.toString(),
      script: value['script'] is Map
          ? (value['script'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{},
      at: _date(value['at']),
    );
  }

  @override
  List<Object?> get props =>
      [id, callId, byName, connected, reason, remark, script, at];
}

class CrmDisposeResult extends Equatable {
  const CrmDisposeResult({
    required this.lead,
    required this.callId,
    required this.formSeconds,
    required this.closedBySystem,
  });

  final CrmLeadDetail? lead;
  final int callId;
  final int formSeconds;
  final bool closedBySystem;

  static CrmDisposeResult fromJson(Map<String, dynamic> json) {
    final call = json['call'] is Map
        ? (json['call'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    return CrmDisposeResult(
      lead: CrmLeadDetail.tryParse(json['lead']),
      callId: _int(call['id']) ?? 0,
      formSeconds: _int(call['form_seconds']) ?? 0,
      closedBySystem: json['closed_by_system'] == true,
    );
  }

  @override
  List<Object?> get props => [lead, callId, formSeconds, closedBySystem];
}

class CrmFollowup extends Equatable {
  const CrmFollowup({
    required this.leadId,
    required this.name,
    required this.phoneMasked,
    required this.at,
    required this.overdue,
    required this.stage,
    required this.tag,
  });

  final int leadId;
  final String name;
  final String phoneMasked;
  final DateTime? at;
  final bool overdue;
  final String stage;
  final String? tag;

  static CrmFollowup? tryParse(Object? value) {
    if (value is! Map) return null;
    final leadId = _int(value['lead_id']);
    if (leadId == null) return null;
    return CrmFollowup(
      leadId: leadId,
      name: (value['name'] ?? 'Lead').toString(),
      phoneMasked: (value['phone_masked'] ?? '').toString(),
      at: _date(value['next_followup_at']),
      overdue: value['overdue'] == true,
      stage: (value['stage'] ?? '').toString(),
      tag: value['tag']?.toString(),
    );
  }

  @override
  List<Object?> get props =>
      [leadId, name, phoneMasked, at, overdue, stage, tag];
}

class CrmAddLeadResult extends Equatable {
  const CrmAddLeadResult({
    required this.lead,
    required this.existed,
    required this.ownerName,
    required this.callId,
  });

  final CrmLeadDetail? lead;
  final bool existed;
  final String? ownerName;
  final int? callId;

  static CrmAddLeadResult fromJson(Map<String, dynamic> json) =>
      CrmAddLeadResult(
        lead: CrmLeadDetail.tryParse(json['lead']),
        existed: json['existed'] == true,
        ownerName: json['owner_name']?.toString(),
        callId: _int(json['call_id']),
      );

  @override
  List<Object?> get props => [lead, existed, ownerName, callId];
}

class CrmLookupResult extends Equatable {
  const CrmLookupResult({
    required this.lead,
    required this.ownerName,
    required this.grantedUntil,
  });

  final CrmLeadDetail? lead;
  final String? ownerName;
  final DateTime? grantedUntil;

  static CrmLookupResult fromJson(Map<String, dynamic> json) => CrmLookupResult(
        lead: CrmLeadDetail.tryParse(json['lead']),
        ownerName: json['owner_name']?.toString(),
        grantedUntil: _date(json['granted_until']),
      );

  @override
  List<Object?> get props => [lead, ownerName, grantedUntil];
}

class CrmWaTemplate extends Equatable {
  const CrmWaTemplate({
    required this.id,
    required this.name,
    required this.language,
    required this.purpose,
    required this.approved,
    required this.preview,
  });

  final int id;
  final String name;
  final String language;
  final String purpose;
  final bool approved;
  final String? preview;

  static CrmWaTemplate? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    return CrmWaTemplate(
      id: id,
      name: (value['name'] ?? '').toString(),
      language: (value['language'] ?? 'en').toString(),
      purpose: (value['purpose'] ?? '').toString(),
      approved: value['approved'] == true,
      preview: value['preview']?.toString(),
    );
  }

  @override
  List<Object?> get props => [id, name, language, purpose, approved, preview];
}

/// The course catalog for the disposition form (team_app #160). The public
/// `GET /courses` rows carry a price; only their names leave this class, so a
/// screen can never show or store the price.
abstract final class CrmCourses {
  /// Used only when `GET /courses` cannot be read. Names from the Scheduler
  /// course catalog, the courses the sales team most often calls about; no
  /// prices.
  static const fallback = <String>[
    'AutoCAD Mechanical',
    'CATIA',
    'CNC',
    'Revit Architecture',
    'SolidWorks',
    'VMC',
  ];

  /// The trimmed, de-duplicated, sorted `name` values of the endpoint's rows.
  static List<String> namesFrom(Object? body) {
    if (body is! List) throw const FormatException('Expected a course list.');
    final names = <String>{};
    for (final row in body) {
      if (row is! Map) continue;
      final name = row['name'];
      if (name is! String) continue;
      final trimmed = name.trim();
      if (trimmed.isNotEmpty) names.add(trimmed);
    }
    final sorted = names.toList()..sort();
    return sorted;
  }
}

/// The disposition form's answers, and the rules the server enforces. Kept
/// out of the widget so the rules are tested without a phone.
class CrmDispositionDraft extends Equatable {
  const CrmDispositionDraft({
    this.connected,
    this.stageId,
    this.tagId,
    this.remark = '',
    this.education = '',
    this.workExperience = '',
    this.coursePackage = '',
    this.nextFollowupAt,
    this.reason,
    this.nextTry,
    this.stageIsFinal = false,
  });

  final bool? connected;
  final int? stageId;
  final int? tagId;
  final String remark;
  final String education;
  final String workExperience;
  final String coursePackage;
  final DateTime? nextFollowupAt;
  final String? reason;
  final String? nextTry;
  final bool stageIsFinal;

  CrmDispositionDraft copyWith({
    bool? connected,
    int? stageId,
    int? tagId,
    bool clearTag = false,
    String? remark,
    String? education,
    String? workExperience,
    String? coursePackage,
    DateTime? nextFollowupAt,
    bool clearFollowup = false,
    String? reason,
    String? nextTry,
    bool? stageIsFinal,
  }) =>
      CrmDispositionDraft(
        connected: connected ?? this.connected,
        stageId: stageId ?? this.stageId,
        tagId: clearTag ? null : (tagId ?? this.tagId),
        remark: remark ?? this.remark,
        education: education ?? this.education,
        workExperience: workExperience ?? this.workExperience,
        coursePackage: coursePackage ?? this.coursePackage,
        nextFollowupAt:
            clearFollowup ? null : (nextFollowupAt ?? this.nextFollowupAt),
        reason: reason ?? this.reason,
        nextTry: nextTry ?? this.nextTry,
        stageIsFinal: stageIsFinal ?? this.stageIsFinal,
      );

  /// Null when the form may be saved, else the one thing to fix. The same
  /// wording the server uses for its refusals.
  String? validate() {
    if (connected == null) return 'Say whether the call connected.';
    if (connected == true) {
      if (stageId == null) return 'Choose the stage.';
      if (remark.trim().isEmpty) {
        return 'A remark is required when the call connected.';
      }
      if (!stageIsFinal && nextFollowupAt == null) {
        return 'Set the next follow-up unless the lead is converted or lost.';
      }
      return null;
    }
    if (reason == null || reason!.isEmpty) {
      return 'Choose why the call did not connect.';
    }
    if (nextTry == null || nextTry!.isEmpty) {
      return 'Choose when to try again.';
    }
    if (nextTry == 'pick' && nextFollowupAt == null) {
      return 'Pick the date and time to try again.';
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    if (connected == true) {
      return {
        'connected': true,
        'stage_id': stageId,
        if (tagId != null) 'tag_id': tagId,
        'remark': remark.trim(),
        if (education.trim().isNotEmpty ||
            workExperience.trim().isNotEmpty ||
            coursePackage.trim().isNotEmpty)
          'script': {
            if (education.trim().isNotEmpty) 'education': education.trim(),
            if (workExperience.trim().isNotEmpty)
              'work_experience': workExperience.trim(),
            if (coursePackage.trim().isNotEmpty)
              'course_package': coursePackage.trim(),
          },
        if (nextFollowupAt != null) 'next_followup_at': _iso(nextFollowupAt!),
      };
    }
    return {
      'connected': false,
      'reason': reason,
      'next_try': nextTry,
      if (nextTry == 'pick' && nextFollowupAt != null)
        'next_followup_at': _iso(nextFollowupAt!),
      if (remark.trim().isNotEmpty) 'remark': remark.trim(),
    };
  }

  @override
  List<Object?> get props => [
        connected,
        stageId,
        tagId,
        remark,
        education,
        workExperience,
        coursePackage,
        nextFollowupAt,
        reason,
        nextTry,
        stageIsFinal,
      ];
}

/// A Heading 1 or Heading 2 of the Sales Knowledge Base (contract 0.32.0,
/// `KnowledgeBase.sections`). [id] is the anchor in the cleaned HTML, [code]
/// its numbering (`A`, `C1`) when it has one, [parent] the Heading 2's Heading
/// 1 code, and [hash] the section's words' fingerprint.
class CrmKnowledgeSection extends Equatable {
  const CrmKnowledgeSection({
    required this.id,
    required this.title,
    required this.level,
    required this.code,
    required this.parent,
    required this.hash,
  });

  final String id;
  final String title;
  final int level;
  final String? code;
  final String? parent;
  final String? hash;

  static CrmKnowledgeSection? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final title = value['title'];
    final level = _int(value['level']);
    if (id is! String || id.isEmpty || title is! String) return null;
    if (level != 1 && level != 2) return null;
    return CrmKnowledgeSection(
      id: id,
      title: title,
      level: level!,
      code: value['code'] is String ? value['code'] as String : null,
      parent: value['parent'] is String ? value['parent'] as String : null,
      hash: value['hash'] is String ? value['hash'] as String : null,
    );
  }

  @override
  List<Object?> get props => [id, title, level, code, parent, hash];
}

/// The Sales Knowledge Base, view only (contract 0.32.0, `KnowledgeBase`).
/// The HTML is already cleaned by the server: headings, paragraphs, lists,
/// tables, bold, italic, underline and line breaks, with no Doc link. It is
/// kept in memory by the panel only; nothing writes it to disk.
class CrmKnowledgeBase extends Equatable {
  const CrmKnowledgeBase({
    required this.configured,
    required this.docName,
    required this.html,
    required this.sections,
    required this.docModifiedAt,
    required this.fetchedAt,
    required this.source,
    this.reason,
  });

  final bool configured;
  final String? docName;
  final String? html;
  final List<CrmKnowledgeSection> sections;
  final DateTime? docModifiedAt;
  final DateTime? fetchedAt;

  /// `live`, `last_good`, or null while not set up.
  final String? source;

  /// Why Google could not be read; only in the refresh reply.
  final String? reason;

  bool get isSavedCopy => source == 'last_good';

  static CrmKnowledgeBase? tryParse(Object? value) {
    if (value is! Map) return null;
    final configured = value['configured'];
    if (configured is! bool) return null;
    final source = value['source'];
    if (source != null && source != 'live' && source != 'last_good') {
      return null;
    }
    return CrmKnowledgeBase(
      configured: configured,
      docName: value['doc_name'] is String ? value['doc_name'] as String : null,
      html: value['html'] is String ? value['html'] as String : null,
      sections: [
        for (final section in (value['sections'] as List? ?? const []))
          if (CrmKnowledgeSection.tryParse(section) case final parsed?) parsed,
      ],
      docModifiedAt: _date(value['doc_modified_at']),
      fetchedAt: _date(value['fetched_at']),
      source: source as String?,
      reason: value['reason'] is String ? value['reason'] as String : null,
    );
  }

  @override
  List<Object?> get props => [
        configured,
        docName,
        html,
        sections,
        docModifiedAt,
        fetchedAt,
        source,
        reason,
      ];
}

/// How a Knowledge Base read ended, so the panel can tell a `304` (keep the
/// copy it holds), the switch off (`404`, hide the entry) and the quiz lock
/// from a real failure without reading a HTTP status itself.
enum CrmKnowledgeBaseOutcome {
  ok,
  notModified,
  notFound,
  quizInProgress,
  unavailable,
  failed,
}

class CrmKnowledgeBaseResult extends Equatable {
  const CrmKnowledgeBaseResult(
    this.outcome, {
    this.data,
    this.etag,
    this.message,
  });

  final CrmKnowledgeBaseOutcome outcome;

  /// The copy on [CrmKnowledgeBaseOutcome.ok]; null on a `304`.
  final CrmKnowledgeBase? data;

  /// The weak `ETag` the reply carried, when it carried one.
  final String? etag;

  /// A failure's staff-readable message, when the read failed.
  final String? message;

  @override
  List<Object?> get props => [outcome, data, etag, message];
}

int? _int(Object? value) => switch (value) {
      int i => i,
      num n => n.toInt(),
      String s => int.tryParse(s),
      _ => null,
    };

DateTime? _date(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

String _iso(DateTime value) => value.toUtc().toIso8601String();

/// One saved filter (Pack 01 filters N02/N12).
class CrmSavedFilter extends Equatable {
  const CrmSavedFilter({
    required this.id,
    required this.name,
    required this.filters,
  });

  final int id;
  final String name;
  final Map<String, dynamic> filters;

  static CrmSavedFilter? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = _int(value['id']);
    if (id == null) return null;
    return CrmSavedFilter(
      id: id,
      name: (value['name'] ?? '').toString(),
      filters: value['filters'] is Map
          ? (value['filters'] as Map).cast<String, dynamic>()
          : const <String, dynamic>{},
    );
  }

  @override
  List<Object?> get props => [id, name, filters];
}
