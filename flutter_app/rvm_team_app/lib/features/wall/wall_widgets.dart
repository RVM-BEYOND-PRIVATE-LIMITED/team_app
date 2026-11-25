import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/team_kit.dart';
import 'bloc/wall_bloc.dart';
import 'praise_sheet.dart';

const wallReactions = <String, String>{
  'like': '👍',
  'love': '❤️',
  'laugh': '😄',
  'clap': '👏',
  'insightful': '💡',
  'curious': '🤔',
};

const wallReactionLabels = <String, String>{
  'like': 'Like',
  'love': 'Love',
  'laugh': 'Haha',
  'clap': 'Applaud',
  'insightful': 'Insightful',
  'curious': 'Curious',
};

/// Facebook-style reaction picker: long-press Like opens this sheet with big
/// emojis. Returns the picked key, or null when dismissed.
///
/// rvm-ds@1 (team_app #156, plan step 21; no kit drawing, "needs design"):
/// the sheet's h3 "React", then the six reactions as 56 x 64 tiles (each at
/// least the kit's 48 tap target), the current one on the orange tint (the
/// kit's highlight), each named under its emoji in the caption. A Wrap, so
/// a 320 px phone or large text flows them onto a second row.
Future<String?> showFbReactionPicker(BuildContext context, {String? current}) {
  return showTeamSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.s5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeamSheetHeader(title: 'React'),
            const SizedBox(height: RvmSpacing.s3),
            // Wrap instead of Row: on 320px phones six fixed chips
            // overflowed by ~3px. Wrap centers and flows to a second
            // row when needed, so no device can overflow.
            Wrap(
              alignment: WrapAlignment.center,
              spacing: RvmSpacing.xs,
              runSpacing: RvmSpacing.sm,
              children: [
                for (final r in wallReactions.entries)
                  _PickerEmoji(
                    emoji: r.value,
                    label: wallReactionLabels[r.key] ?? r.key,
                    selected: current == r.key,
                    onTap: () => Navigator.pop(sheet, r.key),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _PickerEmoji extends StatelessWidget {
  const _PickerEmoji(
      {required this.emoji,
      required this.label,
      required this.selected,
      required this.onTap});
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // A fixed width keeps every tile alike and lets the Wrap measure
    // exactly; the label shrinks to fit rather than overflow.
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: 56,
        child: Material(
          color: selected ? p.primaryTint : Colors.transparent,
          borderRadius: BorderRadius.circular(RvmRadius.md),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(RvmRadius.md),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 2, vertical: RvmSpacing.xs + 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 28)),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: RvmType.caption.copyWith(color: p.text)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Facebook-style summary: overlapping top emojis + total on the left,
/// comments on the right. Tapping the left opens who-reacted.
///
/// rvm-ds@1: the emojis on white discs with the border colour's ring, the
/// counts in the muted body-sm; each side a 48 px tall tap target.
class FbReactionSummary extends StatelessWidget {
  const FbReactionSummary(
      {super.key,
      this.counts,
      this.total = 0,
      this.commentCount,
      this.onWhoReacted,
      this.onOpen});
  final WallReactionCounts? counts;
  final int total;
  final int? commentCount;
  final VoidCallback? onWhoReacted;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    if (total <= 0 && (commentCount ?? 0) <= 0) {
      return const SizedBox.shrink();
    }
    final p = context.palette;
    final text = RvmType.bodySm.copyWith(color: p.textMuted);
    return Padding(
      padding: const EdgeInsets.only(top: RvmSpacing.xs),
      child: Row(
        children: [
          if (total > 0)
            InkWell(
              onTap: onWhoReacted,
              borderRadius: BorderRadius.circular(RvmRadius.sm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: RvmSize.tapMin),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StackedEmojis(counts: counts, size: 22, step: 14),
                    const SizedBox(width: RvmSpacing.xs),
                    Text('$total', style: text),
                  ],
                ),
              ),
            ),
          // The comments at the row's end.
          Expanded(
            child: (commentCount ?? 0) > 0
                ? Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: InkWell(
                      onTap: onOpen,
                      borderRadius: BorderRadius.circular(RvmRadius.sm),
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minHeight: RvmSize.tapMin),
                        child: Align(
                          widthFactor: 1,
                          child: Text(
                              '$commentCount comment${commentCount == 1 ? '' : 's'}',
                              textAlign: TextAlign.end,
                              style: text),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Facebook-style Like + Comment action row. Tap Like toggles 'like',
/// long-press opens the emoji picker. Shows current reaction when set.
///
/// rvm-ds@1 (kit WallPostCard C09, C10: button text): a border-coloured
/// rule, then Like (with the reaction's emoji and name once reacted) and
/// Comment as the kit's text buttons, each half the row, 48 high.
class FbPostReactionBar extends StatelessWidget {
  const FbPostReactionBar(
      {super.key,
      this.myReaction,
      required this.onReact,
      required this.onOpen});
  final String? myReaction;
  final ValueChanged<String?> onReact;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final liked = myReaction != null;
    final label = myReaction == null
        ? 'Like'
        : (wallReactionLabels[myReaction] ?? 'Like');
    final icon =
        myReaction == null ? '👍' : (wallReactions[myReaction] ?? '👍');
    return Column(
      children: [
        Divider(height: RvmSpacing.md, color: p.border),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onLongPress: () async {
                  final picked =
                      await showFbReactionPicker(context, current: myReaction);
                  if (picked == null) return;
                  if (picked == myReaction) {
                    onReact(null);
                  } else {
                    onReact(picked);
                  }
                },
                child: Center(
                  child: TeamTextButton(
                    label: label,
                    size: TeamButtonSize.md,
                    leading: Text(icon, style: const TextStyle(fontSize: 18)),
                    onPressed: () {
                      if (liked) {
                        onReact(null);
                      } else {
                        onReact('like');
                      }
                    },
                  ),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: TeamTextButton(
                  label: 'Comment',
                  size: TeamButtonSize.md,
                  icon: Icons.mode_comment_outlined,
                  onPressed: onOpen,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Compact Facebook-style bar for comments: summary + Like link with
/// long-press picker.
class FbCommentReactionBar extends StatelessWidget {
  const FbCommentReactionBar(
      {super.key,
      this.counts,
      this.total = 0,
      this.myReaction,
      required this.onReact,
      this.onWhoReacted});
  final WallReactionCounts? counts;
  final int total;
  final String? myReaction;
  final ValueChanged<String?> onReact;
  final VoidCallback? onWhoReacted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (total <= 0 && myReaction == null) {
      // Still offer Like so a comment with no reactions can get one.
      return Row(
        children: [
          _LikeLink(
              myReaction: myReaction,
              onReact: onReact,
              counts: counts,
              total: total),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (total > 0)
          InkWell(
            onTap: onWhoReacted,
            borderRadius: BorderRadius.circular(RvmRadius.sm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: RvmSize.tapMin),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _StackedEmojis(counts: counts, size: 20, step: 12),
                  const SizedBox(width: RvmSpacing.xs),
                  Text('$total',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ],
              ),
            ),
          ),
        _LikeLink(
            myReaction: myReaction,
            onReact: onReact,
            counts: counts,
            total: total),
      ],
    );
  }
}

/// The top three reactions as overlapping emojis on white discs with the
/// border colour's ring.
class _StackedEmojis extends StatelessWidget {
  const _StackedEmojis({this.counts, required this.size, required this.step});
  final WallReactionCounts? counts;
  final double size;
  final double step;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = counts?.counts ?? const <String, int>{};
    final sorted = c.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top =
        sorted.where((e) => e.value > 0).take(3).map((e) => e.key).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: size + (top.length - 1) * step,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < top.length; i++)
            Positioned(
              left: i * step,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.bg,
                  border: Border.all(color: p.border),
                ),
                alignment: Alignment.center,
                child: Text(wallReactions[top[i]] ?? '👍',
                    style: TextStyle(fontSize: size * 0.6)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A comment's Like (the kit's small text button, 48 tall), long-press for
/// the picker.
class _LikeLink extends StatelessWidget {
  const _LikeLink(
      {this.myReaction, required this.onReact, this.counts, this.total = 0});
  final String? myReaction;
  final ValueChanged<String?> onReact;
  final WallReactionCounts? counts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final liked = myReaction != null;
    return GestureDetector(
      onLongPress: () async {
        final picked = await showFbReactionPicker(context, current: myReaction);
        if (picked == null) return;
        if (picked == myReaction) {
          onReact(null);
        } else {
          onReact(picked);
        }
      },
      child: TeamTextButton(
        label: liked ? (wallReactionLabels[myReaction] ?? 'Liked') : 'Like',
        size: TeamButtonSize.sm,
        onPressed: () {
          if (liked) {
            onReact(null);
          } else {
            onReact('like');
          }
        },
      ),
    );
  }
}

/// Birthdays, work anniversaries, new joiners and promotions in the Wall's
/// window (kit team.wall C15, C16).
///
/// rvm-ds@1 template pass: "Celebrations" as the h3 with its count pill,
/// then each one as a kit row in one card (the photo or initials, the name,
/// the kind and the day), opening its sheet; "Wish" as the kit's text
/// button at the row's end (its own node for screen readers), or the check
/// and "Wished" once sent. The kinds keep their icons, in the text colour on
/// the grey icon box (no kind is good or bad news, so no colour of its
/// own).
class CelebrationsCard extends StatelessWidget {
  const CelebrationsCard({super.key, required this.celebrations});
  final WallCelebrations celebrations;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<WallBloc>();
    final items = <_CelebrationItem>[
      for (final c in celebrations.birthdays)
        _CelebrationItem(
          card: c,
          kind: _CelebrationKind.birthday,
          onWish: () => bloc.add(WallWished(
            employeeId: c.employee.id,
            occasion: 'birthday',
            body: 'Happy birthday!',
          )),
        ),
      for (final c in celebrations.anniversaries)
        _CelebrationItem(
          card: c,
          kind: _CelebrationKind.anniversary,
          onWish: () => bloc.add(WallWished(
            employeeId: c.employee.id,
            occasion: 'anniversary',
            body: 'Happy anniversary!',
          )),
        ),
      for (final c in celebrations.newJoiners)
        _CelebrationItem(
            card: c, kind: _CelebrationKind.newJoiner, onWish: null),
      for (final c in celebrations.promotions)
        _CelebrationItem(
          card: c,
          kind: _CelebrationKind.promotion,
          onWish: () => bloc.add(WallWished(
            employeeId: c.employee.id,
            occasion: 'promotion',
            body: 'Congratulations on your promotion!',
          )),
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: TeamSectionHeader(
              title: 'Celebrations', count: '${items.length}'),
        ),
        const SizedBox(height: RvmSpacing.s3),
        TeamListCard(rows: [
          for (final item in items)
            _CelebrationRow(
              item: item,
              onTap: () => _openCelebration(context, item),
            ),
        ]),
      ],
    );
  }

  void _openCelebration(BuildContext context, _CelebrationItem item) {
    final card = item.card;
    showTeamSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final p = sheetContext.palette;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
                RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.s5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: TeamIconBadge(
                      icon: item.kind.icon,
                      size: 64,
                      iconSize: 28,
                      radius: RvmRadius.full),
                ),
                const SizedBox(height: RvmSpacing.s3),
                TeamFitText(card.employee.fullName,
                    textAlign: TextAlign.center,
                    style: RvmType.h2.copyWith(color: p.text)),
                const SizedBox(height: RvmSpacing.xs),
                TeamFitText(
                  [
                    item.kind.label(card.on),
                    if (card.wishCount > 0) '${card.wishCount} wishes',
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
                if (item.onWish != null) ...[
                  const SizedBox(height: RvmSpacing.md),
                  if (card.wishedByMe)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle,
                            color: p.text, size: RvmSize.iconSm),
                        const SizedBox(width: RvmSpacing.sm),
                        Flexible(
                          child: Text('Already wished',
                              style: RvmType.label.copyWith(color: p.text)),
                        ),
                      ],
                    )
                  else
                    TeamDarkButton(
                      label: 'Send wishes',
                      icon: Icons.celebration_outlined,
                      block: true,
                      onPressed: () {
                        item.onWish!();
                        Navigator.of(sheetContext).pop();
                      },
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One celebration kind, one icon: birthdays, work anniversaries, promotions
/// and new joiners. Backend `9310fb7` (contract 0.13.0) sends recent
/// promotions and accepts a `promotion` wish.
enum _CelebrationKind { birthday, anniversary, newJoiner, promotion }

extension on _CelebrationKind {
  IconData get icon => switch (this) {
        _CelebrationKind.birthday => Icons.cake_outlined,
        _CelebrationKind.anniversary => Icons.workspace_premium_outlined,
        _CelebrationKind.newJoiner => Icons.waving_hand_outlined,
        _CelebrationKind.promotion => Icons.trending_up_rounded,
      };

  String label(String? on) => switch (this) {
        _CelebrationKind.birthday => on == null ? 'Birthday' : 'Birthday · $on',
        _CelebrationKind.anniversary =>
          on == null ? 'Work anniversary' : 'Work anniversary · $on',
        _CelebrationKind.newJoiner =>
          on == null ? 'New joiner' : 'New joiner · $on',
        _CelebrationKind.promotion =>
          on == null ? 'Promotion' : 'Promotion · $on',
      };
}

class _CelebrationItem {
  const _CelebrationItem({
    required this.card,
    required this.kind,
    required this.onWish,
  });
  final CelebrationCard card;
  final _CelebrationKind kind;
  final VoidCallback? onWish;
}

/// A celebration as a kit row (C15): the photo or initials with the kind's
/// icon on a small disc at its corner, the name, the kind and day; then
/// Wish (C16), or the check and "Wished" once sent, at the row's end (under
/// the words at large text).
class _CelebrationRow extends StatelessWidget {
  const _CelebrationRow({required this.item, required this.onTap});
  final _CelebrationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final card = item.card;
    final name = card.employee.fullName.trim();
    final label = name.isEmpty ? 'Someone' : name;
    final row = TeamListRow(
      onTap: onTap,
      trailing: const SizedBox.shrink(),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          TeamAvatar(
            name: label,
            photoUrl: card.employee.photoUrl,
            photoCacheKey: card.employee.photoCacheKey,
            size: 40,
          ),
          Positioned(
            right: -4,
            bottom: -4,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: p.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: p.surface, width: 1.5),
              ),
              child: Icon(item.kind.icon, size: 12, color: p.text),
            ),
          ),
        ],
      ),
      title: label,
      subtitle: item.kind.label(card.on),
    );
    final Widget end;
    if (item.onWish != null && !card.wishedByMe) {
      end = TeamTextButton(
          label: 'Wish', size: TeamButtonSize.sm, onPressed: item.onWish);
    } else if (item.onWish != null) {
      end = Semantics(
        label: 'Wished',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.sm),
          child: Icon(Icons.check_circle, size: RvmSize.iconSm, color: p.text),
        ),
      );
    } else {
      return row;
    }
    // Beside the row while it takes under a third of the width; at large
    // text it goes under the words, which keep the row's width (at 320 px
    // and text x3 the day broke inside "2026-11-26").
    return LayoutBuilder(builder: (context, box) {
      final wish = teamButtonOneLineWidth(context, 'Wish',
          size: TeamButtonSize.sm, horizontalPadding: RvmSpacing.sm);
      if (wish <= box.maxWidth / 3) {
        return Row(children: [Expanded(child: row), end]);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row,
          Padding(
            // Under the words: past the 40 px avatar and its 12 px gap.
            padding: const EdgeInsets.only(left: 40 + RvmSpacing.s3 - 8),
            child: end,
          ),
        ],
      );
    });
  }
}

