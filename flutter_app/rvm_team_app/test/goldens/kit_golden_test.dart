// team_app #156, build plan step 8: the kit's cards (surface, highlight,
// good news, inverse, a tight card of rows), notices, pills, avatars,
// progress bars and the segmented tabs, light and on the shell, in the #156
// matrix (golden_matrix.dart). Sample words are the kit's own
// (components.html) or the app's real ones.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'golden_matrix.dart';

void main() {
  goldenMatrix('cards', (context) {
    final text = Theme.of(context).textTheme;
    return [
      caption(context, 'surface'),
      TeamCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('A company is asking', style: text.bodySmall),
          Text('[Company] wants to see your profile.',
              style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
        ]),
      ),
      caption(context, 'highlight'),
      TeamCard(
        variant: TeamCardVariant.highlight,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('You were selected', style: text.titleLarge),
          Text('Upload your proof to tell your centre.',
              style: text.bodyMedium),
        ]),
      ),
      caption(context, 'good news'),
      TeamCard(
        variant: TeamCardVariant.goodNews,
        child: Text('Fee received. Thank you.',
            style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
      ),
      caption(context, 'inverse'),
      TeamCard(
        variant: TeamCardVariant.inverse,
        onTap: () {},
        child: Builder(
          builder: (context) => Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sales CRM',
                        style: Theme.of(context).textTheme.titleLarge),
                    Text('Start calling, follow-ups and your leads',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ]),
            ),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
      ),
      caption(context, 'on the shell: the surface card (.hero .card)'),
      TeamSummaryBlock(children: [
        TeamCard(
          onTap: () {},
          child: Builder(
            builder: (context) => Row(children: [
              const Icon(Icons.call_rounded),
              const SizedBox(width: RvmSpacing.s3),
              Expanded(
                child: Text('[Next call, time]',
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
              const TeamPill(label: 'Due'),
            ]),
          ),
        ),
      ]),
      caption(context, 'tight card of rows, icon boxes, info rows'),
      TeamCard(
        tight: true,
        child: Column(children: [
          for (final (icon, title, sub) in [
            (Icons.event_note_rounded, 'Timetable', '[Next class: day, time]'),
            (Icons.payments_outlined, 'Fees', '[Next due date]'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
              child: Row(children: [
                TeamIconBadge(icon: icon),
                const SizedBox(width: RvmSpacing.s3),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: text.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        Text(sub, style: text.bodyMedium),
                      ]),
                ),
              ]),
            ),
          const Divider(),
          const TeamInfoRow(label: 'Account', value: 'XXXX4521', mono: true),
          const TeamInfoRow(label: 'Branch', value: 'Faridabad'),
        ]),
      ),
      const SizedBox(height: RvmSpacing.md),
      TeamSectionHeader(
        title: 'Announcements',
        count: '3',
        trailing: TeamTextButton(
            label: 'History', size: TeamButtonSize.sm, onPressed: () {}),
      ),
      caption(context, 'notices: highlight, warning, danger, good, info'),
      for (final (tone, icon) in [
        (TeamPillTone.clay, Icons.phone_android_rounded),
        (TeamPillTone.warning, Icons.warning_amber_rounded),
        (TeamPillTone.danger, Icons.phonelink_erase_rounded),
        (TeamPillTone.success, Icons.check_circle_rounded),
        (TeamPillTone.info, Icons.info_outline_rounded),
      ]) ...[
        TeamNotice(
            tone: tone,
            icon: icon,
            title: 'This phone',
            text: 'Punch from the phone your manager approved.'),
        const SizedBox(height: RvmSpacing.sm),
      ],
    ];
  });

  goldenMatrix('pills_avatars', (context) {
    final p = context.palette;
    return [
      caption(
          context, 'pills: neutral, good, bad, inverse, warning, info, tint'),
      const Wrap(spacing: RvmSpacing.sm, runSpacing: RvmSpacing.sm, children: [
        TeamPill(label: 'ITI'),
        TeamPill(label: 'Fully paid', tone: TeamPillTone.success),
        TeamPill(label: 'Overdue', tone: TeamPillTone.danger),
        TeamPill(label: 'In progress', tone: TeamPillTone.dark),
        TeamPill(label: 'On leave', tone: TeamPillTone.warning),
        TeamPill(label: 'Week off', tone: TeamPillTone.info),
        TeamPill(label: 'Open', tone: TeamPillTone.orange),
        TeamPill(
            label: 'On target',
            tone: TeamPillTone.success,
            icon: Icons.check_circle_rounded),
        TeamPill(label: 'Live', tone: TeamPillTone.danger, dot: true),
        TeamPill(label: '12', dense: true),
        TeamPill(label: '4', tone: TeamPillTone.dark, dense: true),
      ]),
      caption(context, 'on the shell: pills'),
      Container(
        padding: const EdgeInsets.all(RvmSpacing.md),
        decoration: BoxDecoration(
            color: p.shell,
            borderRadius: BorderRadius.circular(RvmRadius.card)),
        child: const Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              TeamPill(label: 'Counsellor', tone: TeamPillTone.onDark),
              TeamPill(
                  label: 'AES-256 Encrypted',
                  tone: TeamPillTone.onDark,
                  icon: Icons.lock_rounded),
            ]),
      ),
      caption(context, 'avatars: one initial (default), two, rounded, sizes'),
      const Wrap(
          spacing: RvmSpacing.s3,
          runSpacing: RvmSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TeamAvatar(name: 'Neha Sharma', size: 48),
            TeamAvatar(name: 'Neha Sharma', size: 48, twoInitials: true),
            TeamAvatar(name: 'Rohit Kumar', size: 48, rounded: true),
            TeamAvatar(name: 'Rohit Kumar', size: 36, twoInitials: true),
            TeamAvatar(name: 'राहुल वर्मा', size: 40, twoInitials: true),
            TeamAvatar(name: 'Amit', size: 28),
          ]),
      caption(context, 'avatars on the shell (the kit .avatar)'),
      TeamShellScope(
        child: Container(
          padding: const EdgeInsets.all(RvmSpacing.md),
          decoration: BoxDecoration(
              color: p.shell,
              borderRadius: BorderRadius.circular(RvmRadius.card)),
          child: const Wrap(spacing: RvmSpacing.s3, children: [
            TeamAvatar(name: 'Neha Sharma', size: 48, twoInitials: true),
            TeamAvatar(name: 'Rohit Kumar', size: 48, rounded: true),
          ]),
        ),
      ),
      caption(context, 'progress: 0, 35 %, 100 %'),
      const TeamProgressBar(value: 0),
      const SizedBox(height: RvmSpacing.sm),
      const TeamProgressBar(value: 0.35),
      const SizedBox(height: RvmSpacing.sm),
      const TeamProgressBar(value: 1, height: 8),
    ];
  });

  goldenMatrix('segmented_tabs', (context) {
    final p = context.palette;
    return [
      caption(context, 'two tabs, the first selected'),
      TeamSegmentedTabs(
          labels: const ['English', 'हिन्दी'],
          selectedIndex: 0,
          onChanged: (_) {}),
      caption(context, 'three tabs with counts, the middle one selected'),
      TeamSegmentedTabs(
          labels: const ['Pending', 'Approved', 'Rejected'],
          counts: const ['4', '', '1'],
          selectedIndex: 1,
          onChanged: (_) {}),
      caption(context, 'four tabs (the Feedback list), the third selected'),
      TeamSegmentedTabs(
          labels: const ['All', 'Bug', 'Suggestion', 'Other'],
          selectedIndex: 2,
          onChanged: (_) {}),
      caption(context, 'not expanded: equal to the widest'),
      Center(
        child: TeamSegmentedTabs(
            labels: const ['This week', 'Month'],
            selectedIndex: 1,
            expand: false,
            onChanged: (_) {}),
      ),
      caption(context, 'on the shell (Requests, Approvals headers)'),
      TeamOnShell(
        child: Container(
          padding: const EdgeInsets.all(RvmSpacing.md),
          decoration: BoxDecoration(
              color: p.shell,
              borderRadius: BorderRadius.circular(RvmRadius.summary)),
          child: TeamSegmentedTabs(
              labels: const ['Pending', 'Done'],
              counts: const ['4', '9'],
              selectedIndex: 0,
              onDark: true,
              onChanged: (_) {}),
        ),
      ),
    ];
  });
}
