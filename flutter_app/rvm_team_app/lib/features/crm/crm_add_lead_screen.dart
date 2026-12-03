import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_module_access.dart';
import 'crm_shared.dart';

/// `/crm/add` — a walk-in or an enquiry (team_app #51, item 12). New number:
/// the lead is created and the form opens at once. A number already on file
/// shows its owner, with Log my call and Transfer to me.
///
/// rvm-ds@1 template pass (team_app #156, plan step 18; pack 01
/// team.crm_add_lead): the app bar "Add a lead" (also over the loading
/// blocks and the error), then the form stack: Name, Phone number, Alternate
/// number, Source and Campaign as kit fields with their labels above (C01
/// to C05), the live duplicate check, the server's message, "Add and
/// dispose" as the screen's one fade (C06), the one-lead-per-number note and
/// the leads added by this caller today.
class CrmAddLeadScreen extends StatefulWidget {
  const CrmAddLeadScreen({super.key});

  @override
  State<CrmAddLeadScreen> createState() => _CrmAddLeadScreenState();
}

class _CrmAddLeadScreenState extends State<CrmAddLeadScreen> {
  bool _loading = true;
  Failure? _failure;
  CrmSetup? _setup;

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
      final setup = await crmRepository().setup();
      if (!mounted) return;
      setState(() {
        _setup = setup;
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
      // The kit's loading state: the app bar over grey blocks.
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Add a lead')),
        body: const AppLoading(label: 'Loading the form…'),
      );
    }
    if (_failure != null || _setup == null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Add a lead')),
        body: crmFailure(_failure, onRetry: _load),
      );
    }
    return BlocProvider(
      create: (_) => CrmAddLeadBloc(crmRepository(), _setup!)
        ..add(
          CrmAddLeadCampaign(
              _setup!.campaigns.isEmpty ? 0 : _setup!.campaigns.first.id),
        ),
      child: _AddLeadForm(setup: _setup!),
    );
  }
}

class _AddLeadForm extends StatefulWidget {
  const _AddLeadForm({required this.setup});
  final CrmSetup setup;

  @override
  State<_AddLeadForm> createState() => _AddLeadFormState();
}

