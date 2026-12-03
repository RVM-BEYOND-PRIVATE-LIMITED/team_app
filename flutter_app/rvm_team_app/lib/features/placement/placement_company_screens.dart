import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/datasources/team_placement_remote_data_source.dart';
import '../../domain/team_placement_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import 'placement_shared.dart';

/// The four Campus tabs the follow-up endpoint is asked for. The endpoint
/// takes a `tab`; the same four the fees list uses.
const _followupTabs = ['today', 'overdue', 'upcoming', 'closed'];

Future<PlacementFollowup?> _findFollowup(String id) async {
  final repo = stage2RepositoryOrNull();
  if (repo == null) return null;
  for (final tab in _followupTabs) {
    try {
      final rows = await repo.companyFollowups(tab: tab);
      for (final row in rows) {
        if (row.entryId == id) return row;
      }
    } on Failure {
      // A tab the server does not have is not a dead end: the others may.
    } catch (_) {
      // Same for a stub or a malformed answer.
    }
  }
  return null;
}

Future<PlacementVerification?> _findProof(String id) async {
  final repo = stage2RepositoryOrNull();
  if (repo == null) return null;
  for (final status in ['pending', 'flagged', 'done']) {
    try {
      final rows = await repo.verifications(status: status);
      for (final row in rows) {
        if (row.id == id) return row;
      }
    } on Failure {
      // Try the next list.
    } catch (_) {}
  }
  return null;
}

PlacementFollowup _withFollowup(PlacementFollowup f,
        {String? nextFollowUpOn, String? remark, String? lastOutcome}) =>
    PlacementFollowup(
      entryId: f.entryId,
      companyName: f.companyName,
      phoneMasked: f.phoneMasked,
      status: f.status,
      nextFollowUpOn: nextFollowUpOn ?? f.nextFollowUpOn,
      lastCallOutcome: lastOutcome ?? f.lastCallOutcome,
      latestRemark: remark ?? f.latestRemark,
      city: f.city,
      turnoverBand: f.turnoverBand,
      contactName: f.contactName,
      contactRole: f.contactRole,
      callCount: f.callCount,
      ownerName: f.ownerName,
      industry: f.industry,
      createdAt: f.createdAt,
      lastCallAt: f.lastCallAt,
      isMine: f.isMine,
      verifiedStudents: f.verifiedStudents,
      latestStudent: f.latestStudent,
    );

/// The server's company detail as the Stage 2 follow-up row the existing
/// cards already draw. Only the fields the detail carries are filled; the
/// rest stay null and their controls stay hidden.
PlacementFollowup _followupFromDetail(PlacementCompanyDetail d) =>
    PlacementFollowup(
      entryId: d.entryId,
      companyName: d.companyName,
      phoneMasked: d.phoneMasked,
      status: d.status,
      nextFollowUpOn: d.nextFollowUpOn,
      lastCallOutcome: d.lastCallOutcome ?? d.lastCall?.outcome,
      latestRemark: d.latestRemark ?? d.lastCall?.remark,
      city: d.city,
      turnoverBand: d.turnoverBand,
      contactName: d.contactPerson,
      contactRole: d.contactRole,
      callCount: d.callCount,
      ownerName: d.owner?.name,
      lastCallAt: d.lastCall?.at,
      isMine: d.isMine,
      verifiedStudents: d.verifiedStudents?.count,
    );

/// `/placement/company/:id` — one company (Pack 06 team.placement_company).
///
/// The company detail, its call trail and its verified students come from the
/// shipped `/team/placement/company-followups/{id}` shapes (#784). When the
/// detail cannot be read the page still draws the real follow-up row it was
/// opened with, or finds that row in the follow-up tabs.
class PlacementCompanyScreen extends StatefulWidget {
  const PlacementCompanyScreen({
    super.key,
    required this.id,
    this.initial,
  });

  final String id;
  final PlacementFollowup? initial;

  @override
  State<PlacementCompanyScreen> createState() => _PlacementCompanyScreenState();
}

