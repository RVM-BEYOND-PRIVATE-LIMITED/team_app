import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_kb_keywords.dart';
import 'crm_knowledge_html.dart';
import 'crm_shared.dart';

const _notSetUp = 'Not set up yet.';
const _quizLocked = 'Answer the quiz question first.';
const _unavailable = 'The Knowledge Base cannot be read right now.';
const _savedCopyNote = 'Saved copy';

/// The keyword counts last read and the group last picked, kept for this app
/// session only, in memory like the copy: the next opening starts from them.
Map<String, int>? _sessionUses;
CrmKbKeywordGroup? _sessionGroup;

/// Forgets [_sessionUses] and [_sessionGroup], so each test starts afresh.
@visibleForTesting
void resetCrmKbKeywordSession() {
  _sessionUses = null;
  _sessionGroup = null;
}

/// `/crm/knowledge-base` — the Sales Knowledge Base, read-only (team_app
/// #158). The copy lives in this screen's memory only: no disk cache, no
/// export, share, download or print control, and no Doc URL is ever loaded.
/// The router wraps it in the existing `SecureScope`, so screenshots stay
/// blocked like the other CRM screens.
class CrmKnowledgeBaseScreen extends StatefulWidget {
  const CrmKnowledgeBaseScreen({super.key});

  @override
  State<CrmKnowledgeBaseScreen> createState() => _CrmKnowledgeBaseScreenState();
}

class _CrmKnowledgeBaseScreenState extends State<CrmKnowledgeBaseScreen> {
  CrmKnowledgeBase? _kb;
  String? _etag;
  CrmKnowledgeBaseOutcome? _state;
  String? _message;
  bool _loading = true;

  final _sectionKeys = <String, GlobalKey>{};

  /// The keyword buttons (KP, 4 Dec 2026): the team's counts that order
  /// them, the group shown, the keyword picked, which of its places is the
  /// current one, and how many places the Doc has (null until drawn).
  Map<String, int>? _uses = _sessionUses;
  CrmKbKeywordGroup _group =
      _sessionGroup ?? crmKbFirstGroup(_sessionUses);
  CrmKbKeyword? _keyword;
  int _current = 0;
  int? _count;

