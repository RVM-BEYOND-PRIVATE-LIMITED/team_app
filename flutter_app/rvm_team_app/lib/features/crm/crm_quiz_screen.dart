import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../bloc/crm_module_bloc.dart';
import '../../domain/quiz_models.dart';
import '../../widgets/states.dart';
import '../../widgets/team_kit.dart';
import 'crm_module_access.dart';
import 'crm_knowledge_base_screen.dart';
import 'crm_shared.dart';

/// The widest a quiz row's end (a status, a percentage) may grow: about a
/// third of a 320 px phone's row, so at large text the row's own words keep
/// the rest.
const double _endWidth = 96;

/// The caller's quiz of the day (#152, Scheduler_Backend #692).
///
/// rvm-ds@1 (team_app #156, plan step 18): added after the design's
/// inventory, so it has no kit drawing ("needs design", plan 5.3); it wears
/// the kit's parts. Waiting, none waiting and time up are the kit's centred
/// state (the icon in a 64 px circle, the h3, the line) with their one
/// button: "Start" is the orange fade, "Refresh" and "Close" the dark pill
/// (as the kit's error state draws its retry). The question: the countdown
/// in a card, its figures of one width, crimson from ten seconds (the same
/// threshold and words); the question as the h3 and the options as outline
/// pills on the work area. Back stays blocked while a question is open.
class CrmQuizScreen extends StatefulWidget {
  const CrmQuizScreen({super.key});

  @override
  State<CrmQuizScreen> createState() => _CrmQuizScreenState();
}

class _CrmQuizScreenState extends State<CrmQuizScreen> {
  QuizRound? _round;
  QuizOpened? _opened;
  QuizAnswerResult? _result;
  Timer? _timer;
  int _secondsLeft = 0;
  bool _loading = true;
  bool _busy = false;
  bool _timeUp = false;
  String? _error;

