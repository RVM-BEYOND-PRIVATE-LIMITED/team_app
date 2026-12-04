import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import 'crm_shared.dart';

const _statusOptions = <String, String>{
  'uncontacted': 'Uncontacted',
  'in_progress': 'In progress',
  'follow_up': 'Follow-up',
  'not_connected': 'Not connected',
  'converted': 'Converted',
  'lost': 'Lost',
  'closed': 'Closed',
};

const _followupOptions = <String, String>{
  'none': 'None',
  'missed': 'Missed',
  'today': 'Today',
  'tomorrow': 'Tomorrow',
  'next_7_days': 'Next 7 days',
  'next_30_days': 'Next 30 days',
};

const _sourceOptions = <String, String>{
  'manual': 'Manual',
  'ivr': 'IVR',
  'referral': 'Referral',
  'website': 'Website',
  'student_app': 'Student app',
  'facebook': 'Facebook',
  'instagram': 'Instagram',
  'meta': 'Meta',
  'upload': 'Upload',
  'imported': 'Imported',
  'badabhai_campus': 'BadaBhai Campus',
};

/// `/crm/filters` — the pack's full lead filters (Pack 01 team.crm_filters).
///
/// The server's filter grammar is real; this screen draws the keys the phone
/// pack lists: status, stage, tag, follow-up, campaign, source, created dates
/// and attempts, plus the owner for a Team Leader and above. Saved filters
/// are read and applied, and the current filter can be saved by name.
class CrmFiltersScreen extends StatefulWidget {
  const CrmFiltersScreen({super.key});

  @override
  State<CrmFiltersScreen> createState() => _CrmFiltersScreenState();
}

class _CrmFiltersScreenState extends State<CrmFiltersScreen> {
  bool _loading = true;
  Failure? _failure;
  CrmSetup? _setup;
  List<CrmTeamPerson> _people = const [];
  List<CrmSavedFilter> _saved = const [];

  final Set<String> _statuses = {};
  int? _stageId;
  final Set<int> _tagIds = {};
  String? _followup;
  int? _campaignId;
  String? _source;
  DateTime? _createdFrom;
  DateTime? _createdTo;
  int? _attemptsMin;
  int? _attemptsMax;
  final Set<String> _ownerIds = {};

