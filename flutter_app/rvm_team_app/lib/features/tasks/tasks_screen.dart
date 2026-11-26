import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/tasks` — everyone's shoots (#54 item 2). Tagged staff are told, never
/// asked to accept or decline.
///
/// team.my_tasks as a template pass (kit team.my_tasks): the dark app bar with
/// Refresh, then each shoot as a kit card with the real title, day, start
/// time, minutes, place and the prepare / people / progress lines.
///
/// Default taken: the kit's control map draws Refresh as a body outline
/// button; every kit list screen keeps it in the app bar as a [TeamHeaderAction]
/// (the same default as team.sessions), so the list keeps the whole phone.
class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});
  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  Future<List<SocialShoot>>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
        final repo = stage2RepositoryOrNull();
        _future = repo == null ? Future.value(const []) : repo.myShoots();
      });

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      title: 'My Tasks',
      actions: [
        TeamHeaderAction(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: _load,
        ),
      ],
      body: FutureBuilder<List<SocialShoot>>(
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
          final shoots = snapshot.data ?? const [];
          if (shoots.isEmpty) return stage2Empty('No shoots for you.');
          return ListView.separated(
            padding: const EdgeInsets.all(RvmSpacing.s5),
            itemCount: shoots.length,
            separatorBuilder: (_, __) => const SizedBox(height: RvmSpacing.s3),
            itemBuilder: (_, i) => ShootCard(shoot: shoots[i]),
          );
        },
      ),
    );
  }
}

class ShootCard extends StatelessWidget {
  const ShootCard({super.key, required this.shoot});
  final SocialShoot shoot;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final secondary = RvmType.bodySm.copyWith(color: p.textMuted);
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(shoot.title ?? 'Shoot',
              style: RvmType.body
                  .copyWith(fontWeight: FontWeight.w700, color: p.text)),
          const SizedBox(height: RvmSpacing.xs),
          Text('${shoot.day} · ${shoot.startTime} · ${shoot.minutes} min',
              style: RvmType.body.copyWith(color: p.text)),
          Text(shoot.place, style: RvmType.body.copyWith(color: p.text)),
          if (shoot.prepare.isNotEmpty)
            Text('Prepare: ${shoot.prepare}', style: secondary),
          if (shoot.people.isNotEmpty)
            Text('With: ${shoot.people.map((p) => p.name).join(', ')}',
                style: secondary),
          if (shoot.cuts > 0) Text(shoot.progressLabel, style: secondary),
        ],
      ),
    );
  }
}
