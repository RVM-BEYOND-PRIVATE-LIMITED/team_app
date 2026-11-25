import 'dart:async';

import 'package:core_bloc/core_bloc.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/ess_repository.dart';
import '../../domain/ess_models.dart';
import '../../injection.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import '../../widgets/team_refresh.dart';
import 'bloc/wfh_allowances_bloc.dart';

/// HR's work-from-home allowances (KP, 22 Oct): enable WFH per employee and set
/// that person's monthly days. `GET/PUT /hr/wfh-allowances` — hr, CEO and super
/// admin only. An HR Executive gets the server's 403, so the tile is gated.
///
/// rvm-ds@1 template pass (team_app #156, plan step 29; kit
/// team.hr_wfh_allowances): the shell app bar "WFH allowances" with its back
/// arrow, the search box with its hint (C02), the people as kit rows in one
/// card (the avatar, the name, the code / branch / department, the WFH pill
/// and the days a month; the switch is C05, the row opens the editor), and
/// "Add an employee" as the screen's one fade, pinned under the list (C01).
/// A failed first load is the kit's error state (C03); nobody yet, the empty
/// state. The editor sheet and the employee search keep their fields and
/// handlers (no kit drawing: "needs design").
class HrWfhAllowancesScreen extends StatelessWidget {
  const HrWfhAllowancesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          getIt<WfhAllowancesBloc>()..add(const WfhAllowancesLoadRequested()),
      child: const _WfhAllowancesView(),
    );
  }
}

class _WfhAllowancesView extends StatefulWidget {
  const _WfhAllowancesView();

  @override
  State<_WfhAllowancesView> createState() => _WfhAllowancesViewState();
}

