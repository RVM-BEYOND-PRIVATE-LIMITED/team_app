import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/team_stage2_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../stage2/stage2_shared.dart';

/// Meet participants for a batch's class, pre-filled by the server and saved
/// through the normal class-attendance save (fee hold and day lock still hold).
class OnlineAttendanceScreen extends StatefulWidget {
  const OnlineAttendanceScreen(
      {super.key, required this.batchId, this.batchName});
  final String batchId;
  final String? batchName;

  @override
  State<OnlineAttendanceScreen> createState() =>
      _OnlineAttendanceScreenState();
}

class _OnlineAttendanceScreenState extends State<OnlineAttendanceScreen> {
  bool _loading = true;
  Failure? _failure;
  OnlineClass? _class;
  OnlineAttendancePrefill? _prefill;
  final Map<String, bool> _present = {};
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
      _error = null;
    });
    try {
      final classes =
          await stage2Repository().onlineClassesForBatch(widget.batchId);
      if (classes.isEmpty) {
        if (!mounted) return;
        setState(() {
          _class = null;
          _prefill = null;
          _loading = false;
        });
        return;
      }
      final today = stage2Day(DateTime.now());
      final picked = classes.firstWhere((c) => c.classDate == today,
          orElse: () => classes.first);
      final prefill = await stage2Repository().onlineAttendance(picked.id);
      if (!mounted) return;
      setState(() {
        _class = picked;
        _prefill = prefill;
        _present.clear();
        for (final s in prefill.students) {
          _present[s.studentId] = !s.feeHold && s.suggested == 'present';
        }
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

  Future<void> _match(OnlineUnmatched unmatched) async {
    final prefill = _prefill;
    if (prefill == null) return;
    final student = await showTeamDialog<OnlineAttendanceStudent>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Match ${unmatched.displayName}'),
        children: [
          for (final s in prefill.students)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, s),
              child: Text(s.name),
            ),
        ],
      ),
    );
    if (student == null || !mounted) return;
    try {
      await stage2Repository().matchOnlineAttendance(_class!.id,
          unmatchedId: unmatched.id,
          studentId: student.studentId,
          key: 'online-match-${DateTime.now().microsecondsSinceEpoch}');
      await _load();
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    }
  }

  Future<void> _save() async {
    final prefill = _prefill;
    final online = _class;
    if (prefill == null || online == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await getIt<EssRepository>().saveClassAttendance(
        batchId: widget.batchId,
        date: prefill.classDate.isEmpty ? online.classDate : prefill.classDate,
        present: _present,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Online attendance saved.')));
      }
    } on Failure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.batchName == null
        ? 'Online attendance'
        : 'Online · ${widget.batchName}';
    if (_loading) {
      return Scaffold(
          appBar: AppBar(title: Text(title)), body: const AppLoading());
    }
    if (_failure != null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: stage2Failure(_failure, onRetry: _load),
      );
    }
    final prefill = _prefill;
    if (prefill == null) {
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: stage2Empty('No online class is scheduled for this batch.'),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(RvmSpacing.md),
        children: [
          Text(
              'Meet list for ${prefill.classDate}. Present is pre-filled when a student was online for half the class. Correct it before saving.'),
          const SizedBox(height: RvmSpacing.md),
          for (final s in prefill.students)
            TeamCard(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: s.feeHold ? false : (_present[s.studentId] ?? false),
                title: Text(s.name),
                subtitle: Text(
                    '${(s.secondsOnline / 60).round()} min online'
                    '${s.feeHold ? ' · Fee hold' : ''}'),
                onChanged: s.feeHold
                    ? null
                    : (v) => setState(() => _present[s.studentId] = v),
              ),
            ),
          if (prefill.unmatched.any((u) => (u.matchedTo ?? '').isEmpty)) ...[
            const SizedBox(height: RvmSpacing.md),
            Text('People not matched to the roster',
                style: Theme.of(context).textTheme.titleMedium),
            for (final u in prefill.unmatched
                .where((u) => (u.matchedTo ?? '').isEmpty))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(u.displayName),
                subtitle: Text('${(u.seconds / 60).round()} min in Meet'),
                trailing: TextButton(
                    onPressed: () => _match(u),
                    child: const Text('Match')),
              ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: RvmSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save online attendance'),
          ),
        ],
      ),
    );
  }
}