class _PlacementCompanyScreenState extends State<PlacementCompanyScreen> {
  PlacementFollowup? _followup;
  PlacementCompanyDetail? _detail;
  Failure? _failure;
  bool _loading = true;

  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _followup = widget.initial;
    _load();
  }

  Future<void> _load({bool force = false}) async {
    final client = teamPlacementRemoteOrNull();
    var showedInitial = false;
    if (widget.initial != null && !_loaded && !force) {
      setState(() {
        _followup = widget.initial;
        _loading = false;
        _failure = null;
      });
      _loaded = true;
      showedInitial = true;
      if (client == null) return;
    } else {
      setState(() {
        _loading = _followup == null;
        _failure = null;
      });
    }
    if (client != null) {
      try {
        final detail = await client.company(widget.id);
        if (!mounted) return;
        setState(() {
          _detail = detail;
          _followup = _followupFromDetail(detail);
          _loading = false;
          _loaded = true;
          _failure = null;
        });
        return;
      } on Failure catch (failure) {
        if (!mounted) return;
        if (_followup == null) {
          setState(() {
            _failure = failure;
            _loading = false;
          });
          return;
        }
        // The row we already have still draws; the detail-only controls stay
        // hidden until the detail read succeeds.
        setState(() => _loading = false);
        if (showedInitial) return;
      }
    }
    try {
      final found = await _findFollowup(widget.id);
      if (!mounted) return;
      setState(() {
        _followup = found ?? _followup ?? widget.initial;
        _loading = false;
        _loaded = true;
        _failure = _followup == null
            ? const ServerFailure('This company is not in your follow-up list.')
            : null;
      });
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _failure = _followup == null ? failure : null;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = _followup;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: placementTitle('Company'), actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => _load(force: true),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ]),
      body: _loading && f == null
          ? const AppLoading(label: 'Loading the company…')
          : f == null
              ? stage2Failure(_failure, onRetry: _load)
              : _body(f),
    );
  }

  Widget _body(PlacementFollowup f) {
    final p = context.palette;
    final detail = _detail;
    final readOnly = detail?.readOnly ?? (f.isMine == false);
    final closed = f.isClosed;
    final verified = detail?.verifiedStudents;
    final meta = [
      if ((f.city ?? '').isNotEmpty) f.city!,
      if ((f.turnoverBand ?? '').isNotEmpty) f.turnoverBand!,
    ].join(', ');
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        TeamSummaryBlock(children: [
          Row(
            children: [
              PlacementCompanyAvatar(name: f.companyName),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.companyName ?? 'Company',
                        style: RvmType.h2.copyWith(color: p.onShell)),
                    if (meta.isNotEmpty)
                      Text(meta,
                          style: RvmType.bodySm.copyWith(color: p.shellMuted)),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TeamPill(
                label: closed
                    ? (f.status == 'not_converted'
                        ? 'Not converted'
                        : 'Converted')
                    : 'Follow-up',
                tone: closed ? TeamPillTone.success : TeamPillTone.dark,
              ),
              if (!closed)
                TeamPill(
                  label: placementFollowupState(f),
                  tone: placementFollowupTone(f),
                ),
              if (f.callCount != null)
                Text(
                  '${f.callCount} ${f.callCount == 1 ? 'call' : 'calls'}',
                  style: RvmType.caption.copyWith(color: p.shellMuted),
                ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        [
                          if ((f.contactName ?? '').isNotEmpty) f.contactName!,
                          if ((f.contactRole ?? '').isNotEmpty) f.contactRole!,
                        ].join(' · ').ifEmpty('Contact'),
                        style: RvmType.body.copyWith(
                            color: p.onShell, fontWeight: FontWeight.w700)),
                    Text(
                      readOnly
                          ? 'Number hidden · not your company'
                          : (f.phoneMasked ?? 'Number masked'),
                      style: RvmType.mono.copyWith(color: p.shellMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TeamFadeButton(
                  label: 'Call',
                  icon: Icons.call_rounded,
                  onPressed: closed || readOnly
                      ? null
                      : () => startPlacementCall(context, f),
                ),
              ),
              if (!readOnly) ...[
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: TeamOutlineButton(
                    label: 'Change follow-up',
                    onPressed: () => _changeFollowUp(f),
                  ),
                ),
              ],
            ],
          ),
        ]),
        Padding(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (closed)
                TeamCard(
                  variant: TeamCardVariant.highlight,
                  child: Text(
                    f.status == 'not_converted'
                        ? 'Closed as not converted. It comes back only if someone sets a new follow-up.'
                        : 'Closed as converted. It comes back into a list only if someone sets a new follow-up.',
                    style: RvmType.bodySm.copyWith(color: p.text),
                  ),
                ),
              if (readOnly) ...[
                const SizedBox(height: RvmSpacing.md),
                TeamCard(
                  child: Text(
                    '${f.ownerName ?? 'Someone else'}\'s company. You opened it from search, so the number is hidden and this view is logged. Ask the Head of Placement to move it on Campus if you should call it.',
                    style: RvmType.bodySm.copyWith(color: p.text),
                  ),
                ),
              ],
              const SizedBox(height: RvmSpacing.lg),
              const TeamSectionHeader(title: 'About'),
              const SizedBox(height: RvmSpacing.sm),
              TeamCard(
                child: Column(
                  children: [
                    if ((f.ownerName ?? '').isNotEmpty)
                      TeamInfoRow(
                          label: 'Allotted to',
                          value: readOnly
                              ? f.ownerName!
                              : '${f.ownerName!} (you)'),
                    TeamInfoRow(
                      label: 'Follow-up',
                      value: closed
                          ? 'None · closed'
                          : (f.followUpDate == null
                              ? '—'
                              : placementDay(f.followUpDate)),
                    ),
                    if ((f.industry ?? '').isNotEmpty)
                      TeamInfoRow(label: 'Industry', value: f.industry!),
                    if (f.createdAt != null)
                      TeamInfoRow(
                          label: 'In the bank',
                          value: 'Since ${placementFullDay(f.createdAt)}'),
                  ],
                ),
              ),
              if (f.verifiedStudents != null || verified != null) ...[
                const SizedBox(height: RvmSpacing.lg),
                _VerifiedStudentsCard(
                  count: verified?.count ?? f.verifiedStudents ?? 0,
                  latestStudent: f.latestStudent,
                  students: verified?.students ?? const [],
                  onViewAll: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlacementVerifiedStudentsScreen(
                        entryId: f.entryId,
                        companyName: f.companyName,
                        initial: verified,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: RvmSpacing.lg),
              TeamListCard(rows: [
                TeamListRow(
                  icon: Icons.work_outline,
                  title: 'Jobs and drives with this company',
                  subtitle: 'On Campus · opens in the browser',
                  onTap: () => launchUrl(Uri.parse(placementCampusUrl),
                      mode: LaunchMode.externalApplication),
                ),
              ]),
              const SizedBox(height: RvmSpacing.lg),
              const TeamSectionHeader(
                  title: 'Calls and remarks', caption: 'Newest first'),
              const SizedBox(height: RvmSpacing.sm),
              if (detail != null && detail.calls.isNotEmpty)
                _CompanyCallTrail(
                    calls: detail.calls, source: detail.callsSource)
              else
                TeamCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((f.lastCallOutcome ?? '').isNotEmpty)
                        Text(
                          'Last call · ${f.lastCallOutcome!.replaceAll('_', ' ')}',
                          style: RvmType.body.copyWith(
                              color: p.text, fontWeight: FontWeight.w700),
                        )
                      else
                        Text('No call recorded.',
                            style: RvmType.bodySm.copyWith(color: p.textMuted)),
                      if ((f.latestRemark ?? '').isNotEmpty) ...[
                        const SizedBox(height: RvmSpacing.xs),
                        Text('“${f.latestRemark}”',
                            style: RvmType.bodySm.copyWith(color: p.textMuted)),
                      ],
                      if (f.lastCallAt != null) ...[
                        const SizedBox(height: RvmSpacing.xs),
                        Text(placementDay(f.lastCallAt),
                            style:
                                RvmType.caption.copyWith(color: p.textMuted)),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _changeFollowUp(PlacementFollowup f) async {
    final result = await showTeamSheet<({String day, String remark})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ChangeFollowUpSheet(initial: f.followUpDate),
    );
    if (result == null || !mounted) return;
    try {
      await stage2Repository().recordCompanyCall(
        f.entryId,
        outcome: 'connected',
        status: 'in_progress',
        inProgressState: 'other vacancy',
        nextFollowUpOn: result.day,
        remark: result.remark,
        key: 'company-change-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      setState(() {
        _followup =
            _withFollowup(f, nextFollowUpOn: result.day, remark: result.remark);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Follow-up changed.')));
    } on Failure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}

/// Item 33: the students this Scheduler already verified at the company, from
/// the detail (a preview) or the standalone verified-students route.
class _VerifiedStudentsCard extends StatelessWidget {
  const _VerifiedStudentsCard({
    required this.count,
    required this.students,
    required this.onViewAll,
    this.latestStudent,
  });

  final int count;
  final String? latestStudent;
  final List<PlacementVerifiedStudent> students;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('RVM students here',
                    style: RvmType.h3.copyWith(color: p.text)),
              ),
              Flexible(
                child: TeamPill(
                    label: '$count verified', tone: TeamPillTone.success),
              ),
            ],
          ),
          if (students.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            for (final s in students.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
                child: Text(
                  [
                    s.studentName ?? 'Student',
                    if ((s.role ?? '').isNotEmpty) s.role!,
                    if (s.joiningDate != null)
                      'joined ${placementDay(s.joiningDate)}',
                  ].join(' · '),
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
              ),
          ] else if ((latestStudent ?? '').isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text('Latest: $latestStudent',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          const SizedBox(height: RvmSpacing.sm),
          TeamOutlineButton(
            label: count == 1 ? 'View the student' : 'View all $count students',
            icon: Icons.people_outline,
            size: TeamButtonSize.md,
            block: true,
            onPressed: onViewAll,
          ),
        ],
      ),
    );
  }
}

