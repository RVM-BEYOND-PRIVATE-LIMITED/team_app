import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../../domain/attendance_models.dart';
import '../../widgets/team_kit.dart';

/// Why the punch button cannot punch now, and what it says instead (the
/// Punch screen's two real states beside the three looks, team_app #156
/// plan step 19).
@immutable
class PunchHold {
  /// The server has closed the day ("Punched out for today"): the kit's
  /// disabled pill (components.html `.btn[disabled]`, surface-2 with
  /// text-muted words) with a check; a press does nothing.
  const PunchHold.done(this.label)
      : icon = Icons.check_rounded,
        pressable = false;

  /// This phone may not punch ("Punch unavailable"): the kit's outline pill
  /// (`.btn-outline`, the look team.punch gives this control, C06) with the
  /// info icon. It stays pressable: a press says why.
  const PunchHold.unavailable(this.label)
      : icon = Icons.info_outline_rounded,
        pressable = true;

  final String label;
  final IconData icon;
  final bool pressable;

  @override
  bool operator ==(Object other) =>
      other is PunchHold &&
      other.label == label &&
      other.icon == icon &&
      other.pressable == pressable;

  @override
  int get hashCode => Object.hash(label, icon, pressable);
}

/// The current session begins at the latest punch-in.
DateTime? punchSessionStart(PunchToday? today) {
  final punches = today?.punches ?? const <AttendancePunch>[];
  for (final punch in punches.reversed) {
    if (punch.kind == 'in') return punch.at;
  }
  return today?.firstIn;
}

/// The wait the server reported with the day (`today.cooldown_seconds`, its
/// own clock), or null when it sent none.
Duration? punchCooldownLeft(PunchToday? today) {
  final seconds = today?.cooldownSeconds;
  return seconds == null ? null : Duration(seconds: seconds);
}

/// The one-tap punch of Home and the Punch screen, exactly as KP described
/// it:
///
///   Punch In -> three grey minutes -> Punch Out -> three grey minutes
///   -> Punch In again, and so on through the day.
///
/// In rvm-ds@1 (#156 "Punch button in the new look"): punch in is the
/// green fade (the kit's WhatsApp-green stops) and on duty — about to punch
/// out — it is the crimson fade (`.btn-danger`), so the colour says what the
/// next tap does (KP: "green before punch in and red before punch out");
/// both carry the live clock on duty. The cooldown is the grey disabled pill
/// (`.btn[disabled]`) with its countdown; busy is a spinner in the words'
/// colour. The ready words are the caller's ([punchInLabel],
/// [punchOutLabel]: Home's "Punch In" and "Punch Out", pinned by
/// home_punch_timer_test; the Punch screen's "Punch In Now" and "Punch Out
/// Now"); the countdown says "Punch In in 2:41" or "Punch Out in 2:41" on
/// both, and the on-duty clock is its own text. The kit's "Punch out · 3h
/// 12m" wording waits on the designer.
///
/// A [hold] (the Punch screen's closed day or a phone that may not punch)
/// replaces the three looks with its own words and look, and no clock.
///
/// The countdown is the server's: [cooldownLeft] is the wait the server
/// reported with the day (`today.cooldown_seconds`, its own clock), counted
/// down on a monotonic watch from the moment the button got it, so a phone
/// whose clock runs behind or ahead of the server's greys the button for
/// exactly the server's wait (#156 review). Without it the button reads
/// [lastPunchAt] against the phone's clock, and never waits longer than
/// [PunchButton.cooldown] from the moment it learned of that punch. The
/// server stays the authority: a press it refuses says so.
///
/// Motion: a change of state pulses the button (1 -> 1.045 -> 1 in 640 ms)
/// while the fill crossfades over 320 ms on the kit easing; a press scales
/// it to 0.97 (TeamPressScale). Under reduce
/// motion it changes at once and does not pulse or scale. The clock ticks
/// every second.
class PunchButton extends StatefulWidget {
  const PunchButton({
    super.key,
    required this.onDuty,
    required this.busy,
    required this.lastPunchAt,
    required this.onDutySince,
    required this.onPressed,
    this.punchInLabel = 'Punch In',
    this.punchOutLabel = 'Punch Out',
    this.hold,
    this.cooldownLeft,
  });

  final bool onDuty;
  final bool busy;
  final DateTime? lastPunchAt;
  final DateTime? onDutySince;
  final VoidCallback? onPressed;

  /// The wait the server reported with the day (`today.cooldown_seconds`),
  /// or null when it sent none.
  final Duration? cooldownLeft;