  /// Whether the reader has used the buttons yet: until then a fresh count
  /// may still reorder them; after, they stay put under the finger.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _load(opened: true);
    _loadUses();
  }

  Future<void> _loadUses() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      final uses = await repo.kbKeywordUses();
      _sessionUses = uses;
      if (!mounted || _touched) return;
      setState(() {
        _uses = uses;
        _group = _sessionGroup ?? crmKbFirstGroup(uses);
      });
    } catch (_) {
      // The buttons keep their order; the counts are only an ordering aid.
    }
  }

  void _pickGroup(CrmKbKeywordGroup group) {
    _touched = true;
    _sessionGroup = group;
    setState(() => _group = group);
  }

  /// A keyword tapped: marks its places, or clears them when it is the one
  /// already picked. Each pick is recorded for the team's order, without
  /// waiting.
  void _pick(CrmKbKeyword keyword) {
    _touched = true;
    if (_keyword?.key == keyword.key) {
      _clear();
      return;
    }
    setState(() {
      _keyword = keyword;
      _current = 0;
      _count = null;
    });
    _record(keyword);
  }

  Future<void> _record(CrmKbKeyword keyword) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      await repo.kbKeywordUsed(keyword.key);
    } catch (_) {
      // Best effort: a lost tap only leaves the order a little behind.
    }
  }

  void _clear() => setState(() {
        _keyword = null;
        _current = 0;
        _count = null;
      });

  void _matches(int count) {
    if (!mounted) return;
    setState(() {
      _count = count;
      if (_current >= count) _current = 0;
    });
  }

  /// The next (1) or previous (-1) place, round from the last to the first.
  void _step(int by) {
    final count = _count;
    if (count == null || count == 0) return;
    setState(() => _current = (_current + by) % count);
  }

  Future<void> _load({required bool opened}) async {
    final repo = crmRepositoryOrNull();
    if (repo == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _state = CrmKnowledgeBaseOutcome.failed;
          _message = 'The Sales CRM is not available in this build.';
        });
      }
      return;
    }
    if (mounted && _kb == null) setState(() => _loading = true);
    final result = await repo.knowledgeBase(
      opened: opened,
      etag: opened ? null : _etag,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _state = result.outcome;
      _message = result.message;
      switch (result.outcome) {
        case CrmKnowledgeBaseOutcome.ok:
          _kb = result.data;
          _etag = result.etag;
          _sectionKeys.clear();
          for (final section in result.data?.sections ?? const []) {
            _sectionKeys[section.id] = GlobalKey();
          }
        case CrmKnowledgeBaseOutcome.notModified:
          if (result.etag != null) _etag = result.etag;
        case CrmKnowledgeBaseOutcome.notFound:
        case CrmKnowledgeBaseOutcome.quizInProgress:
        case CrmKnowledgeBaseOutcome.unavailable:
        case CrmKnowledgeBaseOutcome.failed:
          break;
      }
    });
  }

  Future<void> _openQuiz() async {
    await context.push('/crm/quiz');
    if (mounted) await _load(opened: true);
  }

  Future<void> _jump(String id) async {
    final key = _sectionKeys[id];
    final target = key?.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(target,
        duration: const Duration(milliseconds: 300), alignment: 0.05);
  }

  void _openSections() {
    final kb = _kb;
    if (kb == null) return;
    showTeamSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheet) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheet).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: RvmSpacing.md, vertical: RvmSpacing.sm),
                child: TeamSheetHeader(
                  title: 'Sections',
                  onClose: () => Navigator.pop(sheet),
                ),
              ),
              Expanded(
                child: _SectionList(
                  sections: kb.sections,
                  onJump: (id) {
                    Navigator.pop(sheet);
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _jump(id));
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    final kb = _kb;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text('Knowledge Base'),
        actions: [
          if (kb != null && kb.configured && kb.sections.isNotEmpty && narrow)
            IconButton(
              tooltip: 'Sections',
              icon: const Icon(Icons.list_rounded),
              onPressed: _openSections,
            ),
          IconButton(
            tooltip: 'Refresh',
            disabledColor: context.palette.shellMuted,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : () => _load(opened: false),
          ),
        ],
      ),
      body: _body(kb),
    );
  }

  Widget _body(CrmKnowledgeBase? kb) {
    if (_loading && kb == null) {
      return const AppLoading(label: 'Loading the Knowledge Base…');
    }
    if (_state == CrmKnowledgeBaseOutcome.notFound && kb == null) {
      // The switch is off: the hub entry is hidden and this holds no error.
      return const SizedBox.shrink();
    }
    if (_state == CrmKnowledgeBaseOutcome.quizInProgress) {
      return _StateAction(
        icon: Icons.quiz_outlined,
        message: _quizLocked,
        actionLabel: 'Open the quiz',
        onAction: _openQuiz,
      );
    }
    if (kb == null) {
      if (_state == CrmKnowledgeBaseOutcome.unavailable) {
        return AppError(
            message: _unavailable, onRetry: () => _load(opened: false));
      }
      return AppError(
        message: _message ?? 'The Knowledge Base could not be loaded.',
        onRetry: () => _load(opened: false),
      );
    }
    if (!kb.configured) {
      return const AppEmpty(message: _notSetUp, icon: Icons.menu_book_outlined);
    }
    return _content(kb);
  }

  Widget _content(CrmKnowledgeBase kb) {
    final p = context.palette;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    final warning = _state == CrmKnowledgeBaseOutcome.unavailable
        ? _unavailable
        : _state == CrmKnowledgeBaseOutcome.failed
            ? (_message ?? 'The Knowledge Base could not be refreshed.')
            : null;
    final page = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          RvmSpacing.md, RvmSpacing.sm, RvmSpacing.md, RvmSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (kb.docName != null && kb.docName!.trim().isNotEmpty) ...[
            Text(kb.docName!,
                style: RvmType.bodySm.copyWith(color: p.textMuted)),
            const SizedBox(height: RvmSpacing.sm),
          ],
          if (kb.isSavedCopy) ...[
            Text(
              '$_savedCopyNote · ${_when(kb.fetchedAt)}',
              style: RvmType.caption.copyWith(color: p.textMuted),
            ),
            const SizedBox(height: RvmSpacing.sm),
          ],
          if (warning != null) ...[
            _Warning(message: warning, onRetry: () => _load(opened: false)),
            const SizedBox(height: RvmSpacing.sm),
          ],
          CrmKnowledgeHtmlView(
            html: kb.html ?? '',
            sectionKeys: _sectionKeys,
            keyword: _keyword,
            current: _current,
            onMatches: _matches,
          ),
        ],
      ),
    );
    // The buttons stay above the page while it scrolls, so next and
    // previous are always in reach.
    final withKeywords = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KeywordBar(
          group: _group,
          keywords: crmKbKeywordsByUse(_group, _uses),
          picked: _keyword,
          current: _current,
          count: _count,
          onGroup: _pickGroup,
          onPick: _pick,
          onStep: _step,
          onClear: _clear,
        ),
        Expanded(child: page),
      ],
    );
    if (narrow) return withKeywords;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 240,
          child: _SectionList(sections: kb.sections, onJump: _jump),
        ),
        VerticalDivider(width: 1, color: p.border),
        Expanded(child: withKeywords),
      ],
    );
  }
}

/// The course keyword buttons over the Doc (KP, 4 Dec 2026): Mechanical or
/// Civil & Interior, the team's most used first, in one row that scrolls
/// sideways; under them, once one is picked, where its places are with
/// previous, next and clear.
class _KeywordBar extends StatelessWidget {
  const _KeywordBar({
    required this.group,
    required this.keywords,
    required this.picked,
    required this.current,
    required this.count,
    required this.onGroup,
    required this.onPick,
    required this.onStep,
    required this.onClear,
  });