  bool get _inQuestion => _opened != null && _result == null && !_timeUp;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final current = await crmRepository().quizCurrentSafe();
      if (!mounted) return;
      if (current.failure != null) {
        setState(() => _error = current.failure!.message);
      } else {
        final round = current.data?.round;
        setState(() => _round = round);
        if (round != null && round.isOpen) {
          _begin(
            QuizOpened(
              roundId: round.id,
              question: round.question!,
              options: round.options,
              deadlineAt: round.deadlineAt,
              secondsLeft: round.secondsLeft ?? round.answerSeconds,
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load the quiz.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _start() async {
    final round = _round;
    if (round == null || _busy) return;
    setState(() => _busy = true);
    try {
      final opened = await crmRepository().quizOpen(
        round.id,
        idempotencyKey:
            'quiz-open-${round.id}-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      _begin(opened);
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            error is Failure ? error.message : 'Could not start the quiz.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _begin(QuizOpened opened) {
    _timer?.cancel();
    _opened = opened;
    _result = null;
    _timeUp = false;
    _secondsLeft = opened.secondsLeft.clamp(0, 600);
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    if (_secondsLeft <= 0) {
      _timer?.cancel();
      setState(() => _timeUp = true);
      return;
    }
    setState(() => _secondsLeft -= 1);
  }

  Future<void> _answer(int index) async {
    final opened = _opened;
    if (opened == null || _busy || _result != null || _timeUp) return;
    _timer?.cancel();
    setState(() => _busy = true);
    try {
      final result = await crmRepository().quizAnswer(
        opened.roundId,
        index,
        idempotencyKey:
            'quiz-answer-${opened.roundId}-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            error is Failure ? error.message : 'Could not save the answer.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: !_inQuestion,
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          title: const Text('Quiz of the day'),
          automaticallyImplyLeading: !_inQuestion,
        ),
        body: _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const AppLoading(label: 'Looking for your quiz…');
    if (_error != null) {
      return AppError(message: _error!, onRetry: _load);
    }
    if (_result != null) {
      return _ResultView(result: _result!, onClose: () => context.pop());
    }
    if (_timeUp) {
      return _CenterCard(
        icon: Icons.timer_off_outlined,
        title: 'Time is up',
        body: 'This quiz is marked missed. It will count in your results.',
        action: 'Close',
        onAction: () => context.pop(),
      );
    }
    final opened = _opened;
    if (opened != null) {
      final p = context.palette;
      final last = _secondsLeft <= 10;
      return ListView(
        // `.body{padding:var(--space-5);gap:var(--space-4)}`.
        padding: const EdgeInsets.all(RvmSpacing.s5),
        children: [
          // The countdown: Outfit, figures of one width so the ticking
          // seconds do not shift; crimson from ten seconds, bolder then so
          // the change does not rest on colour alone. The clock and "1
          // question" share the room in two halves: the clock at the
          // card's start, the words ending at its far edge (a loose clock
          // slot left its unused half after the words, mid-card; #156
          // review).
          TeamCard(
            child: Row(
              children: [
                Icon(Icons.timer_outlined,
                    size: RvmSize.iconLg, color: last ? p.danger : p.text),
                const SizedBox(width: RvmSpacing.sm),
                // Never a digit lost: at large text on a narrow phone the
                // clock is drawn smaller rather than cut.
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        _clock(_secondsLeft),
                        style: RvmType.h2.copyWith(
                          color: last ? p.danger : p.text,
                          fontWeight: last ? FontWeight.w700 : null,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: RvmSpacing.sm),
                Expanded(
                  child: TeamFitText('1 question',
                      textAlign: TextAlign.end,
                      style: RvmType.bodySm.copyWith(color: p.textMuted)),
                ),
              ],
            ),
          ),
          const SizedBox(height: RvmSpacing.md),
          Text(opened.question, style: RvmType.h3.copyWith(color: p.text)),
          const SizedBox(height: RvmSpacing.md),
          for (var i = 0; i < opened.options.length; i++) ...[
            if (i > 0) const SizedBox(height: RvmSpacing.s3),
            _OptionButton(
              label: '${String.fromCharCode(65 + i)}. ${opened.options[i]}',
              onPressed: _busy ? null : () => _answer(i),
            ),
          ],
          const SizedBox(height: RvmSpacing.md),
          Text(
            'The Knowledge Base is hidden until you answer.',
            style: RvmType.caption.copyWith(color: p.textMuted),
          ),
        ],
      );
    }
    final round = _round;
    if (round == null) {
      return _CenterCard(
        icon: Icons.quiz_outlined,
        title: 'No quiz waiting',
        body: 'A quiz arrives twice a day, inside your shift.',
        action: 'Refresh',
        onAction: _load,
      );
    }
    return _CenterCard(
      icon: Icons.quiz_outlined,
      title: 'Quiz of the day',
      body:
          'One question. You have ${round.answerSeconds} seconds once you start.',
      action: 'Start',
      onAction: _start,
      busy: _busy,
      main: true,
    );
  }

  static String _clock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

/// A quiz state in the kit's centred state (components.html `state`, the
/// `.center` block): the icon in a 64 px circle, the [title] as the h3, the
/// [body] in body-sm muted and the [action] button. [main] makes it the
/// screen's one fade ("Start"); otherwise it is the dark pill at the
/// secondary size, as the kit's error state draws its retry.
class _CenterCard extends StatelessWidget {
  const _CenterCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
    this.busy = false,
    this.main = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;
  final bool busy;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamStateFrame(
      icon: icon,
      children: [
        TeamFitText(title,
            textAlign: TextAlign.center,
            style: RvmType.h3.copyWith(color: p.text)),
        TeamFitText(body,
            textAlign: TextAlign.center,
            style: RvmType.bodySm.copyWith(color: p.textMuted)),
        if (main)
          TeamFadeButton(
              label: action, busy: busy, onPressed: busy ? null : onAction)
        else
          TeamDarkButton(
              label: action,
              size: TeamButtonSize.md,
              busy: busy,
              onPressed: busy ? null : onAction),
      ],
    );
  }
}

/// One answer: a full-width outline pill on the work area (components.html
/// `.btn-outline`, the theme's), its words at the start and wrapping
/// between words (a word too long for the pill at large text shrinks, to
/// its 100 % size at most, as on every kit button: "B. Micrometer" broke
/// as "Micromete / r" at text x3; #156 review), the kit's press scale
/// (0.97 in 120 ms; none under reduce motion).
class _OptionButton extends StatefulWidget {
  const _OptionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_OptionButton> createState() => _OptionButtonState();
}

class _OptionButtonState extends State<_OptionButton> {
  final _states = WidgetStatesController();

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TeamPressScale(
        statesController: _states,
        child: OutlinedButton(
          statesController: _states,
          onPressed: widget.onPressed,
          style: OutlinedButton.styleFrom(
            alignment: AlignmentDirectional.centerStart,
            minimumSize: const Size.fromHeight(RvmSize.controlLg),
            padding: const EdgeInsets.symmetric(
                horizontal: RvmSpacing.s5, vertical: RvmSpacing.sm),
            textStyle: RvmType.buttonLg,
          ),
          child: TeamFitText(widget.label),
        ),
      );
}

/// The answer's result: "Correct" on the kit's good-news card (the yellow
/// tint, dark words), "Not this time" or "Missed" on the soft grey with the
/// crimson mark; then why, the Knowledge Base section as a row, and Close
/// as the dark pill.
class _ResultView extends StatelessWidget {
  const _ResultView({required this.result, required this.onClose});
  final QuizAnswerResult result;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final correct = result.correct == true;
    return ListView(
      padding: const EdgeInsets.all(RvmSpacing.s5),
      children: [
        TeamCard(
          variant: correct ? TeamCardVariant.goodNews : TeamCardVariant.surface,
          child: Column(
            children: [
              Icon(
                correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 48,
                color: correct ? p.text : p.danger,
              ),
              const SizedBox(height: RvmSpacing.sm),
              TeamFitText(
                correct
                    ? 'Correct'
                    : result.status == 'missed'
                        ? 'Missed'
                        : 'Not this time',
                textAlign: TextAlign.center,
                style: RvmType.h2.copyWith(color: p.text),
              ),
              if (result.correctIndex != null)
                TeamFitText(
                    'The answer was ${String.fromCharCode(65 + result.correctIndex!)}',
                    textAlign: TextAlign.center,
                    style: RvmType.body.copyWith(color: p.text)),
            ],
          ),
        ),
        if (result.explanation != null && result.explanation!.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Why', style: RvmType.h3.copyWith(color: p.text)),
                const SizedBox(height: RvmSpacing.xs),
                Text(result.explanation!,
                    style: RvmType.body.copyWith(color: p.text)),
              ],
            ),
          ),
        ],
        if (result.kbSection != null && result.kbSection!.isNotEmpty) ...[
          const SizedBox(height: RvmSpacing.md),
          TeamListCard(rows: [
            TeamListRow(
              icon: Icons.menu_book_outlined,
              title: 'Read this section',
              subtitle: result.kbSection!,
            ),
          ]),
        ],
        const SizedBox(height: RvmSpacing.lg),
        TeamDarkButton(label: 'Close', block: true, onPressed: onClose),
      ],
    );
  }
}

/// "My quiz" (#152 item 4): today, week, month, streak and history.
///
/// rvm-ds@1 (team_app #156, plan step 18), "needs design" (added after the
/// design's inventory): the three tallies as soft grey cards (label,
/// answered of rounds in Outfit, accuracy), the streak card, then "History"
/// as the kit's section heading over its rows in one card (an icon box with
/// the tick, or the cross in crimson; the section and the date; the status
/// at the end).
class CrmQuizMeScreen extends StatefulWidget {
  const CrmQuizMeScreen({super.key});
  @override
  State<CrmQuizMeScreen> createState() => _CrmQuizMeScreenState();
}

class _CrmQuizMeScreenState extends State<CrmQuizMeScreen> {
  QuizMe? _me;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final me = await crmRepository().quizMe();
      if (mounted) setState(() => _me = me);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error is Failure
            ? error.message
            : 'Could not load your quiz scores.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('My quiz')),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? AppError(message: _error!, onRetry: _load)
              : ListView(
                  // `.body{padding:var(--space-5);gap:var(--space-4)}`.
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  children: [
                    _Tallies(tallies: [
                      ('Today', _me!.today),
                      ('This week', _me!.week),
                      ('This month', _me!.month),
                    ]),
                    const SizedBox(height: RvmSpacing.md),
                    TeamCard(
                      child: TeamFitText(
                        'Streak: ${_me!.streak} correct in a row',
                        style: RvmType.body.copyWith(
                            fontWeight: FontWeight.w700, color: p.text),
                      ),
                    ),
                    const SizedBox(height: RvmSpacing.md),
                    const TeamSectionHeader(title: 'History'),
                    if (_me!.history.isNotEmpty) ...[
                      const SizedBox(height: RvmSpacing.s3),
                      TeamListCard(rows: [
                        for (final item in _me!.history)
                          TeamListRow(
                            leading: TeamIconBadge(
                              icon: item.correct == true
                                  ? Icons.check_circle_outline
                                  : Icons.cancel_outlined,
                              color: item.correct == true ? p.text : p.danger,
                            ),
                            title: item.kbSection ?? 'Quiz',
                            subtitle: item.date,
                            // The row's end (`.row .end`, muted): at
                            // most a third of a 320 px phone's row, its
                            // word shrinking to fit at large text.
                            trailing: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: _endWidth),
                              child: TeamFitText(item.status,
                                  textAlign: TextAlign.end,
                                  style: RvmType.bodySm
                                      .copyWith(color: p.textMuted)),
                            ),
                          ),
                      ]),
                    ],
                  ],
                ),
    );
  }
}