  Future<CrmLeadPage>? _results;
  Map<String, dynamic>? _lastFilters;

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
      final setup = await repo.setup();
      CrmMe? me;
      var people = const <CrmTeamPerson>[];
      var saved = const <CrmSavedFilter>[];
      try {
        me = await repo.me();
      } catch (_) {
        me = null;
      }
      if (me != null && me.level != 'counsellor') {
        try {
          people = await repo.teamState();
        } catch (_) {
          people = const [];
        }
      }
      try {
        saved = await repo.savedFilters();
      } catch (_) {
        saved = const [];
      }
      if (!mounted) return;
      setState(() {
        _setup = setup;
        _people = people;
        _saved = saved;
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

  Map<String, dynamic> _filters() {
    final out = <String, dynamic>{};
    if (_statuses.isNotEmpty) out['status'] = _statuses.toList();
    if (_stageId != null) out['stage_ids'] = [_stageId];
    if (_tagIds.isNotEmpty) out['tag_ids'] = _tagIds.toList();
    if (_followup != null) out['followup'] = _followup;
    if (_campaignId != null) out['campaign_ids'] = [_campaignId];
    if (_source != null) out['sources'] = [_source];
    if (_createdFrom != null || _createdTo != null) {
      out['created'] = {
        if (_createdFrom != null) 'from': _iso(_createdFrom!),
        if (_createdTo != null) 'to': _iso(_createdTo!),
      };
    }
    if (_attemptsMin != null || _attemptsMax != null) {
      out['attempts'] = {
        if (_attemptsMin != null) 'min': _attemptsMin,
        if (_attemptsMax != null) 'max': _attemptsMax,
      };
    }
    if (_ownerIds.isNotEmpty) out['owner_ids'] = _ownerIds.toList();
    return out;
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  void _clear() {
    setState(() {
      _statuses.clear();
      _stageId = null;
      _tagIds.clear();
      _followup = null;
      _campaignId = null;
      _source = null;
      _createdFrom = null;
      _createdTo = null;
      _attemptsMin = null;
      _attemptsMax = null;
      _ownerIds.clear();
      _results = null;
      _lastFilters = null;
    });
  }

  void _show() {
    final filters = _filters();
    setState(() {
      _lastFilters = filters;
      _results = crmRepository().searchMyLeads(filters, limit: 100);
    });
  }

  void _applySaved(CrmSavedFilter saved) {
    setState(() {
      _lastFilters = saved.filters;
      _results = crmRepository().searchMyLeads(saved.filters, limit: 100);
    });
  }

  Future<void> _save() async {
    final name = await showTeamDialog<String>(
      context: context,
      builder: (_) => const _NameDialog(),
    );
    if (name == null || !mounted) return;
    try {
      final saved = await crmRepository().saveFilter(name, _filters());
      if (!mounted) return;
      setState(() {
        _saved = [..._saved.where((f) => f.name != saved.name), saved]
          ..sort((a, b) => a.name.compareTo(b.name));
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _pickCreated({required bool from}) async {
    final now = DateTime.now();
    final day = await showRvmDatePicker(
      context: context,
      initialDate: (from ? _createdFrom : _createdTo) ?? now,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
    );
    if (day == null || !mounted) return;
    setState(() {
      if (from) {
        _createdFrom = day;
      } else {
        _createdTo = day;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Filters')),
        body: const AppLoading(label: 'Loading the filters…'),
      );
    }
    if (_failure != null || _setup == null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Filters')),
        body: crmFailure(_failure, onRetry: _load),
      );
    }
    final setup = _setup!;
    final tags = crmTagChoices(setup.stages);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Filters'),
        actions: [
          TextButton(onPressed: _clear, child: const Text('Clear')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          if (_saved.isNotEmpty) ...[
            const TeamSectionHeader(title: 'Saved filters'),
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                for (final saved in _saved)
                  ActionChip(
                    label: Text(saved.name),
                    onPressed: () => _applySaved(saved),
                  ),
              ],
            ),
            const SizedBox(height: RvmSpacing.md),
          ],
          const TeamSectionHeader(title: 'Status'),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            children: [
              for (final entry in _statusOptions.entries)
                FilterChip(
                  selected: _statuses.contains(entry.key),
                  label: Text(entry.value),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _statuses.add(entry.key);
                    } else {
                      _statuses.remove(entry.key);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          _dropdown<int>(
            label: 'Stage',
            value: _stageId,
            items: [
              for (final stage in setup.stages) (stage.id, stage.name),
            ],
            onChanged: (v) => setState(() => _stageId = v),
          ),
          const SizedBox(height: RvmSpacing.s3),
          if (tags.isNotEmpty) ...[
            const TeamSectionHeader(title: 'Tag'),
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                // KP, 4 Dec 2026 (the Sales Head): tags only, A to Z; a name
                // that several stages share is one chip standing for all.
                for (final choice in tags)
                  FilterChip(
                    selected: _tagIds.containsAll(choice.ids),
                    label: Text(choice.name),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _tagIds.addAll(choice.ids);
                      } else {
                        _tagIds.removeAll(choice.ids);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: RvmSpacing.md),
          ],
          const TeamSectionHeader(title: 'Follow-up'),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            children: [
              for (final entry in _followupOptions.entries)
                ChoiceChip(
                  selected: _followup == entry.key,
                  label: Text(entry.value),
                  onSelected: (on) => setState(
                      () => _followup = on ? entry.key : null),
                ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          _dropdown<int>(
            label: 'Campaign',
            value: _campaignId,
            items: [
              for (final campaign in setup.campaigns) (campaign.id, campaign.name),
            ],
            onChanged: (v) => setState(() => _campaignId = v),
          ),
          const SizedBox(height: RvmSpacing.s3),
          _dropdown<String>(
            label: 'Source',
            value: _source,
            items: _sourceOptions.entries.map((e) => (e.key, e.value)).toList(),
            onChanged: (v) => setState(() => _source = v),
          ),
          const SizedBox(height: RvmSpacing.md),
          const TeamSectionHeader(title: 'Created'),
          const SizedBox(height: RvmSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TeamOutlineButton(
                  label: _createdFrom == null
                      ? 'From'
                      : _iso(_createdFrom!),
                  size: TeamButtonSize.md,
                  onPressed: () => _pickCreated(from: true),
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamOutlineButton(
                  label: _createdTo == null ? 'To' : _iso(_createdTo!),
                  size: TeamButtonSize.md,
                  onPressed: () => _pickCreated(from: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.md),
          const TeamSectionHeader(title: 'Attempts'),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            children: [
              for (final option in const [
                ('0', 0, 0),
                ('1', 1, 1),
                ('2–3', 2, 3),
                ('4+', 4, null),
              ])
                ChoiceChip(
                  selected: _attemptsMin == option.$2 &&
                      _attemptsMax == option.$3,
                  label: Text(option.$1),
                  onSelected: (on) => setState(() {
                    _attemptsMin = on ? option.$2 : null;
                    _attemptsMax = on ? option.$3 : null;
                  }),
                ),
            ],
          ),
          if (_people.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.md),
            const TeamSectionHeader(title: 'Owner'),
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                for (final person in _people)
                  FilterChip(
                    selected: _ownerIds.contains(person.userId),
                    label: Text(person.name),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _ownerIds.add(person.userId);
                      } else {
                        _ownerIds.remove(person.userId);
                      }
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: RvmSpacing.lg),
          TeamFadeButton(
            label: 'Show leads',
            icon: Icons.search_rounded,
            block: true,
            onPressed: _show,
          ),
          const SizedBox(height: RvmSpacing.sm),
          TeamOutlineButton(
            label: 'Save this filter',
            icon: Icons.bookmark_add_outlined,
            block: true,
            onPressed: _save,
          ),
          if (_results != null) ...[
            const SizedBox(height: RvmSpacing.lg),
            const TeamSectionHeader(title: 'Leads'),
            const SizedBox(height: RvmSpacing.sm),
            FutureBuilder<CrmLeadPage>(
              future: _results,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AppLoading(label: 'Matching leads…');
                }
                if (snapshot.hasError) {
                  return crmFailure(
                      snapshot.error is Failure ? snapshot.error as Failure : null,
                      onRetry: _show);
                }
                final leads = snapshot.data?.leads ?? const <CrmLeadSummary>[];
                if (leads.isEmpty) {
                  return stage2Empty('No lead matches this filter.');
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${crmCountLine(leads.length, snapshot.data?.total)}'
                      '${_lastFilters == null ? '' : ' · ${_lastFilters!.length} filter${_lastFilters!.length == 1 ? '' : 's'}'}',
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                    const SizedBox(height: RvmSpacing.sm),
                    for (final lead in leads)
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
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required List<(T, String)> items,
    required ValueChanged<T?> onChanged,
  }) {
    return TeamField(
      label: label,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        icon: TeamField.dropdownIcon,
        decoration: TeamField.dropdownDecoration,
        borderRadius: BorderRadius.circular(RvmRadius.md),
        items: [
          const DropdownMenuItem(value: null, child: Text('Any')),
          for (final (id, name) in items)
            DropdownMenuItem(value: id, child: Text(name)),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Save this filter'),
        content: TeamField(
          label: 'Name',
          child: TextField(controller: _name, autofocus: true),
        ),
        actions: [
          TeamDialogActions(
            confirmLabel: 'Save',
            onConfirm: () {
              final name = _name.text.trim();
              if (name.isEmpty) return;
              Navigator.of(context).pop(name);
            },
          ),
        ],
      );
}
