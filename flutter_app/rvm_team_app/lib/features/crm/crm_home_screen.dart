import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../shell/team_tab_scope.dart';
import 'bloc/crm_blocs.dart';
import 'crm_module_access.dart';
import 'crm_performance_home.dart';
import 'crm_quiz_screen.dart';
import 'crm_refresh.dart';
import 'crm_shared.dart';

/// `/crm` — the dialer's home (team_app #51, item 3): Start, Break, today's
/// counts, Auto-dial and Add lead. A call left open is shown first, so a form
/// lost to an app kill can be finished.
///
/// Hand-drawn in rvm-ds@1 (team_app #156, plan step 15; kit team.crm_home):
/// the app bar, then the summary block with the four counts and "Start
/// calling" (the one fade), fixed under the app bar while the work area
/// scrolls (when the block fits, see [_CrmHomeViewState]), then the work
/// area: the open call, the waiting callback, the next leads, Today so far,
/// the punch button when needed, the list card (Auto-dial, Add a lead,
/// Follow-up calendar, My Leads, Calling room for a Team Leader and above),
/// the break button and the masking note. The same screen is the "CRM" tab: there the app bar has no back
/// arrow (the tab cannot pop) and the shell's tab bar stays under it.
///
/// A saved call form reloads the counts (through [CrmRefreshBus]), so they
/// never trail the web CRM.
class CrmHomeScreen extends StatelessWidget {
  const CrmHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = crmRepositoryOrNull();
    if (repository == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sales CRM')),
        body: const AppEmpty(
            message: 'The Sales CRM is not available in this build.',
            icon: Icons.support_agent_outlined),
      );
    }
    return BlocProvider(
      create: (_) => CrmHomeBloc(repository)..add(const CrmHomeLoadRequested()),
      child: const _CrmHomeView(),
    );
  }
}

class _CrmHomeView extends StatefulWidget {
  const _CrmHomeView();

  @override
  State<_CrmHomeView> createState() => _CrmHomeViewState();
}

/// The summary block stays put under the app bar, outside the scrolling
/// work area, as the kit draws it (team.crm_home spec: "so the next action
/// is always in the same place"), while it takes at most
/// [_fixedBlockShare] of the body. When it would take more (a small phone
/// at large text with the keyboard up) it scrolls with the page instead,
/// so the rest of the screen stays reachable.
class _CrmHomeViewState extends State<_CrmHomeView> {
  bool _openedOpenCall = false;

  /// The longest a pull waits for the counts.
  static const _refreshTimeout = Duration(seconds: 20);

  /// The most of the body the summary block may take and stay fixed.
  static const _fixedBlockShare = 0.4;

  /// The summary block's laid-out height; null before its first layout,
  /// when it is drawn at the top of the scrolling page (the same place).
  double? _blockHeight;

  /// The block and the work area move between the page and the fixed
  /// layout with their state: the quiz card and the quiz links do not ask
  /// the server again, a pressed button stays pressed.
  final _blockKey = GlobalKey(debugLabel: 'crm-home-block');
  final _workKey = GlobalKey(debugLabel: 'crm-home-work');

  /// The saved-call signal, so the counts catch up the moment a call form is
  /// saved, not when this screen is next opened.
  CrmRefreshBus? _refreshBus;
  int _seenRevision = 0;

  @override
  void initState() {
    super.initState();
    // The CRM opened: ask for its tab list again (#161), so an entry the
    // server closed or opened since sign-in is right on this screen.
    requestCrmModule();
    _refreshBus = crmRefreshBusOrNull();
    _seenRevision = _refreshBus?.revision ?? 0;
    _refreshBus?.addListener(_onCallSaved);
  }

  @override
  void dispose() {
    _refreshBus?.removeListener(_onCallSaved);
    super.dispose();
  }

  /// A call form was saved while this home is alive under it: reload the
  /// counts, so they match the web CRM at once.
  void _onCallSaved() {
    final bus = _refreshBus;
    if (!mounted || bus == null || bus.revision == _seenRevision) return;
    _seenRevision = bus.revision;
    context.read<CrmHomeBloc>().add(const CrmHomeRefreshed());
  }

