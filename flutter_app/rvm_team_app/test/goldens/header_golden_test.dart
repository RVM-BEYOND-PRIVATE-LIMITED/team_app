// team_app #156, build plan step 9: the header chrome (components.html
// `app-bar`, `summary-block`; the hand-drawn team.home, team.crm_home and
// team.crm_lead `.hero`) in the #156 matrix (golden_matrix.dart): a pushed
// page header, a tab header at rest and collapsed into the app bar, the
// stats-and-action summary block, and the summary block with an avatar,
// pills and the danger-on-shell line. Words in [brackets] stand for data,
// as in the kit; the rest are the app's or the kit's own.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:rvm_team_app/widgets/team_header.dart';
import 'package:rvm_team_app/widgets/team_kit.dart';

import 'golden_matrix.dart';

void main() {
  goldenMatrix('header', (context) {
    void go() {}
    final p = context.palette;
    return [
      caption(context, 'page header: back, eyebrow, title, subtitle, action'),
      Navigator(
        onGenerateInitialRoutes: (_, __) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox()),
          MaterialPageRoute<void>(
            builder: (_) => TeamPageHeader(
              title: 'Attendance correction',
              eyebrow: 'Requests',
              subtitle: const Text('Pick the day and say what went wrong'),
              actions: [
                TeamHeaderAction(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Refresh',
                    onPressed: go),
              ],
            ),
          ),
        ],
      ),
      caption(context,
          'tab header, the logo and three actions (Wall staff): stacked'),
      TeamPageHeader(
        title: 'Wall',
        subtitle: const Text('Company feed, praise and announcements'),
        actions: [
          const TeamBrandMark(),
          for (final (icon, tip) in [
            (Icons.shield_outlined, 'Wall desk'),
            (Icons.tune_rounded, 'Settings'),
            (Icons.refresh_rounded, 'Refresh'),
          ])
            TeamHeaderAction(icon: icon, tooltip: tip, onPressed: go),
        ],
      ),
      caption(context, 'tab header at rest (team.home)'),
      _Tab(offset: 0, p: p),
      caption(context, 'the same, collapsed into the app bar'),
      _Tab(offset: 400, p: p),
      caption(context, 'collapsed with four actions: the logo gives way'),
      _Tab(offset: 400, p: p, extraActions: 3),
      caption(context, 'summary block: stats and action (team.crm_home)'),
      TeamSummaryBlock(children: [
        TeamStatRow(stats: [
          TeamStat(value: '14', label: 'Due today', onTap: go),
          TeamStat(value: '3', label: 'Missed', danger: true, onTap: go),
          TeamStat(value: '27', label: 'Callbacks', onTap: go),
        ]),
        TeamFadeButton(
            label: 'Start calling',
            icon: Icons.call_rounded,
            size: TeamButtonSize.xl,
            block: true,
            onPressed: go),
      ]),
      caption(context, 'summary block: a lead (team.crm_lead)'),
      TeamSummaryBlock(children: [
        Row(children: [
          const TeamAvatar(name: 'Rohit Kumar', size: 48, twoInitials: true),
          const SizedBox(width: RvmSpacing.sm),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('[Lead name]',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RvmType.h1.copyWith(color: p.onShell)),
              Text('98XXXXXX41 · [source]',
                  style: RvmType.mono.copyWith(color: p.shellMuted)),
            ]),
          ),
        ]),
        const Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              TeamHeaderPill(label: 'In progress'),
              TeamHeaderPill(label: 'On shift', good: true),
            ]),
        Text('Follow-up [when]',
            style: RvmType.bodySm
                .copyWith(color: p.dangerOnShell, fontWeight: FontWeight.w700)),
        TeamFadeButton(
            label: 'Call',
            icon: Icons.call_rounded,
            size: TeamButtonSize.xl,
            block: true,
            onPressed: go),
      ]),
    ];
  });
}

/// A tab screen's collapsing header over a list, scrolled to [offset].
class _Tab extends StatelessWidget {
  const _Tab({required this.offset, required this.p, this.extraActions = 0});

  final double offset;
  final RvmPalette p;

  /// More actions in the app bar (Wall's desk, settings, refresh).
  final int extraActions;

  @override
  Widget build(BuildContext context) {
    final bell = TeamHeaderAction(
        icon: Icons.notifications_none_rounded,
        tooltip: 'Notifications',
        badge: true,
        onPressed: () {});
    // Room for the header as it grows with the text size.
    return SizedBox(
      height: 220 * MediaQuery.textScalerOf(context).scale(1),
      child: CustomScrollView(
        controller: ScrollController(initialScrollOffset: offset),
        slivers: [
          TeamCollapsingHeader(
            title: '[Employee name]',
            contentHeight: 156,
            actions: [
              for (final icon in [
                Icons.shield_outlined,
                Icons.tune_rounded,
                Icons.refresh_rounded,
              ].take(extraActions))
                TeamHeaderAction(icon: icon, onPressed: () {}),
              bell,
            ],
            // team.home's hero, built from the kit pieces: the logo and the
            // bell on top, then the avatar, the name, the role pill and the
            // centre (design.html `.hero`).
            expanded: TeamSummaryBlock(
              safeTop: true,
              children: [
                Row(children: [
                  const TeamBrandMark(),
                  const Spacer(),
                  bell,
                ]),
                Row(children: [
                  const TeamAvatar(
                      name: 'Neha Sharma', size: 48, twoInitials: true),
                  const SizedBox(width: RvmSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('[Employee name]',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RvmType.h2.copyWith(color: p.onShell)),
                        const SizedBox(height: RvmSpacing.xs),
                        Wrap(
                          spacing: RvmSpacing.sm,
                          runSpacing: RvmSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const TeamHeaderPill(label: 'SALES EXECUTIVE'),
                            Text('[Centre]',
                                style: RvmType.caption
                                    .copyWith(color: p.shellMuted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ]),
              ],
            ),
          ),
          SliverList.builder(
            itemCount: 20,
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.fromLTRB(0, RvmSpacing.sm, 0, 0),
              child: TeamCard(child: Text('Card ${i + 1}')),
            ),
          ),
        ],
      ),
    );
  }
}
