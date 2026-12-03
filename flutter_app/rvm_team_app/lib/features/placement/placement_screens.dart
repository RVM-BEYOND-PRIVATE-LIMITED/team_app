import 'dart:async';
import 'dart:io';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../bloc/team_auth_bloc.dart';
import '../../data/datasources/team_placement_remote_data_source.dart';
import '../../domain/team_placement_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/secure_scope.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import 'placement_shared.dart';

const _followupTabs = ['today', 'overdue', 'upcoming', 'closed'];
const _proofStatuses = ['pending', 'flagged', 'done'];

typedef _FollowupResult = ({
  List<PlacementFollowup>? rows,
  Failure? failure,
});
typedef _ProofResult = ({
  List<PlacementVerification>? rows,
  Failure? failure,
});

Future<_FollowupResult> _followupsFor(String tab) async {
  final repo = stage2RepositoryOrNull();
  if (repo == null) return (rows: null, failure: null);
  try {
    return (rows: await repo.companyFollowups(tab: tab), failure: null);
  } on Failure catch (failure) {
    return (rows: null, failure: failure);
  } catch (_) {
    return (rows: null, failure: null);
  }
}

Future<_ProofResult> _proofsFor(String status) async {
  final repo = stage2RepositoryOrNull();
  if (repo == null) return (rows: null, failure: null);
  try {
    return (rows: await repo.verifications(status: status), failure: null);
  } on Failure catch (failure) {
    return (rows: null, failure: failure);
  } catch (_) {
    return (rows: null, failure: null);
  }
}

class _PlacementData {
  const _PlacementData({
    required this.access,
    required this.today,
    required this.overdue,
    required this.upcoming,
    required this.closed,
    required this.pending,
    required this.flagged,
    required this.done,
    this.failure,
    this.summary,
    this.nextCompany,
    this.callers,
    this.followupCounts,
    this.proofCounts,
  });

  final TeamAccess? access;
  final List<PlacementFollowup>? today, overdue, upcoming, closed;
  final List<PlacementVerification>? pending, flagged, done;
  final Failure? failure;
  final PlacementSummary? summary;
  final PlacementNextCompany? nextCompany;
  final PlacementCallers? callers;
  final PlacementFollowupCounts? followupCounts;
  final PlacementProofCounts? proofCounts;

  List<PlacementVerification> get openProofs => [
        ...?pending,
        ...?flagged,
      ];

  List<PlacementVerification> get allProofs => [
        ...?pending,
        ...?flagged,
        ...?done,
      ];

  List<PlacementFollowup> get openFollowups => [
        ...?overdue,
        ...?today,
      ].where((f) => !f.isClosed).toList();

  static Future<_PlacementData> load({
    bool withNext = false,
    bool withCallers = false,
    bool withCounts = false,
  }) async {
    final repo = stage2RepositoryOrNull();
    if (repo == null) {
      throw const ServerFailure('Placement is not available in this build.');
    }
    TeamAccess? access;
    try {
      access = (await repo.accessSafe()).data;
    } catch (_) {
      access = null;
    }
    final follows = await Future.wait(_followupTabs.map(_followupsFor));
    final proofs = await Future.wait(_proofStatuses.map(_proofsFor));
    final firstFailure = [
      ...follows.map((r) => r.failure),
      ...proofs.map((r) => r.failure),
    ].whereType<Failure>().firstOrNull;
    // A screen can still draw the lists that answered. Only when every list
    // failed is there nothing real to show.
    final anyFollow = follows.any((r) => r.rows != null);
    final anyProof = proofs.any((r) => r.rows != null);
    if (!anyFollow && !anyProof) {
      throw firstFailure ?? const ServerFailure('Could not load this.');
    }
    // The Pack 06 shapes ride on top of the lists: when the client is present
    // every read is best-effort, so a single missing shape hides its control
    // instead of taking the screen down.
    final client = teamPlacementRemoteOrNull();
    PlacementSummary? summary;
    PlacementNextCompany? next;
    PlacementCallers? callers;
    PlacementFollowupCounts? followupCounts;
    PlacementProofCounts? proofCounts;
    if (client != null) {
      final reads = <Future<Object?>>[
        _quiet(client.summary()),
        if (withNext) _quiet(client.nextCompany()),
        if (withCallers) _quiet(client.callers()),
        if (withCounts) _quiet(client.followupCounts()),
        if (withCounts) _quiet(client.proofCounts()),
      ];
      final answers = await Future.wait(reads);
      var i = 0;
      summary = answers[i++] as PlacementSummary?;
      if (withNext) next = answers[i++] as PlacementNextCompany?;
      if (withCallers) callers = answers[i++] as PlacementCallers?;
      if (withCounts) {
        followupCounts = answers[i++] as PlacementFollowupCounts?;
        proofCounts = answers[i++] as PlacementProofCounts?;
      }
    }
    return _PlacementData(
      access: access,
      today: follows[0].rows,
      overdue: follows[1].rows,
      upcoming: follows[2].rows,
      closed: follows[3].rows,
      pending: proofs[0].rows,
      flagged: proofs[1].rows,
      done: proofs[2].rows,
      failure: firstFailure,
      summary: summary,
      nextCompany: next,
      callers: callers,
      followupCounts: followupCounts,
      proofCounts: proofCounts,
    );
  }
}

/// A best-effort Pack 06 read: a failure is null, never a thrown screen.
Future<T?> _quiet<T>(Future<T> call) async {
  try {
    return await call;
  } catch (_) {
    return null;
  }
}

String _count(int? value) => value == null ? '—' : '$value';

AppRole? _currentRole() {
  if (!GetIt.instance.isRegistered<TeamAuthBloc>()) return null;
  return GetIt.instance<TeamAuthBloc>().state.identity?.role;
}

/// The server's verification detail as the Stage 2 task the existing cards
/// draw. The detail-only values (payout, pre-check, structured calls) stay in
/// the detail and are drawn alongside.
PlacementVerification? _verificationFromDetail(
    PlacementVerificationDetail? detail) {
  if (detail == null) return null;
  final t = detail.task;
  final proof = detail.proof;
  final student = detail.callFor('student');
  final company = detail.callFor('company');
  return PlacementVerification(
    id: t.id,
    studentName: t.studentName,
    company: t.company,
    role: t.role,
    source: t.source ?? '',
    createdAt: t.createdAt,
    ageDays: t.ageDays,
    flagged: t.status == 'flagged',
    status: t.status ?? 'pending',
    hasProof: proof?.available == true,
    studentCall: student?.at,
    companyCall: company?.at,
    studentCallConfirmed: student == null
        ? null
        : (student.confirmed || student.outcome == 'confirmed'),
    companyCallConfirmed: company == null
        ? null
        : (company.confirmed || company.outcome == 'confirmed'),
    studentCallNote: student?.note ?? student?.testimonial,
    companyCallNote: company?.note,
    salary:
        proof?.salaryPaise == null ? null : placementMoney(proof!.salaryPaise),
    joiningDate: proof?.joiningDate,
    sentAt: proof?.sentAt,
    alreadyRewarded: detail.alreadyRewarded,
    rewardStatus: detail.payoutSummary?.status,
    payoutStatus: detail.payoutSummary?.status,
    marketingConsent: detail.marketingConsent?.available == true
        ? (detail.marketingConsent!.granted ? 'Granted' : 'Not granted')
        : null,
    approvedBy: proof?.approvedByName,
    approvedAt: proof?.approvedAt,
    rejectionReason: proof?.rejectionReason,
  );
}

bool _isPlacementHead(AppRole? role) =>
    role == AppRole.hodPlacement ||
    role == AppRole.ceo ||
    role == AppRole.superAdmin;

/// `/placement` — the placement executive's day (Pack 06
/// team.placement_home): four real counts, Start calling, Find a company, the
/// oldest flagged proof, the next companies and the open proof checks.
///
/// "Today so far" comes from the shipped `/team/placement/summary`; a count
/// the server does not send stays blank rather than invented.
class PlacementHomeScreen extends StatefulWidget {
  const PlacementHomeScreen({super.key});

  @override
  State<PlacementHomeScreen> createState() => _PlacementHomeScreenState();
}