class _AddLeadFormState extends State<_AddLeadForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _alt = TextEditingController();
  bool _handled = false;
  Timer? _checkTimer;
  final _duplicate =
      ValueNotifier<({bool checking, CrmDuplicateCheck? check})>(
          (checking: false, check: null));
  List<CrmLeadSummary>? _addedToday;

  @override
  void initState() {
    super.initState();
    _loadAddedToday();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _loadAddedToday() async {
    final now = DateTime.now();
    final day = _iso(now);
    try {
      final page = await crmRepository().searchMyLeads(
          {'created': {'from': day, 'to': day}},
          limit: 20);
      if (mounted) setState(() => _addedToday = page.leads);
    } catch (_) {
      if (mounted) setState(() => _addedToday = const []);
    }
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    _duplicate.dispose();
    _name.dispose();
    _phone.dispose();
    _alt.dispose();
    super.dispose();
  }

  /// Pack 01 add lead: the live duplicate check, 400 ms after the number is
  /// complete. A short number clears the note; a failed check is silent.
  void _checkNumber() {
    _checkTimer?.cancel();
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 10) {
      _duplicate.value = (checking: false, check: null);
      return;
    }
    _duplicate.value = (checking: true, check: _duplicate.value.check);
    final asked = digits;
    _checkTimer = Timer(const Duration(milliseconds: 700), () async {
      try {
        final result = await crmRepository().checkLead(asked);
        if (!mounted || _phone.text.replaceAll(RegExp(r'\D'), '') != asked) {
          return;
        }
        _duplicate.value = (checking: false, check: result);
      } catch (_) {
        _duplicate.value = (checking: false, check: null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<CrmAddLeadBloc, CrmAddLeadState>(
      listenWhen: (a, b) => a.result != b.result || a.failure != b.failure,
      listener: (context, state) {
        final result = state.result;
        if (result != null && !_handled) {
          _handled = true;
          _onResult(context, result);
        }
      },
      builder: (context, state) {
        final campaigns = widget.setup.campaigns;
        return Scaffold(
          backgroundColor: p.bg,
          appBar: AppBar(title: const Text('Add a lead')),
          body: ListView(
            // `.body{padding:var(--space-5);gap:var(--space-4)}`.
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              // The form stack (`.stack{gap:var(--space-3)}`).
              TeamField(
                label: 'Name',
                child: TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Phone number',
                child: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  maxLength: 16,
                  buildCounter: TeamField.limitCounter,
                  onChanged: (_) => _checkNumber(),
                  decoration: const InputDecoration(hintText: '10 digits'),
                ),
              ),
              ValueListenableBuilder<
                  ({bool checking, CrmDuplicateCheck? check})>(
                valueListenable: _duplicate,
                builder: (context, duplicate, _) {
                  final text = duplicate.checking
                      ? 'Checking this number…'
                      : duplicate.check?.exists == true
                          ? 'Already on file · ${duplicate.check!.match?.name ?? 'a lead'}'
                              '${duplicate.check!.match?.stageName == null ? '' : ' · ${duplicate.check!.match!.stageName}'}'
                              '${duplicate.check!.match?.ownerName == null ? '' : ' · ${duplicate.check!.match!.ownerName}'}'
                          : '';
                  return SizedBox(
                    height: 20,
                    child: text.isEmpty
                        ? null
                        : Text(
                            text,
                            style: RvmType.caption.copyWith(
                                color: duplicate.checking
                                    ? p.textMuted
                                    : p.danger,
                                fontWeight: FontWeight.w600),
                          ),
                  );
                },
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Alternate number (optional)',
                child: TextField(
                  controller: _alt,
                  keyboardType: TextInputType.phone,
                  maxLength: 16,
                  buildCounter: TeamField.limitCounter,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Source',
                child: DropdownButtonFormField<String>(
                  initialValue: state.source,
                  isExpanded: true,
                  icon: TeamField.dropdownIcon,
                  decoration: TeamField.dropdownDecoration,
                  style: RvmType.body.copyWith(color: p.text),
                  iconEnabledColor: p.textMuted,
                  borderRadius: BorderRadius.circular(RvmRadius.md),
                  items: const [
                    DropdownMenuItem(value: 'manual', child: Text('Walk-in')),
                    DropdownMenuItem(value: 'ivr', child: Text('Inbound call')),
                    DropdownMenuItem(
                        value: 'referral', child: Text('Referral')),
                  ],
                  onChanged: (source) {
                    if (source != null) {
                      context
                          .read<CrmAddLeadBloc>()
                          .add(CrmAddLeadSource(source));
                    }
                  },
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Campaign',
                child: DropdownButtonFormField<int>(
                  initialValue: state.campaignId,
                  isExpanded: true,
                  icon: TeamField.dropdownIcon,
                  decoration: TeamField.dropdownDecoration,
                  style: RvmType.body.copyWith(color: p.text),
                  iconEnabledColor: p.textMuted,
                  borderRadius: BorderRadius.circular(RvmRadius.md),
                  items: [
                    for (final campaign in campaigns)
                      DropdownMenuItem(
                          value: campaign.id,
                          child: Text(campaign.name,
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (id) {
                    if (id != null) {
                      context
                          .read<CrmAddLeadBloc>()
                          .add(CrmAddLeadCampaign(id));
                    }
                  },
                ),
              ),
              if (state.failure != null) ...[
                const SizedBox(height: RvmSpacing.md),
                // The server's message (`.cap`), in crimson: it is an error.
                Text(state.failure!.message,
                    style: RvmType.caption.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              // C06: the screen's one fade, primary-lg, full width.
              TeamFadeButton(
                label: state.submitting ? 'Saving…' : 'Add and dispose',
                icon: state.submitting ? null : Icons.add_rounded,
                block: true,
                onPressed: state.submitting ? null : () => _submit(context),
              ),
              const SizedBox(height: RvmSpacing.md),
              Text(
                'After saving, the dispose form opens so you can record this '
                'call at once. One phone number is always one lead.',
                style: RvmType.caption.copyWith(color: p.textMuted),
              ),
              if (_addedToday != null && _addedToday!.isNotEmpty) ...[
                const SizedBox(height: RvmSpacing.lg),
                TeamSectionHeader(
                    title: 'Added by you today',
                    count: '${_addedToday!.length}'),
                const SizedBox(height: RvmSpacing.sm),
                for (final lead in _addedToday!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                    child: CrmLeadTile(
                      lead: lead,
                      onTap: () => context.push('/crm/lead/${lead.id}'),
                      onCall: () => startCrmCall(context,
                          leadId: lead.id, lead: lead),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _submit(BuildContext context) {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a name.')));
      return;
    }
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter the full ten-digit number.')));
      return;
    }
    context.read<CrmAddLeadBloc>().add(CrmAddLeadSubmit(
          name: name,
          phone: phone,
          altPhone: _alt.text.trim().isEmpty ? null : _alt.text.trim(),
        ));
  }

  Future<void> _onResult(BuildContext context, CrmAddLeadResult result) async {
    final lead = result.lead;
    if (lead == null) {
      context.go('/crm');
      return;
    }
    if (result.callId != null) {
      context.pushReplacement(
          '/crm/lead/${lead.id}/dispose?callId=${result.callId}'
          '&origin=manual${result.existed ? '' : ''}');
      return;
    }
    // A number already on file (no kit drawing of the sheet: its header
    // and rows are the kit's, "needs design").
    await showTeamSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(title: lead.summary.name),
              const SizedBox(height: RvmSpacing.xs),
              Text(
                'Already on file${result.ownerName == null ? '' : ' · ${result.ownerName}'}',
                style: RvmType.bodySm.copyWith(color: sheet.palette.textMuted),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamListCard(rows: [
                TeamListRow(
                  icon: Icons.call_outlined,
                  title: 'Log my call',
                  onTap: () {
                    Navigator.of(sheet).pop();
                    startCrmCall(context,
                        leadId: lead.id,
                        lead: lead.summary,
                        altPhoneMasked: lead.altPhoneMasked,
                        properties: lead.properties,
                        whatsappOptOut: lead.whatsappOptOut,
                        origin: 'manual');
                  },
                ),
                if (crmCanSelfTransfer())
                  TeamListRow(
                    icon: Icons.swap_horiz,
                    title: 'Transfer to me',
                    onTap: () async {
                      Navigator.of(sheet).pop();
                      try {
                        await crmRepository().transferToMe(lead.id,
                            idempotencyKey: IdempotencyInterceptor.newKey());
                        if (context.mounted) {
                          context.push('/crm/lead/${lead.id}');
                        }
                      } on Failure catch (failure) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(failure.message)));
                        }
                      }
                    },
                  ),
                TeamListRow(
                  icon: Icons.open_in_new,
                  title: 'Open the lead',
                  onTap: () {
                    Navigator.of(sheet).pop();
                    context.push('/crm/lead/${lead.id}');
                  },
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}
