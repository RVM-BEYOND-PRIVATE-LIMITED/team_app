import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../app_validators.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/personal_bloc.dart';

/// E9: date of birth, blood group, address and emergency contact. HR owns the
/// sensitive fields; the employee may change only their blood group and
/// emergency contact (the rest is read-only here).
///
/// rvm-ds@1 template pass (team_app #156, plan step 24; kit
/// team.personal_details): the dark app bar with Refresh (C01), the HR record
/// as kit rows (C02), the editable fields as kit fields (C03-C06), the work
/// experience cards with Edit (C08), Remove (C09) and Add another role (C10),
/// and "Save changes" as the screen's one fade (C11).
class PersonalDetailsScreen extends StatelessWidget {
  const PersonalDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<PersonalBloc>()..add(const PersonalLoadRequested()),
      child: const _PersonalView(),
    );
  }
}

class _PersonalView extends StatefulWidget {
  const _PersonalView();

  @override
  State<_PersonalView> createState() => _PersonalViewState();
}

class _PersonalViewState extends State<_PersonalView> {
  static const _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-'
  ];

  final _emergencyName = TextEditingController();
  final _emergencyRelation = TextEditingController();
  final _emergencyPhone = TextEditingController();
  String? _bloodGroup;
  String? _phoneError;
  bool _seeded = false;
  bool _workSeeded = false;
  List<WorkExperience> _workExperience = [];

  @override
  void dispose() {
    _emergencyName.dispose();
    _emergencyRelation.dispose();
    _emergencyPhone.dispose();
    super.dispose();
  }

  void _seed(PersonalDetails? p) {
    if (_seeded || p == null) return;
    _seeded = true;
    _bloodGroup = p.bloodGroup;
    _emergencyName.text = p.emergencyName ?? '';
    _emergencyRelation.text = p.emergencyRelation ?? '';
    _emergencyPhone.text = p.emergencyPhone ?? '';
  }

  void _seedWork(List<WorkExperience> entries) {
    if (_workSeeded) return;
    _workSeeded = true;
    _workExperience = List<WorkExperience>.from(entries);
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Personal details',
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () =>
              context.read<PersonalBloc>().add(const PersonalRefreshed()),
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: BlocConsumer<PersonalBloc, PersonalState>(
        listenWhen: (a, b) =>
            a.savedNonce != b.savedNonce || a.saveFailure != b.saveFailure,
        listener: (context, state) {
          if (state.savedNonce > 0 && state.saveFailure == null) {
            final messenger = ScaffoldMessenger.of(context);
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  const SnackBar(content: Text('Personal details saved.')));
            // The save is complete, so this form has nothing left to do. Going
            // back is the confirmation the person expects; the SnackBar lives on
            // the app's root messenger and stays visible over the previous page.
            if (Navigator.of(context).canPop()) Navigator.of(context).pop();
          } else if (state.saveFailure != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  SnackBar(content: Text(state.saveFailure!.message)));
          }
        },
        builder: (context, state) {
          if (state.status == LoadStatus.initial ||
              (state.status == LoadStatus.loading && state.data == null)) {
            return const AppLoading(label: 'Loading your personal details');
          }
          switch (state.status) {
            case LoadStatus.failure:
              return AppError(
                message: state.failure?.message ??
                    'Could not load your personal details.',
                onRetry: () =>
                    context.read<PersonalBloc>().add(const PersonalRefreshed()),
              );
            case LoadStatus.initial:
            case LoadStatus.loading:
            case LoadStatus.empty:
            case LoadStatus.success:
              _seed(state.data);
              _seedWork(state.workExperience);
              return _form(context, state);
          }
        },
      ),
    );
  }

  Widget _form(BuildContext context, PersonalState state) {
    final p = state.data;
    final palette = context.palette;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        const TeamSectionHeader(title: 'HR record'),
        const SizedBox(height: RvmSpacing.sm),
        TeamListCard(rows: [
          TeamListRow(
            icon: Icons.cake_outlined,
            title: 'Date of birth',
            subtitle: (p?.dateOfBirth == null || p!.dateOfBirth!.isEmpty)
                ? 'Not recorded'
                : p.dateOfBirth,
            trailing:
                Icon(Icons.lock_outline, size: 18, color: palette.textMuted),
          ),
          TeamListRow(
            icon: Icons.home_outlined,
            title: 'Address',
            subtitle: (p?.addressOneLine == null || p!.addressOneLine!.isEmpty)
                ? 'Not recorded'
                : p.addressOneLine,
            trailing:
                Icon(Icons.lock_outline, size: 18, color: palette.textMuted),
          ),
        ]),
        const SizedBox(height: RvmSpacing.lg),
        const TeamSectionHeader(title: 'You can change'),
        const SizedBox(height: RvmSpacing.sm),
        TeamCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamField(
                label: 'Blood group',
                child: DropdownButtonFormField<String>(
                  initialValue: _bloodGroup,
                  isExpanded: true,
                  icon: TeamField.dropdownIcon,
                  decoration: TeamField.dropdownDecoration,
                  style: RvmType.body.copyWith(color: palette.text),
                  iconEnabledColor: palette.textMuted,
                  borderRadius: BorderRadius.circular(RvmRadius.md),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Not set')),
                    for (final g in _bloodGroups)
                      DropdownMenuItem(value: g, child: Text(g)),
                  ],
                  onChanged: (v) => setState(() => _bloodGroup = v),
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Emergency contact name',
                child: TextField(
                  controller: _emergencyName,
                  maxLength: 100,
                  buildCounter: TeamField.limitCounter,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Relationship',
                child: TextField(
                  controller: _emergencyRelation,
                  maxLength: 50,
                  buildCounter: TeamField.limitCounter,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Emergency phone',
                child: TextField(
                  controller: _emergencyPhone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (_) {
                    if (_phoneError != null) {
                      setState(() => _phoneError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: '10-digit mobile number',
                    errorText: _phoneError,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (state.workExperienceAvailable) ...[
          const SizedBox(height: RvmSpacing.lg),
          const TeamSectionHeader(title: 'Work experience'),
          const SizedBox(height: RvmSpacing.sm),
          _WorkExperienceSection(
            entries: _workExperience,
            onAdd: () => _editWork(context, null),
            onEdit: (e) => _editWork(context, e),
            onDelete: (e) => setState(
                () => _workExperience.removeWhere((entry) => entry.id == e.id)),
          ),
        ],
        if (p?.updatedByName != null || p?.updatedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: RvmSpacing.sm),
            child: Text(
              [
                if (p?.updatedByName != null)
                  'Last updated by ${p!.updatedByName}',
                if (p?.updatedAt != null)
                  'on ${MaterialLocalizations.of(context).formatMediumDate(p!.updatedAt!.toLocal())}',
              ].join(' '),
              style: RvmType.caption.copyWith(color: palette.textMuted),
            ),
          ),
        const SizedBox(height: RvmSpacing.lg),
        TeamPrimaryButton(
          label: 'Save changes',
          icon: Icons.save_outlined,
          busy: state.saving,
          onPressed: state.saving ? null : () => _save(context),
        ),
        const SizedBox(height: RvmSpacing.lg),
      ],
    );
  }

  void _save(BuildContext context) {
    final phone = _emergencyPhone.text.trim();
    if (phone.isNotEmpty && !isValidPhone10(phone)) {
      setState(() => _phoneError = 'Enter a valid 10-digit mobile number.');
      return;
    }
    setState(() => _phoneError = null);
    context.read<PersonalBloc>().add(PersonalSubmitted(
          bloodGroup: _bloodGroup,
          emergencyName: _emergencyName.text.trim(),
          emergencyRelation: _emergencyRelation.text.trim(),
          emergencyPhone: phone,
          workExperience: _workExperience,
        ));
  }

  Future<void> _editWork(BuildContext context, WorkExperience? current) async {
    final saved = await showTeamSheet<WorkExperience>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WorkExperienceSheet(initial: current),
    );
    if (saved == null || !mounted) return;
    setState(() {
      final index = _workExperience
          .indexWhere((entry) => current != null && entry.id == current.id);
      if (index >= 0) {
        _workExperience[index] = saved;
      } else {
        _workExperience.add(saved);
      }
    });
  }
}

class _WorkExperienceSection extends StatelessWidget {
  const _WorkExperienceSection({
    required this.entries,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final List<WorkExperience> entries;
  final VoidCallback onAdd;
  final ValueChanged<WorkExperience> onEdit;
  final ValueChanged<WorkExperience> onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (entries.isEmpty)
          TeamCard(
            child: Column(
              children: [
                Text('No work experience added yet.',
                    textAlign: TextAlign.center,
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
                const SizedBox(height: RvmSpacing.sm),
                TeamOutlineButton(
                  label: 'Add work experience',
                  icon: Icons.add_rounded,
                  block: true,
                  onPressed: onAdd,
                ),
              ],
            ),
          )
        else ...[
          for (final entry in entries) ...[
            _WorkExperienceCard(
                entry: entry,
                onEdit: () => onEdit(entry),
                onDelete: () => onDelete(entry)),
            const SizedBox(height: RvmSpacing.sm),
          ],
          TeamOutlineButton(
            label: 'Add another role',
            icon: Icons.add_rounded,
            block: true,
            onPressed: onAdd,
          ),
        ],
      ],
    );
  }
}

class _WorkExperienceCard extends StatelessWidget {
  const _WorkExperienceCard({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
  });

  final WorkExperience entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dates = entry.isCurrent
        ? '${_monthYear(entry.fromDate)} – Present'
        : entry.toDate == null
            ? _monthYear(entry.fromDate)
            : '${_monthYear(entry.fromDate)} – ${_monthYear(entry.toDate!)}';
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.company,
              style: RvmType.bodySm
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          Text(entry.roleTitle, style: RvmType.bodySm.copyWith(color: p.text)),
          Text(dates, style: RvmType.caption.copyWith(color: p.textMuted)),
          if (entry.location != null && entry.location!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 14, color: p.textMuted),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(entry.location!,
                      style: RvmType.caption.copyWith(color: p.textMuted)),
                ),
              ],
            ),
          ],
          if (entry.description != null && entry.description!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(entry.description!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: RvmType.bodySm.copyWith(color: p.text)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (entry.isCurrent)
                const TeamPill(
                    label: 'Current', tone: TeamPillTone.success, dense: true),
              TeamPill(
                label: entry.isVisible ? 'Visible to team' : 'Hidden',
                tone:
                    entry.isVisible ? TeamPillTone.info : TeamPillTone.neutral,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              TeamOutlineButton(
                label: 'Edit',
                icon: Icons.edit_outlined,
                size: TeamButtonSize.sm,
                onPressed: onEdit,
              ),
              TeamDangerOutlineButton(
                label: 'Remove',
                icon: Icons.delete_outline,
                size: TeamButtonSize.sm,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _monthYear(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  const months = [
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
  return '${months[date.month - 1]} ${date.year}';
}

String _isoDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// "Add work experience" / "Edit work experience": the sheet owns its fields'
/// controllers and lets them go only once it is gone, never while its closing
/// transition still draws them (build plan: the #51 disposal pattern fixed in
/// 6dfeda0).
class _WorkExperienceSheet extends StatefulWidget {
  const _WorkExperienceSheet({this.initial});
  final WorkExperience? initial;

  @override
  State<_WorkExperienceSheet> createState() => _WorkExperienceSheetState();
}

class _WorkExperienceSheetState extends State<_WorkExperienceSheet> {
  final _company = TextEditingController();
  final _role = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  DateTime? _from;
  DateTime? _to;
  bool _current = false;
  bool _visible = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.initial;
    if (entry != null) {
      _company.text = entry.company;
      _role.text = entry.roleTitle;
      _location.text = entry.location ?? '';
      _description.text = entry.description ?? '';
      _from = DateTime.tryParse(entry.fromDate);
      _to = entry.toDate == null ? null : DateTime.tryParse(entry.toDate!);
      _current = entry.isCurrent;
      _visible = entry.isVisible;
    }
  }

  @override
  void dispose() {
    _company.dispose();
    _role.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickFrom() async {
    final now = DateTime.now();
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: _from ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null) setState(() => _from = picked);
  }

  Future<void> _pickTo() async {
    final now = DateTime.now();
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: _to ?? now,
      firstDate: _from ?? DateTime(1950),
      lastDate: now,
    );
    if (picked != null) setState(() => _to = picked);
  }

  void _save() {
    final company = _company.text.trim();
    final role = _role.text.trim();
    if (company.isEmpty) {
      setState(() => _error = 'Company is required.');
      return;
    }
    if (role.isEmpty) {
      setState(() => _error = 'Job title is required.');
      return;
    }
    if (_from == null) {
      setState(() => _error = 'Start date is required.');
      return;
    }
    if (!_current && _to != null && _to!.isBefore(_from!)) {
      setState(() => _error = 'End date cannot be before the start date.');
      return;
    }
    final entry = WorkExperience(
      id: widget.initial?.id ??
          'local-${DateTime.now().microsecondsSinceEpoch.toString()}',
      company: company,
      roleTitle: role,
      fromDate: _isoDay(_from!),
      toDate: _current ? null : (_to == null ? null : _isoDay(_to!)),
      isCurrent: _current,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      description:
          _description.text.trim().isEmpty ? null : _description.text.trim(),
      isVisible: _visible,
    );
    Navigator.of(context).pop(entry);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.s5 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeamSheetHeader(
              title: widget.initial == null
                  ? 'Add work experience'
                  : 'Edit work experience',
              icon: Icons.work_outline_rounded,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: RvmSpacing.md),
            TeamField(
              label: 'Company',
              child: TextField(
                controller: _company,
                maxLength: 200,
                buildCounter: TeamField.limitCounter,
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Job title',
              child: TextField(
                controller: _role,
                maxLength: 200,
                buildCounter: TeamField.limitCounter,
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            Row(
              children: [
                Expanded(
                  child: TeamOutlineButton(
                    label: _from == null ? 'Start date' : _isoDay(_from!),
                    icon: Icons.calendar_month_outlined,
                    block: true,
                    onPressed: _pickFrom,
                  ),
                ),
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: TeamOutlineButton(
                    label: _to == null ? 'End date' : _isoDay(_to!),
                    icon: Icons.event_outlined,
                    block: true,
                    onPressed: _current ? null : _pickTo,
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _current,
              onChanged: (v) => setState(() {
                _current = v;
                if (v) _to = null;
              }),
              title: const Text('I currently work here'),
            ),
            TeamField(
              label: 'Location (optional)',
              child: TextField(
                controller: _location,
                maxLength: 200,
                buildCounter: TeamField.limitCounter,
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Description (optional)',
              child: TextField(
                controller: _description,
                maxLength: 1000,
                minLines: 2,
                maxLines: 4,
                buildCounter: TeamField.limitCounter,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _visible,
              onChanged: (v) => setState(() => _visible = v),
              title: const Text('Show on my profile'),
              subtitle:
                  const Text('Colleagues can see this role on your profile.'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_error!,
                    style: RvmType.caption.copyWith(color: p.danger)),
              ),
            const SizedBox(height: RvmSpacing.md),
            TeamPrimaryButton(
              label: 'Save work experience',
              icon: Icons.save_outlined,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
