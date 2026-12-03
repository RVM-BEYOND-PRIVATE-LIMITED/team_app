import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import 'crm_shared.dart';

/// `/crm/live-calls` — Pack 01 team.crm_live_calls: the day's inbound calls
/// and the IVR routing switch, for a Team Leader and above.
class CrmLiveCallsScreen extends StatefulWidget {
  const CrmLiveCallsScreen({super.key});

  @override
  State<CrmLiveCallsScreen> createState() => _CrmLiveCallsScreenState();
}

class _CrmLiveCallsScreenState extends State<CrmLiveCallsScreen> {
  bool _loading = true;
  Failure? _failure;
  List<CrmInboundCall> _calls = const [];
  bool _ivr = false;
  bool _savingIvr = false;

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
      final reply = await crmRepository().inboundCalls();
      if (!mounted) return;
      setState(() {
        _calls = reply.calls;
        _ivr = reply.ivrEnabled;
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

  Future<void> _toggleIvr(bool on) async {
    setState(() => _savingIvr = true);
    try {
      final value = await crmRepository().setIvr(on);
      if (!mounted) return;
      setState(() {
        _ivr = value;
        _savingIvr = false;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() => _savingIvr = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Live calls')),
        body: const AppLoading(label: 'Loading live calls…'),
      );
    }
    if (_failure != null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Live calls')),
        body: crmFailure(_failure, onRetry: _load),
      );
    }
    final waiting = _calls.where((c) => c.status == 'waiting').toList();
    final others = _calls.where((c) => c.status != 'waiting').toList();
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Live calls'),
        actions: [
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamCard(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _ivr,
              onChanged: _savingIvr ? null : _toggleIvr,
              title: const Text('IVR routing'),
              subtitle: const Text(
                  'Route inbound calls into the CRM for the calling room.'),
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          const TeamSectionHeader(title: 'Waiting'),
          const SizedBox(height: RvmSpacing.sm),
          if (waiting.isEmpty)
            stage2Empty('No call is waiting.')
          else
            for (final call in waiting)
              Padding(
                padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                child: _CallCard(call: call),
              ),
          const SizedBox(height: RvmSpacing.md),
          const TeamSectionHeader(title: 'Earlier today'),
          const SizedBox(height: RvmSpacing.sm),
          if (others.isEmpty)
            stage2Empty('No other calls today.')
          else
            for (final call in others)
              Padding(
                padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                child: _CallCard(call: call),
              ),
        ],
      ),
    );
  }
}

class _CallCard extends StatelessWidget {
  const _CallCard({required this.call});

  final CrmInboundCall call;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final waiting = call.status == 'waiting';
    return TeamCard(
      onTap: call.leadId == null
          ? null
          : () => context.push('/crm/lead/${call.leadId}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(call.callerMasked ?? 'Unknown number',
                    style: crmPhoneStyle(context)),
                const SizedBox(height: 2),
                Text(
                  [
                    waiting ? 'Waiting' : call.status.replaceAll('_', ' '),
                    if (call.routedTo != null) call.routedTo!.name,
                    if (call.repeatCount > 0)
                      '${call.repeatCount} repeat${call.repeatCount == 1 ? '' : 's'}',
                  ].join(' · '),
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
          if (waiting && call.leadId != null)
            TeamFadeButton(
              label: 'Call back',
              size: TeamButtonSize.md,
              onPressed: () => startCrmCall(context,
                  leadId: call.leadId!, origin: 'callback'),
            ),
        ],
      ),
    );
  }
}
