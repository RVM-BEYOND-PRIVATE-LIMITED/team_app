import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/team_faculty_models.dart';
import '../../domain/team_stage2_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_header.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';
import '../work/faculty_shared.dart';

enum _MarkSort { roster, highest, lowest }

class MarksScreen extends StatefulWidget {
  const MarksScreen(
      {super.key, required this.batchId, this.batchName, this.clock});
  final String batchId;
  final String? batchName;

  /// The device clock unless a test passes one (keeps the goldens stable
  /// across days).
  final DateTime Function()? clock;

  @override
  State<MarksScreen> createState() => _MarksScreenState();
}

class _MarksScreenState extends State<MarksScreen> {
  DateTime Function() get _now => widget.clock ?? DateTime.now;
  bool _loading = true;
  Failure? _failure;
  List<MarksRosterRow> _rows = const [];
  FacultyTestsReply? _testsReply;
  List<FacultyTestRow> _enteredTests = const [];
  final _module = TextEditingController();
  final _max = TextEditingController(text: '20');
  late DateTime _testDate;
  _MarkSort _sort = _MarkSort.roster;
  String? _error;
  bool _saving = false;
  bool _saved = false;
  bool _editing = true;

  @override
  void initState() {
    super.initState();
    _testDate = facultyDayOnly(_now());
    _load();
  }

  @override
  void dispose() {
    _module.dispose();
    _max.dispose();
    super.dispose();
  }

  int get _maxValue => int.tryParse(_max.text) ?? 20;

  bool get _overMax => _rows.any((r) =>
      !r.absent && r.marks != null && r.marks! > _maxValue);

  List<MarksRosterRow> get _sorted {
    final list = [..._rows];
    switch (_sort) {
      case _MarkSort.roster:
        list.sort((a, b) => a.name.compareTo(b.name));
      case _MarkSort.highest:
        list.sort((a, b) => (b.marks ?? -1).compareTo(a.marks ?? -1));
      case _MarkSort.lowest:
        list.sort((a, b) => (a.marks ?? 9999).compareTo(b.marks ?? 9999));
    }
    return list;
  }

  int get _entered =>
      _rows.where((r) => r.absent || r.marks != null).length;

  double get _average {
    final marks = [
      for (final r in _rows)
        if (!r.absent && r.marks != null) r.marks!.toDouble(),
    ];
    if (marks.isEmpty) return 0;
    return marks.reduce((a, b) => a + b) / marks.length;
  }

  /// The syllabus modules the server sends for this batch, in order and
  /// without duplicates, for the pick list (item 24).
  List<String> get _moduleNames {
    final names = <String>{};
    for (final course in _testsReply?.modules ?? const <FacultyModuleCourse>[]) {
      for (final module in course.modules) {
        final name = module.name.trim();
        if (name.isNotEmpty) names.add(name);
      }
    }
    return names.toList();
  }

