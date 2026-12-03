import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import 'crm_shared.dart';

/// `/crm/team` — the calling room for a Team Leader and above (Pack 01
/// team.crm_tl_home / team.crm_hod_home). Every caller's state, the waiting
/// callbacks, the live calls screen, and the scoped dashboard cards when the
/// Sales HOD's dashboard is open.
class CrmTeamScreen extends StatefulWidget {
  const CrmTeamScreen({super.key});

  @override
  State<CrmTeamScreen> createState() => _CrmTeamScreenState();
}

class _CrmTeamScreenState extends State<CrmTeamScreen> {
  bool _loading = true;
  Failure? _failure;
  CrmHome? _home;
  CrmMe? _me;
  List<CrmTeamPerson> _people = const [];
  List<CrmInboundCall> _calls = const [];
  Map<String, dynamic>? _dashboard;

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
      final repo = crmRepository();
      final me = await repo.me();
      final results = await Future.wait<Object?>([
        repo.home(),
        repo.teamState(),
        repo.inboundCalls(),
      ]);
      Map<String, dynamic>? dashboard;
      if (me.level == 'sales_hod' ||
          me.level == 'sales_manager' ||
          me.level == 'admin' ||
          me.level == 'ceo') {
        try {
          dashboard = await repo.dashboard();
        } catch (_) {
          dashboard = null;
        }
      }
      if (!mounted) return;
      final calls = results[2] as ({List<CrmInboundCall> calls, bool ivrEnabled});
      setState(() {
        _me = me;
        _home = results[0] as CrmHome;
        _people = results[1] as List<CrmTeamPerson>;
        _calls = calls.calls;
        _dashboard = dashboard;
        _loading = false;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failure = failure;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Calling room')),
        body: const AppLoading(label: 'Loading the calling room…'),
      );
    }
    if (_failure != null || _home == null || _me == null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Calling room')),
        body: crmFailure(_failure, onRetry: _load),
      );
    }
    final available = _people.where((p) => p.state == 'available').length;
    final busy = _people.where((p) => p.state == 'busy').length;
    final onBreak = _people.where((p) => p.state == 'on_break').length;
    final waiting = _calls.where((c) => c.status == 'waiting').toList();
    final cards = [
      for (final card in (_dashboard?['cards'] as List? ?? const []))
        if (card is Map) card.cast<String, dynamic>(),
    ];
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Calling room'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          TeamSummaryBlock(
            children: [
              TeamStatRow(stats: [
                TeamStat(
                    value: '${_home!.callbacksWaiting}',
                    label: 'Callbacks'),
                TeamStat(value: '$available', label: 'Available'),
                TeamStat(value: '$busy', label: 'Busy'),
                TeamStat(
                    value: '$onBreak',
                    label: 'On break',
                    danger: onBreak > 0),
              ]),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (cards.isNotEmpty) ...[
                  const TeamSectionHeader(title: 'Today'),
                  const SizedBox(height: RvmSpacing.sm),
                  for (final card in cards.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                      child: TeamCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                (card['label'] ?? card['key'] ?? '')
                                    .toString(),
                                style: RvmType.body.copyWith(color: p.text),
                              ),
                            ),
                            Text(
                              card['value'] == null
                                  ? '—'
                                  : '${card['value']}',
                              style: RvmType.h2.copyWith(color: p.text),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                const TeamSectionHeader(title: 'Quick links'),
                const SizedBox(height: RvmSpacing.sm),
                TeamListCard(rows: [
                  TeamListRow(
                    icon: Icons.phone_in_talk_outlined,
                    title: 'Live calls',
                    subtitle: waiting.isEmpty
                        ? 'No call is waiting'
                        : '${waiting.length} waiting',
                    onTap: () =>
                        context.push('/crm/live-calls').then((_) => _load()),
                  ),
                  TeamListRow(
                    icon: Icons.people_outline,
                    title: 'My leads',
                    subtitle: 'Follow-ups and missed calls',
                    onTap: () => context
                        .push('/crm/leads?bucket=follow_up')
                        .then((_) => _load()),
                  ),
                  TeamListRow(
                    icon: Icons.calendar_month_outlined,
                    title: 'Follow-up calendar',
                    subtitle: '${_home!.missed} missed',
                    onTap: () => context.push('/crm/calendar'),
                  ),
                  TeamListRow(
                    icon: Icons.play_arrow_rounded,
                    title: 'Start my calling',
                    subtitle: 'Open the dialer',
                    onTap: () => context.go('/crm'),
                  ),
                ]),
                const SizedBox(height: RvmSpacing.md),
                const TeamSectionHeader(title: 'Who is calling'),
                const SizedBox(height: RvmSpacing.sm),
                if (_people.isEmpty)
                  stage2Empty('No caller is on the floor right now.')
                else
                  TeamListCard(rows: [
                    for (final person in _people)
                      TeamListRow(
                        title: person.name,
                        subtitle: _stateLabel(person),
                        leading: Icon(
                          switch (person.state) {
                            'available' => Icons.check_circle_outline,
                            'busy' => Icons.phone_in_talk_outlined,
                            'on_break' => Icons.pause_circle_outline,
                            _ => Icons.circle_outlined,
                          },
                          color: switch (person.state) {
                            'available' => p.success,
                            'busy' => p.primary,
                            'on_break' => p.warning,
                            _ => p.textMuted,
                          },
                        ),
                        trailing: person.busyLeadId == null
                            ? null
                            : Text(
                                'On a call',
                                style: RvmType.caption
                                    .copyWith(color: p.textMuted),
                              ),
                        onTap: person.busyLeadId == null
                            ? null
                            : () => context
                                .push('/crm/lead/${person.busyLeadId}'),
                      ),
                  ]),
                const SizedBox(height: RvmSpacing.lg),
                Text(
                  'The server decides who gets the next lead and when a call '
                  'may start. Nothing here is invented.',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _stateLabel(CrmTeamPerson person) => switch (person.state) {
        'available' => 'Available',
        'busy' => 'On a call',
        'on_break' => 'On a break',
        _ => 'Punched out',
      };
}
