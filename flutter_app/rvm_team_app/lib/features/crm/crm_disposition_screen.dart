import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'bloc/crm_blocs.dart';
import 'crm_shared.dart';
import 'voice_remarks.dart';

/// The script answer choices (team_app #160), the same words as the web form.
const _educationOptions = <String>[
  '10th',
  '12th',
  'ITI',
  'Diploma',
  'B.Tech / B.E.',
  'B.Sc',
  'B.Com',
  'BA',
  'M.Tech',
  'MBA',
];

const _workExperienceOptions = <String>[
  'Fresher',
  '0–1 year',
  '1–3 years',
  '3–5 years',
  '5–10 years',
  '10+ years',
];

const _otherOption = 'Other';
const _courseOtherOption = 'Other (type below)';

/// `/crm/lead/:id/dispose?callId=&origin=` — the mandatory form after a call
/// (team_app #51, items 9–11). It reads the setup and the lead again, so a form
/// lost to an app kill comes back exactly as the server has it.
///
/// rvm-ds@1 template pass (team_app #156, plan step 18; kit
/// team.crm_disposition, 14 controls): the app bar "Call form" (also over
/// the loading blocks and the error) with the form timer at its end, then
/// the work area in the kit's order: the lead card (KP's call-form review:
/// the identity and context the web CRM shows, so the caller knows whom
/// they are calling); "Did the call connect?" with the Connected / Not
/// connected chips (C01, C02); when
/// connected, the form stack Stage, Tag, Remark (C03 to C05), the script
/// answers (C06 to C08) and the next follow-up as an outline button (C09)
/// or the final-stage note; when not, Why not? (C10), the try-again chips
/// (C11), the picked time as an outline button (C12) and the remark (C13);
/// then the server's message and "Save and finish", the screen's one fade
/// (C14). Fields sit on the white work area, their labels above them.
///
/// The form timer (#156 "keep the CRM form timer") counts up every second
/// as before, "Form mm:ss" in figures of one width, shell-muted on the app
/// bar and danger-on-shell after ten minutes, the same words and threshold.
/// It stays on the app bar, in sight while the form scrolls; the kit draws
/// it as a caption under the name.
class CrmDispositionScreen extends StatefulWidget {
  const CrmDispositionScreen({
    super.key,
    required this.leadId,
    required this.callId,
    this.origin = 'dialer',
    this.autoDial = false,
  });

  final int leadId;
  final int callId;
  final String origin;
  final bool autoDial;

  @override
  State<CrmDispositionScreen> createState() => _CrmDispositionScreenState();
}

class _CrmDispositionScreenState extends State<CrmDispositionScreen> {
  bool _loading = true;
  Failure? _failure;
  CrmSetup? _setup;
  CrmLeadDetail? _lead;
  CrmDispositionBloc? _bloc;
  List<String> _courseNames = CrmCourses.fallback;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bloc?.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    // The public course catalog is a convenience: the form opens from the
    // setup and the lead, and keeps the fallback when this read fails.
    _loadCourses();
    try {
      final results = await Future.wait([
        crmRepository().setup(),
        crmRepository().lead(widget.leadId),
      ]);
      if (!mounted) return;
      final setup = results[0] as CrmSetup;
      final lead = results[1] as CrmLeadDetail;
      final bloc = CrmDispositionBloc(
        repository: crmRepository(),
        setup: setup,
        callId: widget.callId,
        lead: lead,
        remarkIdempotencyKey: IdempotencyInterceptor.newKey(),
        autoDial: widget.autoDial,
      );
      setState(() {
        _setup = setup;
        _lead = lead;
        _bloc = bloc;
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

  Future<void> _loadCourses() async {
    try {
      final names = await crmRepository().courseNames();
      if (!mounted) return;
      setState(() => _courseNames = names);
    } catch (_) {
      // The fallback stays; a course can still be picked or typed.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (_loading) {
      // The kit's loading state: the app bar over grey blocks.
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Call form')),
        body: const AppLoading(label: 'Opening the form…'),
      );
    }
    if (_failure != null || _setup == null || _lead == null || _bloc == null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(title: const Text('Call form')),
        body: crmFailure(_failure, onRetry: _load),
      );
    }
    return BlocProvider.value(
      value: _bloc!,
      child: _CrmDispositionForm(
        setup: _setup!,
        lead: _lead!,
        callId: widget.callId,
        courseNames: _courseNames,
        origin: widget.origin,
        autoDial: widget.autoDial,
      ),
    );
  }
}

class _CrmDispositionForm extends StatefulWidget {
  const _CrmDispositionForm({
    required this.setup,
    required this.lead,
    required this.callId,
    required this.courseNames,
    required this.origin,
    required this.autoDial,
  });

