import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import '../tasks/tasks_screen.dart';
import 'social_shared.dart';

/// `/social` — Social media home (Pack 02).
///
/// Marketing: the dark stat block (Stuck / In the kitty / Posting today) with
/// the orange **New card** fade inside it, Needs attention, Today and the
/// Kitty / Shoots / Accounts quick links. An editor: My cards, with Overdue /
/// Today / Next, a Brief and Mark done. The role comes from `/social/me`; no
/// role list is hard-coded here. Mark done offers its five-second Undo.
class SocialHomeScreen extends StatefulWidget {
  const SocialHomeScreen({super.key});
  @override
  State<SocialHomeScreen> createState() => _SocialHomeScreenState();
}

class _SocialHomeScreenState extends State<SocialHomeScreen> {
  Future<
      ({
        SocialMe me,
        SocialHome? home,
        List<SocialAccount> accounts,
        List<SocialShoot> weekShoots,
      })>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<
      ({
        SocialMe me,
        SocialHome? home,
        List<SocialAccount> accounts,
        List<SocialShoot> weekShoots,
      })> _loadAll() async {
    final repo = stage2Repository();
    final me = await repo.socialMe();
    // /social/home refuses with 403 MODULE_DENIED for anyone who is not on
    // the social team (a CEO, a super admin, an editor-tagged outsider), so
    // it is only asked for a role that the home screen can draw. A non-member
    // gets the "not open to you" state below, not a refused request.
    SocialHome? home;
    if (me.role == 'marketing' || me.role == 'editor') {
      home = await repo.socialHome();
    }
    List<SocialAccount> accounts = const [];
    List<SocialShoot> weekShoots = const [];
    if (me.role == 'marketing') {
      // The home only carries today's shoots; the quick link reads the real
      // week count. Both calls are best effort: a failure leaves the section
      // without that count rather than failing the whole home.
      try {
        accounts = await repo.socialAccounts();
      } on Failure {
        accounts = const [];
      }
      try {
        final today = DateTime.now();
        final monday = today.subtract(Duration(days: today.weekday - 1));
        final sunday = monday.add(const Duration(days: 6));
        weekShoots = await repo.shoots(
            from: socialIsoDay(monday), to: socialIsoDay(sunday));
      } on Failure {
        weekShoots = const [];
      }
    }
    return (
      me: me,
      home: home,
      accounts: accounts,
      weekShoots: weekShoots,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
        ({
          SocialMe me,
          SocialHome? home,
          List<SocialAccount> accounts,
          List<SocialShoot> weekShoots,
        })>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const TeamScaffold(
              title: 'Social media',
              body: AppLoading(label: 'Loading social…'));
        }
        if (snapshot.hasError) {
          // The server's 403 MODULE_DENIED is an answer, not a crash: the
          // social module is not open to this sign-in. Show the same notice
          // as a non-member instead of the raw failure.
          if (snapshot.error is ForbiddenFailure) {
            return const TeamScaffold(
                title: 'Social media',
                body: AppEmpty(
                    message: 'The social media team is not open to you.'));
          }
          return TeamScaffold(
            title: 'Social media',
            body: stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load),
          );
        }
        final data = snapshot.data!;
        if (data.me.role == 'editor' && data.home != null) {
          return _EditorHome(home: data.home!, onRefresh: _load);
        }
        if (data.me.role != 'marketing' || data.home == null) {
          return const TeamScaffold(
              title: 'Social media',
              body: AppEmpty(message: 'The social media team is not open to you.'));
        }
        return _MarketingHome(
          home: data.home!,
          accounts: data.accounts,
          weekShoots: data.weekShoots,
          onRefresh: _load,
        );
      },
    );
  }
}

class _MarketingHome extends StatelessWidget {
  const _MarketingHome({
    required this.home,
    required this.accounts,
    required this.weekShoots,
    required this.onRefresh,
  });
  final SocialHome home;
  final List<SocialAccount> accounts;
  final List<SocialShoot> weekShoots;
  final VoidCallback onRefresh;

