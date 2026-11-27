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
    required this.courseNames,
    required this.origin,
    required this.autoDial,
  });

  final CrmSetup setup;
  final CrmLeadDetail lead;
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

  @override
  void initState() {
    super.initState();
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
            title: const Text('Call form'),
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
              _CrmCallLeadCard(lead: widget.lead),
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

  Future<void> _afterSaved(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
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
      if (next.lead == null) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Saved. No lead is waiting for you.')));
        router.go('/crm');
        return;
      }
      await startCrmCall(context, leadId: next.lead!.id, autoDial: true);
    } on Failure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
      router.go('/crm');
    }
  }

  static String _mmss(Duration value) =>
      '${value.inMinutes.toString().padLeft(2, '0')}:'
      '${(value.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// The lead's context above the call form (KP's call-form review): who the
/// caller is talking to, with the same information the web CRM shows.
///
/// The name, masked number and alternate, campaign and source, the stage and
/// tag, the owner, the queue status, the attempts, the next follow-up and the
/// last contact, the latest remark, and every filled custom field. The number
/// stays masked, as everywhere in the CRM; the real one only goes to the
/// dialer from `startCrmCall`.
class _CrmCallLeadCard extends StatelessWidget {
  const _CrmCallLeadCard({required this.lead});

  final CrmLeadDetail lead;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final summary = lead.summary;
    final phones = [
      summary.phoneMasked,
      if (lead.altPhoneMasked != null && lead.altPhoneMasked!.isNotEmpty)
        'Alt ${lead.altPhoneMasked}',
    ].where((value) => value.isNotEmpty).join(' · ');
    final campaign = [summary.campaignName, summary.source]
        .where((value) => value.isNotEmpty)
        .join(' · ');
    final status = _statusLabel(summary.status);
    final properties = [
      for (final entry in lead.properties.entries)
        if (entry.value.trim().isNotEmpty) entry,
    ];
    final remark = summary.latestRemark?.trim();
    return TeamCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TeamAvatar(name: summary.name, size: 44, twoInitials: true),
              const SizedBox(width: RvmSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TeamFitText(summary.name,
                        style: RvmType.h3.copyWith(color: p.text)),
                    if (phones.isNotEmpty)
                      TeamFitText(phones,
                          style: RvmType.mono.copyWith(color: p.textMuted)),
                    if (campaign.isNotEmpty)
                      TeamFitText(campaign,
                          style: RvmType.bodySm.copyWith(color: p.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: RvmSpacing.sm),
          Wrap(
            spacing: RvmSpacing.sm,
            runSpacing: RvmSpacing.sm,
            children: [
              TeamPill(label: summary.stageName, tone: TeamPillTone.dark),
              if (summary.tagName != null && summary.tagName!.isNotEmpty)
                TeamPill(label: summary.tagName!),
              if (summary.ownerName != null && summary.ownerName!.isNotEmpty)
                TeamPill(label: 'Owner: ${summary.ownerName}'),
              if (status != null) TeamPill(label: status),
              if (summary.attempts > 0)
                TeamPill(label: '${summary.attempts} attempts'),
              if (lead.whatsappOptOut)
                const TeamPill(
                    label: 'WhatsApp opted out', tone: TeamPillTone.warning),
            ],
          ),
          if (summary.nextFollowupAt != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            _factLine(
              context,
              icon: summary.overdue ? Icons.error_outline : Icons.schedule,
              text: 'Follow-up ${crmWhen(summary.nextFollowupAt!)}',
              danger: summary.overdue,
            ),
          ],
          if (summary.lastContactAt != null) ...[
            const SizedBox(height: RvmSpacing.sm),
            _factLine(
              context,
              icon: Icons.history_rounded,
              text: 'Last contact ${crmWhen(summary.lastContactAt!)}',
            ),
          ],
          if (remark != null && remark.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Text('“$remark”',
                style: RvmType.bodySm
                    .copyWith(color: p.textMuted, fontStyle: FontStyle.italic)),
          ],
          if (properties.isNotEmpty) ...[
            const SizedBox(height: RvmSpacing.sm),
            Divider(color: p.border, height: 1),
            const SizedBox(height: RvmSpacing.sm),
            for (final entry in properties)
              Padding(
                padding: const EdgeInsets.only(bottom: RvmSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 108,
                      child: Text(entry.key,
                          style: RvmType.caption.copyWith(color: p.textMuted)),
                    ),
                    const SizedBox(width: RvmSpacing.sm),
                    Expanded(
                      child: Text(entry.value,
                          style: RvmType.bodySm.copyWith(color: p.text)),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String? _statusLabel(String status) {
    if (status.isEmpty) return null;
    for (final bucket in CrmBucket.values) {
      if (bucket.wire == status) return bucket.label;
    }
    return status;
  }

  Widget _factLine(
    BuildContext context, {
    required IconData icon,
    required String text,
    bool danger = false,
  }) {
    final p = context.palette;
    return Row(
      children: [
        Icon(icon,
            size: RvmSize.iconSm, color: danger ? p.danger : p.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text,
              style: RvmType.bodySm.copyWith(
                color: danger ? p.danger : p.textMuted,
                fontWeight: danger ? FontWeight.w700 : FontWeight.w500,
              )),
        ),
      ],
    );
  }
}