  final CrmSetup setup;
  final CrmLeadDetail lead;
  final int callId;
  final List<String> courseNames;
  final String origin;
  final bool autoDial;

  @override
  State<_CrmDispositionForm> createState() => _CrmDispositionFormState();
}

class _CrmDispositionFormState extends State<_CrmDispositionForm> {
  final _remark = TextEditingController();
  final _education = TextEditingController();
  final _experience = TextEditingController();
  final _course = TextEditingController();
  Timer? _ticker;
  Duration _open = Duration.zero;
  bool _handledSaved = false;
  bool _educationOther = false;
  bool _experienceOther = false;
  bool _courseOther = false;
  CrmCallContext? _context;

  /// KP, 3 Dec 2026: "Save and reassign": who gets the lead once the call
  /// result is saved, and the key that sends the move once.
  ({String toUserId, String toName, String remark})? _handOver;
  String? _handOverKey;

  @override
  void initState() {
    super.initState();
    _context = CrmCallContextStore.take(widget.callId);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _open += const Duration(seconds: 1));
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _remark.dispose();
    _education.dispose();
    _experience.dispose();
    _course.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return BlocConsumer<CrmDispositionBloc, CrmDispositionState>(
      listenWhen: (a, b) => a.saved != b.saved || a.failure != b.failure,
      listener: (context, state) {
        if (state.saved && !_handledSaved) {
          _handledSaved = true;
          _afterSaved(context);
        } else if (state.failure != null && _handOver != null) {
          // The result was not saved, so the lead does not move either; the
          // caller fixes the form and chooses again.
          setState(() => _handOver = null);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(
                content: Text('Not saved, so the lead was not reassigned. '
                    'Fix the form, then tap Save and reassign again.')));
        }
      },
      builder: (context, state) {
        final draft = state.draft;
        final connected = draft.connected;
        final stages =
            widget.setup.connectedStages(widget.lead.summary.stageId);
        final stage =
            draft.stageId == null ? null : widget.setup.stage(draft.stageId!);
        final tags = stage?.tags ?? const <CrmTag>[];
        final muted = RvmType.body.copyWith(color: p.textMuted);
        final late = _open > const Duration(minutes: 10);
        return Scaffold(
          backgroundColor: p.bg,
          appBar: AppBar(
            // Pack 01 team.crm_disposition: "Dispose · [lead]" with the form
            // time in a dark pill at the end.
            title: Text('Dispose · ${widget.lead.summary.name}'),
            actions: [
              // #158: the Sales Knowledge Base while this call is open.
              IconButton(
                tooltip: 'Knowledge Base',
                onPressed: () => context.push('/crm/knowledge-base'),
                icon: const Icon(Icons.menu_book_outlined),
              ),
              Padding(
                padding: const EdgeInsets.only(right: RvmSpacing.md),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: p.shellSurface2,
                      borderRadius: BorderRadius.circular(RvmRadius.full),
                    ),
                    // The bar is 56 high and its actions take their width
                    // before the title: the timer grows with the text size up
                    // to 1.5 times, like the compact bar's title.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.5,
                      child: Text(
                        'Form ${_mmss(_open)}',
                        // On the app bar, so on the shell: the shell's muted
                        // and, after ten minutes, its danger colour (kit
                        // README "On dark use danger-on-shell"), bolder then
                        // so the change does not rest on colour alone. The
                        // kit's caption, in figures of one width so the
                        // ticking clock does not shift.
                        style: RvmType.caption.copyWith(
                          color: late ? p.dangerOnShell : p.shellMuted,
                          fontWeight: late ? FontWeight.w800 : null,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            // `.body{padding:var(--space-5);gap:var(--space-4)}`.
            padding: const EdgeInsets.all(RvmSpacing.s5),
            children: [
              // KP's call-form review: the caller must see whom they are
              // calling. The card carries the web lead's context (identity,
              // campaign, stage, owner and the filled details) above the form,
              // instead of the name alone.
              CrmLeadContextCard(
                summary: widget.lead.summary,
                altPhoneMasked: widget.lead.altPhoneMasked,
                properties: widget.lead.properties,
                whatsappOptOut: widget.lead.whatsappOptOut,
                // The card follows the form: the stage and status the caller
                // has just chosen, not the lead's original ones.
                stageName: stage?.name,
                statusLabel:
                    connected == null ? null : _statusFor(connected, stage),
              ),
              if (_context?.lastCall != null) ...[
                const SizedBox(height: RvmSpacing.md),
                const TeamSectionHeader(title: 'Last call'),
                const SizedBox(height: RvmSpacing.sm),
                _LastCallCard(call: _context!.lastCall!),
              ],
              const SizedBox(height: RvmSpacing.md),
              TeamFitText('Did the call connect?', style: muted),
              const SizedBox(height: RvmSpacing.md),
              // C01, C02 (`.chips`).
              Wrap(
                spacing: RvmSpacing.sm,
                // Rows of 48 px tap targets that touch: the pills
                // sit 12 apart (the kit draws 8, which 48 px targets
                // around 36 px chips cannot keep).
                runSpacing: 0,
                children: [
                  ChoiceChip(
                    selected: connected == true,
                    onSelected: (_) => context
                        .read<CrmDispositionBloc>()
                        .add(const CrmDispositionConnected(true)),
                    label: const TeamFitText('Connected', oneLine: true),
                  ),
                  ChoiceChip(
                    selected: connected == false,
                    onSelected: (_) => context
                        .read<CrmDispositionBloc>()
                        .add(const CrmDispositionConnected(false)),
                    label: const TeamFitText('Not connected', oneLine: true),
                  ),
                ],
              ),
              if (connected == true) ...[
                const SizedBox(height: RvmSpacing.md),
                // C03 to C05, the form stack (`.stack{gap:var(--space-3)}`).
                TeamField(
                  label: 'Stage',
                  child: DropdownButtonFormField<int>(
                    initialValue: draft.stageId,
                    isExpanded: true,
                    icon: TeamField.dropdownIcon,
                    decoration: TeamField.dropdownDecoration,
                    style: RvmType.body.copyWith(color: p.text),
                    iconEnabledColor: p.textMuted,
                    borderRadius: BorderRadius.circular(RvmRadius.md),
                    items: [
                      for (final stage in stages)
                        DropdownMenuItem(
                            value: stage.id,
                            child: Text(stage.name,
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (id) {
                      final stage = id == null ? null : widget.setup.stage(id);
                      if (stage != null) {
                        context
                            .read<CrmDispositionBloc>()
                            .add(CrmDispositionStage(stage));
                      }
                    },
                  ),
                ),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: RvmSpacing.s3),
                  TeamField(
                    label: 'Tag',
                    child: DropdownButtonFormField<int>(
                      initialValue: draft.tagId,
                      isExpanded: true,
                      icon: TeamField.dropdownIcon,
                      decoration: TeamField.dropdownDecoration,
                      style: RvmType.body.copyWith(color: p.text),
                      iconEnabledColor: p.textMuted,
                      borderRadius: BorderRadius.circular(RvmRadius.md),
                      items: [
                        for (final tag in tags)
                          DropdownMenuItem(
                              value: tag.id,
                              child: Text(tag.name,
                                  overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (id) => context
                          .read<CrmDispositionBloc>()
                          .add(CrmDispositionTag(id)),
                    ),
                  ),
                ],
                const SizedBox(height: RvmSpacing.s3),
                TeamField(
                  label: 'Remark (required)',
                  child: _remarkField(context),
                ),
                const SizedBox(height: RvmSpacing.md),
                // C06 to C08: the script answers, folded as before; open,
                // the kit's stack under its muted heading.
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  iconColor: p.textMuted,
                  collapsedIconColor: p.textMuted,
                  expansionAnimationStyle: RvmMotion.reduced(context)
                      ? AnimationStyle.noAnimation
                      : AnimationStyle(
                          duration: RvmMotion.base, curve: RvmMotion.curve),
                  title: TeamFitText('Script answers (optional)', style: muted),
                  children: [
                    _scriptAnswer(
                      label: 'Education',
                      value: draft.education,
                      other: _educationOther,
                      options: _educationOptions,
                      otherLabel: _otherOption,
                      controller: _education,
                      onValue: (value) => _chooseScript(education: value),
                      onTyped: (value) => _typeScript(education: value),
                      onOther: _otherEducation,
                    ),
                    const SizedBox(height: RvmSpacing.s3),
                    _scriptAnswer(
                      label: 'Work experience',
                      value: draft.workExperience,
                      other: _experienceOther,
                      options: _workExperienceOptions,
                      otherLabel: _otherOption,
                      controller: _experience,
                      onValue: (value) => _chooseScript(workExperience: value),
                      onTyped: (value) => _typeScript(workExperience: value),
                      onOther: _otherExperience,
                    ),
                    const SizedBox(height: RvmSpacing.s3),
                    _scriptAnswer(
                      label: 'Course package',
                      value: draft.coursePackage,
                      other: _courseOther,
                      options: _courseOptions(
                          _courseOther ? '' : draft.coursePackage),
                      otherLabel: _courseOtherOption,
                      controller: _course,
                      onValue: (value) => _chooseScript(coursePackage: value),
                      onTyped: (value) => _typeScript(coursePackage: value),
                      onOther: _otherCourse,
                    ),
                    const SizedBox(height: RvmSpacing.xs),
                  ],
                ),
                const SizedBox(height: RvmSpacing.md),
                if (!(stage?.isFinal ?? false))
                  // C09: outline-lg, full width, with the calendar.
                  TeamOutlineButton(
                    label: draft.nextFollowupAt == null
                        ? 'Set next follow-up (required)'
                        : 'Next follow-up: ${crmWhen(draft.nextFollowupAt!)}',
                    icon: Icons.calendar_today_outlined,
                    block: true,
                    onPressed: () => _pickFollowup(context, draft),
                  )
                else
                  TeamFitText('A converted or lost lead needs no follow-up.',
                      style: muted),
              ],
              if (connected == false) ...[
                const SizedBox(height: RvmSpacing.md),
                // C10.
                TeamField(
                  label: 'Why not?',
                  child: DropdownButtonFormField<String>(
                    initialValue: draft.reason,
                    isExpanded: true,
                    icon: TeamField.dropdownIcon,
                    decoration: TeamField.dropdownDecoration,
                    style: RvmType.body.copyWith(color: p.text),
                    iconEnabledColor: p.textMuted,
                    borderRadius: BorderRadius.circular(RvmRadius.md),
                    items: [
                      for (final reason in widget.setup.reasons)
                        DropdownMenuItem(
                            value: reason.code,
                            child: Text(reason.label,
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (code) {
                      if (code != null) {
                        context
                            .read<CrmDispositionBloc>()
                            .add(CrmDispositionReason(code));
                      }
                    },
                  ),
                ),
                const SizedBox(height: RvmSpacing.md),
                TeamFitText('Try again', style: muted),
                const SizedBox(height: RvmSpacing.md),
                // C11: the presets and "Pick a time" (`.chips`).
                Wrap(
                  spacing: RvmSpacing.sm,
                  // Rows of 48 px tap targets that touch: the pills
                  // sit 12 apart (the kit draws 8, which 48 px targets
                  // around 36 px chips cannot keep).
                  runSpacing: 0,
                  children: [
                    for (final preset in widget.setup.followupPresets)
                      ChoiceChip(
                        selected: draft.nextTry == preset.code,
                        onSelected: (_) => context
                            .read<CrmDispositionBloc>()
                            .add(CrmDispositionNextTry(preset.code)),
                        label: TeamFitText(preset.label, oneLine: true),
                      ),
                    ChoiceChip(
                      selected: draft.nextTry == 'pick',
                      onSelected: (_) => context
                          .read<CrmDispositionBloc>()
                          .add(const CrmDispositionNextTry('pick')),
                      label: const TeamFitText('Pick a time', oneLine: true),
                    ),
                  ],
                ),
                if (draft.nextTry == 'pick') ...[
                  const SizedBox(height: RvmSpacing.md),
                  // C12: outline-lg, full width, with the calendar.
                  TeamOutlineButton(
                    label: draft.nextFollowupAt == null
                        ? 'Pick date and time'
                        : crmWhen(draft.nextFollowupAt!),
                    icon: Icons.calendar_today_outlined,
                    block: true,
                    onPressed: () => _pickFollowup(context, draft),
                  ),
                ],
                const SizedBox(height: RvmSpacing.md),
                // C13.
                TeamField(label: 'Remark', child: _remarkField(context)),
              ],
              if (state.failure != null) ...[
                const SizedBox(height: RvmSpacing.md),
                // The server's or the form's message (`.cap`), in crimson:
                // it is an error.
                Text(state.failure!.message,
                    style: RvmType.caption.copyWith(color: p.danger)),
              ],
              const SizedBox(height: RvmSpacing.md),
              // C14: the screen's one fade, primary-lg, full width.
              TeamFadeButton(
                label: state.submitting ? 'Saving…' : 'Save and finish',
                block: true,
                onPressed: connected == null || state.submitting
                    ? null
                    : () => context
                        .read<CrmDispositionBloc>()
                        .add(const CrmDispositionSubmit()),
              ),
              const SizedBox(height: RvmSpacing.s3),
              // KP, 3 Dec 2026: "everyone can reassign to everyone", also from
              // the call form. Saves the result first, then gives the lead to
              // the person chosen (the web's call form does the same).
              TeamOutlineButton(
                label: _handOver != null && (state.submitting || state.saved)
                    ? 'Saving, then reassigning…'
                    : 'Save and reassign…',
                icon: Icons.person_add_alt_1_outlined,
                block: true,
                onPressed: connected == null || state.submitting || state.saved
                    ? null
                    : () => _saveAndReassign(context, draft),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The remark box (C05 when connected, C13 when not; one text for both):
  /// the kit's text-area (`.input.area`, about 96 high: three lines), up to
  /// five lines and 2000 letters, with "Speak the remark" at its end.
  Widget _remarkField(BuildContext context) => TextField(
        controller: _remark,
        minLines: 3,
        maxLines: 5,
        maxLength: 2000,
        buildCounter: TeamField.limitCounter,
        onChanged: (value) =>
            context.read<CrmDispositionBloc>().add(CrmDispositionRemark(value)),
        decoration: InputDecoration(
          suffixIcon: IconButton(
            tooltip: 'Speak the remark',
            onPressed: () => _speak(_remark),
            icon: const Icon(Icons.mic_none),
          ),
        ),
      );

  /// One script answer (C06 to C08): the kit's dropdown over the shared
  /// "Other" text box. A preset is sent as its own words; Other opens the
  /// box, whose trimmed value (at most 300 letters) is sent instead.
  Widget _scriptAnswer({
    required String label,
    required String value,
    required bool other,
    required List<String> options,
    required String otherLabel,
    required TextEditingController controller,
    required ValueChanged<String> onValue,
    required ValueChanged<String> onTyped,
    required VoidCallback onOther,
  }) {
    final p = context.palette;
    final showOther = other || (value.isNotEmpty && !options.contains(value));
    final selected = showOther ? otherLabel : (value.isEmpty ? null : value);
    final choices = [...options];
    if (!choices.contains(otherLabel)) choices.add(otherLabel);
    return TeamField(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: selected,
            isExpanded: true,
            icon: TeamField.dropdownIcon,
            decoration: TeamField.dropdownDecoration,
            style: RvmType.body.copyWith(color: p.text),
            iconEnabledColor: p.textMuted,
            borderRadius: BorderRadius.circular(RvmRadius.md),
            hint: const Text('Choose'),
            items: [
              for (final choice in choices)
                DropdownMenuItem(
                    value: choice,
                    child: Text(choice, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (next) {
              if (next == null) return;
              if (next == otherLabel) {
                onOther();
              } else {
                onValue(next);
              }
            },
          ),
          if (showOther) ...[
            const SizedBox(height: RvmSpacing.sm),
            TextField(
              controller: controller,
              maxLength: 300,
              buildCounter: TeamField.limitCounter,
              decoration: const InputDecoration(hintText: 'Type here'),
              onChanged: onTyped,
            ),
          ],
        ],
      ),
    );
  }

  /// The course names the server sent, plus a current value that the catalog
  /// no longer lists. "Other (type below)" is added by [_scriptAnswer].
  List<String> _courseOptions(String current) {
    final names = <String>{...widget.courseNames};
    if (current.isNotEmpty && current != _courseOtherOption) names.add(current);
    final sorted = names.toList()..sort();
    return sorted;
  }

  /// A preset chosen in a script dropdown. Leaving Other hides and clears its
  /// box, so a stale typed value is never sent.
  void _chooseScript({
    String? education,
    String? workExperience,
    String? coursePackage,
  }) {
    if (education != null) {
      setState(() {
        _educationOther = false;
        _education.clear();
      });
    }
    if (workExperience != null) {
      setState(() {
        _experienceOther = false;
        _experience.clear();
      });
    }
    if (coursePackage != null) {
      setState(() {
        _courseOther = false;
        _course.clear();
      });
    }
    context.read<CrmDispositionBloc>().add(CrmDispositionScript(
          education: education,
          workExperience: workExperience,
          coursePackage: coursePackage,
        ));
  }

  /// Text typed in an Other box. The box is already open, so this only sends
  /// the answer; the draft trims it and leaves a blank out.
  void _typeScript({
    String? education,
    String? workExperience,
    String? coursePackage,
  }) {
    context.read<CrmDispositionBloc>().add(CrmDispositionScript(
          education: education,
          workExperience: workExperience,
          coursePackage: coursePackage,
        ));
  }

  void _otherEducation() {
    if (_educationOther) return;
    setState(() => _educationOther = true);
    _education.clear();
    context
        .read<CrmDispositionBloc>()
        .add(const CrmDispositionScript(education: ''));
  }

  void _otherExperience() {
    if (_experienceOther) return;
    setState(() => _experienceOther = true);
    _experience.clear();
    context
        .read<CrmDispositionBloc>()
        .add(const CrmDispositionScript(workExperience: ''));
  }

  void _otherCourse() {
    if (_courseOther) return;
    setState(() => _courseOther = true);
    _course.clear();
    context
        .read<CrmDispositionBloc>()
        .add(const CrmDispositionScript(coursePackage: ''));
  }

  Future<void> _speak(TextEditingController controller) async {
    final text = await VoiceRemarks.listen();
    if (text == null || !mounted) return;
    final current = controller.text.trim();
    controller.text = current.isEmpty ? text : '$current $text';
    controller.selection =
        TextSelection.collapsed(offset: controller.text.length);
    context
        .read<CrmDispositionBloc>()
        .add(CrmDispositionRemark(controller.text));
  }

  Future<void> _pickFollowup(
      BuildContext context, CrmDispositionDraft draft) async {
    final initial =
        draft.nextFollowupAt ?? DateTime.now().add(const Duration(hours: 1));
    final at = await pickCrmDateTime(context, initial);
    if (at != null && context.mounted) {
      context.read<CrmDispositionBloc>().add(CrmDispositionFollowup(at));
    }
  }

  /// "Save and reassign…": a form that cannot be saved shows its message as
  /// Save does; otherwise the caller chooses the person and says why, and the
  /// form is saved. The lead moves in [_afterSaved], once the result is in.
  Future<void> _saveAndReassign(
      BuildContext context, CrmDispositionDraft draft) async {
    final bloc = context.read<CrmDispositionBloc>();
    if (draft.validate() != null) {
      bloc.add(const CrmDispositionSubmit());
      return;
    }
    final choice = await showTeamDialog<
        ({String toUserId, String toName, String remark})>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReassignDialog(exclude: widget.lead.summary.ownerId),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _handOver = choice;
      _handOverKey = IdempotencyInterceptor.newKey();
    });
    bloc.add(const CrmDispositionSubmit());
  }

  /// After the result is saved: gives the lead to the person chosen. The
  /// saved result never waits on it; a refusal is said, and the lead can be
  /// reassigned again from the web's My Leads.
  Future<String?> _reassignAfterSave() async {
    final handOver = _handOver;
    if (handOver == null) return null;
    try {
      final moved = await crmRepository().reassign(
          widget.lead.id, handOver.toUserId, handOver.remark,
          idempotencyKey: _handOverKey);
      return moved
          ? 'Saved. The lead is now with ${handOver.toName}.'
          : 'Saved. The lead was already with ${handOver.toName}.';
    } on Failure catch (failure) {
      return 'Saved, but the lead was not reassigned: ${failure.message}';
    }
  }

  Future<void> _afterSaved(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final reassigned = await _reassignAfterSave();
    if (reassigned != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(reassigned)));
    }
    // The saved call changed the home counts and the caller's scores. The CRM
    // home keeps its route (and its bloc) under this form, so tell it to reload
    // at once instead of showing the pre-call numbers when it comes back.
    crmRefreshBusOrNull()?.callSaved();
    if (!widget.autoDial) {
      router.go('/crm');
      return;
    }
    try {
      final next = await crmRepository().next();
      if (!context.mounted) return;
      if (next.reason == 'disposition_pending') {
        final opened = await finishOpenCrmCall(context);
        if (opened) return;
        if (context.mounted) {
          messenger.showSnackBar(const SnackBar(
              content: Text("Finish the open call's form first.")));
        }
        router.go('/crm');
        return;
      }
      if (next.lead == null) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Saved. No lead is waiting for you.')));
        router.go('/crm');
        return;
      }
      await startCrmCall(context,
          leadId: next.lead!.id,
          lead: next.lead!.summary,
          altPhoneMasked: next.lead!.altPhoneMasked,
          properties: next.lead!.properties,
          whatsappOptOut: next.lead!.whatsappOptOut,
          autoDial: true);
    } on Failure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
      router.go('/crm');
    }
  }

  /// The status the card shows for the form's choice. A connected call takes
  /// its chosen stage's wording, so picking Converted (or any other stage)
  /// stops the card saying "In progress"; a call that did not connect says so.
  static String _statusFor(bool connected, CrmStage? stage) {
    if (!connected) return 'Not connected';
    return switch (stage?.kind) {
      CrmStageKind.converted => 'Converted',
      CrmStageKind.lost => 'Lost',
      CrmStageKind.notConnected => 'Not connected',
      CrmStageKind.inProgress => 'In progress',
      _ => 'Open',
    };
  }

  static String _mmss(Duration value) =>
      '${value.inMinutes.toString().padLeft(2, '0')}:'
      '${(value.inSeconds % 60).toString().padLeft(2, '0')}';
}


/// "Save and reassign…" (KP, 3 Dec 2026): whom the lead goes to and why.
/// The people are everyone who can work leads (`GET /crm/reassign/people`),
/// without the lead's owner now; the remark (3 to 300 letters) stays on the
/// lead's history. Closes by its buttons only.
class _ReassignDialog extends StatefulWidget {
  const _ReassignDialog({required this.exclude});

  /// The lead's owner now, left out of the list.
  final String? exclude;

  @override
  State<_ReassignDialog> createState() => _ReassignDialogState();
}

class _ReassignDialogState extends State<_ReassignDialog> {
  final _remark = TextEditingController();
  List<CrmReassignPerson>? _people;
  String? _error;
  String? _to;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final people = await crmRepository().reassignPeople();
      if (!mounted) return;
      final owner = widget.exclude?.toLowerCase();
      setState(() => _people = [
            for (final person in people)
              if (person.userId.toLowerCase() != owner) person,
          ]);
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    }
  }

  bool get _ready => _to != null && _remark.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final people = _people;
    return AlertDialog(
      scrollable: true,
      title: const Text('Reassign this lead'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Text(_error!, style: RvmType.bodySm.copyWith(color: p.danger)),
            const SizedBox(height: RvmSpacing.sm),
            TeamOutlineButton(label: 'Try again', onPressed: _load),
          ] else if (people == null)
            Text('Loading the people…',
                style: RvmType.bodySm.copyWith(color: p.textMuted))
          else
            TeamField(
              label: 'Give the lead to',
              child: DropdownButtonFormField<String>(
                initialValue: _to,
                isExpanded: true,
                icon: TeamField.dropdownIcon,
                decoration: TeamField.dropdownDecoration,
                style: RvmType.body.copyWith(color: p.text),
                iconEnabledColor: p.textMuted,
                borderRadius: BorderRadius.circular(RvmRadius.md),
                hint: const Text('Choose'),
                items: [
                  for (final person in people)
                    DropdownMenuItem(
                        value: person.userId,
                        child: Text('${person.name} · ${person.levelLabel}',
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) => setState(() => _to = id),
              ),
            ),
          const SizedBox(height: RvmSpacing.s3),
          TeamField(
            label: 'Why is it moving? (required)',
            child: TextField(
              controller: _remark,
              minLines: 2,
              maxLines: 4,
              maxLength: 300,
              buildCounter: TeamField.limitCounter,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: RvmSpacing.sm),
          Text(
              'The call result is saved as yours first. Then the lead goes to '
              'them with its follow-up, and they are told.',
              style: RvmType.caption.copyWith(color: p.textMuted)),
        ],
      ),
      actions: [
        TeamDialogActions(
          confirmLabel: 'Save and reassign',
          onConfirm: !_ready
              ? null
              : () {
                  final to = _to!;
                  final name = _people!
                      .firstWhere((person) => person.userId == to)
                      .name;
                  Navigator.of(context).pop((
                    toUserId: to,
                    toName: name,
                    remark: _remark.text.trim(),
                  ));
                },
        ),
      ],
    );
  }
}

/// Pack 01 calling: the last saved call's context (who, outcome, remark and
/// the script answers), carried by the start-call reply.
class _LastCallCard extends StatelessWidget {
  const _LastCallCard({required this.call});

  final CrmPreviousCall call;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final script = [
      if ((call.script['education'] ?? '').toString().isNotEmpty)
        ('Education', call.script['education'].toString()),
      if ((call.script['work_experience'] ?? '').toString().isNotEmpty)
        ('Work experience', call.script['work_experience'].toString()),
      if ((call.script['course_package'] ?? '').toString().isNotEmpty)
        ('Course package', call.script['course_package'].toString()),
    ];
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeamInfoRow(
            label: 'When',
            value: call.at == null ? 'Earlier' : crmWhen(call.at!),
          ),
          if (call.byName != null && call.byName!.isNotEmpty)
            TeamInfoRow(label: 'By', value: call.byName!),
          TeamInfoRow(
            label: 'Outcome',
            value: call.connected ? 'Connected' : 'Not connected',
          ),
          if (call.reason != null && call.reason!.isNotEmpty)
            TeamInfoRow(label: 'Reason', value: call.reason!),
          if (call.remark != null && call.remark!.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text(call.remark!,
                style: RvmType.body.copyWith(color: p.text)),
          ],
          if (script.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            for (final row in script)
              TeamInfoRow(label: row.$1, value: row.$2),
          ],
        ],
      ),
    );
  }
}