class _PlacementHomeScreenState extends State<PlacementHomeScreen> {
  Future<_PlacementData>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _PlacementData.load(withNext: true);
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: const Text('Placement'),
        ),
        actions: [
          FutureBuilder<_PlacementData>(
            future: _future,
            builder: (context, snapshot) {
              final onShift = snapshot.data?.access?.onShift;
              if (onShift != true) return const SizedBox.shrink();
              return Center(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: const TeamHeaderPill(label: 'On shift', good: true),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<_PlacementData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading placement…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final data = snapshot.data!;
          final access = data.access;
          if (access != null && !access.punchedIn) {
            return _locked(
              title: 'Punch in to use Placement',
              message:
                  'Company numbers, student details and proof checks open only while you are punched in on your shift.',
              action: 'Go to punch in',
              onAction: () => context.push('/me/punch').then((_) => _load()),
            );
          }
          if (access != null && !access.onShift) {
            return _locked(
              title: 'Outside your shift',
              message:
                  'Company numbers, student details and proof checks open only during your shift.',
              action: 'Check again',
              onAction: _load,
            );
          }
          return _body(data);
        },
      ),
    );
  }

  Widget _locked({
    required String title,
    required String message,
    required String action,
    required VoidCallback onAction,
  }) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        const SizedBox(height: RvmSpacing.s16),
        Icon(Icons.lock_outline_rounded, size: 52, color: p.primary),
        const SizedBox(height: RvmSpacing.s3),
        Text(title,
            textAlign: TextAlign.center,
            style: RvmType.h2.copyWith(color: p.text)),
        const SizedBox(height: RvmSpacing.sm),
        Text(message,
            textAlign: TextAlign.center,
            style: RvmType.bodySm.copyWith(color: p.textMuted)),
        const SizedBox(height: RvmSpacing.lg),
        Center(
          child: TeamDarkButton(
              label: action, icon: Icons.fingerprint, onPressed: onAction),
        ),
        const SizedBox(height: RvmSpacing.md),
        Text('CEO and Super Admin are not locked.',
            textAlign: TextAlign.center,
            style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }

  Widget _body(_PlacementData data) {
    final p = context.palette;
    final openFollowups = data.openFollowups
      ..sort((a, b) {
        final da = a.followUpDate ?? DateTime(9999);
        final db = b.followUpDate ?? DateTime(9999);
        return da.compareTo(db);
      });
    final proofs = [...data.openProofs]
      ..sort((a, b) => b.ageDays.compareTo(a.ageDays));
    final flagged = [
      ...?data.flagged,
      ...proofs.where((p) => p.flagged || p.ageDays >= 14),
    ];
    final flaggedCard = flagged.firstOrNull;
    final nothingDue = openFollowups.isEmpty &&
        proofs.isEmpty &&
        (data.upcoming?.isEmpty ?? true);
    final counts = data.followupCounts ?? data.summary?.followups;
    final proofCounts = data.proofCounts ?? data.summary?.proofs;
    final dueToday = counts?.today ?? data.today?.length;
    final overdue = counts?.overdue ?? data.overdue?.length;
    final openProofs = proofCounts?.open ?? data.openProofs.length;
    final lateProofs = proofCounts?.late ?? data.flagged?.length;
    final next = data.nextCompany?.row;
    return RefreshIndicator(
      onRefresh: () async {
        _load();
        try {
          await _future;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          TeamSummaryBlock(children: [
            TeamStatRow(stats: [
              TeamStat(
                value: _count(dueToday),
                label: 'Due today',
                onTap: () => context.push('/placement/followups?bucket=today'),
              ),
              TeamStat(
                value: _count(overdue),
                label: 'Overdue',
                danger: (overdue ?? 0) > 0,
                onTap: () =>
                    context.push('/placement/followups?bucket=overdue'),
              ),
              TeamStat(
                value: _count(openProofs),
                label: 'Proofs',
                onTap: () => context.push('/placement/proofs'),
              ),
              TeamStat(
                value: _count(lateProofs),
                label: 'Late',
                danger: (lateProofs ?? 0) > 0,
                onTap: () => context.push('/placement/proofs?bucket=late'),
              ),
            ]),
            TeamFadeButton(
              label: 'Start calling',
              icon: Icons.play_arrow_rounded,
              size: TeamButtonSize.xl,
              block: true,
              onPressed: () => _startCalling(openFollowups, next: next),
            ),
            TeamOutlineButton(
              label: 'Find a company',
              icon: Icons.search_rounded,
              size: TeamButtonSize.md,
              block: true,
              onPressed: () => context.push('/placement/followups?search=1'),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data.summary?.todaySoFar != null) ...[
                  _TodaySoFarCard(summary: data.summary!),
                  const SizedBox(height: RvmSpacing.lg),
                ],
                if (nothingDue)
                  _CaughtUp(data: data)
                else ...[
                  if (flaggedCard != null) ...[
                    PlacementBadNote(
                      title: 'Proof check past 14 days',
                      message:
                          '${flaggedCard.studentName ?? 'Student'} · ${flaggedCard.company ?? 'Company'}. '
                          '${flaggedCard.companyConfirmed ? 'Both calls are done.' : 'The company has not been called yet.'} '
                          'The Head of Placement can see this.',
                      child: TeamDarkButton(
                        label: 'Open the check',
                        size: TeamButtonSize.md,
                        block: true,
                        onPressed: () => context
                            .push('/placement/verify/${flaggedCard.id}')
                            .then((_) => _load()),
                      ),
                    ),
                    const SizedBox(height: RvmSpacing.lg),
                  ],
                  if (next != null || openFollowups.isNotEmpty) ...[
                    const TeamSectionHeader(
                        title: 'Call next', caption: 'Overdue first'),
                    const SizedBox(height: RvmSpacing.sm),
                    if (next != null)
                      PlacementCompanyCard(
                        followup: next,
                        onTap: () => context.push(
                            '/placement/company/${next.entryId}',
                            extra: next),
                        onCall: () => startPlacementCall(context, next),
                      )
                    else
                      for (var i = 0;
                          i < openFollowups.take(3).length;
                          i++) ...[
                        if (i > 0) const SizedBox(height: RvmSpacing.s3),
                        PlacementCompanyCard(
                          followup: openFollowups[i],
                          onTap: () => context.push(
                              '/placement/company/${openFollowups[i].entryId}',
                              extra: openFollowups[i]),
                          onCall: () =>
                              startPlacementCall(context, openFollowups[i]),
                        ),
                      ],
                    if (data.nextCompany?.remaining != null) ...[
                      const SizedBox(height: RvmSpacing.sm),
                      _NextRemaining(
                        next: data.nextCompany!,
                        onNext: next == null
                            ? null
                            : () => startPlacementCall(context, next),
                      ),
                    ],
                    const SizedBox(height: RvmSpacing.lg),
                  ],
                  if (proofs.isNotEmpty) ...[
                    const TeamSectionHeader(
                        title: 'Proof checks', caption: 'Oldest first'),
                    const SizedBox(height: RvmSpacing.sm),
                    TeamListCard(rows: [
                      for (final proof in proofs)
                        TeamListRow(
                          leading: SizedBox(
                            width: 54,
                            child: Text('Day ${proof.ageDays + 1}',
                                style: RvmType.mono.copyWith(
                                    color: proof.flagged
                                        ? p.danger
                                        : p.textMuted)),
                          ),
                          title:
                              '${proof.studentName ?? 'Student'} · ${proof.company ?? 'Company'}',
                          subtitle: proof.waitingForLetter
                              ? 'Waiting for the letter'
                              : proof.canApprove
                                  ? 'Both calls done · ready to approve'
                                  : proof.studentConfirmed
                                      ? 'Student confirmed · call the company'
                                      : 'Student not called',
                          onTap: () => context
                              .push('/placement/verify/${proof.id}')
                              .then((_) => _load()),
                        ),
                    ]),
                    const SizedBox(height: RvmSpacing.lg),
                  ],
                ],
                TeamListCard(rows: [
                  TeamListRow(
                    icon: Icons.call_outlined,
                    title: 'Company follow-ups',
                    subtitle: _followupSummary(data),
                    onTap: () => context.push('/placement/followups'),
                  ),
                  TeamListRow(
                    icon: Icons.fact_check_outlined,
                    title: 'Proof checks',
                    subtitle: _proofSummary(data),
                    onTap: () => context.push('/placement/proofs'),
                  ),
                  TeamListRow(
                    icon: Icons.open_in_new_rounded,
                    title: 'Jobs, drives and the Data Bank',
                    subtitle: 'Open on Campus in the browser',
                    onTap: () => launchUrl(Uri.parse(placementCampusUrl),
                        mode: LaunchMode.externalApplication),
                  ),
                  if (_isPlacementHead(_currentRole()))
                    TeamListRow(
                      icon: Icons.groups_outlined,
                      title: 'Placement team',
                      subtitle: 'Every caller and every branch',
                      onTap: () => context.push('/placement/hop'),
                    ),
                  TeamListRow(
                    icon: Icons.fingerprint,
                    title: 'Go to punch in',
                    subtitle: 'Shift and phone status',
                    onTap: () => context.push('/me/punch'),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _followupSummary(_PlacementData data) {
    final today = data.today?.length;
    final overdue = data.overdue?.length;
    final upcoming = data.upcoming?.length;
    return [
      if (today != null) '$today today',
      if (overdue != null) '$overdue overdue',
      if (upcoming != null) '$upcoming coming up',
    ].join(' · ');
  }

  String _proofSummary(_PlacementData data) {
    final open = data.openProofs.length;
    final late = data.flagged?.length ?? 0;
    return '$open open · $late past 14 days';
  }

  Future<void> _startCalling(List<PlacementFollowup> queue,
      {PlacementFollowup? next}) async {
    final first = next ?? queue.firstOrNull;
    if (first == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No company is waiting in your list.')));
      return;
    }
    await startPlacementCall(context, first);
  }
}

/// Item 31: today's calls, connected, converted and proofs approved, from the
/// server's own summary. Hidden entirely while the summary is not available.
class _TodaySoFarCard extends StatelessWidget {
  const _TodaySoFarCard({required this.summary});
  final PlacementSummary summary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final today = summary.todaySoFar;
    if (today == null) return const SizedBox.shrink();
    Widget stat(String value, String label, {bool danger = false}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: RvmType.h3.copyWith(
                      color: danger ? p.danger : p.text,
                      fontWeight: FontWeight.w700)),
              Text(label, style: RvmType.caption.copyWith(color: p.textMuted)),
            ],
          ),
        );
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today so far', style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          Row(
            children: [
              stat('${today.calls}', 'Calls'),
              stat('${today.connected}', 'Connected'),
              stat('${today.converted}', 'Converted'),
              if (today.proofsApproved != null)
                stat('${today.proofsApproved}', 'Proofs approved'),
            ],
          ),
        ],
      ),
    );
  }
}