class _WfhAllowancesViewState extends State<_WfhAllowancesView> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        context
            .read<WfhAllowancesBloc>()
            .add(WfhAllowancesSearchChanged(value.trim()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<WfhAllowancesBloc, WfhAllowancesState>(
      listenWhen: (a, b) =>
          a.actionFailure != b.actionFailure || a.savedNonce != b.savedNonce,
      listener: (context, state) {
        final failure = state.actionFailure;
        final message = failure != null
            ? failure.message
            : (state.savedNonce > 0 ? 'Allowance saved.' : null);
        if (message == null) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      },
      builder: (context, state) => Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('WFH allowances')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, 0),
              // C02.
              child: TextField(
                controller: _search,
                onChanged: _onSearch,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search by name or employee code',
                ),
              ),
            ),
            Expanded(child: _body(context, state)),
            // C01: the screen's one fade, under the list.
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, RvmSpacing.s3),
                child: TeamFadeButton(
                  label: 'Add an employee',
                  icon: Icons.person_add_alt_1_rounded,
                  block: true,
                  busy: state.submitting,
                  onPressed:
                      state.submitting ? null : () => _addEmployee(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WfhAllowancesState state) {
    final p = context.palette;
    final bloc = context.read<WfhAllowancesBloc>();
    final page = state.page;
    if (state.status == LoadStatus.initial ||
        (state.status == LoadStatus.loading && page == null)) {
      return const AppLoading(label: 'Loading the allowances…');
    }
    if (state.status == LoadStatus.failure && page == null) {
      // C03.
      return AppError(
        message: state.failure?.message ?? 'Could not load the allowances.',
        onRetry: () => bloc.add(WfhAllowancesLoadRequested(state.query)),
      );
    }
    final rows = page?.rows ?? const <HrWfhAllowance>[];
    if (rows.isEmpty) {
      return AppEmpty(
        icon: Icons.home_work_outlined,
        message: state.query.isEmpty
            ? 'No employee has work from home yet. Add one with the button below.'
            : 'No employee matches this search.',
      );
    }
    return RefreshIndicator(
      onRefresh: () => teamRefresh<WfhAllowancesState>(
        bloc,
        reload: () => bloc.add(WfhAllowancesLoadRequested(state.query)),
        answered: (s) => s.status != LoadStatus.loading,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
            RvmSpacing.s5, RvmSpacing.s3, RvmSpacing.s5, RvmSpacing.s3),
        children: [
          TeamListCard(rows: [
            for (final allowance in rows)
              _allowanceRow(allowance, busy: state.submitting),
          ]),
          if (page?.truncated == true)
            Padding(
              padding: const EdgeInsets.all(RvmSpacing.sm),
              child: Text(
                'Showing the first 200. Search to narrow the list.',
                textAlign: TextAlign.center,
                style: RvmType.caption.copyWith(color: p.textMuted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _allowanceRow(HrWfhAllowance allowance, {required bool busy}) {
    final p = context.palette;
    final e = allowance.employee;
    final where = [
      if (e.employeeCode != null) e.employeeCode!,
      if (e.branch != null) e.branch!.name,
      if (e.department != null) e.department!.name,
    ].join(' · ');
    return TeamListRow(
      leading: TeamAvatar(name: e.fullName, size: 40),
      title: e.fullName,
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (where.isNotEmpty)
              Text(where,
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
            const SizedBox(height: 3),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // C04.
                TeamPill(
                  label: allowance.enabled ? 'WFH on' : 'WFH off',
                  tone: allowance.enabled
                      ? TeamPillTone.success
                      : TeamPillTone.neutral,
                  dense: true,
                ),
                Text(
                  '${allowance.monthlyLimitDays} day'
                  '${allowance.monthlyLimitDays == 1 ? '' : 's'}/month',
                  style: RvmType.bodySm.copyWith(color: p.textMuted),
                ),
              ],
            ),
            if (allowance.note != null &&
                allowance.note!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  allowance.note!.trim(),
                  style: RvmType.caption.copyWith(color: p.textMuted),
                ),
              ),
          ],
        ),
      ),
      // C05.
      trailing: Switch(
        value: allowance.enabled,
        onChanged: busy
            ? null
            : (enabled) => _save(allowance, enabled: enabled),
      ),
      onTap: busy ? null : () => _edit(allowance),
    );
  }

  void _save(HrWfhAllowance allowance,
      {required bool enabled, int? days, String? note}) {
    context.read<WfhAllowancesBloc>().add(WfhAllowancesSaved(
          employeeId: allowance.employeeId,
          enabled: enabled,
          monthlyLimitDays: days ?? allowance.monthlyLimitDays,
          note: note ?? allowance.note,
        ));
  }

  Future<void> _edit(HrWfhAllowance allowance) async {
    final result = await showWfhAllowanceEditor(
      context,
      name: allowance.employee.fullName,
      enabled: allowance.enabled,
      days: allowance.monthlyLimitDays,
      note: allowance.note ?? '',
    );
    if (result == null || !mounted) return;
    _save(allowance,
        enabled: result.enabled, days: result.days, note: result.note);
  }

  Future<void> _addEmployee(BuildContext context) async {
    final picked = await showTeamSheet<OrgCard>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _EmployeePicker(),
    );
    if (picked == null || !context.mounted) return;
    final result = await showWfhAllowanceEditor(
      context,
      name: picked.fullName,
      enabled: true,
      days: 4,
      note: '',
    );
    if (result == null || !context.mounted) return;
    context.read<WfhAllowancesBloc>().add(WfhAllowancesSaved(
          employeeId: picked.id,
          enabled: result.enabled,
          monthlyLimitDays: result.days,
          note: result.note,
        ));
  }
}

/// The enable/disable + monthly-days editor. Returns null on cancel.
Future<({bool enabled, int days, String? note})?> showWfhAllowanceEditor(
  BuildContext context, {
  required String name,
  required bool enabled,
  required int days,
  required String note,
}) {
  return showTeamSheet<({bool enabled, int days, String? note})>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AllowanceEditor(
        name: name, enabled: enabled, days: days, note: note),
  );
}

class _AllowanceEditor extends StatefulWidget {
  const _AllowanceEditor({
    required this.name,
    required this.enabled,
    required this.days,
    required this.note,
  });
  final String name;
  final bool enabled;
  final int days;
  final String note;

  @override
  State<_AllowanceEditor> createState() => _AllowanceEditorState();
}

