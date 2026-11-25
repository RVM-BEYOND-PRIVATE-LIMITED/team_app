import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../hr/employee_picker.dart';
import '../stage2/stage2_shared.dart';
import '../tasks/tasks_screen.dart';

/// `/social` — Marketing's Needs attention or an editor's own cards (#54).
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit team.social_home):
/// the shell app bar "Social media" keeps the marketing "Create" menu, and
/// "Board", "Calendar" and "Refresh" become the kit's outline pills at the top
/// of the work area (they were app-bar icons). The sections keep the order and
/// real words they already had; each card is a kit card. No main action, so
/// no fade.
class SocialHomeScreen extends StatefulWidget {
  const SocialHomeScreen({super.key});
  @override
  State<SocialHomeScreen> createState() => _SocialHomeScreenState();
}

class _SocialHomeScreenState extends State<SocialHomeScreen> {
  Future<(SocialMe, SocialHome?)>? _future;
  String? _role;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<(SocialMe, SocialHome?)> _loadAll() async {
    final repo = stage2Repository();
    final me = await repo.socialMe();
    _role = me.role;
    SocialHome? home;
    if (me.role == 'marketing') home = await repo.socialHome();
    return (me, home);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Social media'),
        actions: [
          if (_role == 'marketing')
            PopupMenuButton<String>(
              tooltip: 'Create',
              icon: const Icon(Icons.add_circle_outline),
              onSelected: (value) async {
                final route = switch (value) {
                  'card' => '/social/new',
                  'shoot' => '/social/shoot/new',
                  _ => '/social/accounts',
                };
                await context.push(route);
                if (mounted) _load();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'card', child: Text('New card')),
                PopupMenuItem(value: 'shoot', child: Text('Book a shoot')),
                PopupMenuItem(
                    value: 'accounts', child: Text('Social accounts')),
              ],
            ),
        ],
      ),
      body: FutureBuilder<(SocialMe, SocialHome?)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading social…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final (me, home) = snapshot.data!;
          if (me.role == 'editor') {
            return _EditorHome(me: me, header: _controls(context));
          }
          if (home == null) return stage2Empty('No social access.');
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              ..._controls(context),
              Stage2Section(title: 'Needs attention', children: [
                if (home.stuck.isEmpty)
                  TeamCard(child: Text('Nothing is stuck.'))
                else
                  for (final card in home.stuck.take(8)) _CardTile(card: card),
              ]),
              if (home.kitty.isNotEmpty) ...[
                const SizedBox(height: RvmSpacing.lg),
                Stage2Section(title: 'Pending since long', children: [
                  for (final card in home.kitty.take(8)) _CardTile(card: card),
                ]),
              ],
              const SizedBox(height: RvmSpacing.lg),
              Stage2Section(title: 'Today', children: [
                for (final card in home.todayPosts) _CardTile(card: card),
                for (final shoot in home.todayShoots) ShootCard(shoot: shoot),
              ]),
            ],
          );
        },
      ),
    );
  }

  /// The kit's three outline pills (C01 Board, C02 Calendar, C03 Refresh),
  /// once app-bar icons.
  List<Widget> _controls(BuildContext context) => [
        TeamOutlineButton(
          label: 'Board',
          icon: Icons.view_kanban_outlined,
          block: true,
          onPressed: () => context.push('/social/board'),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamOutlineButton(
          label: 'Calendar',
          icon: Icons.calendar_month_outlined,
          block: true,
          onPressed: () => context.push('/social/calendar'),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamOutlineButton(
          label: 'Refresh',
          icon: Icons.refresh_rounded,
          block: true,
          onPressed: _load,
        ),
        const SizedBox(height: RvmSpacing.md),
      ];
}

class _EditorHome extends StatefulWidget {
  const _EditorHome({required this.me, this.header});
  final SocialMe me;
  final List<Widget>? header;
  @override
  State<_EditorHome> createState() => _EditorHomeState();
}

class _EditorHomeState extends State<_EditorHome> {
  Future<List<SocialCard>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().socialCards();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<List<SocialCard>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading your cards…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final cards = snapshot.data ?? const [];
          final todo = cards.where((c) => c.stage == 'todo').toList();
          final done = cards.where((c) => c.stage == 'done').toList();
          final next = cards
              .where((c) => c.stage == 'scheduled' || c.stage == 'live')
              .toList();
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              if (widget.header != null) ...widget.header!,
              for (final group in [
                ('Today', todo),
                ('Done', done),
                ('Next', next),
              ])
                Stage2Section(
                  title: group.$1,
                  children: [
                    if (group.$2.isEmpty)
                      TeamCard(child: Text('Nothing here.')),
                    for (final card in group.$2) _CardTile(card: card),
                  ],
                ),
            ],
          );
        },
      );
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.card});
  final SocialCard card;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final meta = '${card.stage}'
        '${card.editorName == null ? '' : ' · ${card.editorName}'}'
        '${card.accounts.isEmpty ? '' : ' · ${card.accounts.map((a) => a.name).join(', ')}'}';
    return TeamCard(
      onTap: () => context.push('/social/card/${card.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(card.title,
                    style: RvmType.body
                        .copyWith(fontWeight: FontWeight.w700, color: p.text)),
              ),
              if (card.stage == 'todo') ...[
                const SizedBox(width: RvmSpacing.sm),
                TeamTextButton(
                  label: 'Done',
                  size: TeamButtonSize.md,
                  onPressed: () async {
                    try {
                      await stage2Repository().markCardDone(card.id,
                          key: 'done-${DateTime.now().microsecondsSinceEpoch}');
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Marked Done.')));
                      }
                    } on Failure catch (failure) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(failure.message)));
                      }
                    }
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          Text(meta, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          if (card.postDate != null)
            Text('Post ${card.postDate}',
                style: RvmType.caption.copyWith(color: p.textMuted)),
        ],
      ),
    );
  }
}