/// RVM's twelve praise badges, grouped by what they are about
/// (`for` in `policy/wall.js`), each with its own icon so staff can tell at a
/// glance what every badge means.
const _badgeGroupIcons = <String, IconData>{
  'teaching': Icons.menu_book_outlined,
  'placement': Icons.rocket_launch_outlined,
  'teamwork': Icons.groups_outlined,
  'care': Icons.favorite_outline,
  'effort': Icons.bolt_outlined,
  'people': Icons.diversity_3_outlined,
  'outreach': Icons.campaign_outlined,
  'quality': Icons.verified_outlined,
};

/// A card in the feed that lists every badge and opens the praise sheet with
/// the tapped badge preselected, so giving a badge to a colleague takes one
/// tap from the Wall.
class GivePraiseCard extends StatelessWidget {
  const GivePraiseCard({super.key, required this.badges});
  final List<PraiseBadge> badges;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const TeamIconBadge(icon: Icons.emoji_events_outlined),
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Give praise',
                          style: Theme.of(context).textTheme.titleMedium),
                      Text('Award a badge to a colleague',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: RvmSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in badges)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      _badgeGroupIcons[b.forGroup] ??
                          Icons.emoji_events_outlined,
                      size: 15,
                      color: p.text,
                    ),
                    label:
                        Text(b.label, style: const TextStyle(fontSize: 11.5)),
                    onPressed: () =>
                        showPraiseSheet(context, initialBadge: b.id),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// An announcement (kit team.wall C17, C18): a kit card, the orange tint