  void _measuredBlock(double height) {
    final known = _blockHeight;
    if (known != null && (known - height).abs() < 0.5) return;
    // Measured during layout: applied from the next frame.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _blockHeight = height);
    });
  }

  /// A pull: reload, and end when the counts have answered.
  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<CrmHomeBloc>();
    final answered = bloc.stream
        .firstWhere((s) => !s.loading)
        .then<void>((_) {}, onError: (_) {});
    bloc.add(const CrmHomeRefreshed());
    await answered.timeout(_refreshTimeout, onTimeout: () {});
  }

  /// Back from the CRM: pop the route it was pushed on, else return to the
  /// shell's Home tab, and on a bare `/crm` (a `router.go('/crm')` leaves no
  /// stack) go to `/home`. Without this, the app bar drew no leading arrow and
  /// Android's back closed the whole app.
  void _leave(BuildContext context) {
    final shell = TeamTabScope.maybeOf(context);
    if (shell != null) {
      shell.selectTab('home');
      return;
    }
    if (context.mounted) GoRouter.maybeOf(context)?.go('/home');
  }

  void _back(BuildContext context) {
    // GoRouter's own stack, not Navigator's: a dialog or sheet on top of this
    // screen must not make the CRM think it can pop the shell itself.
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    _leave(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      // As the shell's tab there is nothing to pop; as a pushed route the
      // system back pops it. Only a bare `/crm` needs the redirect home.
      canPop: GoRouter.maybeOf(context)?.canPop() ?? false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _leave(context);
      },
      child: BlocConsumer<CrmHomeBloc, CrmHomeState>(
        listenWhen: (a, b) => a.message != b.message,
        listener: (context, state) {
          final message = state.message;
          if (message != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(message)));
          }
        },
        builder: (context, state) {
          final home = state.home;
          if (home == null && state.failure == null) {
            // The kit's loading state: the app bar over grey blocks.
            return Scaffold(
              backgroundColor: p.bg,
              appBar: _bar(context),
              body: const AppLoading(label: 'Loading the CRM…'),
            );
          }
          if (state.failure != null && home == null) {
            return Scaffold(
              backgroundColor: p.bg,
              appBar: _bar(context),
              body: crmFailure(state.failure,
                  onRetry: () => context
                      .read<CrmHomeBloc>()
                      .add(const CrmHomeRefreshed())),
            );
          }
          final open = home?.openCall;
          if (open != null && !_openedOpenCall) {
            _openedOpenCall = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                context.push('/crm/lead/${open.leadId}/dispose'
                    '?callId=${open.callId}&origin=dialer');
              }
            });
          }
          final onBreak = home?.onBreak ?? false;
          final missed = home?.missed ?? 0;
          // The summary block (pack 01 team.crm_home): the real counts the
          // API sends (Due today, Missed, Callbacks, New leads), "Start
          // calling" as the one orange fade, and the break pill inside the
          // block. The callback card, queue and "Today so far" are drawn
          // below only when the home reply carries them.
          final block = TeamMeasureHeight(
            key: _blockKey,
            onHeight: _measuredBlock,
            child: TeamSummaryBlock(
              children: [
                TeamStatRow(stats: [
                  TeamStat(
                    value: '${home?.followupsDueToday ?? 0}',
                    label: 'Due today',
                    onTap: () => context.push('/crm/leads?bucket=follow_up'),
                  ),
                  TeamStat(
                    value: '$missed',
                    label: 'Missed',
                    danger: missed > 0,
                    onTap: () => context.push('/crm/leads?bucket=follow_up'),
                  ),
                  TeamStat(
                    value: '${home?.callbacksWaiting ?? 0}',
                    label: 'Callbacks',
                    onTap: () => context.push('/crm/leads?bucket=uncontacted'),
                  ),
                  TeamStat(
                    value: '${home?.newLeads ?? 0}',
                    label: 'New leads',
                    onTap: () => context.push('/crm/leads?bucket=uncontacted'),
                  ),
                ]),
                TeamFadeButton(
                  label: 'Start calling',
                  icon: Icons.play_arrow_rounded,
                  size: TeamButtonSize.xl,
                  block: true,
                  onPressed: state.busy
                      ? null
                      : () => _startNext(context, bucket: null),
                ),
                // C06: the dark pill inside the block, its label following
                // the break.
                TeamOutlineButton(
                  label: onBreak ? 'End break' : 'Take a break',
                  icon:
                      onBreak ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  block: true,
                  onPressed: state.busy
                      ? null
                      : () => context
                          .read<CrmHomeBloc>()
                          .add(CrmBreakToggled(!onBreak)),
                ),
              ],
            ),
          );
          final work = Padding(
            key: _workKey,
            // `.body{padding:var(--space-5);gap:var(--space-4)}`.
            padding: const EdgeInsets.all(RvmSpacing.s5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (open != null) ...[
                  _FinishCallCard(
                    open: open,
                    onTap: () => context.push('/crm/lead/${open.leadId}/dispose'
                        '?callId=${open.callId}&origin=dialer'),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if (home?.access?.needsPunch == true) ...[
                  TeamOutlineButton(
                    label: 'Go to punch in',
                    icon: Icons.login_rounded,
                    block: true,
                    onPressed: () => context.push('/me/punch'),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                if ((home?.callbacks ?? const <CrmCallback>[]).isNotEmpty) ...[
                  for (final callback
                      in home!.callbacks.take(1))
                    Padding(
                      padding: const EdgeInsets.only(bottom: RvmSpacing.sm),
                      child: CrmNoteCard(
                        icon: Icons.phone_callback_outlined,
                        title: 'Call back now',
                        subtitle:
                            '${callback.leadName} · ${callback.reason}',
                        onTap: () => startCrmCallOrFinishOpen(context,
                            leadId: callback.leadId,
                            openCall: open,
                            origin: 'callback'),
                      ),
                    ),
                  const SizedBox(height: RvmSpacing.xs),
                ],
                if ((home?.queue ?? const <CrmLeadSummary>[]).isNotEmpty) ...[
                  const TeamSectionHeader(title: 'Next in your queue'),
                  const SizedBox(height: RvmSpacing.sm),
                  for (final lead in home!.queue.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: RvmSpacing.s3),
                      child: CrmLeadTile(
                        lead: lead,
                        onTap: () => context.push('/crm/lead/${lead.id}'),
                        onCall: () => startCrmCallOrFinishOpen(context,
                            leadId: lead.id,
                            lead: lead,
                            openCall: open,
                            origin: 'dialer'),
                      ),
                    ),
                  const SizedBox(height: RvmSpacing.xs),
                ],
                if (home?.today != null) ...[
                  const TeamSectionHeader(title: 'Today so far'),
                  const SizedBox(height: RvmSpacing.sm),
                  TeamCard(
                    child: TeamStatRow(stats: [
                      TeamStat(
                          value: '${home!.today!.calls}',
                          label: 'Calls'),
                      TeamStat(
                          value: '${home.today!.connected}',
                          label: 'Connected'),
                      TeamStat(
                          value: '${(home.today!.avgFormSeconds / 60).round()}m',
                          label: 'Avg form'),
                      TeamStat(
                          value: '${home.today!.converted}',
                          label: 'Converted'),
                    ]),
                  ),
                  const SizedBox(height: RvmSpacing.md),
                ],
                // #159: the caller's numbers under the dialer block, only when
                // the server has them; hides itself otherwise.
                const CrmPerformanceCards(),
                // Added after the design's inventory: the kit's look,
                // flagged "needs design" (plan 5.3).
                CrmQuizCard(hasOpenCall: open != null),
                TeamListCard(rows: [
                  TeamListRow(
                    icon: Icons.autorenew_rounded,
                    title: 'Auto-dial',
                    subtitle:
                        'After saving a form, open the next lead at once.',
                    trailing: Switch(
                      value: state.autoDial,
                      onChanged: (on) => context
                          .read<CrmHomeBloc>()
                          .add(CrmAutoDialToggled(on)),
                    ),
                    onTap: () => context
                        .read<CrmHomeBloc>()
                        .add(CrmAutoDialToggled(!state.autoDial)),
                  ),
                  TeamListRow(
                    icon: Icons.add_rounded,
                    title: 'Add a lead',
                    subtitle: 'Walk-in, enquiry or a reference',
                    onTap: () => context.push('/crm/add'),
                  ),
                  TeamListRow(
                    icon: Icons.calendar_month_outlined,
                    title: 'Follow-up calendar',
                    subtitle:
                        '${home?.followupsDueToday ?? 0} today · $missed missed',
                    onTap: () => context.push('/crm/calendar'),
                  ),
                  TeamListRow(
                    icon: Icons.people_outline,
                    title: 'My leads',
                    subtitle: 'Your leads in five buckets',
                    onTap: () => context.push('/crm/leads'),
                  ),
                  if (home?.level != null && home!.level != 'counsellor')
                    TeamListRow(
                      icon: Icons.phone_in_talk_outlined,
                      title: 'Calling room',
                      subtitle: 'Who is calling, live calls and callbacks',
                      onTap: () => context.push('/crm/team'),
                    ),
                  // N06: the pack's Knowledge base row; the route exists and
                  // its screen says so when the sheet is not set up.
                  TeamListRow(
                    icon: Icons.menu_book_outlined,
                    title: 'Knowledge base',
                    subtitle: "Course points, today's fee sheet, new rules",
                    onTap: () => context.push('/crm/knowledge-base'),
                  ),
                  // The quiz/performance/training rows are real tabs; the
                  // Knowledge Base link inside is off so the row above is not
                  // drawn twice.
                  const CrmQuizLinks(includeKnowledgeBase: false),
                ]),
                const SizedBox(height: RvmSpacing.md),
                Text(
                  'Numbers stay masked until you tap Call. The server decides '
                  'who gets the next lead and when you may call.',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          );
          return Scaffold(
            backgroundColor: p.bg,
            appBar: _bar(context, onBreak: home?.onBreak ?? false),
            body: LayoutBuilder(builder: (context, box) {
              final measured = _blockHeight;
              final fixed = measured != null &&
                  measured <= box.maxHeight * _fixedBlockShare;
              Widget page(List<Widget> children) => RefreshIndicator(
                    onRefresh: () => _refresh(context),
                    child: ListView(
                      // A pull works however short the page is.
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      children: children,
                    ),
                  );
              if (!fixed) return page([block, work]);
              // The block above the scrolling work area; the pull's
              // indicator comes from under it.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  block,
                  Expanded(child: page([work])),
                ],
              );
            }),
          );
        },
      ),
    );
  }

  /// The app bar (pack 01 team.crm_home): "Sales CRM", the shift pill and
  /// Find by number. A successful home read means the caller is on shift
  /// (the API locks the dialer outside it); the pill follows the one shift
  /// state the home sends, the break. My Leads and Add a lead live in the
  /// list card, as the pack draws them.
  AppBar _bar(BuildContext context, {bool onBreak = false}) {
    // A tab has no route to go back to (the shell's own back returns to Home),
    // so its app bar keeps no arrow, as before. A `/crm` opened as a route —
    // pushed, or bare after `go('/crm')` replaced the stack — gets an explicit
    // arrow, because Flutter's automatic one is absent there and Android's
    // back would close the whole app.
    final onTab = TeamTabScope.maybeOf(context) != null;
    return AppBar(
      leading: onTab ? null : BackButton(onPressed: () => _back(context)),
      // The bar is a fixed 56; at large text the title and the shift pill keep
      // a readable size instead of overflowing the row (#156 review).
      title: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: const Text('Sales CRM'),
      ),
      actions: [
        Center(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: TeamHeaderPill(
              label: onBreak ? 'On a break' : 'On shift',
              good: !onBreak,
            ),
          ),
        ),
        const SizedBox(width: RvmSpacing.sm),
        IconButton(
          tooltip: 'Find by number',
          onPressed: () => findCrmLeadByNumber(context),
          icon: const Icon(Icons.search_rounded),
        ),
      ],
    );
  }

  Future<void> _startNext(BuildContext context, {CrmBucket? bucket}) async {
    try {
      final autoDial = context.read<CrmHomeBloc>().state.autoDial;
      final next =
          await crmRepository().next(bucket: bucket, autoDial: autoDial);
      if (!context.mounted) return;
      if (next.reason == 'disposition_pending') {
        final opened = await finishOpenCrmCall(context, origin: 'dialer');
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Finish the open call's form first.")));
        }
        return;
      }
      final lead = next.lead;
      if (lead == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No lead is waiting for you right now.')));
        return;
      }
      await startCrmCall(context,
          leadId: lead.id,
          lead: lead.summary,
          altPhoneMasked: lead.altPhoneMasked,
          properties: lead.properties,
          whatsappOptOut: lead.whatsappOptOut,
          origin: bucket == null ? 'dialer' : 'dialer',
          autoDial: autoDial);
    } on BadResponseFailure catch (failure) {
      if (!context.mounted) return;
      if (failure.code == 'DISPOSITION_PENDING') {
        final opened = await finishOpenCrmCall(context, origin: 'dialer');
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Finish the open call's form first.")));
        }
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } on Failure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start the call. Try again.')));
    }
  }
}

/// C01 (design.html `.card.note`): the highlight card, only while a call's
/// form is still open: a 40 px dark icon box with the phone, "Finish this
/// call" over the lead's name, the chevron.
class _FinishCallCard extends StatelessWidget {
  const _FinishCallCard({required this.open, required this.onTap});

  final CrmOpenCall open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CrmNoteCard(
        icon: Icons.call_outlined,
        title: 'Finish this call',
        subtitle: open.leadName,
        onTap: onTap,
      );
}
