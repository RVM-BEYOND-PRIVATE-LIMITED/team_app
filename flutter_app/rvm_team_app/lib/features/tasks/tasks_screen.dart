import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/priority_tasks_repository.dart';
import '../../domain/models.dart';
import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../platform/call_launcher.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../social/social_refresh.dart';
import '../social/social_shared.dart';
import '../stage2/stage2_shared.dart';

/// `/tasks` — My Tasks (Pack 02 / pack 7): the person's Tasks and the shoots
/// he is tagged on. A tagged person is told, never asked to accept or
/// decline; the shoot has no action.
class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});
  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  Future<({PriorityInbox tasks, List<SocialShoot> shoots})>? _future;
  int _tab = 0;
  List<SocialPerson> _marketing = const [];

  @override
  void initState() {
    super.initState();
    socialShootsChanged.addListener(_shootsChanged);
    _load();
  }

  void _shootsChanged() {
    if (mounted) _load();
  }

  @override
  void dispose() {
    socialShootsChanged.removeListener(_shootsChanged);
    super.dispose();
  }

  void _load() => setState(() {
        _future = _loadAll();
      });

  Future<({PriorityInbox tasks, List<SocialShoot> shoots})> _loadAll() async {
    PriorityInbox tasks = const PriorityInbox(tasks: []);
    if (getIt.isRegistered<PriorityTasksRepository>()) {
      try {
        tasks = await getIt<PriorityTasksRepository>().inbox();
      } on Failure {
        tasks = const PriorityInbox(tasks: []);
      } catch (_) {
        tasks = const PriorityInbox(tasks: []);
      }
    }
    final repo = stage2RepositoryOrNull();
    final shoots = repo == null ? const <SocialShoot>[] : await repo.myShoots();
    var marketing = const <SocialPerson>[];
    if (repo != null) {
      try {
        marketing = await repo.marketingContacts();
      } catch (_) {
        // The number is optional; the sentence still shows without it.
      }
    }
    _marketing = marketing;
    return (tasks: tasks, shoots: shoots);
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'My tasks',
      actions: [
        TeamHeaderAction(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications')),
        TeamHeaderAction(
            icon: Icons.refresh_rounded, tooltip: 'Refresh', onPressed: _load),
      ],
      body: FutureBuilder<({PriorityInbox tasks, List<SocialShoot> shoots})>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoading(label: 'Loading your tasks…');
          }
          if (snapshot.hasError) {
            return stage2Failure(
                snapshot.error is Failure ? snapshot.error as Failure : null,
                onRetry: _load);
          }
          final data = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              TeamSegmentedTabs(
                labels: const ['Tasks', 'Shoots'],
                counts: ['${data.tasks.tasks.length}', '${data.shoots.length}'],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: RvmSpacing.md),
              if (_tab == 0)
                _tasks(context, data.tasks)
              else
                _shoots(context, data.shoots),
            ],
          );
        },
      ),
    );
  }

  Widget _tasks(BuildContext context, PriorityInbox inbox) {
    if (inbox.tasks.isEmpty) return const AppEmpty(message: 'No tasks.');
    return TeamListCard(rows: [
      for (final task in inbox.tasks)
        TeamListRow(
          icon: Icons.task_alt,
          title: task.title,
          subtitle: [
            if (task.dueDate != null) 'Due ${task.dueDate}',
            if (task.locationName != null) task.locationName!,
            if (task.assignedByName != null) 'from ${task.assignedByName}',
          ].join(' · '),
          trailing: TeamPill(
              label: task.status,
              tone: task.overdue
                  ? TeamPillTone.danger
                  : task.isDone
                      ? TeamPillTone.success
                      : TeamPillTone.neutral,
              dense: true),
          onTap: priorityTaskAppRoute(task) == null
              ? null
              : () => context.push(priorityTaskAppRoute(task)!),
        ),
    ]);
  }

  Widget _shoots(BuildContext context, List<SocialShoot> shoots) {
    final p = context.palette;
    if (shoots.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppEmpty(message: 'No shoots for you'),
          const SizedBox(height: RvmSpacing.sm),
          Text('When marketing tags you on a shoot, it shows here.',
              textAlign: TextAlign.center,
              style: RvmType.caption.copyWith(color: p.textMuted)),
        ],
      );
    }
    final sorted = [...shoots]..sort((a, b) {
        final da = '${a.day} ${a.startTime}';
        final db = '${b.day} ${b.startTime}';
        return da.compareTo(db);
      });
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    final next = sorted.firstWhere(
      (s) {
        final d = DateTime.tryParse(s.day);
        return d == null || !d.isBefore(startOfToday);
      },
      orElse: () => sorted.first,
    );
    final later = sorted.where((s) => s.id != next.id).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TeamSectionHeader(title: 'Next shoot'),
        const SizedBox(height: RvmSpacing.sm),
        _NextShootCard(shoot: next),
        const SizedBox(height: RvmSpacing.sm),
        _CallMarketingCard(contacts: _marketing),
        if (later.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.lg),
          const TeamSectionHeader(title: 'Later'),
          const SizedBox(height: RvmSpacing.sm),
          TeamListCard(rows: [
            for (final shoot in later)
              TeamListRow(
                icon: Icons.videocam_outlined,
                title: shoot.title ?? 'Shoot',
                subtitle: [
                  socialDayLabel(shoot.day),
                  socialTimeLabel(shoot.startTime),
                  if (shoot.place.isNotEmpty) shoot.place,
                ].join(', '),
                onTap: shoot.cardId.isEmpty
                    ? null
                    : () => context.push('/social/card/${shoot.cardId}'),
              ),
          ]),
        ],
        const SizedBox(height: RvmSpacing.lg),
        Text(
          'Shoots are booked only in your free time, outside your batches. '
          'You get a reminder the day before and an hour before.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }
}