/// Item 37: the call trail with the Pack 06 extras the Scheduler keeps in its
/// audit row (openings, "why not", who was spoken to).
class _CompanyCallTrail extends StatelessWidget {
  const _CompanyCallTrail({required this.calls, this.source});
  final List<PlacementCall> calls;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((source ?? '').isNotEmpty)
            Text(
              source == 'campus'
                  ? 'Campus call log'
                  : 'Recorded through the Scheduler',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
          for (var i = 0; i < calls.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
                child: Divider(height: 1, color: p.border),
              ),
            _callLine(context, calls[i]),
          ],
        ],
      ),
    );
  }

  Widget _callLine(BuildContext context, PlacementCall c) {
    final p = context.palette;
    final lines = [
      if ((c.spokeTo ?? '').isNotEmpty) 'Spoke to ${c.spokeTo}',
      if (c.openingsRoles.isNotEmpty) 'Openings: ${c.openingsRoles.join(', ')}',
      if (c.openingsCount != null) '${c.openingsCount} openings',
      if ((c.notConnectedReason ?? '').isNotEmpty)
        'Why not: ${c.notConnectedReason!.replaceAll('_', ' ')}',
      if ((c.reasonNotConverted ?? '').isNotEmpty)
        'Not converted: ${c.reasonNotConverted}',
      if ((c.remark ?? '').isNotEmpty) '“${c.remark}”',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                [
                  if ((c.outcomeLabel ?? '').isNotEmpty) c.outcomeLabel!,
                  if ((c.status ?? '').isNotEmpty)
                    c.status!.replaceAll('_', ' '),
                ].join(' · '),
                style: RvmType.body
                    .copyWith(color: p.text, fontWeight: FontWeight.w700),
              ),
            ),
            if (c.at != null)
              Text(placementDay(c.at),
                  style: RvmType.caption.copyWith(color: p.textMuted)),
          ],
        ),
        if ((c.by ?? '').isNotEmpty)
          Text('by ${c.by}',
              style: RvmType.caption.copyWith(color: p.textMuted)),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child:
                Text(line, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ),
      ],
    );
  }
}

/// Item 33: every approved or paid proof at one company.
class PlacementVerifiedStudentsScreen extends StatefulWidget {
  const PlacementVerifiedStudentsScreen({
    super.key,
    required this.entryId,
    this.companyName,
    this.initial,
  });

  final String entryId;
  final String? companyName;
  final PlacementVerifiedStudents? initial;

  @override
  State<PlacementVerifiedStudentsScreen> createState() =>
      _PlacementVerifiedStudentsScreenState();
}