  final CrmKbKeywordGroup group;
  final List<CrmKbKeyword> keywords;
  final CrmKbKeyword? picked;
  final int current;
  final int? count;
  final ValueChanged<CrmKbKeywordGroup> onGroup;
  final ValueChanged<CrmKbKeyword> onPick;
  final ValueChanged<int> onStep;
  final VoidCallback onClear;

  static const _groups = CrmKbKeywordGroup.values;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final picked = this.picked;
    final count = this.count;
    final where = count == null
        ? '…'
        : count == 0
            ? 'not in the training yet'
            : '${current + 1} of $count';
    final canStep = count != null && count > 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            RvmSpacing.md, RvmSpacing.sm, RvmSpacing.md, RvmSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeamSegmentedTabs(
              labels: [for (final g in _groups) g.label],
              selectedIndex: _groups.indexOf(group),
              onChanged: (i) => onGroup(_groups[i]),
            ),
            SizedBox(
              height: 48,
              child: Semantics(
                container: true,
                label: 'Course keywords',
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: keywords.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: RvmSpacing.sm),
                  itemBuilder: (_, i) {
                    final keyword = keywords[i];
                    return Center(
                      child: ChoiceChip(
                        label: Text(keyword.label),
                        selected: picked?.key == keyword.key,
                        onSelected: (_) => onPick(keyword),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (picked != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${picked.label}: $where',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RvmType.bodySm.copyWith(color: p.textMuted),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Previous match',
                    icon: const Icon(Icons.keyboard_arrow_up_rounded),
                    onPressed: canStep ? () => onStep(-1) : null,
                  ),
                  IconButton(
                    tooltip: 'Next match',
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    onPressed: canStep ? () => onStep(1) : null,
                  ),
                  IconButton(
                    tooltip: 'Clear keyword',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: onClear,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

String _when(DateTime? value) {
  if (value == null) return '';
  final local = value.toLocal();
  const months = [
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
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year}, '
      '${two(local.hour)}:${two(local.minute)}';
}

class _SectionList extends StatelessWidget {
  const _SectionList({required this.sections, required this.onJump});

  final List<CrmKnowledgeSection> sections;
  final ValueChanged<String> onJump;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: RvmSpacing.sm),
      children: [
        for (final section in sections)
          InkWell(
            onTap: () => onJump(section.id),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                section.level == 2 ? RvmSpacing.s5 : RvmSpacing.md,
                RvmSpacing.sm,
                RvmSpacing.md,
                RvmSpacing.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (section.code != null) ...[
                    Text(section.code!,
                        style: RvmType.mono.copyWith(color: p.textMuted)),
                    const SizedBox(width: RvmSpacing.sm),
                  ],
                  Expanded(
                    child: Text(
                      section.title,
                      style: section.level == 1
                          ? RvmType.label.copyWith(color: p.text)
                          : RvmType.bodySm.copyWith(color: p.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(RvmSpacing.s3),
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(RvmRadii.md),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: p.danger),
          const SizedBox(width: RvmSpacing.sm),
          Expanded(child: Text(message, style: RvmType.bodySm)),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _StateAction extends StatelessWidget {
  const _StateAction({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: context.palette.primary),
              const SizedBox(height: RvmSpacing.md),
              Text(message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: RvmSpacing.lg),
              FilledButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      );
}

/// The CRM hub's Knowledge Base row (team_app #158). It asks the Scheduler
/// once, without `opened`, whether the Knowledge Base switch is open: a 404
/// hides the row with no error, and every other answer (a copy, not set up,
/// the quiz lock, or Google briefly unreadable) shows it for every CRM level.
class CrmKnowledgeBaseLink extends StatefulWidget {
  const CrmKnowledgeBaseLink({super.key, this.hasAbove = false});

  /// True when other hub rows sit above this one, so a line separates them.
  final bool hasAbove;

  @override
  State<CrmKnowledgeBaseLink> createState() => _CrmKnowledgeBaseLinkState();
}

class _CrmKnowledgeBaseLinkState extends State<CrmKnowledgeBaseLink> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    try {
      final result = await repo.knowledgeBase();
      if (!mounted) return;
      setState(
          () => _shown = result.outcome != CrmKnowledgeBaseOutcome.notFound);
    } catch (_) {
      // A failed probe leaves the row out; the CRM hub itself still loads.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    final p = context.palette;
    return DecoratedBox(
      decoration: widget.hasAbove
          ? BoxDecoration(border: Border(top: BorderSide(color: p.border)))
          : const BoxDecoration(),
      child: TeamListRow(
        icon: Icons.menu_book_outlined,
        title: 'Knowledge Base',
        subtitle: 'The sales training, while you call',
        onTap: () => context.push('/crm/knowledge-base'),
      ),
    );
  }
}