/// (the kit's highlight: something needs the reader) while it waits for an
/// acknowledgement; the megaphone and the title as the h3, the pin when
/// pinned, the words, then "Acknowledge" as the dark pill (C17) or
/// "Acknowledged" with its check, or "Mark read" as the text button (C18)
/// while unread.
class AnnouncementCard extends StatelessWidget {
  const AnnouncementCard({super.key, required this.announcement});
  final WallAnnouncement announcement;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final read = announcement.readAt != null;
    final waiting = announcement.needsAck && !announcement.acked;
    return TeamCard(
      variant: waiting ? TeamCardVariant.highlight : TeamCardVariant.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.campaign_outlined,
                    size: RvmSize.iconMd, color: p.text),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: Semantics(
                  header: true,
                  child: TeamFitText(announcement.title,
                      style: RvmType.h3.copyWith(color: p.text)),
                ),
              ),
              if (announcement.pinned) ...[
                const SizedBox(width: RvmSpacing.sm),
                Semantics(
                  label: 'Pinned',
                  child:
                      Icon(Icons.push_pin, size: RvmSize.iconSm, color: p.text),
                ),
              ],
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(announcement.body, style: RvmType.body.copyWith(color: p.text)),
          if (announcement.needsAck) ...[
            const SizedBox(height: RvmSpacing.s3),
            if (announcement.acked)
              Row(children: [
                Icon(Icons.verified_outlined,
                    size: RvmSize.iconSm, color: p.text),
                const SizedBox(width: RvmSpacing.xs),
                Flexible(
                  child: Text('Acknowledged',
                      style: RvmType.label.copyWith(color: p.text)),
                ),
              ])
            else
              TeamDarkButton(
                label: 'Acknowledge',
                block: true,
                onPressed: () => context
                    .read<WallBloc>()
                    .add(WallAnnouncementAcked(announcement.id)),
              ),
          ] else if (!read)
            Align(
              alignment: Alignment.centerRight,
              child: TeamTextButton(
                label: 'Mark read',
                size: TeamButtonSize.sm,
                onPressed: () => context
                    .read<WallBloc>()
                    .add(WallAnnouncementRead(announcement.id)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A post on the Wall (kit component team.cmp.WallPostCard, a template
/// pass): a kit card; the author (photo or initials, the name in 15/700,
/// when and their role in the muted caption), the praise badge or "Poll"
/// as a grey pill, the post's menu (Edit, Delete, Report: C01-C03, a 48
/// px button); the words; who a praise or wish is for; the poll (C04-C06);
/// the reactions' summary and Like / Comment (C07-C10, long-press Like for
/// the picker).
class WallPostCard extends StatelessWidget {
  const WallPostCard({
    super.key,
    required this.post,
    required this.onReact,
    required this.onOpen,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.onWhoReacted,
    this.onPollChanged,
  });
  final WallPost post;
  final ValueChanged<String?> onReact;
  final VoidCallback onOpen;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final VoidCallback? onWhoReacted;
  final VoidCallback? onPollChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final muted = RvmType.bodySm.copyWith(color: p.textMuted);
    // Compact by design (KP): the author's role on the meta line for
    // context.
    final meta = [
      _when(post.createdAt),
      if (post.author?.designation != null &&
          post.author!.designation!.isNotEmpty)
        post.author!.designation!,
    ].where((s) => s.isNotEmpty).join(' · ');
    final chip = post.kind == 'praise'
        ? (post.badgeLabel ?? 'Praise')
        : post.kind == 'poll'
            ? 'Poll'
            : null;
    return TeamCard(
      padding: const EdgeInsets.fromLTRB(
          RvmSpacing.md, RvmSpacing.md, RvmSpacing.md, RvmSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(
                name: post.author?.fullName ?? '?',
                photoUrl: post.author?.photoUrl,
                photoCacheKey: post.author?.photoCacheKey,
              ),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TeamFitText(post.author?.fullName ?? 'Someone',
                        style: RvmType.body.copyWith(
                            fontWeight: FontWeight.w700, color: p.text)),
                    if (meta.isNotEmpty)
                      TeamFitText(meta,
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    if (chip != null) ...[
                      const SizedBox(height: RvmSpacing.xs),
                      TeamPill(label: chip),
                    ],
                  ],
                ),
              ),
              if (onEdit != null || onDelete != null || onReport != null)
                PopupMenuButton<String>(
                  tooltip: 'Post actions',
                  icon: Icon(Icons.more_vert,
                      size: RvmSize.iconMd, color: p.text),
                  style: IconButton.styleFrom(
                      minimumSize: const Size.square(RvmSize.tapMin)),
                  onSelected: (v) {
                    if (v == 'edit') onEdit?.call();
                    if (v == 'delete') onDelete?.call();
                    if (v == 'report') onReport?.call();
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (onDelete != null)
                      const PopupMenuItem(
                          value: 'delete', child: Text('Delete')),
                    if (onReport != null)
                      const PopupMenuItem(
                          value: 'report', child: Text('Report')),
                  ],
                ),
            ],
          ),
          if (post.body != null && post.body!.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.s3),
            Text(post.body!, style: RvmType.body.copyWith(color: p.text)),
          ],
          if ((post.isPraise || post.kind == 'wish') && post.about != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Row(children: [
              TeamAvatar(
                name: post.about!.fullName,
                photoUrl: post.about!.photoUrl,
                photoCacheKey: post.about!.photoCacheKey,
                size: 20,
              ),
              const SizedBox(width: RvmSpacing.sm),
              Flexible(
                child: Text(
                    post.isPraise
                        ? 'For ${post.about!.fullName}'
                        : [
                            'For ${post.about!.fullName}',
                            if (post.occasion == 'birthday')
                              'Birthday'
                            else if (post.occasion == 'anniversary')
                              'Work anniversary',
                          ].join(' · '),
                    style: muted),
              ),
            ]),
          ],
          if (post.poll != null) ...[
            const SizedBox(height: RvmSpacing.s3),
            _PollBlock(
                poll: post.poll!,
                postId: post.id,
                mine: post.mine,
                onChanged: onPollChanged ?? () {}),
          ],
          // Facebook-style: summary (stacked emojis + total · comments)
          // then Like | Comment actions. Long-press Like opens the picker.
          FbReactionSummary(
            counts: post.reactions,
            total: post.reactions?.total ?? 0,
            commentCount: post.commentCount,
            onWhoReacted: onWhoReacted,
            onOpen: onOpen,
          ),
          FbPostReactionBar(
            myReaction: post.myReaction,
            onReact: onReact,
            onOpen: onOpen,
          ),
        ],
      ),
    );
  }

  static String _when(DateTime? at) {
    if (at == null) return '';
    final local = at.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    return '${local.day}/${local.month}';
  }
}

