import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/team_stage2_models.dart';
import '../../widgets/team_kit.dart';

/// Labels and small pieces shared by the social screens (Pack 02).
/// Everything here reads the real Scheduler API data; nothing is invented.

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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
  'Dec',
];

String socialIsoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime? socialParse(String? value) => DateTime.tryParse(value ?? '');

/// "Sat 28 Nov" (the pack's day label), or the raw value when it is not a
/// date.
String socialDayLabel(String? value, {bool withYear = false}) {
  final d = socialParse(value);
  if (d == null) return value ?? '';
  final base = '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
  return withYear ? '$base ${d.year}' : base;
}

/// "Mon 30 Nov to Sun 6 Dec" for a Monday-first week.
String socialWeekLabel(DateTime start) {
  final end = start.add(const Duration(days: 6));
  return '${start.day} ${_months[start.month - 1]} to '
      '${end.day} ${_months[end.month - 1]}';
}

/// "3 days", "1 day", or "today".
String socialDaysLabel(int days) {
  if (days <= 0) return 'today';
  return days == 1 ? '1 day' : '$days days';
}

/// "11:00 am" from a 24-hour "11:00" the Scheduler returns.
String socialTimeLabel(String? value) {
  final raw = (value ?? '').trim();
  if (raw.isEmpty) return '';
  final parts = raw.split(':');
  if (parts.length < 2) return raw;
  final hour = int.tryParse(parts[0]);
  final minute = parts[1].split('.').first;
  if (hour == null) return raw;
  final h12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$h12:$minute ${hour < 12 ? 'am' : 'pm'}';
}

/// The time inside a post date ("2026-12-01T19:00:00Z" -> "7:00 pm"); empty
/// when the value is a date without a time.
String socialPostTime(String? postDate) {
  final d = socialParse(postDate);
  if (d == null) return '';
  if (!(postDate ?? '').contains('T')) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}

String socialStageLabel(String stage) => switch (stage) {
      'todo' => 'To do',
      'done' => 'Done',
      'scheduled' => 'Scheduled',
      'live' => 'Live',
      _ => stage,
    };

String socialKindLabel(String kind) => switch (kind) {
      'single' || 'post' => 'Single video',
      'shoot' => 'Shoot',
      'cut' => 'Cut',
      _ => kind.isEmpty ? 'Single video' : kind,
    };

String socialEditorName(SocialCard card) {
  final name = card.editorName;
  return name == null || name.isEmpty ? 'Unassigned' : name;
}

String socialAccountNames(SocialCard card) =>
    card.accounts.map((a) => a.name).where((n) => n.isNotEmpty).join(', ');

/// The pack's mono editor/due line under a card title.
String socialEditorLine(SocialCard card) {
  final editor = socialEditorName(card);
  final when = switch (card.stage) {
    'done' => card.doneAt == null
        ? ''
        : 'done ${socialDayLabel(card.doneAt!.toIso8601String())}',
    'live' => card.liveAt == null
        ? ''
        : () {
            final iso = card.liveAt!.toIso8601String();
            final time = socialTimeLabel(iso);
            return 'live ${socialDayLabel(iso)}${time.isEmpty ? '' : ', $time'}';
          }(),
    'scheduled' => card.postDate == null
        ? ''
        : 'post ${socialDayLabel(card.postDate)}',
    _ => card.deadline == null
        ? 'no deadline'
        : 'due ${socialDayLabel(card.deadline)}',
  };
  if (when.isEmpty) return 'Editor $editor';
  return 'Editor $editor · $when';
}

/// The pack's board line: "Aman · due today".
String socialBoardLine(SocialCard card) {
  final editor = socialEditorName(card);
  final when = switch (card.stage) {
    'done' => card.doneAt == null
        ? ''
        : 'done ${socialDayLabel(card.doneAt!.toIso8601String())}',
    'scheduled' => card.postDate == null
        ? ''
        : 'post ${socialDayLabel(card.postDate)}',
    _ => card.deadline == null
        ? 'no deadline'
        : 'due ${socialDayLabel(card.deadline)}',
  };
  return when.isEmpty ? editor : '$editor · $when';
}