class _AllowanceEditorState extends State<_AllowanceEditor> {
  late bool _enabled = widget.enabled;
  late int _days = widget.days.clamp(1, 31);
  late final _note = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        left: RvmSpacing.s5,
        right: RvmSpacing.s5,
        top: 0,
        bottom: MediaQuery.of(context).viewInsets.bottom + RvmSpacing.s5,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TeamSheetHeader(
                title: 'Work from home · ${widget.name}',
                icon: Icons.home_work_outlined),
            const SizedBox(height: RvmSpacing.sm),
            Text(
              'The person can file up to this many days a month. Turning it '
              'off keeps the limit for the next switch-on.',
              style: RvmType.bodySm.copyWith(color: p.textMuted),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Work from home enabled'),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
            Row(
              children: [
                Expanded(
                  child: Text('Days a month',
                      style: RvmType.body.copyWith(color: p.text)),
                ),
                IconButton(
                  tooltip: 'One day fewer',
                  onPressed: _days <= 1 ? null : () => setState(() => _days--),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                SizedBox(
                  width: 40,
                  child: Text('$_days',
                      textAlign: TextAlign.center,
                      style: RvmType.h3.copyWith(color: p.text)),
                ),
                IconButton(
                  tooltip: 'One day more',
                  onPressed: _days >= 31 ? null : () => setState(() => _days++),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: RvmSpacing.sm),
            TeamField(
              label: 'Note for HR (optional)',
              child: TextField(
                controller: _note,
                maxLength: 300,
                buildCounter: TeamField.limitCounter,
              ),
            ),
            const SizedBox(height: RvmSpacing.s3),
            TeamDarkButton(
              label: 'Save allowance',
              block: true,
              onPressed: () => Navigator.pop(context, (
                enabled: _enabled,
                days: _days,
                note: _note.text.trim().isEmpty ? null : _note.text.trim(),
              )),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search the ESS directory for an employee to enable WFH for.
class _EmployeePicker extends StatefulWidget {
  const _EmployeePicker();

  @override
  State<_EmployeePicker> createState() => _EmployeePickerState();
}

class _EmployeePickerState extends State<_EmployeePicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  List<OrgCard> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(value));
  }

  Future<void> _run(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() {
        _results = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await getIt<EssRepository>().directory(query: q);
      if (!mounted) return;
      setState(() {
        _results = page.people;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not search. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        left: RvmSpacing.s5,
        right: RvmSpacing.s5,
        bottom: MediaQuery.of(context).viewInsets.bottom + RvmSpacing.md,
      ),
      child: ConstrainedBox(
        // Fit the sheet above the keyboard and scroll inside it at large
        // text: the search and its rows never overflow the sheet.
        constraints: BoxConstraints(
          maxHeight: (MediaQuery.sizeOf(context).height -
                  MediaQuery.viewInsetsOf(context).bottom -
                  120)
              .clamp(240.0, 420.0),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TeamSheetHeader(
                  title: 'Enable work from home',
                  icon: Icons.person_add_alt_1_rounded),
              const SizedBox(height: RvmSpacing.s3),
              TextField(
                controller: _search,
                autofocus: true,
                onChanged: _onSearch,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search by name or employee code',
                ),
              ),
              const SizedBox(height: RvmSpacing.sm),
              if (_loading)
                // No spinner: the kit's grey blocks while the search runs.
                const Padding(
                  padding: EdgeInsets.all(RvmSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TeamSkeleton.line(widthFactor: 0.7),
                      SizedBox(height: RvmSpacing.s3),
                      TeamSkeleton.line(widthFactor: 0.9),
                      SizedBox(height: RvmSpacing.s3),
                      TeamSkeleton.line(widthFactor: 0.5),
                    ],
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                      vertical: RvmSpacing.lg),
                  child: Center(
                      child: Text(_error!,
                          style: RvmType.body.copyWith(color: p.textMuted))),
                )
              else if (_results.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                      vertical: RvmSpacing.lg),
                  child: Center(
                    child: Text('Type a name to find a colleague.',
                        style: RvmType.body.copyWith(color: p.textMuted)),
                  ),
                )
              else
                for (final person in _results)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: TeamAvatar(name: person.fullName, size: 36),
                    title: Text(person.fullName),
                    subtitle: Text([
                      if (person.employeeCode != null) person.employeeCode!,
                      if (person.designation != null) person.designation!,
                      if (person.branch != null) person.branch!.name,
                    ].join(' · ')),
                    onTap: () => Navigator.pop(context, person),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