/// A poll in a post (WallPostCard C04-C06): each option as the outline
/// pill with its votes and share (C04; the one you chose carries the
/// check), the count and closing day in the muted caption, "Withdraw my
/// vote" as the crimson outline pill (C05), and for its author "Add option"
/// and "Close poll" as text buttons (C06).
class _PollBlock extends StatelessWidget {
  const _PollBlock(
      {required this.poll,
      required this.postId,
      required this.mine,
      required this.onChanged});
  final WallPoll poll;
  final String postId;
  final bool mine;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final total = poll.totalVotes == 0 ? 1 : poll.totalVotes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final o in poll.options)
          Padding(
            padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
            child: OutlinedButton(
              onPressed: poll.closed
                  ? null
                  : () {
                      final ids = poll.myOptionIds.contains(o.id)
                          ? (poll.myOptionIds.where((x) => x != o.id).toList())
                          : ([...poll.myOptionIds, o.id]);
                      if (ids.isEmpty) return;
                      context
                          .read<WallBloc>()
                          .add(WallPollVoted(pollId: postId, optionIds: ids));
                    },
              child: Row(
                children: [
                  if (poll.myOptionIds.contains(o.id)) ...[
                    Icon(Icons.check_rounded,
                        size: RvmSize.iconSm, semanticLabel: 'Your vote'),
                    const SizedBox(width: RvmSpacing.sm),
                  ],
                  // The option and its votes share the line while they
                  // fit; at large text the votes go under the option.
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: RvmSpacing.sm,
                      children: [
                        TeamFitText(o.label, textAlign: TextAlign.left),
                        Text('${o.votes} · ${(o.votes * 100 / total).round()}%',
                            style: RvmType.mono
                                .copyWith(fontSize: RvmType.bodySm.fontSize)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Text(
          poll.closed
              ? 'Poll closed'
              : '${poll.totalVotes} vote${poll.totalVotes == 1 ? '' : 's'}${poll.closesOn != null ? ' · closes ${poll.closesOn}' : ''}',
          style: RvmType.caption.copyWith(color: p.textMuted),
        ),
        if (!poll.closed && poll.myOptionIds.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.sm),
          TeamDangerOutlineButton(
            label: 'Withdraw my vote',
            size: TeamButtonSize.md,
            block: true,
            onPressed: () async {
              try {
                await getIt<EssRepository>().withdrawPollVote(postId);
                onChanged();
              } on Failure catch (f) {
                if (context.mounted) _snack(context, f.message);
              }
            },
          ),
        ],
        if (mine && !poll.closed)
          Wrap(
            spacing: RvmSpacing.sm,
            children: [
              if (!poll.optionsLocked)
                TeamTextButton(
                    label: 'Add option',
                    size: TeamButtonSize.sm,
                    onPressed: () => _addOption(context)),
              TeamTextButton(
                  label: 'Close poll',
                  size: TeamButtonSize.sm,
                  onPressed: () => _close(context)),
            ],
          ),
      ],
    );
  }

  Future<void> _addOption(BuildContext context) async {
    final label = await showTeamDialog<String>(
      context: context,
      builder: (_) => const WallTextDialog(
        title: 'Add an option',
        hint: 'Option',
        confirmLabel: 'Add',
        maxLength: 120,
      ),
    );
    if (label == null || label.isEmpty || !context.mounted) return;
    try {
      await getIt<EssRepository>().addPollOption(postId, label);
      onChanged();
    } on Failure catch (f) {
      if (context.mounted) _snack(context, f.message);
    }
  }

  Future<void> _close(BuildContext context) async {
    try {
      await getIt<EssRepository>().closePoll(postId);
      onChanged();
    } on Failure catch (f) {
      if (context.mounted) _snack(context, f.message);
    }
  }

  static void _snack(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
}

/// A dialog that asks for one piece of text (a poll option, a post's new
/// words, a report's reason) and gives it back trimmed on [confirmLabel]
/// (nothing on Cancel).
///
/// It owns its field's controller and lets it go only once it is gone (the
/// #6dfeda0 pattern): the Wall's dialogs made a controller before opening
/// and never disposed it, and disposing it right after the dialog answered
/// would break its closing fade, which still draws the field. The look is
/// the kit's parts (no kit drawing of a dialog, "needs design"): the field
/// as the theme's 56 / radius 16 box, [TeamDialogActions] for Cancel and
/// the dark confirm.
class WallTextDialog extends StatefulWidget {
  const WallTextDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.initial = '',
    this.hint,
    this.maxLength,
    this.minLines = 1,
    this.maxLines = 1,
  });

  final String title;
  final String confirmLabel;
  final String initial;
  final String? hint;
  final int? maxLength;
  final int minLines;
  final int maxLines;

  @override
  State<WallTextDialog> createState() => _WallTextDialogState();
}