/// The next shoot, with who booked or moved it and the time it moved from
/// when the server sends them (Pack 05 item 30).
class _NextShootCard extends StatelessWidget {
  const _NextShootCard({required this.shoot});
  final SocialShoot shoot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final people = shoot.people.map((person) => person.name).join(', ');
    return TeamCard(
      variant: TeamCardVariant.goodNews,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TeamPill(
                      label: socialDayLabel(shoot.day),
                      tone: TeamPillTone.dark,
                      dense: true),
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: TeamFitText(
                  '${socialTimeLabel(shoot.startTime)} · ${shoot.minutes} min',
                  textAlign: TextAlign.right,
                  oneLine: true,
                  style: RvmType.mono.copyWith(color: p.text, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(shoot.title ?? 'Shoot',
              style: RvmType.h2.copyWith(color: p.text)),
          if (shoot.place.isNotEmpty)
            TeamInfoRow(label: 'Where', value: shoot.place),
          if (shoot.prepare.isNotEmpty)
            TeamInfoRow(label: 'Prepare', value: shoot.prepare),
          if (people.isNotEmpty) TeamInfoRow(label: 'With', value: people),
          if (shoot.wasDay != null || shoot.wasStartTime != null)
            TeamInfoRow(
              label: 'Was',
              value: [
                if (shoot.wasDay != null) socialDayLabel(shoot.wasDay!),
                if (shoot.wasStartTime != null)
                  socialTimeLabel(shoot.wasStartTime!),
                if (shoot.wasMinutes != null) '${shoot.wasMinutes} min',
              ].join(' · '),
            ),
          if (shoot.movedBy != null)
            TeamInfoRow(
              label: 'Moved by',
              value: [
                shoot.movedBy!.name,
                if ((shoot.movedBy!.phone ?? '').isNotEmpty)
                  shoot.movedBy!.phone!,
              ].join(' · '),
            ),
          if (shoot.bookedBy != null)
            TeamInfoRow(
              label: 'Booked by',
              value: [
                shoot.bookedBy!.name,
                if ((shoot.bookedBy!.phone ?? '').isNotEmpty)
                  shoot.bookedBy!.phone!,
              ].join(' · '),
            ),
          if (shoot.cuts > 0)
            TeamInfoRow(label: 'Cuts', value: shoot.progressLabel),
        ],
      ),
    );
  }
}

/// "Need another time? Call marketing": the sentence, then a call and a
/// WhatsApp button for the marketing members the server sends (Pack 05 item
/// 30). Nothing invented when no number is sent.
class _CallMarketingCard extends StatelessWidget {
  const _CallMarketingCard({required this.contacts});
  final List<SocialPerson> contacts;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reachable = [
      for (final c in contacts)
        if ((c.phone ?? '').isNotEmpty || (c.whatsappUrl ?? '').isNotEmpty) c,
    ];
    return TeamCard(
      variant: TeamCardVariant.highlight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Need another time? Call marketing. They will move the slot.',
            style: RvmType.bodySm
                .copyWith(color: p.text, fontWeight: FontWeight.w700),
          ),
          for (final c in reachable.take(2)) ...[
            const SizedBox(height: RvmSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      c.name,
                      if ((c.phone ?? '').isNotEmpty) c.phone!,
                    ].join(' · '),
                    style: RvmType.bodySm.copyWith(color: p.text),
                  ),
                ),
                if ((c.phone ?? '').isNotEmpty)
                  IconButton(
                    tooltip: 'Call marketing',
                    icon: const Icon(Icons.phone_outlined, size: 20),
                    onPressed: () =>
                        getIt<CallLauncher>().dialNumber(c.phone!),
                  ),
                if ((c.whatsappUrl ?? '').isNotEmpty)
                  IconButton(
                    tooltip: 'WhatsApp marketing',
                    icon: const Icon(Icons.open_in_new_rounded, size: 20),
                    onPressed: () => launchUrl(Uri.parse(c.whatsappUrl!)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class ShootCard extends StatelessWidget {
  const ShootCard({super.key, required this.shoot, this.onTap});
  final SocialShoot shoot;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final secondary = RvmType.bodySm.copyWith(color: p.textMuted);
    final people = shoot.people.map((person) => person.name).join(', ');
    return TeamCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(shoot.title ?? 'Shoot',
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Text(
              '${socialDayLabel(shoot.day)} · '
              '${socialTimeLabel(shoot.startTime)} · ${shoot.minutes} min',
              style: RvmType.body.copyWith(color: p.text)),
          if (shoot.place.isNotEmpty)
            Text(shoot.place, style: RvmType.body.copyWith(color: p.text)),
          if (shoot.prepare.isNotEmpty)
            Text('Prepare: ${shoot.prepare}', style: secondary),
          if (people.isNotEmpty) Text('With: $people', style: secondary),
          if (shoot.cuts > 0) Text(shoot.progressLabel, style: secondary),
        ],
      ),
    );
  }
}
