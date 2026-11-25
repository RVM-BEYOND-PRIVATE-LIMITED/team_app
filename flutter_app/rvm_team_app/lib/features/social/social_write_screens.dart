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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New card')),
        body: FutureBuilder<List<SocialAccount>>(
          future: _accounts,
          builder: (context, snapshot) {
            final accounts = snapshot.data ?? const <SocialAccount>[];
            return ListView(
              padding: const EdgeInsets.all(RvmSpacing.md),
              children: [
                TextField(
                    controller: _title,
                    decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: RvmSpacing.md),
                Text('Accounts', style: Theme.of(context).textTheme.titleSmall),
                for (final account in accounts)
                  CheckboxListTile(
                    value: _accountIds.contains(account.id),
                    title: Text('${account.brand} · ${account.name}'),
                    subtitle: Text(account.handle),
                    onChanged: (on) => setState(() {
                      if (on == true) {
                        _accountIds.add(account.id);
                      } else {
                        _accountIds.remove(account.id);
                      }
                    }),
                  ),
                const SizedBox(height: RvmSpacing.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Editor'),
                  subtitle: Text(_editor?.fullName ?? 'Not assigned'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickEditor,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Deadline'),
                  subtitle: Text(_deadline == null ? 'None' : _isoDay(_deadline!)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDeadline,
                ),
                const SizedBox(height: RvmSpacing.md),
                TextField(
                    controller: _hook,
                    decoration: const InputDecoration(labelText: 'Hook')),
                TextField(
                    controller: _reference,
                    decoration:
                        const InputDecoration(labelText: 'Reference link')),
                TextField(
                    controller: _notes,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Notes')),
                const SizedBox(height: RvmSpacing.lg),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Create card'),
                ),
              ],
            );
          },
        ),
      );
}

/// Marketing books a shoot after checking when everyone tagged is free.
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
        'start_time':
            slot?.startTime.isNotEmpty == true ? slot!.startTime : _hhmm(_start),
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Book a shoot')),
        body: ListView(
          padding: const EdgeInsets.all(RvmSpacing.md),
          children: [
            TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title')),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: const Text('Day'),
              subtitle: Text(_isoDay(_day)),
              onTap: _pickDay,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: const Text('Start'),
              subtitle: Text(_hhmm(_start)),
              onTap: _pickTime,
            ),
            DropdownButtonFormField<int>(
              initialValue: _minutes,
              decoration: const InputDecoration(labelText: 'Length'),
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
            TextField(
                controller: _place,
                decoration: const InputDecoration(labelText: 'Place')),
            TextField(
                controller: _prepare,
                decoration: const InputDecoration(labelText: 'What to prepare')),
            const SizedBox(height: RvmSpacing.md),
            Row(
              children: [
                Expanded(
                    child: Text('Tagged people',
                        style: Theme.of(context).textTheme.titleSmall)),
                TextButton.icon(
                    onPressed: _addPerson,
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('Tag')),
              ],
            ),
            for (final p in _people)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline),
                title: Text(p.fullName),
                trailing: IconButton(
                    onPressed: () => setState(() {
                          _people.remove(p);
                          _slots = null;
                          _picked = null;
                        }),
                    icon: const Icon(Icons.close)),
              ),
            const SizedBox(height: RvmSpacing.sm),
            OutlinedButton.icon(
                onPressed: _findSlots,
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('Find a slot when all are free')),
            FutureBuilder<List<FreeSlot>>(
              future: _slots,
              builder: (context, snapshot) {
                if (_slots == null) return const SizedBox.shrink();
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                      padding: EdgeInsets.all(12), child: AppLoading());
                }
                if (snapshot.hasError) {
                  return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: stage2Failure(
                          snapshot.error is Failure
                              ? snapshot.error as Failure
                              : null,
                          onRetry: _findSlots));
                }
                final slots = snapshot.data ?? const [];
                if (slots.isEmpty) {
                  return const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('No slot is free for everyone in the next 7 days.'));
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
            FilledButton(
              onPressed: _saving ? null : _book,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Book shoot'),
            ),
          ],
        ),
      );
}

/// Marketing edits the account list, so a new channel needs no code change.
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

  void _load() => setState(() => _future = _repo().socialAccounts());

  Future<void> _edit(SocialAccount account) async {
    final name = TextEditingController(text: account.name);
    final handle = TextEditingController(text: account.handle);
    final saved = await showTeamDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Edit account'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name')),
          TextField(
              controller: handle,
              decoration: const InputDecoration(labelText: 'Handle')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await _repo().updateAccount(account.id, {
        'name': name.text.trim(),
        'handle': handle.text.trim(),
      }, key: 'account-${DateTime.now().microsecondsSinceEpoch}');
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Social accounts')),
        body: FutureBuilder<List<SocialAccount>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AppLoading();
            }
            if (snapshot.hasError) {
              return stage2Failure(
                  snapshot.error is Failure ? snapshot.error as Failure : null,
                  onRetry: _load);
            }
            final accounts = snapshot.data ?? const [];
            if (accounts.isEmpty) return stage2Empty('No accounts yet.');
            return ListView(
              padding: const EdgeInsets.all(RvmSpacing.md),
              children: [
                for (final a in accounts)
                  TeamCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${a.brand} · ${a.name}'),
                      subtitle: Text('${a.platform} · ${a.handle}'),
                      onTap: () => _edit(a),
                      trailing: Switch(
                        value: a.active,
                        onChanged: (_) => _toggle(a),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}
