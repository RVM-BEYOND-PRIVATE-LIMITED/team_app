import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/team_today_bloc.dart';
import 'colleague_profile_sheet.dart';

/// E6/H4: Team today, off this week, the reporting chain, peers, reports, department, and the
/// colleague directory (E2/E8/E11). Backend: `/api/ess/team/*`, `/api/ess/me/org`,
/// `/api/ess/directory` (Phase 1E, live).
///
/// rvm-ds@1 template pass (team_app #156, plan step 21; kit team.my_team, 7
/// controls): the tab's collapsing shell header with the logo and Search
/// colleagues (C01, C02), then the white work area in sections, each title
/// the kit's h3: Team today (the filter chips, the people as rows in one
/// card, where each is today as a pill), Off this week (rows), Hierarchy
/// (the tree in one card, "Collapse all" / "Expand all" as a text button,
/// C03 / C04; each branch's tonal 48 px expand button, C05; each person a
/// row opening the colleague's sheet, C06; "You" at the foot of a reporting
/// chain, C07). Grey skeleton rows while a section loads (no spinner). No
/// fade. A pull waits for all three answers.
class MyTeamScreen extends StatelessWidget {
  const MyTeamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PhotoLinkRefresher(
      onRefresh: () {
        getIt<TeamTodayBloc>().add(const TeamTodayLoadRequested());
        getIt<LoadBloc<OrgView>>().add(const LoadRefreshed());
        getIt<LoadBloc<TeamOffWeek>>().add(const LoadRefreshed());
      },
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
              create: (_) =>
                  getIt<TeamTodayBloc>()..add(const TeamTodayLoadRequested())),
          BlocProvider(
              create: (_) =>
                  getIt<LoadBloc<OrgView>>()..add(const LoadRequested())),
          BlocProvider(
              create: (_) =>
                  getIt<LoadBloc<TeamOffWeek>>()..add(const LoadRequested())),
        ],
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: context.palette.bg,
            body: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                TeamCollapsingHeader(
                  contentHeight: 116,
                  title: 'My Team',
                  actions: [
                    Builder(
                      builder: (context) => TeamHeaderAction(
                        icon: Icons.search_rounded,
                        tooltip: 'Search colleagues',
                        onPressed: () => context.push('/team/directory'),
                      ),
                    ),
                  ],
                  expanded: TeamPageHeader(
                    title: 'My Team',
                    subtitle: const TeamFitText('Reporting chain'),
                    actions: [
                      const TeamBrandMark(),
                      Builder(
                        builder: (context) => TeamHeaderAction(
                          icon: Icons.search_rounded,
                          tooltip: 'Search colleagues',
                          onPressed: () => context.push('/team/directory'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              body: RefreshIndicator(
                onRefresh: () => _refresh(context),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // `.body{padding:var(--space-5)}`.
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  children: const [
                    _TeamTodayCard(),
                    SizedBox(height: RvmSpacing.lg),
                    _OffThisWeekCard(),
                    SizedBox(height: RvmSpacing.lg),
                    _OrgCardSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A pull: reload the three sections, and end when all three answered.
  Future<void> _refresh(BuildContext context) {
    final today = context.read<TeamTodayBloc>();
    final org = context.read<LoadBloc<OrgView>>();
    final off = context.read<LoadBloc<TeamOffWeek>>();
    bool todayAnswered(TeamTodayState s) =>
        s.status != LoadStatus.loading && s.status != LoadStatus.initial;
    bool answered<T>(LoadState<T> s) =>
        s.status != LoadStatus.loading && s.status != LoadStatus.initial;
    return Future.wait([
      teamRefresh(today,
          reload: () => today.add(const TeamTodayLoadRequested()),
          answered: todayAnswered),
      teamRefresh(org,
          reload: () => org.add(const LoadRefreshed()), answered: answered),
      teamRefresh(off,
          reload: () => off.add(const LoadRefreshed()), answered: answered),
    ]);
  }
}

class _TeamTodayCard extends StatelessWidget {
  const _TeamTodayCard();

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Team today',
      child: BlocBuilder<TeamTodayBloc, TeamTodayState>(
        builder: (context, state) {
          if (state.status == LoadStatus.loading ||
              state.status == LoadStatus.initial) {
            return const _Loading(rows: 3);
          }
          if (state.status == LoadStatus.failure) {
            return _Note(state.failure?.message ?? 'Could not load your team.',
                error: true);
          }
          final data = state.data!;
          if (!data.hasRoster) {
            return const _Note(
                'No direct reports or branch roster for your login.');
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // components.html `chip` filters (the chip theme): 36 high,
              // the selected one the dark fill.
              Wrap(
                spacing: RvmSpacing.sm,
                runSpacing: RvmSpacing.sm,
                children: [
                  _FilterChip(
                      label: 'All ${data.all}',
                      selected: state.filter == 'all',
                      value: 'all'),
                  _FilterChip(
                      label: 'Not in ${data.notIn}',
                      selected: state.filter == 'not_in',
                      value: 'not_in'),
                  _FilterChip(
                      label: 'Late ${data.late}',
                      selected: state.filter == 'late',
                      value: 'late'),
                  _FilterChip(
                      label: 'On leave ${data.onLeave}',
                      selected: state.filter == 'on_leave',
                      value: 'on_leave'),
                ],
              ),
              const SizedBox(height: RvmSpacing.s3),
              if (data.people.isEmpty)
                const _Note('Nobody in this filter.')
              else
                TeamListCard(rows: [
                  for (final p in data.people) _TeamRow(person: p),
                ]),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(
      {required this.label, required this.selected, required this.value});
  final String label;
  final bool selected;
  final String value;
  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) =>
            context.read<TeamTodayBloc>().add(TeamTodayFiltered(value)),
      );
}

/// A colleague today: a kit row (the photo or initials, the name, the job
/// role) with where they are as a pill under the words ("Late" in crimson
/// when late), opening their sheet.
class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.person});
  final TeamPerson person;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = person.late
        ? ('Late', TeamPillTone.danger)
        : teamTodayLook(person.state);
    return TeamListRow(
      onTap: () => showColleagueProfile(context, person.card),
      leading: _Avatar(
        name: person.card.fullName,
        photoUrl: person.card.photoUrl,
        photoCacheKey: person.card.photoCacheKey,
      ),
      title: person.card.fullName,
      subtitleWidget: _Lines(
        line: person.card.designation ?? 'Job role not recorded',
        pills: [TeamPill(label: label, tone: tone)],
      ),
    );
  }
}

class _OffThisWeekCard extends StatelessWidget {
  const _OffThisWeekCard();

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: 'Off this week',
      child: BlocBuilder<LoadBloc<TeamOffWeek>, LoadState<TeamOffWeek>>(
        builder: (context, state) {
          if (state.status == LoadStatus.loading ||
              state.status == LoadStatus.initial) {
            return const _Loading(rows: 2);
          }
          if (state.status == LoadStatus.failure) {
            return _Note(state.failure?.message ?? 'Could not load.',
                error: true);
          }
          final data = state.data;
          if (data == null || data.scope == null || data.people.isEmpty) {
            return const _Note('Nobody is on leave this week.');
          }
          return TeamListCard(rows: [
            for (final p in data.people)
              TeamListRow(
                onTap: () => showColleagueProfile(context, p.card),
                leading: _Avatar(
                  name: p.card.fullName,
                  photoUrl: p.card.photoUrl,
                  photoCacheKey: p.card.photoCacheKey,
                ),
                title: p.card.fullName,
                subtitle: p.days.join(', '),
              ),
          ]);
        },
      ),
    );
  }
}

class _OrgCardSection extends StatelessWidget {
  const _OrgCardSection();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LoadBloc<OrgView>, LoadState<OrgView>>(
      builder: (context, state) {
        if (state.status == LoadStatus.loading ||
            state.status == LoadStatus.initial) {
          return const _Panel(title: 'Hierarchy', child: _Loading(rows: 3));
        }
        if (state.status == LoadStatus.failure) {
          return _Panel(
              title: 'Hierarchy',
              child: _Note(state.failure?.message ?? 'Could not load.',
                  error: true));
        }
        final org = state.data!;
        if (org.tree.isNotEmpty) {
          return _OrgTree(roots: org.tree);
        }
        if (org.managerChain.isNotEmpty) {
          return _ReportingTree(chain: org.managerChain);
        }
        return const _Panel(
            title: 'Hierarchy',
            child: _Note('No reporting hierarchy is recorded for your login.'));
      },
    );
  }
}

/// "Collapse all" / "Expand all" (C03, C04), the text button at the end of
/// the Hierarchy heading.
class _AllToggle extends StatelessWidget {
  const _AllToggle({required this.allOpen, required this.onPressed});
  final bool allOpen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TeamTextButton(
        label: allOpen ? 'Collapse all' : 'Expand all',
        size: TeamButtonSize.sm,
        onPressed: onPressed,
      );
}

/// A branch's expand / collapse (C05): the kit's tonal icon button, 48
/// round, the chevron in the text colour (`.iconbtn.tonal`; on the grey
/// card its fill is surface-2 so it shows).
class _ExpandButton extends StatelessWidget {
  const _ExpandButton({required this.expanded, required this.onPressed});
  final bool expanded;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      tooltip: expanded ? 'Collapse' : 'Expand',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: p.surface2,
        foregroundColor: p.text,
        minimumSize: const Size.square(RvmSize.tapMin),
        fixedSize: const Size.square(RvmSize.tapMin),
      ),
      icon: Icon(
        expanded
            ? Icons.keyboard_arrow_up_rounded
            : Icons.keyboard_arrow_down_rounded,
        size: RvmSize.iconMd,
      ),
    );
  }
}

