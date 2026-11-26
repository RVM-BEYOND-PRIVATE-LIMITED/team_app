import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/team_stage2_repository.dart';
import '../../domain/ess_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../hr/employee_picker.dart';
import '../stage2/stage2_shared.dart';

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _hhmm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TeamStage2Repository _repo() => stage2Repository();

/// Marketing creates a card: title, kind, accounts, editor, brief, deadline.
///
/// rvm-ds@1, applied from the tokens (team_app #156, plan step 30): this
/// screen has no kit drawing, so it is flagged "needs design". The kit's
/// fields, list rows and the one orange fade ("Create card") carry the look;
/// every label, handler and the request body stay as they were.
class SocialCardFormScreen extends StatefulWidget {
  const SocialCardFormScreen({super.key});
  @override
  State<SocialCardFormScreen> createState() => _SocialCardFormScreenState();
}

class _SocialCardFormScreenState extends State<SocialCardFormScreen> {
  final _title = TextEditingController();
  final _hook = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  Future<List<SocialAccount>>? _accounts;
  final Set<String> _accountIds = {};
  OrgCard? _editor;
  DateTime? _deadline;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _accounts = _repo().socialAccounts();
  }

  @override
  void dispose() {
    _title.dispose();
    _hook.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickEditor() async {
    final picked = await pickEmployee(context, title: 'Choose the editor');
    if (picked != null && mounted) setState(() => _editor = picked);
  }

  Future<void> _pickDeadline() async {
    final day = await showRvmDatePicker(
        context: context,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (day != null && mounted) setState(() => _deadline = day);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Add a title.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await _repo().createCard({
        'title': title,
        if (_accountIds.isNotEmpty) 'accounts': _accountIds.toList(),
        if (_editor != null) 'editor': _editor!.id,
        if (_deadline != null) 'deadline': _isoDay(_deadline!),
        'brief': {
          if (_hook.text.trim().isNotEmpty) 'hook': _hook.text.trim(),
          if (_reference.text.trim().isNotEmpty)
            'reference': _reference.text.trim(),
          if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        },
      }, key: 'card-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) Navigator.of(context).pop(true);
    } on Failure catch (f) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('New card')),
      body: FutureBuilder<List<SocialAccount>>(
        future: _accounts,
        builder: (context, snapshot) {
          final accounts = snapshot.data ?? const <SocialAccount>[];
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamField(
                label: 'Title',
                child: TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences),
              ),
              const SizedBox(height: RvmSpacing.s3),
              Text('Accounts', style: RvmType.h3.copyWith(color: p.text)),
              if (accounts.isNotEmpty) ...[
                const SizedBox(height: RvmSpacing.sm),
                TeamListCard(rows: [
                  for (final account in accounts)
                    TeamListRow(
                      title: '${account.brand} · ${account.name}',
                      subtitle: account.handle,
                      leading: const TeamIconBadge(icon: Icons.public),
                      trailing: Checkbox(
                        value: _accountIds.contains(account.id),
                        onChanged: (on) => setState(() {
                          if (on == true) {
                            _accountIds.add(account.id);
                          } else {
                            _accountIds.remove(account.id);
                          }
                        }),
                      ),
                      onTap: () => setState(() {
                        if (_accountIds.contains(account.id)) {
                          _accountIds.remove(account.id);
                        } else {
                          _accountIds.add(account.id);
                        }
                      }),
                    ),
                ]),
              ],
              const SizedBox(height: RvmSpacing.s3),
              TeamListCard(rows: [
                TeamListRow(
                  title: 'Editor',
                  subtitle: _editor?.fullName ?? 'Not assigned',
                  icon: Icons.person_outline,
                  onTap: _pickEditor,
                ),
                TeamListRow(
                  title: 'Deadline',
                  subtitle: _deadline == null ? 'None' : _isoDay(_deadline!),
                  icon: Icons.event_outlined,
                  onTap: _pickDeadline,
                ),
              ]),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Hook',
                child: TextField(controller: _hook),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Reference link',
                child: TextField(controller: _reference),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Notes',
                child: TextField(controller: _notes, minLines: 2, maxLines: 4),
              ),
              const SizedBox(height: RvmSpacing.lg),
              TeamPrimaryButton(
                label: 'Create card',
                busy: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Marketing books a shoot after checking when everyone tagged is free.
///
/// rvm-ds@1 from the tokens (team_app #156, plan step 30): no kit drawing,
/// so flagged "needs design". The kit's fields and rows carry the form, the
/// free slots stay the kit's chips and the one orange fade is "Book shoot".
/// Every label, handler and the request body stay as they were.
class ShootBookingScreen extends StatefulWidget {
  const ShootBookingScreen({super.key});
  @override
  State<ShootBookingScreen> createState() => _ShootBookingScreenState();
}

class _ShootBookingScreenState extends State<ShootBookingScreen> {
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _prepare = TextEditingController();
  final List<OrgCard> _people = [];
  DateTime _day = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _start = const TimeOfDay(hour: 11, minute: 0);
  int _minutes = 60;
  Future<List<FreeSlot>>? _slots;
  FreeSlot? _picked;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _prepare.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final day = await showRvmDatePicker(
        context: context,
        initialDate: _day,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 60)));
    if (day != null && mounted) {
      setState(() {
        _day = day;
        _slots = null;
        _picked = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _start);
    if (time != null && mounted) {
      setState(() {
        _start = time;
        _slots = null;
        _picked = null;
      });
    }
  }

  Future<void> _addPerson() async {
    final person = await pickEmployee(context, title: 'Tag a person');
    if (person == null || !mounted) return;
    if (_people.any((p) => p.id == person.id)) return;
    setState(() {
      _people.add(person);
      _slots = null;
      _picked = null;
    });
  }

  Future<void> _findSlots() async {
    if (_people.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tag at least one person first.')));
      return;
    }
    setState(() {
      _picked = null;
      _slots = _repo().freeSlots(
        from: '${_isoDay(_day)}T00:00:00',
        employeeIds: [for (final p in _people) p.id],
        minutes: _minutes,
      );
    });
  }

  Future<void> _book() async {
    if (_people.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tag at least one person first.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final slot = _picked;
      await _repo().bookShoot({
        if (_title.text.trim().isNotEmpty) 'title': _title.text.trim(),
        'day': slot?.day.isNotEmpty == true ? slot!.day : _isoDay(_day),
        'start_time': slot?.startTime.isNotEmpty == true
            ? slot!.startTime
            : _hhmm(_start),
        'minutes': _minutes,
        'place': _place.text.trim(),
        'prepare': _prepare.text.trim(),
        'people': [for (final p in _people) p.id],
      }, key: 'shoot-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) Navigator.of(context).pop(true);
    } on Failure catch (f) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Book a shoot')),
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamField(
            label: 'Title',
            child: TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamListCard(rows: [
            TeamListRow(
              title: 'Day',
              subtitle: _isoDay(_day),
              icon: Icons.event_outlined,
              onTap: _pickDay,
            ),
            TeamListRow(
              title: 'Start',
              subtitle: _hhmm(_start),
              icon: Icons.schedule_outlined,
              onTap: _pickTime,
            ),
          ]),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Length',
            child: DropdownButtonFormField<int>(
              initialValue: _minutes,
              isExpanded: true,
              icon: TeamField.dropdownIcon,
              decoration: TeamField.dropdownDecoration,
              style: RvmType.body.copyWith(color: p.text),
              iconEnabledColor: p.textMuted,
              borderRadius: BorderRadius.circular(RvmRadius.md),
              items: const [
                DropdownMenuItem(value: 30, child: Text('30 minutes')),
                DropdownMenuItem(value: 60, child: Text('1 hour')),
                DropdownMenuItem(value: 90, child: Text('1.5 hours')),
                DropdownMenuItem(value: 120, child: Text('2 hours')),
              ],
              onChanged: (v) => setState(() {
                _minutes = v ?? 60;
                _slots = null;
                _picked = null;
              }),
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Place',
            child: TextField(controller: _place),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'What to prepare',
            child: TextField(controller: _prepare),
          ),
          const SizedBox(height: RvmSpacing.md),
          Row(
            children: [
              Expanded(
                  child: Text('Tagged people',
                      style: RvmType.h3.copyWith(color: p.text))),
              TeamTextButton(
                label: 'Tag',
                icon: Icons.person_add_alt,
                size: TeamButtonSize.md,
                onPressed: _addPerson,
              ),
            ],
          ),
          if (_people.isNotEmpty)
            TeamListCard(rows: [
              for (final person in _people)
                TeamListRow(
                  title: person.fullName,
                  icon: Icons.person_outline,
                  trailing: IconButton(
                    tooltip: 'Remove',
                    onPressed: () => setState(() {
                      _people.remove(person);
                      _slots = null;
                      _picked = null;
                    }),
                    icon: const Icon(Icons.close),
                  ),
                ),
            ]),
          const SizedBox(height: RvmSpacing.s3),
          TeamOutlineButton(
            label: 'Find a slot when all are free',
            icon: Icons.event_available_outlined,
            block: true,
            onPressed: _findSlots,
          ),
          FutureBuilder<List<FreeSlot>>(
            future: _slots,
            builder: (context, snapshot) {
              if (_slots == null) return const SizedBox.shrink();
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                    padding: EdgeInsets.symmetric(vertical: RvmSpacing.s3),
                    child: AppLoading(label: 'Looking for a slot…'));
              }
              if (snapshot.hasError) {
                return Padding(
                    padding: const EdgeInsets.only(top: RvmSpacing.sm),
                    child: stage2Failure(
                        snapshot.error is Failure
                            ? snapshot.error as Failure
                            : null,
                        onRetry: _findSlots));
              }
              final slots = snapshot.data ?? const [];
              if (slots.isEmpty) {
                return Padding(
                    padding: const EdgeInsets.only(top: RvmSpacing.sm),
                    child: Text(
                        'No slot is free for everyone in the next 7 days.',
                        style: RvmType.bodySm.copyWith(color: p.textMuted)));
              }
              return Padding(
                padding: const EdgeInsets.only(top: RvmSpacing.sm),
                child: Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.sm,
                  children: [
                    for (final slot in slots)
                      ChoiceChip(
                        selected: _picked == slot,
                        label: Text('${slot.day} · ${slot.startTime}'),
                        onSelected: (_) => setState(() => _picked = slot),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: RvmSpacing.lg),
          TeamPrimaryButton(
            label: 'Book shoot',
            busy: _saving,
            onPressed: _saving ? null : _book,
          ),
        ],
      ),
    );
  }
}

/// Marketing edits the account list, so a new channel needs no code change.
///
/// rvm-ds@1 from the tokens (team_app #156, plan step 30): no kit drawing,
/// so flagged "needs design". Each account is a kit list row with its
/// switch, and the edit dialog is the kit's dark Save with a text Cancel.
/// The edit dialog now owns its two fields' controllers and lets them go
/// when it is gone: before, they were made for the dialog and never
/// disposed, so every edit leaked them (the #6dfeda0 pattern).
class SocialAccountsScreen extends StatefulWidget {
  const SocialAccountsScreen({super.key});
  @override
  State<SocialAccountsScreen> createState() => _SocialAccountsScreenState();
}

class _SocialAccountsScreenState extends State<SocialAccountsScreen> {
  Future<List<SocialAccount>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _repo().socialAccounts();
      });

  Future<void> _edit(SocialAccount account) async {
    final edited = await showTeamDialog<({String name, String handle})>(
      context: context,
      builder: (_) =>
          _EditAccountDialog(name: account.name, handle: account.handle),
    );
    if (edited == null || !mounted) return;
    try {
      await _repo().updateAccount(
          account.id,
          {
            'name': edited.name,
            'handle': edited.handle,
          },
          key: 'account-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  Future<void> _toggle(SocialAccount account) async {
    try {
      await _repo().updateAccount(account.id, {'active': !account.active},
          key: 'account-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Social accounts')),
      body: FutureBuilder<List<SocialAccount>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading accounts…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final accounts = snapshot.data ?? const [];
          if (accounts.isEmpty) return stage2Empty('No accounts yet.');
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamListCard(rows: [
                for (final a in accounts)
                  TeamListRow(
                    title: '${a.brand} · ${a.name}',
                    subtitle: '${a.platform} · ${a.handle}',
                    leading: const TeamIconBadge(icon: Icons.public),
                    trailing: Switch(
                      value: a.active,
                      onChanged: (_) => _toggle(a),
                    ),
                    onTap: () => _edit(a),
                  ),
              ]),
            ],
          );
        },
      ),
    );
  }
}

/// "Edit account": its name and handle, given back trimmed on Save (nothing
/// on Cancel). The dialog owns the two fields' controllers and lets them go
/// only once it is gone, so the closing fade still draws live fields.
class _EditAccountDialog extends StatefulWidget {
  const _EditAccountDialog({required this.name, required this.handle});

  final String name;
  final String handle;

  @override
  State<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends State<_EditAccountDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _handle = TextEditingController(text: widget.handle);

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Edit account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamField(
              label: 'Name',
              child: TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamField(
              label: 'Handle',
              child: TextField(controller: _handle),
            ),
          ],
        ),
        actions: [
          TeamDialogActions(
            confirmLabel: 'Save',
            onConfirm: () => Navigator.of(context)
                .pop((name: _name.text.trim(), handle: _handle.text.trim())),
          ),
        ],
      );
}