  /// The words of the ready button, off duty and on duty.
  final String punchInLabel;
  final String punchOutLabel;
  final PunchHold? hold;

  /// The wait between two punches (the server's own rule, `PUNCH_COOLDOWN`,
  /// 180 s by default): the longest the button waits without the server's
  /// [cooldownLeft].
  static const cooldown = Duration(minutes: 3);

  @override
  State<PunchButton> createState() => _PunchButtonState();
}

class _PunchButtonState extends State<PunchButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late final Animation<double> _scale;
  final WidgetStatesController _states = WidgetStatesController();
  Timer? _ticker;

  /// Time since the button got its [PunchButton.cooldownLeft] and
  /// [PunchButton.lastPunchAt]: monotonic, so neither the phone's clock nor
  /// a change to it moves the countdown.
  final Stopwatch _sinceTold = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 640));
    _scale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.045)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.045, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 58,
      ),
    ]).animate(_pulse);
    _syncTicker();
  }

  @override
  void didUpdateWidget(PunchButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lastPunchAt != widget.lastPunchAt ||
        oldWidget.cooldownLeft != widget.cooldownLeft) {
      _sinceTold.reset();
    }
    if (oldWidget.lastPunchAt != widget.lastPunchAt ||
        oldWidget.cooldownLeft != widget.cooldownLeft ||
        oldWidget.onDuty != widget.onDuty ||
        oldWidget.onDutySince != widget.onDutySince ||
        oldWidget.hold != widget.hold) {
      _syncTicker();
    }
    if ((oldWidget.lastPunchAt != widget.lastPunchAt ||
            oldWidget.onDuty != widget.onDuty ||
            oldWidget.hold != widget.hold) &&
        !RvmMotion.reduced(context)) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulse.dispose();
    _states.dispose();
    super.dispose();
  }

  /// The wait still to go: the server's, counted down since it was told;
  /// without it, the phone clock's reading of the last punch, never more
  /// than [PunchButton.cooldown] from the moment the button learned of it.
  Duration get _remaining {
    final told = widget.cooldownLeft;
    final Duration left;
    if (told != null) {
      left = told - _sinceTold.elapsed;
    } else {
      final at = widget.lastPunchAt;
      if (at == null) return Duration.zero;
      final byClock = at.add(PunchButton.cooldown).difference(DateTime.now());
      final bound = PunchButton.cooldown - _sinceTold.elapsed;
      left = byClock < bound ? byClock : bound;
    }
    return left.isNegative ? Duration.zero : left;
  }

  /// How long the current session has been on duty, counting from its own
  /// punch-in. The button carries this clock so the card has one fewer
  /// widget.
  Duration get _onDutyElapsed {
    final start = widget.onDutySince;
    if (start == null) return Duration.zero;
    final elapsed = DateTime.now().difference(start);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// A hold shows no countdown and no clock, so nothing ticks under it.
  bool get _needsTicker =>
      widget.hold == null &&
      (_remaining > Duration.zero ||
          (widget.onDuty && widget.onDutySince != null));

  void _syncTicker() {
    if (_needsTicker) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (!_needsTicker) {
          _ticker?.cancel();
          _ticker = null;
        }
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  String _clock(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduced = RvmMotion.reduced(context);
    final hold = widget.hold;
    final remaining = hold == null ? _remaining : Duration.zero;
    final cooling = remaining > Duration.zero;
    final nextIsOut = widget.onDuty;
    final showDutyClock =
        hold == null && widget.onDuty && widget.onDutySince != null;
    // Punch in: the green fade (KP), its flat fill under it the fade's
    // start so an antialiased edge is a colour the words were checked on.
    // On duty, about to punch out: the crimson fade, whose words are checked
    // on both stops (onDangerFade). Cooling down, or a closed day: the grey.
    // A phone that may not punch: the outline pill, with its 1 px edge.
    final gradient = hold != null || cooling
        ? null
        : (nextIsOut ? p.dangerGradient : p.whatsappGradient);
    final (Color flat, Color content, Color? edge) = switch (hold) {
      PunchHold(pressable: true) => (p.surface, p.text, p.border),
      PunchHold() => (p.surface2, p.textMuted, null),
      null when cooling => (p.surface2, p.textMuted, null),
      null when nextIsOut => (p.dangerFrom, p.onDangerFade, null),
      null => (p.whatsappFrom, p.onWhatsapp, null),
    };
    final label = hold?.label ??
        (cooling
            ? '${nextIsOut ? 'Punch Out' : 'Punch In'} in ${_clock(remaining)}'
            : (nextIsOut ? widget.punchOutLabel : widget.punchInLabel));
    final icon = hold?.icon ??
        (cooling
            ? Icons.timer_outlined
            : (nextIsOut ? Icons.schedule_rounded : Icons.login_rounded));
    final enabled = !widget.busy && (hold == null ? !cooling : hold.pressable);
    final change = RvmMotion.of(context, RvmMotion.slow);
    // The kit's button words; figures of one width, so the ticking clock
    // does not shift the label.
    final words = RvmType.buttonLg.copyWith(
        color: content, fontFeatures: const [FontFeature.tabularFigures()]);

    final Widget face = widget.busy
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: content))
        : AnimatedSwitcher(
            duration: RvmMotion.of(context, RvmMotion.base),
            switchInCurve: RvmMotion.curve,
            switchOutCurve: RvmMotion.curve,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
                child: child,
              ),
            ),
            // One line that shrinks to fit (a narrow phone at large text);
            // the icon grows with the words, so it shrinks with them too.
            child: FittedBox(
              key: ValueKey('$cooling-$nextIsOut-${hold?.label}'),
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon,
                      size: MediaQuery.textScalerOf(context).scale(18),
                      color: content),
                  const SizedBox(width: RvmSpacing.sm),
                  Text(label, style: words),
                  if (showDutyClock) ...[
                    const SizedBox(width: 6),
                    ExcludeSemantics(child: Text('·', style: words)),
                    const SizedBox(width: 6),
                    Text(_durationText(_onDutyElapsed), style: words),
                  ],
                ],
              ),
            ),
          );

    final button = FilledButton(
      statesController: _states,
      onPressed: enabled ? widget.onPressed : null,
      clipBehavior: Clip.antiAlias,
      style: FilledButton.styleFrom(
        // The fill is painted by _PunchFill under the words.
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: content,
        disabledForegroundColor: content,
        elevation: 0,
        minimumSize: const Size.fromHeight(RvmSize.controlLg),
        padding: const EdgeInsets.symmetric(
            horizontal: RvmSpacing.s5, vertical: RvmSpacing.sm),
        textStyle: RvmType.buttonLg,
        shape: const StadiumBorder(),
        // The fade has no ripple and no pressed wash (README "No ripple on
        // the fade buttons"); a keyboard focus draws a 2 px ring in the
        // words' colour instead. The dark, grey and outline pills keep
        // Material's.
        splashFactory: gradient != null ? NoSplash.splashFactory : null,
        overlayColor: gradient != null ? Colors.transparent : null,
        backgroundBuilder: (context, states, child) => _PunchFill(
          flat: flat,
          gradient: gradient,
          duration: change,
          edge: edge,
          ring: gradient != null && states.contains(WidgetState.focused)
              ? content
              : null,
          child: child!,
        ),
      ),
      child: face,
    );

    return ScaleTransition(
      scale: reduced ? const AlwaysStoppedAnimation<double>(1) : _scale,
      child: TeamPressScale(statesController: _states, child: button),
    );
  }
}