/// The three tallies: side by side in equal cards (the same height) while
/// each one's words fit its third (the labels may wrap between words),
/// otherwise one under the other at the full width, so at large text on a
/// narrow phone no number is shrunk apart from the others or cut.
class _Tallies extends StatelessWidget {
  const _Tallies({required this.tallies});

  final List<(String, QuizTally)> tallies;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final room = (box.maxWidth - (tallies.length - 1) * RvmSpacing.sm) /
              tallies.length -
          _Tally.padding.horizontal;
      final scaler = MediaQuery.textScalerOf(context);
      final direction = Directionality.of(context);
      double width(String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        final w = painter.width;
        painter.dispose();
        return w;
      }

      final sideBySide = tallies.every((t) =>
          width(_Tally.countOf(t.$2), _Tally.countStyle) <= room &&
          width(_Tally.accuracyOf(t.$2), RvmType.bodySm) <= room &&
          t.$1.split(' ').every((w) => width(w, RvmType.caption) <= room));
      final cards = [
        for (final (label, tally) in tallies)
          _Tally(label: label, tally: tally),
      ];
      if (!sideBySide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: RvmSpacing.sm),
              cards[i],
            ],
          ],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: RvmSpacing.sm),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      );
    });
  }
}

/// One tally (a soft grey card): its label in the caption, answered of
/// rounds in Outfit (figures of one width), the accuracy in body-sm.
///
/// Side by side the three cards are one height: the label stays at the
/// top and the figures at the bottom, so where one label wraps to two
/// lines (a 320 px phone: "This month") the counts and the accuracies of
/// the three still share their lines (centred, the wrapped card's figures
/// sat 8 px lower; #156 review). Alone in its height (stacked) it is the
/// same as before.
class _Tally extends StatelessWidget {
  const _Tally({required this.label, required this.tally});
  final String label;
  final QuizTally tally;