  int get _below {
    final max = _maxValue;
    if (max <= 0) return 0;
    return _rows
        .where((r) =>
            !r.absent && r.marks != null && r.marks! < max * 0.4)
        .length;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final repo = facultyRepository();
      final roster = await repo.roster(widget.batchId, date: facultyIso(_now()));
      final tests = await repo.tests(widget.batchId);
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final s in roster.students)
            MarksRosterRow(
                studentId: s.id,
                name: s.fullName ?? 'Student',
                admissionNumber: s.admissionNumber ?? ''),
        ];
        _testsReply = tests;
        _enteredTests = tests.tests;
        if (_module.text.trim().isEmpty) {
          for (final course in tests.modules) {
            final next = course.nextUntested?.name;
            if (next != null && next.isNotEmpty) {
              _module.text = next;
              break;
            }
          }
        }
        _loading = false;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failure = failure;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failure = const UnknownFailure(
            'Could not load the roster. Please try again.');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.batchName?.replaceAll('_', ' ') ?? 'Test marks';
    return TeamScaffold(
      header: TeamPageHeader(
        title: 'Test marks · $title',
        actions: [
          if (!_saved)
            TeamHeaderAction(
              icon: Icons.sort_rounded,
              tooltip: 'Sort',
              onPressed: _pickSort,
            ),
        ],
      ),
      body: _body(context),
    );
  }

  Future<void> _pickSort() async {
    final value = await showTeamDialog<_MarkSort>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Sort roster'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, _MarkSort.roster),
            child: const Text('Roster order'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, _MarkSort.highest),
            child: const Text('Highest first'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialog, _MarkSort.lowest),
            child: const Text('Lowest first'),
          ),
        ],
      ),
    );
    if (value != null) setState(() => _sort = value);
  }

  Widget _body(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      return const AppLoading(label: 'Loading the roster');
    }
    if (_failure != null) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        Row(
          children: [
            Expanded(
              child: FacultyStatTile(
                  value: '$_entered of ${_rows.length}', label: 'Entered'),
            ),
            Expanded(
              child: FacultyStatTile(
                  value: _average.toStringAsFixed(1), label: 'Average'),
            ),
            Expanded(
              child: FacultyStatTile(
                  value: '$_below',
                  label: 'Below 40%',
                  danger: _below > 0),
            ),
          ],
        ),
        const SizedBox(height: RvmSpacing.md),
        if ((_testsReply?.dueTests ?? const <FacultyTestDue>[]).isNotEmpty) ...[
          TeamSectionHeader(title: 'Test due'),
          const SizedBox(height: RvmSpacing.xs),
          for (final due in _testsReply!.dueTests)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${due.moduleName} · ${due.courseName}',
                      style: RvmType.bodySm.copyWith(
                          color: p.text, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const TeamPill(
                      label: 'Due',
                      tone: TeamPillTone.orange,
                      dense: true),
                ],
              ),
            ),
          const SizedBox(height: RvmSpacing.md),
        ],
        if (_enteredTests.isNotEmpty) ...[
          TeamSectionHeader(
              title: 'Entered tests', count: '${_enteredTests.length}'),
          const SizedBox(height: RvmSpacing.xs),
          for (final test in _enteredTests) ...[
            _EnteredTestCard(test: test),
            const SizedBox(height: RvmSpacing.xs),
          ],
          const SizedBox(height: RvmSpacing.md),
        ],
        if (_saved) ...[
          TeamNotice(
            icon: Icons.check_circle_outline_rounded,
            tone: TeamPillTone.success,
            title: 'Marks saved',
            text:
                'Students can see their score now. You and the HOD are told about low scores.',
          ),
          if (_below > 0) ...[
            const SizedBox(height: RvmSpacing.xs),
            TeamNotice(
              icon: Icons.priority_high_rounded,
              tone: TeamPillTone.warning,
              text:
                  '$_below student${_below == 1 ? '' : 's'} below 40%. Plan a revision before the next module.',
            ),
          ],
          const SizedBox(height: RvmSpacing.md),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _module.text.trim().isEmpty
                      ? 'Module test'
                      : _module.text.trim(),
                  style: RvmType.h3.copyWith(color: p.text),
                ),
                const SizedBox(height: 4),
                Text(
                  'Test date ${facultyShortDate(_testDate)} · Maximum $_maxValue',
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
                const SizedBox(height: RvmSpacing.sm),
                TeamOutlineButton(
                  label: 'Edit marks',
                  icon: Icons.edit_outlined,
                  size: TeamButtonSize.md,
                  onPressed: () => setState(() {
                    _saved = false;
                    _editing = true;
                  }),
                ),
                const SizedBox(height: RvmSpacing.xs),
                Text(
                  'Marks can be changed for ${_testsReply?.marksEditHours ?? 48} hours. After that ask the HOD.',
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          for (final row in _savedRows(context)) ...[
            _savedRow(context, row),
            const SizedBox(height: RvmSpacing.xs),
          ],
        ] else ...[
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TeamField(
                  label: 'Module',
                  child: TextField(
                    controller: _module,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                        hintText: 'Module name'),
                  ),
                ),
                const SizedBox(height: RvmSpacing.s3),
                Row(
                  children: [
                    Expanded(
                      child: TeamField(
                        label: 'Maximum marks',
                        child: TextField(
                          controller: _max,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(),
                        ),
                      ),
                    ),
                    const SizedBox(width: RvmSpacing.s3),
                    Expanded(
                      child: TeamField(
                        label: 'Test date',
                        child: InkWell(
                          onTap: _pickDate,
                          borderRadius:
                              BorderRadius.circular(RvmRadius.lg),
                          child: Container(
                            height: 56,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius:
                                  BorderRadius.circular(RvmRadius.lg),
                              border: Border.all(color: p.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    facultyShortDate(_testDate),
                                    style: RvmType.body.copyWith(
                                        color: p.text),
                                  ),
                                ),
                                Icon(Icons.event_outlined,
                                    size: 18, color: p.textMuted),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_moduleNames.isNotEmpty) ...[
                  const SizedBox(height: RvmSpacing.xs),
                  Text(
                    'Choose a syllabus module, or type your own.',
                    style: RvmType.caption.copyWith(color: p.textMuted),
                  ),
                  const SizedBox(height: RvmSpacing.xs),
                  Wrap(
                    spacing: RvmSpacing.xs,
                    runSpacing: RvmSpacing.xs,
                    children: [
                      for (final name in _moduleNames)
                        ChoiceChip(
                          selected: _module.text.trim() == name,
                          label: Text(name),
                          onSelected: (_) => setState(() {
                            _module.text = name;
                          }),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (_overMax) ...[
            const SizedBox(height: RvmSpacing.xs),
            TeamNotice(
              icon: Icons.error_outline_rounded,
              tone: TeamPillTone.danger,
              text:
                  'A mark is above the maximum of $_maxValue. Fix it before saving.',
            ),
          ],
          const SizedBox(height: RvmSpacing.md),
          Row(
            children: [
              Text('Marks', style: RvmType.label.copyWith(color: p.text)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tab moves to the next student',
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.xs),
          for (var i = 0; i < _sorted.length; i++)
            _MarksRow(
              key: ValueKey('marks-${_sorted[i].studentId}'),
              row: _sorted[i],
              max: _maxValue,
              enabled: _editing,
              next: i + 1 < _sorted.length,
              onChanged: (row) {
                final index = _rows.indexWhere(
                    (r) => r.studentId == row.studentId);
                if (index >= 0) setState(() => _rows[index] = row);
              },
            ),
          if (_error != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
          ],
          const SizedBox(height: RvmSpacing.lg),
          TeamFadeButton(
            label: _saving ? 'Saving…' : 'Save all marks',
            block: true,
            busy: _saving,
            onPressed: _saving || _overMax ? null : _save,
          ),
          const SizedBox(height: RvmSpacing.xs),
          Text(
            'AB = absent from the test; it does not count in the average.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
      ],
    );
  }

  List<MarksRosterRow> _savedRows(BuildContext context) => _sorted;

  Widget _savedRow(BuildContext context, MarksRosterRow row) {
    final p = context.palette;
    final max = _maxValue;
    final low = !row.absent && row.marks != null && max > 0 && row.marks! < max * 0.4;
    return TeamCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.name,
                    style: RvmType.body.copyWith(
                        fontWeight: FontWeight.w700, color: p.text)),
                Text(row.admissionNumber,
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ],
            ),
          ),
          if (row.absent)
            const TeamPill(
                label: 'Absent', tone: TeamPillTone.info, dense: true)
          else ...[
            Text(
              '${row.marks ?? '—'} of $max',
              style: RvmType.mono.copyWith(color: p.text),
            ),
            if (low) ...[
              const SizedBox(width: 6),
              const TeamPill(
                  label: 'Low score',
                  tone: TeamPillTone.danger,
                  dense: true),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showRvmDatePicker(
      context: context,
      initialDate: _testDate,
      firstDate: DateTime(2020),
      lastDate: _now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _testDate = facultyDayOnly(picked));
  }

  Future<void> _save() async {
    final max = _maxValue;
    final module = _module.text.trim();
    if (module.isEmpty) {
      setState(() => _error = 'Type the module name.');
      return;
    }
    if (max < 5 || max > 100) {
      setState(() => _error = 'Maximum marks must be from 5 to 100.');
      return;
    }
    for (final row in _rows) {
      if (!row.absent &&
          (row.marks == null || row.marks! < 0 || row.marks! > max)) {
        setState(() => _error = 'Each mark is from 0 to $max.');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final courseId = _testsReply?.modules.isNotEmpty == true
          ? _testsReply!.modules.first.courseId
          : (_enteredTests.isEmpty ? '' : _enteredTests.first.courseId);
      await stage2Repository().saveTest({
        'batch_id': widget.batchId,
        if (courseId.isNotEmpty) 'course_id': courseId,
        'module_name': module,
        'max_marks': max,
        'test_date': facultyIso(_testDate),
        'scores': [for (final row in _rows) row.toJson()],
      }, key: 'marks-${DateTime.now().microsecondsSinceEpoch}');
      if (!mounted) return;
      setState(() {
        _saved = true;
        _editing = false;
      });
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the marks. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _MarksRow extends StatefulWidget {
  const _MarksRow({
    super.key,
    required this.row,
    required this.max,
    required this.enabled,
    required this.next,
    required this.onChanged,
  });
  final MarksRosterRow row;
  final int max;
  final bool enabled;
  final bool next;
  final ValueChanged<MarksRosterRow> onChanged;

  @override
  State<_MarksRow> createState() => _MarksRowState();
}

class _MarksRowState extends State<_MarksRow> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.row.marks?.toString() ?? '');
  }

  @override
  void didUpdateWidget(covariant _MarksRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.row.absent && _controller.text.isNotEmpty) {
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = widget.row;
    final max = widget.max;
    final over = !row.absent && (num.tryParse(_controller.text) ?? 0) > max;
    final low =
        !row.absent && row.marks != null && max > 0 && row.marks! < max * 0.4;
    return Padding(
      padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
      child: TeamCard(
        borderColor: over ? p.danger : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(row.name,
                      style: RvmType.body.copyWith(
                          fontWeight: FontWeight.w700, color: p.text)),
                  const SizedBox(height: 2),
                  Text(row.admissionNumber,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                  if (low)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: const TeamPill(
                          label: 'Low score',
                          tone: TeamPillTone.danger,
                          dense: true),
                    ),
                ],
              ),
            ),
            const SizedBox(width: RvmSpacing.sm),
            InkWell(
              onTap: widget.enabled
                  ? () => widget.onChanged(
                      row.copyWith(absent: !row.absent, clearMarks: !row.absent))
                  : null,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: row.absent ? p.inverse : p.bg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: row.absent ? p.inverse : p.border),
                ),
                child: Text(
                  'AB',
                  style: RvmType.caption.copyWith(
                    color: row.absent ? p.onInverse : p.text,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: RvmSpacing.sm),
            SizedBox(
              width: 62,
              child: TextFormField(
                controller: _controller,
                enabled: widget.enabled && !row.absent,
                keyboardType: TextInputType.number,
                textInputAction:
                    widget.next ? TextInputAction.next : TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: '–',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(RvmRadius.md),
                    borderSide: BorderSide(
                        color: over ? p.danger : p.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(RvmRadius.md),
                    borderSide: BorderSide(
                        color: over ? p.danger : p.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onChanged: (v) => widget.onChanged(
                    row.copyWith(marks: v.isEmpty ? null : num.tryParse(v))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _EnteredTestCard extends StatelessWidget {
  const _EnteredTestCard({required this.test});
  final FacultyTestRow test;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  test.moduleName.isEmpty ? 'Module test' : test.moduleName,
                  style: RvmType.body
                      .copyWith(fontWeight: FontWeight.w700, color: p.text),
                ),
              ),
              if (test.averagePct != null)
                TeamPill(
                    label: '${test.averagePct!.round()}%',
                    tone: TeamPillTone.info,
                    dense: true),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Max ${test.maxMarks}'
            '${test.enteredByName == null ? '' : ' · ${test.enteredByName}'}'
            '${test.enteredAt == null ? '' : ' · ${facultyTimeStamp(test.enteredAt)}'}',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              TeamPill(
                label: test.readOnly ? 'Read only' : 'Editable',
                tone:
                    test.readOnly ? TeamPillTone.danger : TeamPillTone.success,
                dense: true,
              ),
              if (test.editUntil != null)
                TeamPill(
                  label: test.editable
                      ? 'Until ${facultyTimeStamp(test.editUntil)}'
                      : 'Window closed',
                  tone: TeamPillTone.neutral,
                  dense: true,
                ),
              if (test.pastModule)
                const TeamPill(
                    label: 'Past module',
                    tone: TeamPillTone.warning,
                    dense: true),
              if ((test.readOnlyReason ?? '').isNotEmpty)
                TeamPill(
                    label: test.readOnlyReason!.replaceAll('_', ' '),
                    tone: TeamPillTone.neutral,
                    dense: true),
            ],
          ),
        ],
      ),
    );
  }
}
