import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// `/work/batch/:id/marks` — one screen for the whole batch's test marks
/// (#57 items 7–9). The server decides who may edit, the maximum and the date.
class MarksScreen extends StatefulWidget {
  const MarksScreen({super.key, required this.batchId, this.batchName});
  final String batchId;
  final String? batchName;
  @override
  State<MarksScreen> createState() => _MarksScreenState();
}

class _MarksScreenState extends State<MarksScreen> {
  bool _loading = true;
  Failure? _failure;
  List<MarksRosterRow> _rows = const [];
  List<BatchTest> _tests = const [];
  final _module = TextEditingController();
  final _courseId = TextEditingController();
  final _max = TextEditingController(text: '100');
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _module.dispose();
    _courseId.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final roster = await getIt<EssRepository>().classRoster(
          batchId: widget.batchId, date: stage2Day(DateTime.now()));
      final tests = await stage2Repository().batchTests(widget.batchId);
      if (!mounted) return;
      setState(() {
        _rows = [
          for (final s in roster.students)
            MarksRosterRow(
                studentId: s.id,
                name: s.fullName ?? 'Student',
                admissionNumber: s.admissionNumber ?? ''),
        ];
        _tests = tests;
        _loading = false;
      });
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _failure = failure;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = widget.batchName ?? 'Test marks';
    if (_loading) {
      return TeamScaffold(
        title: title,
        body: const AppLoading(label: 'Loading the roster'),
      );
    }
    if (_failure != null) {
      return TeamScaffold(
        title: title,
        body: stage2Failure(_failure, onRetry: _load),
      );
    }
    return TeamScaffold(
      title: title,
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          TeamCard(
            child: Column(
              children: [
                TeamField(
                  label: 'Module',
                  child: TextField(
                    controller: _module,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(),
                  ),
                ),
                const SizedBox(height: RvmSpacing.s3),
                TeamField(
                  label: 'Course ID',
                  child: TextField(
                    controller: _courseId,
                    decoration:
                        const InputDecoration(helperText: 'From the batch'),
                  ),
                ),
                const SizedBox(height: RvmSpacing.s3),
                TeamField(
                  label: 'Maximum marks',
                  child: TextField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(),
                  ),
                ),
                if (_tests.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: RvmSpacing.sm),
                    child: Text(
                        'Earlier tests: ${_tests.map((t) => '${t.moduleName} ${t.testDate}').join(', ')}',
                        style: RvmType.bodySm.copyWith(color: p.textMuted)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          for (var i = 0; i < _rows.length; i++)
            _MarksRow(
              row: _rows[i],
              max: double.tryParse(_max.text) ?? 100,
              onChanged: (row) => setState(() => _rows[i] = row),
              next: i + 1 < _rows.length,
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
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final max = double.tryParse(_max.text) ?? 100;
    final course = _courseId.text.trim();
    final module = _module.text.trim();
    if (course.isEmpty || module.isEmpty) {
      setState(() => _error = 'Pick the course and the module.');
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
      await stage2Repository().saveTest({
        'batch_id': widget.batchId,
        'course_id': course,
        'module_name': module,
        'max_marks': max,
        'test_date': stage2Day(DateTime.now()),
        'scores': [for (final row in _rows) row.toJson()],
      }, key: 'marks-${DateTime.now().microsecondsSinceEpoch}');
      if (mounted) {
        final low = [
          for (final row in _rows)
            if (!row.absent &&
                row.marks != null &&
                max > 0 &&
                row.marks! < max * 0.4)
              row.name,
        ];
        if (low.isNotEmpty) {
          await showTeamDialog<void>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: const Text('Low scores'),
              content: Text(
                  '${low.length} student${low.length == 1 ? '' : 's'} scored below 40%: '
                  '${low.join(', ')}. The faculty and HOD alert is raised by the server.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('OK')),
              ],
            ),
          );
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Marks saved.')));
        Navigator.of(context).pop();
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _MarksRow extends StatelessWidget {
  const _MarksRow({
    required this.row,
    required this.max,
    required this.onChanged,
    required this.next,
  });
  final MarksRosterRow row;
  final double max;
  final ValueChanged<MarksRosterRow> onChanged;
  final bool next;

  bool get _low =>
      !row.absent && row.marks != null && max > 0 && row.marks! < max * 0.4;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      borderColor: _low ? p.danger : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(row.name,
                          style: RvmType.body.copyWith(
                              fontWeight: FontWeight.w700, color: p.text)),
                    ),
                    if (_low) ...[
                      const SizedBox(width: RvmSpacing.sm),
                      TeamPill(
                          label: 'Low score',
                          tone: TeamPillTone.danger,
                          dense: true),
                    ],
                  ],
                ),
                Text(row.admissionNumber,
                    style: RvmType.bodySm.copyWith(color: p.textMuted)),
              ],
            ),
          ),
          Switch(
            value: row.absent,
            onChanged: (v) => onChanged(row.copyWith(absent: v, clearMarks: v)),
          ),
          SizedBox(
            width: 84,
            child: TextFormField(
              key: ValueKey('marks-${row.studentId}'),
              enabled: !row.absent,
              initialValue: row.marks?.toString() ?? '',
              keyboardType: TextInputType.number,
              textInputAction:
                  next ? TextInputAction.next : TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(hintText: 'Marks'),
              onChanged: (v) => onChanged(
                  row.copyWith(marks: v.isEmpty ? null : num.tryParse(v))),
            ),
          ),
        ],
      ),
    );
  }
}
