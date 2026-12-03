import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/team_faculty_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';
import 'faculty_ticket_screen.dart';

class FacultyTicketsScreen extends StatefulWidget {
  const FacultyTicketsScreen({super.key});

  @override
  State<FacultyTicketsScreen> createState() => _FacultyTicketsScreenState();
}

class _FacultyTicketsScreenState extends State<FacultyTicketsScreen> {
  bool _loading = true;
  Failure? _failure;
  FacultyTicketsReply? _reply;
  FacultyTicketKind _tab = FacultyTicketKind.correction;

  String get _tabKey => switch (_tab) {
        FacultyTicketKind.correction => 'corrections',
        FacultyTicketKind.tagged => 'tagged',
        FacultyTicketKind.repair => 'repairs',
      };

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
      final reply = await facultyRepository().tickets(tab: _tabKey);
      if (!mounted) return;
      setState(() {
        _reply = reply;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FacultyTicketScreen(ticketId: id),
    ));
    await _load();
  }

  int _count(String key) => _reply?.counts[key] ?? 0;

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'Tickets',
        subtitle: const Text('Waiting on you across your batches'),
        actions: [
          TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load,
          ),
        ],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const AppLoading(label: 'Loading your tickets');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final reply = _reply!;
    final total = reply.counts['total'] ?? 0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Row(
            children: [
              Expanded(
                child: FacultyStatTile(
                    value: '$total',
                    label: 'Waiting on you',
                    danger: total > 0),
              ),
              Expanded(
                child: FacultyStatTile(
                    value: '${_count('corrections')}',
                    label: 'Corrections'),
              ),
              Expanded(
                child: FacultyStatTile(
                    value: '${_count('repairs')}', label: 'Repairs open'),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamSegmentedTabs(
            labels: const ['Corrections', 'Tagged', 'Repairs'],
            selectedIndex: FacultyTicketKind.values.indexOf(_tab),
            counts: [
              '${_count('corrections')}',
              '${_count('tagged')}',
              '${_count('repairs')}',
            ],
            onChanged: (i) {
              setState(() => _tab = FacultyTicketKind.values[i]);
              _load();
            },
          ),
          const SizedBox(height: RvmSpacing.md),
          ...switch (_tab) {
            FacultyTicketKind.correction =>
              _corrections(context, reply.corrections),
            FacultyTicketKind.tagged => _tagged(context, reply.tagged),
            FacultyTicketKind.repair => _repairs(context, reply.repairs),
          },
          const SizedBox(height: RvmSpacing.sm),
          TeamFadeButton(
            label: 'Raise a lab ticket',
            icon: Icons.build_outlined,
            block: true,
            onPressed: () async {
              await context.push('/work/raise-ticket');
              await _load();
            },
          ),
          const SizedBox(height: RvmSpacing.md),
          Text(
            'A correction not decided in 2 days moves to the Admin Manager. '
            'Complaints about you and harassment complaints never come here.',
            style: RvmType.caption.copyWith(color: context.palette.textMuted),
          ),
        ],
      ),
    );
  }

  List<Widget> _corrections(
      BuildContext context, List<FacultyCorrection> corrections) {
    if (corrections.isEmpty) {
      return const [
        AppEmpty(
          message:
              'No corrections waiting.\nWhen a student asks to fix his attendance, it lands here.',
          icon: Icons.confirmation_number_outlined,
        ),
      ];
    }
    return [
      for (final c in corrections) ...[
        _TicketCard(
          kind: FacultyTicketKind.correction,
          title: c.studentName ?? 'Attendance correction',
          subtitle: [
            c.batchName ?? 'Batch',
            c.sessionDate,
            c.reason,
          ].join(' · '),
          status: c.status,
          overdue: c.overdue,
          onTap: () => _open(c.id),
        ),
        const SizedBox(height: RvmSpacing.xs),
      ],
    ];
  }

  List<Widget> _tagged(
      BuildContext context, List<FacultyTaggedTicket> tagged) {
    if (tagged.isEmpty) {
      return const [
        AppEmpty(
          message:
              'No tagged complaints.\nYou see only complaints the Admin Manager tags you on.',
          icon: Icons.confirmation_number_outlined,
        ),
      ];
    }
    return [
      for (final t in tagged) ...[
        _TicketCard(
          kind: FacultyTicketKind.tagged,
          title: t.title,
          subtitle: [
            if ((t.category ?? '').isNotEmpty) t.category!,
            if (t.messageCount > 0)
              '${t.messageCount} message${t.messageCount == 1 ? '' : 's'}',
            if (t.summary.isNotEmpty) t.summary,
          ].join(' · '),
          status: t.status,
          overdue: false,
          onTap: () => _open(t.id),
        ),
        const SizedBox(height: RvmSpacing.xs),
      ],
    ];
  }

  List<Widget> _repairs(BuildContext context, List<FacultyRepair> repairs) {
    if (repairs.isEmpty) {
      return const [
        AppEmpty(
          message:
              'No repair tickets.\nRaise a lab ticket and follow it here.',
          icon: Icons.confirmation_number_outlined,
        ),
      ];
    }
    return [
      for (final r in repairs) ...[
        _TicketCard(
          kind: FacultyTicketKind.repair,
          title: r.assetLabel ?? r.problemKind.replaceAll('_', ' '),
          subtitle: [
            r.description,
            r.impact.replaceAll('_', ' '),
          ].join(' · '),
          status: r.status,
          overdue: false,
          onTap: () => _open(r.id),
        ),
        const SizedBox(height: RvmSpacing.xs),
      ],
    ];
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.overdue,
    required this.onTap,
  });
  final FacultyTicketKind kind;
  final String title, subtitle, status;
  final bool overdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  facultyTicketKindLabel(kind),
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ),
              if (overdue)
                const TeamPill(
                    label: 'Overdue',
                    tone: TeamPillTone.danger,
                    dense: true),
            ],
          ),
          const SizedBox(height: 4),
          Text(title,
              style: RvmType.h3.copyWith(fontSize: 16, color: p.text)),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
          ],
          const SizedBox(height: RvmSpacing.xs),
          Row(
            children: [
              TeamPill(
                label: status.replaceAll('_', ' '),
                tone: overdue ? TeamPillTone.danger : TeamPillTone.info,
                dense: true,
              ),
              const Spacer(),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: p.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}
