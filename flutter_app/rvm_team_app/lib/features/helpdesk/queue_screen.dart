import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';

/// G5: the team queue — the tickets of the categories the caller's role serves.
///
/// rvm-ds@1 template pass (team_app #156, plan step 28; kit
/// team.helpdesk_queue): the shell app bar "Team queue" with its back
/// arrow, then the old header's line ("Tickets your role serves") in the
/// muted body, the tickets as rows in one card (C03: the ref and subject,
/// the category, the status, who has it, overdue in crimson), then
/// "Refresh" as a row in its own card (C01; it was an app-bar icon). A
/// failed first load is the kit's error state with Retry (C02). No fade. A
/// pull reloads and waits for the answer.
class HelpdeskQueueScreen extends StatefulWidget {
  const HelpdeskQueueScreen({super.key});

  @override
  State<HelpdeskQueueScreen> createState() => _HelpdeskQueueScreenState();
}

class _HelpdeskQueueScreenState extends State<HelpdeskQueueScreen> {
  bool _loading = true;
  Failure? _failure;
  HelpdeskQueue? _queue;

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
      final queue = await getIt<EssRepository>().helpdeskQueue();
      if (!mounted) return;
      setState(() {
        _queue = queue;
        _failure = queue.failure;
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

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Team queue')),
      body: RefreshIndicator(
        onRefresh: () => _load().timeout(teamRefreshTimeout, onTimeout: () {}),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(RvmSpacing.s5),
          children: [
            Text('Tickets your role serves',
                style: RvmType.body.copyWith(color: p.textMuted)),
            const SizedBox(height: RvmSpacing.md),
            _body(),
            const SizedBox(height: RvmSpacing.md),
            // C01.
            TeamListCard(rows: [
              TeamListRow(
                icon: Icons.refresh_rounded,
                title: 'Refresh',
                onTap: _load,
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading && _queue == null) {
      return const AppLoading(label: 'Loading the queue…');
    }
    if (_failure != null &&
        (_queue == null || _queue!.tickets.isEmpty)) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final queue = _queue;
    if (queue == null || queue.tickets.isEmpty) {
      return const AppEmpty(
          icon: Icons.inbox_outlined, message: 'The queue is empty.');
    }
    return TeamListCard(rows: [
      for (final t in queue.tickets)
        TeamListRow(
          title: '${t.ref} · ${t.subject}',
          onTap: () => context.push('/helpdesk/ticket/${t.id}'),
          subtitleWidget: Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: [
                t.category.name,
                t.status.replaceAll('_', ' '),
                if (t.assignee != null) 'with ${t.assignee!.fullName}',
              ].where((s) => s.isNotEmpty).join(' · ')),
              if (t.overdue) ...[
                const TextSpan(text: ' · '),
                TextSpan(text: 'overdue', style: TextStyle(color: p.danger)),
              ],
            ]),
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
        ),
    ]);
  }
}