/// Item 35: how many companies are left in each bucket after the one offered.
class _NextRemaining extends StatelessWidget {
  const _NextRemaining({required this.next, this.onNext});
  final PlacementNextCompany next;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final remaining = next.remaining;
    return Row(
      children: [
        Expanded(
          child: Text(
            [
              if (remaining != null) '${next.bucketLabel} first',
              if (remaining != null)
                '${remaining.overdue} overdue · ${remaining.today} called today · ${remaining.newToday} new',
              '${next.total} left',
            ].join(' · '),
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ),
        if (onNext != null)
          TeamTextButton(label: 'Next company', onPressed: onNext),
      ],
    );
  }
}

class _CaughtUp extends StatelessWidget {
  const _CaughtUp({required this.data});
  final _PlacementData data;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        const SizedBox(height: RvmSpacing.lg),
        Icon(Icons.check_circle_outline_rounded, size: 52, color: p.primary),
        const SizedBox(height: RvmSpacing.s3),
        Text('All caught up',
            textAlign: TextAlign.center,
            style: RvmType.h2.copyWith(color: p.text)),
        const SizedBox(height: RvmSpacing.sm),
        Text(
          'No company follow-up or proof check is due. New companies land in your list at midnight, every day except Sunday.',
          textAlign: TextAlign.center,
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.lg),
      ],
    );
  }
}

/// `/placement/followups` — the companies by follow-up (Pack 06
/// team.placement_followups). The bucket chips and their counts come from the
/// shipped counts route; the search uses `/team/placement/company-followups/
/// search`, which covers the caller's own queue (Campus exposes no Data Bank
/// search service).
class PlacementFollowupsScreen extends StatefulWidget {
  const PlacementFollowupsScreen({
    super.key,
    this.initialBucket = 'overdue',
    this.openSearch = false,
  });

  final String initialBucket;
  final bool openSearch;

  @override
  State<PlacementFollowupsScreen> createState() =>
      _PlacementFollowupsScreenState();
}

class _PlacementFollowupsScreenState extends State<PlacementFollowupsScreen> {
  static const _labels = {
    'overdue': 'Overdue',
    'today': 'Today',
    'upcoming': 'Coming up',
    'closed': 'Closed',
  };

  late String _bucket = _labels.containsKey(widget.initialBucket)
      ? widget.initialBucket
      : 'overdue';
  late bool _searching = widget.openSearch;
  final _search = TextEditingController();
  Future<_PlacementData>? _future;
  Timer? _searchDebounce;
  PlacementCompanySearch? _remoteSearch;
  Failure? _searchFailure;
  bool _searchBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load() => setState(() {
        _future = _PlacementData.load(withCounts: true);
      });

  List<PlacementFollowup> _rows(_PlacementData data) => switch (_bucket) {
        'today' => data.today ?? const [],
        'upcoming' => data.upcoming ?? const [],
        'closed' => data.closed ?? const [],
        _ => data.overdue ?? const [],
      };

  List<PlacementFollowup> _all(_PlacementData data) => [
        ...?data.today,
        ...?data.overdue,
        ...?data.upcoming,
        ...?data.closed,
      ];