class _WallTextDialogState extends State<WallTextDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SingleChildScrollView(
          child: TextField(
            controller: _text,
            autofocus: true,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            maxLength: widget.maxLength,
            buildCounter: TeamField.limitCounter,
            decoration: InputDecoration(hintText: widget.hint),
          ),
        ),
        actions: [
          TeamDialogActions(
            confirmLabel: widget.confirmLabel,
            onConfirm: () => Navigator.of(context).pop(_text.text.trim()),
          ),
        ],
      );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.photoUrl, this.photoCacheKey});
  final String name;
  final String? photoUrl;
  final String? photoCacheKey;
  @override
  Widget build(BuildContext context) => TeamAvatar(
        name: name,
        photoUrl: photoUrl,
        photoCacheKey: photoCacheKey,
        size: 40,
      );
}

/// F2: "who reacted" for one post, grouped by reaction.
///
/// rvm-ds@1 (kit component team.cmp.ReactionBreakdownSheet, a template
/// pass with no controls; "needs design"): the sheet's h3 "Who reacted",
/// grey skeleton rows while it loads (never a spinner), the reason in
/// crimson when it fails, then each reaction's emoji and count as a label
/// over its people as kit rows (the photo or initials, the name, the code).
class ReactionBreakdownSheet extends StatefulWidget {
  const ReactionBreakdownSheet({super.key, this.postId, this.commentId})
      : assert(postId != null || commentId != null);
  final String? postId;
  final String? commentId;