/// `/social/board` — To do, Done, Scheduled, Live; one tap moves a card.
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit team.social_board):
/// the shell app bar "Board" and the same four stages in the order they
/// already had, each card a kit card with the same one-tap "Move to …" text
/// action when the viewer may move it. No main action, so no fade.
class SocialBoardScreen extends StatefulWidget {
  const SocialBoardScreen({super.key});
  @override
  State<SocialBoardScreen> createState() => _SocialBoardScreenState();
}

class _SocialBoardScreenState extends State<SocialBoardScreen> {
  Future<(List<SocialCard>, String)>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<(List<SocialCard>, String)> _loadAll() async {
    final repo = stage2Repository();
    final me = await repo.socialMe();
    var cards = await repo.socialCards();
    // Live cards drop off the boards after 7 days (7.6); they stay
    // searchable on the calendar and card screen.
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    cards = cards
        .where((c) =>
            c.stage != 'live' || c.liveAt == null || c.liveAt!.isAfter(cutoff))
        .toList();
    return (cards, me.role);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Board')),
      body: FutureBuilder<(List<SocialCard>, String)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading the board…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final (cards, role) = snapshot.data!;
          final canMove = role == 'marketing';
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              for (final stage in ['todo', 'done', 'scheduled', 'live'])
                Stage2Section(
                  title: stage[0].toUpperCase() + stage.substring(1),
                  children: [
                    for (final card in cards.where((c) => c.stage == stage))
                      _BoardCard(card: card, onMoved: _load, canMove: canMove),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard(
      {required this.card, required this.onMoved, required this.canMove});
  final SocialCard card;
  final VoidCallback onMoved;
  final bool canMove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final next = switch (card.stage) {
      'todo' => 'done',
      'done' => 'scheduled',
      _ => null,
    };
    return TeamCard(
      onTap: () =>
          context.push('/social/card/${card.id}').then((_) => onMoved()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(card.title,
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          if (next != null && canMove) ...[
            const SizedBox(height: RvmSpacing.s3),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TeamTextButton(
                label: 'Move to $next',
                onPressed: () async {
                  try {
                    await stage2Repository().moveCard(card.id, {'stage': next},
                        key: 'move-${DateTime.now().microsecondsSinceEpoch}');
                    onMoved();
                  } on Failure catch (failure) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(failure.message)));
                    }
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `/social/card/:id` — one card with its brief, history and marketing moves.
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit team.social_card):
/// the shell app bar "Card", the title and its real stage / kind line, the
/// editor, accounts, deadline and post in muted text, the marketing actions
/// as the kit's outline pills, then the Brief and History sections in their
/// cards. No main action, so no fade.
class SocialCardScreen extends StatefulWidget {
  const SocialCardScreen({super.key, required this.cardId});
  final String cardId;
  @override
  State<SocialCardScreen> createState() => _SocialCardScreenState();
}

class _SocialCardScreenState extends State<SocialCardScreen> {
  Future<(SocialCard, List<SocialCardEvent>, String)>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<(SocialCard, List<SocialCardEvent>, String)> _loadAll() async {
    final repo = stage2Repository();
    final card = await repo.socialCard(widget.cardId);
    final events = await repo.cardEvents(widget.cardId);
    final me = await repo.socialMe();
    return (card, events, me.role);
  }

  Future<void> _setPostDate(SocialCard card) async {
    final today = DateTime.now();
    final initial = DateTime.tryParse(card.postDate ?? '') ?? today;
    final day = await showRvmDatePicker(
        context: context,
        initialDate: initial.isBefore(today) ? today : initial,
        firstDate: today,
        lastDate: today.add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    await _save({'post_date': _iso(day)}, 'post');
  }

  Future<void> _assignEditor() async {
    final person = await pickEmployee(context, title: 'Choose the editor');
    if (person == null || !mounted) return;
    await _save({'editor_id': person.id}, 'editor');
  }

  Future<void> _markShot(SocialCard card) async {
    final shootId = card.shootId;
    if (shootId == null) return;
    try {
      await stage2Repository().markShot(shootId,
          key: 'shot-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  Future<void> _save(Map<String, dynamic> patch, String prefix) async {
    try {
      await stage2Repository().moveCard(widget.cardId, patch,
          key: '$prefix-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Card')),
      body: FutureBuilder<(SocialCard, List<SocialCardEvent>, String)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading the card…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final (card, events, role) = snapshot.data!;
          final marketing = role == 'marketing';
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(card.title, style: RvmType.h2.copyWith(color: p.text)),
                    const SizedBox(height: RvmSpacing.xs),
                    Text('${card.stage} · ${card.kind}',
                        style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    if (card.editorName != null)
                      Text('Editor: ${card.editorName}',
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    if (card.accounts.isNotEmpty)
                      Text(
                          'Accounts: ${card.accounts.map((a) => a.name).join(', ')}',
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    if (card.deadline != null)
                      Text('Deadline: ${card.deadline}',
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                    if (card.postDate != null)
                      Text('Post: ${card.postDate}',
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                  ],
                ),
              ),
              if (marketing) ...[
                const SizedBox(height: RvmSpacing.s3),
                Wrap(
                  spacing: RvmSpacing.sm,
                  runSpacing: RvmSpacing.sm,
                  children: [
                    TeamOutlineButton(
                        size: TeamButtonSize.md,
                        onPressed: () => _assignEditor(),
                        icon: Icons.person_outline,
                        label: 'Assign editor'),
                    TeamOutlineButton(
                        size: TeamButtonSize.md,
                        onPressed: () => _setPostDate(card),
                        icon: Icons.event_outlined,
                        label: 'Set post date'),
                    if (card.kind == 'shoot' && card.shootId != null)
                      TeamOutlineButton(
                          size: TeamButtonSize.md,
                          onPressed: () => _markShot(card),
                          icon: Icons.movie_creation_outlined,
                          label: 'Mark shot'),
                  ],
                ),
              ],
              const SizedBox(height: RvmSpacing.md),
              const TeamSectionHeader(title: 'Brief'),
              const SizedBox(height: RvmSpacing.sm),
              TeamCard(
                child: Text(
                  card.brief.isEmpty
                      ? 'No brief.'
                      : card.brief.entries
                          .map((e) => '${e.key}: ${e.value}')
                          .join('\n'),
                  style: RvmType.body.copyWith(color: p.text),
                ),
              ),
              const SizedBox(height: RvmSpacing.md),
              const TeamSectionHeader(title: 'History'),
              const SizedBox(height: RvmSpacing.sm),
              TeamCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (events.isEmpty)
                      Text('No history yet.',
                          style: RvmType.bodySm.copyWith(color: p.textMuted))
                    else
                      for (final event in events)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                              '${event.label}'
                              '${event.actor.isEmpty ? '' : ' · ${event.actor}'}'
                              '${event.at == null ? '' : ' · ${event.at!.toLocal()}'}',
                              style:
                                  RvmType.bodySm.copyWith(color: p.textMuted)),
                        ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// `/social/calendar` — cards and shoots for the next 30 days (#54 item 11).
///
/// rvm-ds@1 template pass (team_app #156, plan step 30; kit
/// team.social_calendar): the shell app bar "Calendar", the account filter as
/// the kit's "Account" dropdown (C01; it grouped the same accounts by brand as
/// chips before), the editor row as a kit list row, then the Posts and Shoots
/// sections in their order. Same filters, same remembered account. No main
/// action, so no fade.
class SocialCalendarScreen extends StatefulWidget {
  const SocialCalendarScreen({super.key});
  @override
  State<SocialCalendarScreen> createState() => _SocialCalendarScreenState();
}

class _SocialCalendarScreenState extends State<SocialCalendarScreen> {
  Future<(List<SocialCard>, List<SocialShoot>, List<SocialAccount>)>? _future;
  String? _account;
  String? _editorId;
  String? _editorName;
  static const _lastAccountKey = 'social_last_account';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final keep = prefs.getString(_lastAccountKey);
    if (!mounted) return;
    if (keep != null && keep.isNotEmpty) _account = keep;
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<(List<SocialCard>, List<SocialShoot>, List<SocialAccount>)>
      _loadAll() async {
    final repo = stage2Repository();
    final cards = await repo.socialCards(account: _account, editor: _editorId);
    final shoots = await repo.shoots();
    final accounts = await repo.socialAccounts();
    return (cards, shoots, accounts);
  }

  Future<void> _pickEditor() async {
    final person = await pickEmployee(context, title: 'Show one editor');
    if (person == null || !mounted) return;
    setState(() {
      _editorId = person.id;
      _editorName = person.fullName;
    });
    _load();
  }

  Future<void> _rememberAccount(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null || id.isEmpty) {
      await prefs.remove(_lastAccountKey);
    } else {
      await prefs.setString(_lastAccountKey, id);
    }
  }

  Future<void> _selectAccount(String? id) async {
    final next = (id == null || id.isEmpty) ? null : id;
    setState(() => _account = next);
    await _rememberAccount(next);
    _load();
  }

  void _clearEditor() {
    setState(() {
      _editorId = null;
      _editorName = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      body: FutureBuilder<
          (List<SocialCard>, List<SocialShoot>, List<SocialAccount>)>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const AppLoading(label: 'Loading the calendar…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final (cards, shoots, accounts) = snapshot.data!;
          final selected =
              _account != null && accounts.any((a) => a.id == _account)
                  ? _account!
                  : '';
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamField(
                label: 'Account',
                child: DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  icon: TeamField.dropdownIcon,
                  decoration: TeamField.dropdownDecoration,
                  style: RvmType.body.copyWith(color: p.text),
                  iconEnabledColor: p.textMuted,
                  borderRadius: BorderRadius.circular(RvmRadius.md),
                  items: [
                    const DropdownMenuItem(
                        value: '', child: Text('All accounts')),
                    for (final a in accounts)
                      DropdownMenuItem(
                          value: a.id,
                          child: Text('${a.brand} · ${a.name}',
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: _selectAccount,
                ),
              ),
              const SizedBox(height: RvmSpacing.md),
              TeamListCard(rows: [
                TeamListRow(
                  title: 'Editor',
                  subtitle: _editorName ?? 'All editors',
                  icon: Icons.person_outline,
                  trailing: _editorId == null
                      ? null
                      : IconButton(
                          tooltip: 'Clear editor',
                          onPressed: _clearEditor,
                          icon: const Icon(Icons.close)),
                  onTap: _pickEditor,
                ),
              ]),
              const SizedBox(height: RvmSpacing.md),
              Stage2Section(title: 'Posts', children: [
                for (final c in cards) _CardTile(card: c),
              ]),
              const SizedBox(height: RvmSpacing.md),
              Stage2Section(title: 'Shoots', children: [
                for (final s in shoots) ShootCard(shoot: s),
              ]),
            ],
          );
        },
      ),
    );
  }
}