  int? _bucketCount(_PlacementData data, String key) {
    final counts = data.followupCounts ?? data.summary?.followups;
    return switch (key) {
      'today' => counts?.today ?? data.today?.length,
      'overdue' => counts?.overdue ?? data.overdue?.length,
      'upcoming' => counts?.upcoming ?? data.upcoming?.length,
      'closed' => counts?.closed ?? data.closed?.length,
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: placementTitle(
            _searching ? 'Find a company' : 'Company follow-ups'),
        actions: _searching
            ? [
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ]
            : [
                IconButton(
                  tooltip: 'Find a company',
                  onPressed: () => setState(() => _searching = true),
                  icon: const Icon(Icons.search_rounded),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
      ),
      body: FutureBuilder<_PlacementData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading company follow-ups…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          return _buildBody(snapshot.data!);
        },
      ),
    );
  }

  Widget _buildBody(_PlacementData data) {
    final p = context.palette;
    if (_searching) return _searchBody(data);
    final rows = _rows(data);
    final selectedFailure =
        data.failure != null && _bucketCount(data, _bucket) == null;
    return RefreshIndicator(
      onRefresh: () async {
        _load();
        try {
          await _future;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: [
              for (final entry in _labels.entries)
                ChoiceChip(
                  selected: _bucket == entry.key,
                  onSelected: (_) => setState(() => _bucket = entry.key),
                  label: TeamFitText(
                    entry.key == 'closed'
                        ? entry.value
                        : '${entry.value} ${_count(_bucketCount(data, entry.key))}',
                    oneLine: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamDarkButton(
            label: 'Start calling · ${_labels[_bucket]}',
            icon: Icons.play_arrow_rounded,
            block: true,
            onPressed: rows.isEmpty
                ? null
                : () => startPlacementCall(context, rows.first),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(
            rows.isEmpty
                ? 'No companies in ${_labels[_bucket]}.'
                : '${rows.length} ${rows.length == 1 ? 'company' : 'companies'} · oldest follow-up first',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.s3),
          if (selectedFailure)
            stage2Failure(data.failure, onRetry: _load)
          else if (rows.isEmpty)
            _emptyBucket()
          else
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: RvmSpacing.s3),
              PlacementCompanyCard(
                followup: rows[i],
                readOnly: rows[i].isMine == false,
                onTap: () => context.push(
                    '/placement/company/${rows[i].entryId}',
                    extra: rows[i]),
                onCall: rows[i].isMine == false
                    ? null
                    : () => startPlacementCall(context, rows[i]),
              ),
            ],
        ],
      ),
    );
  }

  Widget _emptyBucket() {
    final p = context.palette;
    return Column(
      children: [
        const SizedBox(height: RvmSpacing.s12),
        Icon(
            _bucket == 'overdue'
                ? Icons.check_circle_outline_rounded
                : Icons.inbox_outlined,
            size: 52,
            color: p.primary),
        const SizedBox(height: RvmSpacing.s3),
        Text(
          _bucket == 'overdue'
              ? 'Nothing overdue'
              : 'Nothing in ${_labels[_bucket]}',
          textAlign: TextAlign.center,
          style: RvmType.h2.copyWith(color: p.text),
        ),
        const SizedBox(height: RvmSpacing.sm),
        Text(
          _bucket == 'overdue'
              ? 'Every follow-up is on time.'
              : 'Companies appear here when their follow-up falls in this list.',
          textAlign: TextAlign.center,
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  /// Item 34: the search is the server's, three letters or more. It searches
  /// the Campus dialer queues this login may read (a head may search the
  /// team's), and every row says whose it is; another caller's row stays
  /// read-only with a masked number. Without the client it falls back to the
  /// rows already loaded, as the old screen did.
  void _onSearchChanged(String value) {
    final query = value.trim();
    _searchDebounce?.cancel();
    final client = teamPlacementRemoteOrNull();
    if (client == null) {
      setState(() {});
      return;
    }
    if (query.length < 3) {
      setState(() {
        _remoteSearch = null;
        _searchFailure = null;
        _searchBusy = false;
      });
      return;
    }
    setState(() {
      _searchBusy = true;
      _searchFailure = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final out = await client.searchCompanies(query);
        if (!mounted || _search.text.trim() != query) return;
        setState(() {
          _remoteSearch = out;
          _searchBusy = false;
        });
      } on Failure catch (failure) {
        if (!mounted || _search.text.trim() != query) return;
        setState(() {
          _searchFailure = failure;
          _searchBusy = false;
          _remoteSearch = null;
        });
      }
    });
  }

  Widget _searchBody(_PlacementData data) {
    final p = context.palette;
    final query = _search.text.trim().toLowerCase();
    final client = teamPlacementRemoteOrNull();
    final remoteSearch = client != null &&
            query.length >= 3 &&
            (_remoteSearch?.q ?? '').toLowerCase() == query
        ? _remoteSearch
        : null;
    final local = query.length < 3
        ? const <PlacementFollowup>[]
        : _all(data)
            .where((f) => (f.companyName ?? '').toLowerCase().contains(query))
            .toList();
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        TeamField(
          label: 'Company name',
          child: TextField(
            controller: _search,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(hintText: 'Company name'),
            onChanged: _onSearchChanged,
          ),
        ),
        const SizedBox(height: RvmSpacing.sm),
        Text(
          client == null
              ? 'Searches the companies loaded here. The server search is used when the placement client is available.'
              : 'Searches the Campus dialer queues you can open. Three letters or more; another caller\'s company is read-only and its number stays masked.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.md),
        if (query.length < 3)
          Text('Type 3 letters or more.',
              style: RvmType.bodySm.copyWith(color: p.textMuted))
        else if (_searchBusy && client != null)
          const AppLoading(label: 'Searching companies…')
        else if (_searchFailure != null && remoteSearch == null)
          stage2Failure(_searchFailure,
              onRetry: () => _onSearchChanged(_search.text))
        else if (remoteSearch != null)
          remoteSearch.rows.isEmpty
              ? AppEmpty(
                  message: 'No company matches “${_search.text.trim()}”.')
              : TeamListCard(rows: [
                  for (final row in remoteSearch.rows)
                    TeamListRow(
                      icon: Icons.factory_outlined,
                      title: row.companyName ?? 'Company',
                      subtitle: [
                        if ((row.city ?? '').isNotEmpty) row.city!,
                        row.readOnly
                            ? 'allotted to ${row.ownerName ?? 'someone else'}'
                            : 'yours',
                        row.phoneMasked ?? 'Number masked',
                      ].join(' · '),
                      onTap: () => context.push(
                          '/placement/company/${row.entryId}',
                          extra: row.followup),
                    ),
                ])
        else if (local.isEmpty)
          AppEmpty(message: 'No company matches “${_search.text.trim()}”.')
        else
          TeamListCard(rows: [
            for (final f in local)
              TeamListRow(
                icon: Icons.factory_outlined,
                title: f.companyName ?? 'Company',
                subtitle: [
                  if ((f.city ?? '').isNotEmpty) f.city!,
                  if (f.isMine == false)
                    'allotted to ${f.ownerName ?? 'someone else'}'
                  else
                    'yours',
                  placementFollowupState(f).toLowerCase(),
                ].join(' · '),
                onTap: () =>
                    context.push('/placement/company/${f.entryId}', extra: f),
              ),
          ]),
        if (remoteSearch?.truncated == true) ...[
          const SizedBox(height: RvmSpacing.sm),
          Text(
              'Showing the first 50 companies. Type more letters to narrow it.',
              style: RvmType.caption.copyWith(color: p.textMuted)),
        ],
        const SizedBox(height: RvmSpacing.md),
        TeamCard(
          variant: TeamCardVariant.highlight,
          child: Text(
            'Not in the Data Bank? Add it on Campus. One company is one record.',
            style: RvmType.bodySm.copyWith(color: p.text),
          ),
        ),
      ],
    );
  }
}

/// `/placement/proofs` — every proof against the 14-day clock (Pack 06
/// team.placement_proofs).
class PlacementProofsScreen extends StatefulWidget {
  const PlacementProofsScreen({super.key, this.initialBucket = 'due'});

  final String initialBucket;

  @override
  State<PlacementProofsScreen> createState() => _PlacementProofsScreenState();
}

class _PlacementProofsScreenState extends State<PlacementProofsScreen> {
  late String _bucket = switch (widget.initialBucket) {
    'late' || 'past' => 'late',
    'waiting' => 'waiting',
    'done' => 'done',
    _ => 'due',
  };
  Future<_PlacementData>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _PlacementData.load(withCounts: true);
      });

  List<PlacementVerification> _open(_PlacementData data) => [
        ...?data.pending,
        ...?data.flagged,
      ];

  List<PlacementVerification> _due(_PlacementData data) => _open(data)
      .where((p) => !p.flagged && p.ageDays < 14 && p.hasProof)
      .toList();

  List<PlacementVerification> _late(_PlacementData data) =>
      _open(data).where((p) => p.flagged || p.ageDays >= 14).toList();

  List<PlacementVerification> _waiting(_PlacementData data) =>
      _open(data).where((p) => p.waitingForLetter).toList();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: placementTitle('Proof checks'), actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ]),
      body: FutureBuilder<_PlacementData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading proof checks…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          return _body(snapshot.data!);
        },
      ),
    );
  }

  Widget _body(_PlacementData data) {
    final p = context.palette;
    final open = _open(data);
    final late = _late(data);
    final due = _due(data);
    final waiting = _waiting(data);
    final done = data.done ?? const <PlacementVerification>[];
    final counts = data.proofCounts ?? data.summary?.proofs;
    final openCount = counts?.open ?? open.length;
    final lateCount = counts?.late ?? late.length;
    final dueCount = counts == null
        ? due.length
        : (openCount - lateCount).clamp(0, openCount);
    final waitingCount = counts?.waitingForStudent ?? waiting.length;
    final rows = switch (_bucket) {
      'late' => late,
      'waiting' => waiting,
      'done' => const <PlacementVerification>[],
      _ => due,
    };
    final approved = done.where((p) => p.doneLabel != 'Rejected').length;
    final paid = done
        .where((p) =>
            (p.payoutStatus ?? '').toLowerCase() == 'paid' ||
            (p.rewardStatus ?? '').toLowerCase() == 'paid')
        .length;
    return RefreshIndicator(
      onRefresh: () async {
        _load();
        try {
          await _future;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          TeamSummaryBlock(children: [
            TeamStatRow(stats: [
              TeamStat(value: '$openCount', label: 'Open'),
              TeamStat(
                  value: '$lateCount', label: 'Late', danger: lateCount > 0),
              TeamStat(value: '$approved', label: 'Approved'),
              TeamStat(value: '$paid', label: 'Paid'),
            ]),
            Text('Approved and paid: this week',
                style: RvmType.caption.copyWith(color: p.shellMuted)),
          ]),
          Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.xs,
                  children: [
                    ChoiceChip(
                      selected: _bucket == 'due',
                      onSelected: (_) => setState(() => _bucket = 'due'),
                      label: TeamFitText('Due $dueCount', oneLine: true),
                    ),
                    ChoiceChip(
                      selected: _bucket == 'late',
                      onSelected: (_) => setState(() => _bucket = 'late'),
                      label:
                          TeamFitText('Past 14 days $lateCount', oneLine: true),
                    ),
                    ChoiceChip(
                      selected: _bucket == 'waiting',
                      onSelected: (_) => setState(() => _bucket = 'waiting'),
                      label: TeamFitText('Waiting for student $waitingCount',
                          oneLine: true),
                    ),
                    ChoiceChip(
                      selected: _bucket == 'done',
                      onSelected: (_) => setState(() => _bucket = 'done'),
                      label: const TeamFitText('Done', oneLine: true),
                    ),
                  ],
                ),
                const SizedBox(height: RvmSpacing.sm),
                if (_bucket == 'due')
                  Text(
                    'Oldest first. Call the student and the company, then approve or reject.',
                    style: RvmType.caption.copyWith(color: p.textMuted),
                  ),
                if (_bucket == 'late') ...[
                  PlacementBadNote(
                    title: 'Past 14 days',
                    message:
                        'The Head of Placement sees every check here. Finish the calls or reject with a reason.',
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if (_bucket == 'waiting') ...[
                  TeamCard(
                    variant: TeamCardVariant.highlight,
                    child: Text(
                      'The company marked these students hired. Each student has been asked in the app to send his offer or joining letter. You can call now; approve opens once the letter arrives.',
                      style: RvmType.bodySm.copyWith(color: p.text),
                    ),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if (_bucket == 'done')
                  done.isEmpty
                      ? AppEmpty(
                          message: 'No closed proof checks.',
                          icon: Icons.fact_check_outlined)
                      : TeamListCard(rows: [
                          for (final proof in done)
                            PlacementProofDoneRow(
                              proof: proof,
                              onTap: () => context
                                  .push('/placement/verify/${proof.id}')
                                  .then((_) => _load()),
                            ),
                        ])
                else if (rows.isEmpty)
                  AppEmpty(
                    message: _bucket == 'due'
                        ? 'No proof to check'
                        : _bucket == 'late'
                            ? 'No check is past 14 days'
                            : 'No student is waiting for a letter',
                    icon: Icons.fact_check_outlined,
                  )
                else
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: RvmSpacing.s3),
                    PlacementProofCard(
                      proof: rows[i],
                      onTap: () => context
                          .push('/placement/verify/${rows[i].id}')
                          .then((_) => _load()),
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `/placement/verify/:id` — the 14-day proof check (Pack 06
/// team.placement_verify). The letter, both calls, the one-reward rule and
/// the decision; the server still decides whether a payout is created.
class PlacementVerifyScreen extends StatefulWidget {
  const PlacementVerifyScreen({super.key, required this.id});
  final String id;
  @override
  State<PlacementVerifyScreen> createState() => _PlacementVerifyScreenState();
}

class _PlacementVerifyScreenState extends State<PlacementVerifyScreen> {
  PlacementVerification? _task;
  PlacementVerificationDetail? _detail;
  List<PlacementVerification> _open = const [];
  bool _busy = false;
  bool _decided = false;
  String? _message;
  Failure? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      PlacementVerificationDetail? detail;
      final client = teamPlacementRemoteOrNull();
      if (client != null) {
        detail = await _quiet(client.verification(widget.id));
      }
      final pending = await stage2Repository().verifications(status: 'pending');
      final flagged = await stage2Repository().verifications(status: 'flagged');
      final done = await stage2Repository().verifications(status: 'done');
      final all = [...pending, ...flagged, ...done];
      final open = [...pending, ...flagged]
        ..sort((a, b) => b.ageDays.compareTo(a.ageDays));
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _task = all.where((t) => t.id == widget.id).firstOrNull ??
            _verificationFromDetail(detail);
        _open = open.where((t) => t.id != widget.id).toList();
        _loading = false;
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
    final task = _task;
    final late = task != null && (task.flagged || task.ageDays >= 14);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: const Text('Proof check'),
        ),
        actions: [
          if (task != null)
            Center(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: TeamHeaderPill(
                  label: 'Day ${task.ageDays + 1} of 14',
                  good: !late,
                ),
              ),
            ),
          const SizedBox(width: RvmSpacing.sm),
        ],
      ),
      body: _loading && task == null
          ? const AppLoading(label: 'Loading the proof…')
          : task == null
              ? stage2Failure(_failure, onRetry: _load)
              : _body(task, late),
    );
  }

  Widget _body(PlacementVerification task, bool late) {
    final p = context.palette;
    final detail = _detail;
    final proof = detail?.proof;
    final payout = detail?.payoutSummary;
    final approveCheck = detail?.approvePrecheck ?? detail?.approveCheck;
    final canApprove = approveCheck?.canApprove ?? task.canApprove;
    final subtitle = [
      if ((task.course ?? '').isNotEmpty) task.course!,
      if ((task.role ?? '').isNotEmpty) task.role!,
    ].join(' · ');
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        TeamSummaryBlock(children: [
          Row(
            children: [
              PlacementStudentAvatar(name: task.studentName),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(task.studentName ?? 'Student',
                        style: RvmType.h2.copyWith(color: p.onShell)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle,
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
                label: task.fromCompany
                    ? 'Company marked hired'
                    : 'Student sent proof',
                tone:
                    task.fromCompany ? TeamPillTone.dark : TeamPillTone.orange,
              ),
              if (task.createdAt != null)
                Text('Task made ${placementDay(task.createdAt)}',
                    style: RvmType.caption.copyWith(color: p.shellMuted)),
            ],
          ),
          PlacementDayClock(ageDays: task.ageDays, onShell: true),
        ]),
        Padding(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_decided || task.isDone) ...[
                _Approved(task: task, proof: proof),
                if (payout?.available == true) ...[
                  const SizedBox(height: RvmSpacing.md),
                  _PayoutCard(
                    payout: payout!,
                    onOpen: () => _openPayout(task),
                  ),
                ],
                const SizedBox(height: RvmSpacing.lg),
                TeamFadeButton(
                  label: 'Next proof check',
                  block: true,
                  onPressed: _open.isEmpty ? null : _next,
                ),
              ] else ...[
                if (late) ...[
                  PlacementBadNote(
                    title:
                        '${task.ageDays - 13} ${task.ageDays - 13 == 1 ? 'day' : 'days'} past the 14-day limit',
                    message:
                        'The Head of Placement has been told. Call the company today, or reject with the reason "Could not confirm in 14 days".',
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if (task.alreadyRewarded) ...[
                  PlacementBadNote(
                    title: 'Already rewarded for this company',
                    message:
                        '${task.studentName ?? 'This student'} already got ₹1,000 for ${task.company ?? 'this company'}. One reward per student per company, so this one cannot be approved. Reject it with that reason.',
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if (task.waitingForLetter) ...[
                  TeamCard(
                    variant: TeamCardVariant.highlight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const TeamPill(label: 'Waiting for his letter'),
                        const SizedBox(height: RvmSpacing.sm),
                        Text(
                          '${task.company ?? 'The company'} marked him hired. He was asked in the app to send his offer or joining letter and his UPI.',
                          style: RvmType.bodySm.copyWith(color: p.text),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                _CallsCard(
                  task: task,
                  detail: detail,
                  busy: _busy,
                  onCall: (kind) =>
                      startPlacementVerifyCall(context, task, kind: kind),
                  onChange: (kind) => context
                      .push('/placement/verify/${task.id}/call/$kind',
                          extra:
                              PlacementVerifyCallArgs(proof: task, kind: kind))
                      .then((_) => _load()),
                ),
                const SizedBox(height: RvmSpacing.md),
                _ProofCard(
                  task: task,
                  proof: proof,
                  onOpen: () => _openProof(task),
                  onPayout: payout?.available == true
                      ? () => _openPayout(task)
                      : null,
                ),
                if (!task.alreadyRewarded) ...[
                  const SizedBox(height: RvmSpacing.md),
                  _RewardCard(
                    task: task,
                    payout: payout,
                    consent: detail?.marketingConsent,
                  ),
                ],
                const SizedBox(height: RvmSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: TeamDangerOutlineButton(
                        label: 'Reject',
                        onPressed: _busy ? null : () => _reject(task),
                      ),
                    ),
                    const SizedBox(width: RvmSpacing.sm),
                    Expanded(
                      child: TeamFadeButton(
                        label: 'Approve',
                        onPressed:
                            _busy || !canApprove ? null : () => _approve(task),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: RvmSpacing.sm),
                Text(
                  canApprove
                      ? 'Approve starts the ₹1,000 payout. The server checks the one-reward rule again.'
                      : 'Approve opens when the letter is in and both calls are confirmed.',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
                if (approveCheck != null && !canApprove) ...[
                  const SizedBox(height: RvmSpacing.sm),
                  _ApproveReasons(reasons: approveCheck.reasons),
                ],
              ],
              if (_message != null) ...[
                const SizedBox(height: RvmSpacing.md),
                Text(_message!, style: RvmType.bodySm.copyWith(color: p.text)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _next() {
    final next = _open.firstOrNull;
    if (next == null) return;
    context.pushReplacement('/placement/verify/${next.id}');
  }

  Future<void> _openProof(PlacementVerification task) async {
    final client = teamPlacementRemoteOrNull();
    if (client != null) {
      PlacementLetter? letter;
      try {
        letter = await client.verificationLetter(task.id);
      } on Failure {
        // The proof route answers the same signed link when the letter
        // metadata route is not there yet.
        try {
          final url = await client.verificationProofUrl(task.id);
          letter = PlacementLetter(url: url);
        } on Failure catch (f) {
          if (mounted) setState(() => _message = f.message);
          return;
        }
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlacementLetterScreen(
            letter: letter!,
            title: task.studentName ?? task.company ?? 'Letter',
          ),
        ),
      );
      return;
    }
    try {
      final url = task.proofUrl?.isNotEmpty == true
          ? task.proofUrl!
          : await stage2Repository().placementProofUrl(task.id);
      if (mounted) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      }
    } on Failure catch (f) {
      if (mounted) setState(() => _message = f.message);
    }
  }

  Future<void> _openPayout(PlacementVerification task) async {
    final client = teamPlacementRemoteOrNull();
    if (client == null) return;
    try {
      final payout = await client.verificationPayout(task.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlacementPayoutScreen(task: task, initial: payout),
        ),
      );
    } on Failure catch (f) {
      if (mounted) setState(() => _message = f.message);
    }
  }

  Future<void> _approve(PlacementVerification task) async {
    setState(() => _busy = true);
    try {
      final out = await stage2Repository().decidePlacement(task.id,
          approve: true,
          note: 'Approved',
          key: 'place-decide-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      setState(() {
        _decided = true;
        _message =
            'Saved. Reward: ${out['reward_created'] == true ? 'created' : out['already_rewarded'] == true ? 'already paid' : 'not created'}';
      });
    } on Failure catch (failure) {
      if (mounted) setState(() => _message = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(PlacementVerification task) async {
    final result = await showTeamSheet<({String reason, String note})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _RejectSheet(),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await stage2Repository().decidePlacement(task.id,
          approve: false,
          note: '${result.reason}\n${result.note}',
          key: 'place-decide-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      setState(() {
        _decided = true;
        _message = 'Rejected. The student is told in the app.';
      });
    } on Failure catch (failure) {
      if (mounted) setState(() => _message = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _CallsCard extends StatelessWidget {
  const _CallsCard({
    required this.task,
    required this.busy,
    required this.onCall,
    required this.onChange,
    this.detail,
  });

  final PlacementVerification task;
  final PlacementVerificationDetail? detail;
  final bool busy;
  final void Function(String kind) onCall;
  final void Function(String kind) onChange;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget step({
      required String number,
      required String title,
      required bool done,
      required String detail,
      required String kind,
      required String callLabel,
      String? contact,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: done ? p.accent : p.surface2,
                shape: BoxShape.circle,
              ),
              child: done
                  ? Icon(Icons.check_rounded, size: 18, color: p.onAccent)
                  : Text(number, style: RvmType.label.copyWith(color: p.text)),
            ),
            const SizedBox(width: RvmSpacing.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: RvmType.body.copyWith(
                          color: p.text, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    done
                        ? detail
                        : '$detail${contact == null ? '' : ' Contact $contact'}',
                    style: RvmType.bodySm.copyWith(color: p.textMuted),
                  ),
                  const SizedBox(height: RvmSpacing.xs),
                  if (done)
                    TeamTextButton(
                      label: 'Change',
                      size: TeamButtonSize.sm,
                      onPressed: busy ? null : () => onChange(kind),
                    )
                  else
                    TeamDarkButton(
                      label: callLabel,
                      size: TeamButtonSize.md,
                      onPressed: busy ? null : () => onCall(kind),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final dStudent = detail?.callFor('student');
    final dCompany = detail?.callFor('company');
    final studentDone = dStudent == null
        ? task.studentConfirmed
        : (dStudent.confirmed || dStudent.outcome == 'confirmed');
    final companyDone = dCompany == null
        ? task.companyConfirmed
        : (dCompany.confirmed || dCompany.outcome == 'confirmed');
    final studentDetail = studentDone
        ? [
            'Confirmed',
            if ((dStudent?.joinedStatus ?? '').isNotEmpty)
              dStudent!.joinedStatus!.replaceAll('_', ' '),
            if (dStudent?.joiningDate != null)
              'joined ${placementDay(dStudent!.joiningDate)}',
            if ((dStudent?.testimonialStatus ?? '').isNotEmpty)
              'video ${dStudent!.testimonialStatus!.replaceAll('_', ' ')}',
            if ((dStudent?.note ?? task.studentCallNote ?? '').isNotEmpty)
              dStudent?.note ?? task.studentCallNote!,
            if (dStudent?.at != null)
              placementDay(dStudent!.at)
            else if (task.studentCall != null)
              placementDay(task.studentCall),
          ].join(' · ')
        : 'Ask: did you join, on what date, are you still there, will you send a short video';
    final companyDetail = companyDone
        ? [
            'Confirmed',
            if ((dCompany?.spokeTo ?? '').isNotEmpty)
              'spoke to ${dCompany!.spokeTo}',
            if ((dCompany?.companyConfirms ?? '').isNotEmpty)
              dCompany!.companyConfirms!.replaceAll('_', ' '),
            if ((dCompany?.roleDateMatch ?? '').isNotEmpty)
              'role and date ${dCompany!.roleDateMatch}',
            if ((dCompany?.note ?? task.companyCallNote ?? '').isNotEmpty)
              dCompany?.note ?? task.companyCallNote!,
            if (dCompany?.at != null)
              placementDay(dCompany!.at)
            else if (task.companyCall != null)
              placementDay(task.companyCall),
          ].join(' · ')
        : 'Ask HR: did he join, role and date';
    final companyContact = [
      if ((task.companyContactName ?? '').isNotEmpty) task.companyContactName!,
      if ((task.companyContactRole ?? '').isNotEmpty) task.companyContactRole!,
      if ((task.companyPhoneMasked ?? '').isNotEmpty) task.companyPhoneMasked!,
    ].join(' · ');
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Two calls', style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          step(
            number: '1',
            title: 'Student',
            done: studentDone,
            detail: studentDetail,
            kind: 'student',
            callLabel: 'Call the student',
          ),
          step(
            number: '2',
            title: 'Company',
            done: companyDone,
            detail: companyDetail,
            kind: 'company',
            callLabel: 'Call the company',
            contact: companyContact.isEmpty ? null : companyContact,
          ),
        ],
      ),
    );
  }
}

class _ProofCard extends StatelessWidget {
  const _ProofCard({
    required this.task,
    required this.onOpen,
    this.proof,
    this.onPayout,
  });
  final PlacementVerification task;
  final PlacementProofDetail? proof;
  final VoidCallback onOpen;
  final VoidCallback? onPayout;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final salary = proof?.salaryPaise != null
        ? placementMoney(proof!.salaryPaise)
        : task.salary;
    final joining = proof?.joiningDate ?? task.joiningDate;
    final sent = proof?.sentAt ?? task.sentAt;
    final letter = proof?.letter;
    final hasLetter = proof == null ? task.hasProof : proof!.available;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What he sent', style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          if ((task.company ?? '').isNotEmpty)
            TeamInfoRow(label: 'Company', value: task.company!),
          if ((task.role ?? '').isNotEmpty)
            TeamInfoRow(label: 'Role', value: task.role!),
          if ((salary ?? '').isNotEmpty)
            TeamInfoRow(label: 'Salary', value: salary!),
          if (joining != null)
            TeamInfoRow(label: 'Joined', value: placementFullDay(joining)),
          if (sent != null)
            TeamInfoRow(label: 'Sent on', value: placementDay(sent)),
          if (task.createdAt != null && sent == null)
            TeamInfoRow(
                label: 'Task made', value: placementDay(task.createdAt)),
          if (proof?.status != null)
            TeamInfoRow(
                label: 'Proof', value: proof!.status!.replaceAll('_', ' ')),
          if (proof?.approvedByName != null)
            TeamInfoRow(label: 'Approved by', value: proof!.approvedByName!),
          if (proof?.approvedAt != null)
            TeamInfoRow(
                label: 'Approved on',
                value: placementDateTime(proof!.approvedAt)),
          if (proof?.rejectionReason != null)
            TeamInfoRow(label: 'Rejection', value: proof!.rejectionReason!),
          if (hasLetter) ...[
            const SizedBox(height: RvmSpacing.sm),
            Container(
              constraints: const BoxConstraints(minHeight: 96),
              padding: const EdgeInsets.all(RvmSpacing.md),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.surface2,
                borderRadius: BorderRadius.circular(RvmRadius.lg),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.description_outlined, color: p.textMuted),
                  const SizedBox(height: RvmSpacing.xs),
                  Text(letter?.documentType ?? 'Offer letter',
                      textAlign: TextAlign.center,
                      style: RvmType.caption.copyWith(color: p.textMuted)),
                ],
              ),
            ),
            const SizedBox(height: RvmSpacing.sm),
            TeamOutlineButton(
              label: 'Open the letter',
              icon: Icons.open_in_new,
              size: TeamButtonSize.md,
              block: true,
              onPressed: onOpen,
            ),
          ] else
            Text('The student has not sent the letter yet.',
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (onPayout != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            TeamTextButton(label: 'Open the payout', onPressed: onPayout),
          ],
        ],
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.task, this.payout, this.consent});
  final PlacementVerification task;
  final PlacementPayoutSummary? payout;
  final PlacementMarketingConsent? consent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final consentText = consent?.available == true
        ? (consent!.granted ? 'Granted' : 'Not granted')
        : task.marketingConsent;
    return TeamCard(
      variant: TeamCardVariant.goodNews,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('₹1,000 cash back', style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Text(
            'Sent automatically to his UPI the moment you approve. No one pays by hand. One reward per student per company, checked by the server.',
            style: RvmType.bodySm.copyWith(color: p.text),
          ),
          if (payout?.available == true) ...[
            const SizedBox(height: RvmSpacing.xs),
            if (payout!.status != null)
              Text('Reward: ${payout!.status!.replaceAll('_', ' ')}',
                  style: RvmType.bodySm.copyWith(color: p.text)),
            if (payout!.amountPaise != null)
              Text('Amount: ${placementMoney(payout!.amountPaise)}',
                  style: RvmType.bodySm.copyWith(color: p.text)),
          ],
          if ((consentText ?? '').isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text('Marketing use of his story: $consentText',
                style: RvmType.caption.copyWith(color: p.textMuted)),
          ],
        ],
      ),
    );
  }
}

class _Approved extends StatelessWidget {
  const _Approved({required this.task, this.proof});
  final PlacementVerification task;
  final PlacementProofDetail? proof;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rejected = task.doneLabel == 'Rejected';
    final approvedBy = proof?.approvedByName ?? task.approvedBy;
    final approvedAt = proof?.approvedAt ?? task.approvedAt;
    final rejection = proof?.rejectionReason ?? task.rejectionReason;
    return Column(
      children: [
        const SizedBox(height: RvmSpacing.lg),
        Icon(
            rejected
                ? Icons.cancel_outlined
                : Icons.check_circle_outline_rounded,
            size: 52,
            color: rejected ? p.danger : p.primary),
        const SizedBox(height: RvmSpacing.s3),
        Text(
          rejected
              ? 'Rejected. The student is told in the app.'
              : 'Approved. ₹1,000 is on its way.',
          textAlign: TextAlign.center,
          style: RvmType.h2.copyWith(color: p.text),
        ),
        const SizedBox(height: RvmSpacing.sm),
        Text(
          rejected
              ? 'No money is sent for this proof.'
              : 'He sees "Paid" in his app when it lands, usually within minutes.',
          textAlign: TextAlign.center,
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.lg),
        TeamCard(
          child: Column(
            children: [
              if ((approvedBy ?? '').isNotEmpty)
                TeamInfoRow(label: 'Approved by', value: approvedBy!),
              if (approvedAt != null)
                TeamInfoRow(
                    label: 'When', value: placementDateTime(approvedAt)),
              if ((rejection ?? '').isNotEmpty)
                TeamInfoRow(label: 'Reason', value: rejection!),
              TeamInfoRow(label: 'Payout', value: task.doneLabel),
            ],
          ),
        ),
      ],
    );
  }
}

/// Item 39: every failed condition the server names, in plain words.
class _ApproveReasons extends StatelessWidget {
  const _ApproveReasons({required this.reasons});
  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (reasons.isEmpty) return const SizedBox.shrink();
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What is still missing',
              style: RvmType.body
                  .copyWith(color: p.text, fontWeight: FontWeight.w700)),
          const SizedBox(height: RvmSpacing.xs),
          for (final reason in reasons)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('• ${PlacementApproveCheck.reasonLabel(reason)}',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
            ),
        ],
      ),
    );
  }
}

