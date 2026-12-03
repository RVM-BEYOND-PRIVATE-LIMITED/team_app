import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/team_stage2_repository.dart';
import '../../domain/ess_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../hr/employee_picker.dart';
import '../stage2/stage2_shared.dart';
import 'social_refresh.dart';
import 'social_shared.dart';

String _isoDay(DateTime d) => socialIsoDay(d);

TeamStage2Repository _repo() => stage2Repository();

/// Marketing creates a card (Pack 02 team.social_card_new): kind, title,
/// accounts, editor, optional deadline and the brief, then Create and allot.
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
  List<SocialAccount> _allAccounts = const [];
  final Set<String> _accountIds = {};
  OrgCard? _editor;
  DateTime? _deadline;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _accounts = _loadAccounts();
  }

  Future<List<SocialAccount>> _loadAccounts() async {
    final list = await _repo().socialAccounts();
    _allAccounts = list;
    return list;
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
    final picked = await pickEmployee(context, title: 'Pick an editor');
    if (picked != null && mounted) setState(() => _editor = picked);
  }

  Future<void> _pickDeadline() async {
    final day = await showRvmDatePicker(
        context: context,
        initialDate: _deadline ?? DateTime.now(),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (day != null && mounted) setState(() => _deadline = day);
  }

  Future<void> _pickAccounts() async {
    final chosen = await pickSocialAccounts(context, _allAccounts,
        selected: _accountIds);
    if (chosen == null || !mounted) return;
    setState(() {
      _accountIds
        ..clear()
        ..addAll(chosen);
    });
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _say('Add a title.');
      return;
    }
    if (_accountIds.isEmpty) {
      _say('Pick an account.');
      return;
    }
    if (_editor == null) {
      _say('Pick an editor.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _repo().createCard({
        'title': title,
        'kind': 'single',
        'accounts': _accountIds.toList(),
        'editor': _editor!.id,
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
        _say(f.message);
      }
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final selected = _allAccounts
        .where((account) => _accountIds.contains(account.id))
        .toList();
    return TeamScaffold(
      title: 'New card',
      body: FutureBuilder<List<SocialAccount>>(
        future: _accounts,
        builder: (context, snapshot) {
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamSegmentedTabs(
                labels: const ['Single video', 'Shoot'],
                selectedIndex: 0,
                onChanged: (i) {
                  if (i == 1) context.push('/social/shoot/new');
                },
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamField(
                label: 'Title',
                child: TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Accounts',
                child: Wrap(
                  spacing: RvmSpacing.xs,
                  runSpacing: RvmSpacing.xs,
                  children: [
                    for (final account in selected)
                      SocialChip(
                        label: account.name,
                        selected: true,
                        onTap: () =>
                            setState(() => _accountIds.remove(account.id)),
                      ),
                    SocialChip(
                      label: 'Add',
                      onTap: _pickAccounts,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Editor',
                child: _InputBox(
                  text: _editor?.fullName ?? 'Pick an editor',
                  placeholder: _editor == null,
                  icon: Icons.person_outline,
                  onTap: _pickEditor,
                ),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Deadline (optional)',
                child: _InputBox(
                  text: _deadline == null ? 'No deadline' : _isoDay(_deadline!),
                  placeholder: _deadline == null,
                  icon: Icons.event_outlined,
                  onTap: _pickDeadline,
                ),
              ),
              const SizedBox(height: RvmSpacing.md),
              const TeamSectionHeader(title: 'Brief'),
              const SizedBox(height: RvmSpacing.sm),
              TeamField(
                label: 'Hook',
                child: TextField(controller: _hook),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Reference link',
                child:
                    TextField(controller: _reference, keyboardType: TextInputType.url),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Notes',
                child: TextField(
                    controller: _notes, minLines: 2, maxLines: 4),
              ),
              const SizedBox(height: RvmSpacing.lg),
              TeamFadeButton(
                label: 'Create and allot',
                icon: Icons.check_rounded,
                block: true,
                busy: _saving,
                onPressed: _saving ? null : _save,
              ),
              const SizedBox(height: RvmSpacing.sm),
              Text(
                _editor == null
                    ? 'The editor gets a notification now. The card shows in his list and on the board under To do.'
                    : '${_editor!.fullName} gets a notification now. The card shows in his list and on the board under To do.',
                style: RvmType.caption.copyWith(color: p.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Marketing books a shoot after checking when everyone tagged is free
/// (Pack 02 team.social_shoot_book).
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

  Future<void> _addPerson() async {
    final person = await pickEmployee(context, title: 'Tag someone');
    if (person == null || !mounted) return;
    if (_people.any((p) => p.id == person.id)) return;
    setState(() {
      _people.add(person);
      _slots = null;
      _picked = null;
    });
    _findSlots();
  }

  Future<void> _findSlots() async {
    if (_people.isEmpty) {
      _say('Tag at least one person first.');
      return;
    }
    setState(() {
      _picked = null;
      _slots = _repo().freeSlots(
        from: '${_isoDay(DateTime.now())}T00:00:00',
        employeeIds: [for (final p in _people) p.id],
        minutes: _minutes,
      );
    });
  }

  Future<void> _book() async {
    if (_people.isEmpty) {
      _say('Tag at least one person first.');
      return;
    }
    final slot = _picked;
    if (slot == null) {
      _say('Pick a free slot.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _repo().bookShoot({
        if (_title.text.trim().isNotEmpty) 'title': _title.text.trim(),
        'day': slot.day,
        'start_time': slot.startTime,
        'minutes': _minutes,
        'place': _place.text.trim(),
        'prepare': _prepare.text.trim(),
        'people': [for (final p in _people) p.id],
      }, key: 'shoot-${DateTime.now().microsecondsSinceEpoch}');
      announceSocialShootBooked();
      if (mounted) Navigator.of(context).pop(true);
    } on Failure catch (f) {
      if (mounted) {
        setState(() => _saving = false);
        _say(f.message);
      }
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _personLabel(OrgCard person) {
    final role = person.designation;
    return role == null || role.isEmpty
        ? person.fullName
        : '${person.fullName} · $role';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = _people.length;
    final slot = _picked;
    return TeamScaffold(
      title: 'Book a shoot',
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamField(
            label: 'What is being shot',
            child: TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'People in the shoot',
            child: Wrap(
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.xs,
              children: [
                for (final person in _people)
                  InputChip(
                    label: TeamFitText(_personLabel(person), oneLine: true),
                    onDeleted: () {
                      setState(() {
                        _people.remove(person);
                        _slots = null;
                        _picked = null;
                      });
                      if (_people.isNotEmpty) _findSlots();
                    },
                  ),
                SocialChip(label: 'Tag someone', onTap: _addPerson),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Place',
            child: TextField(controller: _place),
          ),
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
              onChanged: (v) {
                setState(() {
                  _minutes = v ?? 60;
                  _slots = null;
                  _picked = null;
                });
                if (_people.isNotEmpty) _findSlots();
              },
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(
            title: 'Free slots',
            caption: count == 0
                ? 'Tag people to see the slots'
                : '${count == 1 ? 'Free' : 'All $count free'} · next 7 days',
          ),
          const SizedBox(height: RvmSpacing.xs),
          Text(
            'Worked out from batch timings, approved leave, batch cover duty, '
            'shift hours and shoots already booked. Every batch counts as busy.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.sm),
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
                return Text(
                    'No time in the next 7 days when all are free.',
                    style: RvmType.bodySm.copyWith(color: p.textMuted));
              }
              final grouped = <String, List<FreeSlot>>{};
              for (final slot in slots) {
                grouped.putIfAbsent(slot.day, () => []).add(slot);
              }
              final days = grouped.keys.toList()..sort();
              return TeamCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final day in days) ...[
                      Text(socialDayLabel(day),
                          style: RvmType.bodySm
                              .copyWith(fontWeight: FontWeight.w700, color: p.text)),
                      const SizedBox(height: RvmSpacing.xs),
                      Wrap(
                        spacing: RvmSpacing.xs,
                        runSpacing: RvmSpacing.xs,
                        children: [
                          for (final option in grouped[day]!..sort((a, b) =>
                              a.startTime.compareTo(b.startTime)))
                            ChoiceChip(
                              selected: _picked == option,
                              label: Text(socialTimeLabel(option.startTime)),
                              onSelected: (_) =>
                                  setState(() => _picked = option),
                            ),
                        ],
                      ),
                      const SizedBox(height: RvmSpacing.sm),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamField(
            label: 'What to prepare',
            child: TextField(controller: _prepare),
          ),
          const SizedBox(height: RvmSpacing.lg),
          TeamFadeButton(
            label: slot == null
                ? 'Book'
                : 'Book ${socialDayLabel(slot.day)}, '
                    '${socialTimeLabel(slot.startTime)}',
            icon: Icons.event_available_outlined,
            block: true,
            busy: _saving,
            onPressed: _saving ? null : _book,
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(
            'Everyone tagged gets a notification now, a reminder the day '
            'before and an hour before.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Marketing edits the account list (Pack 02 team.social_accounts), including
/// each page or channel's connection state and its Reconnect action.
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

  Future<void> _add() async {
    final made = await showTeamSheet<({String name, String handle, String brand, String platform})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AccountForm(create: true),
    );
    if (made == null || !mounted) return;
    try {
      await _repo().createAccount({
        'name': made.name,
        'handle': made.handle,
        'brand': made.brand,
        'platform': made.platform,
      }, key: 'account-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      _say(f.message);
    }
  }

  Future<void> _edit(SocialAccount account) async {
    final edited = await showTeamSheet<
        ({String name, String handle, String brand, String platform})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AccountForm(
        create: false,
        name: account.name,
        handle: account.handle,
        brand: account.brand,
        platform: account.platform,
      ),
    );
    if (edited == null || !mounted) return;
    try {
      await _repo().updateAccount(
          account.id,
          {
            'name': edited.name,
            'handle': edited.handle,
            'brand': edited.brand,
            'platform': edited.platform,
          },
          key: 'account-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      _say(f.message);
    }
  }

  Future<void> _toggle(SocialAccount account) async {
    try {
      await _repo().updateAccount(account.id, {'active': !account.active},
          key: 'account-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      _say(f.message);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Pack 02 accounts N07: the server returns the provider's approval URL;
  /// the browser opens it, and the account is reconnected there.
  Future<void> _reconnect(SocialAccount account) async {
    try {
      final url = await _repo().socialReconnect(account.id);
      if (!mounted) return;
      if (url.isEmpty) {
        _say('The reconnect link was not returned.');
        return;
      }
      final opened = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!opened && mounted) _say('The reconnect page could not open.');
    } on Failure catch (f) {
      _say(f.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Accounts',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
        TeamHeaderAction(
            icon: Icons.add_rounded, tooltip: 'Add account', onPressed: _add),
      ],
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
          final groups = <String, List<SocialAccount>>{};
          for (final account in accounts) {
            groups
                .putIfAbsent(account.brand.isEmpty ? 'Accounts' : account.brand,
                    () => [])
                .add(account);
          }
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              Text(
                'The list of pages and channels. Add a new one here; no code '
                'change is needed. The system only reads posts; it never posts.',
                style: RvmType.caption.copyWith(color: p.textMuted),
              ),
              const SizedBox(height: RvmSpacing.md),
              for (final entry in groups.entries) ...[
                TeamSectionHeader(
                    title: entry.key, count: '${entry.value.length}'),
                const SizedBox(height: RvmSpacing.sm),
                TeamListCard(rows: [
                  for (final account in entry.value)
                    TeamListRow(
                      title: account.name,
                      subtitle:
                          '${account.platform} · ${account.connectionLabel}',
                      leading: const TeamIconBadge(icon: Icons.public),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (account.canReconnect)
                            IconButton(
                              tooltip: 'Reconnect',
                              icon: Icon(Icons.sync_rounded,
                                  color: p.danger),
                              onPressed: () => _reconnect(account),
                            ),
                          Switch(
                            value: account.active,
                            onChanged: (_) => _toggle(account),
                          ),
                        ],
                      ),
                      onTap: () => _edit(account),
                    ),
                ]),
                const SizedBox(height: RvmSpacing.md),
              ],
              Text(
                'A page that needs reconnecting is marked here; tap its '
                'Reconnect button to open the provider\'s approval page.',
                style: RvmType.caption.copyWith(color: p.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AccountForm extends StatefulWidget {
  const _AccountForm({
    required this.create,
    this.name = '',
    this.handle = '',
    this.brand = '',
    this.platform = '',
  });

  final bool create;
  final String name;
  final String handle;
  final String brand;
  final String platform;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  late final _name = TextEditingController(text: widget.name);
  late final _handle = TextEditingController(text: widget.handle);
  late final _brand = TextEditingController(text: widget.brand);
  late final _platform = TextEditingController(text: widget.platform);

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _brand.dispose();
    _platform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
            left: RvmSpacing.md,
            right: RvmSpacing.md,
            top: RvmSpacing.md,
            bottom: RvmSpacing.md + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(
                title: widget.create ? 'Add an account' : 'Edit account',
                onClose: () => Navigator.of(context).pop(),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamField(
                label: 'Name',
                child: TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Brand',
                child: TextField(
                    controller: _brand,
                    textCapitalization: TextCapitalization.words),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Platform',
                child: TextField(controller: _platform),
              ),
              const SizedBox(height: RvmSpacing.s3),
              TeamField(
                label: 'Handle',
                child: TextField(controller: _handle),
              ),
              const SizedBox(height: RvmSpacing.lg),
              TeamFadeButton(
                label: widget.create ? 'Add account' : 'Save',
                block: true,
                onPressed: () => Navigator.of(context).pop((
                  name: _name.text.trim(),
                  handle: _handle.text.trim(),
                  brand: _brand.text.trim(),
                  platform: _platform.text.trim(),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable input look (the kit's `.input`) used by the new-card fields
/// that open a picker.
class _InputBox extends StatelessWidget {
  const _InputBox({
    required this.text,
    required this.onTap,
    this.placeholder = false,
    this.icon,
  });

  final String text;
  final VoidCallback onTap;
  final bool placeholder;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RvmRadius.lg),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding:
            const EdgeInsets.symmetric(horizontal: RvmSpacing.md, vertical: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(RvmRadius.lg),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: p.textMuted),
              const SizedBox(width: RvmSpacing.sm),
            ],
            Expanded(
              child: TeamFitText(text,
                  style: RvmType.body.copyWith(
                      color: placeholder ? p.textMuted : p.text)),
            ),
            const SizedBox(width: RvmSpacing.sm),
            Icon(Icons.expand_more_rounded, color: p.textMuted, size: 18),
          ],
        ),
      ),
    );
  }
}