  Future<void> _open(BuildContext context, String route) async {
    await context.push(route);
    onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final stuck = [...home.stuck]..sort((a, b) {
        final da = socialStuckInfo(a).days;
        final db = socialStuckInfo(b).days;
        return db.compareTo(da);
      });
    final oldest = stuck.take(3).toList();
    final activeAccounts = accounts.where((a) => a.active).toList();
    final accountTotal = activeAccounts.isEmpty ? accounts.length : activeAccounts.length;
    return TeamScaffold(
      title: 'Social media',
      actions: [
        TeamHeaderAction(
            icon: Icons.view_kanban_outlined,
            tooltip: 'Board',
            onPressed: () => _open(context, '/social/board')),
        TeamHeaderAction(
            icon: Icons.calendar_month_outlined,
            tooltip: 'Calendar',
            onPressed: () => _open(context, '/social/calendar')),
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: onRefresh),
      ],
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          TeamSummaryBlock(
            children: [
              TeamStatRow(stats: [
                TeamStat(
                  value: '${home.stuck.length}',
                  label: 'Stuck',
                  danger: home.stuck.isNotEmpty,
                  onTap: () => _open(context, '/social/stuck'),
                ),
                TeamStat(
                  value: '${home.kitty.length}',
                  label: 'In the kitty',
                  onTap: () => _open(context, '/social/kitty'),
                ),
                TeamStat(
                  value: '${home.todayPosts.length}',
                  label: 'Posting today',
                  onTap: () => _open(context, '/social/calendar'),
                ),
              ]),
              TeamFadeButton(
                label: 'New card',
                icon: Icons.add_rounded,
                block: true,
                onPressed: () => _open(context, '/social/new'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TeamSectionHeader(
                    title: 'Needs attention', caption: 'Oldest first'),
                const SizedBox(height: RvmSpacing.sm),
                if (stuck.isEmpty)
                  TeamCard(
                      child: Text('Nothing is stuck.',
                          style: RvmType.body.copyWith(color: p.textMuted)))
                else
                  TeamListCard(rows: [
                    for (final card in oldest)
                      TeamListRow(
                        title: card.title,
                        subtitle: socialStuckInfo(card).reason,
                        trailing: SocialDayPill(
                            days: socialStuckInfo(card).days, red: true),
                        onTap: () =>
                            _open(context, '/social/card/${card.id}'),
                      ),
                    TeamListRow(
                      title: 'See all pending',
                      subtitle: '${home.stuck.length} cards past their limit',
                      onTap: () => _open(context, '/social/stuck'),
                    ),
                  ]),
                const SizedBox(height: RvmSpacing.lg),
                TeamSectionHeader(
                    title: 'Today',
                    caption: socialDayLabel(DateTime.now().toIso8601String())),
                const SizedBox(height: RvmSpacing.sm),
                _TodayCard(
                  home: home,
                  onOpenCard: (id) =>
                      _open(context, '/social/card/$id'),
                  onOpenShoot: (shoot) {
                    if (shoot.cardId.isNotEmpty) {
                      _open(context, '/social/card/${shoot.cardId}');
                    }
                  },
                ),
                const SizedBox(height: RvmSpacing.lg),
                TeamListCard(rows: [
                  TeamListRow(
                    icon: Icons.inventory_2_outlined,
                    title: 'The kitty',
                    subtitle:
                        '${home.kitty.length} finished videos not posted yet',
                    onTap: () => _open(context, '/social/kitty'),
                  ),
                  TeamListRow(
                    icon: Icons.videocam_outlined,
                    title: 'Shoots',
                    subtitle: weekShoots.isEmpty
                        ? 'Nothing booked this week · book a new one'
                        : '${weekShoots.length} booked this week · book a new one',
                    onTap: () => _open(context, '/social/shoots'),
                  ),
                  TeamListRow(
                    icon: Icons.public,
                    title: 'Accounts',
                    subtitle: '$accountTotal pages and channels',
                    onTap: () => _open(context, '/social/accounts'),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.home,
    required this.onOpenCard,
    required this.onOpenShoot,
  });
  final SocialHome home;
  final ValueChanged<String> onOpenCard;
  final ValueChanged<SocialShoot> onOpenShoot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = <({String sort, Widget row})>[];
    for (final card in home.todayPosts) {
      final time = socialPostTime(card.postDate);
      items.add((
        sort: '${card.postDate ?? ''} $time',
        row: TeamListRow(
          leading: time.isEmpty
              ? null
              : SizedBox(
                  width: 48,
                  child: Text(time,
                      style: RvmType.mono
                          .copyWith(color: p.textMuted, fontSize: 11))),
          title: card.title,
          subtitle:
              'Post · ${socialAccountNames(card).isEmpty ? 'No account' : socialAccountNames(card)}',
          onTap: () => onOpenCard(card.id),
        ),
      ));
    }
    for (final shoot in home.todayShoots) {
      final people = shoot.people.map((person) => person.name).join(', ');
      items.add((
        sort: '${shoot.day} ${shoot.startTime}',
        row: TeamListRow(
          leading: SizedBox(
              width: 48,
              child: Text(socialTimeLabel(shoot.startTime),
                  style:
                      RvmType.mono.copyWith(color: p.textMuted, fontSize: 11))),
          title: shoot.title ?? 'Shoot',
          subtitle: [
            'Shoot',
            if (shoot.place.isNotEmpty) shoot.place,
            if (people.isNotEmpty) people,
          ].join(' · '),
          onTap: () => onOpenShoot(shoot),
        ),
      ));
    }
    if (items.isEmpty) {
      return TeamCard(
          child: Text('No posts or shoots today.',
              style: RvmType.body.copyWith(color: p.textMuted)));
    }
    items.sort((a, b) => a.sort.compareTo(b.sort));
    return TeamListCard(rows: [for (final item in items) item.row]);
  }
}

class _EditorHome extends StatelessWidget {
  const _EditorHome({required this.home, required this.onRefresh});
  final SocialHome home;
  final VoidCallback onRefresh;

  Future<void> _done(BuildContext context, SocialCard card) async {
    try {
      await stage2Repository().markCardDone(card.id,
          key: 'done-${DateTime.now().microsecondsSinceEpoch}');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(seconds: 5),
          content: const Text('Marked Done.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await stage2Repository().undoCardDone(card.id,
                    key: 'undo-${DateTime.now().microsecondsSinceEpoch}');
                onRefresh();
              } on Failure catch (failure) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(failure.message)));
                }
              }
            },
          ),
        ));
        onRefresh();
      }
    } on Failure catch (failure) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _open(BuildContext context, SocialCard card) async {
    await context.push('/social/card/${card.id}');
    onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'My cards',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: onRefresh),
      ],
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          TeamSummaryBlock(
            children: [
              TeamStatRow(stats: [
                TeamStat(
                    value: '${home.overdue.length}',
                    label: 'Overdue',
                    danger: home.overdue.isNotEmpty),
                TeamStat(value: '${home.today.length}', label: 'Today'),
                TeamStat(value: '${home.next.length}', label: 'Next'),
              ]),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (title, cards, overdue) in [
                  ('Overdue', home.overdue, true),
                  ('Today', home.today, false),
                ]) ...[
                  TeamSectionHeader(title: title),
                  const SizedBox(height: RvmSpacing.sm),
                  if (cards.isEmpty)
                    TeamCard(
                        child: Text('Nothing here.',
                            style:
                                RvmType.body.copyWith(color: p.textMuted)))
                  else
                    for (final card in cards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                        child: _EditorCard(
                          card: card,
                          overdue: overdue,
                          onBrief: () => _open(context, card),
                          onDone: () => _done(context, card),
                        ),
                      ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                TeamSectionHeader(
                    title: 'Next',
                    count: '${home.next.length} card'
                        '${home.next.length == 1 ? '' : 's'}'),
                const SizedBox(height: RvmSpacing.sm),
                if (home.next.isEmpty)
                  TeamCard(
                      child: Text('No cards are allotted to you right now.',
                          style: RvmType.body.copyWith(color: p.textMuted)))
                else
                  TeamListCard(rows: [
                    for (final card in home.next)
                      TeamListRow(
                        title: card.title,
                        subtitle: [
                          card.deadline == null
                              ? 'No deadline'
                              : 'Due ${socialDayLabel(card.deadline)}',
                          if (socialAccountNames(card).isNotEmpty)
                            socialAccountNames(card),
                        ].join(' · '),
                        onTap: () => _open(context, card),
                      ),
                  ]),
                const SizedBox(height: RvmSpacing.lg),
                Text(
                  'Mark done only after the video is approved on WhatsApp. '
                  'You see only your own cards.',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorCard extends StatelessWidget {
  const _EditorCard({
    required this.card,
    required this.overdue,
    required this.onBrief,
    required this.onDone,
  });
  final SocialCard card;
  final bool overdue;
  final VoidCallback onBrief;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hook = (card.brief['hook']?.toString() ?? '').trim();
    final notes = (card.brief['notes']?.toString() ?? '').trim();
    final excerpt = hook.isNotEmpty ? '"$hook"' : notes;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            children: [
              for (final account in card.accounts)
                TeamPill(label: account.name, dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(card.title,
              style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: 2),
          Text(
            overdue
                ? 'Was due ${socialDayLabel(card.deadline)}'
                : 'Due today',
            style: RvmType.bodySm.copyWith(
                color: overdue ? p.danger : p.textMuted,
                fontWeight: FontWeight.w700),
          ),
          if (excerpt.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.xs),
            Text(excerpt,
                style: RvmType.bodySm.copyWith(color: p.text)),
          ],
          const SizedBox(height: RvmSpacing.s3),
          Row(
            children: [
              Expanded(
                child: TeamOutlineButton(
                  label: 'Brief',
                  size: TeamButtonSize.md,
                  onPressed: onBrief,
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamFadeButton(
                  label: 'Mark done',
                  size: TeamButtonSize.md,
                  onPressed: onDone,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `/social/stuck` — Pending since long (Pack 02).
class SocialStuckScreen extends StatefulWidget {
  const SocialStuckScreen({super.key});
  @override
  State<SocialStuckScreen> createState() => _SocialStuckScreenState();
}

class _SocialStuckScreenState extends State<SocialStuckScreen> {
  Future<List<SocialCard>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().socialStuck();
      });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Pending since long',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
      ],
      body: FutureBuilder<List<SocialCard>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading pending cards…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final cards = [...(snapshot.data ?? const <SocialCard>[])]
            ..sort((a, b) =>
                socialStuckInfo(b).days.compareTo(socialStuckInfo(a).days));
          if (cards.isEmpty) {
            return const AppEmpty(
                message: 'Every card is inside its time limit.',
                icon: Icons.done_all_rounded);
          }
          final oldest = cards
              .map((c) => socialStuckInfo(c).days)
              .fold<int>(0, (a, b) => a > b ? a : b);
          final editors = {
            for (final card in cards)
              if (card.editorId != null) card.editorId!,
          }.length;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              TeamSummaryBlock(
                children: [
                  TeamStatRow(stats: [
                    TeamStat(value: '${cards.length}', label: 'Past the limit'),
                    TeamStat(
                        value: '$editors',
                        label: 'Editors'),
                    TeamStat(
                        value: '${oldest}d', label: 'Oldest wait'),
                  ]),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(RvmSpacing.s5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Limits: 48 hours in To do or past its deadline; '
                      '2 days in Done with no post date.',
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                    const SizedBox(height: RvmSpacing.md),
                    const TeamSectionHeader(
                        title: 'Oldest first'),
                    const SizedBox(height: RvmSpacing.sm),
                    TeamListCard(rows: [
                      for (final card in cards)
                        TeamListRow(
                          title: card.title,
                          subtitle: socialStuckInfo(card).reason,
                          trailing: SocialDayPill(
                              days: socialStuckInfo(card).days, red: true),
                          onTap: () => context
                              .push('/social/card/${card.id}')
                              .then((_) => _load()),
                        ),
                    ]),
                    const SizedBox(height: RvmSpacing.md),
                    Text(
                      'The editor is nudged first, then marketing. A post date '
                      'that moves or passes is never listed here.',
                      style: RvmType.caption.copyWith(color: p.textMuted),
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

/// `/social/shoots` — the shoot list with Book a shoot on top (Pack 02).
class SocialShootsScreen extends StatefulWidget {
  const SocialShootsScreen({super.key});
  @override
  State<SocialShootsScreen> createState() => _SocialShootsScreenState();
}

class _SocialShootsScreenState extends State<SocialShootsScreen> {
  Future<List<SocialShoot>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = stage2Repository().shoots();
      });

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'Shoots',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
      ],
      body: FutureBuilder<List<SocialShoot>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading shoots…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final shoots = [...(snapshot.data ?? const <SocialShoot>[])]
            ..sort((a, b) => '${a.day} ${a.startTime}'
                .compareTo('${b.day} ${b.startTime}'));
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamFadeButton(
                label: 'Book a shoot',
                icon: Icons.videocam_outlined,
                block: true,
                onPressed: () async {
                  await context.push('/social/shoot/new');
                  _load();
                },
              ),
              const SizedBox(height: RvmSpacing.md),
              if (shoots.isEmpty)
                const AppEmpty(message: 'Nothing booked this week.',
                    icon: Icons.videocam_outlined)
              else
                for (final shoot in shoots)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                    child: ShootCard(
                      shoot: shoot,
                      onTap: shoot.cardId.isEmpty
                          ? null
                          : () => context
                              .push('/social/card/${shoot.cardId}')
                              .then((_) => _load()),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// `/social/board` — To do / Done / Scheduled / Live (Pack 02).
class SocialBoardScreen extends StatefulWidget {
  const SocialBoardScreen({super.key});
  @override
  State<SocialBoardScreen> createState() => _SocialBoardScreenState();
}

class _SocialBoardScreenState extends State<SocialBoardScreen> {
  Future<({String role, List<SocialCard> cards, List<SocialAccount> accounts})>?
      _future;
  String _stage = 'todo';
  String? _editorId;
  String? _accountId;
  String? _kind;
  bool _searchOpen = false;
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<SocialCard>? _searchResults;
  bool _searchBusy = false;

  static const _stages = ['todo', 'done', 'scheduled', 'live'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<({String role, List<SocialCard> cards, List<SocialAccount> accounts})>
      _loadAll() async {
    final repo = stage2Repository();
    final me = await repo.socialMe();
    if (me.role != 'marketing') {
      return (
        role: me.role,
        cards: const <SocialCard>[],
        accounts: const <SocialAccount>[],
      );
    }
    final cards = await repo.socialCards();
    final accounts = await repo.socialAccounts();
    return (role: me.role, cards: cards, accounts: accounts);
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = null;
        _searchBusy = false;
      });
      return;
    }
    setState(() => _searchBusy = true);
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      try {
        final results = await stage2Repository().socialSearch(query);
        if (!mounted || _searchController.text.trim() != query) return;
        setState(() {
          _searchResults = results;
          _searchBusy = false;
        });
      } on Failure {
        if (mounted) setState(() => _searchBusy = false);
      }
    });
  }

  Future<void> _move(SocialCard card) async {
    if (card.stage == 'todo') {
      await _patch(card.id, {'stage': 'done'}, 'move');
    } else if (card.stage == 'done') {
      await _setPostDate(card);
    }
  }

  Future<void> _setPostDate(SocialCard card) async {
    final today = DateTime.now();
    final initial = socialParse(card.postDate) ?? today;
    final day = await showRvmDatePicker(
        context: context,
        initialDate: initial.isBefore(today) ? today : initial,
        firstDate: today,
        lastDate: today.add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    await _patch(card.id, {'post_date': socialIsoDay(day)}, 'post');
  }

  Future<void> _patch(
      String id, Map<String, dynamic> patch, String prefix) async {
    try {
      await stage2Repository().moveCard(id, patch,
          key: '$prefix-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _openFilters(List<SocialAccount> accounts) async {
    var account = _accountId;
    var kind = _kind;
    final result = await showTeamSheet<({String? account, String? kind})>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.8),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(RvmSpacing.md),
              children: [
                TeamSheetHeader(
                  title: 'Filter',
                  icon: Icons.filter_list_rounded,
                  onClose: () => Navigator.of(sheet).pop(),
                ),
                const SizedBox(height: RvmSpacing.sm),
                const TeamSectionHeader(title: 'Account'),
                TeamListRow(
                  title: 'All accounts',
                  trailing: account == null
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => setSheet(() => account = null),
                ),
                for (final a in accounts.where((a) => a.active))
                  TeamListRow(
                    title: a.name,
                    subtitle: a.brand,
                    trailing: account == a.id
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => setSheet(() => account = a.id),
                  ),
                const SizedBox(height: RvmSpacing.sm),
                const TeamSectionHeader(title: 'Kind'),
                for (final (label, value) in [
                  ('All kinds', null),
                  ('Single video', 'single'),
                  ('Shoot', 'shoot'),
                  ('Cut', 'cut'),
                ])
                  TeamListRow(
                    title: label,
                    trailing: kind == value
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => setSheet(() => kind = value),
                  ),
                const SizedBox(height: RvmSpacing.md),
                TeamDarkButton(
                  label: 'Done',
                  block: true,
                  onPressed: () => Navigator.of(sheet)
                      .pop((account: account, kind: kind)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _accountId = result.account;
      _kind = result.kind;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Board',
      actions: [
        TeamHeaderAction(
            icon: Icons.search_rounded,
            tooltip: 'Search',
            onPressed: () => setState(() {
                  _searchOpen = !_searchOpen;
                  if (!_searchOpen) {
                    _searchController.clear();
                    _searchResults = null;
                  }
                })),
        TeamHeaderAction(
            icon: Icons.filter_list_rounded,
            tooltip: 'Filter',
            onPressed: () async {
              final data = await _future;
              if (data == null || !mounted) return;
              await _openFilters(data.accounts);
            }),
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
      ],
      body: FutureBuilder<
          ({String role, List<SocialCard> cards, List<SocialAccount> accounts})>(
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
          final data = snapshot.data!;
          if (data.role != 'marketing') {
            return const AppEmpty(
                message: 'The board is for marketing.',
                icon: Icons.view_kanban_outlined);
          }
          final editors = <String, String>{
            for (final card in data.cards)
              if (card.editorId != null)
                card.editorId!: card.editorName ?? 'Editor',
          };
          final byEditor = _editorId == null
              ? data.cards
              : data.cards.where((c) => c.editorId == _editorId).toList();
          final base = byEditor.where((card) {
            if (_accountId != null &&
                !card.accounts.any((a) => a.id == _accountId)) {
              return false;
            }
            if (_kind != null) {
              final kind = card.kind == 'post' ? 'single' : card.kind;
              if (kind != _kind) return false;
            }
            return true;
          }).toList();
          final counts = {
            for (final stage in _stages)
              stage: base.where((c) => c.stage == stage).length,
          };
          final shown = base.where((c) => c.stage == _stage).toList();
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              if (_searchOpen) ...[
                TeamField(
                  label: 'Search cards',
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: _onQueryChanged,
                    decoration: InputDecoration(
                      hintText: 'Title or editor',
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                _onQueryChanged('');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: RvmSpacing.sm),
              ],
              if (!(_searchOpen && _searchController.text.trim().isNotEmpty)) ...[
                TeamSegmentedTabs(
                  labels: const ['To do', 'Done', 'Scheduled', 'Live'],
                  counts: [
                    '${counts['todo']}',
                    '${counts['done']}',
                    '${counts['scheduled']}',
                    '${counts['live']}',
                  ],
                  selectedIndex: _stages.indexOf(_stage),
                  onChanged: (i) => setState(() => _stage = _stages[i]),
                ),
                const SizedBox(height: RvmSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: RvmSpacing.xs),
                        child: SocialChip(
                          label: 'All editors',
                          selected: _editorId == null,
                          onTap: () => setState(() => _editorId = null),
                        ),
                      ),
                      for (final entry in editors.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: RvmSpacing.xs),
                          child: SocialChip(
                            label: entry.value,
                            selected: _editorId == entry.key,
                            onTap: () =>
                                setState(() => _editorId = entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: RvmSpacing.sm),
                Text(
                  switch (_stage) {
                    'done' =>
                      'Finished and approved. Set a post date to move a card to Scheduled.',
                    'scheduled' =>
                      'The system marks a card live when the post is found. A post date can move or pass; it is never flagged.',
                    'live' =>
                      'Marked live by the system when the post is found on the account. Cards leave this list 7 days after going live; search still finds them.',
                    _ =>
                      'Swipe a card right to move it to the next stage. Tap it for details.',
                  },
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
                const SizedBox(height: RvmSpacing.md),
                if (shown.isEmpty)
                  TeamCard(
                      child: Text('No cards in ${socialStageLabel(_stage)}.',
                          style:
                              RvmType.body.copyWith(color: p.textMuted)))
                else
                  for (final card in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                      child: _BoardCard(
                        card: card,
                        onOpen: () async {
                          await context.push('/social/card/${card.id}');
                          _load();
                        },
                        onSetDate: () => _setPostDate(card),
                        onSwipe: () => _move(card),
                      ),
                    ),
                const SizedBox(height: RvmSpacing.md),
                TeamFadeButton(
                    label: 'New card',
                    icon: Icons.add_rounded,
                    block: true,
                    onPressed: () async {
                      await context.push('/social/new');
                      _load();
                    }),
              ] else ...[
                if (_searchBusy)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: RvmSpacing.md),
                      child: AppLoading(label: 'Searching…'))
                else ...[
                  Text(
                    '${_searchResults?.length ?? 0} cards found, all stages, '
                    'including cards that left the board.',
                    style: RvmType.caption.copyWith(color: p.textMuted),
                  ),
                  const SizedBox(height: RvmSpacing.sm),
                  if ((_searchResults ?? const []).isEmpty)
                    TeamCard(
                        child: Text('No cards found.',
                            style:
                                RvmType.body.copyWith(color: p.textMuted)))
                  else
                    TeamListCard(rows: [
                      for (final card in _searchResults!)
                        TeamListRow(
                          title: card.title,
                          subtitle:
                              '${socialStageLabel(card.stage)} · ${socialBoardLine(card)}',
                          onTap: () async {
                            await context.push('/social/card/${card.id}');
                            _load();
                          },
                        ),
                    ]),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({
    required this.card,
    required this.onOpen,
    required this.onSetDate,
    required this.onSwipe,
  });
  final SocialCard card;
  final VoidCallback onOpen;
  final VoidCallback onSetDate;
  final VoidCallback onSwipe;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final info = socialStuckInfo(card);
    final stuck = card.stage == 'todo' || card.stage == 'done';
    final shoot = card.kind == 'shoot' ? card.shoot : null;
    final body = TeamCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (card.kind == 'shoot')
                const TeamPill(label: 'Shoot', dense: true),
              for (final account in card.accounts)
                TeamPill(label: account.name, dense: true),
              if (shoot != null && shoot.cuts > 0)
                TeamPill(
                    label: '${shoot.liveCuts} of ${shoot.cuts} live',
                    tone: TeamPillTone.success,
                    dense: true),
              if (stuck)
                TeamPill(
                    label: socialDaysLabel(info.days),
                    tone: info.days >= 2
                        ? TeamPillTone.danger
                        : TeamPillTone.neutral,
                    dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(card.title, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: 2),
          Text(socialBoardLine(card),
              style: RvmType.mono
                  .copyWith(color: p.textMuted, fontSize: 12)),
          if (shoot != null && shoot.cuts > 0) ...[
            const SizedBox(height: RvmSpacing.sm),
            TeamProgressBar(value: shoot.liveCuts / shoot.cuts),
          ],
          if (card.stage == 'done') ...[
            const SizedBox(height: RvmSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TeamDarkButton(
                  label: 'Set post date',
                  icon: Icons.event_outlined,
                  size: TeamButtonSize.md,
                  onPressed: onSetDate),
            ),
          ],
        ],
      ),
    );
    if (card.stage != 'todo' && card.stage != 'done') return body;
    return Dismissible(
      key: ValueKey('board-${card.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        onSwipe();
        return false;
      },
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: RvmSpacing.md),
        decoration: BoxDecoration(
          color: p.primaryTint,
          borderRadius: BorderRadius.circular(RvmRadius.card),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_forward_rounded, color: p.text),
            const SizedBox(width: RvmSpacing.xs),
            Text(card.stage == 'todo' ? 'Done' : 'Set post date',
                style: RvmType.label.copyWith(color: p.text)),
          ],
        ),
      ),
      child: body,
    );
  }
}

/// `/social/card/:id` — one card (Pack 02). Mark live by hand is drawn when
/// the server says `can.mark_live`; Maybe match / More (duplicate/delete) are
/// confirmed omitted from the Team app by the backend.
class SocialCardScreen extends StatefulWidget {
  const SocialCardScreen({super.key, required this.cardId});
  final String cardId;
  @override
  State<SocialCardScreen> createState() => _SocialCardScreenState();
}

class _SocialCardScreenState extends State<SocialCardScreen> {
  Future<
      ({
        SocialCard card,
        List<SocialCardEvent> events,
        String role,
        bool canMarkLive,
        SocialCard? parent,
      })>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<
      ({
        SocialCard card,
        List<SocialCardEvent> events,
        String role,
        bool canMarkLive,
        SocialCard? parent,
      })> _loadAll() async {
    final repo = stage2Repository();
    final card = await repo.socialCard(widget.cardId);
    final events = await repo.cardEvents(widget.cardId);
    final me = await repo.socialMe();
    SocialCard? parent;
    if (card.kind == 'cut' && card.parentShootId != null) {
      try {
        parent = await repo.socialCard(card.parentShootId!);
      } catch (_) {
        parent = null;
      }
    }
    return (
      card: card,
      events: events,
      role: me.role,
      canMarkLive: me.canMarkLive,
      parent: parent,
    );
  }

  Future<void> _setPostDate(SocialCard card) async {
    final today = DateTime.now();
    final initial = socialParse(card.postDate) ?? today;
    final day = await showRvmDatePicker(
        context: context,
        initialDate: initial.isBefore(today) ? today : initial,
        firstDate: today,
        lastDate: today.add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    await _save({'post_date': socialIsoDay(day)}, 'post');
  }

  /// Pack 02 card N07/N09: paste the post link and go Live by hand, when the
  /// server says `can.mark_live` (the `manual_live` setting is on).
  Future<void> _markLive(SocialCard card) async {
    final url = await showTeamDialog<String>(
      context: context,
      builder: (_) => const _MarkLiveDialog(),
    );
    if (url == null || !mounted) return;
    try {
      await stage2Repository().moveCard(
        card.id,
        {'stage': 'live', 'post_url': url},
        key: 'live-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (mounted) _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _markDone(SocialCard card) async {
    try {
      await stage2Repository().markCardDone(card.id,
          key: 'done-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Marked Done.')));
        _load();
      }
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _markShot(SocialCard card) async {
    final shootId = card.shootId;
    if (shootId == null) return;
    try {
      await stage2Repository().markShot(shootId,
          key: 'shot-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _save(Map<String, dynamic> patch, String prefix) async {
    try {
      await stage2Repository().moveCard(widget.cardId, patch,
          key: '$prefix-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Card',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
      ],
      body: FutureBuilder<
          ({
            SocialCard card,
            List<SocialCardEvent> events,
            String role,
            bool canMarkLive,
            SocialCard? parent,
          })>(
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
          final data = snapshot.data!;
          final card = data.card;
          final marketing = data.role == 'marketing';
          final isShoot = card.kind == 'shoot';
          final shoot = card.shoot ?? data.parent?.shoot;
          final canSetDate = marketing &&
              !isShoot &&
              card.stage != 'scheduled' &&
              card.stage != 'live';
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              TeamSummaryBlock(
                children: [
                  Text(card.title,
                      style: RvmType.h1.copyWith(color: p.onShell)),
                  Wrap(
                    spacing: RvmSpacing.xs,
                    runSpacing: RvmSpacing.xs,
                    children: [
                      TeamHeaderPill(
                          label: socialStageLabel(card.stage), strong: true),
                      TeamHeaderPill(label: socialKindLabel(card.kind)),
                      for (final account in card.accounts)
                        TeamHeaderPill(label: account.name),
                    ],
                  ),
                  Text(
                    marketing
                        ? socialEditorLine(card)
                        : _editorDueLine(card),
                    style: RvmType.mono
                        .copyWith(color: p.shellMuted, fontSize: 12),
                  ),
                  if (canSetDate)
                    TeamFadeButton(
                      label: 'Set post date',
                      icon: Icons.event_outlined,
                      block: true,
                      onPressed: () => _setPostDate(card),
                    ),
                  if (!marketing && card.stage == 'todo')
                    TeamFadeButton(
                      label: 'Mark done',
                      icon: Icons.check_rounded,
                      block: true,
                      onPressed: () => _markDone(card),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(RvmSpacing.s5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (marketing &&
                        (card.stage == 'scheduled' || card.stage == 'live')) ...[
                      const TeamSectionHeader(title: 'Post'),
                      const SizedBox(height: RvmSpacing.sm),
                      TeamCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TeamInfoRow(
                                label: card.stage == 'live'
                                    ? 'Live on'
                                    : 'Post on',
                                value: _postWhen(card)),
                            if (socialAccountNames(card).isNotEmpty)
                              TeamInfoRow(
                                  label: 'Accounts',
                                  value: socialAccountNames(card)),
                            if (card.stage == 'scheduled') ...[
                              const SizedBox(height: RvmSpacing.sm),
                              Wrap(
                                spacing: RvmSpacing.sm,
                                runSpacing: RvmSpacing.xs,
                                children: [
                                  TeamOutlineButton(
                                      label: 'Change date',
                                      icon: Icons.event_outlined,
                                      size: TeamButtonSize.md,
                                      onPressed: () => _setPostDate(card)),
                                  if (data.canMarkLive)
                                    TeamFadeButton(
                                        label: 'Mark live',
                                        icon: Icons.public_rounded,
                                        size: TeamButtonSize.md,
                                        onPressed: () => _markLive(card)),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: RvmSpacing.sm),
                      Text(
                        card.stage == 'live'
                            ? 'The system found this post on the account.'
                            : 'The system marks this live by itself once the post is on the account.',
                        style: RvmType.caption.copyWith(color: p.textMuted),
                      ),
                      const SizedBox(height: RvmSpacing.md),
                    ],
                    const TeamSectionHeader(title: 'Brief'),
                    const SizedBox(height: RvmSpacing.sm),
                    _BriefCard(card: card),
                    if (card.kind == 'cut' && data.parent != null) ...[
                      const SizedBox(height: RvmSpacing.md),
                      const TeamSectionHeader(title: 'Shoot'),
                      const SizedBox(height: RvmSpacing.sm),
                      TeamListCard(rows: [
                        TeamListRow(
                          icon: Icons.videocam_outlined,
                          title: data.parent!.shoot?.title ??
                              data.parent!.title,
                          subtitle: [
                            'Part of this shoot',
                            if (data.parent!.shoot != null &&
                                data.parent!.shoot!.cuts > 0)
                              '${data.parent!.shoot!.liveCuts} of '
                                  '${data.parent!.shoot!.cuts} cuts live',
                          ].join(' · '),
                          onTap: () => context
                              .push('/social/card/${data.parent!.id}')
                              .then((_) => _load()),
                        ),
                      ]),
                    ],
                    if (isShoot && shoot != null) ...[
                      const SizedBox(height: RvmSpacing.md),
                      const TeamSectionHeader(title: 'Shoot'),
                      const SizedBox(height: RvmSpacing.sm),
                      _ShootBlock(shoot: shoot),
                      if (marketing && card.shootId != null) ...[
                        const SizedBox(height: RvmSpacing.sm),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TeamOutlineButton(
                              label: 'Mark shot',
                              icon: Icons.movie_creation_outlined,
                              size: TeamButtonSize.md,
                              onPressed: () => _markShot(card)),
                        ),
                      ],
                    ],
                    if (!marketing && card.kind == 'cut') ...[
                      const SizedBox(height: RvmSpacing.sm),
                      Text(
                        'Send the draft on WhatsApp. Tap Mark done after it is approved.',
                        style: RvmType.caption.copyWith(color: p.textMuted),
                      ),
                    ],
                    const SizedBox(height: RvmSpacing.md),
                    const TeamSectionHeader(title: 'History'),
                    const SizedBox(height: RvmSpacing.sm),
                    TeamCard(child: _HistoryTimeline(events: data.events)),
                    if (marketing &&
                        !isShoot &&
                        card.stage != 'todo') ...[
                      const SizedBox(height: RvmSpacing.md),
                      TeamOutlineButton(
                        label: 'Move back to To do',
                        icon: Icons.undo_rounded,
                        block: true,
                        onPressed: () => _save({'stage': 'todo'}, 'back'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _editorDueLine(SocialCard card) {
    if (card.deadline == null) return 'No deadline';
    final d = socialParse(card.deadline);
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final late = d != null && d.isBefore(day)
        ? today.difference(d).inDays
        : 0;
    final base = 'Due ${socialDayLabel(card.deadline)}';
    return late > 0 ? '$base · ${socialDaysLabel(late)} late' : base;
  }

  static String _postWhen(SocialCard card) {
    if (card.stage == 'live' && card.liveAt != null) {
      final iso = card.liveAt!.toIso8601String();
      final time = socialTimeLabel(iso);
      return '${socialDayLabel(iso)}${time.isEmpty ? '' : ', $time'}';
    }
    if (card.postDate == null) return '—';
    final time = socialPostTime(card.postDate);
    final day = socialDayLabel(card.postDate);
    return time.isEmpty ? day : '$day, $time';
  }
}

class _BriefCard extends StatelessWidget {
  const _BriefCard({required this.card});
  final SocialCard card;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final brief = card.brief;
    String pick(String key) => (brief[key]?.toString() ?? '').trim();
    final hook = pick('hook');
    final reference = pick('reference');
    final notes = pick('notes');
    if (hook.isEmpty && reference.isEmpty && notes.isEmpty && card.deadline == null) {
      return TeamCard(
          child: Text('No brief.',
              style: RvmType.body.copyWith(color: p.textMuted)));
    }
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hook.isNotEmpty) TeamInfoRow(label: 'Hook', value: hook),
          if (reference.isNotEmpty)
            TeamInfoRow(label: 'Reference', value: reference),
          if (notes.isNotEmpty) TeamInfoRow(label: 'Notes', value: notes),
          if (card.deadline != null)
            TeamInfoRow(
                label: 'Deadline',
                value: socialDayLabel(card.deadline, withYear: false)),
        ],
      ),
    );
  }
}

class _ShootBlock extends StatelessWidget {
  const _ShootBlock({required this.shoot});
  final SocialShoot shoot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final secondary = RvmType.bodySm.copyWith(color: p.textMuted);
    final people = shoot.people.map((person) => person.name).join(', ');
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              '${socialDayLabel(shoot.day)} · '
              '${socialTimeLabel(shoot.startTime)} · '
              '${shoot.minutes} min',
              style: RvmType.body.copyWith(color: p.text)),
          if (shoot.place.isNotEmpty)
            Text(shoot.place, style: RvmType.body.copyWith(color: p.text)),
          if (shoot.prepare.isNotEmpty)
            Text('Prepare: ${shoot.prepare}', style: secondary),
          if (people.isNotEmpty)
            Text('With: $people', style: secondary),
          if (shoot.cuts > 0) Text(shoot.progressLabel, style: secondary),
        ],
      ),
    );
  }
}

class _HistoryTimeline extends StatelessWidget {
  const _HistoryTimeline({required this.events});
  final List<SocialCardEvent> events;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (events.isEmpty) {
      return Text('No history yet.',
          style: RvmType.bodySm.copyWith(color: p.textMuted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < events.length; i++)
          Padding(
            padding: EdgeInsets.only(
                bottom: i == events.length - 1 ? 0 : RvmSpacing.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: i == 0 ? p.primary : p.inverse,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: RvmSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(events[i].label,
                          style: RvmType.bodySm.copyWith(
                              fontWeight: FontWeight.w700, color: p.text)),
                      Text(
                        [
                          if (events[i].at != null)
                            stage2DateTime(events[i].at),
                          if (events[i].actor.isNotEmpty) events[i].actor,
                        ].join(' · '),
                        style: RvmType.mono
                            .copyWith(color: p.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// `/social/kitty` — finished cards not live yet (Pack 02).
class SocialKittyScreen extends StatefulWidget {
  const SocialKittyScreen({super.key});
  @override
  State<SocialKittyScreen> createState() => _SocialKittyScreenState();
}

class _SocialKittyScreenState extends State<SocialKittyScreen> {
  Future<({List<SocialCard> cards, List<SocialAccount> accounts})>? _future;
  String? _accountId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<({List<SocialCard> cards, List<SocialAccount> accounts})>
      _loadAll() async {
    final repo = stage2Repository();
    final cards = await repo.socialKitty();
    final accounts = await repo.socialAccounts();
    return (cards: cards, accounts: accounts);
  }

  Future<void> _setPostDate(SocialCard card) async {
    final today = DateTime.now();
    final initial = socialParse(card.postDate) ?? today;
    final day = await showRvmDatePicker(
        context: context,
        initialDate: initial.isBefore(today) ? today : initial,
        firstDate: today,
        lastDate: today.add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    try {
      await stage2Repository().moveCard(card.id,
          {'post_date': socialIsoDay(day)},
          key: 'post-${DateTime.now().microsecondsSinceEpoch}');
      _load();
    } on Failure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  Future<void> _pickFilter(List<SocialAccount> accounts) async {
    final chosen = await pickSocialAccounts(context, accounts,
        selected: _accountId == null ? const {} : {_accountId!},
        allowAll: true);
    if (chosen == null || !mounted) return;
    setState(() => _accountId = chosen.isEmpty ? null : chosen.first);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'The kitty',
      actions: [
        TeamHeaderAction(
            icon: Icons.filter_list_rounded,
            tooltip: 'Filter',
            onPressed: () async {
              final data = await _future;
              if (data == null || !mounted) return;
              await _pickFilter(data.accounts);
            }),
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
      ],
      body: FutureBuilder<
          ({List<SocialCard> cards, List<SocialAccount> accounts})>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading the kitty…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final data = snapshot.data!;
          final cards = data.cards
              .where((card) =>
                  _accountId == null ||
                  card.accounts.any((a) => a.id == _accountId))
              .toList()
            ..sort((a, b) {
              final da = a.doneAt;
              final db = b.doneAt;
              if (da == null && db == null) return 0;
              if (da == null) return 1;
              if (db == null) return -1;
              return da.compareTo(db);
            });
          if (cards.isEmpty) {
            return const AppEmpty(
                message: 'The kitty is empty',
                icon: Icons.inventory_2_outlined);
          }
          final longest = cards
              .map((c) => c.doneAt)
              .whereType<DateTime>()
              .fold<DateTime?>(
                  null, (min, at) => min == null || at.isBefore(min) ? at : min);
          final wait = longest == null
              ? 0
              : DateTime.now().difference(longest.toLocal()).inDays;
          final noDate = cards.where((c) => c.postDate == null).length;
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              TeamSummaryBlock(
                children: [
                  TeamStatRow(stats: [
                    TeamStat(
                        value: '${cards.length}', label: 'Not live yet'),
                    TeamStat(
                        value: '${wait.clamp(0, 999)} d',
                        label: 'Longest wait'),
                    TeamStat(value: '$noDate', label: 'No post date'),
                  ]),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(RvmSpacing.s5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Every finished video that is not live yet, whatever its '
                      'post date. Longest wait first.',
                      style: RvmType.caption.copyWith(color: p.textMuted),
                    ),
                    const SizedBox(height: RvmSpacing.md),
                    for (final card in cards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                        child: _KittyCard(
                          card: card,
                          onSetDate: () => _setPostDate(card),
                          onOpen: () => context
                              .push('/social/card/${card.id}')
                              .then((_) => _load()),
                        ),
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

class _KittyCard extends StatelessWidget {
  const _KittyCard({
    required this.card,
    required this.onSetDate,
    required this.onOpen,
  });
  final SocialCard card;
  final VoidCallback onSetDate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = card.doneAt;
    final days = done == null
        ? 0
        : DateTime.now().difference(done.toLocal()).inDays.clamp(0, 999);
    final red = socialDoneWithoutDateIsRed(card);
    final hasDate = card.postDate != null;
    return TeamCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: RvmSpacing.xs,
            runSpacing: RvmSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final account in card.accounts)
                TeamPill(label: account.name, dense: true),
              TeamPill(
                  label: socialDaysLabel(days),
                  tone: red ? TeamPillTone.danger : TeamPillTone.neutral,
                  dense: true),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(card.title, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: 2),
          Text(
              done == null
                  ? 'Done'
                  : '${socialEditorName(card)} · done '
                      '${socialDayLabel(done.toIso8601String())}',
              style: RvmType.mono.copyWith(color: p.textMuted, fontSize: 12)),
          if (hasDate)
            Text('Post date ${socialDayLabel(card.postDate)}',
                style:
                    RvmType.mono.copyWith(color: p.textMuted, fontSize: 12)),
          const SizedBox(height: RvmSpacing.sm),
          if (hasDate)
            TeamOutlineButton(
                label: 'Change post date',
                icon: Icons.event_outlined,
                size: TeamButtonSize.md,
                block: true,
                onPressed: onSetDate)
          else
            TeamDarkButton(
                label: 'Set post date',
                icon: Icons.event_outlined,
                size: TeamButtonSize.md,
                block: true,
                onPressed: onSetDate),
        ],
      ),
    );
  }
}

/// `/social/calendar` — week strip and list (Pack 02).
class SocialCalendarScreen extends StatefulWidget {
  const SocialCalendarScreen({super.key});
  @override
  State<SocialCalendarScreen> createState() => _SocialCalendarScreenState();
}

class _SocialCalendarScreenState extends State<SocialCalendarScreen> {
  Future<({List<SocialAccount> accounts, List<SocialCard> cards, List<SocialShoot> shoots})>?
      _future;
  String? _account;
  String? _editorId;
  late DateTime _weekStart;
  DateTime? _selectedDay;
  int _mode = 0;
  final Map<String, String> _editors = {};
  static const _lastAccountKey = 'social_last_account';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _weekStart = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    _selectedDay = DateTime(now.year, now.month, now.day);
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

  Future<
      ({
        List<SocialAccount> accounts,
        List<SocialCard> cards,
        List<SocialShoot> shoots
      })> _loadAll() async {
    final repo = stage2Repository();
    final accounts = await repo.socialAccounts();
    if (_account != null && !accounts.any((a) => a.id == _account)) {
      _account = null;
    }
    final answer = await repo.socialCalendar(
      from: socialIsoDay(_weekStart),
      to: socialIsoDay(_weekStart.add(const Duration(days: 6))),
      account: _account,
      editor: _editorId,
    );
    for (final card in answer.cards) {
      if (card.editorId != null) {
        _editors[card.editorId!] = card.editorName ?? 'Editor';
      }
    }
    return (accounts: accounts, cards: answer.cards, shoots: answer.shoots);
  }

  Future<void> _rememberAccount(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null || id.isEmpty) {
      await prefs.remove(_lastAccountKey);
    } else {
      await prefs.setString(_lastAccountKey, id);
    }
  }

  Future<void> _pickAccount(List<SocialAccount> accounts) async {
    final chosen = await pickSocialAccounts(context, accounts,
        selected: _account == null ? const {} : {_account!}, allowAll: true);
    if (chosen == null || !mounted) return;
    final next = chosen.isEmpty ? null : chosen.first;
    setState(() => _account = next);
    await _rememberAccount(next);
    _load();
  }

  void _changeWeek(int delta) {
    setState(() {
      _weekStart = _weekStart.add(Duration(days: 7 * delta));
      _selectedDay = _mode == 0 ? _weekStart : null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamScaffold(
      title: 'Calendar',
      actions: [
        TeamHeaderAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _load),
      ],
      body: FutureBuilder<
          ({
            List<SocialAccount> accounts,
            List<SocialCard> cards,
            List<SocialShoot> shoots
          })>(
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
          final data = snapshot.data!;
          final selected =
              data.accounts.where((a) => a.id == _account).firstOrNull;
          final cards = data.cards
              .where((card) =>
                  _editorId == null || card.editorId == _editorId)
              .toList();
          final shoots = data.shoots;
          final days = [
            for (var i = 0; i < 7; i++)
              _weekStart.add(Duration(days: i)),
          ];
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamField(
                label: 'Account',
                child: _DropdownBox(
                  value: selected == null
                      ? 'All accounts'
                      : '${selected.brand} · ${selected.name}',
                  onTap: () => _pickAccount(data.accounts),
                ),
              ),
              const SizedBox(height: RvmSpacing.sm),
              TeamSegmentedTabs(
                labels: const ['Calendar', 'List'],
                selectedIndex: _mode,
                onChanged: (i) => setState(() {
                  _mode = i;
                  if (i == 0 && _selectedDay == null) {
                    final now = DateTime.now();
                    _selectedDay = DateTime(now.year, now.month, now.day);
                  }
                }),
              ),
              const SizedBox(height: RvmSpacing.sm),
              _EditorChips(
                editors: _editors,
                selected: _editorId,
                onPick: (id) {
                  setState(() => _editorId = id);
                  _load();
                },
              ),
              const SizedBox(height: RvmSpacing.sm),
              if (_mode == 0) ...[
                Row(
                  children: [
                    Expanded(
                      child: TeamSectionHeader(
                          title: socialWeekLabel(_weekStart)),
                    ),
                    IconButton(
                      tooltip: 'Previous week',
                      onPressed: () => _changeWeek(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton(
                      tooltip: 'Next week',
                      onPressed: () => _changeWeek(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                _WeekStrip(
                  days: days,
                  cards: cards,
                  shoots: shoots,
                  selected: _selectedDay,
                  onPick: (day) => setState(() => _selectedDay = day),
                ),
                const SizedBox(height: RvmSpacing.xs),
                Text('Orange dot = post · black dot = shoot',
                    style: RvmType.caption.copyWith(color: p.textMuted)),
                const SizedBox(height: RvmSpacing.md),
              ],
              if (_mode == 0)
                _DaySections(
                  day: _selectedDay ?? _weekStart,
                  cards: cards,
                  shoots: shoots,
                  onCard: (id) =>
                      context.push('/social/card/$id').then((_) => _load()),
                  onShoot: (shoot) {
                    if (shoot.cardId.isNotEmpty) {
                      context
                          .push('/social/card/${shoot.cardId}')
                          .then((_) => _load());
                    }
                  },
                )
              else
                for (final day in days)
                  _DaySections(
                    day: day,
                    cards: cards,
                    shoots: shoots,
                    showWhenEmpty: false,
                    showHeader: true,
                    onCard: (id) =>
                        context.push('/social/card/$id').then((_) => _load()),
                    onShoot: (shoot) {
                      if (shoot.cardId.isNotEmpty) {
                        context
                            .push('/social/card/${shoot.cardId}')
                            .then((_) => _load());
                      }
                    },
                  ),
              const SizedBox(height: RvmSpacing.md),
              Text(
                'Hold a post and drag it to another day to move it. Nothing '
                'is flagged when a date moves.',
                style: RvmType.caption.copyWith(color: p.textMuted),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DropdownBox extends StatelessWidget {
  const _DropdownBox({required this.value, required this.onTap});
  final String value;
  final VoidCallback onTap;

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
            Expanded(
              child: TeamFitText(value,
                  style: RvmType.body.copyWith(color: p.text)),
            ),
            const SizedBox(width: RvmSpacing.sm),
            Icon(Icons.expand_more_rounded, color: p.textMuted, size: 18),
          ],
        ),
      ),
    );
  }
}

class _EditorChips extends StatelessWidget {
  const _EditorChips({
    required this.editors,
    required this.selected,
    required this.onPick,
  });
  final Map<String, String> editors;
  final String? selected;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: RvmSpacing.xs),
            child: SocialChip(
                label: 'All editors',
                selected: selected == null,
                onTap: () => onPick(null)),
          ),
          for (final entry in editors.entries)
            Padding(
              padding: const EdgeInsets.only(right: RvmSpacing.xs),
              child: SocialChip(
                  label: entry.value,
                  selected: selected == entry.key,
                  onTap: () => onPick(entry.key)),
            ),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.days,
    required this.cards,
    required this.shoots,
    required this.selected,
    required this.onPick,
  });
  final List<DateTime> days;
  final List<SocialCard> cards;
  final List<SocialShoot> shoots;
  final DateTime? selected;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: _DayCell(
              day: day,
              posts: cards
                  .where((c) =>
                      socialParse(c.postDate) != null &&
                      _sameDay(socialParse(c.postDate)!, day))
                  .length,
              shoots: shoots.where((s) {
                final d = socialParse(s.day);
                return d != null && _sameDay(d, day);
              }).length,
              selected: selected != null && _sameDay(selected!, day),
              onTap: () => onPick(day),
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.posts,
    required this.shoots,
    required this.selected,
    required this.onTap,
  });
  final DateTime day;
  final int posts;
  final int shoots;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final fg = selected ? p.onInverse : p.text;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RvmRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? p.inverse : p.bg,
            borderRadius: BorderRadius.circular(RvmRadius.md),
            border: Border.all(color: selected ? p.inverse : p.border),
          ),
          child: Column(
            children: [
              Text(weekdays[day.weekday - 1],
                  style: RvmType.caption.copyWith(
                      color: selected ? p.onInverse : p.textMuted,
                      fontSize: 11)),
              Text('${day.day}',
                  style: RvmType.h3.copyWith(color: fg, fontSize: 17)),
              const SizedBox(height: 3),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < posts.clamp(0, 3); i++)
                      _Dot(color: p.primary),
                    for (var i = 0; i < shoots.clamp(0, 2); i++)
                      _Dot(color: selected ? p.onInverse : p.text),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: 6,
        height: 6,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class _DaySections extends StatelessWidget {
  const _DaySections({
    required this.day,
    required this.cards,
    required this.shoots,
    required this.onCard,
    required this.onShoot,
    this.showWhenEmpty = true,
    this.showHeader = true,
  });
  final DateTime day;
  final List<SocialCard> cards;
  final List<SocialShoot> shoots;
  final ValueChanged<String> onCard;
  final ValueChanged<SocialShoot> onShoot;
  final bool showWhenEmpty;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dayCards = cards
        .where((c) => socialParse(c.postDate) != null &&
            _sameDay(socialParse(c.postDate)!, day))
        .toList()
      ..sort((a, b) =>
          (a.postDate ?? '').compareTo(b.postDate ?? ''));
    final dayShoots = shoots.where((s) {
      final d = socialParse(s.day);
      return d != null && _sameDay(d, day);
    }).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    if (!showWhenEmpty && dayCards.isEmpty && dayShoots.isEmpty) {
      return const SizedBox.shrink();
    }
    if (showWhenEmpty && dayCards.isEmpty && dayShoots.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: RvmSpacing.sm),
        child: TeamCard(
            child: Text('Nothing on this day.',
                style: RvmType.body.copyWith(color: p.textMuted))),
      );
    }
    final dateLabel = socialDayLabel(day.toIso8601String());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader) ...[
          TeamSectionHeader(title: dateLabel),
          const SizedBox(height: RvmSpacing.sm),
        ],
        if (dayCards.isNotEmpty) ...[
          const TeamSectionHeader(title: 'Posts'),
          const SizedBox(height: RvmSpacing.sm),
          TeamListCard(rows: [
            for (final card in dayCards)
              TeamListRow(
                leading: _timeBox(context, socialPostTime(card.postDate)),
                title: card.title,
                subtitle: [
                  socialStageLabel(card.stage),
                  if (socialAccountNames(card).isNotEmpty)
                    socialAccountNames(card),
                  socialEditorName(card),
                ].join(' · '),
                onTap: () => onCard(card.id),
              ),
          ]),
        ],
        if (dayShoots.isNotEmpty) ...[
          if (dayCards.isNotEmpty) const SizedBox(height: RvmSpacing.md),
          const TeamSectionHeader(title: 'Shoots'),
          const SizedBox(height: RvmSpacing.sm),
          TeamListCard(rows: [
            for (final shoot in dayShoots)
              TeamListRow(
                leading: _timeBox(context, socialTimeLabel(shoot.startTime)),
                title: shoot.title ?? 'Shoot',
                subtitle: [
                  if (shoot.place.isNotEmpty) shoot.place,
                  if (shoot.people.isNotEmpty)
                    shoot.people.map((p) => p.name).join(', '),
                  '${shoot.minutes} min',
                ].join(' · '),
                onTap: () => onShoot(shoot),
              ),
          ]),
        ],
      ],
    );
  }

  Widget? _timeBox(BuildContext context, String time) {
    if (time.isEmpty) return null;
    return SizedBox(
      width: 48,
      child: Text(time,
          style: RvmType.mono.copyWith(
              color: context.palette.textMuted, fontSize: 11)),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The "Mark live" sheet (Pack 02 card N07/N08/N09): paste the Instagram or
/// YouTube link; the server sets the card Live and stores the match.
class _MarkLiveDialog extends StatefulWidget {
  const _MarkLiveDialog();

  @override
  State<_MarkLiveDialog> createState() => _MarkLiveDialogState();
}

class _MarkLiveDialogState extends State<_MarkLiveDialog> {
  final _url = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  bool get _ok => _url.text.trim().startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: RvmSpacing.md,
          right: RvmSpacing.md,
          top: RvmSpacing.md,
          bottom: RvmSpacing.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeamSheetHeader(
              title: 'Mark live',
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: RvmSpacing.md),
            TeamField(
              label: 'Post link',
              child: TextField(
                controller: _url,
                autofocus: true,
                keyboardType: TextInputType.url,
                decoration:
                    const InputDecoration(hintText: 'https://instagram.com/…'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'The link must start with https://.',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
            const SizedBox(height: RvmSpacing.md),
            TeamFadeButton(
              label: 'Mark live',
              icon: Icons.public_rounded,
              block: true,
              onPressed: _ok
                  ? () => Navigator.of(context).pop(_url.text.trim())
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