  @override
  State<ReactionBreakdownSheet> createState() => _ReactionBreakdownSheetState();
}

class _ReactionBreakdownSheetState extends State<ReactionBreakdownSheet> {
  bool _loading = true;
  String? _error;
  List<WallReactionGroup> _groups = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = getIt<EssRepository>();
      final groups = widget.postId != null
          ? await repo.postReactions(widget.postId!)
          : await repo.commentReactions(widget.commentId!);
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _error = f.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const edge = EdgeInsets.symmetric(horizontal: RvmSpacing.s5);
    Widget centred(String text, Color color) => Center(
          child: Padding(
            padding: edge,
            child: Text(text,
                textAlign: TextAlign.center,
                style: RvmType.bodySm.copyWith(color: color)),
          ),
        );
    return SizedBox(
      height: 320,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: edge,
            child: TeamSheetHeader(title: 'Who reacted'),
          ),
          const SizedBox(height: RvmSpacing.sm),
          if (_loading)
            Expanded(
              child: Semantics(
                container: true,
                label: 'Loading',
                child: const SingleChildScrollView(
                  padding: edge,
                  child: TeamSkeletonList(rows: 3),
                ),
              ),
            )
          else if (_error != null)
            Expanded(child: centred(_error!, p.danger))
          else if (_groups.isEmpty)
            Expanded(child: centred('No reactions yet.', p.textMuted))
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, 0, RvmSpacing.s5, RvmSpacing.md),
                children: [
                  for (final g in _groups) ...[
                    Padding(
                      padding: const EdgeInsets.only(
                          top: RvmSpacing.sm, bottom: RvmSpacing.xs),
                      child: Text(
                          '${wallReactions[g.reaction] ?? g.reaction} ${g.count}',
                          style: RvmType.label.copyWith(color: p.text)),
                    ),
                    TeamListCard(rows: [
                      for (final person in g.people)
                        TeamListRow(
                          leading: TeamAvatar(name: person.fullName, size: 40),
                          title:
                              person.fullName.isEmpty ? '?' : person.fullName,
                          subtitle: person.employeeCode,
                        ),
                    ]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
