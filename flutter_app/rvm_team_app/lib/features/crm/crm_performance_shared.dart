import 'dart:async';

import 'package:core_network/core_network.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/crm_performance_models.dart';
import '../../widgets/states.dart';
import 'crm_shared.dart';

/// The Sales performance module's shared words and blocks (team_app #159,
/// #162, #163, #164). No reply is cached on disk; a screen keeps what it was
/// given in memory until it closes.

const crmPerfNotSetUp = 'Not set up yet.';
const crmPerfNoValue = '-';

/// A percentage as the screens show it: one decimal at most, or `-` when the
/// server left it null.
String crmPct(double? value) {
  if (value == null || value.isNaN) return crmPerfNoValue;
  final rounded = value.roundToDouble();
  final text = rounded == value
      ? rounded.round().toString()
      : value.toStringAsFixed(1);
  return '$text%';
}

String crmMinutes(int? minutes) =>
    minutes == null ? crmPerfNoValue : '$minutes min';

/// The live one-on-one percentage from the marks on screen (team_app #162):
/// the marked scores added, with SKIP and unmarked questions left out, as a
/// percentage of the questions that were marked. Null when none is marked.
double? crmLivePercent(Iterable<CrmEvalItem> items) {
  final scored = [
    for (final item in items)
      if (!item.skipped && item.score != null) item.score!,
  ];
  if (scored.isEmpty) return null;
  final total = scored.fold<double>(0, (sum, score) => sum + score);
  return total / scored.length * 100;
}

String crmModeLabel(String? mode) => switch (mode) {
      'in_person' || 'in-person' || 'face_to_face' => 'In person',
      'online' || 'video' => 'Online',
      'oral' => 'Oral',
      'written' => 'Written',
      null || '' => crmPerfNoValue,
      _ => mode.replaceAll('_', ' '),
    };

String crmVerdictLabel(String? verdict) => switch (verdict) {
      'pass' => 'Pass',
      'needs_training' => 'Needs training',
      'pending' => 'Pending',
      null || '' => crmPerfNoValue,
      _ => verdict.replaceAll('_', ' '),
    };

/// True when a performance reply is not for this person or not installed.
bool crmPerformanceModuleOff(Failure failure) => failure is NotFoundFailure;

bool crmPerformanceNotInstalled(Failure failure) =>
    failure.code == 'PERFORMANCE_NOT_INSTALLED';

/// The body a performance screen shows when its read failed. A `404` is the
/// module off: nothing, no error banner. A `403 PERFORMANCE_RESTRICTED` shows
/// the exact words and a way back. A `503 PERFORMANCE_NOT_INSTALLED` says it
/// is not set up, with no figures. Anything else offers Retry.
Widget crmPerformanceFailure(
  Failure failure, {
  required VoidCallback onRetry,
}) {
  if (crmPerformanceModuleOff(failure)) {
    return const SizedBox.shrink();
  }
  if (isCrmPerformanceRestricted(failure)) {
    return CrmPerformanceRestricted(onBack: onRetry);
  }
  if (crmPerformanceNotInstalled(failure)) {
    return const AppEmpty(
        message: crmPerfNotSetUp, icon: Icons.insights_outlined);
  }
  return AppError(message: failure.message, onRetry: onRetry);
}

class CrmPerformanceRestricted extends StatelessWidget {
  const CrmPerformanceRestricted({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(RvmSpacing.s5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded,
                  size: 48, color: context.palette.textMuted),
              const SizedBox(height: RvmSpacing.md),
              Text(
                crmPerformanceRestrictedMessage,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: RvmSpacing.lg),
              FilledButton(onPressed: onBack, child: const Text('Back to CRM')),
            ],
          ),
        ),
      );
}

/// A quiet app bar action that goes back to the CRM. The performance screens
/// never show an export or share control.
class CrmPerfBack extends StatelessWidget {
  const CrmPerfBack({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => context.go('/crm'),
        child: const Text('Back to CRM'),
      );
}

/// Seconds a screen keeps its numbers while it is in front. The mixin stops
/// the timer when the route is covered (the Navigator turns its tickers off)
/// or the app goes to the background, and starts it again when it is shown.
mixin CrmRefreshTimerMixin<T extends StatefulWidget> on State<T> {
  Timer? _refreshTimer;
  late final AppLifecycleListener _perfLifecycle;
  bool _perfForeground = true;

  Duration get refreshInterval;

  /// Called on every interval while the screen is in front.
  void onRefreshTick();

  bool get _inFront =>
      _perfForeground && TickerMode.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTimer();
  }

  @override
  void initState() {
    super.initState();
    _perfLifecycle = AppLifecycleListener(
      onShow: () {
        _perfForeground = true;
        _syncTimer();
      },
      onHide: () {
        _perfForeground = false;
        _syncTimer();
      },
    );
  }

  void _syncTimer() {
    final wanted = _inFront;
    if (wanted && _refreshTimer == null) {
      _refreshTimer = Timer.periodic(refreshInterval, (_) => onRefreshTick());
    } else if (!wanted) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _perfLifecycle.dispose();
    super.dispose();
  }
}

/// A score row: the label, the percentage in the kit's figures, and the small
/// count behind it when the reply has one.
class CrmScoreRow extends StatelessWidget {
  const CrmScoreRow({
    super.key,
    required this.label,
    required this.pct,
    this.n,
  });

  final String label;
  final double? pct;
  final int? n;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: RvmSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: RvmType.body.copyWith(color: p.text)),
          ),
          if (n != null) ...[
            Text('$n',
                style: RvmType.caption.copyWith(color: p.textMuted)),
            const SizedBox(width: RvmSpacing.sm),
          ],
          Text(
            crmPct(pct),
            style: RvmType.h3.copyWith(color: p.text),
          ),
        ],
      ),
    );
  }
}

/// A small labelled figure, used by the performance tiles.
class CrmPerfStat extends StatelessWidget {
  const CrmPerfStat({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: RvmType.h2.copyWith(color: p.text)),
        Text(label, style: RvmType.caption.copyWith(color: p.textMuted)),
      ],
    );
  }
}

/// The three windows the performance screens share.
const crmPeriodLabels = ['This week', 'Last week', 'This month'];
const crmPeriodWires = ['this_week', 'last_week', 'this_month'];

String crmDateOnly(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String crmShortDate(DateTime? value) {
  if (value == null) return crmPerfNoValue;
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}';
}

String crmDateTime(DateTime? value) {
  if (value == null) return crmPerfNoValue;
  final local = value.toLocal();
  return '${crmShortDate(local)} '
      '${crmTime(local)}';
}

/// A single quiet line for a list sub-heading.
class CrmPerfNote extends StatelessWidget {
  const CrmPerfNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: RvmType.bodySm
            .copyWith(color: context.palette.textMuted),
      );
}
