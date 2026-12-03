import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/team_faculty_models.dart';
import '../../injection.dart';
import '../../platform/call_launcher.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import 'faculty_shared.dart';

class ShootDetailScreen extends StatefulWidget {
  const ShootDetailScreen({super.key, required this.shootId});
  final String shootId;

  @override
  State<ShootDetailScreen> createState() => _ShootDetailScreenState();
}

class _ShootDetailScreenState extends State<ShootDetailScreen> {
  bool _loading = true;
  Failure? _failure;
  FacultyShoot? _shoot;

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
      final reply = await facultyRepository().shoots();
      FacultyShoot? shoot;
      for (final s in reply.shoots) {
        if (s.id == widget.shootId) {
          shoot = s;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        _shoot = shoot;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  DateTime? _day() {
    final shoot = _shoot;
    if (shoot == null) return null;
    final parts = shoot.day.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  @override
  Widget build(BuildContext context) {
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'Shoot',
        subtitle: Text((_shoot?.title ?? '').trim().isNotEmpty
            ? _shoot!.title!
            : 'Tagged shoot'),
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    if (_loading) return const AppLoading(label: 'Loading the shoot');
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    final shoot = _shoot;
    if (shoot == null) {
      return const AppEmpty(
        message: 'This shoot is not one of yours.',
        icon: Icons.videocam_off_outlined,
      );
    }
    final day = _day();
    final start = day == null ? null : facultyAt(day, shoot.startTime);
    final now = DateTime.now();
    final isShot = (day != null && day.isBefore(facultyDayOnly(now))) ||
        shoot.status.toLowerCase() == 'shot';
    final soon = start != null &&
        !isShot &&
        start.difference(now).inMinutes <= 60 &&
        start.difference(now).inMinutes >= 0;
    final moved = shoot.moved;
    final state = isShot
        ? 'Shot'
        : soon
            ? 'Starts in 1 hour'
            : moved
                ? 'Moved'
                : 'Upcoming';
    final wasDayText = shoot.wasDay?.trim() ?? '';
    final wasDay =
        wasDayText.isEmpty ? null : DateTime.tryParse(wasDayText);
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Wrap(
          spacing: RvmSpacing.sm,
          runSpacing: RvmSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TeamPill(
              label: state,
              tone: isShot
                  ? TeamPillTone.success
                  : (soon || moved ? TeamPillTone.warning : TeamPillTone.orange),
            ),
            if (shoot.people.isNotEmpty)
              TeamPill(
                  label: '${shoot.people.length} tagged',
                  tone: TeamPillTone.info,
                  dense: true),
          ],
        ),
        const SizedBox(height: RvmSpacing.sm),
        if (day != null)
          Text(
            '${facultyLongDate(day)} ${facultyTime(shoot.startTime)} to '
            '${_endTime(day, shoot.startTime, shoot.minutes)} · '
            '${shoot.minutes} minutes',
            style: RvmType.h3.copyWith(color: p.text),
          ),
        const SizedBox(height: 4),
        Text(shoot.place,
            style: RvmType.body.copyWith(color: p.textMuted)),
        if (moved &&
            (shoot.wasDay != null || shoot.wasStartTime != null)) ...[
          const SizedBox(height: RvmSpacing.sm),
          TeamNotice(
            icon: Icons.schedule_rounded,
            tone: TeamPillTone.warning,
            title: 'Moved',
            text: [
              'Was ${wasDay == null ? shoot.wasDay ?? '' : facultyLongDate(wasDay)}'
                  ' ${facultyTime(shoot.wasStartTime)}',
              if (shoot.wasMinutes != null) '${shoot.wasMinutes} minutes',
              if (shoot.movedBy?.name != null) 'by ${shoot.movedBy!.name}',
            ].where((s) => s.trim().isNotEmpty).join(' · '),
          ),
        ],
        if (isShot) ...[
          const SizedBox(height: RvmSpacing.md),
          const TeamNotice(
            icon: Icons.check_circle_outline_rounded,
            tone: TeamPillTone.success,
            text:
                'Thank you. The editors take it from here. Nothing more is needed from you.',
          ),
        ],
        if (shoot.prepare.trim().isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'What to prepare'),
          const SizedBox(height: RvmSpacing.xs),
          TeamCard(
            child: Text(shoot.prepare,
                style: RvmType.body.copyWith(color: p.text)),
          ),
        ],
        if (shoot.people.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Tagged'),
          const SizedBox(height: RvmSpacing.xs),
          TeamListCard(rows: [
            for (final person in shoot.people)
              TeamListRow(
                leading: FacultyAvatar(name: person.name ?? '?'),
                title: person.name ?? 'Team member',
                subtitle: (person.phone ?? '').isNotEmpty
                    ? person.phone
                    : 'No number on file',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if ((person.phone ?? '').isNotEmpty)
                      IconButton(
                        tooltip: 'Call',
                        icon: const Icon(Icons.phone_outlined, size: 18),
                        onPressed: () => getIt<CallLauncher>().dialNumber(person.phone!),
                      ),
                    if ((person.whatsappUrl ?? '').isNotEmpty)
                      IconButton(
                        tooltip: 'WhatsApp',
                        icon: const Icon(Icons.chat_outlined, size: 18),
                        onPressed: () =>
                            launchUrl(Uri.parse(person.whatsappUrl!)),
                      ),
                  ],
                ),
              ),
          ]),
        ],
        if (shoot.bookedBy != null) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Booked by'),
          const SizedBox(height: RvmSpacing.xs),
          _ContactCard(contact: shoot.bookedBy!),
        ],
        if (shoot.movedBy != null) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamSectionHeader(title: 'Moved by'),
          const SizedBox(height: RvmSpacing.xs),
          _ContactCard(contact: shoot.movedBy!),
        ],
        const SizedBox(height: RvmSpacing.md),
        Text(
          'You cannot decline in the app. Call or WhatsApp the marketing person tagged here.',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
      ],
    );
  }

  String _endTime(DateTime day, String start, int minutes) {
    final at = facultyAt(day, start);
    if (at == null) return '';
    final end = at.add(Duration(minutes: minutes));
    return '${end.hour.toString().padLeft(2, '0')}:'
        '${end.minute.toString().padLeft(2, '0')}';
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.contact});
  final FacultyShootContact contact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Row(
        children: [
          FacultyAvatar(name: contact.name ?? '?'),
          const SizedBox(width: RvmSpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(contact.name ?? 'Team member',
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text)),
                if ((contact.phone ?? '').isNotEmpty)
                  Text(contact.phone!,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ],
            ),
          ),
          if ((contact.phone ?? '').isNotEmpty)
            IconButton(
              tooltip: 'Call',
              icon: const Icon(Icons.phone_outlined, size: 18),
              onPressed: () => getIt<CallLauncher>().dialNumber(contact.phone!),
            ),
          if ((contact.whatsappUrl ?? '').isNotEmpty)
            IconButton(
              tooltip: 'WhatsApp',
              icon: const Icon(Icons.chat_outlined, size: 18),
              onPressed: () => launchUrl(Uri.parse(contact.whatsappUrl!)),
            ),
        ],
      ),
    );
  }
}