class _OrgTree extends StatefulWidget {
  const _OrgTree({required this.roots});
  final List<OrgNode> roots;

  @override
  State<_OrgTree> createState() => _OrgTreeState();
}

class _OrgTreeState extends State<_OrgTree> {
  final Set<String> _collapsed = {};

  Iterable<String> _allIds(List<OrgNode> nodes) sync* {
    for (final node in nodes) {
      yield node.card.id;
      yield* _allIds(node.children);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allOpen = _collapsed.isEmpty;
    return _Panel(
      title: 'Hierarchy',
      trailing: _AllToggle(
        allOpen: allOpen,
        onPressed: () => setState(() {
          if (allOpen) {
            _collapsed.addAll(_allIds(widget.roots));
          } else {
            _collapsed.clear();
          }
        }),
      ),
      child: TeamCard(
        tight: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final root in widget.roots) _node(root)],
        ),
      ),
    );
  }

  Widget _node(OrgNode node) {
    final p = context.palette;
    final hasChildren = node.children.isNotEmpty;
    final expanded = !_collapsed.contains(node.card.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PersonRow(
          card: node.card,
          isMe: node.isMe,
          trailing: hasChildren
              ? _ExpandButton(
                  expanded: expanded,
                  onPressed: () => setState(() {
                    final id = node.card.id;
                    if (!_collapsed.remove(id)) _collapsed.add(id);
                  }),
                )
              : null,
        ),
        if (hasChildren && expanded)
          Padding(
            // Under the avatar's middle.
            padding: const EdgeInsets.only(left: 19),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: p.border, width: 1.5)),
              ),
              child: Padding(
                padding: const EdgeInsets.only(left: RvmSpacing.s3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final child in node.children) _node(child),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Fallback when the backend cannot yet send the full tree: the upward
/// reporting chain, top-down, with the viewer at the bottom.
class _ReportingTree extends StatefulWidget {
  const _ReportingTree({required this.chain});
  final List<OrgCard> chain;

  @override
  State<_ReportingTree> createState() => _ReportingTreeState();
}

class _ReportingTreeState extends State<_ReportingTree> {
  final Set<String> _collapsed = {};

  bool _visible(int index, List<OrgCard> topDown) {
    for (var i = 0; i < index; i++) {
      if (_collapsed.contains(topDown[i].id)) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final topDown = widget.chain.reversed.toList(growable: false);
    final allOpen = _collapsed.isEmpty;
    return _Panel(
      title: 'Hierarchy',
      trailing: _AllToggle(
        allOpen: allOpen,
        onPressed: () => setState(() {
          if (allOpen) {
            _collapsed.addAll(topDown.map((p) => p.id));
          } else {
            _collapsed.clear();
          }
        }),
      ),
      child: TeamCard(
        tight: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < topDown.length; i++)
              if (_visible(i, topDown))
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : RvmSpacing.s3),
                  child: _PersonRow(
                    card: topDown[i],
                    trailing: i < topDown.length - 1
                        ? _ExpandButton(
                            expanded: !_collapsed.contains(topDown[i].id),
                            onPressed: () => setState(() {
                              final id = topDown[i].id;
                              if (!_collapsed.remove(id)) _collapsed.add(id);
                            }),
                          )
                        : null,
                  ),
                ),
            // C07: you, at the foot of the chain.
            if (_visible(topDown.length, topDown))
              Padding(
                padding: const EdgeInsets.only(left: RvmSpacing.s3),
                child: TeamListRow(
                  onTap: () => context.push('/me/profile'),
                  icon: Icons.person_outline_rounded,
                  title: 'You',
                  subtitle: 'Your position in this chain',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A person in the hierarchy (C06), a kit row: the photo or initials, the
/// name with "You" (grey) and "Notice" (the yellow outline: a warning) as
/// pills, the job role; it opens the colleague's sheet. [trailing] (the
/// expand button) is its own button beside the row.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.card, this.trailing, this.isMe = false});
  final OrgCard card;
  final Widget? trailing;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final row = TeamListRow(
      onTap: () => showColleagueProfile(context, card),
      trailing: const SizedBox.shrink(),
      leading: _Avatar(
        name: card.fullName,
        photoUrl: card.photoUrl,
        photoCacheKey: card.photoCacheKey,
      ),
      title: card.fullName,
      subtitleWidget: _Lines(
        line: card.designation ?? 'Job role not recorded',
        pills: [
          if (isMe) const TeamPill(label: 'You'),
          if (card.noticePeriod)
            const TeamPill(label: 'Notice', tone: TeamPillTone.warning),
        ],
      ),
    );
    if (trailing == null) return row;
    return Row(
      children: [
        Expanded(child: row),
        const SizedBox(width: RvmSpacing.sm),
        trailing!,
      ],
    );
  }
}

/// A colleague's photo or initials in a row: the kit's 40 px row lead
/// (`.row .ic`).
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.photoUrl, this.photoCacheKey});
  final String name;
  final String? photoUrl;
  final String? photoCacheKey;
  @override
  Widget build(BuildContext context) {
    return TeamAvatar(
      name: name,
      photoUrl: photoUrl,
      photoCacheKey: photoCacheKey,
      size: 40,
    );
  }
}