/// The punch button's fill under its words: the flat colour of its state
/// (crossfading to the next one), the green or crimson fade over it while
/// the button is ready (fading in and out, and crossing from green to red),
/// the outline pill's 1 px [edge] (`.btn-outline`), and the focus ring on
/// the fade. The edge is drawn here, over the fill: a ButtonStyle side is
/// painted under the button's background (ButtonStyleButton's Material has
/// `borderOnForeground: false`), where this fill would hide it.
class _PunchFill extends StatelessWidget {
  const _PunchFill({
    required this.flat,
    required this.gradient,
    required this.duration,
    required this.edge,
    required this.ring,
    required this.child,
  });

  final Color flat;
  final Gradient? gradient;
  final Duration duration;
  final Color? edge;
  final Color? ring;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      // The button's own constraints reach the words, so they stay centred.
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: AnimatedContainer(
              duration: duration, curve: RvmMotion.curve, color: flat),
        ),
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: gradient == null ? 0 : 1,
            duration: duration,
            curve: RvmMotion.curve,
            // The gradient itself animates, so a punch-in to punch-out
            // change crosses green to crimson instead of swapping at once.
            child: AnimatedContainer(
              duration: duration,
              curve: RvmMotion.curve,
              decoration: BoxDecoration(
                  gradient: gradient ?? p.whatsappGradient),
            ),
          ),
        ),
        child,
        if (edge != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                    shape: StadiumBorder(side: BorderSide(color: edge!))),
              ),
            ),
          ),
        if (ring != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                    shape: StadiumBorder(
                        side: BorderSide(color: ring!, width: 2))),
              ),
            ),
          ),
      ],
    );
  }
}

String _durationText(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}