  static const padding = EdgeInsets.all(RvmSpacing.s3);

  static final countStyle =
      RvmType.h3.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static String countOf(QuizTally tally) => '${tally.answered}/${tally.rounds}';

  static String accuracyOf(QuizTally tally) =>
      '${tally.accuracy?.toStringAsFixed(0) ?? '—'}%';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TeamCard(
      padding: padding,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TeamFitText(label,
              textAlign: TextAlign.center,
              style: RvmType.caption.copyWith(color: p.textMuted)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: RvmSpacing.xs),
              TeamFitText(countOf(tally),
                  textAlign: TextAlign.center,
                  style: countStyle.copyWith(color: p.text)),
              TeamFitText(accuracyOf(tally),
                  textAlign: TextAlign.center,
                  style: RvmType.bodySm.copyWith(color: p.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Team leaders and above: today's team results (#152 item 5).
///
/// rvm-ds@1 (team_app #156, plan step 18), "needs design" (added after the
/// design's inventory): the team's accuracy as the h3, then each person as
/// a kit row in one card (the name, answered and missed, the accuracy at
/// the end in Outfit), in the order the server sends.
class CrmQuizResultsScreen extends StatefulWidget {
  const CrmQuizResultsScreen({super.key});
  @override
  State<CrmQuizResultsScreen> createState() => _CrmQuizResultsScreenState();
}

class _CrmQuizResultsScreenState extends State<CrmQuizResultsScreen> {
  QuizResults? _results;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final from = now.subtract(const Duration(days: 6));
    _load(from, now);
  }

  Future<void> _load(DateTime from, DateTime to) async {
    String day(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    try {
      final results =
          await crmRepository().quizResults(from: day(from), to: day(to));
      if (mounted) setState(() => _results = results);
    } catch (error) {
      if (mounted) {
        setState(() => _error =
            error is Failure ? error.message : 'Could not load the results.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Quiz results')),
      body: _loading
          ? const AppLoading()
          : _error != null
              ? AppError(
                  message: _error!,
                  onRetry: () {
                    final now = DateTime.now();
                    setState(() => _loading = true);
                    _load(now.subtract(const Duration(days: 6)), now);
                  },
                )
              : ListView(
                  // `.body{padding:var(--space-5);gap:var(--space-4)}`.
                  padding: const EdgeInsets.all(RvmSpacing.s5),
                  children: [
                    TeamFitText(
                      'Accuracy ${_results!.accuracy?.toStringAsFixed(0) ?? '—'}% · last 7 days',
                      style: RvmType.h3.copyWith(color: p.text),
                    ),
                    if (_results!.people.isNotEmpty) ...[
                      const SizedBox(height: RvmSpacing.s3),
                      TeamListCard(rows: [
                        for (final person in _results!.people)
                          TeamListRow(
                            title: person.name,
                            subtitle:
                                '${person.answered} answered · ${person.missed} missed',
                            // At most a third of a 320 px phone's row;
                            // the figure shrinks to fit at large text.
                            trailing: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: _endWidth),
                              child: TeamFitText(
                                '${person.accuracy?.toStringAsFixed(0) ?? '—'}%',
                                textAlign: TextAlign.end,
                                style: RvmType.h3.copyWith(
                                    color: p.text,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ]),
                              ),
                            ),
                          ),
                      ]),
                    ],
                  ],
                ),
    );
  }
}

/// A card on the dialer's home when a round is waiting (#152 item 1).
class CrmQuizCard extends StatefulWidget {
  const CrmQuizCard({super.key, required this.hasOpenCall});