/// Where a colleague is today, as the pill shows it: its words and its kit
/// pill. The fill tells the states apart (since rvm-ds@1 good and warning
/// text are the text colour, so In, Done and On leave had become one
/// colour; colour meanings still to confirm, build plan section 10
/// question 1): in is good news (yellow tint), on leave the yellow outline,
/// not in crimson, the rest grey.
(String, TeamPillTone) teamTodayLook(String state) => switch (state) {
      'in' => ('In', TeamPillTone.success),
      'done' => ('Done', TeamPillTone.neutral),
      'on_leave' => ('On leave', TeamPillTone.warning),
      'week_off' => ('Week off', TeamPillTone.info),
      'holiday' => ('Holiday', TeamPillTone.info),
      _ => ('Not in', TeamPillTone.danger),
    };

/// A row's second line with its pills under it (under the words, not at
/// the row's end, so at large text on a 320 px phone the name keeps the
/// row's width and nothing overflows).
class _Lines extends StatelessWidget {
  const _Lines({required this.line, required this.pills});
  final String line;
  final List<Widget> pills;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TeamFitText(line, style: RvmType.bodySm.copyWith(color: p.textMuted)),
        if (pills.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.xs),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.xs,
            children: pills,
          ),
        ],
      ],
    );
  }
}

/// A section's one line of words: the empty note in the muted colour, or
/// the reason it could not load in crimson (an error).
class _Note extends StatelessWidget {
  const _Note(this.text, {this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Text(text,
        style: RvmType.bodySm.copyWith(color: error ? p.danger : p.textMuted));
  }
}

/// A section loading: grey skeleton rows in a card (components.html
/// `state` loading), never a spinner.
class _Loading extends StatelessWidget {
  const _Loading({required this.rows});
  final int rows;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        label: 'Loading',
        child: TeamSkeletonList(rows: rows),
      );
}

/// A section of this screen: its title as the kit's h3 (`.sect`, with an
/// optional [trailing] text button), 12 above its content.
class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: TeamSectionHeader(title: title, trailing: trailing),
        ),
        const SizedBox(height: RvmSpacing.s3),
        child,
      ],
    );
  }
}
