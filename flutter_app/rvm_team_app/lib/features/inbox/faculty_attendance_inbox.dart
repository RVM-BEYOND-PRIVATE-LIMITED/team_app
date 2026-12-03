import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';

/// The Inbox tab for a teaching role: today's batches to mark.
///
/// rvm-ds@1 template pass (team_app #156, plan step 21; kit team.inbox,
/// its faculty controls C01-C06): the tab's collapsing shell header with the
/// logo and Refresh (C01, C02), then the white work area: the day's summary
/// as a kit row (marked today, this month's share, the remarks pill), "Today's
/// batches" as the h3 with "All batches" as a text button (C04), and the
/// classes as rows in one card, each opening its marking (with "Join" for a
/// class with a Meet link, its own button). No class today: the kit's empty
/// state and "Open all my batches" as the outline pill (C06). The loading
/// blocks and the error with Retry (C03) are the kit's. No fade. A pull waits
/// for the answer.
class FacultyAttendanceInbox extends StatelessWidget {
  const FacultyAttendanceInbox({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocProvider(
      create: (_) => getIt<LoadBloc<FacultyDay>>()..add(const LoadRequested()),
      child: Scaffold(
        backgroundColor: p.bg,
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            TeamCollapsingHeader(
              contentHeight: 124,
              title: 'Mark attendance',
              actions: [
                Builder(
                  builder: (context) => TeamHeaderAction(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Refresh',
                    onPressed: () => context
                        .read<LoadBloc<FacultyDay>>()
                        .add(const LoadRefreshed()),
                  ),
                ),
              ],
              expanded: TeamPageHeader(
                title: 'Mark attendance',
                eyebrow: 'Faculty',
                subtitle:
                    const TeamFitText("Today's batches and student attendance"),
                actions: [
                  const TeamBrandMark(),
                  Builder(
                    builder: (context) => TeamHeaderAction(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Refresh',
                      onPressed: () => context
                          .read<LoadBloc<FacultyDay>>()
                          .add(const LoadRefreshed()),
                    ),
                  ),
                ],
              ),
            ),
          ],
          body: BlocBuilder<LoadBloc<FacultyDay>, LoadState<FacultyDay>>(
            builder: (context, state) {
              final day = state.data;
              if (state.status == LoadStatus.initial ||
                  (state.status == LoadStatus.loading && day == null)) {
                return const AppLoading(label: 'Loading your batches');
              }
              if (state.status == LoadStatus.failure && day == null) {
                return AppError(
                  message:
                      state.failure?.message ?? 'Could not load your batches.',
                  onRetry: () => context
                      .read<LoadBloc<FacultyDay>>()
                      .add(const LoadRefreshed()),
                );
              }
              return _body(context, day);
            },
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, FacultyDay? day) {
    if (day == null) {
      return const AppEmpty(message: 'No batches to mark today.');
    }
    final sessions = day.sessions;
    final bloc = context.read<LoadBloc<FacultyDay>>();
    return RefreshIndicator(
      onRefresh: () => teamRefresh(bloc,
          reload: () => bloc.add(const LoadRefreshed()),
          answered: (s) => s.status != LoadStatus.loading),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // `.body{padding:var(--space-5);gap:var(--space-4)}`.
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamListCard(rows: [
            TeamListRow(
              icon: Icons.fact_check_outlined,
              title: '${day.markedToday} of ${day.sessionsToday} marked today',
              subtitleWidget: _Lines(
                line: 'This month ${day.monthPercentage}% · '
                    '${day.activeStudents} active students',
                pills: [
                  day.pendingRemarks > 0
                      ? TeamPill(
                          label: '${day.pendingRemarks} remarks due',
                          tone: TeamPillTone.warning)
                      : const TeamPill(
                          label: 'On track', tone: TeamPillTone.success),
                ],
              ),
            ),
          ]),
          const SizedBox(height: RvmSpacing.md),
          if (sessions.isNotEmpty) ...[
            TeamSectionHeader(
              title: "Today's batches",
              // C04.
              trailing: TeamTextButton(
                label: 'All batches',
                size: TeamButtonSize.sm,
                onPressed: () => context.push('/work/batches'),
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamListCard(rows: [
              for (final session in sessions) _SessionRow(session: session),
            ]),
          ] else ...[
            const AppEmpty(
              icon: Icons.event_available_outlined,
              message: 'No classes are scheduled for today.',
            ),
            // C06.
            TeamOutlineButton(
              label: 'Open all my batches',
              icon: Icons.menu_book_outlined,
              block: true,
              onPressed: () => context.push('/work/batches'),
            ),
          ],
        ],
      ),
    );
  }
}

/// A row's second line and its pills under it (under the words, not at the
/// row's end, so at large text on a 320 px phone the title keeps the row's
/// width and nothing overflows).
class _Lines extends StatelessWidget {
  const _Lines({this.line, required this.pills});
  final String? line;
  final List<Widget> pills;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (line != null && line!.isNotEmpty)
          TeamFitText(line!,
              style: RvmType.bodySm.copyWith(color: p.textMuted)),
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

/// One class today (team.inbox C01 list), a kit row: the batch, its time,
/// centre and head count, then Covered (grey) and Mark (the orange tint:
/// it needs the teacher) or Marked (the yellow good news) as pills. The row
/// opens the marking; "Join", for a class with a Meet link, is its own text
/// button after it (its own node for screen readers).
class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session});
  final FacultySession session;

  @override
  Widget build(BuildContext context) {
    final time = [
      if (session.startTime != null)
        '${session.startTime}${session.endTime != null ? '–${session.endTime}' : ''}',
      if (session.locationName != null) session.locationName!,
      '${session.students} students',
    ].join(' · ');
    final row = TeamListRow(
      title: session.name.replaceAll('_', ' '),
      subtitleWidget: _Lines(
        line: time,
        pills: [
          if (session.covered)
            const TeamPill(label: 'Covered', tone: TeamPillTone.info),
          TeamPill(
            label: session.marked ? 'Marked' : 'Mark',
            tone: session.marked ? TeamPillTone.success : TeamPillTone.orange,
          ),
        ],
      ),
      onTap: () => _open(context),
    );
    if ((session.meetLink ?? '').isEmpty) return row;
    return Row(
      children: [
        Expanded(child: row),
        const SizedBox(width: RvmSpacing.xs),
        TeamTextButton(
          label: 'Join',
          size: TeamButtonSize.sm,
          onPressed: () => launchUrl(Uri.parse(session.meetLink!),
              mode: LaunchMode.externalApplication),
        ),
      ],
    );
  }

  void _open(BuildContext context) {
    context.push('/work/batch/${session.id}/mark', extra: session.name);
  }
}