  final bool hasOpenCall;

  @override
  State<CrmQuizCard> createState() => _CrmQuizCardState();
}

class _CrmQuizCardState extends State<CrmQuizCard> {
  Timer? _poll;
  QuizRound? _round;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(minutes: 1), (_) => _load());
  }

  @override
  void didUpdateWidget(covariant CrmQuizCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hasOpenCall != widget.hasOpenCall && !widget.hasOpenCall) {
      _load();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final result = await crmRepository().quizCurrentSafe();
    if (!mounted) return;
    setState(() => _round = result.failure == null ? result.data?.round : null);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hasOpenCall) return const SizedBox.shrink();
    final round = _round;
    if (round == null) return const SizedBox.shrink();
    final open = round.isOpen;
    // CRM home's highlight card (rvm-ds@1, team_app #156 step 15); the quiz
    // came after the design's inventory: "needs design" (plan 5.3).
    return Padding(
      padding: const EdgeInsets.only(bottom: RvmSpacing.md),
      child: CrmNoteCard(
        icon: Icons.quiz_outlined,
        title: open ? 'Quiz in progress' : 'Quiz of the day',
        subtitle: open
            ? 'Continue before the timer ends.'
            : 'One question. Start when you are ready.',
        onTap: () async {
          await context.push('/crm/quiz');
          _load();
        },
      ),
    );
  }
}

