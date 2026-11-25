// team_app #157, build plan M1: the count-up number in the bundled
// JetBrains Mono (a whole number, a percentage, an amount in paise), inside
// a progress ring and over a progress bar, at rest, 250 ms into its first
// move and under reduce motion (metric_frames.dart). The numbers are sample
// values for the pictures only; the app's metrics show the server's.

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'golden_matrix.dart' show caption;
import 'metric_frames.dart';

void main() {
  metricMatrix('count_up', (context) {
    final p = context.palette;
    return [
      caption(context, 'whole number'),
      const RvmCountUpText(128),
      caption(context, 'percentage, one place'),
      const RvmCountUpText(82.5, format: RvmCountFormat.percent(decimals: 1)),
      caption(context, 'paise'),
      const RvmCountUpText(12345600, format: RvmCountFormat.paise()),
      caption(context, 'in a ring: info, good, warning, bad'),
      Wrap(
        spacing: RvmSpacing.s3,
        runSpacing: RvmSpacing.s3,
        children: [
          for (final (state, value) in [
            (RvmMetricState.info, 64.0),
            (RvmMetricState.good, 91.0),
            (RvmMetricState.warning, 72.0),
            (RvmMetricState.bad, 38.0),
          ])
            RvmProgressRing(
              value: value / 100,
              state: state,
              child: RvmCountUpText(value,
                  format: const RvmCountFormat.percent(),
                  style: RvmType.label.copyWith(
                      fontFamily: RvmType.monoFamily, color: p.text)),
            ),
        ],
      ),
      caption(context, 'over a bar'),
      Row(
        children: [
          Expanded(
            child: Text('CL used',
                style: RvmType.bodySm.copyWith(color: p.text)),
          ),
          RvmCountUpText(1,
              style: RvmType.label.copyWith(
                  fontFamily: RvmType.monoFamily, color: p.text)),
          Text(' of 12', style: RvmType.bodySm.copyWith(color: p.textMuted)),
        ],
      ),
      const SizedBox(height: RvmSpacing.sm),
      const RvmProgressBar(value: 1 / 12),
    ];
  });
}