class _PlacementVerifiedStudentsScreenState
    extends State<PlacementVerifiedStudentsScreen> {
  PlacementVerifiedStudents? _data;
  Failure? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _data = widget.initial;
    _load();
  }

  Future<void> _load() async {
    final client = teamPlacementRemoteOrNull();
    if (client == null) {
      setState(() {
        _loading = false;
        _failure = _data == null
            ? const ServerFailure('Verified students are not available.')
            : null;
      });
      return;
    }
    try {
      final out = await client.verifiedStudents(widget.entryId);
      if (!mounted) return;
      setState(() {
        _data = out;
        _loading = false;
        _failure = null;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failure = _data == null ? failure : null;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final data = _data;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title:
            placementTitle(data?.company ?? widget.companyName ?? 'Students'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading && data == null
          ? const AppLoading(label: 'Loading verified students…')
          : data == null
              ? stage2Failure(_failure, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  children: [
                    Text(
                      '${data.count} ${data.count == 1 ? 'student' : 'students'} verified at ${data.company ?? widget.companyName ?? 'this company'}',
                      style: RvmType.bodySm.copyWith(color: p.textMuted),
                    ),
                    const SizedBox(height: RvmSpacing.md),
                    if (data.students.isEmpty)
                      const AppEmpty(
                          message: 'No student is verified here yet.',
                          icon: Icons.people_outline)
                    else
                      TeamListCard(rows: [
                        for (final s in data.students)
                          TeamListRow(
                            icon: Icons.verified_outlined,
                            title: s.studentName ?? 'Student',
                            subtitle: [
                              if ((s.role ?? '').isNotEmpty) s.role!,
                              if (s.joiningDate != null)
                                'Joined ${placementDay(s.joiningDate)}',
                              if ((s.admissionNumber ?? '').isNotEmpty)
                                s.admissionNumber!,
                            ].join(' · '),
                            trailing: TeamPill(
                              label: [
                                if ((s.status ?? '').isNotEmpty) s.status!,
                                if ((s.payoutStatus ?? '').isNotEmpty)
                                  s.payoutStatus!,
                              ].join(' · '),
                              tone: TeamPillTone.success,
                              dense: true,
                            ),
                          ),
                      ]),
                  ],
                ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _ChangeFollowUpSheet extends StatefulWidget {
  const _ChangeFollowUpSheet({this.initial});
  final DateTime? initial;

  @override
  State<_ChangeFollowUpSheet> createState() => _ChangeFollowUpSheetState();
}

class _ChangeFollowUpSheetState extends State<_ChangeFollowUpSheet> {
  late DateTime _day =
      widget.initial ?? DateTime.now().add(const Duration(days: 1));
  final _remark = TextEditingController();

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5,
          MediaQuery.of(context).viewInsets.bottom + RvmSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TeamSheetHeader(title: 'Change follow-up'),
          const SizedBox(height: RvmSpacing.md),
          TeamOutlineButton(
            label: 'Follow-up: ${placementDay(_day)}',
            icon: Icons.calendar_today_outlined,
            block: true,
            onPressed: _pick,
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'Remark',
            child: TextField(
              controller: _remark,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Optional'),
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamFadeButton(
            label: 'Save follow-up',
            block: true,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  Future<void> _pick() async {
    final picked = await pickStage2Date(context, _day, first: DateTime.now());
    if (picked != null && mounted) setState(() => _day = picked);
  }

  void _save() {
    final remark = _remark.text.trim();
    if (remark.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Write a remark before saving.')));
      return;
    }
    Navigator.of(context).pop((day: stage2Day(_day), remark: remark));
  }
}

/// `/placement/call/:id` — the calling screen (Pack 06
/// team.placement_call). The full number is shown only here, at the moment of
/// calling, and never stored.
class PlacementCallScreen extends StatefulWidget {
  const PlacementCallScreen({
    super.key,
    required this.id,
    this.args,
  });

  final String id;
  final PlacementCallArgs? args;

  @override
  State<PlacementCallScreen> createState() => _PlacementCallScreenState();
}

class _PlacementCallScreenState extends State<PlacementCallScreen> {
  PlacementFollowup? _followup;
  Failure? _failure;
  bool _loading = true;
  Timer? _timer;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _followup = widget.args?.followup;
    _startedAt = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsed = DateTime.now().difference(_startedAt));
      }
    });
    _load();
  }

  late DateTime _startedAt;

  Future<void> _load() async {
    if (_followup != null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final found = await _findFollowup(widget.id);
      if (!mounted) return;
      setState(() {
        _followup = found;
        _loading = false;
        _failure = found == null
            ? const ServerFailure('Open this company from the follow-up list.')
            : null;
      });
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _failure = failure;
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = _followup;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: placementTitle('Calling'),
        actions: [
          Center(
            child: placementBarPill(
              const TeamHeaderPill(
                  label: 'On a call', icon: Icons.call_rounded),
            ),
          ),
          const SizedBox(width: RvmSpacing.sm),
        ],
      ),
      body: _loading && f == null
          ? const AppLoading(label: 'Opening the call…')
          : f == null
              ? stage2Failure(_failure, onRetry: _load)
              : _body(f),
    );
  }

  Widget _body(PlacementFollowup f) {
    final p = context.palette;
    final timer =
        '${_elapsed.inMinutes}:${(_elapsed.inSeconds % 60).toString().padLeft(2, '0')}';
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        TeamSummaryBlock(children: [
          Row(
            children: [
              PlacementCompanyAvatar(name: f.companyName),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.companyName ?? 'Company',
                        style: RvmType.h3.copyWith(color: p.onShell)),
                    if ((f.contactName ?? f.contactRole ?? '').isNotEmpty)
                      Text(
                          [
                            if ((f.contactName ?? '').isNotEmpty)
                              f.contactName!,
                            if ((f.contactRole ?? '').isNotEmpty)
                              f.contactRole!,
                          ].join(' · '),
                          style: RvmType.bodySm.copyWith(color: p.shellMuted)),
                    Text(
                      widget.args?.phone ?? f.phoneMasked ?? 'Number masked',
                      style: RvmType.mono.copyWith(color: p.onShell),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text('Since you tapped Call',
                    style: RvmType.bodySm.copyWith(color: p.shellMuted)),
              ),
              Text(timer, style: RvmType.mono.copyWith(color: p.onShell)),
            ],
          ),
          TeamFadeButton(
            label: 'Fill the result',
            size: TeamButtonSize.xl,
            block: true,
            onPressed: () => context.push('/placement/result/${f.entryId}',
                extra:
                    PlacementCallArgs(followup: f, phone: widget.args?.phone)),
          ),
          TeamOutlineButton(
            label: 'Call again',
            size: TeamButtonSize.md,
            block: true,
            onPressed: () => placementCallAgain(context, f),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if ((f.lastCallOutcome ?? f.latestRemark ?? '').isNotEmpty) ...[
                TeamCard(
                  child: Column(
                    children: [
                      if ((f.lastCallOutcome ?? '').isNotEmpty)
                        TeamInfoRow(
                            label: 'Last call',
                            value: f.lastCallOutcome!.replaceAll('_', ' ')),
                      if ((f.latestRemark ?? '').isNotEmpty)
                        TeamInfoRow(
                            label: 'Last remark', value: f.latestRemark!),
                      if (f.verifiedStudents != null)
                        TeamInfoRow(
                            label: 'RVM here',
                            value: '${f.verifiedStudents} students verified'),
                    ],
                  ),
                ),
                const SizedBox(height: RvmSpacing.md),
              ],
              const TeamSectionHeader(title: 'Ask on this call'),
              const SizedBox(height: RvmSpacing.sm),
              TeamCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    _Ask('1.',
                        'Any openings now? CNC, VMC, design, quality, other'),
                    _Ask('2.', 'How many, which shift, what pay'),
                    _Ask('3.', 'Did any RVM student join you this month?'),
                    _Ask('4.', 'When can we send students, or plan a drive?'),
                  ],
                ),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamCard(
                variant: TeamCardVariant.highlight,
                child: Text.rich(
                  TextSpan(
                    style: RvmType.bodySm.copyWith(color: p.text),
                    children: const [
                      TextSpan(
                          text: 'Never ask for money. ',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(
                          text:
                              'RVM placement is free for the student and the company. If they want a job posted, note it in the remark; the placement team posts it on Campus for them.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask(this.number, this.text);
  final String number, text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
      child: Text.rich(
        TextSpan(
          style: RvmType.bodySm.copyWith(color: p.text),
          children: [
            TextSpan(
                text: '$number ',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: text),
          ],
        ),
      ),
    );
  }
}

/// `/placement/result/:id` — the call result form (Pack 06
/// team.placement_result): outcome, status, in-progress state, next follow-up
/// and remark, plus the openings roles/count and "why not" the Scheduler audit
/// row now carries.
class PlacementResultScreen extends StatefulWidget {
  const PlacementResultScreen({super.key, required this.id, this.args});

  final String id;
  final PlacementCallArgs? args;

  @override
  State<PlacementResultScreen> createState() => _PlacementResultScreenState();
}

class _PlacementResultScreenState extends State<PlacementResultScreen> {
  static const _results = [
    'Has openings',
    'Call later',
    'Converted',
    'Not converted'
  ];

  static const _roleChoices = [
    'CNC',
    'VMC',
    'Design',
    'Quality',
    'Production',
    'Other',
  ];
  static const _notConnected = {
    'did_not_pick': 'Did not pick',
    'busy': 'Busy',
    'switched_off': 'Switched off',
    'wrong_number': 'Wrong number',
    'number_not_in_use': 'Number not in use',
    'other': 'Other',
  };

  PlacementFollowup? _followup;
  Failure? _failure;
  bool _loading = true;
  bool _connected = true;
  String _result = _results.first;
  DateTime? _next;
  String? _error;
  bool _saving = false;
  final _remark = TextEditingController();
  int? _openingsCount;
  final Set<String> _roles = {};
  String _notConnectedReason = 'did_not_pick';

  @override
  void initState() {
    super.initState();
    _followup = widget.args?.followup;
    _next = DateTime.now().add(const Duration(days: 1));
    _load();
  }

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_followup != null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final found = await _findFollowup(widget.id);
      if (!mounted) return;
      setState(() {
        _followup = found;
        _loading = false;
        _failure = found == null
            ? const ServerFailure('Open this company from the follow-up list.')
            : null;
      });
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _failure = failure;
          _loading = false;
        });
      }
    }
  }

  bool get _closed => _result == 'Converted' || _result == 'Not converted';

  String get _status => switch (_result) {
        'Converted' => 'converted',
        'Not converted' => 'not_converted',
        _ => 'in_progress',
      };

  String get _inProgressState =>
      _result == 'Has openings' ? 'vacancy available' : 'other vacancy';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = _followup;
    final title = f?.companyName ?? widget.id;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: placementTitle(title.length > 22
            ? 'Result · ${title.substring(0, 22)}'
            : 'Result · $title'),
      ),
      body: _loading && f == null
          ? const AppLoading(label: 'Opening the result form…')
          : f == null
              ? stage2Failure(_failure, onRetry: _load)
              : _body(f),
    );
  }

  Widget _body(PlacementFollowup f) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        _Question(
          prompt: 'Was the call connected?',
          children: [
            _Chip(
              label: 'Connected',
              selected: _connected,
              onTap: () => setState(() {
                _connected = true;
                _error = null;
              }),
            ),
            _Chip(
              label: 'Not connected',
              selected: !_connected,
              onTap: () => setState(() {
                _connected = false;
                _error = null;
              }),
            ),
          ],
        ),
        if (_connected) ...[
          const SizedBox(height: RvmSpacing.lg),
          _Question(
            prompt: 'Result',
            children: [
              for (final result in _results)
                _Chip(
                  label: result,
                  selected: _result == result,
                  onTap: () => setState(() {
                    _result = result;
                    _error = null;
                  }),
                ),
            ],
          ),
          if (_result == 'Has openings') ...[
            const SizedBox(height: RvmSpacing.lg),
            _Question(
              prompt: 'Which roles?',
              children: [
                for (final role in _roleChoices)
                  _Chip(
                    label: role,
                    selected: _roles.contains(role),
                    onTap: () => setState(() {
                      if (!_roles.remove(role)) _roles.add(role);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: RvmSpacing.md),
            _Question(
              prompt: 'How many openings',
              children: [
                for (final n in const [1, 2, 3, 5, 10])
                  _Chip(
                    label: '$n',
                    selected: _openingsCount == n,
                    onTap: () => setState(() {
                      _openingsCount = _openingsCount == n ? null : n;
                    }),
                  ),
              ],
            ),
          ],
          if (!_closed) ...[
            const SizedBox(height: RvmSpacing.lg),
            const TeamFieldLabel('Next follow-up'),
            TeamOutlineButton(
              label: _next == null
                  ? 'Pick date'
                  : 'Next follow-up: ${placementDay(_next)}',
              icon: Icons.calendar_today_outlined,
              block: true,
              onPressed: _pickNext,
            ),
          ],
        ] else ...[
          const SizedBox(height: RvmSpacing.lg),
          _Question(
            prompt: 'Why not connected?',
            children: [
              for (final entry in _notConnected.entries)
                _Chip(
                  label: entry.value,
                  selected: _notConnectedReason == entry.key,
                  onTap: () => setState(() {
                    _notConnectedReason = entry.key;
                    _error = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.lg),
          const TeamFieldLabel('Try again in'),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              _Chip(
                  label: 'Tomorrow',
                  selected: _daysFromNow(_next) == 1,
                  onTap: () => _setNext(1)),
              _Chip(
                  label: 'In 3 days',
                  selected: _daysFromNow(_next) == 3,
                  onTap: () => _setNext(3)),
              _Chip(
                  label: 'Pick a date',
                  selected:
                      _daysFromNow(_next) != 1 && _daysFromNow(_next) != 3,
                  onTap: _pickNext),
            ],
          ),
        ],
        if (_closed) ...[
          const SizedBox(height: RvmSpacing.lg),
          TeamCard(
            variant: TeamCardVariant.goodNews,
            child: Text(
              'No follow-up: converted and not converted close the follow-up, as on Campus today.',
              style: RvmType.bodySm.copyWith(color: p.text),
            ),
          ),
        ],
        const SizedBox(height: RvmSpacing.lg),
        TeamFieldLabel(_connected ? 'Remark (required)' : 'Remark'),
        TeamField(
          label: _connected ? 'Type or speak what was said' : 'Optional',
          child: TextField(
            controller: _remark,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(hintText: 'Remark'),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: RvmSpacing.xs),
          Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
        ],
        const SizedBox(height: RvmSpacing.lg),
        TeamFadeButton(
          label: 'Save and next company',
          size: TeamButtonSize.xl,
          block: true,
          busy: _saving,
          onPressed: _saving ? null : () => _save(f),
        ),
        const SizedBox(height: RvmSpacing.sm),
        Text(
          _connected
              ? 'Remark is a must. Follow-up is a must unless the result is converted or not converted.'
              : 'The next follow-up is what brings this company back into a list.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  int? _daysFromNow(DateTime? day) {
    if (day == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(day.year, day.month, day.day).difference(today).inDays;
  }

  void _setNext(int days) =>
      setState(() => _next = DateTime.now().add(Duration(days: days)));

  Future<void> _pickNext() async {
    final picked = await pickStage2Date(
        context, _next ?? DateTime.now().add(const Duration(days: 1)),
        first: DateTime.now());
    if (picked != null && mounted) setState(() => _next = picked);
  }

  Future<void> _save(PlacementFollowup f) async {
    final remark = _remark.text.trim();
    if (_connected && remark.isEmpty) {
      setState(() => _error = 'Write a remark before saving.');
      return;
    }
    if (_connected && !_closed && _next == null) {
      setState(() => _error = 'Pick the next follow-up.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final nextDay = !_closed && _next != null ? stage2Day(_next!) : null;
    final inProgressState = _connected && !_closed
        ? _inProgressState
        : (_closed ? null : 'other vacancy');
    final roles = _connected && _result == 'Has openings' && _roles.isNotEmpty
        ? _roles.toList()
        : null;
    final openingsCount =
        _connected && _result == 'Has openings' ? _openingsCount : null;
    final key = 'company-call-${DateTime.now().microsecondsSinceEpoch}';
    try {
      final client = teamPlacementRemoteOrNull();
      if (client != null) {
        await client.recordCompanyCall(
          f.entryId,
          outcome: _connected ? 'connected' : 'not_connected',
          status: _connected ? _status : 'in_progress',
          inProgressState: inProgressState,
          nextFollowUpOn: nextDay,
          remark: remark.isEmpty ? null : remark,
          openingsRoles: roles,
          openingsCount: openingsCount,
          notConnectedReason: _connected ? null : _notConnectedReason,
          key: key,
        );
      } else {
        await stage2Repository().recordCompanyCall(
          f.entryId,
          outcome: _connected ? 'connected' : 'not_connected',
          status: _connected ? _status : 'in_progress',
          inProgressState: inProgressState,
          nextFollowUpOn: nextDay,
          remark: remark.isEmpty ? null : remark,
          key: key,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Result saved.')));
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/placement');
      } else {
        Navigator.of(context).maybePop();
      }
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = failure.message;
        });
      }
    }
  }
}

class _Question extends StatelessWidget {
  const _Question({required this.prompt, required this.children});
  final String prompt;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(prompt,
            style: RvmType.body
                .copyWith(color: p.text, fontWeight: FontWeight.w700)),
        const SizedBox(height: RvmSpacing.sm),
        Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: children),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: TeamFitText(label, oneLine: true),
        selected: selected,
        onSelected: onTap == null ? null : (_) => onTap!(),
      );
}

/// `/placement/verify/:id/call/:kind` — the student or company verification
/// call (Pack 06 team.placement_verify_call). The form sends the pack's
/// answers as the shipped structured fields (spoke_to, student_joined,
/// joining_date, testimonial, company_confirmed, role_matched, retry_on).
class PlacementVerifyCallScreen extends StatefulWidget {
  const PlacementVerifyCallScreen({
    super.key,
    required this.id,
    required this.kind,
    this.args,
  });

  final String id, kind;
  final PlacementVerifyCallArgs? args;

  @override
  State<PlacementVerifyCallScreen> createState() =>
      _PlacementVerifyCallScreenState();
}

class _PlacementVerifyCallScreenState extends State<PlacementVerifyCallScreen> {
  PlacementVerification? _proof;
  Failure? _failure;
  bool _loading = true;
  bool _connected = true;
  String _joined = 'Yes, still working';
  String _testimonial = 'Will send';
  String _confirms = 'Yes';
  String _matches = 'Match';
  DateTime? _joining;
  DateTime? _retryAt;
  final _spokeTo = TextEditingController();
  final _remark = TextEditingController();
  bool _saving = false;
  String? _error;

  bool get _student => widget.kind == 'student';

  String get _joinedStatus => switch (_joined) {
        'Joined, then left' => 'joined_left',
        'Not joined' => 'not_joined',
        _ => 'still_working',
      };

  String get _testimonialStatus => switch (_testimonial) {
        'Sent already' => 'sent',
        'Said no' => 'said_no',
        _ => 'will_send',
      };

  String get _companyConfirms => switch (_confirms) {
        'No' => 'no',
        'Not sure' => 'not_sure',
        _ => 'yes',
      };

  String get _roleDateMatch => _matches == 'Different' ? 'different' : 'match';

  /// The boolean variants the shipped route accepts (Pack 06 item 41); null
  /// when this call does not ask the question.
  bool? get _studentJoined => !_connected || !_student
      ? null
      : switch (_joined) {
          'Not joined' => false,
          _ => true,
        };

  bool? get _companyConfirmed => !_connected || _student
      ? null
      : switch (_confirms) {
          'Yes' => true,
          'No' => false,
          _ => null,
        };

  bool? get _roleMatched =>
      !_connected || _student ? null : _matches != 'Different';

  @override
  void initState() {
    super.initState();
    _proof = widget.args?.proof;
    _joining = _proof?.joiningDate;
    _load();
  }

  @override
  void dispose() {
    _spokeTo.dispose();
    _remark.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_proof != null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final found = await _findProof(widget.id);
      if (!mounted) return;
      setState(() {
        _proof = found;
        _joining = found?.joiningDate;
        _loading = false;
        _failure = found == null
            ? const ServerFailure('Open this call from the proof check.')
            : null;
      });
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _failure = failure;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = _student
        ? (_proof?.studentName ?? 'Student')
        : (_proof?.company ?? 'Company');
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: placementTitle('Call result · $name')),
      body: _loading && _proof == null
          ? const AppLoading(label: 'Opening the call…')
          : _proof == null
              ? stage2Failure(_failure, onRetry: _load)
              : _body(_proof!),
    );
  }

  Widget _body(PlacementVerification proof) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        if (_student) ...[
          TeamCard(
            variant: TeamCardVariant.highlight,
            child: Text.rich(
              TextSpan(
                style: RvmType.bodySm.copyWith(color: p.text),
                children: const [
                  TextSpan(
                      text: 'Student call. ',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(
                      text:
                          'This is also his testimonial: what he says here goes into RVM\'s placement record.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
        ],
        _Question(
          prompt: _student ? 'Did he pick up?' : 'Did they pick up?',
          children: [
            _Chip(
                label: 'Connected',
                selected: _connected,
                onTap: () => setState(() => _connected = true)),
            _Chip(
                label: 'Not reachable',
                selected: !_connected,
                onTap: () => setState(() => _connected = false)),
          ],
        ),
        if (_connected && _student) ...[
          const SizedBox(height: RvmSpacing.lg),
          _Question(
            prompt: 'Did he join?',
            children: [
              for (final joined in const [
                'Yes, still working',
                'Joined, then left',
                'Not joined'
              ])
                _Chip(
                    label: joined,
                    selected: _joined == joined,
                    onTap: () => setState(() => _joined = joined)),
            ],
          ),
          const SizedBox(height: RvmSpacing.lg),
          const TeamFieldLabel('Joining date he says'),
          TeamOutlineButton(
            label: _joining == null
                ? 'Pick date'
                : 'Joining date: ${placementFullDay(_joining)}',
            icon: Icons.calendar_today_outlined,
            block: true,
            onPressed: _pickJoining,
          ),
          const SizedBox(height: RvmSpacing.lg),
          _Question(
            prompt: 'Testimonial video',
            children: [
              for (final t in const ['Sent already', 'Will send', 'Said no'])
                _Chip(
                    label: t,
                    selected: _testimonial == t,
                    onTap: () => setState(() => _testimonial = t)),
            ],
          ),
        ],
        if (_connected && !_student) ...[
          const SizedBox(height: RvmSpacing.lg),
          const TeamFieldLabel('Spoke to'),
          TeamField(
            label: 'Name and role at the company',
            child: TextField(
              controller: _spokeTo,
              maxLines: 1,
              decoration: const InputDecoration(hintText: 'Name and role'),
            ),
          ),
          const SizedBox(height: RvmSpacing.lg),
          _Question(
            prompt: 'Does the company confirm he joined?',
            children: [
              for (final c in const ['Yes', 'No', 'Not sure'])
                _Chip(
                    label: c,
                    selected: _confirms == c,
                    onTap: () => setState(() => _confirms = c)),
            ],
          ),
          const SizedBox(height: RvmSpacing.lg),
          _Question(
            prompt: 'Role and date match what he sent?',
            children: [
              for (final m in const ['Match', 'Different'])
                _Chip(
                    label: m,
                    selected: _matches == m,
                    onTap: () => setState(() => _matches = m)),
            ],
          ),
        ],
        if (!_connected) ...[
          const SizedBox(height: RvmSpacing.lg),
          const TeamFieldLabel('Try again in'),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              _Chip(
                  label: 'No reminder',
                  selected: _retryAt == null,
                  onTap: () => setState(() => _retryAt = null)),
              _Chip(
                  label: '1 hour',
                  selected: _retryAt != null &&
                      _retryAt!.difference(DateTime.now()).inMinutes <= 61,
                  onTap: () => _setRetry(const Duration(hours: 1))),
              _Chip(
                  label: 'Tomorrow',
                  selected: _retryAt != null &&
                      _retryAt!.difference(DateTime.now()).inHours >= 23,
                  onTap: () => _setRetry(const Duration(days: 1))),
              _Chip(
                  label: 'In 3 days',
                  selected: _retryAt != null &&
                      _retryAt!.difference(DateTime.now()).inDays >= 2,
                  onTap: () => _setRetry(const Duration(days: 3))),
            ],
          ),
        ],
        const SizedBox(height: RvmSpacing.lg),
        TeamFieldLabel(_connected ? 'Remark (required)' : 'Remark'),
        TeamField(
          label: _student && _connected
              ? 'What he said'
              : (_connected ? 'Remark' : 'Optional'),
          child: TextField(
            controller: _remark,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(hintText: 'Remark'),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: RvmSpacing.xs),
          Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
        ],
        const SizedBox(height: RvmSpacing.lg),
        TeamFadeButton(
          label: _connected
              ? (_student ? 'Save the student call' : 'Save the company call')
              : 'Save the call',
          size: TeamButtonSize.xl,
          block: true,
          busy: _saving,
          onPressed: _saving ? null : () => _save(proof),
        ),
        if (_connected && !_student) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(
            'They mentioned openings? The remark also goes on the company\'s timeline.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
      ],
    );
  }

  Future<void> _pickJoining() async {
    final picked = await pickStage2Date(
        context, _joining ?? DateTime.now().subtract(const Duration(days: 7)));
    if (picked != null && mounted) setState(() => _joining = picked);
  }

  void _setRetry(Duration after) =>
      setState(() => _retryAt = DateTime.now().add(after));

  Future<void> _save(PlacementVerification proof) async {
    final remark = _remark.text.trim();
    if (_connected && remark.isEmpty) {
      setState(() => _error = 'Write a remark before saving.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final confirmed = _connected &&
        (_student
            ? (_joined == 'Yes, still working' ||
                _joined == 'Joined, then left')
            : _confirms == 'Yes');
    final lines = <String>[
      if (_connected && _student) ...[
        'Joined: $_joined',
        if (_joining != null) 'Joining date: ${placementFullDay(_joining)}',
        'Testimonial: $_testimonial',
      ],
      if (_connected && !_student) ...[
        if (_spokeTo.text.trim().isNotEmpty)
          'Spoke to: ${_spokeTo.text.trim()}',
        'Company confirms: $_confirms',
        'Role and date: $_matches',
      ],
      if (remark.isNotEmpty) remark,
    ];
    final key = 'place-call-${DateTime.now().microsecondsSinceEpoch}';
    final client = teamPlacementRemoteOrNull();
    try {
      if (client != null) {
        final outcome = !_connected
            ? 'not_reached'
            : (confirmed ? 'confirmed' : 'not_confirmed');
        await client.verificationCall(
          proof.id,
          kind: widget.kind,
          outcome: outcome,
          note: lines.join('\n'),
          joinedStatus: _connected && _student ? _joinedStatus : null,
          joinedDate: _connected && _student && _joining != null
              ? stage2Day(_joining!)
              : null,
          testimonialStatus: _connected && _student ? _testimonialStatus : null,
          testimonial:
              _connected && _student && remark.isNotEmpty ? remark : null,
          spokeTo: _connected && !_student ? _spokeTo.text.trim() : null,
          companyConfirms: _connected && !_student ? _companyConfirms : null,
          roleDateMatch: _connected && !_student ? _roleDateMatch : null,
          studentJoined: _studentJoined,
          companyConfirmed: _companyConfirmed,
          roleMatched: _roleMatched,
          key: key,
        );
        if (!_connected && _retryAt != null) {
          await client.callRetry(
            proof.id,
            kind: widget.kind,
            retryAt: _retryAt!.toUtc().toIso8601String(),
            note: remark.isEmpty ? null : remark,
            key: 'place-retry-${DateTime.now().microsecondsSinceEpoch}',
          );
        }
      } else {
        await stage2Repository().placementCall(
          proof.id,
          kind: widget.kind,
          outcome: confirmed ? 'confirmed' : 'not_connected',
          note: lines.join('\n'),
          key: key,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Call saved.')));
      Navigator.of(context).maybePop();
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = failure.message;
        });
      }
    }
  }
}