/// Item 38: the reward side of one proof.
class _PayoutCard extends StatelessWidget {
  const _PayoutCard({required this.payout, required this.onOpen});
  final PlacementPayoutSummary payout;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Payout', style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.sm),
          if (payout.status != null)
            TeamInfoRow(
                label: 'Status', value: payout.status!.replaceAll('_', ' ')),
          if (payout.amountPaise != null)
            TeamInfoRow(
                label: 'Amount', value: placementMoney(payout.amountPaise)),
          if (payout.account?.kind != null)
            TeamInfoRow(
                label: 'Account',
                value: [
                  payout.account!.kind!.toUpperCase(),
                  if ((payout.account!.last4 ?? '').isNotEmpty)
                    'ending ${payout.account!.last4}',
                ].join(' ')),
          if (payout.upiAvailable)
            TeamInfoRow(label: 'UPI', value: 'Available'),
          if (payout.paidAt != null)
            TeamInfoRow(label: 'Paid', value: placementDateTime(payout.paidAt)),
          const SizedBox(height: RvmSpacing.sm),
          TeamTextButton(label: 'Open the payout', onPressed: onOpen),
        ],
      ),
    );
  }
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet();

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  static const _reasons = [
    'Company says not joined',
    'Student did not join',
    'Letter looks fake',
    'Could not confirm in 14 days',
    'Already rewarded for this company',
    'Other',
  ];
  String _reason = _reasons.first;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(RvmSpacing.s5, RvmSpacing.s5, RvmSpacing.s5,
          MediaQuery.of(context).viewInsets.bottom + RvmSpacing.md),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeamSheetHeader(title: 'Reject this proof?'),
            const SizedBox(height: RvmSpacing.md),
            const TeamFieldLabel('Reason'),
            Wrap(
              spacing: RvmSpacing.sm,
              runSpacing: RvmSpacing.xs,
              children: [
                for (final reason in _reasons)
                  ChoiceChip(
                    selected: _reason == reason,
                    onSelected: (_) => setState(() => _reason = reason),
                    label: TeamFitText(reason, oneLine: true),
                  ),
              ],
            ),
            const SizedBox(height: RvmSpacing.md),
            TeamField(
              label: 'Note for the student (required)',
              child: TextField(
                controller: _note,
                minLines: 3,
                maxLines: 6,
                decoration:
                    const InputDecoration(hintText: 'Why it is rejected'),
              ),
            ),
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'The student sees the reason and the note in his app. No money is sent.',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
            const SizedBox(height: RvmSpacing.md),
            Row(
              children: [
                Expanded(
                  child: TeamOutlineButton(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: TeamDangerButton(
                    label: 'Reject',
                    onPressed: () {
                      final note = _note.text.trim();
                      if (note.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Write a note for the student.')));
                        return;
                      }
                      Navigator.of(context).pop((reason: _reason, note: note));
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `/placement/hop` — the Head of Placement's team screen (Pack 06
/// team.placement_hop_home). Per-caller call counts come from the shipped
/// placement summary; a caller the server does not list stays off the card.
class PlacementHopHomeScreen extends StatefulWidget {
  const PlacementHopHomeScreen({super.key});

  @override
  State<PlacementHopHomeScreen> createState() => _PlacementHopHomeScreenState();
}

class _PlacementHopHomeScreenState extends State<PlacementHopHomeScreen> {
  Future<_PlacementData>? _future;
  final Set<String> _reminding = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _PlacementData.load(withCallers: true, withNext: true);
      });

  Future<void> _remind(PlacementCallerRow caller) async {
    final client = teamPlacementRemoteOrNull();
    if (client == null) return;
    setState(() => _reminding.add(caller.employeeId));
    try {
      final out = await client.remindCaller(
        caller.employeeId,
        key: 'placement-remind-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      final who = out.name ?? caller.name ?? 'the caller';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(out.sent
              ? 'Reminder queued for $who.'
              : 'The reminder could not be queued.'),
        ),
      );
    } on Failure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _reminding.remove(caller.employeeId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final role = _currentRole();
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: placementTitle('Placement team'), actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ]),
      body: role != null && !_isPlacementHead(role)
          ? const AppEmpty(
              message:
                  'The placement team screen is for the Head of Placement and the CEO.',
              icon: Icons.lock_outline_rounded)
          : FutureBuilder<_PlacementData>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AppLoading(label: 'Loading the placement team…');
                }
                if (snapshot.hasError) {
                  return stage2Failure(
                      snapshot.error is Failure
                          ? snapshot.error as Failure
                          : null,
                      onRetry: _load);
                }
                return _body(snapshot.data!);
              },
            ),
    );
  }

  Widget _body(_PlacementData data) {
    final p = context.palette;
    final callers = data.callers;
    final proofCounts = data.proofCounts ?? data.summary?.proofs;
    final overdue = data.summary?.followups?.overdue ??
        data.followupCounts?.overdue ??
        data.overdue?.length ??
        0;
    final late = proofCounts?.late ?? data.flagged?.length ?? 0;
    final open = data.openProofs;
    final waiting = proofCounts?.waitingForStudent ??
        open.where((p) => p.waitingForLetter).length;
    final done = data.done ?? const <PlacementVerification>[];
    final approved = done.where((p) => p.doneLabel != 'Rejected').length;
    final failed = done.where((p) => p.doneLabel == 'Payout failed').length;
    final callsToday = callers?.callsToday ?? data.summary?.todaySoFar?.calls;
    final connectedToday =
        callers?.connectedToday ?? data.summary?.todaySoFar?.connected;
    return RefreshIndicator(
      onRefresh: () async {
        _load();
        try {
          await _future;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          TeamSummaryBlock(children: [
            TeamStatRow(stats: [
              TeamStat(
                  value: callsToday == null ? '—' : '$callsToday',
                  label: 'Calls today'),
              TeamStat(
                  value: connectedToday == null ? '—' : '$connectedToday',
                  label: 'Connected'),
              TeamStat(
                  value: '$overdue',
                  label: 'Overdue',
                  danger: overdue > 0,
                  onTap: () =>
                      context.push('/placement/followups?bucket=overdue')),
              TeamStat(
                  value: '$late',
                  label: 'Late',
                  danger: late > 0,
                  onTap: () => context.push('/placement/proofs?bucket=late')),
            ]),
          ]),
          Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (overdue > 0) ...[
                  PlacementBadNote(
                    title: '$overdue overdue follow-ups',
                    message:
                        'The caller lists show who is behind. Open them to see the oldest first.',
                    child: TeamOutlineButton(
                      label: 'Open overdue follow-ups',
                      size: TeamButtonSize.md,
                      block: true,
                      onPressed: () =>
                          context.push('/placement/followups?bucket=overdue'),
                    ),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if (late > 0) ...[
                  PlacementBadNote(
                    title:
                        '$late proof ${late == 1 ? 'check' : 'checks'} past 14 days',
                    message:
                        'Every branch\'s late checks. The oldest comes first.',
                    child: TeamDarkButton(
                      label: 'Open late checks',
                      size: TeamButtonSize.md,
                      block: true,
                      onPressed: () =>
                          context.push('/placement/proofs?bucket=late'),
                    ),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                const TeamSectionHeader(
                    title: 'Callers today', caption: 'Calls against 30 a day'),
                const SizedBox(height: RvmSpacing.sm),
                if (callers == null)
                  const AppEmpty(
                    message: 'Caller call counts are not available right now.',
                    icon: Icons.support_agent_outlined,
                  )
                else
                  _CallersCard(
                    callers: callers,
                    reminding: _reminding,
                    onRemind: _remind,
                  ),
                const SizedBox(height: RvmSpacing.lg),
                const TeamSectionHeader(title: 'Proof checks'),
                const SizedBox(height: RvmSpacing.sm),
                TeamListCard(rows: [
                  TeamListRow(
                    icon: Icons.fact_check_outlined,
                    title: 'Proof checks open',
                    subtitle: '${open.length} open · $late past 14 days',
                    onTap: () => context.push('/placement/proofs'),
                  ),
                  TeamListRow(
                    icon: Icons.mail_outline,
                    title: 'Waiting for the student\'s letter',
                    subtitle: '$waiting · company marked hired',
                    onTap: () =>
                        context.push('/placement/proofs?bucket=waiting'),
                  ),
                  TeamListRow(
                    icon: Icons.payments_outlined,
                    title: 'Approved this week',
                    subtitle:
                        '$approved · ${failed > 0 ? '$failed payout failed' : 'no payout failure'}',
                    onTap: () => context.push('/placement/proofs?bucket=done'),
                  ),
                ]),
                const SizedBox(height: RvmSpacing.md),
                TeamCard(
                  variant: TeamCardVariant.highlight,
                  child: Text(
                    'Allotting companies, moving them between callers, jobs and drives stay on Campus.',
                    style: RvmType.bodySm.copyWith(color: p.text),
                  ),
                ),
                const SizedBox(height: RvmSpacing.md),
                TeamFadeButton(
                  label: 'Start my calling',
                  block: true,
                  onPressed: () => context.push('/placement'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Item 42: each caller's day against the 30-a-day bar, with their Campus
/// workload and a one-tap reminder.
class _CallersCard extends StatelessWidget {
  const _CallersCard({
    required this.callers,
    required this.reminding,
    required this.onRemind,
  });

  final PlacementCallers callers;
  final Set<String> reminding;
  final void Function(PlacementCallerRow caller) onRemind;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (callers.callers.isEmpty) {
      return const AppEmpty(
          message: 'No placement caller is active.',
          icon: Icons.groups_outlined);
    }
    return TeamCard(
      child: Column(
        children: [
          for (var i = 0; i < callers.callers.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
                child: Divider(height: 1, color: p.border),
              ),
            _caller(context, callers.callers[i]),
          ],
        ],
      ),
    );
  }

  Widget _caller(BuildContext context, PlacementCallerRow c) {
    final p = context.palette;
    final ratio = c.dailyTarget <= 0
        ? 0.0
        : (c.callsToday / c.dailyTarget).clamp(0.0, 1.0).toDouble();
    final busy = reminding.contains(c.employeeId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(c.name ?? 'Caller',
                  style: RvmType.body
                      .copyWith(color: p.text, fontWeight: FontWeight.w700)),
            ),
            if (c.isHead)
              const TeamPill(
                  label: 'Head', tone: TeamPillTone.dark, dense: true),
            const SizedBox(width: RvmSpacing.xs),
            TeamPill(
              label: '${c.callsToday}/${c.dailyTarget}',
              tone: c.callsLeft == 0
                  ? TeamPillTone.success
                  : TeamPillTone.neutral,
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: RvmSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(RvmRadius.full),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: p.surface2,
            valueColor: AlwaysStoppedAnimation<Color>(p.primary),
          ),
        ),
        const SizedBox(height: RvmSpacing.xs),
        Text(
          '${c.connectedToday} connected · ${c.convertedToday} converted · ${c.callsLeft} calls left',
          style: RvmType.bodySm.copyWith(color: p.textMuted),
        ),
        Text(
          c.campusAvailable
              ? 'Campus: ${c.assigned ?? '—'} assigned · ${c.overdue ?? 0} overdue · ${c.dueToday ?? 0} due today'
              : 'Campus workload is not available for this caller.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
        const SizedBox(height: RvmSpacing.xs),
        Align(
          alignment: Alignment.centerLeft,
          child: TeamTextButton(
            label: busy ? 'Sending…' : 'Remind',
            onPressed: busy ? null : () => onRemind(c),
          ),
        ),
      ],
    );
  }
}

/// Item 38: the reward side of one proof. Amounts and the account kind/last4
/// only; the full UPI id or account number is never returned by the API.
class PlacementPayoutScreen extends StatefulWidget {
  const PlacementPayoutScreen({super.key, required this.task, this.initial});
  final PlacementVerification task;
  final PlacementPayoutSummary? initial;

  @override
  State<PlacementPayoutScreen> createState() => _PlacementPayoutScreenState();
}

class _PlacementPayoutScreenState extends State<PlacementPayoutScreen> {
  PlacementPayoutSummary? _payout;
  Failure? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _payout = widget.initial;
    _load();
  }

  Future<void> _load() async {
    final client = teamPlacementRemoteOrNull();
    if (client == null) {
      setState(() {
        _loading = false;
        _failure = _payout == null
            ? const ServerFailure('The payout is not available.')
            : null;
      });
      return;
    }
    try {
      final out = await client.verificationPayout(widget.task.id);
      if (!mounted) return;
      setState(() {
        _payout = out;
        _loading = false;
        _failure = null;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failure = _payout == null ? failure : null;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final payout = _payout;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: placementTitle('Payout'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading && payout == null
          ? const AppLoading(label: 'Loading the payout…')
          : payout == null
              ? stage2Failure(_failure, onRetry: _load)
              : ListView(
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  children: [
                    Text(
                      '${widget.task.studentName ?? 'Student'} · ${widget.task.company ?? 'Company'}',
                      style: RvmType.h3.copyWith(color: p.text),
                    ),
                    const SizedBox(height: RvmSpacing.md),
                    TeamCard(
                      child: Column(
                        children: [
                          TeamInfoRow(
                              label: 'Available',
                              value: payout.available ? 'Yes' : 'No'),
                          if (payout.status != null)
                            TeamInfoRow(
                                label: 'Status',
                                value: payout.status!.replaceAll('_', ' ')),
                          if (payout.mode != null)
                            TeamInfoRow(label: 'Mode', value: payout.mode!),
                          if (payout.amountPaise != null)
                            TeamInfoRow(
                                label: 'Amount',
                                value: placementMoney(payout.amountPaise)),
                          if (payout.createdAt != null)
                            TeamInfoRow(
                                label: 'Created',
                                value: placementDateTime(payout.createdAt)),
                          if (payout.updatedAt != null)
                            TeamInfoRow(
                                label: 'Updated',
                                value: placementDateTime(payout.updatedAt)),
                          if (payout.paidAt != null)
                            TeamInfoRow(
                                label: 'Paid',
                                value: placementDateTime(payout.paidAt)),
                        ],
                      ),
                    ),
                    if (payout.account != null) ...[
                      const SizedBox(height: RvmSpacing.md),
                      TeamCard(
                        child: Column(
                          children: [
                            if (payout.account!.kind != null)
                              TeamInfoRow(
                                  label: 'Account kind',
                                  value: payout.account!.kind!.toUpperCase()),
                            if (payout.account!.last4 != null)
                              TeamInfoRow(
                                  label: 'Ending',
                                  value: payout.account!.last4!),
                            if (payout.account!.status != null)
                              TeamInfoRow(
                                  label: 'Account status',
                                  value: payout.account!.status!),
                            if (payout.upiAvailable)
                              const TeamInfoRow(
                                  label: 'UPI', value: 'Available'),
                            if (payout.account!.verifiedAt != null)
                              TeamInfoRow(
                                  label: 'Verified',
                                  value: placementDateTime(
                                      payout.account!.verifiedAt)),
                          ],
                        ),
                      ),
                    ],
                    if ((payout.note ?? '').isNotEmpty) ...[
                      const SizedBox(height: RvmSpacing.md),
                      Text(payout.note!,
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    ],
                  ],
                ),
    );
  }
}

/// Item 40: the student's letter inside the app, with the window's screenshot
/// block on. The signed link is shown, never downloaded.
class PlacementLetterScreen extends StatefulWidget {
  const PlacementLetterScreen({
    super.key,
    required this.letter,
    this.title,
  });
  final PlacementLetter letter;
  final String? title;

  @override
  State<PlacementLetterScreen> createState() => _PlacementLetterScreenState();
}

class _PlacementLetterScreenState extends State<PlacementLetterScreen> {
  static const _pdfChannel = MethodChannel('team_rvm/pdf_pages');

  List<String>? _pages;
  String? _error;
  bool _loading = false;

  bool get _isImage {
    final type = widget.letter.contentType ?? '';
    return type.startsWith('image/');
  }

  @override
  void initState() {
    super.initState();
    if (!_isImage) _renderPdf();
  }

  Future<void> _renderPdf() async {
    final url = widget.letter.url;
    if (url == null || url.isEmpty) {
      setState(() => _error = 'The letter has no link.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pages =
          await _pdfChannel.invokeMethod<List<Object?>>('render', {'url': url});
      if (!mounted) return;
      setState(() {
        _pages = [
          for (final page in pages ?? const []) page?.toString() ?? '',
        ].where((p) => p.isNotEmpty).toList();
        _loading = false;
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'This letter is a PDF. Open it in the secure viewer on the phone.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'The letter could not be opened right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SecureScope(
      enabled: widget.letter.flagSecureRequired,
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          title: placementTitle(widget.title ?? 'Letter'),
          actions: [
            if (!_isImage)
              IconButton(
                tooltip: 'Try again',
                onPressed: _loading ? () {} : _renderPdf,
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
        body: _content(p),
      ),
    );
  }

  Widget _content(RvmPalette p) {
    final url = widget.letter.url;
    if (url == null || url.isEmpty) {
      return AppEmpty(
          message: 'The letter link has expired. Close and open it again.',
          icon: Icons.description_outlined);
    }
    if (_isImage) {
      return InteractiveViewer(
        minScale: 0.8,
        maxScale: 4,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) => progress == null
              ? child
              : const AppLoading(label: 'Loading the letter…'),
          errorBuilder: (context, error, stack) => AppError(
            message: 'The letter could not be opened right now.',
            onRetry: () => setState(() {}),
          ),
        ),
      );
    }
    if (_loading) return const AppLoading(label: 'Opening the letter…');
    if (_error != null) {
      return AppError(message: _error!, onRetry: _renderPdf);
    }
    final pages = _pages ?? const [];
    if (pages.isEmpty) {
      return const AppEmpty(
          message: 'The letter has no pages.',
          icon: Icons.description_outlined);
    }
    return ListView.builder(
      padding: const EdgeInsets.all(RvmSpacing.sm),
      itemCount: pages.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.all(RvmSpacing.sm),
            child: Text(
              'Shown inside the app. Screenshots are blocked while this page is open, and download is off.',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
          child: Image.file(File(pages[index - 1]), fit: BoxFit.contain),
        );
      },
    );
  }
}
