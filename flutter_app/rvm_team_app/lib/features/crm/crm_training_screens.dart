import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/repositories/crm_repository.dart';
import '../../domain/crm_performance_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_performance_shared.dart';
import 'crm_shared.dart';

/// `/crm/performance/training/matrix` — the training matrix, read-only
/// (team_app #164): callers as rows, the topics as columns, a level 0–3 per
/// cell and a colour from the latest score against the server's pass mark.
/// The first column stays put; the cells scroll sideways, so 360 dp is
/// usable. Editing on the web only.
class CrmTrainingMatrixScreen extends StatefulWidget {
  const CrmTrainingMatrixScreen({super.key});

  @override
  State<CrmTrainingMatrixScreen> createState() =>
      _CrmTrainingMatrixScreenState();
}

class _CrmTrainingMatrixScreenState extends State<CrmTrainingMatrixScreen> {
  static const _cellWidth = 56.0;
  static const _cellHeight = 44.0;
  static const _nameWidth = 120.0;

  bool _loading = true;
  bool _needsOnly = false;
  String? _branch;
  String? _topic;
  bool _settingsLoaded = false;
  Failure? _failure;
  CrmTrainingMatrix? _matrix;
  CrmPerfSettings? _settings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    setState(() => _loading = true);
    try {
      final matrix = await repo.trainingMatrix(
        branchId: _branch,
        topic: _topic,
        needsOnly: _needsOnly,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _matrix = matrix;
      });
      await _loadSettings(repo);
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  Future<void> _loadSettings(CrmRepository repo) async {
    if (_settingsLoaded) return;
    try {
      final settings = await repo.performanceSettings();
      _settingsLoaded = true;
      if (!mounted) return;
      setState(() => _settings = settings);
    } catch (_) {
      // The matrix still works; the filters stay out.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Training matrix'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            disabledColor: context.palette.shellMuted,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final failure = _failure;
    if (failure != null && _matrix == null) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    final matrix = _matrix;
    if (_loading && matrix == null) {
      return const AppLoading(label: 'Loading the training matrix…');
    }
    if (matrix == null) return const SizedBox.shrink();
    final p = context.palette;
    final branches = _settings?.branches ?? matrix.branches;
    final topics = _settings?.topics ??
        [
          for (final topic in matrix.topics)
            CrmPerfSettingTopic(code: topic.code, title: topic.title),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(RvmSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (branches.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey('branch-$_branch'),
                  initialValue: _branch,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Branch'),
                  items: [
                    const DropdownMenuItem<String>(
                        value: '', child: Text('All branches')),
                    for (final branch in branches)
                      DropdownMenuItem<String>(
                          value: branch.id, child: Text(branch.name)),
                  ],
                  onChanged: (value) {
                    setState(() => _branch =
                        value == null || value.isEmpty ? null : value);
                    _load();
                  },
                ),
              if (topics.isNotEmpty) ...[
                const SizedBox(height: RvmSpacing.sm),
                DropdownButtonFormField<String>(
                  key: ValueKey('topic-$_topic'),
                  initialValue: _topic,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Topic'),
                  items: [
                    const DropdownMenuItem<String>(
                        value: '', child: Text('All topics')),
                    for (final topic in topics)
                      DropdownMenuItem<String>(
                        value: topic.code,
                        child: Text(topic.title ?? topic.code),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() =>
                        _topic = value == null || value.isEmpty ? null : value);
                    _load();
                  },
                ),
              ],
              const SizedBox(height: RvmSpacing.sm),
              Row(
                children: [
                  const Expanded(
                      child: CrmPerfNote(
                          text: 'Level 0–3; a dot means needs training.')),
                  Text('Needs training only',
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                  Switch(
                    value: _needsOnly,
                    onChanged: (value) {
                      setState(() => _needsOnly = value);
                      _load();
                    },
                  ),
                ],
              ),
              if (matrix.passPercent != null)
                CrmPerfNote(
                    text: 'Pass mark ${crmPct(matrix.passPercent)}'),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _nameWidth,
                  child: Column(
                    children: [
                      _nameCell('Caller', header: true),
                      for (final person in matrix.people)
                        _nameCell(person.name),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (final topic in matrix.topics)
                              _headerCell(topic.code),
                          ],
                        ),
                        for (final person in matrix.people)
                          Row(
                            children: [
                              for (final topic in matrix.topics)
                                _valueCell(
                                  person.cell(topic.code),
                                  matrix.passPercent,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _nameCell(String text, {bool header = false}) {
    final p = context.palette;
    return Container(
      height: _cellHeight,
      padding: const EdgeInsets.symmetric(horizontal: RvmSpacing.sm),
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: header ? p.surface2 : p.bg,
        border: Border(
          right: BorderSide(color: p.border),
          bottom: BorderSide(color: p.border),
        ),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: (header ? RvmType.caption : RvmType.bodySm)
            .copyWith(
                fontWeight: header ? FontWeight.w700 : FontWeight.w400,
                color: header ? p.textMuted : p.text),
      ),
    );
  }

  Widget _headerCell(String code) {
    final p = context.palette;
    return Container(
      width: _cellWidth,
      height: _cellHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface2,
        border: Border(
          right: BorderSide(color: p.border),
          bottom: BorderSide(color: p.border),
        ),
      ),
      child: Text(code,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RvmType.caption.copyWith(
              fontWeight: FontWeight.w700, color: p.textMuted)),
    );
  }

  Widget _valueCell(CrmTrainingCell? cell, double? passPercent) {
    final p = context.palette;
    Color fill = p.bg;
    if (cell != null && cell.latestPct != null && passPercent != null) {
      fill = cell.latestPct! >= passPercent ? p.successSoft : p.dangerTint;
    }
    return InkWell(
      onTap: cell == null ? null : () => _showCell(cell),
      child: Container(
        width: _cellWidth,
        height: _cellHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          border: Border(
            right: BorderSide(color: p.border),
            bottom: BorderSide(color: p.border),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(cell?.level.toString() ?? '–',
                style: RvmType.bodySm.copyWith(color: p.text)),
            if (cell?.needsTraining == true)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration:
                      BoxDecoration(color: p.textMuted, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCell(CrmTrainingCell cell) {
    return showTeamSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(RvmSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeamSheetHeader(
                  title: cell.title ?? cell.code,
                  onClose: () => Navigator.pop(sheet)),
              const SizedBox(height: RvmSpacing.sm),
              _line('Level', '${cell.level}'),
              if (cell.targetLevel != null)
                _line('Target level', '${cell.targetLevel}'),
              if (cell.targetDate != null)
                _line('Target date', crmDateTime(cell.targetDate)),
              _line('Latest', crmPct(cell.latestPct)),
              if (cell.latestN != null) _line('Answers', '${cell.latestN}'),
              if (cell.lastSession != null)
                _line('Last session', crmDateTime(cell.lastSession)),
              if (cell.note != null) _line('Note', cell.note!),
              const SizedBox(height: RvmSpacing.md),
              TeamOutlineButton(
                label: 'Close',
                block: true,
                onPressed: () => Navigator.pop(sheet),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String label, String value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child:
                Text(label, style: RvmType.bodySm.copyWith(color: p.textMuted)),
          ),
          Expanded(
            child: Text(value, style: RvmType.body.copyWith(color: p.text)),
          ),
        ],
      ),
    );
  }
}

/// `/crm/performance/training/sessions` — the training sessions, read-only
/// (team_app #164). No create, edit, cancel, notify or attendance control.
class CrmTrainingSessionsScreen extends StatefulWidget {
  const CrmTrainingSessionsScreen({super.key});

  @override
  State<CrmTrainingSessionsScreen> createState() =>
      _CrmTrainingSessionsScreenState();
}

class _CrmTrainingSessionsScreenState extends State<CrmTrainingSessionsScreen> {
  bool _loading = true;
  Failure? _failure;
  List<CrmTrainingSession> _sessions = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = crmRepositoryOrNull();
    if (repo == null) return;
    setState(() => _loading = true);
    final today = DateTime.now();
    final from = DateTime(today.year, today.month, today.day);
    final to = from.add(const Duration(days: 90));
    try {
      final sessions = await repo.trainingSessions(
        from: crmDateOnly(from),
        to: crmDateOnly(to),
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = null;
        _sessions = sessions;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        title: const Text('Training sessions'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            disabledColor: context.palette.shellMuted,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final failure = _failure;
    if (failure != null && _sessions.isEmpty) {
      return crmPerformanceFailure(failure, onRetry: _load);
    }
    if (_loading && _sessions.isEmpty) {
      return const AppLoading(label: 'Loading the training sessions…');
    }
    if (_sessions.isEmpty) {
      return const AppEmpty(
          message: 'No training sessions are scheduled.',
          icon: Icons.school_outlined);
    }
    final p = context.palette;
    return ListView.separated(
      padding: const EdgeInsets.all(RvmSpacing.md),
      itemCount: _sessions.length,
      separatorBuilder: (_, __) => const SizedBox(height: RvmSpacing.sm),
      itemBuilder: (context, index) {
        final session = _sessions[index];
        return TeamCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(session.topic,
                  style: RvmType.body.copyWith(
                      fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: RvmSpacing.xs),
              Text(
                [
                  crmDateTime(session.at),
                  crmModeLabel(session.mode),
                  if (session.place != null) session.place!,
                  if (session.trainer != null) 'by ${session.trainer}',
                ].where((part) => part != crmPerfNoValue).join(' · '),
                style: RvmType.bodySm.copyWith(color: p.textMuted),
              ),
              if (session.invited != null || session.present != null) ...[
                const SizedBox(height: RvmSpacing.xs),
                Text(
                  '${session.invited ?? crmPerfNoValue} invited · '
                  '${session.present ?? crmPerfNoValue} present',
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
              ],
              if (session.link != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.tryParse(session.link!) ?? Uri(),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text('Join online',
                        style: RvmType.bodySm.copyWith(color: p.primary)),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