/// One row the CRM hub can show: only for a tab `GET /crm/module` lists.
class CrmHubEntry {
  const CrmHubEntry({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}

/// The hub's tab entries (#161). A tab the server does not list has no row;
/// `quiz_questions` has no app screen, so it is absent too. `dashboard` and
/// `audit` (and any unknown tab) stay on the web.
const Map<String, CrmHubEntry> crmHubEntries = {
  'quiz_me': CrmHubEntry(
    title: 'My quiz',
    subtitle: 'Today, this week and your streak',
    icon: Icons.quiz_outlined,
    route: '/crm/quiz/me',
  ),
  'quiz_results': CrmHubEntry(
    title: 'Quiz results',
    subtitle: 'Your team, today and this week',
    icon: Icons.leaderboard_outlined,
    route: '/crm/quiz/results',
  ),
  'performance': CrmHubEntry(
    title: 'Performance',
    subtitle: 'Your numbers and one-on-ones',
    icon: Icons.insights_outlined,
    route: '/crm/performance',
  ),
  'training': CrmHubEntry(
    title: 'Training',
    subtitle: 'Your sessions and schedule',
    icon: Icons.school_outlined,
    route: '/crm/training',
  ),
  'skill_tests': CrmHubEntry(
    title: 'Skill tests',
    subtitle: 'Your tests and marks',
    icon: Icons.fact_check_outlined,
    route: '/crm/skill-tests',
  ),
};

/// The CRM hub entries for [tabs], in the server's order.
List<CrmHubEntry> crmHubEntriesFor(Iterable<String> tabs) => [
      for (final tab in tabs)
        if (crmHubEntries[tab] case final entry?) entry,
    ];

/// The CRM hub's rows: the quiz entries, Performance, Training and Skill
/// tests, but only the tabs `GET /crm/module` lists for this person (#161).
/// Never decides access from `CrmMe.level`; a 404 or `crm.enabled: false`
/// removes every row with no error.
class CrmQuizLinks extends StatefulWidget {
  const CrmQuizLinks({super.key, this.includeKnowledgeBase = true});

  /// Whether the Knowledge Base row is drawn here. The CRM home draws its own
  /// pack row (team.crm_home N06) and passes false, so the row is not doubled.
  final bool includeKnowledgeBase;

  @override
  State<CrmQuizLinks> createState() => _CrmQuizLinksState();
}

class _CrmQuizLinksState extends State<CrmQuizLinks> {
  CrmModuleState _module = const CrmModuleState();
  StreamSubscription<CrmModuleState>? _subscription;

  @override
  void initState() {
    super.initState();
    final bloc = crmModuleBlocOrNull();
    if (bloc == null) return;
    _module = bloc.state;
    _subscription = bloc.stream.listen((state) {
      if (mounted) setState(() => _module = state);
    });
    if (bloc.state.status == CrmModuleStatus.unknown) {
      bloc.add(const CrmModuleLoadRequested());
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// CRM home's list rows (rvm-ds@1, team_app #156 step 15): the last
  /// rows of its list card, a 1 px line between them.
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (!_module.entriesAllowed) return const SizedBox.shrink();
    final entries = crmHubEntriesFor(_module.tabs);
    if (entries.isEmpty && !widget.includeKnowledgeBase) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < entries.length; i++)
          DecoratedBox(
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border))),
            child: TeamListRow(
              icon: entries[i].icon,
              title: entries[i].title,
              subtitle: entries[i].subtitle,
              onTap: () => context.push(entries[i].route),
            ),
          ),
        // #158: the Knowledge Base is not a /crm/module tab; its own endpoint
        // says whether its switch is open, and a 404 hides this row quietly.
        if (widget.includeKnowledgeBase)
          CrmKnowledgeBaseLink(hasAbove: entries.isNotEmpty),
      ],
    );
  }
}
