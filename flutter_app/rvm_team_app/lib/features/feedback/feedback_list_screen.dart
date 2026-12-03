import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';

/// The super admins' in-app feedback list (#153, backend #151).
///
/// rvm-ds@1, applied from the tokens (team_app #156, plan step 30): this
/// screen was added after the CEO's inventory and has no kit drawing, so it
/// is flagged "needs design". The shell header, the segmented filter, the
/// kit cards and pills (bug = bad, suggestion = good news, other =
/// information) carry the look; the real strings, paging and handlers stay
/// as they were. Loading is grey skeleton blocks, never a spinner.
class FeedbackListScreen extends StatefulWidget {
  const FeedbackListScreen({super.key});

  @override
  State<FeedbackListScreen> createState() => _FeedbackListScreenState();
}

class _FeedbackListScreenState extends State<FeedbackListScreen> {
  final _scroll = ScrollController();
  final List<AppFeedbackEntry> _items = [];
  AppFeedbackKind? _kind;
  String? _next;
  bool _loading = true;
  bool _loadingMore = false;
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || _loadingMore || _next == null) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
      _load();
    }
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _failure = null;
        _items.clear();
        _next = null;
      });
    } else {
      if (_loadingMore || _next == null) return;
      setState(() => _loadingMore = true);
    }
    try {
      final page = await getIt<EssRepository>()
          .feedbackPage(kind: _kind, before: reset ? null : _next);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _next = page.nextBefore;
      });
    } on Failure catch (failure) {
      if (mounted) setState(() => _failure = failure);
    } catch (_) {
      if (mounted) setState(() => _failure = const UnknownFailure());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _select(AppFeedbackKind? kind) {
    if (kind == _kind) return;
    setState(() => _kind = kind);
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The header and the filter scroll with the list: a fixed header over a
    // 320 x 568 phone at text x3 leaves no room once the keyboard is up
    // (#156), and a shell header may scroll away like the hand-drawn pages.
    return Scaffold(
      backgroundColor: p.bg,
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: TeamPageHeader(
                title: 'App feedback',
                subtitle: const Text('Bugs and suggestions from staff'),
                actions: [
                  TeamHeaderAction(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Refresh',
                    onPressed: () => _load(reset: true),
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  RvmSpacing.s5,
                  RvmSpacing.s3,
                  RvmSpacing.s5,
                  0,
                ),
                child: TeamSegmentedTabs(
                  labels: const ['All', 'Bug', 'Suggestion', 'Other'],
                  selectedIndex: _kind == null ? 0 : _kind!.index + 1,
                  onChanged: (i) => _select(
                    i == 0 ? null : AppFeedbackKind.values[i - 1],
                  ),
                ),
              ),
            ),
            ..._body(context),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    if (_loading && _items.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 360,
            child: AppLoading(label: 'Loading feedback…'),
          ),
        ),
      ];
    }
    if (_failure != null && _items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 360,
            child: AppError(
              message: _failure!.message,
              onRetry: () => _load(reset: true),
            ),
          ),
        ),
      ];
    }
    if (_items.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: SizedBox(
            height: 360,
            child: AppEmpty(
              icon: Icons.feedback_outlined,
              message: 'No feedback yet.',
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        sliver: SliverList.separated(
          itemCount: _items.length + (_loadingMore ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: RvmSpacing.s3),
          itemBuilder: (context, i) {
            if (i == _items.length) {
              // The next page's grey blocks, not a spinner.
              return const AppLoading(label: 'Loading more feedback…');
            }
            return _FeedbackCard(entry: _items[i]);
          },
        ),
      ),
    ];
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.entry});

  final AppFeedbackEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final who = [entry.employeeName, entry.employeeCode]
        .whereType<String>()
        .where((s) => s.trim().isNotEmpty)
        .join(' · ');
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: TeamPill(
                  label: entry.kind.label,
                  // #156 "Colour meanings": bug is bad (crimson), suggestion
                  // is good news (yellow fill, dark words), other is the
                  // kit's information grey. Green stays WhatsApp-only.
                  tone: switch (entry.kind) {
                    AppFeedbackKind.bug => TeamPillTone.danger,
                    AppFeedbackKind.suggestion => TeamPillTone.success,
                    AppFeedbackKind.other => TeamPillTone.info,
                  },
                  dense: true,
                ),
              ),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: Text(
                  _when(entry.createdAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.s3),
          Text(entry.message, style: RvmType.body.copyWith(color: p.text)),
          if (who.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.s3),
            Text(who, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ],
          if (entry.context.summary.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(entry.context.summary,
                style: RvmType.caption.copyWith(color: p.textMuted)),
          ],
          if (entry.hasScreenshot) ...[
            const SizedBox(height: RvmSpacing.s3),
            TeamTextButton(
              label: 'View screenshot',
              icon: Icons.image_outlined,
              size: TeamButtonSize.md,
              onPressed: () => _openScreenshot(context, entry.id),
            ),
          ],
        ],
      ),
    );
  }

  static String _when(DateTime? at) {
    if (at == null) return '';
    final d = at.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.day}/${d.month}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _openScreenshot(BuildContext context, String id) async {
    final repo = getIt<EssRepository>();
    await showTeamDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: SizedBox(
          width: double.maxFinite,
          height: 420,
          child: FutureBuilder<AppFeedbackScreenshot>(
            future: repo.feedbackScreenshot(id),
            builder: (context, snapshot) {
              final p = context.palette;
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const AppLoading(label: 'Loading the screenshot…');
              }
              final failure = snapshot.error;
              if (snapshot.hasError || failure != null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(RvmSpacing.lg),
                    child: Text(
                      failure is Failure
                          ? failure.message
                          : 'The screenshot could not be opened.',
                      textAlign: TextAlign.center,
                      style: RvmType.body.copyWith(color: p.text),
                    ),
                  ),
                );
              }
              final file = snapshot.data;
              if (file == null || file.url.isEmpty) {
                return Center(
                  child: Text('No screenshot.',
                      style: RvmType.body.copyWith(color: p.textMuted)),
                );
              }
              return InteractiveViewer(
                child: Image.network(
                  file.url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Center(
                    child: Text('The screenshot link has expired. Try again.',
                        textAlign: TextAlign.center,
                        style: RvmType.body.copyWith(color: p.text)),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