/// How long a stuck card has waited and why (the pack's Needs attention
/// reason + day pill). The rule is the server's (sm_settings): To do 48
/// hours or past its deadline, Done with no post date for 2 days.
({String reason, int days}) socialStuckInfo(SocialCard card) {
  final now = DateTime.now();
  int daysSince(DateTime? at) {
    if (at == null) return 0;
    return now.difference(at.toLocal()).inDays.clamp(0, 999);
  }

  if (card.stage == 'done') {
    return (
      reason: 'Done · no post date yet',
      days: daysSince(card.doneAt ?? card.todoAt),
    );
  }
  final deadline = socialParse(card.deadline);
  final today = DateTime(now.year, now.month, now.day);
  if (deadline != null && deadline.isBefore(today)) {
    return (
      reason: 'Past its deadline · ${socialEditorName(card)}',
      days: daysSince(deadline),
    );
  }
  return (
    reason: 'To do · ${socialEditorName(card)} · no update',
    days: daysSince(card.todoAt ?? card.createdAt),
  );
}

/// True when a Done card has waited two days with no post date (the red
/// day pill in the kitty).
bool socialDoneWithoutDateIsRed(SocialCard card) {
  if (card.stage != 'done' || card.postDate != null) return false;
  final done = card.doneAt;
  if (done == null) return false;
  return DateTime.now().difference(done.toLocal()).inDays >= 2;
}

/// A small chip used for the board/calendar editor rows. It looks like the
/// kit's pill and stays a single tap target.
class SocialChip extends StatelessWidget {
  const SocialChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RvmRadius.full),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(
              horizontal: RvmSpacing.s3, vertical: RvmSpacing.xs),
          decoration: BoxDecoration(
            color: selected ? p.inverse : p.bg,
            borderRadius: BorderRadius.circular(RvmRadius.full),
            border: Border.all(color: selected ? p.inverse : p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded,
                    size: 14, color: p.onInverse),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: TeamFitText(
                  label,
                  oneLine: true,
                  style: RvmType.bodySm.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? p.onInverse : p.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The account picker shared by the new-card form and the calendar. Returns
/// the picked ids (empty means All accounts) or null when it was dismissed.
Future<Set<String>?> pickSocialAccounts(
  BuildContext context,
  List<SocialAccount> accounts, {
  Set<String> selected = const {},
  bool allowAll = false,
}) async {
  final groups = <String, List<SocialAccount>>{};
  for (final account in accounts.where((a) => a.active)) {
    groups
        .putIfAbsent(account.brand.isEmpty ? 'Accounts' : account.brand, () => [])
        .add(account);
  }
  final chosen = <String>{...selected};
  return showTeamSheet<Set<String>?>(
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
                title: allowAll ? 'Account' : 'Accounts',
                icon: Icons.public,
                onClose: () => Navigator.of(sheet).pop(),
              ),
              if (allowAll)
                TeamListRow(
                  title: 'All accounts',
                  icon: Icons.public,
                  trailing: chosen.isEmpty
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.of(sheet).pop(<String>{}),
                ),
              for (final entry in groups.entries) ...[
                const SizedBox(height: RvmSpacing.sm),
                TeamSectionHeader(title: entry.key),
                for (final account in entry.value)
                  TeamListRow(
                    title: account.name,
                    subtitle:
                        [account.platform, account.handle].where((s) => s.isNotEmpty).join(' · '),
                    leading: const TeamIconBadge(icon: Icons.public),
                    trailing: Checkbox(
                      value: chosen.contains(account.id),
                      onChanged: (on) => setSheet(() {
                        if (on == true) {
                          chosen.add(account.id);
                        } else {
                          chosen.remove(account.id);
                        }
                      }),
                    ),
                    onTap: () => setSheet(() {
                      if (chosen.contains(account.id)) {
                        chosen.remove(account.id);
                      } else {
                        chosen.add(account.id);
                      }
                    }),
                  ),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamDarkButton(
                label: 'Done',
                block: true,
                onPressed: () => Navigator.of(sheet).pop(chosen),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A compact day pill for a list row's trailing slot. It is width-bound so a
/// longer label at large text scales down instead of pushing the row.
class SocialDayPill extends StatelessWidget {
  const SocialDayPill({super.key, required this.days, this.red = false});

  final int days;
  final bool red;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 88),
        child: TeamPill(
          label: socialDaysLabel(days),
          tone: red ? TeamPillTone.danger : TeamPillTone.neutral,
          dense: true,
        ),
      );
}
