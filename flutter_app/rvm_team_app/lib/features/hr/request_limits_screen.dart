import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';

/// C6: HR edits the monthly request limits. Backend: `GET/PUT /api/ess/hr/request-limits`.
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit
/// team.request_limits): the shell app bar "Request limits" with its back
/// arrow, "Monthly caps per employee" in the muted line, the limits as kit
/// rows in one card (the label, the value and who set it, the crimson-free
/// "Switched off" pill for the types retired on 12 Nov 2026; the row's 48 px
/// edit button is C03), then "Refresh" as a row (C01). A failed first load is
/// the kit's error state (C02); none configured, the empty state. The edit
/// dialog owns its field (the #6dfeda0 pattern).
class RequestLimitsScreen extends StatefulWidget {
  const RequestLimitsScreen({super.key});

  @override
  State<RequestLimitsScreen> createState() => _RequestLimitsScreenState();
}

class _RequestLimitsScreenState extends State<RequestLimitsScreen> {
  bool _loading = true;
  Failure? _failure;
  List<RequestLimit> _limits = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final limits = await getIt<EssRepository>().requestLimits();
      if (!mounted) return;
      setState(() {
        _limits = limits;
        _loading = false;
      });
    } on Failure catch (f) {
      if (!mounted) return;
      setState(() {
        _failure = f;
        _loading = false;
      });
    }
  }

  Future<void> _edit(RequestLimit limit) async {
    // Excuse-late and short leave were switched off on 12 Nov 2026 (#44).
    if (limit.isSwitchedOff) return;
    final current = limit.limitCount;
    final value = await showTeamDialog<String>(
      context: context,
      builder: (_) => _LimitDialog(
        title: limit.label,
        initial: current?.toString() ?? '',
      ),
    );
    if (value == null || !mounted) return;
    final number = value.isEmpty ? null : int.tryParse(value);
    if (value.isNotEmpty && number == null) return;
    try {
      await getIt<EssRepository>().setRequestLimit(limit.type, count: number);
      await _load();
    } on Failure catch (f) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(f.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Request limits')),
      body: _body(),
    );
  }

  Widget _body() {
    final p = context.palette;
    if (_loading && _limits.isEmpty) {
      return const AppLoading(label: 'Loading request limits…');
    }
    if (_failure != null && _limits.isEmpty) {
      return AppError(message: _failure!.message, onRetry: _load);
    }
    if (_limits.isEmpty) {
      return const AppEmpty(icon: Icons.tune, message: 'No limits configured.');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          Text(
            'Monthly caps per employee',
            style: RvmType.bodySm.copyWith(color: p.textMuted),
          ),
          const SizedBox(height: RvmSpacing.md),
          TeamListCard(rows: [
            for (final l in _limits) _limitRow(l),
          ]),
          const SizedBox(height: RvmSpacing.md),
          // C01.
          TeamListCard(rows: [
            TeamListRow(
              icon: Icons.refresh_rounded,
              title: 'Refresh',
              onTap: _load,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _limitRow(RequestLimit l) {
    final p = context.palette;
    if (l.isSwitchedOff) {
      return TeamListRow(
        title: l.label,
        // The pill sits under the words, not in the trailing slot: at text
        // x3 a long pill beside the title overflows a 320 px row.
        subtitleWidget: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Switched off on 12 Nov 2026',
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
              const SizedBox(height: RvmSpacing.xs),
              const TeamPill(
                  label: 'Switched off',
                  tone: TeamPillTone.neutral,
                  dense: true),
            ],
          ),
        ),
      );
    }
    final value = l.limitCount == null ? 'No limit' : '${l.limitCount}';
    return TeamListRow(
      title: l.label,
      subtitle: l.updatedByName == null
          ? value
          : '$value · set by ${l.updatedByName}',
      // C03: the row's 48 px edit button.
      trailing: IconButton(
        tooltip: 'Edit',
        onPressed: () => _edit(l),
        icon: const Icon(Icons.edit_outlined),
      ),
    );
  }
}

/// The limit's count. Its field lives here, in its own StatefulWidget, so the
/// closing dialog's transition never draws a disposed controller (team_app
/// #156 review of 6dfeda0). It gives back the trimmed count (empty means no
/// limit), or nothing on Cancel.
class _LimitDialog extends StatefulWidget {
  const _LimitDialog({required this.title, required this.initial});
  final String title;
  final String initial;

  @override
  State<_LimitDialog> createState() => _LimitDialogState();
}

class _LimitDialogState extends State<_LimitDialog> {
  late final _count = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _count,
        keyboardType: TextInputType.number,
        decoration:
            const InputDecoration(hintText: 'Count (blank = no limit)'),
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Save',
          onConfirm: () => Navigator.pop(context, _count.text.trim()),
        ),
      ],
    );
  }
}
